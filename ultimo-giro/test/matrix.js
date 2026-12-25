/* Matriz determinista de estabilidad. node test/matrix.js
   No pretende demostrar balance universal ni ausencia de todo softlock.
   Recorre cada combinación explícita y falla en salida no finita/no terminal. */
'use strict';
const C = require('../src/core.js');
let failures = 0, duels = 0;
function check(ok, message) {
  if (!ok) { failures++; console.error('  FALLO  ' + message); }
}
const opponents = C.NYX_TOPS.concat(C.BOSSES, [C.FINAL]);
const seeds = [1, 0x5eed1234];
console.log('Matriz de estabilidad determinista');
for (const kit of C.KITS) for (const seed of seeds) {
  for (const top of opponents) for (const weather of C.WEATHERS) for (const arena of C.ARENAS) {
    const runSeed = (seed ^ C.seedOf(kit.id + '/' + top.id + '/' + weather.id + '/' + arena.id)) >>> 0;
    try {
      const run = C.createRun({ seed: runSeed, kit: kit.id });
      const stage = top.id === C.FINAL.id ? C.TOTAL - 1 : 2;
      run.stage = stage;
      run.next = Object.assign({}, run.next, {
        stage, barrio: Math.floor(stage / C.CFG.duelsPer) + 1,
        idx: stage % C.CFG.duelsPer,
        boss: !!top.rule, final: top.id === C.FINAL.id,
        top: top.id, wx: weather.id, arena: arena.id, goal: 300,
        counter: null, share: 0,
      });
      check(C.isValidRunState(run), 'run válida antes del duelo ' + kit.id + '/' + top.id + '/' + weather.id + '/' + arena.id);
      check(C.isResumableSave({ v: 1, run, rng: C.rngState(), phase: 'pre' }),
        'run guardable antes del duelo ' + kit.id + '/' + top.id + '/' + weather.id + '/' + arena.id);
      const duel = C.simulate(run, 1.17, 0.87);
      duels++;
      const finite = Number.isFinite(duel.t) && Number.isFinite(duel.dealt) &&
        Number.isFinite(duel.P.giro) && Number.isFinite(duel.N.giro) &&
        Number.isFinite(duel.bestHit) && Number.isFinite(duel.bestRacha);
      check(finite, 'valores finitos ' + kit.id + '/' + top.id + '/' + weather.id + '/' + arena.id + '/seed ' + seed);
      check(duel.over && duel.t > 0 && duel.t <= C.CFG.maxTime + 0.01,
        'duelo terminal dentro del límite ' + kit.id + '/' + top.id + '/' + weather.id + '/' + arena.id + '/seed ' + seed);
    } catch (error) {
      check(false, 'excepción ' + kit.id + '/' + top.id + '/' + weather.id + '/' + arena.id + '/seed ' + seed + ': ' + error.stack);
    }
  }
}
console.log('  ' + duels + ' duelos: ' + C.KITS.length + ' kits × ' + opponents.length + ' rivales × ' + C.WEATHERS.length + ' climas × ' + C.ARENAS.length + ' estadios × ' + seeds.length + ' semillas');

console.log('Contratos: validez de resolución y oro');
for (const kit of C.KITS) for (const contract of C.CONTRACTS) {
  try {
    const run = C.createRun({ seed: C.seedOf(kit.id + '/contract/' + contract.id), kit: kit.id });
    run.contract = { id: contract.id, reward: contract.reward };
    const before = run.gold;
    const duel = C.simulate(run, 0.73, 0.87);
    const result = C.resolveContract(run, duel, duel.win);
    check(result && result.id === contract.id && typeof result.success === 'boolean' &&
      Number.isFinite(result.reward) && result.reward >= 0 && run.contract === null && run.gold >= before,
      'resuelve sin valores inválidos: ' + kit.id + '/' + contract.id);
  } catch (error) {
    check(false, 'excepción de contrato ' + kit.id + '/' + contract.id + ': ' + error.stack);
  }
}
console.log(failures ? '\n' + failures + ' FALLOS' : '\nMATRIZ OK · ' + duels + ' duelos y todos los contratos');
process.exit(failures ? 1 : 0);
