/* v22 · CERO SCROLL — comprobación real en navegador (Chromium sin cabeza).
   Mide la tienda con build inicial y con build llena a varias resoluciones:
   ninguna hoja debe pedir scroll y ningún botón debe quedar fuera de pantalla.
   Uso:  node test/noscroll.js
   Requiere: npm i playwright --prefix /tmp && npx playwright install chromium-headless-shell
*/
const PW = '/tmp/node_modules/playwright';
let chromium;
try { chromium = require(PW).chromium; } catch (e) {
  console.log('Salta: falta playwright (npm i playwright --prefix /tmp).'); process.exit(0);
}
const FILE = 'file://' + require('path').join(__dirname, '..', '..', 'TheLoopler.html');

(async () => {
  const b = await chromium.launch();
  let fails = 0;
  const VPS = [{ w: 1280, h: 720 }, { w: 1366, h: 768 }, { w: 1920, h: 1080 }, { w: 1024, h: 640 }];
  for (const vp of VPS) {
    for (const full of [false, true]) {
      const page = await b.newPage({ viewport: { width: vp.w, height: vp.h } });
      const errs = []; page.on('pageerror', (e) => errs.push(e.message));
      await page.goto(FILE);
      await page.waitForTimeout(250);
      await page.evaluate((full) => {
        const L = window.__L, C = L.C;
        const r = L.start('ovalo', 'escarabajo');
        if (L.S.overlay === 'help' && document.getElementById('btnHelpClose')) document.getElementById('btnHelpClose').click();
        if (full) {
          r.cards = C.CARDS.slice(0, 11).map((c, i) => ({ id: c.id, lvl: 1 + (i % 5) }));
          r.gates = [];
          for (let i = 0; i < 6; i++) r.gates.push({ uid: 500 + i, defId: C.GATE_DEFS[i].id, lvl: 1 + (i % 4), fired: 0 });
          r.gates[2].defId = r.gates[1].defId; r.gates[5].defId = r.gates[4].defId;
          r.charms = C.CHARMS.slice(0, 3).map((c) => ({ id: c.id }));
          r.gold = 1400; r.bossDefeated = true;
        } else { r.bossDefeated = false; }
        r.phase = 'shop'; r.lastClearBonus = 240; r.lastInterest = 20;
        r.lastFuelBonus = 130; r.lastFuelLeft = 7;
        r.pendingOffers = C.makeOffers(r);
        L.shop();
      }, full);
      await page.waitForTimeout(250);
      const r = await page.evaluate(() => {
        const sh = document.getElementById('ovSheet');
        const vw = innerWidth, vh = innerHeight;
        const btns = [...sh.querySelectorAll('button')].map((el) => el.getBoundingClientRect());
        const bad = btns.filter((b) => b.bottom > vh + 0.5 || b.top < -0.5 || b.right > vw + 0.5 || b.left < -0.5);
        return { zoom: +(sh.style.zoom || 1), scroll: sh.scrollHeight - sh.clientHeight, n: btns.length, bad: bad.length, h: Math.round(sh.getBoundingClientRect().height) };
      });
      const ok = r.scroll <= 2 && r.bad === 0 && errs.length === 0;
      if (!ok) fails++;
      console.log(`${vp.w}x${vp.h} ${full ? 'build llena ' : 'build inicial'} · zoom ${r.zoom.toFixed(2)} · alto ${r.h}px · scroll ${Math.max(0, r.scroll)}px · botones ${r.n} · fuera ${r.bad} ${ok ? 'OK' : 'FALLA'}`);
      if (errs.length) console.log('   errores: ' + errs.slice(0, 3).join(' | '));
      await page.close();
    }
  }
  // v23 · la pantalla de ciega con el modelo de Nyx del clima
  for (const vp of [{ w: 1280, h: 720 }, { w: 1366, h: 768 }]) {
    for (const wx of ['ventisca', 'granizo', 'despejado']) {
      const page = await b.newPage({ viewport: { width: vp.w, height: vp.h } });
      const errs = []; page.on('pageerror', (e) => errs.push(e.message));
      await page.goto(FILE);
      await page.waitForTimeout(300);
      await page.evaluate(() => { window.__L.start('ovalo', 'escarabajo'); });
      await page.waitForTimeout(500);           // el tutorial se abre solo la primera vez
      await page.evaluate(() => { const b2 = document.getElementById('btnHelpClose'); if (b2) b2.click(); });
      await page.evaluate((wx) => {
        const L = window.__L, C = L.C;
        L.S.run.weather = C.WEATHERS.find((w) => w.id === wx);
        L.close(); L.blind();
      }, wx);
      await page.waitForTimeout(500);
      const r = await page.evaluate(() => {
        const sh = document.getElementById('ovSheet');
        const vw = innerWidth, vh = innerHeight;
        const btns = [...sh.querySelectorAll('button')].map((el) => el.getBoundingClientRect());
        const bad = btns.filter((b) => b.bottom > vh + 0.5 || b.top < -0.5 || b.right > vw + 0.5 || b.left < -0.5);
        return { zoom: +(sh.style.zoom || 1), scroll: Math.max(0, sh.scrollHeight - sh.clientHeight),
          strip: !!sh.querySelector('.wxstrip'), cv: !!document.getElementById('nyxWxCv'), bad: bad.length };
      });
      const ok = r.scroll <= 2 && r.bad === 0 && r.strip && r.cv && errs.length === 0;
      if (!ok) fails++;
      console.log(`${vp.w}x${vp.h} ciega clima ${wx.padEnd(10)} · zoom ${r.zoom.toFixed(2)} · scroll ${r.scroll}px · retrato clima ${r.strip && r.cv ? 'OK' : 'NO'} · fuera ${r.bad} ${ok ? 'OK' : 'FALLA'}`);
      if (errs.length) console.log('   errores: ' + errs.slice(0, 3).join(' | '));
      await page.close();
    }
  }

  await b.close();
  console.log(fails ? `\n${fails} caso(s) con scroll o errores` : '\nTodo cabe: cero scroll en todas las combinaciones');
  process.exit(fails ? 1 : 0);
})();
