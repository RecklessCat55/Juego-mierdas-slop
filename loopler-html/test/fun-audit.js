/* v21 · AUDITORÍA DE DIVERSIÓN (datos, no opiniones)
   Mide las tres cosas que deciden si un roguelike de construcción es divertido:

   1. SORPRESA: si la previsión de la pantalla de ciega ("haces X, necesitas Y")
      siempre acierta, la carrera es un trámite, no una resolución.
   2. DENSIDAD DE DECISIÓN: segundos pilotando entre dos tiendas, decisiones
      reales por tienda y si el oro permite elegir o solo comprar.
   3. VARIEDAD: qué se compra de verdad (y qué no se compra nunca).

   Uso:  node test/fun-audit.js [N]
*/
const C = require('../src/core.js');
const { shopSmart } = require('./exploit.js');

const COMBS = [
  ['ovalo', 'escarabajo'], ['ocho', 'cometa'], ['gema', 'rayo'], ['trebol', 'dado'],
  ['ciclone', 'cometa'], ['infinito', 'espectro'], ['corazon', 'cisterna'], ['nudo', 'cohete'],
];
const N = +(process.argv[2] || 3);

const price = (run, off) => {
  const out = [];
  for (const id of off.cards) { const d = C.CARD_BY_ID[id]; if (d) out.push({ kind: 'carta', id, p: run.cards.find((c) => c.id === id) ? 0 : (d.precio || 40) }); }
  for (const id of off.gates) { const d = C.GATE_BY_ID[id]; if (d) out.push({ kind: 'puerta', id, p: d.precio || 40 }); }
  if (off.charm && C.CHARM_BY_ID[off.charm]) out.push({ kind: 'reliquia', id: off.charm, p: C.CHARM_BY_ID[off.charm].precio || 80 });
  return out;
};

function playOne(trackId, carId) {
  const r = C.createRun({ trackId, carId, kit: 'clasico' });
  const blinds = [], shops = [];
  let steps = 0, mark = null;
  while (steps < 60 * 60 * 150 && r.phase !== 'dead' && r.phase !== 'win') {
    if (r.phase === 'run' && !mark) {
      mark = { ante: r.ante, goal: r.goal, blind: r.blind.id, laps0: r.lapsStage, s0: steps,
        pred: null, cleared: false, fuel0: r.fuel, wear0: r.wear };
    }
    C.step(r, 1 / 60); steps++;
    if (r.scoreStage >= r.goal) mark && (mark.cleared = true);
    // previsión idéntica a la de la pantalla de ciega, tomada tras la 1ª vuelta
    if (mark && mark.pred === null && r.lapsStage >= 1) {
      const lapsAvail = Math.max(1, Math.round(((C.CFG.laps[r.blind.id] || C.CFG.fuelMax) + (r.extraLaps || 0)) * ((r.stats && r.stats.fuelMaxMult) || 1)));
      const ppl = Math.max(1, Math.round(r.totLapScore || 0));
      const need = Math.ceil(r.goal / lapsAvail);
      mark.pred = ppl >= need;
      mark.ppl = ppl; mark.need = need; mark.lapsAvail = lapsAvail;
    }
    if (r.phase === 'shop' || r.phase === 'dead' || r.phase === 'win') {
      if (mark) {
        mark.laps = r.lapsStage;
        mark.sec = (steps - mark.s0) / 60;
        mark.wx = (r.weather && r.weather.id) || 'despejado';
        mark.res = r.phase;
        mark.died = r.phase === 'dead';
        mark.score = r.scoreStage;
        mark.fuelEnd = r.fuel / r.fuelMax;
        mark.wearEnd = r.wear / C.CFG.wearMax;
        mark.reason = r.deadReason || '';
        mark.mod = (r.stageMod && r.stageMod.id) || 'nada';
        blinds.push(mark); mark = null;
      }
      if (r.phase === 'shop') {
        const off = r.pendingOffers || (r.pendingOffers = C.makeOffers(r));
        const opts = price(r, off);
        const affordable = opts.filter((o) => o.p <= r.gold).length;
        const g0 = r.gold, c0 = r.cards.length, gt0 = r.gates.length;
        shopSmart(r);
        shops.push({ ante: r.ante, gold: g0, affordable, nOpts: opts.length, full: r.gates.length >= C.gateCapacity(r), gN: r.gates.length, cap: C.gateCapacity(r),
          bought: (r.cards.length - c0) + (r.gates.length - gt0), left: r.gold });
        C.nextStage(r);
      }
    }
  }
  return { r, blinds, shops };
}

const all = [];
for (const [t, c] of COMBS) for (let i = 0; i < N; i++) all.push(playOne(t, c));

const avg = (a) => a.reduce((x, y) => x + y, 0) / Math.max(1, a.length);
const pct = (x) => (100 * x).toFixed(0) + ' %';

const wins = all.filter((x) => x.r.phase === 'win').length;
const blinds = all.flatMap((x) => x.blinds);
const shops = all.flatMap((x) => x.shops);
const withPred = blinds.filter((b) => b.pred !== null);

console.log(`\nruns ${all.length} · victorias ${wins} (${pct(wins / all.length)}) · ciegas medidas ${blinds.length}\n`);

/* ---------- 1 · sorpresa ---------- */
const hit = withPred.filter((b) => (b.pred && b.cleared) || (!b.pred && !b.cleared)).length;
const saidYes = withPred.filter((b) => b.pred).length;
console.log('[1] ¿la carrera es un trámite?');
console.log(`  previsión acertada: ${pct(hit / withPred.length)} (${hit}/${withPred.length})  → ${(100 * hit / withPred.length) > 92 ? 'NADA de suspense' : 'hay margen'}`);
console.log(`  previsión optimista ("llegas"): ${pct(saidYes / withPred.length)} de las ciegas`);
const margins = withPred.map((b) => b.ppl / b.need);
margins.sort((a, b) => a - b);
console.log(`  margen por vuelta (haces/necesitas) p10 ${margins[Math.floor(margins.length * 0.1)].toFixed(2)} · p50 ${margins[Math.floor(margins.length * 0.5)].toFixed(2)} · p90 ${margins[Math.floor(margins.length * 0.9)].toFixed(2)}`);
const tight = withPred.filter((b) => b.ppl / b.need > 0.9 && b.ppl / b.need < 1.1).length;
console.log(`  ciegas "al filo" (margen 0,9-1,1): ${pct(tight / withPred.length)}`);

// margen por ante: ¿dónde está la emoción?
const byAnte = {};
for (const b of withPred) {
  const a = byAnte[b.ante] = byAnte[b.ante] || { n: 0, m: [], cleared: 0 };
  a.n++; a.m.push(b.ppl / b.need); if (b.cleared) a.cleared++;
}
console.log('  por ante (margen mediano haces/necesitas · % de ciegas superadas):');
for (const k of Object.keys(byAnte).sort((x, y) => x - y)) {
  const a = byAnte[k]; a.m.sort((x, y) => x - y);
  console.log('   ante ' + k + ' · p50 ' + a.m[Math.floor(a.m.length / 2)].toFixed(2) +
    ' · p10 ' + a.m[Math.floor(a.m.length * 0.1)].toFixed(2) +
    ' · superadas ' + (100 * a.cleared / a.n).toFixed(0) + ' %');
}

// por tipo de ciega: dónde hay dientes y dónde no
console.log('  por tipo de ciega (p50 margen · % superadas · muertes · combustible y desgaste al acabar):');
const byType = {};
for (const b of blinds) {
  const t = byType[b.blind] = byType[b.blind] || { n: 0, m: [], cleared: 0, dead: 0, f: [], w: [] };
  t.n++; if (b.pred !== null) t.m.push(b.ppl / b.need);
  if (b.cleared) t.cleared++;
  if (b.died) t.dead++;
  t.f.push(b.fuelEnd); t.w.push(b.wearEnd);
}
for (const k of Object.keys(byType)) {
  const t = byType[k]; t.m.sort((x, y) => x - y);
  console.log('   ' + k.padEnd(6) + ' n ' + String(t.n).padStart(4) +
    ' · margen p50 ' + (t.m.length ? t.m[Math.floor(t.m.length / 2)].toFixed(2) : '—').padStart(5) +
    ' · superadas ' + String(Math.round(100 * t.cleared / t.n)).padStart(3) + ' %' +
    ' · muertes ' + String(t.dead).padStart(3) +
    ' · ' + avg(blinds.filter((b) => b.blind === k).map((b) => b.sec)).toFixed(0) + ' s por ciega' +
    ' · combustible ' + Math.round(100 * avg(t.f)) + ' % · desgaste ' + Math.round(100 * avg(t.w)) + ' %');
}
const reasons = {};
for (const b of blinds) if (b.died) reasons[b.reason.slice(0, 40)] = (reasons[b.reason.slice(0, 40)] || 0) + 1;
console.log('  motivos de muerte: ' + JSON.stringify(reasons));
const byWx = {};
for (const b of blinds) {
  const t = byWx[b.wx] = byWx[b.wx] || { n: 0, cleared: 0, dead: 0, m: [] };
  t.n++; if (b.cleared) t.cleared++; if (b.died) t.dead++;
  if (b.pred !== null) t.m.push(b.ppl / b.need);
}
console.log('  por clima (n · superadas · muertes · margen p50):');
for (const k of Object.keys(byWx)) {
  const t = byWx[k]; t.m.sort((x, y) => x - y);
  console.log('   ' + k.padEnd(11) + ' ' + String(t.n).padStart(4) + ' · ' + String(Math.round(100 * t.cleared / t.n)).padStart(3) + ' % · ' +
    String(t.dead).padStart(3) + ' · ' + (t.m.length ? t.m[Math.floor(t.m.length / 2)].toFixed(2) : '—'));
}

/* ---------- 2 · densidad de decisión ---------- */
const sec = avg(blinds.map((b) => b.sec));
console.log('\n[2] densidad de decisión');
console.log(`  pilotaje medio por ciega: ${sec.toFixed(1)} s · tiendas por run: ${avg(all.map((x) => x.shops.length)).toFixed(1)}`);
console.log(`  segundos pilotando entre dos tiendas: ${sec.toFixed(1)} s (una decisión cada ${sec.toFixed(1)} s)`);
console.log(`  opciones de compra por tienda: ${avg(shops.map((s) => s.nOpts)).toFixed(1)} · asequibles: ${avg(shops.map((s) => s.affordable)).toFixed(1)}`);
const poor = shops.filter((s) => s.affordable < 2).length;
console.log(`  tiendas con menos de 2 opciones pagables: ${pct(poor / shops.length)}  → ${(100 * poor / shops.length) < 10 ? 'el oro NO aprieta: comprar no es elegir' : 'el oro aprieta'}`);
console.log(`  oro medio ${avg(shops.map((s) => s.gold)).toFixed(0)} · se queda sin gastar ${avg(shops.map((s) => s.left)).toFixed(0)}`);
const fullSlots = shops.filter((s) => s.full).length;
console.log(`  tiendas con las ranuras de puertas LLENAS: ${pct(fullSlots / shops.length)} (${fullSlots}/${shops.length}) → la sección de puertas no se puede comprar`);
const buys = shops.map((s) => s.bought);
console.log(`  compras por tienda: ${avg(buys).toFixed(2)} (puertas+cartas)`);

/* ---------- 3 · variedad ---------- */
console.log('\n[3] variedad de builds');
const sig = (x) => x.r.cards.slice().sort((a, b) => b.lvl - a.lvl).slice(0, 4).map((c) => c.id).join('+');
const sigs = {};
for (const x of all) sigs[sig(x)] = (sigs[sig(x)] || 0) + 1;
const uniq = Object.keys(sigs).length;
console.log(`  firmas distintas (4 cartas top): ${uniq}/${all.length} runs · la más repetida sale ${Math.max(...Object.values(sigs))} veces`);
const gateCount = {};
for (const x of all) for (const g of x.r.gates) gateCount[g.defId] = (gateCount[g.defId] || 0) + 1;
const usedGates = Object.keys(gateCount).length;
console.log(`  puertas distintas usadas: ${usedGates} de ${C.GATE_DEFS.length}`);
const cardCount = {};
for (const x of all) for (const c of x.r.cards) cardCount[c.id] = (cardCount[c.id] || 0) + 1;
console.log(`  cartas distintas usadas: ${Object.keys(cardCount).length} de ${C.CARDS.length}`);
const emptyCharms = all.filter((x) => x.r.charms.length === 0).length;
console.log(`  runs sin ninguna reliquia: ${pct(emptyCharms / all.length)}`);
