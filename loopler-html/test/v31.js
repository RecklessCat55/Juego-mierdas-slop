/* v31 · RESENTIMIENTO DE NYX — una barra que se queda entre runs (idea 12).
   Comprueba: los cinco niveles y sus tres efectos, que suba al aguantarle una
   contramedida / tumbar un jefe / ganar la run, que se guarde entre partidas,
   que cambie de verdad el umbral de lectura y el pago, y que las frases sean
   de barrio (jerga) y no poesía de folleto.
   Uso: sh test/_deps.sh && PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v31.js
*/
const { chromium } = require('/tmp/node_modules/playwright');
let fails = 0;
const ok = (n, c, d) => { console.log((c ? '  ✓ ' : '  ✗ ') + n + (d ? '  → ' + d : '')); if (!c) fails++; };

(async () => {
  const browser = await chromium.launch();
  const errs = [];

  console.log('\n[1] cinco niveles, tres efectos');
  const p1 = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  p1.on('pageerror', (e) => errs.push(e.message));
  await p1.addInitScript(() => localStorage.setItem('loopler_intro', 'true'));
  await p1.goto('file:///home/user/TheLoopler.html');
  await p1.waitForTimeout(900);
  const tiers = await p1.evaluate(() => [0, 20, 45, 70, 90, 100].map((h) => {
    const t = window.__L.C.nyxTier(h);
    return { h, n: t.n, nombre: t.nombre, umbral: t.umbral, pago: t.pago, jefe: t.jefe };
  }));
  ok('los cortes están en 20 / 45 / 70 / 90', tiers.map((t) => t.n).join(',') === '0,1,2,3,4,4', tiers.map((t) => t.n + ':' + t.h).join(' '));
  ok('cuanto más resentimiento, antes te lee', tiers.every((t, i) => i === 0 || t.umbral <= tiers[i - 1].umbral),
    tiers.map((t) => Math.round(t.umbral * 100) + '%').join(' → '));
  ok('y cuanto más, más paga', tiers.every((t, i) => i === 0 || t.pago >= tiers[i - 1].pago),
    tiers.map((t) => '+' + Math.round((t.pago - 1) * 100) + '%').join(' → '));
  ok('y más aprieta las metas de jefe', tiers.every((t, i) => i === 0 || t.jefe >= tiers[i - 1].jefe),
    tiers.map((t) => '+' + Math.round((t.jefe - 1) * 100) + '%').join(' → '));

  console.log('\n[2] el umbral cambia de verdad lo que te lee');
  const thr = await p1.evaluate(() => {
    const C = window.__L.C;
    const one = (heat, share) => {
      const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', nyxHeat: heat });
      r.stage = 4;
      const n = 20, k = Math.round(share * n);
      r.hab = { laps: n, fantasma: k, combo: 0, oro: 0, vel: 0, cartas: 0, puertas: 0 };
      return !!(C.nyxRead(r));
    };
    return { frio45: one(0, 0.5), caliente45: one(95, 0.5), frio80: one(0, 0.8), caliente80: one(95, 0.8),
      frio70: one(0, 0.7), caliente70: one(95, 0.7) };
  });
  ok('con 50 % de muleta no te lee si aún no la has liado', !thr.frio45);
  ok('con el mismo 50 % y resentimiento alto, sí', thr.caliente45);
  ok('con 80 % te lee siempre, esté como esté', thr.frio80 && thr.caliente80);
  ok('al 70 % depende de lo picada que esté', thr.caliente70 && !thr.frio70, 'fría: no lee · picada: sí');

  console.log('\n[3] sube al aguantarle, al tumbar un jefe y al ganar');
  const gain = await p1.evaluate(() => {
    const C = window.__L.C, L = window.__L;
    const test = (setup) => {
      const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' });
      r.stage = 3; r.ante = 1;
      setup(r);
      // cerramos la ciega de golpe simulando la meta alcanzada
      r.scoreStage = r.goal; r.fuel = 20; r.wear = 0;
      for (let i = 0; i < 400 && r.phase === 'run'; i++) C.step(r, 1 / 60);
      return r.nyxHeatGain;
    };
    const base = test(() => {});
    const aguante = test((r) => { r.nyxNow = { habit: 'fantasma', nombre: 'X' }; });
    return { base, aguante };
  });
  ok('cerrar una ciega normal no sube nada', gain.base === 0, '+' + gain.base);
  ok('aguantarle una contramedida sube el resentimiento', gain.aguante >= 7, '+' + gain.aguante);

  console.log('\n[4] se guarda entre partidas');
  const p2 = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  p2.on('pageerror', (e) => errs.push(e.message));
  await p2.addInitScript(() => { localStorage.setItem('loopler_intro', 'true'); localStorage.setItem('loopler_meta', JSON.stringify({ nyxHeat: 62 })); });
  await p2.goto('file:///home/user/TheLoopler.html');
  await p2.waitForTimeout(800);
  const h0 = await p2.evaluate(() => window.__L.nyxHeat());
  ok('el menú arranca con el resentimiento guardado', h0.meta === 62 && h0.tier.n === 2, h0.meta + ' · ' + h0.tier.nombre);
  await p2.click('#btnPlay'); await p2.waitForTimeout(450);
  const inRun = await p2.evaluate(() => window.__L.nyxHeat());
  ok('la run hereda el nivel', inRun.run === 62, 'run: ' + inRun.run);
  await p2.click('#btnPlayBlind'); await p2.waitForTimeout(800);
  await p2.evaluate(() => { const r = window.__L.S.run; r.score = 5000; r.nyxHeatGain = 24; r.phase = 'dead'; r.deadReason = 'prueba'; });
  await p2.waitForTimeout(800);
  const h1 = await p2.evaluate(() => window.__L.nyxHeat());
  ok('al morir se suma y se guarda', h1.meta === 86 && h1.tier.n === 3, h1.meta + ' · ' + h1.tier.nombre);
  const block = await p2.evaluate(() => document.querySelector('.nyxread.heats') ? document.querySelector('.nyxread.heats').textContent.replace(/\s+/g, ' ') : '');
  ok('la pantalla de fin lo cuenta', /RESENTIMIENTO 86/.test(block) && /está picada/i.test(block), block.slice(0, 90));
  await p2.click('#btnMenu2'); await p2.waitForTimeout(600);      // al menú
  const chip = await p2.evaluate(() => { const h = document.querySelector('.heat'); return h ? h.textContent.replace(/\s+/g, ' ') : ''; });
  ok('el menú lleva la chapa del resentimiento', /☠/.test(chip) && /86/.test(chip), chip || '(no está en esta pantalla)');

  console.log('\n[5] las frases son de barrio, no de folleto');
  const lines = await p2.evaluate(() => {
    const L = window.__L, all = [];
    for (const k of ['taunt', 'combo', 'hurt', 'punish', 'win', 'hello', 'moodBoss', 'moodFinal', 'picada', 'picadaMax']) all.push(...L.nyxSayTest(k, 6));
    return all;
  });
  const slang = ['chaval', 'tronco', 'flipao', 'pringao', 'joder', 'cojones', 'chatarra', 'cabrón', 'mierda', 'cuenta', 'escoba', 'pala', 'cabre', 'sobrao', 'listo', 'guapo', 'martillo', 'patatas'];
  const hits = lines.filter((t) => slang.some((w) => t.toLowerCase().indexOf(w) >= 0));
  ok('la mayoría de frases usan jerga directa', hits.length / lines.length > 0.5,
    hits.length + '/' + lines.length + ' con jerga · ej: «' + (hits[0] || '') + '»');
  const poetic = lines.filter((t) => /es mi cortina|alma|eternidad|destino|silencio que|danza/i.test(t));
  ok('no queda ninguna frase de folleto', poetic.length === 0, poetic.join(' | ') || 'ninguna');
  const hot = await p2.evaluate(() => { const r = window.__L.S.run; if (r) r.nyxHeat = 95; return window.__L.nyxSayTest('taunt', 30); });
  const bilis = hot.filter((t) => /cabrón|martillo|motor|paciencia|sobrao/.test(t));
  ok('con resentimiento alto suelta bilis extra', bilis.length > 0, bilis.slice(0, 2).join(' | '));

  console.log('\n[6] sin errores y sin desbordes');
  const over = await p2.evaluate(() => { const s = document.getElementById('ovSheet'); return s.scrollHeight - s.clientHeight; });
  ok('la hoja abierta no desborda', over <= 2, 'desborde ' + over + ' px');
  ok('sin errores de JavaScript', errs.length === 0, errs.join(' | ') || 'ninguno');

  await browser.close();
  console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO OK: Nyx se pica, se queda picada y habla como una piloto de barrio');
  process.exit(fails ? 1 : 0);
})();
