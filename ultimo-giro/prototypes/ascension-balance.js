/*
  Balance sandbox for idea #109; not a production UI test.
  Run: node prototypes/ascension-balance.js [runs-per-case]
  Uses the actual ascension modifiers in src/core.js plus the existing competent
  shop bot, with paired seeds across three kits and modifier stacks 0, 1, 3, 5.
*/
'use strict';
const C = require('../src/core.js');
const { shopListo } = require('../test/balance.js');
const LOOT = ['temple', 'filo', 'pulso', 'engrase', 'rodamiento', 'contrapeso', 'cicatriz', 'cartera'];
const MODS = ['goal', 'force', 'spin', 'toll'];
function play(seed, kit, counts) {
  const level = MODS.reduce((sum, id) => sum + (counts[id] || 0), 0);
  const opts = level ? { mode: 'ascension', ascension: { level, rules: Object.fromEntries(MODS.map((id) => [id, counts[id] || 0])) } } : {};
  const run = C.createRun({ seed, kit, ...opts });
  let guard = 0;
  while (!run.over && guard++ < 100) {
    const duel = C.simulate(run, undefined, 0.87);
    C.finishDuel(run, duel);
    if (run.loot) {
      let best = 0, bestValue = 99;
      run.loot.forEach((id, i) => { const value = LOOT.indexOf(id) < 0 ? 50 : LOOT.indexOf(id); if (value < bestValue) { bestValue = value; best = i; } });
      C.takeLoot(run, best);
    }
    if (!run.over) shopListo(run);
  }
  return run;
}
function score(run) { return { won: run.won, stage: run.stage, gold: run.gold, bestHit: run.bestHit }; }
function calibrate(n) {
  const cases = [['base', null], ...MODS.map((id) => [id, id])];
  for (const [name, id] of cases) for (const stacks of [0, 1, 3, 5]) {
    if (name === 'base' && stacks) continue;
    const counts = id && stacks ? { [id]: stacks } : {};
    for (const kit of ['clasica', 'brava', 'pesada']) {
      let wins = 0, stageTotal = 0;
      for (let i = 0; i < n; i++) {
        const r = play(7000 + i, kit, counts);
        wins += r.won ? 1 : 0; stageTotal += r.stage;
      }
      console.log(`${name} L${stacks} ${kit}: ${(100 * wins / n).toFixed(0)}% campaign wins; mean stage ${(stageTotal / n).toFixed(1)} (${n} paired seeds)`);
    }
  }
  const a = score(play(41309, 'clasica', { goal: 2, spin: 1 }));
  const b = score(play(41309, 'clasica', { goal: 2, spin: 1 }));
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error('same seed + modifier stack did not reproduce');
  console.log('Determinism check: same seed and stack reproduce the same run.');
}
if (require.main === module) calibrate(Math.max(1, Number(process.argv[2]) || 50));
module.exports = { play, score };
