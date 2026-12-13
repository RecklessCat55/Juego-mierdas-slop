/* Capturas reales con Chromium headless. */
const path = require('path');
const { chromium } = require('/tmp/node_modules/playwright-core');

(async () => {
  const browser = await chromium.launch({ executablePath: undefined, args: ['--no-sandbox'] });
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 });
  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push('console: ' + m.text()); });

  const file = 'file://' + path.join(__dirname, '..', '..', 'TheLoopler.html');
  await page.goto(file);
  await page.waitForTimeout(500);
  await page.screenshot({ path: '/home/user/loopler-html/test/shot-setup.png' });

  // elegir el circuito "ocho" y coche "rayo"
  await page.click('#ovSheet .pickable:nth-child(3)');
  await page.waitForTimeout(150);
  const cars = await page.$$('#ovSheet .grid.cars .pickable');
  await cars[4].click();
  await page.waitForTimeout(150);
  await page.click('#ovSheet .btn.primary');
  await page.waitForTimeout(800);
  await page.screenshot({ path: '/home/user/loopler-html/test/shot-game.png' });

  // acelerar hasta la tienda
  await page.click('.speedbtns button[data-spd="4"]');
  for (let i = 0; i < 160; i++) {
    await page.waitForTimeout(250);
    const vis = await page.evaluate(() => !document.querySelector('#overlay').classList.contains('hidden'));
    if (vis) break;
  }
  await page.waitForTimeout(300);
  await page.screenshot({ path: '/home/user/loopler-html/test/shot-shop.png' });

  // jugar unas cuantas etapas con la política automática
  for (let k = 0; k < 6; k++) {
    const dcard = await page.$('#ovSheet .dcard');
    if (dcard) await dcard.click();
    await page.waitForTimeout(120);
    const items = await page.$$('#ovSheet .sitem:not(.bought)');
    for (const it of items.slice(0, 2)) { await it.click().catch(() => {}); await page.waitForTimeout(80); }
    const next = await page.$('#ovSheet .btn.primary');
    if (next) { await next.click(); await page.waitForTimeout(600); }
    // correr la etapa
    for (let i = 0; i < 260; i++) {
      await page.waitForTimeout(200);
      const vis = await page.evaluate(() => !document.querySelector('#overlay').classList.contains('hidden'));
      if (vis) break;
    }
  }
  await page.screenshot({ path: '/home/user/loopler-html/test/shot-late.png' });
  const hud = await page.evaluate(() => ({
    stage: document.querySelector('#hStage').textContent,
    score: document.querySelector('#hScore').textContent,
    gold: document.querySelector('#hGold').textContent,
    speed: document.querySelector('#hSpeed').textContent,
    cards: document.querySelector('#cardCount').textContent,
    gates: document.querySelectorAll('#gateInv .gchip').length,
  }));
  console.log(JSON.stringify(hud));
  console.log('errores:', errors.length ? errors.slice(0, 5) : 'ninguno');
  await browser.close();
})();
