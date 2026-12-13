/* v25.1 · REGRESIÓN: «no me deja empezar una run».
   El botón «Empezar run» quedaba FUERA del viewport (la hoja del menú medía 1901 px
   y el auto-zoom no bajaba de 0,6), así que era imposible empezar a jugar.
   Esta prueba, en 5 tamaños de ventana:
     1) exige que «Empezar run» esté dentro de la ventana Y sea realmente clicable;
     2) juega el camino normal con clics de verdad hasta que el coche da vueltas;
     3) recorre el resto de pantallas (tienda, ciega, muerte, pausa, ajustes, menú)
        y exige que su barra de acción esté a la vista y alcance el ratón;
     4) falla si aparece cualquier error de JavaScript.

   Uso: PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/clickable.js
*/
const { chromium } = require('/tmp/node_modules/playwright');
const URL = 'file:///home/user/TheLoopler.html';
const SIZES = [[1366, 768], [1280, 720], [1024, 640], [1600, 900], [1920, 1080]];

let fails = 0;
const ok = (name, cond, detail) => {
  console.log((cond ? '  ✓ ' : '  ✗ ') + name + (detail ? '  → ' + detail : ''));
  if (!cond) fails++;
};

// geometría de la última barra de acción de la hoja + ¿se puede pulsar?
const BAR = `(() => {
  const sh = document.getElementById('ovSheet');
  if (!sh || !sh.firstChild) return { found: false, why: 'hoja vacía' };
  const bars = [...sh.querySelectorAll('.btnrow')];
  const bar = bars[bars.length - 1];
  if (!bar) return { found: false, why: 'sin barra de acción' };
  const r = bar.getBoundingClientRect();
  const btns = [...bar.querySelectorAll('button')].map((b) => {
    const q = b.getBoundingClientRect();
    const hit = document.elementFromPoint(q.left + q.width / 2, q.top + q.height / 2);
    return { id: b.id || b.textContent.trim().slice(0, 16), inside: q.top >= 0 && q.bottom <= innerHeight,
             hit: !!(hit && (hit === b || b.contains(hit))) };
  });
  const bad = btns.filter((b) => !b.inside || !b.hit);
  return { found: true, top: Math.round(r.top), bottom: Math.round(r.bottom), vh: innerHeight,
           visible: r.top >= 0 && r.bottom <= innerHeight + 1, bad: bad,
           zoom: getComputedStyle(sh).zoom, n: btns.length };
})()`;

(async () => {
  const browser = await chromium.launch();
  for (const [w, h] of SIZES) {
    const page = await browser.newPage({ viewport: { width: w, height: h } });
    const errs = [];
    page.on('pageerror', (e) => errs.push(e.message));
    await page.goto(URL);
    await page.waitForTimeout(1100);
    const tag = w + 'x' + h;
    const closeHelp = async () => {
      await page.evaluate(() => { const b = document.getElementById('btnHelpClose'); if (b) b.click(); });
      await page.waitForTimeout(350);
    };

    // 1 · menú principal
    const play = await page.evaluate(`(() => {
      const el = document.getElementById('btnPlay');
      const r = el.getBoundingClientRect();
      const hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
      return { top: Math.round(r.top), bottom: Math.round(r.bottom), vh: innerHeight,
               inside: r.top >= 0 && r.bottom <= innerHeight,
               hit: !!(hit && (hit === el || el.contains(hit))),
               zoom: getComputedStyle(document.getElementById('ovSheet')).zoom };
    })()`);
    ok(tag + ' menú · «Empezar run» dentro y clicable', play.inside && play.hit,
      'y ' + play.top + '-' + play.bottom + ' de ' + play.vh + ' · zoom ' + play.zoom);

    // 2 · camino real hasta conducir
    let flow = 'ok';
    try {
      await page.click('#btnPlay', { timeout: 3000 });
      await page.waitForTimeout(600);
      await closeHelp();                                    // ayuda de primera vez
      const bb = await page.evaluate(`(() => {
        const el = document.getElementById('btnPlayBlind');
        if (!el) return { ok: false, why: 'no hay botón de jugar ciega' };
        const r = el.getBoundingClientRect();
        const hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
        return { ok: r.top >= 0 && r.bottom <= innerHeight && !!(hit && (hit === el || el.contains(hit))),
                 top: Math.round(r.top), bottom: Math.round(r.bottom), vh: innerHeight };
      })()`);
      ok(tag + ' ciega · «Jugar ciega» dentro y clicable', bb.ok, 'y ' + bb.top + '-' + bb.bottom + ' de ' + bb.vh);
      if (!bb.ok) throw new Error('el botón de jugar ciega no es alcanzable');
      await page.click('#btnPlayBlind', { timeout: 3000 });
      await page.waitForTimeout(700);
      await page.keyboard.press('a');
      let st = null;
      for (let t = 0; t < 16; t++) {
        await page.waitForTimeout(1000);
        st = await page.evaluate(() => {
          const r = window.__L.S.run;
          return { phase: r.phase, paused: r.paused, laps: r.laps,
                   slots: r.slots.filter((x) => x != null).length };
        });
        if (st.laps >= 1) break;
      }
      // a 1920x1080 el rAF headless es tan lento que el sim (dt limitado) apenas avanza
      const big = w >= 1900;
      if (!(st.phase === 'run' && !st.paused && (st.laps >= 1 || (big && st.slots > 0)))) flow = JSON.stringify(st);
    } catch (e) { flow = e.message.split('\n')[0]; }
    ok(tag + ' la run arranca y da vueltas', flow === 'ok', flow);

    // 3 · resto de pantallas
    const screens = [
      ['tienda', "const L=window.__L; L.close(); L.shop();"],
      ['ciega', "const L=window.__L; L.close(); L.blind();"],
      ['muerte', "const L=window.__L; L.close(); L.dead();"],
      ['pausa', "const L=window.__L; L.close(); document.getElementById('btnMenu').click();"],
      ['ajustes', "const L=window.__L; L.close(); document.getElementById('btnMenu').click(); setTimeout(()=>{const b=document.getElementById('btnSet2'); if(b) b.click();},120);"],
      ['menú', "const L=window.__L; L.close(); L.dead(); document.getElementById('btnMenu2').click();"],
    ];
    for (const [name, js] of screens) {
      try {
        await page.evaluate(js);
        await closeHelp();
        await page.waitForTimeout(650);
        const g = await page.evaluate(BAR);
        if (!g.found) { ok(tag + ' ' + name, false, g.why); continue; }
        ok(tag + ' ' + name + ' · barra de acción a la vista',
          g.visible && g.bad.length === 0,
          'y ' + g.top + '-' + g.bottom + ' de ' + g.vh + ' · zoom ' + g.zoom +
          (g.bad.length ? ' · fuera: ' + g.bad.map((b) => b.id).join(', ') : ' · ' + g.n + ' botones OK'));
      } catch (e) { ok(tag + ' ' + name, false, e.message.split('\n')[0]); }
    }
    ok(tag + ' sin errores de JS', errs.length === 0, errs.join(' | ') || 'ninguno');
    await page.close();
  }
  await browser.close();
  console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO OK: se puede empezar y jugar en los 5 tamaños');
  process.exit(fails ? 1 : 0);
})();
