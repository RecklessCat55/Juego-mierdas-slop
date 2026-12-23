/* Prototipo aislado #81: cambios de patrón anunciables por fase.
   node prototypes/boss-phases.js
   No altera src/core.js ni usa datos de jugadores. */
'use strict';
const C = require('../src/core.js');

const PHASES = C.BOSS_PHASES;
function makeRun(seed, boss, kit = 'clasica') {
  const r = C.createRun({ seed, kit });
  r.stage = 2;
  C.setSeed(C.seedOf(seed + ':phase-prototype'));
  const rolled = C.rollDuel(r);
  r.next = Object.assign({}, rolled, {
    stage: 2, barrio: 1, idx: 2, boss: true, final: false, top: boss.id,
    wx: 'despejado', arena: 'cuenco', goal: Math.round(C.goalFor(2) * (boss.gK || 1)),
    counter: null, share: 0,
  });
  return r;
}
function play(seed, boss, withPhase, kit = 'clasica') {
  const run = makeRun(seed, boss, kit);
  const d = C.startDuel(run);
  // El motor referencia el objeto de reglas estático del catálogo; el prototipo
  // trabaja sobre una copia para que una simulación no contamine la siguiente.
  d.phaseEnabled = withPhase; // interruptor privado del banco para comparar A/B
  const angle = ((seed % 11) - 5) * 0.09;
  C.launch(d, angle, 0.87);
  let frames = 0;
  while (!d.over && frames < 6000) {
    C.step(d, 1 / 30);
    frames++;
    d.ev.length = 0;
  }
  return {
    over: d.over, win: d.win, cause: d.cause, phase: d.bossPhase, phaseAt: d.bossPhaseAt,
    time: d.t, dealt: d.dealt, taken: d.taken, playerSpin: d.P.giro,
    bossSpin: d.bodies.filter((b) => b.team === 1).reduce((sum, b) => sum + Math.max(0, b.giro), 0),
  };
}
function summarize(boss, count, kit) {
  let baseWins = 0, phaseWins = 0, triggered = 0, baseTime = 0, phaseTime = 0;
  for (let seed = 1; seed <= count; seed++) {
    const base = play(seed, boss, false, kit), phased = play(seed, boss, true, kit);
    if (!base.over || !phased.over || ![base.time, base.dealt, phased.time, phased.dealt, phased.taken].every(Number.isFinite)) {
      throw new Error('duel inválido: ' + boss.id + ' seed ' + seed);
    }
    baseWins += Number(base.win); phaseWins += Number(phased.win);
    triggered += Number(phased.phase === 2); baseTime += base.time; phaseTime += phased.time;
  }
  return { boss: boss.id, kit, baseWins, phaseWins, triggered, baseTime: baseTime / count, phaseTime: phaseTime / count };
}
function runMatrix(count = 80) {
  const rows = C.KITS.flatMap((kit) => C.BOSSES.map((boss) => summarize(boss, count, kit.id)));
  console.log('FASES POR JEFE · ' + count + ' semillas pareadas · 3 kits · despejado/Cuenco');
  console.log('kit      jefe       victorias base → fase | activación | duración base → fase');
  for (const r of rows) {
    const pct = (n) => String(Math.round(100 * n / count)).padStart(3) + '%';
    console.log(r.kit.padEnd(9) + r.boss.padEnd(10) + ' ' + pct(r.baseWins) + ' → ' + pct(r.phaseWins) + '      ' + pct(r.triggered) + '      ' + r.baseTime.toFixed(1) + 's → ' + r.phaseTime.toFixed(1) + 's');
  }
  return rows;
}
if (require.main === module) runMatrix();
module.exports = { PHASES, makeRun, play, summarize, runMatrix };
