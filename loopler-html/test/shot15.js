/* Capturas del tema Balatro: setup, pantalla de ciega, tienda y partida. */
const path = require('path');
const { chromium } = require('/tmp/node_modules/playwright');
const out = (n) => '/home/user/loopler-html/test/' + n;
(async () => {
  const b = await chromium.launch({ args: ['--no-sandbox'] });
  const p = await b.newPage({ viewport: { width: 1440, height: 900 } });
  const errs = []; p.on('pageerror', (e) => errs.push(e.message));
  await p.goto('file://' + path.join(__dirname, '..', '..', 'TheLoopler.html'));
  await p.evaluate(() => { localStorage.clear(); localStorage.setItem('loopler_legacy', '640'); });
  await p.reload(); await p.waitForTimeout(500);
  await p.screenshot({ path: out('v12-setup.png') });

  await p.click('#ovSheet .btn.primary'); await p.waitForTimeout(500);
  await p.screenshot({ path: out('v12-blind.png') });

  await p.click('#btnPlayBlind'); await p.click('#btnAuto');
  await p.click('.speedbtns button[data-spd="4"]');
  await p.waitForTimeout(1600);
  await p.screenshot({ path: out('v12-run.png') });

  // llegar a la tienda
  for (let i = 0; i < 40; i++) {
    await p.waitForTimeout(400);
    const open = await p.evaluate(() => !document.getElementById('overlay').classList.contains('hidden'));
    if (open) break;
  }
  await p.waitForTimeout(400);
  await p.screenshot({ path: out('v12-shop.png') });
  console.log('errores:', errs.length ? errs.slice(0, 3) : 'ninguno');
  await b.close();
})();
