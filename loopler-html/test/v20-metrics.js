/* v20 · METRÓMETRO DE DISEÑO
   Mide lo que de verdad importa para el ritmo y la dificultad:
   - vueltas por ciega (ritmo), sobreventa de meta (dificultad real)
   - victorias, ante final, muertes por causa y por ante
   - oro disponible/gastado en tienda y duración (segundos de pilotaje)

   Uso:  node test/v20-metrics.js [N]        (N = runs por combinación, por defecto 3)
*/
const C = require('../src/core.js');
const { shopSmart } = require('./exploit.js');

const COMBS = [
  ['ovalo', 'escarabajo'], ['ocho', 'cometa'], ['gema', 'rayo'], ['trebol', 'dado'],
  ['ciclone', 'cometa'], ['infinito', 'espectro'], ['corazon', 'cisterna'], ['nudo', 'cohete'], ['gema', 'dado'],
];

function playOne(trackId, carId) {
  const r = C.createRun({ trackId, carId, kit: 'clasico' });
  const stages = [], shops = [];
  let steps = 0, mark = null;
  while (steps < 60 * 60 * 150 && r.phase !== 'dead' && r.phase !== 'win') {
    if (r.phase === 'run' && !mark) {
      mark = { ante: r.ante, stage: r.stage, blind: r.blind.id, goal: r.goal,
        fuel0: r.fuel, wear0: r.wear, laps0: r.lapsStage };
    }
    C.step(r, 1 / 60); steps++;
    if (r.phase === 'shop' || r.phase === 'dead' || r.phase === 'win') {
      if (mark) {
        mark.laps = r.lapsStage;
        mark.over = r.scoreStage / Math.max(1, r.goal);
        mark.wear1 = r.wear;
        mark.res = r.phase;
        stages.push(mark); mark = null;
      }
      if (r.phase === 'shop') {
        const g0 = r.gold;
        shopSmart(r);
        shops.push({ stage: r.stage, ante: r.ante, gold: g0, spent: g0 - r.gold, left: r.gold });
        C.nextStage(r);
      }
    }
  }
  return { r, stages, shops, sec: steps / 60 };
}

const N = +(process.argv[2] || 3);
// offset: rota la muestra (las runs son deterministas) para validar con otras parejas
const OFF = +(process.argv[3] || 0) % COMBS.length;
const ORDER = COMBS.slice(OFF).concat(COMBS.slice(0, OFF));
const all = [];
for (const [t, c] of ORDER) for (let i = 0; i < N; i++) all.push(playOne(t, c));

const wins = all.filter((x) => x.r.phase === 'win').length;
const antes = all.map((x) => x.r.ante).sort((a, b) => a - b);
const avg = (a) => a.reduce((x, y) => x + y, 0) / Math.max(1, a.length);

console.log(`runs ${all.length} · victorias ${wins} (${Math.round(100 * wins / all.length)} %) · ante p50 ${antes[Math.floor(antes.length / 2)]} · máx ${antes[antes.length - 1]}`);
console.log(`duración media de pilotaje ${Math.round(avg(all.map((x) => x.sec)))} s (min ${Math.round(Math.min(...all.map((x) => x.sec)))}, max ${Math.round(Math.max(...all.map((x) => x.sec)))})`);

const byAnte = {};
for (const x of all) for (const s of x.stages) {
  const b = byAnte[s.ante] = byAnte[s.ante] || { n: 0, laps: 0, over: 0, goal: 0, deaths: 0 };
  b.n++; b.laps += s.laps; b.over += s.over; b.goal += s.goal;
  if (s.res === 'dead') b.deaths++;
}
console.log('\nante | ciegas | vueltas/ciega | meta media | sobreventa | muertes');
for (const k of Object.keys(byAnte).sort((a, b) => a - b)) {
  const b = byAnte[k];
  console.log(String(makeNum(k)).padStart(4), String(b.n).padStart(6), (b.laps / b.n).toFixed(1).padStart(13),
    String(Math.round(b.goal / b.n)).padStart(11), (b.over / b.n).toFixed(2).padStart(11), String(b.deaths).padStart(8));
}
function makeNum(x) { return x; }

const dead = all.filter((x) => x.r.phase === 'dead');
const fuelDeaths = dead.filter((x) => (x.r.deadReason || '').includes('combustible')).length;
console.log(`\nmuertes ${dead.length} · por combustible ${fuelDeaths} (${dead.length ? Math.round(100 * fuelDeaths / dead.length) : 0} %) · por desgaste ${dead.length - fuelDeaths}`);
const hist = {};
for (const d of dead) hist[d.r.ante] = (hist[d.r.ante] || 0) + 1;
console.log('muertes por ante:', JSON.stringify(hist));

const sh = all.flatMap((x) => x.shops);
console.log(`\ntiendas ${sh.length} · oro medio ${Math.round(avg(sh.map((s) => s.gold)))} · gastado ${Math.round(avg(sh.map((s) => s.spent)))} · sin gastar ${Math.round(avg(sh.map((s) => s.left)))}`);
