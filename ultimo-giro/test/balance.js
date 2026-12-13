/* Bots que juegan runs enteras sin interfaz.
   node test/balance.js [runs] [bot]     bot: listo | torpe | todos
   Imprime % de victorias, etapa media y curva de daño frente a la meta. */
const C = require('../src/core.js');

// valor aproximado de cada pegatina para el bot «listo» (más = mejor)
const LOOT = ['temple', 'filo', 'pulso', 'engrase', 'rodamiento', 'contrapeso', 'cicatriz', 'cartera'];
const VALUE = {
  doble: 9, eje: 9, trebol: 6, hueco: 5, cometa: 8, mazo: 5, cuentavueltas: 8, diente: 6,
  relampago: 7, ojo: 8, metronomo: 6, espuela: 5, aliento: 4, rencor: 5, trofeo: 8,
  tiza: 6, cinta: 7, plomillo: 6, callo: 8, dado: 5, navaja: 4, aceite: 5, venda: 2,
  cascara: 6, espinas: 6, resorte: 3, patada: 2, lima: 6, hucha: 5, apuesta: 4,
  chatarrero: 2, gemela: 7, iman: 5, veleta: 6, careta: 6,
};

function shopListo(run) {
  let guard = 0;
  while (guard++ < 40) {
    let acted = false;
    // 1) pegatinas, de más a menos valor
    const offers = run.shop.stickers.map((o, i) => ({ o, i })).filter((x) => !x.o.sold)
      .sort((a, b) => (VALUE[b.o.id] || 3) - (VALUE[a.o.id] || 3));
    for (const { o, i } of offers) {
      if (run.gold < o.price) continue;
      if (run.stickers.length < run.slots) { if (C.buySticker(run, i)) { acted = true; break; } }
      else {
        // cambia la peor si la oferta es claramente mejor
        let w = 0;
        for (let k = 1; k < run.stickers.length; k++) if ((VALUE[run.stickers[k].id] || 3) < (VALUE[run.stickers[w].id] || 3)) w = k;
        if ((VALUE[o.id] || 3) >= (VALUE[run.stickers[w].id] || 3) + 3) {
          C.sellSticker(run, w);
          if (C.buySticker(run, i)) { acted = true; break; }
        }
      }
    }
    if (acted) continue;
    // 2) mejorar huecos: primero el anillo, luego el resto
    const order = ['anillo', 'nucleo', 'peso', 'punta'];
    for (const s of order) {
      if (run.lv[s] < C.CFG.lvlMax && run.gold >= C.upgradeCost(run, s) + 4) { if (C.upgrade(run, s)) { acted = true; break; } }
    }
    if (acted) continue;
    if (run.stickers.length >= run.slots && run.gold >= C.CFG.slotPrice + 10 && C.buySlot(run)) continue;
    // 3) si sobra oro y hay hueco, tira de reroll
    if (run.stickers.length < run.slots && run.gold >= C.rerollCost(run) + 8 && run.shop.rerolls < 3) { C.reroll(run); continue; }
    break;
  }
}
function shopTorpe(run) {
  // compra lo primero que puede pagar y no mejora nada
  for (let i = 0; i < run.shop.stickers.length; i++) C.buySticker(run, i);
}

function playRun(bot, seed) {
  const run = C.createRun({ kit: bot.kit || 'clasica', seed });
  const log = [];
  while (!run.over) {
    const info = run.next;
    const d = C.simulate(run, undefined, bot.power);
    log.push({ stage: info.stage, goal: info.goal, dealt: d.dealt, t: d.t, hits: d.hits, win: d.win, sp: d.P.giro / d.P.giroMax });
    C.finishDuel(run, d);
    if (run.loot) {
      const pref = bot.loot || [];
      let best = 0, bv = 99;
      run.loot.forEach((id, i) => { const v = pref.indexOf(id) < 0 ? 50 : pref.indexOf(id); if (v < bv) { bv = v; best = i; } });
      C.takeLoot(run, best);
    }
    if (!run.over) bot.shop(run);
  }
  return { run, log };
}

function campaign(name, bot, n) {
  let wins = 0, stageSum = 0;
  const stages = [], per = [];
  for (let i = 0; i < n; i++) {
    const { run, log } = playRun(bot, 1000 + i);
    if (run.won) wins++;
    stageSum += run.stage; stages.push(run.stage);
    if (process.env.GOALS) continue;
    for (const l of log) {
      const p = per[l.stage] || (per[l.stage] = { n: 0, w: 0, ratio: 0, t: 0, hits: 0, sp: 0 });
      p.n++; if (l.win) p.w++; p.ratio += l.dealt / l.goal; p.t += l.t; p.hits += l.hits; p.sp += l.win ? l.sp : 0;
    }
  }
  stages.sort((a, b) => a - b);
  console.log(`\n== ${name} · ${n} runs ==`);
  console.log(`victorias ${(100 * wins / n).toFixed(1)} %   etapa media ${(stageSum / n).toFixed(2)}   mediana ${stages[n >> 1]}   p90 ${stages[Math.floor(n * 0.9)]}`);
  console.log('etapa  jugados  gana%   t(s)  golpes  giro sobrante');
  for (let s = 0; s < per.length; s++) {
    const p = per[s]; if (!p) continue;
    console.log(`${String(s + 1).padStart(4)}  ${String(p.n).padStart(7)}  ${(100 * p.w / p.n).toFixed(0).padStart(5)}  ${(p.t / p.n).toFixed(1).padStart(5)}  ${(p.hits / p.n).toFixed(0).padStart(6)}  ${(100 * p.sp / Math.max(1, p.w)).toFixed(0).padStart(6)} %`);
  }
  return wins / n;
}

if (require.main === module) {
  const n = +process.argv[2] || 200;
  const which = process.argv[3] || 'todos';
  if (which === 'listo' || which === 'todos') {
    campaign('bot listo · La Clásica', { shop: shopListo, loot: LOOT, power: 0.87, kit: 'clasica' }, n);
    campaign('bot listo · La Brava', { shop: shopListo, loot: LOOT, power: 0.87, kit: 'brava' }, n);
    campaign('bot listo · La Pesada', { shop: shopListo, loot: LOOT, power: 0.87, kit: 'pesada' }, n);
  }
  if (which === 'torpe' || which === 'todos') campaign('bot torpe · La Clásica', { shop: shopTorpe, power: 0.5, kit: 'clasica' }, n);
}
module.exports = { playRun, shopListo, shopTorpe, campaign };
