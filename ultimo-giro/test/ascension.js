/* Regression tests for the isolated #109 ascension integration. Run: node test/ascension.js */
'use strict';
const assert = require('node:assert/strict');
const C = require('../src/core.js');
const levelOne = { level: 1, rules: { goal: 1, force: 0, spin: 0, toll: 0 } };
const levelSix = { level: 6, rules: { goal: 2, force: 1, spin: 2, toll: 1 } };

const oldRun = C.createRun({ seed: 107, kit: 'clasica' });
assert.equal(oldRun.ascension, null, 'normal runs are explicitly outside ascension');
assert(C.isValidRunState(oldRun), 'legacy/normal run shape remains valid');

const base = C.createRun({ seed: 812, kit: 'brava' });
const asc = C.createRun({ seed: 812, kit: 'brava', mode: 'ascension', ascension: levelOne });
assert(C.isValidRunState(asc), 'valid ascension state passes run validation');
assert.equal(asc.mode, 'ascension');
assert.equal(asc.next.goal, Math.round(base.next.goal * 1.04), 'iron-spin modifier is seeded into the opponent goal');
const baseDuel = C.startDuel(base);
const ascDuel = C.startDuel(asc);
assert(Math.abs(ascDuel.N.fuerza - baseDuel.N.fuerza) < 1e-8, 'unselected force rule does not alter Nyx stats');

const stacked = C.createRun({ seed: 991, kit: 'clasica', mode: 'ascension', ascension: levelSix });
const stackedDuel = C.startDuel(stacked);
const plain = C.createRun({ seed: 991, kit: 'clasica' });
const plainDuel = C.startDuel(plain);
assert(Math.abs(stackedDuel.N.fuerza - plainDuel.N.fuerza * 1.04) < 1e-8, 'two force stacks apply cumulatively');
assert(Math.abs(stackedDuel.P.giroMax - plainDuel.P.giroMax * 0.92) < 1e-8, 'two wear stacks reduce player starting Spin');
assert(C.isResumableSave({ v: 1, run: stacked, rng: C.rngState(), phase: 'pre' }), 'ascension run remains resumable');
const malformed = JSON.parse(JSON.stringify(stacked)); malformed.ascension.rules.goal = 3;
assert(!C.isValidRunState(malformed), 'rule counts must sum to ascension level');
const unknown = JSON.parse(JSON.stringify(stacked)); unknown.ascension.rules.cheat = 1;
assert(!C.isValidRunState(unknown), 'unknown modifier keys are rejected');

let feeChecked = false;
for (let seed = 1; seed <= 80 && !feeChecked; seed++) {
  const ordinary = C.createRun({ seed, kit: 'clasica' });
  const tithed = C.createRun({ seed, kit: 'clasica', mode: 'ascension', ascension: { level: 10, rules: { goal: 0, force: 0, spin: 0, toll: 10 } } });
  const d0 = C.simulate(ordinary, 0.93, 0.87), d1 = C.simulate(tithed, 0.93, 0.87);
  assert.equal(d1.win, d0.win, 'tithe does not affect combat outcome');
  if (!d0.win) continue;
  const r0 = C.finishDuel(ordinary, d0), r1 = C.finishDuel(tithed, d1);
  assert.equal(r0.gold - r1.gold, Math.floor(r0.gold * 0.5), 'tithe deducts 5% of gross duel rewards');
  assert(tithed.ledger.entries.some((entry) => entry[1] === 'ascension' && entry[2] < 0), 'tithe is visible as a separate ledger expense');
  assert(C.isValidRunState(tithed), 'ledger including ascension tithe remains valid');
  feeChecked = true;
}
assert(feeChecked, 'test seed range contains a winning duel for the tithe check');

function deterministic(seed) {
  const run = C.createRun({ seed, kit: 'pesada', mode: 'ascension', ascension: levelSix });
  const duel = C.simulate(run, 1.17, 0.87);
  return { win: duel.win, t: duel.t, dealt: duel.dealt, bestHit: duel.bestHit, goal: duel.goal, spin: duel.P.giroMax };
}
assert.deepEqual(deterministic(41309), deterministic(41309), 'same seed and modifier stack reproduce the same duel');
console.log('OK · ascension rules, cumulative scaling, ledger, save validation and deterministic replay.');
