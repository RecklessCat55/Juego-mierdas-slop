/* v32 · MODOS DE JUEGO (ideas E, F, G, H, I del catálogo).
   Cinco modos que cambian la restricción, no el motor:
     arch   · A la fuerza (arquetipo forzado)
     rush   · Vuelta rápida (90 s, una ciega, sin tienda)
     season · Temporada (5 circuitos, 1 ciega por circuito)
     duel   · Duelo contra Nyx (corre en paralelo)
     lab    · Laboratorio de puzles (8, build fija)
   Comprueba datos, arranque, reglas de victoria/derrota, metas, integridad de
   ids y las pantallas nuevas (selector, chapa del HUD, rejilla del Laboratorio).
   Uso: sh test/_deps.sh && PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v32.js
*/
const { chromium } = require('/tmp/node_modules/playwright');
let fails = 0;
const ok = (n, c, d) => { console.log((c ? '  ✓ ' : '  ✗ ') + n + (d ? '  → ' + d : '')); if (!c) fails++; };

(async () => {
  const browser = await chromium.launch();
  const errs = [];

  /* ================= CORE ================= */
  console.log('\n[1] seis modos, y el clásico sigue siendo el de siempre');
  const p1 = await browser.newPage({ viewport: { width: 1366, height: 768 } });
  p1.on('pageerror', (e) => errs.push('p1: ' + e.message));
  await p1.addInitScript(() => localStorage.setItem('loopler_intro', 'true'));
  await p1.goto('file:///home/user/TheLoopler.html');
  await p1.waitForTimeout(900);
  const modes = await p1.evaluate(() => window.__L.modes());
  ok('hay 6 modos y se llaman como toca', modes.length === 6 &&
    modes.map((m) => m.id).join(',') === 'classic,arch,rush,season,duel,lab', modes.map((m) => m.id).join(','));
  ok('cada modo declara su duración', modes.every((m) => /min/.test(m.largo)), modes.map((m) => m.largo).join(' · '));

  console.log('\n[2] los cinco modos arrancan con cifras sanas (ni un NaN en el HUD)');
  const sane = await p1.evaluate(() => {
    const C = window.__L.C;
    const rows = ['classic', 'arch', 'rush', 'season', 'duel'].map((m) => {
      const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: m });
      return { m, fuel: r.fuel, fuelMax: r.fuelMax, goal: r.goal, speed: r.speed, ok: [r.fuel, r.fuelMax, r.goal, r.speed, r.score].every((v) => typeof v === 'number' && isFinite(v)) };
    });
    const l = C.createLabRun('lab1');
    rows.push({ m: 'lab', fuel: l.fuel, fuelMax: l.fuelMax, goal: l.goal, speed: l.speed, ok: [l.fuel, l.fuelMax, l.goal, l.speed].every((v) => isFinite(v)) });
    return rows;
  });
  ok('combustible, meta y velocidad son números en los 6 modos', sane.every((r) => r.ok && r.fuel > 0 && r.fuelMax > 0),
    sane.map((r) => r.m + ' ' + Math.round(r.fuel) + '/' + Math.round(r.fuelMax) + ' meta ' + Math.round(r.goal)).join(' · '));
  ok('la vuelta rápida tiene depósito de sprint (' + 26 + ' vueltas de serie)',
    sane.find((r) => r.m === 'rush').fuelMax === 26, JSON.stringify(sane.find((r) => r.m === 'rush')));

  console.log('\n[2b] integridad de datos: ningún id inventado (esto petaba el kit Comercio)');
  const integ = await p1.evaluate(() => {
    const C = window.__L.C;
    const bad = [];
    for (const k of C.KITS) for (const g of k.gates) if (!C.GATE_BY_ID[g]) bad.push('kit ' + k.id + ' → puerta ' + g);
    for (const l of C.LABS) {
      if (!C.trackById(l.track)) bad.push(l.id + ' → circuito ' + l.track);
      if (!C.carById(l.car)) bad.push(l.id + ' → coche ' + l.car);
      if (!C.KIT_BY_ID[l.kit]) bad.push(l.id + ' → kit ' + l.kit);
      for (const g of l.gates) if (!C.GATE_BY_ID[g]) bad.push(l.id + ' → puerta ' + g);
      for (const c of l.cards) if (!C.CARD_BY_ID[c]) bad.push(l.id + ' → carta ' + c);
      for (const ch of l.charms) if (!C.CHARM_BY_ID[ch]) bad.push(l.id + ' → reliquia ' + ch);
      if (!(l.goal > 0)) bad.push(l.id + ' → meta ' + l.goal);
    }
    return { bad, kits: C.KITS.map((k) => k.id + ':' + k.gates.join('/')) };
  });
  ok('kits, puzles, cartas y reliquias apuntan a ids reales', integ.bad.length === 0, integ.bad.join(' | ') || integ.kits.join(' '));

  console.log('\n[3] A la fuerza: 6 arquetipos y un bonus que se gana o se pierde');
  const arch = await p1.evaluate(() => {
    const C = window.__L.C;
    const out = [];
    for (const a of C.ARCHS) {
      const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: 'arch', arch: a.id });
      // caso que lo cumple y caso que no
      r.gold = 100; r.cards = new Array(5).fill({ id: 'motor', lvl: 1 }); r.ghosts = 3; r.lapComboCount = 2;
      r.gates = r.slots.map((sl, i) => ({ uid: 900 + i, defId: 'puntos', lvl: 1 }));   // ranuras llenas
      r.speed = C.CFG.baseSpeed * 1.5;
      const onKeep = !!a.keep(r);
      r.gold = 0; r.cards = []; r.ghosts = 0; r.lapComboCount = 0; r.speed = C.CFG.baseSpeed * 0.8;
      r.gates = r.gates.slice(0, 1);            // 1 de 6 ranuras: «Lleno de puertas» se pierde
      const offKeep = !!a.keep(r);
      out.push({ id: a.id, nombre: a.nombre, onKeep, offKeep });
    }
    return { out, mult: C.CFG.archMult, picked: C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: 'arch' }).arch.id };
  });
  ok('los 6 arquetipos se cumplen y se dejan de cumplir', arch.out.length === 6 && arch.out.every((a) => a.onKeep && !a.offKeep),
    arch.out.map((a) => a.nombre + (a.onKeep ? '✓' : '✗') + (a.offKeep ? '✗' : '')).join(' '));
  ok('el bonus es ×' + arch.mult + ' y se sortea solo', arch.mult === 1.3 && !!arch.picked, 'sorteado: ' + arch.picked);

  console.log('\n[4] Vuelta rápida: el reloj corre, la meta es por circuito y se gana o se acaba');
  const rush = await p1.evaluate(() => {
    const C = window.__L.C;
    const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: 'rush' });
    const left0 = r.rush.left, goal = r.goal;
    for (let i = 0; i < 60; i++) C.step(r, 1 / 60);
    const left1 = r.rush.left;
    // forzar victoria y forzar tiempo agotado sobre dos runs limpios
    const win = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: 'rush' });
    win.scoreStage = win.goal + 1;
    for (let i = 0; i < 60 * 30 && win.phase === 'run'; i++) C.step(win, 1 / 60);
    const out = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: 'rush' });
    for (let i = 0; i < 60 * (C.CFG.rushTime + 2) && out.phase === 'run'; i++) { out.scoreStage = 0; out.score = 0; C.step(out, 1 / 60); }
    const table = C.CFG.rushGoalByTrack || {};
    return { left0, left1, goal, table, nTracks: C.TRACKS.length,
      win: win.phase, outPhase: out.phase, rushOut: !!out.rushOut, secs: C.CFG.rushTime };
  });
  ok('el reloj baja al jugar', rush.left1 < rush.left0 - 0.9, rush.left0.toFixed(1) + ' → ' + rush.left1.toFixed(1) + ' s');
  ok('llegar a la meta gana la vuelta rápida', rush.win === 'win', rush.win);
  ok('quedarse sin tiempo la termina con motivo', rush.outPhase === 'dead' && rush.rushOut, rush.outPhase);
  ok('meta propia en los ' + rush.nTracks + ' circuitos', Object.keys(rush.table).length === rush.nTracks,
    Object.values(rush.table).join(' · '));

  console.log('\n[5] Temporada: 5 circuitos distintos, la pista cambia y la build se queda');
  const season = await p1.evaluate(() => {
    const C = window.__L.C;
    const r = C.createRun({ trackId: 'gema', carId: 'escarabajo', kit: 'clasico', mode: 'season' });
    const firstTrack = r.track.id;
    const tr = r.season.tracks.slice();
    const closeLeg = () => {                  // cierra la vuelta en curso sin morir por depósito
      r.scoreStage = r.goal * 10 + 1e6;          // margen: un contrato puede subir la meta a mitad
      for (let i = 0; i < 60 * 120 && r.phase === 'run'; i++) { r.fuel = 999; r.wear = 0; C.step(r, 1 / 60); }
    };
    closeLeg();
    const phaseAfterLeg1 = r.phase;
    const cardsBefore = r.cards.length, gatesBefore = r.gates.length;
    const moved = C.advanceSeason(r);
    const leg = r.season.leg, track2 = r.track.id;
    const keptBuild = r.cards.length >= cardsBefore && r.gates.length >= gatesBefore - 1;
    // hasta el final
    let legs = 1, guard = 0;
    while (r.phase !== 'win' && r.phase !== 'dead' && guard++ < 40) {
      closeLeg();
      if (r.phase === 'shop') { legs++; C.nextStage(r); }
    }
    return { legs: C.CFG.seasonLegs, tr, uniq: new Set(tr).size, firstTrack, phaseAfterLeg1, moved, leg, track2, keptBuild,
      final: r.phase, legNow: r.season.leg, step: C.CFG.seasonStep };
  });
  ok('la temporada son ' + season.legs + ' circuitos y no se repiten', season.tr.length === season.legs && season.uniq === season.legs, season.tr.join(' · '));
  ok('el primer circuito es el que elegiste', season.firstTrack === 'gema', season.firstTrack);
  ok('ganar la ciega abre tienda (no termina la run)', season.phaseAfterLeg1 === 'shop', season.phaseAfterLeg1);
  ok('avanzar cambia de circuito y conserva la build', season.moved === true && season.track2 !== 'gema' && season.keptBuild,
    'leg ' + season.leg + ' → ' + season.track2 + ' · build ' + (season.keptBuild ? 'intacta' : 'perdida'));
  ok('la temporada termina en victoria al 5.º circuito', season.final === 'win' && season.legNow === season.legs, season.final);

  console.log('\n[6] Duelo: Nyx suma a la vez y te puede ganar la partida');
  const duel = await p1.evaluate(() => {
    const C = window.__L.C;
    const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: 'duel' });
    const n0 = r.duel.nyx, rate = r.duel.rate, k = C.CFG.duelK, start = C.CFG.duelStart;
    for (let i = 0; i < 60 * 90; i++) C.step(r, 1 / 60);
    const n1 = r.duel.nyx, laps = r.lapsStage;
    // derrota: dejamos correr con la puntuación a cero
    const lost = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico', mode: 'duel' });
    let guard = 0;
    // depósito "infinito": así la única forma de acabar es que Nyx cruce la meta
    while (lost.phase === 'run' && guard++ < 60 * 600) { lost.scoreStage = 0; lost.score = 0; lost.fuel = 999; lost.wear = 0; C.step(lost, 1 / 60); }
    return { n0, n1, rate, k, start, laps, phase: lost.phase, lostFlag: !!lost.duelLost, reason: lost.deadReason || '' };
  });
  ok('Nyx arranca con ventaja de salida (' + Math.round(duel.start * 100) + ' %)', duel.n0 > 0, duel.n0 + ' puntos de salida');
  ok('y suma cada vuelta que cierras', duel.n1 > duel.n0, duel.n0.toFixed(0) + ' → ' + duel.n1.toFixed(0) + ' en ' + duel.laps + ' vueltas');
  ok('si cruza la meta antes que tú, te elimina', duel.phase === 'dead' && duel.lostFlag, duel.reason.slice(0, 60));

  console.log('\n[7] Laboratorio: 8 puzles con build fija y meta');
  const lab = await p1.evaluate(() => {
    const C = window.__L.C;
    const rows = [];
    for (const l of C.LABS) {
      const r = C.createLabRun(l.id);
      const placed = r.slots.filter(Boolean).length;
      rows.push({ id: l.id, nombre: l.nombre, goal: l.goal, gates: l.gates.length, placed, cards: r.cards.length,
        charms: r.charms.length, fuel: r.fuel, phase: r.phase, mode: r.mode });
    }
    // una build concreta: lab2 debe tener 3 puertas y 3 colocadas
    const l2 = C.createLabRun('lab2');
    return { rows, l2: { gates: l2.gates.length, placed: l2.slots.filter(Boolean).length, goal: l2.goal } };
  });
  ok('hay 8 puzles', lab.rows.length === 8, lab.rows.map((r) => r.id).join(' '));
  ok('todos colocan su build entera en la pista', lab.rows.every((r) => r.placed === r.gates && r.gates > 0),
    lab.rows.map((r) => r.placed + '/' + r.gates).join(' · '));
  ok('todos arrancan en modo laboratorio con combustible lleno', lab.rows.every((r) => r.mode === 'lab' && r.phase === 'run' && r.fuel > 0));
  ok('las metas suben con el número de puzle', lab.rows[0].goal < lab.rows[7].goal, lab.rows.map((r) => r.goal).join(' → '));

  console.log('\n[8] las metas de los puzles se pueden batir (simulación pasiva, 4 semillas)');
  const beat = await p1.evaluate(() => {
    const C = window.__L.C;
    const out = [];
    for (const l of C.LABS) {
      let wins = 0; const N = 4;
      for (let i = 0; i < N; i++) {
        C.setSeed(1000 + i * 37);
        const r = C.createLabRun(l.id);
        let n = 0;
        while (r.phase === 'run' && n < 60 * 400) { C.step(r, 1 / 60); n++; }
        if (r.phase === 'win') wins++;
      }
      out.push({ id: l.id, wins, N });
    }
    return out;
  });
  ok('ningún puzle es imposible (≥1 de 4 sin tocar nada)', beat.every((b) => b.wins >= 1), beat.map((b) => b.id + ' ' + b.wins + '/' + b.N).join(' · '));
  ok('y ninguno se gana siempre solo… salvo el tutorial', beat[0].wins === beat[0].N && beat.slice(1).some((b) => b.wins < b.N),
    beat.map((b) => b.id + ' ' + b.wins).join(' '));

  /* ================= UI ================= */
  console.log('\n[9] menú: selector de 6 modos sin scroll');
  const menu = await p1.evaluate(() => {
    window.__L.close();
    window.__L.setMode('classic');
    const chips = [...document.querySelectorAll('.modechip')].map((b) => ({ id: b.dataset.mode, txt: b.textContent.trim(), on: b.classList.contains('on') }));
    const sheet = document.getElementById('ovSheet');
    const scroller = sheet.querySelector('.mscroll');
    return {
      chips, n: chips.length, on: (chips.find((c) => c.on) || {}).id,
      info: (document.querySelector('.modeinfo') || {}).textContent || '',
      inner: scroller ? scroller.scrollHeight - scroller.clientHeight : 0,
      zoom: sheet.style.zoom || '1',
      scrolls: document.body.scrollHeight > window.innerHeight + 2,
    };
  });
  ok('el menú pinta 6 tarjetas de modo', menu.n === 6, menu.chips.map((c) => c.id).join(' '));
  ok('la clásica viene marcada por defecto', menu.on === 'classic', menu.on);
  ok('debajo hay una línea con lo que cambia el modo', /La run de siempre/.test(menu.info), menu.info.slice(0, 70));
  ok('nada de scroll para llegar a «Empezar run»', !menu.scrolls, 'zoom ' + menu.zoom + ' · desborde interno ' + menu.inner + 'px');

  console.log('\n[10] elegir Laboratorio abre su rejilla de 8 puzles');
  const labUI = await p1.evaluate(() => {
    const chip = document.querySelector('.modechip[data-mode="lab"]');
    chip.click();
    const info = (document.querySelector('.modeinfo') || {}).textContent || '';
    const btn = document.getElementById('btnLab');
    if (!btn) return { error: 'sin botón de laboratorio', info };
    btn.click();
    const cards = [...document.querySelectorAll('.labcard')].map((b) => b.dataset.lab);
    return { info, overlay: window.__L.overlay(), cards, n: cards.length,
      list: window.__L.labList().map((l) => l.id + ':' + l.goal) };
  });
  ok('el modo Laboratorio ofrece abrir la lista', /8 puzles|Laboratorio/.test(labUI.info), (labUI.info || '').slice(0, 80));
  ok('la pantalla del Laboratorio lista los 8 puzles', labUI.n === 8 && labUI.overlay === 'lab', (labUI.cards || []).join(' '));
  ok('cada puzle muestra su meta', labUI.list && labUI.list.length === 8, (labUI.list || []).join(' '));

  console.log('\n[11] jugar un puzle: pantalla propia, HUD de modo y victoria registrada');
  const play = await p1.evaluate(async () => {
    const card = document.querySelector('.labcard[data-lab="lab2"]');
    if (card) card.click();
    const go = document.getElementById('btnLabPlay');
    if (go) go.click();
    const r = window.__L.S.run;
    const kick = (document.querySelector('.modekick') || {}).textContent || '';
    const goBtn = !!document.getElementById('btnModeGo');
    if (goBtn) document.getElementById('btnModeGo').click();
    await new Promise((res) => setTimeout(res, 260));
    const hud = document.getElementById('modeHud');
    return { mode: r.mode, lab: r.lab && r.lab.id, goal: r.goal, kick: kick.slice(0, 90), goBtn,
      overlay: window.__L.overlay(), hudTxt: hud ? hud.textContent.trim() : '', hudHidden: hud ? hud.classList.contains('hidden') : true };
  });
  ok('el puzle arranca en modo laboratorio con su meta', play.mode === 'lab' && play.lab === 'lab2', play.lab + ' · ' + play.goal);
  ok('la pantalla de puzle explica build y meta', /LABORATORIO|META/.test(play.kick), play.kick);
  ok('empezar cierra el cartel y deja la chapa del modo en el HUD', play.overlay === null && !play.hudHidden && /meta/i.test(play.hudTxt),
    'overlay ' + play.overlay + ' · hud «' + play.hudTxt + '»');

  console.log('\n[12] Vuelta rápida: reloj en el HUD y carrera contra el cronómetro');
  const rushUI = await p1.evaluate(async () => {
    window.__L.S.run = null;
    window.__L.setMode('rush');
    document.getElementById('btnPlay').click();
    const kick = (document.querySelector('.modekick') || {}).textContent || '';
    const r = window.__L.S.run;
    const go = document.getElementById('btnModeGo');
    if (go) go.click();
    await new Promise((res) => setTimeout(res, 1400));
    const hud = document.getElementById('modeHud');
    const m = window.__L.modeInfo();
    return { mode: r.mode, kick: kick.slice(0, 80), hud: hud ? hud.textContent.replace(/\s+/g, ' ').trim() : '',
      left: m.rush && m.rush.left, goal: r.goal, track: r.track.id };
  });
  ok('la vuelta rápida arranca con su cartel de 90 s', rushUI.mode === 'rush' && /VUELTA RÁPIDA/.test(rushUI.kick), rushUI.kick);
  ok('el HUD enseña el reloj corriendo', /s\b|meta/.test(rushUI.hud) && rushUI.left < 90, rushUI.hud);
  ok('la meta es la del circuito elegido', rushUI.goal > 0, rushUI.track + ' · meta ' + rushUI.goal);

  console.log('\n[13] Duelo: barra de Nyx en el HUD');
  const duelUI = await p1.evaluate(async () => {
    window.__L.S.run = null;
    window.__L.setMode('duel');
    document.getElementById('btnPlay').click();
    const go = document.getElementById('btnModeGo');
    if (go) go.click();
    await new Promise((res) => setTimeout(res, 2600));
    const hud = document.getElementById('modeHud');
    const m = window.__L.modeInfo();
    return { hud: hud ? hud.textContent.replace(/\s+/g, ' ').trim() : '', duel: m.duel, bar: !!document.querySelector('.mh-dual') };
  });
  ok('el duelo pinta la chapa de Nyx sobre la pista', /NYX/.test(duelUI.hud), duelUI.hud);
  ok('con barra doble (tú y ella)', duelUI.bar === true && !!duelUI.duel, JSON.stringify(duelUI.duel));

  console.log('\n[14] Temporada: el HUD marca circuito y la tienda avanza el mapa');
  const seasonUI = await p1.evaluate(async () => {
    window.__L.S.run = null;
    window.__L.setMode('season');
    document.getElementById('btnPlay').click();
    const go = document.getElementById('btnModeGo');
    if (go) go.click();
    await new Promise((res) => setTimeout(res, 300));
    const r = window.__L.S.run;
    const hud = document.getElementById('modeHud');
    const hud1 = hud ? hud.textContent.replace(/\s+/g, ' ').trim() : '';
    const tracks = r.season.tracks.slice();
    const t1 = r.track.id;
    // forzamos el cierre del circuito 1 por el camino de verdad
    r.scoreStage = r.goal + 1;
    for (let i = 0; i < 60 * 90 && r.phase === 'run'; i++) window.__L.C.step(r, 1 / 60);
    window.__L.shop();
    await new Promise((res) => setTimeout(res, 200));
    const shopTxt = (document.getElementById('ovSheet') || {}).textContent || '';
    const btnGo = document.getElementById('btnGo');
    if (btnGo) btnGo.click();
    await new Promise((res) => setTimeout(res, 400));
    const m = window.__L.modeInfo();
    return { hud1, tracks, t1, shopSeason: /temporada|circuito/i.test(shopTxt), leg: m.season && m.season.leg,
      trackNow: window.__L.S.run.track.id, kick: (document.querySelector('.modekick') || {}).textContent || '' };
  });
  ok('el HUD de temporada marca el circuito', /Circuito 1/.test(seasonUI.hud1), seasonUI.hud1);
  ok('la tienda habla de circuito y de lo que viene', seasonUI.shopSeason, 'ok');
  ok('al pasar de circuito avanza el contador y cambia la pista', seasonUI.leg === 2 && seasonUI.trackNow === seasonUI.tracks[1],
    'leg ' + seasonUI.leg + ' · ' + seasonUI.tracks[0] + ' → ' + seasonUI.trackNow);
  ok('la pantalla de la nueva ciega lo cuenta', /CIRCUITO 2|TEMPORADA/.test(seasonUI.kick), seasonUI.kick.slice(0, 80));

  console.log('\n[15] semilla compartible: la misma run sin red');
  const seedUI = await p1.evaluate(async () => {
    window.__L.S.run = null;
    window.__L.setMode('classic');
    const inp = window.__L.seed(424242);
    window.__L.setMode('classic');                    // el menú se repinta con la semilla puesta
    const sheet = document.querySelector('.setup-tabs .seedtab');
    const tabTxt = sheet ? sheet.textContent.trim() : '';
    // dos runs con la misma semilla deben salir iguales
    const one = () => {
      window.__L.S.run = null;
      window.__L.setMode('classic');                 // vuelve al menú con el botón a mano
      document.getElementById('btnPlay').click();
      const r = window.__L.S.run;
      return { seed: r.seed, track: r.track.id, wx: r.weather && r.weather.id, goal: r.goal,
        offers: (r.pendingOffers || {}).cards ? r.pendingOffers.cards.join(',') : null };
    };
    const a = one();
    const b = one();
    // y una semilla distinta cambia algo
    window.__L.seed(777777);
    const c = one();
    window.__L.seed(null);
    return { inp, tabTxt, a, b, c, cleared: window.__L.seed() };
  });
  ok('la semilla se guarda y se ve en el menú', seedUI.inp === 424242 && /424242/.test(seedUI.tabTxt), seedUI.tabTxt);
  ok('la run lleva su semilla escrita', seedUI.a.seed === 424242 && seedUI.b.seed === 424242, 'semilla ' + seedUI.a.seed);
  ok('misma semilla = misma run (circuito y clima)', seedUI.a.track === seedUI.b.track && seedUI.a.wx === seedUI.b.wx,
    seedUI.a.track + '/' + seedUI.a.wx + ' vs ' + seedUI.b.track + '/' + seedUI.b.wx);
  ok('otra semilla = otra run', seedUI.c.track !== seedUI.a.track || seedUI.c.wx !== seedUI.a.wx,
    seedUI.a.track + '/' + seedUI.a.wx + ' → ' + seedUI.c.track + '/' + seedUI.c.wx);
  ok('se puede volver a semilla aleatoria', seedUI.cleared.custom === null, String(seedUI.cleared.custom));

  console.log('\n[16] historial de runs: las últimas 20, con su modo');
  const hist = await p1.evaluate(async () => {
    const antes = window.__L.history().length;
    const r = window.__L.S.run;
    r.score = 12345; r.scoreStage = 4321;
    window.__L.dead();
    await new Promise((res) => setTimeout(res, 200));
    const h = window.__L.history();
    const rows = document.querySelectorAll('.histrow').length;
    window.__L.close();
    window.__L.setMode('classic');
    document.getElementById('btnProg').click();
    await new Promise((res) => setTimeout(res, 250));
    const inProg = document.querySelectorAll('.histrow').length;
    const txt = (document.querySelector('.histlist') || {}).textContent || '';
    window.__L.close();
    return { antes, n: h.length, top: h[0], rows, inProg, txt: txt.slice(0, 120) };
  });
  ok('al morir se apunta la run', hist.n === hist.antes + 1 && hist.top.score > 0, JSON.stringify(hist.top).slice(0, 90));
  ok('la run guarda modo, circuito y semilla', !!hist.top.mode && !!hist.top.tr, hist.top.mode + ' · ' + hist.top.tr);
  ok('el historial se ve en Progreso', hist.inProg > 0 && /Clásica/.test(hist.txt), hist.txt);

  console.log('\n[17] sin errores de página');
  ok('ninguna excepción en consola', errs.length === 0, errs.join(' | '));

  await browser.close();
  console.log('\n' + (fails ? '✗ ' + fails + ' fallo(s)' : '✓ TODO OK') + '\n');
  process.exit(fails ? 1 : 0);
})();
