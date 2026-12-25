#!/usr/bin/env node
/* Convierte los volcados del simulador (mundo/volcado.luau) en imágenes PNG.

     node herramientas/foto.js entrada.json salida.png [escala] [entrada2 salida2 …]

   Dibuja el mundo con three.js y la interfaz con un lienzo 2D que imita al motor:
   texto escalado, contornos, degradados, esquinas y miniaturas 3D. No es Roblox, pero
   basta para detectar lo que se sale, se tapa, no se lee o queda feo.
   Necesita `three` y las fuentes: MUNDO_NPM=carpeta/con/node_modules */
const fs = require('fs');
const path = require('path');
const npm = process.env.MUNDO_NPM || path.join(__dirname, 'node_modules');
const { chromium } = require('playwright');

const lee = (p) => fs.readFileSync(path.join(npm, p));
const fuente = (paquete) => lee(`@fontsource/${paquete}/files/${paquete}-latin-400-normal.woff2`).toString('base64');

async function main() {
  const args = process.argv.slice(2);
  const trabajos = [];
  let escala = 1;
  for (let i = 0; i < args.length; ) {
    if (/^\d+(\.\d+)?$/.test(args[i])) { escala = Number(args[i++]); continue; }
    trabajos.push({ entrada: args[i], salida: args[i + 1] });
    i += 2;
  }
  const navegador = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const pagina = await navegador.newPage();
  pagina.on('console', (m) => console.error('·', m.text()));
  pagina.on('pageerror', (e) => console.error('ERROR', e.message));
  await pagina.route('http://foto/**', (r) => {
    const u = new URL(r.request().url()).pathname;
    if (u === '/') return r.fulfill({ contentType: 'text/html', body: PAGINA() });
    if (u.startsWith('/three')) return r.fulfill({ contentType: 'text/javascript', body: lee('three/build' + u.slice(6)) });
    if (u === '/dibuja.js') return r.fulfill({ contentType: 'text/javascript', body: fs.readFileSync(path.join(__dirname, 'foto-dibuja.js')) });
    return r.fulfill({ status: 404, body: '' });
  });
  await pagina.goto('http://foto/');
  await pagina.waitForFunction(() => window.listo === true);
  for (const t of trabajos) {
    const datos = JSON.parse(fs.readFileSync(t.entrada, 'utf8'));
    // una lista vacía de Luau sale como {}
    for (const lista of ['piezas', 'carteles', 'laminas', 'particulas']) if (!Array.isArray(datos[lista])) datos[lista] = [];
    const url = await pagina.evaluate(([d, e]) => window.foto(d, e), [datos, escala]);
    fs.writeFileSync(t.salida, Buffer.from(url.split(',')[1], 'base64'));
    console.log(t.salida);
  }
  await navegador.close();
}

const PAGINA = () => `<!doctype html><meta charset=utf8><style>
@font-face{font-family:FredokaOne;src:url(data:font/woff2;base64,${fuente('fredoka-one')})}
@font-face{font-family:LuckiestGuy;src:url(data:font/woff2;base64,${fuente('luckiest-guy')})}
</style><script type=importmap>{"imports":{"three":"/three/three.module.js"}}</script>
<p style="font-family:FredokaOne">a</p><p style="font-family:LuckiestGuy">a</p>
<script type=module src=/dibuja.js></script>`;

main().catch((e) => { console.error(e); process.exit(1); });
