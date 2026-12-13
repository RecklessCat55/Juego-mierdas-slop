/* v25 · retratos de Nyx por cielo — genera un collage con TODOS los climas.
   Uso: PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/nyx-clima-shot.js
        (necesita playwright y el build /home/user/TheLoopler.html) */
const { chromium } = require('/tmp/node_modules/playwright');
const C = require('../src/core.js');
const path = '/home/user/TheLoopler.html';
const W = 560, H = 460, COLS = 5;

(async () => {
  const ids = C.WEATHERS.map((w) => w.id);
  const rows = Math.ceil(ids.length / COLS);
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1400, height: 900 } });
  page.on('pageerror', () => {});
  await page.goto('file://' + path);
  await page.waitForTimeout(900);
  // un canvas por clima (id único), todos montados a la vez y capturados tras unos frames
  await page.evaluate(({ ids, W, H }) => {
    document.body.innerHTML = '';
    document.body.style.margin = '0';
    ids.forEach((id, i) => {
      const c = document.createElement('canvas');
      c.id = 'wx' + i; c.width = W; c.height = H;
      c.style.cssText = 'display:block;position:absolute;left:' + (i * 8) + 'px;top:0';
      document.body.appendChild(c);
    });
    ids.forEach((id, i) => window.__L.nyx('wx' + i, 'hero', 'smug', { weather: id }));
  }, { ids, W, H });
  await page.waitForTimeout(1600);
  const shots = [];
  for (let i = 0; i < ids.length; i++) {
    const data = await page.evaluate((i2) => document.getElementById('wx' + i2).toDataURL('image/png'), i);
    shots.push({ id: ids[i], data });
  }
  const bg = ids.map((id, i) => {
    const w = C.WEATHER_BY_ID[id];
    return { id, i, nombre: w.nombre, color: w.color, boss: !!w.boss, icono: w.icono };
  });
  const html = '<html><body style="margin:0;background:#0b0d14;font-family:system-ui,sans-serif">' +
    '<div style="display:grid;grid-template-columns:repeat(' + COLS + ',1fr);gap:10px;padding:12px">' +
    bg.map((b) => '<div style="border:3px solid ' + (b.boss ? '#ff2d55' : '#2a3350') + ';border-radius:10px;overflow:hidden;background:#111521">' +
      '<img src="' + shots[b.i].data + '" style="width:100%;display:block">' +
      '<div style="padding:6px 8px;color:' + b.color + ';font-weight:800;font-size:19px;letter-spacing:.5px">' +
      b.icono + ' ' + b.nombre + (b.boss ? ' <span style="background:#ff2d55;color:#0b0d14;font-size:13px;padding:1px 6px;border-radius:99px">JEFE</span>' : '') +
      '</div></div>').join('') + '</div></body></html>';
  const page2 = await browser.newPage({ viewport: { width: COLS * (W + 10) + 60, height: 400 } });
  await page2.setContent(html);
  await page2.waitForTimeout(700);
  await page2.screenshot({ path: 'test/v25-nyx-clima.png', fullPage: true });
  console.log('collage: test/v25-nyx-clima.png · ' + ids.length + ' climas (' + rows + ' filas)');
  await browser.close();
})();
