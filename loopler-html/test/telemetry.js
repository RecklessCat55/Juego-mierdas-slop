/* Run instrumentada: juega una partida completa con un jugador "humano razonable"
   y registra todo lo que hace falta para analizar el diseño:
   - por ciega: meta, vueltas gastadas, combustible/desgaste al empezar y al acabar,
     puntuación de cada vuelta, sobrepaso de meta, combos activos
   - por tienda: oro disponible, oro gastado, qué se compra, qué se queda sin comprar
   Devuelve el log en JSON para analizarlo. */
const C = require('../src/core.js');
const fs = require('fs');

const SCOREY = ['motor', 'interes', 'amplificador', 'mult_puerta', 'chispa', 'lucido', 'hito',
  'apuesta', 'rele', 'afinidad', 'condensador', 'fantasmal', 'legado', 'doble'];
const GOOD_GATES = ['mult', 'puntos', 'cadena', 'eco', 'dorada', 'derrape', 'riesgo', 'comodin', 'reflejo', 'onda'];
const SURVIVE_GATES = ['fuel', 'taller', 'freno', 'ancla'];
const SURVIVE_CARDS = ['deposito', 'refrigeracion', 'mecanico', 'seguro', 'tanque', 'radiador'];

function comboScore(seq) {
  const cs = C.evalCombos(seq);
  const ms = cs.map((c) => c.mult || 1).sort((a, b) => b - a);
  let m = 1;
  ms.forEach((x, i) => { m += (x - 1) * Math.pow(0.6, i); });
  return m + cs.length * 0.01;
}
function place(r) {
  const free = r.gates.filter((g) => !r.slots.includes(g.uid));
  for (let i = 0; i < r.slots.length && free.length; i++) if (r.slots[i] === null) r.slots[i] = free.shift().uid;
  const defOf = (uid) => (uid == null ? null : (r.gates.find((g) => g.uid === uid) || {}).defId);
  let best = comboScore(r.slots.map(defOf).filter(Boolean));
  for (let it = 0; it < 60; it++) {
    let improved = false;
    for (let i = 0; i < r.slots.length; i++) for (let j = i + 1; j < r.slots.length; j++) {
      if (r.slots[i] === null && r.slots[j] === null) continue;
      const t = r.slots[i]; r.slots[i] = r.slots[j]; r.slots[j] = t;
      const v = comboScore(r.slots.map(defOf).filter(Boolean));
      if (v > best + 1e-9) { best = v; improved = true; }
      else { const t2 = r.slots[i]; r.slots[i] = r.slots[j]; r.slots[j] = t2; }
    }
    if (!improved) break;
  }
}

// v6: el combustible son vueltas. ¿Me faltan vueltas para la próxima ciega?
function lapsShort(r) {
  const ppl = Math.max(1, r.totLapScore || 0);
  const laps = Math.round(Math.max(1, r.lapBase || 12) * ((r.stats && r.stats.fuelMaxMult) || 1));
  const need = (r.goal || 0) / ppl;
  return need > laps * 0.9;
}
function shouldSurvive(r) {
  const st = r.stats || {};
  const wearLaps = (C.CFG.wearMax - r.wear) / Math.max(0.05, st.wearPerLap || 1);
  return wearLaps < 4 || lapsShort(r);
}

function shop(r, log) {
  const off = r.pendingOffers;
  const rec = { oro: Math.round(r.gold), compras: [], oroGastado: 0, sinUsar: 0, ofertas: {},
    sobrevivir: shouldSurvive(r) };
  const gold0 = r.gold;
  if (off) rec.ofertas = { cartas: off.cards.slice(), reliquia: off.charm, puertas: off.gates.map((g) => g.id) };
  const survive = rec.sobrevivir;
  // 1) draft gratis
  if (off && !off.taken) {
    const needLaps = lapsShort(r);
    const rank = (id) => (needLaps && SURVIVE_CARDS.includes(id) ? 22 : SCOREY.includes(id) ? 10 : 4);
    const pick = off.cards.slice().sort((a, b) => rank(b) - rank(a))[0];
    if (pick) {
      if (r.cards.length >= C.CFG.cardMax) {
        const worst = r.cards.slice().sort((a, b) => rank(a.id) - rank(b.id))[0];
        if (rank(pick) > rank(worst.id)) C.sellCard(r, worst.id);
      }
      if (C.addCard(r, pick)) rec.compras.push('draft:' + pick);
      off.taken = true;
    }
  }
  // 2) reliquia
  if (off && off.charm && r.charms.length < C.CFG.charmMax) {
    const d = C.CHARM_BY_ID[off.charm];
    if (d && r.gold >= d.precio) { r.gold -= d.precio; C.addCharm(r, d.id); off.charm = null; rec.compras.push('reliquia:' + d.id); }
  }
  // 3) puertas: sobrevivir primero si aprieta
  const empty = () => r.slots.filter((s) => s === null).length;
  const spare = () => r.gates.filter((g) => !r.slots.includes(g.uid)).length;
  let guard = 0;
  while (empty() > spare() && guard++ < 8) {
    const short = lapsShort(r);
    const list = short ? SURVIVE_GATES.concat(GOOD_GATES) : (survive ? SURVIVE_GATES.concat(GOOD_GATES) : GOOD_GATES);
    let bought = false;
    for (const id of list) {
      const def = C.GATE_BY_ID[id];
      if (def && r.gold >= def.precio) { C.buyGate(r, id); rec.compras.push('puerta:' + id); bought = true; break; }
    }
    if (!bought) break;
  }
  // 4) mejoras
  let g2 = 0;
  while (r.gold > 60 && g2++ < 40) {
    const gates = r.gates.filter((x) => x.lvl < C.CFG.gateMaxLvl && GOOD_GATES.includes(x.defId))
      .sort((a, b) => a.lvl - b.lvl);
    const gate = gates[0];
    if (gate && C.CFG.gateUpPrice(gate.lvl) <= r.gold) { C.upgradeGate(r, gate.uid); rec.compras.push('up_puerta:' + gate.defId + '>' + gate.lvl); continue; }
    const card = r.cards.filter((c) => c.lvl < C.CFG.cardMaxLvl).sort((a, b) => a.lvl - b.lvl)[0];
    if (card && C.CFG.cardUpPrice(card.lvl) <= r.gold) { C.upgradeCard(r, card.id); rec.compras.push('up_carta:' + card.id + '>' + card.lvl); continue; }
    break;
  }
  // taller de boxes: si faltan vueltas, o si me sobra el oro a final de run
  const wantBoxes = () => lapsShort(r) || (r.gold > 900 && (r.boxes || 0) < C.CFG.maxBoxes);
  while (wantBoxes() && (r.boxes || 0) < C.CFG.maxBoxes && C.buyBoxes(r)) {
    rec.compras.push('boxes>' + r.boxes);
  }
  place(r);
  rec.oroGastado = Math.round(gold0 - r.gold);
  rec.sinUsar = Math.round(r.gold);
  log.push(rec);
}

function playOnce(trackId, carId, kit) {
  const r = C.createRun({ trackId, carId, kit });
  const log = { track: trackId, car: carId, kit, stages: [], shops: [], notas: [] };
  let steps = 0, lastStage = -1, stageMark = null;
  const snap = () => ({
    fuel: r.fuel, wear: r.wear, gold: r.gold, combo: r.comboMult, mult: r.stageMult,
    score: r.scoreStage, laps: r.lapsStage,
  });
  while (steps < 60 * 60 * 120 && r.phase !== 'dead' && r.phase !== 'win') {
    // inicio de ciega -> abrir registro
    if (r.phase === 'run' && stageMark === null) {
      stageMark = { ante: r.ante, stage: r.stage, ciega: r.blind.nombre, jefe: r.boss ? r.boss.nombre : null,
        ambiente: r.stageMod && r.stageMod.id !== 'nada' ? r.stageMod.nombre : null,
        meta: Math.round(r.goal), fuel0: Math.round(r.fuel), wear0: Math.round(r.wear),
        oro0: Math.round(r.gold), cartas: r.cards.length, puertas: r.gates.length,
        combos: C.evalCombos(r.slots.map((u) => (u == null ? null : (r.gates.find((g) => g.uid === u) || {}).defId)).filter(Boolean)).map((c) => c.nombre),
        stats: { score: +(r.stats.scoreMult || 1).toFixed(2), gold: +(r.stats.goldMult || 1).toFixed(2), gate: +(r.stats.gatePow || 1).toFixed(2), wear: +(r.stats.wearPerLap || 0).toFixed(2) },
        vueltas: [], t: steps / 60, spread: 0 };
    }
    C.step(r, 1 / 60);
    steps++;
    if (stageMark && r.phase === 'run') {
      // registrar cada vuelta completada
      const n = r.lapsStage;
      if (n > stageMark.vueltas.length) {
        stageMark.vueltas.push({ i: n, pts: Math.round(r.totLapScore), oro: Math.round(r.totLapGold), fuel: Math.round(r.fuel), wear: Math.round(r.wear) });
      }
    }
    if (r.phase === 'shop' || r.phase === 'win' || r.phase === 'dead') {
      if (stageMark) {
        stageMark.metaFin = Math.round(r.goal);
        stageMark.scoreFin = Math.round(r.scoreStage);
        stageMark.sobrepaso = +(r.scoreStage / r.goal).toFixed(2);
        stageMark.fuel1 = Math.round(r.fuel);
        stageMark.wear1 = Math.round(r.wear);
        stageMark.oroGanado = Math.round(r.goldEarned);
        stageMark.oro1 = Math.round(r.gold);
        stageMark.vueltasTot = r.lapsStage;
        stageMark.seg = +((steps / 60) - stageMark.t).toFixed(1);
        stageMark.res = r.phase;
        log.stages.push(stageMark);
        stageMark = null;
      }
      if (r.phase === 'shop') { shop(r, log.shops); C.nextStage(r); }
    }
    if (r.phase === 'dead') {
      log.notas.push('MUERTE en ante ' + r.ante + ' · ' + (r.deathReason || '?'));
    }
  }
  log.final = { fase: r.phase, ante: r.ante, stage: r.stage, score: Math.round(r.score),
    oro: Math.round(r.gold), oroTotal: Math.round(r.goldEarned), vueltas: r.laps,
    cartas: r.cards.length, reliquias: r.charms.length, seg: Math.round(steps / 60),
    subidas: r.stat && r.stat.ups ? r.stat.ups : 0 };
  return log;
}

if (require.main === module) {
  const track = process.env.T || 'ovalo', car = process.env.CAR || 'escarabajo', kit = process.env.KIT || 'clasico';
  const log = playOnce(track, car, kit);
  fs.writeFileSync('/tmp/telemetry.json', JSON.stringify(log, null, 1));
  console.log(`=== RUN ${track} / ${car} / kit ${kit} ===`);
  console.log('ante ciega  meta      v  sobrepaso  fuel  wear  oro  seg  combos');
  for (const s of log.stages) {
    console.log(String(s.ante).padStart(3), String(s.ciega).padEnd(14),
      String(s.meta).padStart(9), String(s.vueltasTot).padStart(3),
      String(s.sobrepaso).padStart(9), (s.fuel0 + '>' + s.fuel1).padStart(8),
      (s.wear0 + '>' + s.wear1).padStart(8), String(s.oro1).padStart(5),
      String(s.seg).padStart(6), ' ', s.combos.join('+') || '-');
  }
  console.log('\n=== TIENDAS ===');
  for (const s of log.shops) {
    console.log('oro', s.oro, '| gastó', s.oroGastado, '| queda', s.sinUsar, '|', s.compras.join(', ') || 'NADA', s.sobrevivir ? '[modo supervivencia]' : '');
  }
  console.log('\nFINAL', JSON.stringify(log.final));
  log.notas.forEach((n) => console.log(n));
}
module.exports = { playOnce };
