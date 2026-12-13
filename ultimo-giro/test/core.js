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
  const torpe = wr({ shop: shopTorpe, power: 0.5, kit: 'clasica' });
  ok(listo >= 0.25 && listo <= 0.75, 'el bot competente gana entre el 25 % y el 75 % (' + Math.round(listo * 100) + ' %)');
  ok(torpe <= 0.05, 'el bot que no piensa casi nunca gana (' + Math.round(torpe * 100) + ' %)');
}

console.log(fails ? '\n' + fails + ' FALLOS' : '\nTODO EN VERDE');
process.exit(fails ? 1 : 0);
