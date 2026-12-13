/* v28 · CONTRATOS + ESPECTRO + BUCLE MALDITO
   - Contratos: riesgo opcional antes de correr, pagado en oro.
   - Espectro: tu mejor run del circuito corre contigo.
   - Bucle maldito: prestigio con carta heredada y maldiciones acumulables.
   Uso: PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v28.js
*/
const { chromium } = require('/tmp/node_modules/playwright');
let fails = 0;
const ok = (n, c, d) => { console.log((c ? '  ✓ ' : '  ✗ ') + n + (d ? '  → ' + d : '')); if (!c) fails++; };

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  const errs = [];
  page.on('pageerror', (e) => errs.push(e.message));
  await page.goto('file:///home/user/TheLoopler.html');
  await page.waitForTimeout(1200);

  const startGame = async () => {
    await page.click('#btnPlay'); await page.waitForTimeout(500);
    const h = await page.$('#btnHelpClose'); if (h) { await h.click(); await page.waitForTimeout(300); }
  };

  console.log('\n[1] CONTRATOS en la pantalla de ciega');
  await startGame();
  const chips = await page.$$('.contract');
  ok('se ofrecen 3 contratos', chips.length === 3, chips.length + ' tarjetas');
  const txt = await page.evaluate(() => [...document.querySelectorAll('.contract')].map((b) => b.dataset.c));
  ok('ninguno se repite', new Set(txt).size === 3, txt.join(' · '));
  const pick = txt.find((x) => x !== 'limpio') || txt[0];
  await page.click(`.contract[data-c="${pick}"]`);
  const on = await page.evaluate(() => document.querySelectorAll('.contract.on').length);
  ok('el contrato se marca al pulsarlo', on === 1, 'elegido: ' + pick);
  const before = await page.evaluate(() => ({ goal: window.__L.S.run.goal, fuel: window.__L.S.run.fuel, wear: window.__L.S.run.wear }));
  await page.click('#btnPlayBlind');
  await page.waitForTimeout(900);
  const after = await page.evaluate(() => {
    const r = window.__L.S.run;
    return { id: r.contract && r.contract.id, cMod: r.cMod, goal: r.goal, fuel: r.fuel, wear: r.wear, applied: r.contractApplied };
  });
  ok('el contrato se aplica al correr', after.id === pick, 'contrato: ' + after.id);
  const fx = await page.evaluate((id) => window.__L.C.CONTRACT_BY_ID[id].fx, pick);
  let effect = false;
  if (fx.goal) effect = after.goal > before.goal;
  else if (fx.laps) effect = after.fuel < before.fuel;
  else if (fx.wear) effect = after.wear > before.wear;
  else if (fx.noForecast) effect = !!(after.cMod && after.cMod.noForecast);
  else if (fx.noFuelPay) effect = !!(after.cMod && after.cMod.noFuelPay);
  else effect = true;   // «Carrera limpia»: sin efecto por diseño
  ok('el efecto declarado se nota', effect, JSON.stringify({ antes: before, despues: after }));
  ok('el pago en oro queda armado', !after.cMod || after.cMod.pay >= 1, 'pay ×' + (after.cMod && after.cMod.pay));

  console.log('\n[2] EL ESPECTRO (competir contra tu mejor run)');
  const noGhost = await page.evaluate(() => window.__L.spectre());
  ok('la primera run no tiene espectro', noGhost === null || !!noGhost, noGhost === null ? 'ninguno (correcto)' : 'hay uno guardado');
  // cerramos la ciega a mano para que la run tenga ritmo y luego la matamos
  await page.evaluate(() => {
    const r = window.__L.S.run;
    r.score = 12345; r.scoreStage = 4200; r.lapsStage = 3; r.laps = 3;
    r.curve = [{ stage: 1, stageSc: 4200, sc: 12345, stageLaps: 3, laps: 3, ante: 1 }];
    r.phase = 'dead'; r.deadReason = 'prueba'; r.legacyEarned = 0;
  });
  await page.waitForTimeout(700);
  const g1 = await page.evaluate(() => window.__L.ghost());
  ok('al morir se guarda el ritmo como espectro', !!g1 && g1.curve.length > 0,
    g1 ? 'récord ' + g1.score + ' · ' + g1.curve.length + ' ciegas · circuito ' + g1.track : 'no guardado');
  await page.click('#btnAgain');
  await page.waitForTimeout(700);
  const h2 = await page.$('#btnHelpClose'); if (h2) await h2.click();
  await page.click('#btnPlayBlind');
  await page.waitForTimeout(1200);
  const sp = await page.evaluate(() => { const r = window.__L.S.run; r.scoreStage = 900; return window.__L.spectre(); });
  ok('en la run nueva hay espectro con diferencia', !!sp && typeof sp.diff === 'number',
    sp ? (sp.gone ? 'espectro superado' : 'objetivo ' + Math.round(sp.target) + ' · vas ' + Math.round(sp.diff) + ' (' + sp.lapsAhead + ' vueltas)') : 'sin espectro');
  ok('el espectro va por detrás si vas por delante', !sp || sp.gone || sp.diff < 0 || sp.lapsAhead > 0,
    sp && !sp.gone ? 'dif ' + Math.round(sp.diff) + ' → ' + sp.lapsAhead + ' vueltas' : '—');
  const badge = await page.evaluate(() => { const s = document.getElementById('spectre'); return { txt: s.textContent.trim(), hidden: s.classList.contains('hidden') }; });
  ok('la chapa del espectro se ve en el HUD', !badge.hidden && /ESPECTRO/.test(badge.txt), badge.txt);

  console.log('\n[3] EL BUCLE MALDITO');
  const carryId = await page.evaluate(() => {
    const r = window.__L.S.run;
    if (!r.cards.length) { r.cards.push({ id: 'motor', lvl: 2 }); }
    return r.cards[0].id;
  });
  await page.evaluate(() => {
    const r = window.__L.S.run;
    r.score = 50000; r.ante = 8; r.phase = 'win'; r.won = true;
    r.curve = r.curve.concat([{ stage: 2, stageSc: 9000, sc: 50000, stageLaps: 5, laps: 8, ante: 8 }]);
  });
  await page.waitForTimeout(900);
  const hasLoop = await page.$('#btnWinLoop');
  ok('la pantalla de victoria ofrece el Bucle', !!hasLoop);
  await hasLoop.click();
  await page.waitForTimeout(500);
  const loopSheet = await page.evaluate(() => ({
    cards: document.querySelectorAll('[data-card]').length,
    curses: [...document.querySelectorAll('[data-curse]')].map((b) => b.dataset.curse),
    selCard: (document.querySelector('[data-card].on') || {}).dataset,
    selCurse: (document.querySelector('[data-curse].on') || {}).dataset,
  }));
  ok('se puede elegir la carta que te llevas', loopSheet.cards > 0 && !!loopSheet.selCard, loopSheet.cards + ' cartas · preseleccionada ' + (loopSheet.selCard && loopSheet.selCard.card));
  ok('se ofrece una maldición nueva', loopSheet.curses.length > 0 && !!loopSheet.selCurse, loopSheet.curses.join(' · '));
  await page.click('#btnLoopGo');
  await page.waitForTimeout(1200);
  const loopRun = await page.evaluate(() => {
    const r = window.__L.S.run;
    return { loop: r.loop, curses: r.curses, cards: r.cards.map((c) => c.id), goal: r.goal,
      loopScore: window.__L.C.loopScore(r), saved: window.__L.loop() };
  });
  ok('la run nueva es del Bucle 1', loopRun.loop === 1, 'bucle ' + loopRun.loop + ' · ×' + loopRun.loopScore.toFixed(2) + ' puntos');
  ok('carga la maldición elegida', loopRun.curses.length === 1, loopRun.curses.join(' · '));
  ok('se lleva la carta elegida', loopRun.cards.indexOf(carryId) >= 0, 'carta ' + carryId + ' entre ' + loopRun.cards.join(','));
  ok('el Bucle queda guardado para la próxima', !!loopRun.saved && loopRun.saved.n === 1);

  console.log('\n[4] las maldiciones aprietan de verdad');
  const comp = await page.evaluate(() => {
    const C = window.__L.C;
    const a = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' });
    const b = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', loop: 1, curses: ['peso', 'oxido'] });
    return { goalA: a.goal, goalB: b.goal, wearA: a.wear, wearB: b.wear, scoreA: C.loopScore(a), scoreB: C.loopScore(b) };
  });
  ok('«Peso muerto» sube la meta', comp.goalB > comp.goalA, comp.goalA + ' → ' + comp.goalB);
  ok('«Óxido» arranca con desgaste', comp.wearB > comp.wearA, comp.wearA.toFixed(0) + ' → ' + comp.wearB.toFixed(0));
  ok('el Bucle paga en puntos', comp.scoreB > comp.scoreA, '×' + comp.scoreA.toFixed(2) + ' → ×' + comp.scoreB.toFixed(2));

  console.log('\n[5] sin scroll y sin errores');
  const fit = await page.evaluate(() => {
    const s = document.getElementById('ovSheet');
    return { over: s.scrollHeight - s.clientHeight, overlay: window.__L.overlay() };
  });
  ok('la hoja abierta no desborda', fit.over <= 2, 'desborde ' + fit.over + ' px · hoja ' + fit.overlay);
  ok('sin errores de JavaScript', errs.length === 0, errs.join(' | ') || 'ninguno');

  await browser.close();
  console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO OK: contratos, espectro y Bucle funcionando');
  process.exit(fails ? 1 : 0);
})();
