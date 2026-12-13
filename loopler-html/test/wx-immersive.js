/* v26 · INMERSIÓN DEL CLIMA — cada cielo tiene que notarse: fondo, partículas y audio.
   Comprueba, clima por clima y en el juego de verdad:
     1) que las tres tablas (WX_SKY, WX_FX, WX_AUD) cubren los 20 climas;
     2) que al cambiar de clima cambian las partículas y el color del fondo;
     3) que hay al menos 12 fondos claramente distintos entre los 20 climas;
     4) que la tormenta lanza rayos (contador sube) y suena;
     5) que el audio ambiental cambia con el clima y se puede apagar;
     6) que el juego no pierde fluidez (frames por segundo).

   Uso: PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/wx-immersive.js
*/
const { chromium } = require('/tmp/node_modules/playwright');
const C = require('../src/core.js');

let fails = 0;
const ok = (name, cond, detail) => {
  console.log((cond ? '  ✓ ' : '  ✗ ') + name + (detail ? '  → ' + detail : ''));
  if (!cond) fails++;
};
const dist = (a, b) => (a && b) ? Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]) : 999;

(async () => {
  const ids = C.WEATHERS.map((w) => w.id);
  console.log('\n[1] las tres capas cubren los ' + ids.length + ' climas');
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  const errs = [];
  page.on('pageerror', (e) => errs.push(e.message));
  await page.goto('file:///home/user/TheLoopler.html');
  await page.waitForTimeout(1100);
  const cov = await page.evaluate((list) => {
    const out = {};
    for (const id of list) out[id] = window.__L.wxTables(id);
    return out;
  }, ids);
  const faltan = ids.filter((id) => !cov[id].sky || !cov[id].fx || !cov[id].aud);
  ok('WX_SKY / WX_FX / WX_AUD completos', faltan.length === 0, faltan.length ? 'faltan: ' + faltan.join(', ') : '20 de 20 en las tres tablas');

  // arranca una run real
  await page.click('#btnPlay');
  await page.waitForTimeout(600);
  const help = await page.$('#btnHelpClose');
  if (help) { await help.click(); await page.waitForTimeout(400); }
  await page.click('#btnPlayBlind');
  await page.waitForTimeout(800);

  console.log('\n[2] cada clima cambia partículas, fondo y audio');
  const res = [];
  for (const id of ids) {
    const r = await page.evaluate(async (wx) => {
      const L = window.__L;
      L.S.run.weather = L.C.WEATHER_BY_ID[wx];
      L.S.overlay = null;
      document.getElementById('overlay').classList.add('hidden');
      L.S.run.paused = false;
      await new Promise((done) => setTimeout(done, 1300));
      const d = L.wxDebug();
      // tres esquinas del canvas (fondo puro, sin pista): una sola muestra confunde
      // dos cielos parecidos si la animación está en la misma fase
      const cv = L.R.cv;
      const px = [L.wxPixel(14, 14), L.wxPixel(14, cv.height - 15), L.wxPixel(cv.width - 15, 14)];
      return { id: d.id, n: d.particles, k: d.fxNow.k, fog: d.fxNow.fog, bolt: d.fxNow.bolt,
               water: d.fxNow.water, audio: d.audio, px: px };
    }, id);
    res.push(r);
  }
  const sinParticulas = res.filter((r) => r.n === 0 && !(r.fog > 0.4) && !r.water);
  ok('todos los climas tienen partículas o efecto de pantalla', sinParticulas.length === 0,
    sinParticulas.length ? 'sin nada: ' + sinParticulas.map((r) => r.id).join(', ') : '20/20 con efecto propio');

  const audioOk = res.every((r) => r.audio === r.id);
  ok('el audio ambiental sigue al clima', audioOk,
    res.filter((r) => r.audio !== r.id).map((r) => r.id + '→' + r.audio).join(', ') || 'coincide en los 20');

  const fondos = [];
  for (const r of res) {
    if (!fondos.some((f) => dist(f.px[0], r.px[0]) < 10 && dist(f.px[1], r.px[1]) < 10 && dist(f.px[2], r.px[2]) < 10)) fondos.push(r);
  }
  ok('al menos 12 fondos claramente distintos', fondos.length >= 12,
    fondos.length + ' fondos distintos de ' + res.length + ' climas');

  const variedadFx = new Set(res.map((r) => r.k)).size;
  ok('hay al menos 6 tipos de partícula distintos', variedadFx >= 6,
    'tipos: ' + [...new Set(res.map((r) => r.k))].join(' '));

  console.log('\n[3] la tormenta lanza rayos');
  const bolts = await page.evaluate(async () => {
    const L = window.__L;
    L.S.run.weather = L.C.WEATHER_BY_ID.supercelula;
    L.S.run.paused = false;
    L.S.overlay = null;
    document.getElementById('overlay').classList.add('hidden');
    const a = L.wxDebug().bolts;
    await new Promise((r) => setTimeout(r, 5000));
    return { antes: a, ahora: L.wxDebug().bolts };
  });
  ok('supercélula dispara rayos', bolts.ahora > bolts.antes, bolts.antes + ' → ' + bolts.ahora + ' rayos en 5 s');

  console.log('\n[4] el audio se puede apagar');
  const off = await page.evaluate(async () => {
    const L = window.__L;
    L.wxAudioOff();
    await new Promise((r) => setTimeout(r, 900));
    const t = L.wxTables('lluvia');
    L.wxAudioOn();
    return t;
  });
  ok('con el sonido apagado no hay capa ambiental', !off.ambience || !off.audOn, 'audio: ' + off.ambience);

  console.log('\n[5] el clima no cuesta fluidez');
  // Los fps absolutos dependen de la máquina (aquí, 2 vCPU y GPU emulada) y varían
  // un 40 % entre medidas seguidas. Lo que sí mide nuestro código es el TRABAJO por
  // frame: milisegundos de dibujo del canvas, medidos por el propio juego.
  const msDe = (wx) => page.evaluate(async (id) => {
    const L = window.__L;
    L.S.run.weather = L.C.WEATHER_BY_ID[id];
    L.S.overlay = null;
    document.getElementById('overlay').classList.add('hidden');
    L.S.run.paused = false;
    await new Promise((d) => setTimeout(d, 500));
    L.perf(true);
    await new Promise((d) => setTimeout(d, 1500));
    const pr = L.perfGet();
    L.perf(false);
    return Object.values(pr.ms).reduce((a, b2) => a + b2, 0);
  }, wx);
  const msBase = Math.min(await msDe('despejado'), await msDe('despejado'));
  const msPeor = Math.min(await msDe('supercelula'), await msDe('supercelula'));   // 190 partículas + rayos
  const ratio = msPeor / Math.max(0.01, msBase);
  ok('el clima más cargado dibuja en menos del triple', ratio < 3,
    msBase.toFixed(2) + ' ms despejado → ' + msPeor.toFixed(2) + ' ms con supercélula (×' + ratio.toFixed(2) + ' de trabajo)');
  ok('un frame del canvas sigue por debajo de 8 ms', msPeor < 8, msPeor.toFixed(2) + ' ms con supercélula');
  ok('sin errores de JavaScript', errs.length === 0, errs.join(' | ') || 'ninguno');

  await browser.close();
  console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO OK: los 20 climas se ven y se oyen distintos');
  process.exit(fails ? 1 : 0);
})();
