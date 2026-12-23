/* Pruebas del motor. node test/core.js  → sale con código 1 si algo falla. */
const C = require('../src/core.js');
const { playRun, shopListo, shopTorpe } = require('./balance.js');
let fails = 0;
function ok(cond, msg) { if (cond) console.log('  ok  ' + msg); else { fails++; console.log('  FALLO  ' + msg); } }

console.log('Semilla y determinismo');
{
  const a = C.createRun({ seed: 99, kit: 'clasica' }), b = C.createRun({ seed: 99, kit: 'clasica' });
  ok(JSON.stringify(a.next) === JSON.stringify(b.next), 'misma semilla → mismo primer duelo');
  const da = C.simulate(a, 1.0, 0.87), db = C.simulate(b, 1.0, 0.87);
  ok(da.dealt === db.dealt && da.t === db.t, 'misma semilla + mismo lanzamiento → mismo duelo exacto');
  const hit = da.bestClashDetail;
  const rebuilt = hit && hit.fuerza * hit.multi * hit.impact * hit.contact * hit.body * hit.weather;
  ok(hit && Math.abs(rebuilt - hit.dmg) < 1e-8, 'el prototipo del desglose reconstruye el daño real del mejor choque');
  C.finishDuel(a, da); C.finishDuel(b, db);
  ok(JSON.stringify(a.shop) === JSON.stringify(b.shop), 'misma semilla → misma tienda');
  const st = C.rngState(); const x = C.rnd01(); C.rngRestore(st);
  ok(x === C.rnd01(), 'el estado del azar se guarda y se restaura');
}

console.log('Guardado');
{
  const r = C.createRun({ seed: 5, kit: 'brava' });
  const d = C.simulate(r); C.finishDuel(r, d);
  const copy = JSON.parse(JSON.stringify(r));
  ok(copy.stage === r.stage && copy.gold === r.gold && Array.isArray(copy.stickers), 'la run es JSON puro (sin funciones ni ciclos)');
  ok(JSON.stringify(r).length < 4000, 'la run guardada ocupa menos de 4 KB (' + JSON.stringify(r).length + ' B)');
  const preSave = { v: 1, run: r, rng: C.rngState(), phase: 'pre' };
  ok(C.isValidRunState(r) && C.isResumableSave(preSave), 'acepta una run válida guardada antes del duelo');
  const extraSlots = C.createRun({ seed: 27, kit: 'clasica' });
  for (let i = 0; i < 3; i++) { extraSlots.loot = ['contrapeso']; C.takeLoot(extraSlots, 0); }
  ok(extraSlots.slots === 8 && C.isValidRunState(extraSlots), 'acepta ranuras extra legítimas otorgadas por botines Contrapeso acumulados');
  const forgedSlots = JSON.parse(JSON.stringify(extraSlots)); forgedSlots.boons = []; 
  ok(!C.isValidRunState(forgedSlots), 'no permite ranuras sobre el máximo sin botines que las justifiquen');
  C.makeShop(r);
  const shopSave = { v: 1, run: r, rng: C.rngState(), phase: 'shop' };
  ok(C.isResumableSave(shopSave), 'acepta una run válida guardada en el taller');
  const malformed = { v: 1, run: {}, rng: { seed: null, state: 0 }, phase: 'pre' };
  const snapshot = JSON.stringify(malformed);
  ok(!C.isResumableSave(malformed) && snapshot === JSON.stringify(malformed), 'rechaza datos incompletos sin borrarlos ni mutarlos');
  const brokenShop = JSON.parse(JSON.stringify(shopSave)); brokenShop.run.shop.stickers = null;
  const unknownOffer = JSON.parse(JSON.stringify(shopSave)); unknownOffer.run.shop.stickers[0].id = 'not-a-sticker';
  ok(!C.isResumableSave(brokenShop) && !C.isResumableSave(unknownOffer), 'rechaza tiendas truncadas o con ofertas desconocidas');
}

console.log('Contratos opcionales de Nyx');
{
  const r = C.createRun({ seed: 71, kit: 'clasica' });
  const offers = C.contractOffers(r);
  ok(offers.length === 3 && offers.every((o) => o.reward > 0), 'se ofrecen tres objetivos con premio');
  const later = Object.assign({}, r, { stage: 4 });
  const rotation = C.contractOffers(later);
  ok(rotation.length === 3 && new Set(rotation.map((o) => o.id)).size === 3 && JSON.stringify(rotation) === JSON.stringify(C.contractOffers(later)), 'las ofertas rotan de forma determinista y sin duplicados');
  const gold0 = r.gold;
  r.contract = { id: 'perfect', reward: offers[0].reward, stage: r.stage };
  const paid = C.resolveContract(r, { perfect: true, t: 12, P: { giro: 10, giroMax: 100 } }, true);
  ok(paid.success && paid.reward === offers[0].reward && r.gold === gold0 + paid.reward, 'lanzamiento perfecto paga el oro prometido');
  r.contract = { id: 'swift', reward: 6, stage: r.stage };
  const missed = C.resolveContract(r, { perfect: false, t: 25, P: { giro: 10, giroMax: 100 } }, true);
  ok(!missed.success && missed.reward === 0 && r.contract === null, 'fallar el objetivo no castiga ni deja contrato colgado');
  r.contract = { id: 'reserve', reward: 8, stage: r.stage };
  const loss = C.resolveContract(r, { perfect: false, t: 10, P: { giro: 80, giroMax: 100 } }, false);
  ok(!loss.success && loss.reward === 0, 'perder el duelo nunca paga el contrato');
  const checks = [
    ['streak', { bestRacha: 8 }, true], ['wall', { src: { muro: 1 } }, true],
    ['counter', { counter: true }, true], ['streak', { bestRacha: 7 }, false],
  ];
  const all = checks.every(([id, duel, expected]) => {
    r.contract = { id, reward: 7 }; return C.resolveContract(r, Object.assign({ t: 10, P: { giro: 50, giroMax: 100 } }, duel), true).success === expected;
  });
  ok(all, 'los objetivos de racha, muro y contramedida se evalúan con el umbral correcto');
}

console.log('Vista previa de tienda');
{
  const r = C.createRun({ seed: 13 }); C.makeShop(r);
  const sticker = C.shopPreview(r, 'sticker', 0), piece = C.shopPreview(r, 'piece', 0);
  const snapshot = JSON.stringify(r);
  ok(sticker && piece && Number.isFinite(sticker.before.power) && Number.isFinite(piece.after.spin), 'proyecta pegatinas y piezas sin valores inválidos');
  ok(snapshot === JSON.stringify(r), 'la vista previa no modifica la run ni consume recursos');
  const all = r.shop.stickers.map((_, i) => C.shopPreview(r, 'sticker', i)).concat(r.shop.pieces.map((_, i) => C.shopPreview(r, 'piece', i)));
  const flags = all.every((q) => q && q.changed === ['force', 'multi', 'spin'].some((k) => Math.abs(q.before[k] - q.after[k]) > 0.001));
  ok(flags, 'marca cualquier variación visible aunque fuerza y multi se compensen');
  ok(C.shopPreview(r, 'sticker', 999) === null, 'rechaza ofertas inexistentes');
}

console.log('Libro de cuentas y guardados');
{
  const r = C.createRun({ seed: 4821, kit: 'clasica' });
  r.contract = { id: 'reserve', reward: 8, stage: 0 };
  const duel = C.simulate(r, 0, 0.87), result = C.finishDuel(r, duel);
  const contract = C.resolveContract(r, duel, result.win);
  const bought = C.buySticker(r, 0), sold = bought && C.sellSticker(r, 0);
  const rerolled = C.reroll(r), upgraded = C.upgrade(r, 'punta');
  r.contract = { id: 'reserve', reward: 20, stage: r.stage };
  const bonusContract = C.resolveContract(r, { P: { giro: 1, giroMax: 1 } }, true);
  const boughtPiece = C.buyPiece(r, 0), boughtSlot = C.buySlot(r);
  const wallet = C.createRun({ seed: 33 }); wallet.loot = ['cartera']; C.takeLoot(wallet, 0);
  ok(duel.win && contract.success && contract.reward === 8 && bonusContract.reward === 20, 'el caso de cuenta registra el pago del duelo y los contratos');
  ok(bought && sold && rerolled && upgraded && boughtPiece && boughtSlot, 'registra piezas, pegatinas, venta, cambio de ofertas, mejora y hueco con acciones reales');
  ok(wallet.ledger.in - wallet.ledger.out === wallet.gold && wallet.ledger.entries.some((e) => e[1] === 'cartera' && e[2] === 18), 'el botín Cartera también entra en el libro');
  const wagerSticker = C.createRun({ seed: 1, kit: 'clasica' });
  wagerSticker.stickers.push({ id: 'apuesta', n: 0 }, { id: 'hucha', n: 0 });
  const wagerDuel = C.simulate(wagerSticker, 1.2, 0.87);
  const wagerResult = C.finishDuel(wagerSticker, wagerDuel);
  ok(wagerResult.win && wagerSticker.ledger.entries.some((e) => e[1] === 'apuesta') && C.isValidRunState(wagerSticker), 'los ingresos de las pegatinas Apuesta y Hucha son categorías válidas para guardar/reanudar');
  ok(r.ledger.in - r.ledger.out === r.gold, 'entradas menos salidas reconcilian exactamente con el saldo');
  ok(r.ledger.entries.some((e) => e[1] === 'contrato' && e[0] === 0) && r.ledger.entries.some((e) => e[1] === 'sticker' && e[2] < 0) && r.ledger.entries.some((e) => e[1] === 'venta' && e[2] > 0), 'el libro conserva categoría y duelo de cada movimiento');
  const legacy = JSON.parse(JSON.stringify(r)); delete legacy.ledger;
  ok(C.isValidRunState(legacy), 'acepta guardados previos que todavía no tienen libro de cuentas');
  legacy.gold = 20; legacy.contract = { id: 'reserve', reward: 3, stage: legacy.stage };
  C.resolveContract(legacy, { P: { giro: 1, giroMax: 1 } }, true);
  ok(legacy.ledger.in - legacy.ledger.out === legacy.gold && legacy.ledger.entries[0][1] === 'opening', 'al actualizar un guardado antiguo, toma el saldo previo como apertura sin duplicarlo');
  const broken = JSON.parse(JSON.stringify(r)); broken.ledger.entries[0][1] = 'unknown';
  ok(!C.isValidRunState(broken), 'rechaza categorías de libro corruptas');
  const compact = C.createRun({ seed: 19 });
  for (let i = 0; i < 40; i++) { compact.contract = { id: 'reserve', reward: 1, stage: i }; C.resolveContract(compact, { P: { giro: 1, giroMax: 1 } }, true); }
  ok(compact.ledger.entries.length === 32 && compact.ledger.in - compact.ledger.out === compact.gold && JSON.stringify(compact).length < 4000, 'limita el historial a 32 filas sin perder totales ni superar 4 KB');
}

console.log('Todo el contenido funciona');
{
  let threw = null;
  for (const s of C.STICKERS) {
    try {
      const r = C.createRun({ seed: 1 });
      r.stickers.push({ id: s.id, n: 0 }); r.gold = 30;
      const d = C.simulate(r); C.finishDuel(r, d);
    } catch (e) { threw = s.id + ': ' + e.message; break; }
  }
  ok(!threw, 'las ' + C.STICKERS.length + ' pegatinas juegan un duelo sin romper' + (threw ? ' → ' + threw : ''));
  threw = null;
  for (const p of C.PIECES) {
    try { const r = C.createRun({ seed: 2 }); r.pieces[p.slot] = p.id; r.lv[p.slot] = 5; C.simulate(r); } catch (e) { threw = p.id + ': ' + e.message; break; }
  }
  ok(!threw, 'las ' + C.PIECES.length + ' piezas a nivel 5 juegan sin romper' + (threw ? ' → ' + threw : ''));
  threw = null;
  for (const b of C.BOONS) {
    try { const r = C.createRun({ seed: 3 }); r.loot = [b.id]; C.takeLoot(r, 0); C.simulate(r); } catch (e) { threw = b.id + ': ' + e.message; break; }
  }
  ok(!threw, 'los ' + C.BOONS.length + ' botines funcionan' + (threw ? ' → ' + threw : ''));
  // todos los jefes, climas y estadios
  threw = null;
  for (const top of C.BOSSES.concat([C.FINAL], C.NYX_TOPS)) for (const w of C.WEATHERS) for (const a of C.ARENAS) {
    try {
      const r = C.createRun({ seed: 4 });
      Object.assign(r.next, { top: top.id, wx: w.id, arena: a.id, goal: 300, boss: !!top.rule, final: top.id === 'nyx' });
      const d = C.simulate(r);
      if (!(d.t > 0 && d.t <= C.CFG.maxTime + 0.01) || !isFinite(d.dealt)) throw new Error('duelo raro t=' + d.t);
    } catch (e) { threw = top.id + '/' + w.id + '/' + a.id + ': ' + e.message; break; }
  }
  ok(!threw, 'cada peonza de Nyx × clima × estadio termina (' + (C.BOSSES.length + 1 + C.NYX_TOPS.length) * C.WEATHERS.length * C.ARENAS.length + ' combinaciones)' + (threw ? ' → ' + threw : ''));
}

console.log('Reglas');
{
  let ext = 0, extBoss = 0;
  for (let s = 0; s < 400; s++) {
    const r = C.createRun({ seed: s });
    for (let st = 0; st < 21; st++) {
      r.stage = st; const i = C.rollDuel(r);
      if (C.WEATHER_BY_ID[i.wx].ext) { ext++; if (i.boss) extBoss++; }
    }
  }
  ok(ext > 0 && ext === extBoss, 'los climas extremos sólo salen en jefes (' + ext + ' vistos)');
  const r = C.createRun({ seed: 8 });
  r.hab = { n: 4, crit: 3.2, racha: 0.2, roce: 0, muro: 0.2, recup: 0, oro: 0 }; r.stage = 4;
  const rd = C.nyxRead(r);
  ok(rd && rd.habit === 'crit', 'Nyx lee la muleta dominante (críticos)');
  r.nyxLast = 'crit';
  ok(C.nyxRead(r) === null, 'Nyx no repite la misma contramedida dos duelos seguidos');
  const sell = C.createRun({ seed: 1 }); sell.stickers.push({ id: 'tiza', n: 0 }); const g0 = sell.gold;
  C.sellSticker(sell, 0);
  ok(sell.gold === g0 + 2, 'vender devuelve la mitad del precio');
}

console.log('Balance (bots, 60 runs por caso)');
{
  const LOOT = ['temple', 'filo', 'pulso', 'engrase', 'rodamiento', 'contrapeso', 'cicatriz', 'cartera'];
  const wr = (bot) => { let w = 0; for (let i = 0; i < 60; i++) if (playRun(bot, 9000 + i).run.won) w++; return w / 60; };
  const listo = wr({ shop: shopListo, loot: LOOT, power: 0.87, kit: 'clasica' });
  const brava = wr({ shop: shopListo, loot: LOOT, power: 0.87, kit: 'brava' });
  const pesada = wr({ shop: shopListo, loot: LOOT, power: 0.87, kit: 'pesada' });
  const torpe = wr({ shop: shopTorpe, power: 0.5, kit: 'clasica' });
  ok(listo >= 0.25 && listo <= 0.75, 'La Clásica: bot competente entre 25–75 % (' + Math.round(listo * 100) + ' %)');
  ok(brava >= 0.20 && brava <= 0.75, 'La Brava: bot competente entre 20–75 % (' + Math.round(brava * 100) + ' %)');
  ok(pesada >= 0.15 && pesada <= 0.75, 'La Pesada: bot competente entre 15–75 % (' + Math.round(pesada * 100) + ' %)');
  ok(torpe <= 0.05, 'bot torpe con La Clásica casi nunca gana (' + Math.round(torpe * 100) + ' %)');
}

console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO EN VERDE');
process.exit(fails ? 1 : 0);
