/* v24 · MECÁNICAS DEL CLIMA — cada cielo tiene que hacer algo distinto.
   Conduce cada clima con un azar determinista y comprueba que su regla
   aparece de verdad y en la proporción que dice la tabla.

   Uso:  node test/wx-mech.js
*/
const C = require('../src/core.js');

function seedRandom(seed) {                       // mulberry32
  let a = seed >>> 0;
  Math.random = () => {
    a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function drive(wxId, laps, opt) {
  opt = opt || {};
  const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' });
  r.weather = C.WEATHER_BY_ID[wxId];
  const strip = () => { if (opt.noGates) { r.gates = []; r.slots = r.slots.map(() => null); } };
  strip(); C.startStage(r, true);
  const marks = [];
  let lastLap = r.lapsStage, guard = 0;
  let wPrev = r.wear, fPrev = r.fuel, mPrev = r.weatherMissed || 0, gPrev = r.gateTicks || 0;
  let goalPrev = r.goal, goldPrev = r.gold;
  const sig = () => r.slots.map((x) => (x == null ? '-' : String(x))).join(',');
  let sigPrev = sig();
  while (marks.length < laps && guard++ < 60 * 900) {
    if (opt.speed) r.speed = opt.speed;
    C.step(r, 1 / 60);
    if (r.phase !== 'run') {                       // ciega cerrada: otra igual y seguimos midiendo
      strip(); C.startStage(r, true);
      lastLap = 0; wPrev = r.wear; fPrev = r.fuel;
      mPrev = r.weatherMissed || 0; gPrev = r.gateTicks || 0;
      goalPrev = r.goal; goldPrev = r.gold; sigPrev = sig();
      continue;
    }
    if (r.lapsStage !== lastLap) {
      lastLap = r.lapsStage;
      const w = r.wxNow || {};
      const missed = (r.weatherMissed || 0) - mPrev;
      const fired = (r.gateTicks || 0) - gPrev;
      marks.push({
        goal: r.goal, goalPlus: r.goal - goalPrev, gold: r.gold - goldPrev,
        moved: sig() !== sigPrev,
        mult: +(w.mult || 1).toFixed(2),
        dead: w.deadSlot != null && w.deadSlot >= 0,
        keep: !!w.keepChain, blind: !!w.noForecast, blindFirst: !!w.blindFirst,
        wear: r.wear - wPrev, fuel: fPrev - r.fuel, missed: missed, fired: fired,
      });
      wPrev = r.wear; fPrev = r.fuel;
      mPrev = r.weatherMissed || 0; gPrev = r.gateTicks || 0;
      goalPrev = r.goal; goldPrev = r.gold; sigPrev = sig();
    }
  }
  const sum = (k) => marks.reduce((a, m) => a + (m[k] || 0), 0);
  const avg = (k) => (marks.length ? sum(k) / marks.length : 0);
  return {
    laps: marks.length, marks,
    mults: marks.map((m) => m.mult),
    deadLaps: marks.filter((m) => m.dead).length,
    keepLaps: marks.filter((m) => m.keep).length,
    blindLaps: marks.filter((m) => m.blind || m.blindFirst).length,
    movedLaps: marks.filter((m) => m.moved).length,
    goalPlus: avg('goalPlus'), goldTotal: sum('gold'),
    wear: avg('wear'), fuel: avg('fuel'),
    missed: sum('missed'), fired: sum('fired'),
  };
}

// conduce una sola ciega, de un tirón, sin reabrirla (para mecánicas que se acumulan)
function driveOne(wxId, laps) {
  const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' });
  r.weather = C.WEATHER_BY_ID[wxId];
  C.startStage(r, true);
  const marks = [];
  let last = r.lapsStage, guard = 0;
  let wPrev = r.wear, goalPrev = r.goal, cosPrev = r.wxCosecha || 0, gPrev = r.gateTicks || 0;
  while (marks.length < laps && guard++ < 60 * 900) {
    C.step(r, 1 / 60);
    if (r.phase !== 'run') break;
    if (r.lapsStage !== last) {
      last = r.lapsStage;
      marks.push({
        lap: r.lapsStage, goal: r.goal, goalPlus: r.goal - goalPrev,
        cosecha: (r.wxCosecha || 0) - cosPrev, fired: (r.gateTicks || 0) - gPrev,
        wear: r.wear - wPrev,
      });
      wPrev = r.wear; goalPrev = r.goal; cosPrev = r.wxCosecha || 0; gPrev = r.gateTicks || 0;
    }
  }
  return { r: r, laps: marks.length, marks: marks, dead: r.phase !== 'run' };
}

let fails = 0;
function check(name, ok, detail) {
  console.log((ok ? '  ✓ ' : '  ✗ ') + name + (detail ? '  → ' + detail : ''));
  if (!ok) fails++;
}

seedRandom(7);
const N = 40;

console.log('\n[1] climas normales: cada uno hace lo suyo');
const base = drive('despejado', N);
check('despejado no rompe nada', base.mults.every((m) => m === 1) && base.missed === 0,
  'vueltas ×1: ' + base.mults.filter((m) => m === 1).length + '/' + base.laps + ' · fallos ' + base.missed);

const llu = drive('lluvia', N);
check('lluvia: derrape en la última puerta ~25 % de las vueltas',
  llu.deadLaps >= 4 && llu.deadLaps <= 16 && llu.missed >= llu.deadLaps,
  llu.deadLaps + '/' + llu.laps + ' vueltas con derrape · fallos ' + llu.missed);

const vie = drive('viento', N);
const vSet = new Set(vie.mults);
check('viento: racha ×1,6 / ×0,7 y sólo esos dos valores',
  vSet.size === 2 && vSet.has(1.6) && vSet.has(0.7),
  'valores ' + [...vSet].join(' / '));

const nie = drive('niebla', N);
check('niebla: punto ciego en todas las vueltas', nie.missed >= nie.laps * 0.9,
  nie.missed + ' puertas ciegas en ' + nie.laps + ' vueltas');

const cal = drive('calor', N, { speed: C.CFG.baseSpeed * 1.3 });
check('calor: recalentamiento si vienes rápido', cal.mults.filter((m) => m === 1.15).length >= N * 0.7 &&
  cal.wear > base.wear * 1.3, 'vueltas ×1,15: ' + cal.mults.filter((m) => m === 1.15).length +
  ' de ' + cal.laps + ' · desgaste/vuelta ' + cal.wear.toFixed(2) + ' vs ' + base.wear.toFixed(2));

const tor = drive('tormenta', N);
const racha = tor.marks.map((m) => (m.dead ? 1 : 0));
const seguidos = racha.some((v, i) => v && racha[i - 1]);
check('tormenta: rayo cada 3 vueltas y nunca dos seguidas (con +20 % de combustible)',
  !seguidos && tor.deadLaps / tor.laps > 0.18 && tor.deadLaps / tor.laps < 0.45 && tor.fuel > base.fuel * 1.1,
  tor.deadLaps + '/' + tor.laps + ' vueltas · dos seguidas: ' + (seguidos ? 'sí' : 'no') +
  ' · combustible/vuelta ' + tor.fuel.toFixed(2) + ' vs ' + base.fuel.toFixed(2));

const gra = drive('granizo', N);
const graRatio = gra.missed / Math.max(1, gra.missed + gra.fired);
check('granizo: ~25 % de las puertas abolladas y desgaste extra',
  graRatio > 0.12 && graRatio < 0.42 && gra.wear > base.wear * 1.05,
  Math.round(graRatio * 100) + ' % de ' + (gra.missed + gra.fired) + ' puertas · desgaste/vuelta ' +
  gra.wear.toFixed(2) + ' vs ' + base.wear.toFixed(2));

const ni2 = drive('nieve', N);
check('nieve: hielo ~30 % de las vueltas con la cadena intacta', ni2.keepLaps >= 6 && ni2.keepLaps <= 20,
  ni2.keepLaps + '/' + ni2.laps);

const ven = drive('ventisca', N);
check('ventisca: sin previsión en todas las vueltas', ven.blindLaps === ven.laps,
  ven.blindLaps + '/' + ven.laps);

console.log('\n[2] climas normales nuevos (v25)');

const torW = drive('tornado', N);
check('tornado: reordena tus puertas en casi todas las vueltas',
  torW.movedLaps >= torW.laps * 0.7,
  torW.movedLaps + '/' + torW.laps + ' vueltas con las puertas cambiadas');

const calW = drive('calma', N);
check('calma: cero azar (ningún fallo, todo ×1) y la puntuación paga el privilegio',
  calW.missed === 0 && calW.mults.every((m) => m === 1) && C.WEATHER_BY_ID.calma.mod.score < 1,
  'fallos ' + calW.missed + ' · multiplicadores ' + calW.mults.filter((m) => m === 1).length + '/' + calW.laps +
  ' · puntuación ×' + C.WEATHER_BY_ID.calma.mod.score);

const aciW = driveOne('acida', 8);
const aciFirst = aciW.marks.length ? aciW.marks[0].wear : 0;
const aciLast = aciW.marks.length ? aciW.marks[aciW.marks.length - 1].wear : 0;
check('ácida: el desgaste de cada vuelta crece +0,3 por vuelta transcurrida',
  aciW.marks.length >= 6 && aciLast > aciFirst + 0.9,
  aciW.marks.length + ' vueltas · desgaste ' + aciFirst.toFixed(2) + ' → ' + aciLast.toFixed(2));

const aurW = driveOne('aurora', 10);
const aurOk = aurW.marks.every((m) => m.cosecha === 2 * (m.fired || 0));
const aurTot = aurW.marks.reduce((a, m) => a + m.cosecha, 0);
const aurFired = aurW.marks.reduce((a, m) => a + m.fired, 0);
check('aurora: +2 ◈ por cada puerta disparada, sin excepción',
  aurOk && aurTot === 2 * aurFired && aurTot > 0,
  '+' + aurTot + ' ◈ = 2 × ' + aurFired + ' puertas en ' + aurW.laps + ' vueltas');

const marW = driveOne('marea', 8);
const marAll = marW.marks.every((m) => m.goalPlus > 0);
const marAvg = marW.marks.reduce((a, m) => a + m.goalPlus, 0) / Math.max(1, marW.marks.length);
check('marea: la meta sube +2,5 % en cada vuelta',
  marW.marks.length >= 6 && marAll,
  '+' + marAvg.toFixed(1) + ' de meta por vuelta · meta final ' +
  (marW.marks.length ? marW.marks[marW.marks.length - 1].goal : '-'));

console.log('\n[3] climas EXTREMOS (sólo jefe)');
seedRandom(11);
const ecl = drive('eclipse', N);
check('eclipse: una puerta a oscuras cada vuelta y +45 %',
  ecl.deadLaps === ecl.laps && ecl.mults.every((m) => m === 1.45),
  ecl.deadLaps + '/' + ecl.laps + ' · multiplicador ' + ecl.mults[0]);

const vdv = drive('vendaval', N);
const alt = vdv.mults.every((m, i) => m === vdv.mults[i % 2]);
check('vendaval: alterna ×1,9 y ×0,55 sin vuelta neutra',
  alt && vdv.mults.indexOf(1.9) >= 0 && vdv.mults.indexOf(0.55) >= 0,
  vdv.mults.slice(0, 6).join(' · '));

const asf = drive('asfalto', N);
const asfGas = drive('asfalto', N, { noGates: true });
check('asfalto: desgaste ×2,2 y sin puertas se bebe 1 de combustible',
  asf.wear > base.wear * 1.7 && (asfGas.fuel - asf.fuel) > 0.7,
  'desgaste/vuelta ' + asf.wear.toFixed(2) + ' vs ' + base.wear.toFixed(2) +
  ' · combustible/vuelta con puertas ' + asf.fuel.toFixed(2) + ' / sin puertas ' + asfGas.fuel.toFixed(2));

const supW = drive('supercelula', N);
const supDead = supW.marks.filter((m) => m.dead);
const supRatio = supDead.length / supW.laps;
check('supercélula: apagón DOBLE en la mitad de las vueltas y ×2,4',
  supRatio > 0.35 && supRatio < 0.65 && supDead.every((m) => m.mult === 2.4),
  supDead.length + '/' + supW.laps + ' vueltas con dos puertas apagadas · ×' + supDead[0].mult);

const mrnW = driveOne('mareanegra', 8);
const mrnAll = mrnW.marks.every((m) => m.goalPlus > 0);
const mrnAvg = mrnW.marks.reduce((a, m) => a + m.goalPlus, 0) / Math.max(1, mrnW.marks.length);
check('marea negra: la meta sube +6 % por vuelta y el sobrante paga ×3',
  mrnW.marks.length >= 6 && mrnAll && C.WEATHER_BY_ID.mareanegra.fuelPay === 3 && mrnAvg > marAvg * 1.8,
  '+' + mrnAvg.toFixed(1) + ' por vuelta vs +' + marAvg.toFixed(1) + ' de la marea normal · pago ×' + C.WEATHER_BY_ID.mareanegra.fuelPay);

const cen = drive('ceniza', N);
check('ceniza: +50 % de consumo y el sobrante paga ×2,5',
  cen.fuel > base.fuel * 1.25 && C.WEATHER_BY_ID.ceniza.fuelPay === 2.5,
  cen.fuel.toFixed(2) + ' l/vuelta vs ' + base.fuel.toFixed(2) + ' · pago ×' + C.WEATHER_BY_ID.ceniza.fuelPay);

console.log('\n[4] el sorteo respeta los extremos');
seedRandom(3);
let bossOk = true, normalOk = true;
const r = C.createRun({ trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico' });
for (let i = 0; i < 300; i++) {
  const wB = C.rollWeather(r, { blind: C.BLIND_BY_ID.boss });
  if (!wB.boss) bossOk = false;
  const wN = C.rollWeather(r, { blind: C.BLIND_BY_ID.big });
  if (wN.boss) normalOk = false;
}
check('el jefe siempre juega con un cielo extremo', bossOk);
check('las ciegas normales nunca ven un cielo extremo', normalOk);

const ids = C.WEATHERS.filter((w) => w.boss).map((w) => w.id);
console.log('\n  extremos disponibles: ' + ids.join(', '));
console.log(fails ? '\n' + fails + ' FALLOS'
  : '\nTODO OK: ' + C.WEATHERS.filter((w) => !w.boss).length + ' climas con regla propia + ' +
    C.WEATHERS.filter((w) => w.boss).length + ' extremos de jefe');
process.exit(fails ? 1 : 0);
