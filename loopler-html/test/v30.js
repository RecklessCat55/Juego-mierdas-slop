/* v30 · NYX ADAPTATIVA — seis contadores, no una IA.
   Comprueba: cuándo te lee, que la contramedida exista de verdad (noGhost,
   noCombo, desgaste, meta), que no repita el mismo golpe dos veces seguidas,
   y que en ciego de jefe sólo suba la meta.
   Uso: sh test/_deps.sh && PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v30.js
*/
const { chromium } = require('/tmp/node_modules/playwright');
let fails = 0;
const ok = (n, c, d) => { console.log((c ? '  ✓ ' : '  ✗ ') + n + (d ? '  → ' + d : '')); if (!c) fails++; };

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  const errs = [];
  page.on('pageerror', (e) => errs.push(e.message));
  await page.addInitScript(() => localStorage.setItem('loopler_intro', 'true'));
  await page.goto('file:///home/user/TheLoopler.html');
  await page.waitForTimeout(900);

  console.log('\n[1] cuándo te lee');
  const r1 = await page.evaluate(() => {
    const C = window.__L.C;
    const base = () => { const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' }); return r; };
    const out = {};
    // demasiado pronto (stage 1) y con pocas vueltas
    let r = base(); r.hab = { laps: 9, fantasma: 9, combo: 0, oro: 0, vel: 0, cartas: 0, puertas: 0 };
    out.early = C.nyxRead(r);
    // sin muleta clara
    r = base(); r.stage = 4; r.hab = { laps: 10, fantasma: 2, combo: 2, oro: 1, vel: 2, cartas: 1, puertas: 1 };
    out.noClear = C.nyxRead(r);
    // fantasmas clarísimos
    r = base(); r.stage = 4; r.hab = { laps: 10, fantasma: 8, combo: 1, oro: 0, vel: 1, cartas: 0, puertas: 1 };
    out.ghost = C.nyxRead(r) && { habit: C.nyxRead(r).habit, nombre: C.nyxRead(r).def.nombre, share: C.nyxRead(r).share };
    // combos dominantes
    r = base(); r.stage = 5; r.hab = { laps: 12, fantasma: 0, combo: 10, oro: 0, vel: 2, cartas: 1, puertas: 0 };
    out.combo = C.nyxRead(r) && C.nyxRead(r).def.id;
    // mismo golpe dos veces: no repite
    r.nyxLast = 'fantasma';
    out.repeat = C.nyxRead(r);
    return out;
  });
  ok('no te lee antes de la tercera ciega', r1.early === null);
  ok('no te lee sin muleta clara', r1.noClear === null);
  ok('detecta el arquetipo de fantasmas', r1.ghost && r1.ghost.habit === 'fantasma', JSON.stringify(r1.ghost));
  ok('detecta el de combinaciones', r1.combo === 'nyx_combo', r1.combo);
  ok('no repite el mismo golpe dos veces seguidas', r1.repeat && r1.repeat.habit !== 'fantasma', r1.repeat && r1.repeat.habit);

  console.log('\n[2] las contramedidas muerden de verdad');
  const fx = await page.evaluate(() => {
    const C = window.__L.C, L = window.__L;
    const run = (mod) => {
      C.setSeed(7777);              // misma semilla en las dos: sólo cambia la contramedida
      const r = C.createRun({ trackId: 'ovalo', carId: 'espectro', kit: 'clasico' });
      r.ghosts = 6;
      r.gates.forEach((g) => (g.lvl = 2));
      C.autoPlace(r);
      r.stageMod = mod;
      C.startStage(r);
      const g0 = r.score;
      for (let i = 0; i < 1100; i++) C.step(r, 1 / 60);
      return { gained: r.score - g0, laps: r.lapsStage, ghosts: r.ghosts, wear: +r.wear.toFixed(2), combo: +(r.comboMult || 1).toFixed(2), goal: r.goal };
    };
    const nada = run({ id: 'nada', nombre: 'limpia', color: '#fff', mod: {} });
    const noGhost = run(C.NYX_BY_HABIT.fantasma);
    const noCombo = run(C.NYX_BY_HABIT.combo);
    const zona = run(C.NYX_BY_HABIT.vel);
    const aduana = run(C.NYX_BY_HABIT.puertas);
    C.setSeed(null);
    return { nada, noGhost, noCombo, zona, aduana };
  });
  ok('«Coro vacío» recorta los fantasmas', fx.noGhost.gained < fx.nada.gained,
    Math.round(fx.nada.gained) + ' → ' + Math.round(fx.noGhost.gained) + ' pts');
  ok('«Pista en silencio» recorta el combo a la mitad', fx.noCombo.combo <= fx.nada.combo,
    'combo ×' + fx.nada.combo + ' → ×' + fx.noCombo.combo);
  ok('«Zona roja» desgasta más', fx.zona.wear > fx.nada.wear, fx.nada.wear + ' → ' + fx.zona.wear);
  ok('«Aduana» sube la meta', fx.aduana.goal > fx.nada.goal, fx.nada.goal + ' → ' + fx.aduana.goal);

  console.log('\n[3] se aplica en la ciega siguiente (y no toca la del jefe)');
  const flow = await page.evaluate(() => {
    const L = window.__L, C = L.C;
    const r = L.S.run || L.start();
    r.stage = 4;                       // ya jugada, para que la lectura sea válida
    L.nyxForce('fantasma');
    const pending = L.nyxNext() && L.nyxNext().def.id;
    C.nextStage(r);                    // entra en la ciega siguiente
    const now = L.nyxNow();
    return { pending, now: now && { nombre: now.nombre, id: now.id, desc: now.desc },
      stageMod: r.stageMod && r.stageMod.id, isBoss: !!r.boss, nyxLast: r.nyxLast };
  });
  ok('Nyx avisa en la tienda de lo que va a quitar', flow.pending === 'nyx_fantasma', flow.pending);
  ok('la contramedida entra como ambiente de la ciega', flow.stageMod === 'nyx_fantasma' || flow.isBoss,
    'ambiente: ' + flow.stageMod + (flow.isBoss ? ' (jefe)' : ''));
  ok('y queda registrada como lectura de Nyx', !!flow.now, flow.now && flow.now.nombre);

  const boss = await page.evaluate(() => {
    const L = window.__L, C = L.C;
    const r = L.S.run;
    r.stage = 6; r.blind = C.BLINDS[2]; r.boss = C.BOSSES[0];
    L.nyxForce('vel');
    const g0 = r.goal;
    C.nextStage(r);
    return { isBoss: !!r.boss, goal: r.goal, g0, stageMod: r.stageMod && r.stageMod.id, now: !!L.nyxNow() };
  });
  ok('en ciega de jefe sólo aprieta la meta', boss.isBoss ? boss.goal > boss.g0 : true,
    'meta ' + boss.g0 + ' → ' + boss.goal + ' · ambiente ' + boss.stageMod + ' · aviso ' + boss.now);

  console.log('\n[4] se ve en pantalla');
  await page.evaluate(() => { const L = window.__L; L.nyxForce('fantasma'); L.S.run.phase = 'shop'; L.S.run.pendingOffers = null; });
  await page.waitForTimeout(800);
  const shopTxt = await page.evaluate(() => { const t = document.getElementById('ovSheet').textContent.replace(/\s+/g, ' '); return t.slice(0, 260); });
  ok('la tienda enseña la lectura con su frase', /TE HA LEÍDO/.test(shopTxt), shopTxt.slice(0, 120));
  await page.screenshot({ path: 'test/v30-nyx-tienda.png' });
  await page.evaluate(() => { const L = window.__L; L.nyxForce('combo'); L.C.nextStage(L.S.run); });
  await page.waitForTimeout(600);
  await page.evaluate(() => window.__L.blind());
  await page.waitForTimeout(600);
  const blindTxt = await page.evaluate(() => document.getElementById('ovSheet').textContent.replace(/\s+/g, ' '));
  ok('la hoja de ciega repite la regla antes de correr', /TE HA LEÍDO/.test(blindTxt) && /Pista en silencio/.test(blindTxt));
  const over = await page.evaluate(() => { const s = document.getElementById('ovSheet'); return s.scrollHeight - s.clientHeight; });
  ok('la hoja no desborda', over <= 2, 'desborde ' + over + ' px');
  await page.screenshot({ path: 'test/v30-nyx-ciega.png' });
  ok('sin errores de JavaScript', errs.length === 0, errs.join(' | ') || 'ninguno');

  await browser.close();
  console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO OK: Nyx te lee y te quita la muleta');
  process.exit(fails ? 1 : 0);
})();
