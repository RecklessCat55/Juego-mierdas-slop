#!/usr/bin/env node
/* Dibuja el icono y las miniaturas de un juego con sus modelos reales.

     cd roblox
     export MUNDO_NPM=carpeta/con/node_modules        # three y @fontsource/{fredoka-one,luckiest-guy}
     node herramientas/portada/portada.js <proyecto> [filtro] [--borrador] [--muestras 160] [--salida carpeta]
                                                        [--escenas otro-fichero-sin-extensión]

   1. `vuelca.luau` arranca el juego simulado y saca las piezas de sus modelos.
   2. `juegos/<proyecto>/escenas.js` las coloca (datos: cámara, luces, modelos y capas).
   3. `motor.js` dibuja el 3D y `lienzo.js` monta la imagen.
   Las deja en `<proyecto>/marketing/<id>.png`. `--borrador` tarda segundos: la mitad de
   tamaño y pocas pasadas.

   Para otro juego sólo hacen falta sus dos ficheros en `juegos/<proyecto>/`: `modelos.luau`
   (qué se saca) y `escenas.js` (qué se ve). El resto es común. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');
const { chromium } = require('playwright');

const AQUI = __dirname, RAIZ = path.join(AQUI, '..', '..');
const npm = process.env.MUNDO_NPM || path.join(AQUI, '..', 'node_modules');
const TOPE = 3 * 1024 * 1024;

const args = process.argv.slice(2), sueltos = [], op = {};
for (let i = 0; i < args.length; i++) {
  if (!args[i].startsWith('--')) sueltos.push(args[i]);
  else if (args[i] === '--borrador') op.borrador = true;
  else op[args[i].slice(2)] = args[++i];
}
const [proyecto, filtro] = sueltos;
if (!proyecto) { console.error('uso: node herramientas/portada/portada.js <proyecto> [filtro] [--borrador]'); process.exit(1); }

const fuente = (p) => fs.readFileSync(path.join(npm, `@fontsource/${p}/files/${p}-latin-400-normal.woff2`)).toString('base64');
const PAGINA = () => `<!doctype html><meta charset=utf8><style>
@font-face{font-family:FredokaOne;src:url(data:font/woff2;base64,${fuente('fredoka-one')})}
@font-face{font-family:LuckiestGuy;src:url(data:font/woff2;base64,${fuente('luckiest-guy')})}
</style><script type=importmap>{"imports":{"three":"/three/three.module.js"}}</script>
<p style="font-family:FredokaOne">a</p><p style="font-family:LuckiestGuy">a</p>
<script type=module>
import { crearMotor } from '/motor.js';
import { monta } from '/lienzo.js';
import escenas from '/juegos/${proyecto}/${op.escenas || 'escenas'}.js';
await document.fonts.load('20px FredokaOne'); await document.fonts.load('20px LuckiestGuy');
const { modelos, datos } = await (await fetch('/modelos.json')).json();
const lista = escenas({ datos, modelo: (n) => { if (!modelos[n]) throw new Error('no hay modelo «' + n + '»'); return modelos[n]; } });
const motor = crearMotor();
window.ids = lista.map((e) => e.id);
window.dibuja = (id, { escala, muestras }) => {
  const e = lista.find((x) => x.id === id), W = Math.round(e.talla[0] * escala), H = Math.round(e.talla[1] * escala);
  const t = performance.now();
  const f = motor.dibuja(e, W, H, muestras || e.muestras || 128);
  const c = monta(e, f, W, H);
  console.log(id + ' ' + W + '×' + H + ' en ' + Math.round((performance.now() - t) / 100) / 10 + ' s');
  return c.toDataURL('image/png');
};
window.listo = true;
</script>`;

async function main() {
  const json = path.join(op.tmp || os.tmpdir(), `portada-${proyecto}.json`);
  process.stdout.write(execFileSync('lune', ['run', 'herramientas/portada/vuelca.luau', proyecto, json], { cwd: RAIZ }));
  const salida = op.salida || path.join(RAIZ, proyecto, 'marketing');
  fs.mkdirSync(salida, { recursive: true });
  const navegador = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const pagina = await navegador.newPage();
  let mal = false;
  pagina.on('console', (m) => { if (!/GPU stall/.test(m.text())) console.log('·', m.text()); });
  pagina.on('pageerror', (e) => { mal = true; console.error('ERROR', e.message, e.stack); });
  await pagina.route('http://portada/**', (r) => {
    const u = new URL(r.request().url()).pathname, js = (f) => r.fulfill({ contentType: 'text/javascript', body: fs.readFileSync(f) });
    if (u === '/') return r.fulfill({ contentType: 'text/html', body: PAGINA() });
    if (u === '/modelos.json') return r.fulfill({ contentType: 'application/json', body: fs.readFileSync(json) });
    if (u.startsWith('/three/')) return js(path.join(npm, 'three/build', u.slice(7)));
    const f = path.join(AQUI, u);
    return f.startsWith(AQUI) && fs.existsSync(f) ? js(f) : r.fulfill({ status: 404, body: '' });
  });
  await pagina.goto('http://portada/');
  await pagina.waitForFunction(() => window.listo === true, null, { timeout: 60000 }).catch((e) => { mal = true; console.error(e.message); });
  const ids = mal ? [] : await pagina.evaluate(() => window.ids);
  const escala = Number(op.escala || (op.borrador ? 0.5 : 1)), muestras = Number(op.muestras || (op.borrador ? 20 : 0));
  pagina.setDefaultTimeout(0);
  for (const id of ids.filter((i) => !filtro || new RegExp(filtro).test(i))) {
    const url = await pagina.evaluate(([i, o]) => window.dibuja(i, o), [id, { escala, muestras }]);
    const datos = Buffer.from(url.split(',')[1], 'base64'), donde = path.join(salida, `${id}.png`);
    fs.writeFileSync(donde, datos);
    console.log(`${donde}  ${(datos.length / 1024).toFixed(0)} KB${datos.length > TOPE ? '  ¡pasa de 3 MB!' : ''}`);
  }
  await navegador.close();
  if (mal) process.exit(1);
}
main().catch((e) => { console.error(e); process.exit(1); });
