/* Captura a media run (ante 6) para revisar legibilidad y ritmo. */
const path = require('path');
const { chromium } = require('/tmp/node_modules/playwright');
const out = (n) => '/home/user/loopler-html/test/' + n;
(async () => {
  const b = await chromium.launch({ args: ['--no-sandbox'] });
  const p = await b.newPage({ viewport: { width: 1440, height: 900 } });
  const errs = []; p.on('pageerror', (e) => errs.push(e.message));
  await p.goto('file://' + path.join(__dirname, '..', '..', 'TheLoopler.html'));
  await p.evaluate(() => { localStorage.clear(); localStorage.setItem('loopler_legacy', '900'); });
  await p.reload(); await p.waitForTimeout(400);
  await p.click('#ovSheet .btn.primary'); await p.waitForTimeout(400);
  await p.click('#btnPlayBlind'); await p.click('#btnAuto');
  await p.click('.speedbtns button[data-spd="4"]');
  const t0 = Date.now();
  while (Date.now() - t0 < 240000) {
    await p.waitForTimeout(500);
    const ante = await p.evaluate(() => (window.__L.S.run || {}).ante || 0);
    if (ante >= 6) break;
    const open = await p.evaluate(() => !document.getElementById('overlay').classList.contains('hidden'));
    if (open) {
      await p.evaluate(() => { const d = document.querySelector('#ovSheet [data-card]:not(.dis)'); if (d) d.click(); });
      await p.waitForTimeout(150);
      await p.evaluate(() => { const g = document.querySelector('#ovSheet .btn.primary'); if (g) g.click(); });
      await p.waitForTimeout(300);
      const pb = await p.$('#btnPlayBlind'); if (pb) await pb.click();
      await p.waitForTimeout(300);
    }
  }
  await p.evaluate(() => { const r = window.__L.S.run; if (r) { r.goal = Math.max(r.goal, r.scoreStage * 3); } });
  await p.waitForTimeout(2500);
  await p.screenshot({ path: out('v11-midrun.png') });
  const st = await p.evaluate(() => { const r = window.__L.S.run; return { ante: r.ante, fuel: Math.round(r.fuel), wear: Math.round(r.wear), laps: r.lapsStage, goal: Math.round(r.goal), score: Math.round(r.scoreStage) }; });
  console.log('estado:', JSON.stringify(st), '| errores:', errs.length ? errs.slice(0, 2) : 'ninguno');
  await b.close();
})();
