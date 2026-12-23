'use strict';
// Benchmark informativo; no forma parte de la suite y no impone umbrales frágiles.
const G = require('../src/core.js');
const { performance } = require('node:perf_hooks');
const N = Math.max(1, Number(process.env.BENCH_N) || 100);

function bench(label, fn, count) {
  const warm = Math.min(10, count);
  for (let i = 0; i < warm; i++) fn(i);
  const start = performance.now();
  for (let i = 0; i < count; i++) fn(i + warm);
  const elapsed = performance.now() - start;
  console.log(`${label}: ${count} ops, ${elapsed.toFixed(1)} ms, ${(elapsed / count).toFixed(3)} ms/op`);
}

console.log(`Node ${process.version} · ${process.platform}/${process.arch} · BENCH_N=${N}`);
bench('Crear y resolver duelo', (i) => {
  const seed = i + 100;
  G.setSeed(seed);
  const run = G.createRun({ seed, kit: 'clasica' });
  G.finishDuel(run, G.simulate(run, undefined, 0.87));
}, N * 30);
bench('Campaña completa', (i) => {
  const run = G.createRun({ seed: i + 500, kit: 'brava' });
  while (!run.over) {
    G.finishDuel(run, G.simulate(run, undefined, 0.87));
    if (run.loot) G.takeLoot(run, 0);
  }
}, N);
bench('12.000 llamadas physStep (microbenchmark)', (i) => {
  const run = G.createRun({ seed: i + 50, kit: 'pesada' });
  const duel = G.startDuel(run);
  G.launch(duel, 0, 0.87);
  for (let j = 0; j < 12000; j++) G.physStep(duel, G.CFG.dt);
}, N);
