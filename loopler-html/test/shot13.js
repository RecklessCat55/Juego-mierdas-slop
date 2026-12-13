/* Capturas v5: pantalla de victoria, tienda con colección limitada y modo sin fin. */
const path = require('path');
const { chromium } = require('/tmp/node_modules/playwright');
const out = (n) => '/home/user/loopler-html/test/' + n;
(async () => {
  const b = await chromium.launch({ args: ['--no-sandbox'] });
  const p = await b.newPage({ viewport: { width: 1440, height: 900 } });
  const errs = []; p.on('pageerror', (e) => errs.push(e.message));
  await p.goto('file://' + path.join(__dirname, '..', '..', 'TheLoopler.html'));
  await p.evaluate(() => { localStorage.clear(); localStorage.setItem('loopler_legacy', '420'); });
  await p.reload(); await p.waitForTimeout(400);
  await p.screenshot({ path: out('v10-setup.png') });
  // selector de kit inicial (está al final del setup)
  await p.evaluate(() => { const b = document.querySelector('#ovSheet [data-kit]'); if (b) b.scrollIntoView({ block: 'center' }); });
  await p.waitForTimeout(350);
  await p.screenshot({ path: out('v10-kit.png') });
  await p.evaluate(() => { const b = document.querySelector('#ovSheet .btn.primary'); if (b) b.scrollIntoView({ block: 'center' }); });
  await p.waitForTimeout(250);
  await p.click('#ovSheet .btn.primary'); await p.waitForTimeout(500);
  await p.screenshot({ path: out('v10-blind.png') });      // panel de build con presión del ante
  await p.click('#btnPlayBlind'); await p.click('#btnAuto');
  await p.waitForTimeout(1200);

  // forzar el jefe del último ante y ganarlo
  await p.evaluate(() => {
    const L = window.__L, C = L.C, run = L.S.run;
    const boss = C.anteBlinds(run, C.CFG.anteMax)[2];
    run.ante = C.CFG.anteMax; run.stage = C.CFG.anteMax * 3; run.blindIdx = 2;
    run.blind = boss.blind; run.boss = boss.boss; run.stageMod = boss.modDef || run.stageMod;
    run.goal = 1; run.scoreStage = 0;
    // colección llena para ver el contador y los botones de venta
    run.cards.length = 0;
    C.CARDS.slice(0, 10).forEach((c) => C.addCard(run, c.id));
  });
  await p.waitForFunction(() => window.__L.S.run.phase === 'win', null, { timeout: 60000 });
  await p.waitForTimeout(700);
  await p.screenshot({ path: out('v10-win.png') });

  await p.click('#btnWinEndless'); await p.waitForTimeout(800);
  await p.screenshot({ path: out('v10-shop.png') });        // cartas 10/12 + botones ✕ (vender)
  const go = await p.$('#btnGo');
  if (go) { await go.click(); await p.waitForTimeout(800); }
  await p.screenshot({ path: out('v10-endless.png') });     // aviso de modo sin fin + presión
  console.log('errores:', errs.length ? errs.slice(0, 3) : 'ninguno');
  await b.close();
})();
