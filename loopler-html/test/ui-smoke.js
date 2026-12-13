/* Smoke test del HTML completo con jsdom (contexto canvas simulado). */
const fs = require('fs');
const path = require('path');
const { JSDOM, VirtualConsole } = require(require('path').join('/tmp/node_modules/jsdom'));

const file = path.join(__dirname, '..', '..', 'TheLoopler.html');
const html = fs.readFileSync(file, 'utf8');

const errors = [];
const vc = new VirtualConsole();
let vclock = 1000;
vc.on('jsdomError', (e) => errors.push('jsdomError: ' + e.message));
vc.on('error', (...a) => errors.push('console.error: ' + a.join(' ')));

// rAF controlado + canvas simulado, instalados ANTES de ejecutar los scripts
let rafQ = [];
const fakeCtx = new Proxy({}, {
  get(t, k) {
    if (k === 'canvas') return { width: 100, height: 100 };
    if (k === 'measureText') return () => ({ width: 10 });
    if (k === 'createRadialGradient' || k === 'createLinearGradient') return () => ({ addColorStop() {} });
    if (typeof k === 'string' && ['fillStyle', 'strokeStyle', 'lineWidth', 'font', 'globalAlpha', 'textAlign', 'textBaseline', 'lineJoin', 'lineDashOffset', 'shadowColor', 'shadowBlur'].includes(k)) return '';
    return () => {};
  },
  set() { return true; },
});
const dom = new JSDOM(html, {
  runScripts: 'dangerously', pretendToBeVisual: true, virtualConsole: vc,
  beforeParse(window) {
    window.HTMLCanvasElement.prototype.getContext = () => fakeCtx;
    window.HTMLCanvasElement.prototype.getBoundingClientRect = () => ({ left: 0, top: 0, width: 900, height: 560, right: 900, bottom: 560 });
    window.requestAnimationFrame = (cb) => { rafQ.push(cb); return rafQ.length; };
    window.cancelAnimationFrame = () => {};
    window.AudioContext = function () { throw new Error('no audio'); };
    window.performance.now = () => vclock;
  },
});
const win = dom.window;

let vnow = 1000;
function frames(n) {
  for (let i = 0; i < n; i++) {
    vnow += 16.7; vclock = vnow;
    const q = rafQ; rafQ = [];
    for (const cb of q) { try { cb(vnow); } catch (e) { errors.push('rAF: ' + e.message + '\n' + e.stack); } }
  }
}
const $ = (s) => win.document.querySelector(s);
function click(elm) { if (!elm) throw new Error('elemento no encontrado'); elm.dispatchEvent(new win.MouseEvent('click', { bubbles: true })); }

try {
  frames(2);
  const buttons = [...win.document.querySelectorAll('#ovSheet .pickable')];
  console.log('pickables en setup:', buttons.length);
  click(buttons[0]);                    // elegir circuito
  frames(2);
  const start = [...win.document.querySelectorAll('#ovSheet .btn')].find((b) => /Empezar/.test(b.textContent));
  click(start);
  frames(5);
  // pantalla de ciega
  const pb = win.document.querySelector('#btnPlayBlind');
  console.log('pantalla de ciega:', !!pb, '| cartas de ciega:', win.document.querySelectorAll('#ovSheet .blindcard').length);
  click(pb);
  frames(5);
  console.log('overlay oculto tras jugar:', $('#overlay').classList.contains('hidden'));

  // acelerar
  click([...win.document.querySelectorAll('.speedbtns button')].find((b) => b.dataset.spd === '4'));
  let shopSeen = false, safe = 0;
  while (safe++ < 4000) {
    frames(1);
    if (!$('#overlay').classList.contains('hidden') && /(superada|Jefe derrotado)/.test($('#ovSheet').textContent)) { shopSeen = true; break; }
  }
  console.log('tienda alcanzada:', shopSeen, '| etapa HUD:', $('#hStage').textContent, '| score:', $('#hScore').textContent);

  // draft + comprar puerta + auto + siguiente
  const draft = [...win.document.querySelectorAll('#ovSheet .dcard')];
  console.log('cartas de draft:', draft.length);
  click(draft[0]);
  frames(2);
  const shopItems = [...win.document.querySelectorAll('#ovSheet .sitem')];
  console.log('puertas en venta:', shopItems.length);
  click(shopItems[0]);
  frames(2);
  click([...win.document.querySelectorAll('#ovSheet .btn')].find((b) => /Siguiente ciega/.test(b.textContent)));
  frames(3);
  const pb2 = win.document.querySelector('#btnPlayBlind');
  if (pb2) click(pb2);
  frames(5);
  console.log('tras pasar etapa -> etapa HUD:', $('#hStage').textContent, '| cartas:', $('#cardCount').textContent, '| puertas chips:', win.document.querySelectorAll('#gateInv .gchip').length);

  // click en ranura del canvas
  const cv = $('#cv');
  cv.dispatchEvent(new win.MouseEvent('click', { bubbles: true, clientX: 450, clientY: 280 }));
  frames(3);

  // dejar correr hasta el fin de la run
  let dead = false;
  for (let i = 0; i < 60000 && !dead; i++) {
    frames(1);
    if (i % 5000 === 0) console.log('  frame', i, 'etapa', $('#hStage').textContent, 'overlay:', $('#overlay').classList.contains('hidden') ? '-' : $('#ovSheet').textContent.slice(0, 40));
    if (!$('#overlay').classList.contains('hidden') && /Fin de la run/.test($('#ovSheet').textContent)) dead = true;
    if (!$('#overlay').classList.contains('hidden') && /(superada|Jefe derrotado)/.test($('#ovSheet').textContent)) {
      const nb = [...win.document.querySelectorAll('#ovSheet .btn')].find((b) => /Siguiente ciega/.test(b.textContent));
      if (nb) { click(nb); frames(2); const pb3 = win.document.querySelector('#btnPlayBlind'); if (pb3) click(pb3); }
    }
  }
  console.log('llegó a fin de run:', dead);
  if (dead) {
    console.log('resumen:', [...win.document.querySelectorAll('#ovSheet .resbox')].map((b) => b.textContent).join(' | '));
    click([...win.document.querySelectorAll('#ovSheet .btn')].find((b) => /Revancha/.test(b.textContent)));
    frames(5);
    console.log('reinicio ok, etapa =', $('#hStage').textContent);
  }

  /* ---------- v6: combustible = vueltas, taller de boxes y lectura de la pared ---------- */
  {
    const L = win.__L, C = L.C;
    const run = L.start('ovalo', 'escarabajo');
    frames(3);
    const lapBase = run.lapBase, fuelMax = run.fuelMax;
    console.log('v6 · vueltas base', lapBase, '| fuelMax', fuelMax, '| barra HUD:', $('#lFuel').textContent, '| pared:', !!win.document.querySelector('#ovSheet .wall'));
    // la pared avisa en la primera ciega (estimación)
    const wallTxt = (win.document.querySelector('#ovSheet .wall') || {}).textContent || '';
    console.log('v6 · pared dice:', /estimación/i.test(wallTxt) ? 'estimación' : 'real', '| mid:', !!win.document.querySelector('#ovSheet .wall.mid'));
    if ($('#btnPlayBlind')) click($('#btnPlayBlind'));
    frames(3);
    // forzar fin de ciega para llegar a la tienda
    run.scoreStage = run.goal;
    let shop = false;
    for (let i = 0; i < 600 && !shop; i++) { frames(1); if (run.phase === 'shop') shop = true; }
    frames(4);
    const bx = win.document.querySelector('#ovSheet [data-boxes]');
    const before = run.boxes || 0, gold0 = run.gold;
    run.gold = 500;
    if (bx) click(bx);
    frames(3);
    console.log('v6 · taller de boxes:', !!bx, '| boxes', before, '->', run.boxes, '| oro', gold0, '->', Math.round(run.gold), '| extraLaps', run.extraLaps);
    console.log('v6 · vueltas en la build:', /Vueltas\/ciega/.test($('#ovSheet').textContent));
  }

  /* ---------- v5: victoria en el ante 8 + venta de cartas + modo sin fin ---------- */
  {
    const L = win.__L, C = L.C;
    const run = L.start('ovalo', 'escarabajo');
    frames(3);
    if ($('#btnPlayBlind')) click($('#btnPlayBlind'));
    frames(3);
    // colección: forzar 12 cartas para probar el tope y la venta
    const ids = C.CARDS.map((c) => c.id);
    run.cards.length = 0;
    for (let i = 0; i < 12; i++) C.addCard(run, ids[i]);
    console.log('v5 · colección forzada:', run.cards.length, '/', C.CFG.cardMax, '| extra rechazada:', C.addCard(run, ids[20]) === false);
    if (run.cards.length) {
      const before = run.cards.length;
      const got = C.sellCard(run, run.cards[0].id);
      console.log('v5 · venta devuelve ◈', got, '| quedan', run.cards.length, '(antes', before + ')');
    }
    // saltar al jefe del último ante
    const plan = C.anteBlinds(run, C.CFG.anteMax);
    const boss = plan[2];
    run.ante = C.CFG.anteMax; run.stage = C.CFG.anteMax * 3; run.blindIdx = 2;
    run.blind = boss.blind; run.boss = boss.boss; run.stageMod = boss.modDef || run.stageMod;
    run.goal = 1; run.scoreStage = 0; run.phase = 'run';
    let won = false;
    for (let i = 0; i < 3000 && !won; i++) {
      frames(1);
      if (run.phase === 'win') won = true;
    }
    frames(3);
    console.log('v5 · fase win:', won, '| overlay:', L.overlay(), '| banner:', /Run completada/.test($('#ovSheet').textContent), '| botón sin fin:', !!$('#btnWinEndless'));
    if ($('#btnWinEndless')) {
      click($('#btnWinEndless'));
      frames(4);
      console.log('v5 · sin fin -> endless:', run.endless === true, '| fase:', run.phase, '| HUD:', $('#hStage').textContent, '| overlay:', L.overlay());
      // pasar por la tienda del modo sin fin y comprobar el aviso en la pantalla de ciega
      const nb = [...win.document.querySelectorAll('#ovSheet .btn')].find((b) => /Siguiente ciega/.test(b.textContent));
      if (nb) { click(nb); frames(4); }
      console.log('v5 · ciega sin fin:', L.overlay(), '| ante HUD:', $('#hStage').textContent, '| aviso sin fin:', /Modo sin fin/.test($('#ovSheet').textContent));
      const pbe = $('#btnPlayBlind');
      if (pbe) click(pbe);
      frames(120);
      console.log('v5 · jugando sin fin:', run.phase, '| vueltas:', run.laps);
    }
  }
} catch (e) {
  errors.push('TEST: ' + e.message + '\n' + e.stack);
}

console.log('\n--- errores (' + errors.length + ') ---');
errors.slice(0, 8).forEach((e) => console.log(e));
process.exit(errors.length ? 1 : 0);
