/* Compara configuraciones de ritmo (goalGrowth y tope de vueltas por ciega).
   Métricas: % victorias, duración media/máx. de ciega, % de tiempo en ciegas >30 s,
   vueltas por ciega y duración total de la run. */
const C = require('../src/core.js');
const { playOnce } = require('./telemetry.js');

const PAIRS = [['ovalo', 'escarabajo'], ['ocho', 'cometa'], ['gema', 'rayo'], ['trebol', 'dado'],
  ['ciclone', 'cometa'], ['infinito', 'espectro'], ['corazon', 'cisterna'], ['gema', 'dado'], ['nudo', 'cohete']];

const origStep = C.step;
let CAP = 0;
C.step = (r, dt) => {
  origStep(r, dt);
  if (CAP && r.phase === 'run' && r.lapsStage > CAP) { r.fuel = 0; origStep(r, dt); }
};

function measure(goalGrowth, cap, N) {
  C.CFG.goalGrowth = goalGrowth; CAP = cap;
  const dur = [], laps = [], wins = [], tot = [];
  for (const [t, c] of PAIRS) for (let k = 0; k < N; k++) {
    const log = playOnce(t, c, 'clasico');
    let total = 0;
    for (const s of log.stages) { dur.push(s.seg); laps.push(s.vueltasTot); total += s.seg; }
    tot.push(total);
    if (log.final.fase === 'win') wins.push(1);
  }
  const sum = (a) => a.reduce((x, y) => x + y, 0);
  const long = dur.filter((d) => d > 30);
  return {
    victorias: Math.round(100 * wins.length / tot.length) + '%',
    'ciega media': (sum(dur) / dur.length).toFixed(1) + 's',
    'ciega máx': Math.max(...dur).toFixed(0) + 's',
    'tiempo en >30s': Math.round(100 * sum(long) / sum(dur)) + '%',
    'vueltas/ciega': (sum(laps) / laps.length).toFixed(1),
    'run media': (sum(tot) / tot.length / 60).toFixed(1) + ' min',
  };
}

const N = +(process.env.N || 3);
const GRID = (process.env.GRID || '').split(',').filter(Boolean).map(Number);
const CAPS = (process.env.CAPS || '').split(',').filter(Boolean).map(Number);
const rows = [];
if (GRID.length) { for (const g of GRID) for (const c of CAPS) rows.push(['g ' + g + ' · tope ' + (c || 'sin'), measure(g, c, N)]); }
else {
  for (const g of [3.4, 2.8, 2.6, 2.4]) rows.push(['goalGrowth ' + g, measure(g, 0, N)]);
  for (const g of [3.4, 2.8, 2.6]) rows.push(['g ' + g + ' + tope 12 vueltas', measure(g, 12, N)]);
}
console.log('\nconfig                    ' + Object.keys(rows[0][1]).map((k) => k.padStart(15)).join(''));
for (const [name, m] of rows) console.log(name.padEnd(26) + Object.values(m).map((v) => String(v).padStart(15)).join(''));
