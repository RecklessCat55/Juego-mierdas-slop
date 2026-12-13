/* shot32.js — regenera las capturas de la v32 (las que viven en docs/capturas).
 *
 * Uso:
 *   sh test/_deps.sh
 *   export PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers
 *   node test/shot32.js
 *
 * Escribe v32-*.png en test/. Después se comprimen a mano hacia docs/capturas
 * (ver docs/capturas/LEEME.md). No toca src/ ni el guardado real del usuario:
 * cada sección estrena contexto con localStorage vacío.
 */
const path = require('path');
const pw = require(process.env.PW || '/tmp/node_modules/playwright');

const FILE = 'file://' + path.resolve(__dirname, '..', '..', 'TheLoopler.html');
const OUT = __dirname;
const W = 1366, H = 768;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

let fallos = 0;
async function closeHelp(page) {
  // la ayuda «Cómo se juega» puede aparecer con ~600 ms de retraso tras arrancar:
  // se espera un poco y se cierra tantas veces como haga falta.
  for (let i = 0; i < 10; i++) {
    const closed = await page.evaluate(() => {
      const b = document.querySelector('#btnHelpClose');
      if (!b || !b.offsetParent) return false;
      b.click(); return true;
    });
    await sleep(closed ? 300 : 220);
  }
}
async function shot(page, name) {
  await page.screenshot({ path: path.join(OUT, name) });
  console.log('  · ' + name);
}
async function maybe(page, sel) {
  const ok = await page.evaluate((s) => {
    const el = document.querySelector(s);
    if (!el) return false;
    el.click();
    return true;
  }, sel);
  await sleep(250);
  return ok;
}
async function click(page, sel, what) {
  const ok = await page.evaluate((s) => {
    const el = document.querySelector(s);
    if (!el) return false;
    el.click();
    return true;
  }, sel);
  if (!ok) { fallos++; console.log('  ! falta ' + sel + (what ? ' (' + what + ')' : '')); }
  await sleep(180);
  return ok;
}
async function fresh(browser) {
  const ctx = await browser.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  const page = await ctx.newPage();
  const errs = [];
  page.on('pageerror', (e) => errs.push(String(e)));
  await page.goto(FILE);
  await page.waitForFunction(() => !!window.__L, null, { timeout: 15000 });
  await sleep(400);
  await closeHelp(page);   // primer arranque: se cierra la ayuda «Cómo se juega»
  return { ctx, page, errs };
}

(async () => {
  const browser = await pw.chromium.launch();

  /* --- menú, semilla y progreso --- */
  {
    const { ctx, page, errs } = await fresh(browser);
    await shot(page, 'v32-menu.png');
    if (await click(page, '#btnSeedTab', 'pestaña semilla')) {
      await shot(page, 'v32-semilla.png');
      await click(page, '#btnSeedBack');
    }
    if (await click(page, '#btnProg', 'pestaña progreso')) {
      await shot(page, 'v32-progreso.png');
      await click(page, '#btnProgBack');
    }
    if (errs.length) { fallos++; console.log('  ! errores: ' + errs.join(' | ')); }
    await ctx.close();
  }

  /* --- Vuelta rápida en marcha --- */
  {
    const { ctx, page, errs } = await fresh(browser);
    await click(page, '[data-mode="rush"]', 'modo rush');
    await click(page, '#btnPlay', 'empezar');
    await closeHelp(page);
    await shot(page, 'v32-rush-blind.png');    // meta por circuito + reloj de 90 s
    await maybe(page, '#btnPlayBlind');
    await maybe(page, '#btnModeGo');           // «Arrancar el cronómetro»
    await closeHelp(page);
    await sleep(3000);
    await shot(page, 'v32-rush.png');
    if (errs.length) { fallos++; console.log('  ! errores rush: ' + errs.join(' | ')); }
    await ctx.close();
  }

  /* --- Temporada: pantalla de ciega --- */
  {
    const { ctx, page, errs } = await fresh(browser);
    await click(page, '[data-mode="season"]', 'modo temporada');
    await click(page, '#btnPlay', 'empezar');
    await closeHelp(page);
    await shot(page, 'v32-season-blind.png');
    await maybe(page, '#btnPlayBlind');
    await closeHelp(page);
    await sleep(2500);
    await shot(page, 'v32-season-run.png');
    if (errs.length) { fallos++; console.log('  ! errores temporada: ' + errs.join(' | ')); }
    await ctx.close();
  }

  /* --- Duelo: ciega y carrera --- */
  {
    const { ctx, page, errs } = await fresh(browser);
    await click(page, '[data-mode="duel"]', 'modo duelo');
    await click(page, '#btnPlay', 'empezar');
    await closeHelp(page);
    await shot(page, 'v32-duel-blind.png');
    await maybe(page, '#btnPlayBlind');
    await maybe(page, '#btnModeGo');
    await closeHelp(page);
    await sleep(3000);
    await shot(page, 'v32-duel-run.png');
    if (errs.length) { fallos++; console.log('  ! errores duelo: ' + errs.join(' | ')); }
    await ctx.close();
  }

  /* --- Laboratorio: catálogo, ciega y carrera --- */
  {
    const { ctx, page, errs } = await fresh(browser);
    await click(page, '[data-mode="lab"]', 'modo laboratorio');
    if (await click(page, '#btnLab', 'abrir laboratorio')) {
      await closeHelp(page);
      await shot(page, 'v32-lab.png');
      if (await click(page, '#btnLabPlay', 'jugar puzle 1')) {
        await closeHelp(page);
        await maybe(page, '#btnPlayBlind');
        await closeHelp(page);
        await shot(page, 'v32-lab-blind.png');
        await maybe(page, '#btnModeGo');
        await closeHelp(page);
        await sleep(2500);
        await shot(page, 'v32-lab-run.png');
      }
    }
    if (errs.length) { fallos++; console.log('  ! errores laboratorio: ' + errs.join(' | ')); }
    await ctx.close();
  }

  await browser.close();
  console.log(fallos ? ('TERMINADO con ' + fallos + ' aviso(s)') : 'TERMINADO · capturas en test/');
  process.exit(0);
})().catch((e) => { console.error('FALLO', e); process.exit(1); });
