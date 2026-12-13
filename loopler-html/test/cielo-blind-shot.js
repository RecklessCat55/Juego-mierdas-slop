/* v25 · captura de la pantalla de ciega con un clima nuevo (tira + REGLA + HUD).
   Uso: PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/cielo-blind-shot.js */
const { chromium } = require('/tmp/node_modules/playwright');
(async () => {
  const list = [['marea', 'test/v25-ciega-marea.png'], ['supercelula', 'test/v25-ciega-supercelula.png']];
  const browser = await chromium.launch();
  for (const [wx, out] of list) {
    const page = await browser.newPage({ viewport: { width: 1366, height: 768 } });
    page.on('pageerror', () => {});
    await page.goto('file:///home/user/TheLoopler.html');
    await page.waitForTimeout(900);
    await page.evaluate(() => { window.__L.start('ovalo', 'escarabajo', 'clasico'); });
    await page.waitForTimeout(600);
    await page.evaluate(() => { const b = document.getElementById('btnHelpClose'); if (b) b.click(); });
    await page.waitForTimeout(300);
    const info = await page.evaluate((id) => {
      const L = window.__L;
      L.S.run.weather = L.C.WEATHERS.find((w) => w.id === id);
      L.close(); L.blind();
      return new Promise((res) => setTimeout(() => {
        const hw = document.getElementById('hWeather');
        res({ txt: (hw && hw.textContent || '').trim(), scroll: document.documentElement.scrollHeight - window.innerHeight });
      }, 700));
    }, wx);
    await page.screenshot({ path: out });
    console.log(out + '  ·  HUD: ' + info.txt +  '  ·  scroll ' + Math.max(0, info.scroll) + 'px');
    await page.close();
  }
  await browser.close();
})();
