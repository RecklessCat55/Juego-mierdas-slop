/* Test de balance: simula una run con un "jugador" automático. */
const C = require('../src/core.js');

function playRun(trackId, carId, opts = {}) {
  const r = C.createRun({ trackId, carId, mode: opts.mode || 'classic', kit: opts.kit });
  let steps = 0;
  const maxSteps = 60 * 60 * 60; // 1h de simulación
  const log = [];
  const greedy = opts.greedy !== false;

  while (steps < maxSteps && r.phase !== 'dead' && r.phase !== 'win') {
    C.step(r, 1 / 60);
    steps++;
    if (r.phase === 'shop') {
      log.push({ stage: r.stage, laps: r.lapsStage, score: Math.round(r.score), gold: Math.round(r.gold), t: +(steps / 60).toFixed(1) });
      const off = r.pendingOffers;
      // 1) carta gratis
      if (off && !off.taken) {
        const id = greedy ? pickBestCard(C, r, off.cards) : off.cards[0];
        C.addCard(r, id);
        off.taken = true;
      }
      // 2) comprar puertas / cartas / mejoras
      shop(r, opts);
      if (r.stage >= (opts.maxStage || 999)) break;
      C.nextStage(r);
    }
  }
  return { run: r, log, seconds: steps / 60 };
}

const SCOREY = ['motor', 'interes', 'amplificador', 'mult_puerta', 'chispa', 'lucido', 'hito', 'apuesta', 'rele', 'afinidad', 'condensador', 'fantasmal', 'legado', 'doble'];
const SPEEDY = ['aleron', 'sobrecarga', 'tunel', 'marea', 'chasis'];

function pickBestCard(C, r, ids) {
  const weight = (id) => {
    let w = SCOREY.includes(id) ? 10 : SPEEDY.includes(id) ? 6 : 4;
    if (r.cards.find((c) => c.id === id)) w -= 2; // repetir carta = subir nivel, peor valor
    return w;
  };
  return ids.slice().sort((a, b) => weight(b) - weight(a))[0];
}

function shop(r, opts) {
  // rellenar ranuras vacías con puertas
  const empty = r.slots.filter((s) => s === null).length;
  const unplaced = r.gates.filter((g) => !r.slots.includes(g.uid)).length;
  let guard = 0;
  while (empty > unplaced && guard++ < 12) {
    const offers = C.GATE_DEFS.slice().sort((a, b) => a.precio - b.precio);
    let bought = false;
    for (const g of offers) {
      // prioriza multiplicadoras y de puntos
      if (r.gold >= g.precio && (g.id === 'mult' || g.id === 'puntos' || g.id === 'cadena' || g.id === 'eco' || g.id === 'turbo')) {
        C.buyGate(r, g.id); bought = true; break;
      }
    }
    if (!bought) {
      for (const g of offers) { if (r.gold >= g.precio) { C.buyGate(r, g.id); bought = true; break; } }
    }
    if (!bought) break;
  }
  // mejoras con el oro sobrante
  let g2 = 0;
  while (r.gold > (opts.reserve || 120) && g2++ < 30) {
    const card = r.cards.filter((c) => c.lvl < C.CFG.cardMaxLvl).sort((a, b) => a.lvl - b.lvl)[0];
    if (card && C.CFG.cardUpPrice(card.lvl) < r.gold * 0.7) { C.upgradeCard(r, card.id); continue; }
    const gate = r.gates.filter((x) => x.lvl < C.CFG.gateMaxLvl).sort((a, b) => a.lvl - b.lvl)[0];
    if (gate && C.CFG.gateUpPrice(gate.lvl) < r.gold * 0.7) { C.upgradeGate(r, gate.uid); continue; }
    break;
  }
  C.autoPlace(r);
}

if (require.main === module) {
  const combos = [
    ['ovalo', 'escarabajo'], ['ocho', 'cometa'], ['gema', 'rayo'], ['trebol', 'dado'],
    ['ciclone', 'cometa'], ['infinito', 'espectro'], ['corazon', 'cisterna'],
  ];
  let total = 0;
  for (const [t, c] of combos) {
    let best = 0, sumStage = 0, sumT = 0, deaths = 0;
    const N = 12;
    for (let i = 0; i < N; i++) {
      const res = playRun(t, c, {});
      sumStage += res.run.stage; sumT += res.seconds;
      if (res.run.phase === 'dead') deaths++;
      total += res.run.stage;
      best = Math.max(best, res.run.stage);
    }
    console.log(`${t.padEnd(10)} ${c.padEnd(12)} etapa media ${(sumStage / N).toFixed(1)}  mejor ${best}  muertes ${deaths}/${N}  tiempo medio ${(sumT / N / 60).toFixed(1)} min`);
  }
  console.log('media global de etapa alcanzada:', (total / (combos.length * 12)).toFixed(2));
}
module.exports = { playRun, shop, pickBestCard };
