/* Gates del prototipo aislado #81. node test/boss-phases.js */
'use strict';
const assert = require('node:assert/strict');
const C = require('../src/core.js');
const P = require('../prototypes/boss-phases.js');

for (const kit of C.KITS) for (const boss of C.BOSSES) {
  const first = P.play(17, boss, true, kit.id);
  const repeat = P.play(17, boss, true, kit.id);
  assert.deepEqual(repeat, first, kit.id + '/' + boss.id + ': fase determinista con la misma semilla');
}
const rows = P.runMatrix(80);
for (const row of rows) {
  assert(row.triggered >= 72, row.kit + '/' + row.boss + ': condición en al menos 90% de semillas');
  assert(row.phaseWins >= row.baseWins - 8, row.kit + '/' + row.boss + ': caída no superior a 10 puntos en esta muestra');
}
assert.equal(C.BOSS_BY_ID.coraza.rule.weakHalf, true, 'las fases no deben mutar las reglas globales del catálogo');
assert.equal(C.BOSS_BY_ID.puas.rule.recoil, 0.012, 'la fase de Púas no contamina simulaciones siguientes');
console.log('OK · 3 kits × 6 jefes: transiciones deterministas, condición cubierta, reglas aisladas y sin caída >10 pp por pareja.');
