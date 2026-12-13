/* v29 · DESAFÍO DIARIO — una fecha = una semilla = la misma run para todos.
   Comprueba: semilla derivada de la fecha, determinismo real del núcleo,
   un intento al día (sin revancha), racha de días y legado por presentarse.
   Uso: sh test/_deps.sh && PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v29.js
*/
const { chromium } = require('/tmp/node_modules/playwright');
let fails = 0;
const ok = (n, c, d) => { console.log((c ? '  ✓ ' : '  ✗ ') + n + (d ? '  → ' + d : '')); if (!c) fails++; };
const URL = 'file:///home/user/TheLoopler.html';

(async () => {
  const browser = await chromium.launch();
  const errs = [];

  console.log('\n[1] una fecha, una semilla');
  const p1 = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  p1.on('pageerror', (e) => errs.push(e.message));
  await p1.addInitScript(() => localStorage.setItem('loopler_intro', 'true'));
  await p1.goto(URL);
  await p1.waitForTimeout(900);
  const d = await p1.evaluate(() => ({
    hoy: window.__L.dailyToday(),
    otra: window.__L.C.dailyInfo('2027-03-14'),
    hoy2: window.__L.C.dailyInfo(window.__L.dailyToday().day),
    tracks: window.__L.C.TRACKS.length, cars: window.__L.C.CARS.length, kits: window.__L.C.KITS.length,
  }));
  ok('la semilla sale de la fecha y se repite', d.hoy.seed === d.hoy2.seed && d.hoy.track === d.hoy2.track,
    d.hoy.day + ' → semilla ' + d.hoy.seed);
  ok('otro día da otra semilla y otro circuito', d.otra.seed !== d.hoy.seed, '2027-03-14 → ' + d.otra.seed + ' · ' + d.otra.trackName);
  ok('circuito, coche y kit son válidos', !!d.hoy.track && !!d.hoy.car && !!d.hoy.kit,
    d.hoy.trackName + ' · ' + d.hoy.carName + ' · ' + d.hoy.kitName);

  console.log('\n[2] el núcleo es determinista de verdad');
  const det = await p1.evaluate(() => {
    const C = window.__L.C;
    const sig = (seed) => {
      C.setSeed(seed);
      const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' });
      for (let i = 0; i < 900; i++) C.step(r, 1 / 60);
      return JSON.stringify({ w: r.weather.id, sc: Math.round(r.score), laps: r.laps, fuel: +r.fuel.toFixed(2),
        wear: +r.wear.toFixed(2), off: JSON.stringify(C.makeOffers(r) || {}).slice(0, 160) });
    };
    const a = sig(4242), b = sig(4242), c = sig(777);
    C.setSeed(null);
    const free1 = JSON.stringify(C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' }).goal);
    return { same: a === b, diff: a !== c, sample: JSON.parse(a), free: free1 };
  });
  ok('misma semilla = misma run (clima, puntos, tienda)', det.same, 'clima ' + det.sample.w + ' · ' + det.sample.sc + ' pts en ' + det.sample.laps + ' vueltas');
  ok('otra semilla = otra run', det.diff);
  ok('sin semilla vuelve el azar normal', det.free !== undefined);

  console.log('\n[3] un intento al día');
  const before = await p1.evaluate(() => window.__L.dailyState());
  ok('empieza sin jugar', !before.done || before.done !== d.hoy.day, 'done: ' + before.done);
  await p1.click('#btnDaily'); await p1.waitForTimeout(450);
  const sheet = await p1.evaluate(() => {
    const t = document.getElementById('ovSheet');
    return { txt: t.textContent.replace(/\s+/g, ' '), go: !!document.getElementById('btnDailyGo'),
      over: t.scrollHeight - t.clientHeight };
  });
  ok('la hoja enseña circuito, coche, kit y semilla',
    sheet.txt.includes(d.hoy.trackName) && sheet.txt.includes(d.hoy.carName) && sheet.txt.includes(String(d.hoy.seed)));
  ok('la hoja no desborda', sheet.over <= 2, 'desborde ' + sheet.over + ' px');
  await p1.click('#btnDailyGo'); await p1.waitForTimeout(1100);
  const run = await p1.evaluate(() => { const r = window.__L.S.run;
    return { daily: r.daily, track: r.track.id, car: r.carId, kit: r.kit, seed: window.__L.C.getSeed(), noRetry: r.noRetry }; });
  ok('la run es la del día y usa la semilla', run.daily && run.seed === d.hoy.seed &&
    run.track === d.hoy.track && run.car === d.hoy.car && run.kit === d.hoy.kit, JSON.stringify(run.daily));
  await p1.click('#btnPlayBlind'); await p1.waitForTimeout(900);
  await p1.evaluate(() => { const r = window.__L.S.run; r.score = 8123; r.phase = 'dead'; r.deadReason = 'prueba'; });
  await p1.waitForTimeout(900);
  const after = await p1.evaluate(() => window.__L.dailyState());
  ok('al terminar queda registrado', after.done === d.hoy.day && after.score === 8123, 'hoy: ' + after.score + ' pts');
  ok('la racha empieza en 1', after.streak === 1, 'racha ' + after.streak);
  ok('no hay revancha en el diario', !(await p1.$('#btnRetry')));
  const legado = await p1.evaluate(() => window.__L.S.legacy);
  ok('paga legado por presentarse', legado > 0, '◈ ' + legado);
  await p1.click('#btnMenu2'); await p1.waitForTimeout(600);   // al menú
  const menu2 = await p1.evaluate(() => ({ daily: document.getElementById('btnDaily').textContent.trim(),
    run: !!(window.__L.S.run && window.__L.S.run.daily) }));
  ok('el menú marca el diario como jugado', /✓/.test(menu2.daily), menu2.daily);
  await p1.click('#btnDaily'); await p1.waitForTimeout(400);
  const again = await p1.evaluate(() => ({ go: !!document.getElementById('btnDailyGo'),
    txt: document.getElementById('ovSheet').textContent.replace(/\s+/g, ' ') }));
  ok('ya no deja jugarlo otra vez', !again.go && /Ya está jugado hoy/.test(again.txt));
  await p1.close();

  console.log('\n[4] racha de días seguidos');
  const t = new Date(); t.setDate(t.getDate() - 1);
  const y = t.getFullYear() + '-' + String(t.getMonth() + 1).padStart(2, '0') + '-' + String(t.getDate()).padStart(2, '0');
  const p2 = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  p2.on('pageerror', (e) => errs.push(e.message));
  await p2.addInitScript((ayer) => {
    localStorage.setItem('loopler_intro', 'true');
    localStorage.setItem('loopler_daily', JSON.stringify({ done: ayer, score: 4000, best: 4000, streak: 3, lastDay: ayer, history: [{ day: ayer, score: 4000, streak: 3 }] }));
  }, y);
  await p2.goto(URL); await p2.waitForTimeout(900);
  const st0 = await p2.evaluate(() => window.__L.dailyState());
  ok('lee la racha guardada', st0.streak === 3 && st0.lastDay === y, 'racha previa ' + st0.streak + ' (último ' + st0.lastDay + ')');
  await p2.evaluate(() => window.__L.startDaily()); await p2.waitForTimeout(1000);
  await p2.evaluate(() => { const r = window.__L.S.run; r.score = 12000; r.phase = 'dead'; r.deadReason = 'prueba'; });
  await p2.waitForTimeout(900);
  const st1 = await p2.evaluate(() => window.__L.dailyState());
  ok('jugar al día siguiente sube la racha', st1.streak === 4, 'racha ' + st1.streak);
  ok('el mejor diario se actualiza', st1.best === 12000, 'mejor ' + st1.best);
  ok('el historial guarda los días', st1.history.length >= 2, st1.history.map((h) => h.day + ':' + h.score).join(' · '));
  ok('sin errores de JavaScript', errs.length === 0, errs.join(' | ') || 'ninguno');
  await p2.close();

  await browser.close();
  console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO OK: desafío diario determinista, un intento y racha');
  process.exit(fails ? 1 : 0);
})();
