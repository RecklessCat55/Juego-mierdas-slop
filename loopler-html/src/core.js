/* =====================================================================
   THE LOOPLER — HTML (fan remake, código original)
   Núcleo de simulación puro (sin DOM). Se usa tanto en el navegador
   como en Node para testear el balance.
   ===================================================================== */
(function (global) {
  'use strict';

  const TAU = Math.PI * 2;
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  /* ------------------------------------------------------------------
     v29 · AZAR SEMBRABLE
     Todo el azar del núcleo pasa por `rnd01()`. Con semilla (desafío diario)
     la run es idéntica para todo el mundo; sin semilla, azar normal.
     ------------------------------------------------------------------ */
  let SEED = null, seedState = 0;
  function rnd01() {
    if (SEED === null) return Math.random();
    seedState = (seedState + 0x6D2B79F5) | 0;
    let t = Math.imul(seedState ^ (seedState >>> 15), 1 | seedState);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }
  function setSeed(s) {                       // null → vuelve al azar del navegador
    SEED = (s === null || s === undefined) ? null : (s >>> 0);
    seedState = SEED === null ? 0 : SEED | 0;
    return SEED;
  }
  const getSeed = () => SEED;
  function seedOf(str) {                      // FNV-1a: texto (una fecha) → semilla
    let h = 2166136261;
    for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619); }
    return h >>> 0;
  }
  const rnd = (a, b) => a + rnd01() * (b - a);
  const pick = (arr) => arr[(rnd01() * arr.length) | 0];

  /* ------------------------------------------------------------------
     CONFIGURACIÓN GLOBAL (aquí se ajusta el balance)
     ------------------------------------------------------------------ */
  const CFG = {
    baseScorePerLap: 12,     // puntos base por vuelta
    baseGoldPerLap: 3,       // oro base por vuelta
    baseSpeed: 360,          // px/s de referencia
    speedMin: 80,
    speedMax: 2400,
    fuelMax: 12,             // respaldo si no se conoce el tipo de ciega
    // v22: el depósito es el ÚNICO límite de la ciega. No hay tope de vueltas:
    // gastas combustible y, si llegas a la meta con depósito de sobra, cobras.
    laps: { small: 16, big: 18, boss: 20 },  // litros de depósito por ciega
    fuelPerLap: 1.0,         // 1 vuelta = 1 de combustible
    wearMax: 100,            // desgaste máximo tolerado
    wearPerLap: 2.0,         // desgaste por vuelta a velocidad base (v22: el límite es el combustible)
    goalBase: 170,
    goalGrowth: 2.8,
    speedExp: 0.5,           // exponente de velocidad -> puntuación
    wearExp: 0.8,            // exponente de velocidad -> desgaste
    ghostsMax: 20,
    cardMaxLvl: 5,
    cardMax: 12,
    superMult: 3,
    potMultMax: 2,          // multiplicadores de bote por vuelta (Prisma/Rebote)
    potMultCap: 2.0,        // tope de cada multiplicador de bote
    anteMax: 8,             // la run se gana al superar el jefe del último ante
    // tope de cartas: la colección obliga a elegir
    charmMax: 3,
    gateMaxLvl: 10,
    sellRatio:0.6,
    maxBoxes: 8,
    // v32 · MODOS DE JUEGO
    rushTime: 90,              // segundos de la Vuelta rápida
    rushLaps: 26,              // depósito de la Vuelta rápida (vueltas de combustible)
    rushGoal: 900,             // meta por defecto de la Vuelta rápida
    // meta por circuito: 0,93 × lo que da un piloto pasivo con el kit de serie (medido)
    rushGoalByTrack: { ovalo: 970, autodromo: 910, ocho: 930, infinito: 890, trebol: 1140,
      corazon: 1260, estrella: 1110, lazo: 810, gema: 1760, ciclone: 1450,
      cacahuete: 750, hora: 1620, petalos: 810, nudo: 1200, doblecirculo: 950 },
    seasonLegs: 5,
    seasonStep: 2.12,          // Temporada: la meta de cada circuito sube ×2,12 (curva propia, más suave que el ante)
    seasonGoldK: 1.8,          // Temporada: los cierres pagan ×1,8 (hay 5 tiendas en toda la run, no 20)
    archMult: 1.3,             // bonus por mantener el arquetipo forzado
    duelK: 0.95,               // Duelo: Nyx llega a la meta en 0,95 × las vueltas previstas
    duelStart: 0.05,           // Duelo: ventaja de salida de Nyx (5 % de la meta)
    clearGold: (stage) => 26 + 9 * stage,
    goalScale: 1,              // perilla global de dificultad (1 = tabla tal cual)
    priceK: 2.2,               // v22: el oro tiene que apretar (antes todo era asequible)
    compactPrice: 60,          // fundir dos puertas iguales en una de +1 nivel
    hotSwapWear: 1.0,          // coste en desgaste de cambiar dos puertas en plena vuelta
    // oro por litro de combustible sobrante (como las manos que te sobran en Balatro)
    leftFuel: (stage) => 2 + 0.75 * stage,
    cardUpPrice: (lvl) => Math.round((32 + 28 * lvl) * 2.2),
    gateUpPrice: (lvl) => Math.round((20 + 14 * lvl + 8 * Math.max(0, lvl - 3) * Math.max(0, lvl - 3)) * 2.2),
    boxesPrice: (n) => Math.round((75 + 65 * n) * 2.2),
  };

  /* Meta base de cada ANTE (cada ante = 3 ciegas con multiplicadores 0.8 / 1.0 / 1.4).
     v20: tabla ajustada a mano para que cada ciega dure ~5-7 vueltas (ritmo de roguelike,
     run de 20-30 min). Se mide con test/v20-metrics.js: si las ciegas duran menos de 4
     vueltas, sube el valor del ante; si duran más de 9, bájalo. */
  // v22: dificultad exponencial. Cada ante multiplica la meta y, a la vez, el
  // combustible rinde menos vueltas (+13 % de consumo por ante): la presión crece
  // por los dos lados, no por un escalón.
  const GOAL_TABLE = [340, 4600, 13600, 27300, 48800, 71000, 103000, 165000];
  const goalFor = (ante) => {
    const i = Math.max(1, Math.round(ante)) - 1;
    const raw = i < GOAL_TABLE.length
      ? GOAL_TABLE[i]
      : GOAL_TABLE[GOAL_TABLE.length - 1] * Math.pow(1.55, i - GOAL_TABLE.length + 1);
    // perilla de calibración: CFG.goalScale se ajusta midiendo (ver test/fun-audit.js)
    return Math.round(raw * (CFG.goalScale == null ? 1 : CFG.goalScale));
  };

  /* ------------------------------------------------------------------
     GEOMETRÍA DE CIRCUITOS
     ------------------------------------------------------------------ */
  const WORLD = { w: 1040, h: 640 };

  function closedCatmullRom(pts, seg) {
    const n = pts.length, out = [];
    for (let i = 0; i < n; i++) {
      const p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
      for (let k = 0; k < seg; k++) {
        const t = k / seg, t2 = t * t, t3 = t2 * t;
        out.push([
          0.5 * (2 * p1[0] + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3),
          0.5 * (2 * p1[1] + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3),
        ]);
      }
    }
    return out;
  }

  function buildTrack(def) {
    let raw = [];
    if (def.param) {
      const N = def.samples || 420;
      for (let i = 0; i < N; i++) raw.push(def.param((i / N) * TAU));
    } else {
      raw = closedCatmullRom(def.waypoints, def.seg || 14);
    }
    // bbox
    let minx = Infinity, maxx = -Infinity, miny = Infinity, maxy = -Infinity;
    for (const p of raw) {
      if (p[0] < minx) minx = p[0];
      if (p[0] > maxx) maxx = p[0];
      if (p[1] < miny) miny = p[1];
      if (p[1] > maxy) maxy = p[1];
    }
    const m = 130;
    const sx = (WORLD.w - 2 * m) / Math.max(1e-6, maxx - minx);
    const sy = (WORLD.h - 2 * m) / Math.max(1e-6, maxy - miny);
    const s = Math.min(sx, sy);
    const cx = WORLD.w / 2 - ((minx + maxx) / 2) * s;
    const cy = WORLD.h / 2 - ((miny + maxy) / 2) * s;
    const pts = raw.map((p) => [p[0] * s + cx, p[1] * s + cy]);

    // longitudes acumuladas
    const cum = [0];
    for (let i = 1; i <= pts.length; i++) {
      const a = pts[i - 1], b = pts[i % pts.length];
      cum.push(cum[i - 1] + Math.hypot(b[0] - a[0], b[1] - a[1]));
    }
    const length = cum[pts.length];

    function at(d) {
      d = ((d % length) + length) % length;
      let lo = 0, hi = pts.length;
      while (lo < hi) { const mid = (lo + hi + 1) >> 1; if (cum[mid] <= d) lo = mid; else hi = mid - 1; }
      const i = Math.min(lo, pts.length - 1);
      const a = pts[i], b = pts[(i + 1) % pts.length];
      const seg = cum[i + 1] - cum[i] || 1;
      const t = (d - cum[i]) / seg;
      return {
        x: a[0] + (b[0] - a[0]) * t,
        y: a[1] + (b[1] - a[1]) * t,
        ang: Math.atan2(b[1] - a[1], b[0] - a[0]),
      };
    }

    const slots = [];
    const n = def.slots;
    const off = def.slotOffset == null ? 0.5 : def.slotOffset;
    for (let i = 0; i < n; i++) {
      const pos = (((i + off) / n) * length) % length;
      const p = at(pos);
      slots.push({ pos, x: p.x, y: p.y, ang: p.ang });
    }
    slots.sort((a, b) => a.pos - b.pos);

    return { id: def.id, nombre: def.nombre, pts, cum, length, at, slotList: slots, trait: def.trait || {}, desc: def.desc, look: def.look || {} };
  }

  /* ------------------------------------------------------------------
     CIRCUITOS (10) — cada uno con reglas propias
     ------------------------------------------------------------------ */
  const TRACK_DEFS = [
    {
      id: 'ovalo', nombre: 'Óvalo Solar', slots: 6,
      param: (t) => [Math.cos(t) * 1.05, Math.sin(t) * 0.62],
      trait: {}, look: { a: '#ffd166', b: '#ff8c42' },
      desc: 'Circuito de referencia. Sin ventajas ni castigos: ideal para aprender el ritmo.',
      tags: ['Neutro'],
    },
    {
      id: 'autodromo', nombre: 'Autódromo Largo', slots: 6,
      param: (t) => [Math.sign(Math.cos(t)) * Math.pow(Math.abs(Math.cos(t)), 0.42) * 1.15, Math.sign(Math.sin(t)) * Math.pow(Math.abs(Math.sin(t)), 0.42) * 0.56],
      trait: { speed: 1.12, wear: 1.12 }, look: { a: '#7bdff2', b: '#3b82f6' },
      desc: 'Rectas eternas: +12% velocidad, pero el motor sufre +12% de desgaste.',
      tags: ['Velocidad', 'Desgaste'],
    },
    {
      id: 'ocho', nombre: 'Ocho Cruzado', slots: 8,
      param: (t) => [Math.sin(t) * 1.05, Math.sin(t) * Math.cos(t) * 1.55],
      trait: { score: 1.15 }, look: { a: '#f472b6', b: '#a855f7' },
      desc: 'Se cruza sobre sí mismo: 8 ranuras y +15% de puntuación.',
      tags: ['Puntuación', 'Ranuras'],
    },
    {
      id: 'infinito', nombre: 'Infinito', slots: 7,
      param: (t) => [Math.cos(t) / (1 + Math.sin(t) * Math.sin(t)), (Math.sin(t) * Math.cos(t)) / (1 + Math.sin(t) * Math.sin(t)) * 1.9],
      trait: { gatePow: 1.22 }, look: { a: '#a3e635', b: '#22c55e' },
      desc: 'Símbolo de la búsqueda: las puertas son +22% potentes.',
      tags: ['Puertas'],
    },
    {
      id: 'trebol', nombre: 'Trébol Dorado', slots: 6,
      param: (t) => { const r = 0.56 + 0.44 * Math.cos(3 * t); return [r * Math.cos(t), r * Math.sin(t)]; },
      trait: { gold: 1.25 }, look: { a: '#fbbf24', b: '#f59e0b' },
      desc: 'Suerte de trébol: +25% de oro en cada vuelta.',
      tags: ['Oro'],
    },
    {
      id: 'corazon', nombre: 'Corazón de Metal', slots: 6,
      param: (t) => {
        const x = 16 * Math.pow(Math.sin(t), 3);
        const y = -(13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t));
        return [x / 17, y / 17];
      },
      trait: { fuel: 1.18 }, look: { a: '#fb7185', b: '#e11d48' },
      desc: 'Depósito ensanchado: +28% de combustible inicial.',
      tags: ['Combustible'],
    },
    {
      id: 'estrella', nombre: 'Estrella Rota', slots: 8,
      param: (t) => { const r = 0.62 + 0.38 * Math.cos(5 * t); return [r * Math.cos(t) * 1.08, r * Math.sin(t) * 1.08]; },
      trait: { score: 1.1, speed: 1.08 }, look: { a: '#fde047', b: '#facc15' },
      desc: 'Ocho ranuras y un poco de todo: +10% puntos, +8% velocidad.',
      tags: ['Puntuación', 'Ranuras'],
    },
    {
      id: 'lazo', nombre: 'Lazo', slots: 7,
      param: (t) => [Math.cos(t) * 1.1, Math.sin(t) * 0.55 + 0.42 * Math.sin(3 * t)],
      trait: { wear: 0.8, gold: 1.1 }, look: { a: '#34d399', b: '#059669' },
      desc: 'Curvas suaves en forma de lazo: -20% desgaste y +10% oro.',
      tags: ['Desgaste', 'Oro'],
    },
    {
      id: 'gema', nombre: 'Gema Pentagonal', slots: 7,
      waypoints: (() => { const a = []; for (let i = 0; i < 5; i++) { const t = -Math.PI / 2 + (i / 5) * TAU; a.push([Math.cos(t) * 1.05, Math.sin(t) * 1.05]); } return a; })(),
      trait: { score: 1.28, wear: 1.15 }, look: { a: '#c084fc', b: '#7c3aed' },
      desc: 'Aristas afiladas: +28% puntuación, +15% desgaste.',
      tags: ['Puntuación', 'Desgaste'],
    },
    {
      id: 'ciclone', nombre: 'Ciclón', slots: 8,
      param: (t) => {
        const r = 1 + 0.3 * Math.cos(4 * t);
        return [r * Math.cos(t) * 0.92, r * Math.sin(t) * 0.55];
      },
      trait: { speed: 1.2, fuel: 0.96, score: 1.05 }, look: { a: '#38bdf8', b: '#0ea5e9' },
      desc: 'Viento brutal: +20% velocidad y +5% puntos, pero -10% combustible.',
      tags: ['Velocidad', 'Combustible'],
    },
    {
      id: 'cacahuete', nombre: 'Cacahuete', slots: 7,
      param: (t) => [Math.cos(t) * 1.12, Math.sin(t) * 0.52 + 0.24 * Math.sin(t) * Math.cos(2 * t) * 2.0],
      trait: { gold: 1.15, fuel: 1.06 }, look: { a: '#fca5a5', b: '#f87171' },
      desc: 'Forma de cacahuete: +15% de oro y +12% de combustible.',
      tags: ['Oro', 'Combustible'],
    },
    {
      id: 'hora', nombre: 'Reloj de Arena', slots: 7,
      param: (t) => [Math.cos(t) * (0.72 + 0.28 * Math.cos(2 * t)) * 1.2, Math.sin(t) * 1.0],
      trait: { score: 1.18, fuel: 0.96 }, look: { a: '#fcd34d', b: '#d97706' },
      desc: 'Estrechamiento central: +18% puntos, -8% combustible.',
      tags: ['Puntuación', 'Combustible'],
    },
    {
      id: 'petalos', nombre: 'Flor de Seis', slots: 8,
      param: (t) => { const r = 0.64 + 0.36 * Math.cos(6 * t); return [r * Math.cos(t) * 1.05, r * Math.sin(t) * 1.05]; },
      trait: { gold: 1.2, gatePow: 1.1 }, look: { a: '#f9a8d4', b: '#db2777' },
      desc: 'Ocho ranuras: +20% oro y +10% potencia de puertas.',
      tags: ['Oro', 'Puertas', 'Ranuras'],
    },
    {
      id: 'nudo', nombre: 'Nudo', slots: 7,
      param: (t) => {
        const x = Math.sin(t) + 2 * Math.sin(2 * t);
        const y = Math.cos(t) - 2 * Math.cos(2 * t);
        return [x / 3, y / 3];
      },
      trait: { score: 1.25, speed: 1.1, wear: 1.2 }, look: { a: '#a78bfa', b: '#6d28d9' },
      desc: 'Trébol de cuatro hojas: +25% puntos, +10% velocidad, +20% desgaste.',
      tags: ['Puntuación', 'Velocidad', 'Desgaste'],
    },
    {
      id: 'doblecirculo', nombre: 'Doble Círculo', slots: 8,
      param: (t) => [Math.cos(t) * (1 + 0.22 * Math.cos(2 * t)), Math.sin(2 * t) * 0.58],
      trait: { score: 1.2, speed: 1.1 }, look: { a: '#60a5fa', b: '#2563eb' },
      desc: 'Dos círculos cruzados: +20% de puntuación y +10% de velocidad.',
      tags: ['Puntuación', 'Velocidad'],
    },
  ];

  const TRACKS = TRACK_DEFS.map((d) => {
    const t = buildTrack(d);
    t.tags = d.tags || [];
    t.order = TRACK_DEFS.indexOf(d);
    return t;
  });
  const trackById = (id) => TRACKS.find((t) => t.id === id) || TRACKS[0];

  /* ------------------------------------------------------------------
     COCHES (6)
     ------------------------------------------------------------------ */
  const CARS = [
    { id: 'escarabajo', nombre: 'Escarabajo', icono: '◎', color: '#ffd166', desc: '+27% de oro en todas las vueltas.', stats: { goldMult: 0.27 } },
    { id: 'cometa', nombre: 'Cometa', icono: '➤', color: '#7bdff2', desc: '+18% de velocidad base.', stats: { speedMult: 0.18 } },
    { id: 'cisterna', nombre: 'Camión Cisterna', icono: '▭', color: '#a3e635', desc: '+30% de vueltas de combustible.', stats: { fuelMaxMult: 0.3 } },
    { id: 'espectro', nombre: 'Espectro', icono: '✥', color: '#c084fc', desc: 'Empieza con 2 coches fantasma y +25% de su puntuación.', stats: { ghostMult: 0.25, ghosts: 2 } },
    { id: 'rayo', nombre: 'Rayo', icono: '⌁', color: '#fde047', desc: '+22% de potencia en todas las puertas.', stats: { gatePow: 0.22 } },
    { id: 'dado', nombre: 'Dado Cargado', icono: '▣', color: '#fb7185', desc: '+45% de suerte y +10% de oro.', stats: { luck: 0.45, goldMult: 0.12 } },
    { id: 'tractor', nombre: 'Tractor', icono: '⊞', color: '#a3e635', desc: '+22% de vueltas de combustible, -12% de velocidad.', stats: { fuelMaxMult: 0.22, speedMult: -0.12 } },
    { id: 'cohete', nombre: 'Cohete', icono: '➤', color: '#f97316', desc: '+35% de velocidad, pero +30% de desgaste.', stats: { speedMult: 0.35, wear: 0.3 } },
    { id: 'alquimista', nombre: 'Alquimista', icono: '⚗', color: '#22d3ee', desc: 'Las combinaciones valen +30% y +15% de oro.', stats: { goldMult: 0.15 }, comboHelp: 0.3 },
  ];
  const carById = (id) => CARS.find((c) => c.id === id) || CARS[0];

  /* ------------------------------------------------------------------
     PUERTAS (16) — se colocan en las ranuras del circuito
     fire(run, lvl, power)
     ------------------------------------------------------------------ */
  // el multiplicador de etapa acumula con rendimientos decrecientes (tope suave ~+5)
  function addStageMult(run, d) {
    const soft = 1 / (1 + Math.max(0, run.stageMult - 1) / 4);
    run.stageMult += d * soft;
  }
  function pot(run, base, power) { // suma puntuación base de la vuelta
    run.lapPot += base * run.stats.gatePow * power * run.stageMult;
  }
  // Multiplicadores de bote (Prisma, Rebote…): máx 2 por vuelta y ×2 cada uno.
  // Antes, Prisma + Ecos multiplicaban el bote ×32 por vuelta (build rota).
  function multPot(run, k) {
    run.lapMultN = (run.lapMultN || 0) + 1;
    if (run.lapMultN > CFG.potMultMax) { run.lapMultBlocked = true; return; }
    run.lapPot *= Math.min(k, CFG.potMultCap);
  }

  const GATE_DEFS = [
    {
      id: 'puntos', nombre: 'Puerta de Puntos', icono: '★', color: '#ffd166', precio: 25,
      desc: (l) => `+${Math.round(14 * l)} de puntuación base (x multiplicador de etapa).`,
      fire: (run, l, p) => pot(run, 14 * l, p),
    },
    {
      id: 'mult', nombre: 'Puerta Multiplicadora', icono: '✖', color: '#f472b6', precio: 60,
      desc: (l) => `+${(0.025 * l).toFixed(3)}x al multiplicador de etapa, para siempre en esta etapa.`,
      fire: (run, l, p) => { addStageMult(run, 0.025 * l * p * run.stats.gatePow); flash(run, run.lastSlot, `+${(0.025 * l * p).toFixed(2)}x`, '#f472b6'); },
    },
    {
      id: 'oro', nombre: 'Puerta Dorada', icono: '◈', color: '#fbbf24', precio: 30,
      desc: (l) => `+${round1(1.1 * l)} de oro al pasar.`,
      fire: (run, l, p) => apiGold(run, 1.1 * l * p, run.lastSlot),
    },
    {
      id: 'turbo', nombre: 'Puerta Turbo', icono: '»', color: '#7bdff2', precio: 45,
      desc: (l) => `+${Math.round(9 * l)} px/s permanentes durante la etapa.`,
      fire: (run, l, p) => { run.stageSpeed += 9 * l * p; flash(run, run.lastSlot, 'TURBO', '#7bdff2'); },
    },
    {
      id: 'fuel', nombre: 'Puerta de Repostaje', icono: 'F', color: '#4ade80', precio: 30,
      desc: (l) => `+${round1(3.5 * l)} de combustible al pasar.`,
      fire: (run, l, p) => {
        run.reUse = run.reUse || {};
        const used = run.reUse[run.lastSlot] || 0;
        if (used >= l) { flash(run, run.lastSlot, 'SIN USOS', '#94a3b8'); return; }
        run.reUse[run.lastSlot] = used + 1;
        run.fuel = Math.min(run.fuelMax, run.fuel + 1);
        flash(run, run.lastSlot, '+1 vuelta', '#4ade80');
      },
    },
    {
      id: 'taller', nombre: 'Puerta Taller', icono: '✇', color: '#38bdf8', precio: 30,
      desc: (l) => `-${round1(2.6 * l)} de desgaste al pasar.`,
      fire: (run, l, p) => { const g = 2.6 * l * p; run.wear = Math.max(0, run.wear - g); flash(run, run.lastSlot, `-${round1(g)}=`, '#38bdf8'); },
    },
    {
      id: 'fantasma', nombre: 'Puerta Fantasma', icono: '✥', color: '#c084fc', precio: 55,
      desc: (l) => `+1 coche fantasma (máx ${l * 4}); cada fantasma puntúa.`,
      fire: (run, l, p) => { run.ghosts = Math.min(l * 4, run.ghosts + 1); flash(run, run.lastSlot, '+G', '#c084fc'); },
    },
    {
      id: 'suerte', nombre: 'Puerta de la Suerte', icono: '▣', color: '#f9a8d4', precio: 50,
      desc: (l) => `${Math.round((0.18 + 0.03 * l) * 100)}% de probabilidad de +${Math.round(65 * l)} puntos.`,
      fire: (run, l, p) => {
        if (apiChance(run, 0.18 + 0.03 * l)) { pot(run, 65 * l, p * 1.4); flash(run, run.lastSlot, '¡SUERTE!', '#f9a8d4'); }
        else flash(run, run.lastSlot, '…', '#64748b');
      },
    },
    {
      id: 'cadena', nombre: 'Puerta Cadena', icono: '⛓', color: '#fda4af', precio: 65,
      desc: (l) => `Multiplica por ${(1.6 + 0.4 * (l - 1)).toFixed(1)}x la siguiente puerta de la vuelta.`,
      fire: (run, l) => { run.chain *= 1.6 + 0.4 * (l - 1); flash(run, run.lastSlot, 'CADENA', '#fda4af'); },
    },
    {
      id: 'eco', nombre: 'Puerta Eco', icono: '↻', color: '#94a3b8', precio: 70,
      desc: (l) => `Repite la puerta anterior al ${Math.round((0.55 + 0.12 * l) * 100)}%.`,
      fire: (run, l, p) => {
        if (run.lastGateDef) {
          const def = run.lastGateDef;
          const q = (0.55 + 0.12 * l) * p;
          def.fire(run, run.lastGateLvl, q);
          flash(run, run.lastSlot, 'ECO', '#94a3b8');
        }
      },
    },
    {
      id: 'derrape', nombre: 'Puerta Derrape', icono: '≋', color: '#fdba74', precio: 35,
      desc: (l) => `+${Math.round(18 * l)} puntos base y +2 de desgaste.`,
      fire: (run, l, p) => { pot(run, 18 * l, p); run.wear += 2; flash(run, run.lastSlot, 'DRIFT', '#fdba74'); },
    },
    {
      id: 'riesgo', nombre: 'Puerta de Riesgo', icono: '▲', color: '#ef4444', precio: 40,
      desc: (l) => `+${Math.round(20 * l)} puntos base, +3.5 de desgaste.`,
      fire: (run, l, p) => { pot(run, 20 * l, p); run.wear += 3.5; flash(run, run.lastSlot, 'RIESGO', '#ef4444'); },
    },
    {
      id: 'interes', nombre: 'Puerta de Interés', icono: '⌸', color: '#facc15', precio: 55,
      desc: (l) => `Oro = ${Math.round(1.5 * l)}% de la puntuación de la etapa (máx 30).`,
      fire: (run, l, p) => { const g = Math.min(30, run.scoreStage * 0.015 * l * (p || 1)); apiGold(run, g, run.lastSlot); },
    },
    {
      id: 'hito', nombre: 'Puerta Hito', icono: '⚑', color: '#e879f9', precio: 45,
      desc: (l) => `+${Math.round(12 * l)} de puntuación base por cada vuelta llevada en la etapa.`,
      fire: (run, l, p) => pot(run, 12 * l * Math.max(1, run.lapsStage), p * 0.6),
    },
    {
      id: 'ciclon', nombre: 'Puerta Ciclón', icono: '◌', color: '#22d3ee', precio: 75,
      desc: (l) => `Si vas rápido (+60% de la base), repite todas las puertas de puntos de la vuelta al ${Math.round((0.4 + 0.1 * l) * 100)}%.`,
      fire: (run, l, p) => {
        if (run.speed > CFG.baseSpeed * 1.6) {
          const q = (0.4 + 0.1 * l) * p * 0.5;
          const bonus = run.lapPot * q;
          run.lapPot += bonus;
          flash(run, run.lastSlot, 'CICLÓN', '#22d3ee');
        }
      },
    },
    {
      id: 'freno', nombre: 'Puerta de Freno', icono: 'P', color: '#93c5fd', precio: 35,
      desc: (l) => `-${Math.round(10 * l)} px/s en la etapa a cambio de +${Math.round(18 * l)} puntos base.`,
      fire: (run, l, p) => { run.stageSpeed = Math.max(-CFG.baseSpeed * 0.6, run.stageSpeed - 10 * l * p); pot(run, 18 * l, p); },
    },
    {
      id: 'vacio', nombre: 'Puerta Vacío', icono: '◯', color: '#6b7280', precio: 45,
      desc: (l) => `Quema ${round1(0.45 * l)} de vuelta de combustible para +${Math.round(24 * l)} puntos base.`,
      fire: (run, l, p) => {
        const want = 0.45 * l * p;
        const cost = Math.min(run.fuel, want);
        run.fuel -= cost;
        pot(run, 24 * l * p * (want > 0 ? cost / want : 0), 1);
        flash(run, run.lastSlot, 'VACÍO -' + round1(cost), '#6b7280');
      },
    },
    {
      id: 'rebote', nombre: 'Puerta Rebote', icono: '⤴', color: '#fca5a5', precio: 60,
      desc: (l) => `${Math.round((0.22 + 0.04 * l) * 100)}% de probabilidad de multiplicar x1.8 lo acumulado en la vuelta.`,
      fire: (run, l, p) => {
        if (apiChance(run, 0.22 + 0.04 * l)) {
          multPot(run, 1.8);
          flash(run, run.lastSlot, run.lapMultBlocked ? 'REBOTE · TOPE' : 'REBOTE x1.8', '#fca5a5');
        }
      },
    },
    {
      id: 'tormenta', nombre: 'Puerta Tormenta', icono: '⛈', color: '#818cf8', precio: 65,
      desc: (l) => `+5 de desgaste y +${(0.04 * l).toFixed(2)}x al multiplicador de etapa.`,
      fire: (run, l, p) => {
        run.wear += 5;
        addStageMult(run, 0.04 * l * p * run.stats.gatePow);
        flash(run, run.lastSlot, 'TORMENTA', '#818cf8');
      },
    },
    {
      id: 'ladron', nombre: 'Puerta Ladrona', icono: '◍', color: '#fcd34d', precio: 50,
      desc: (l) => `Roba ${Math.round(2 * l)}% de tu oro actual (máx 60).`,
      fire: (run, l, p) => { const g = Math.min(60, run.gold * 0.02 * l * (p || 1)); apiGold(run, g, run.lastSlot); },
    },
    {
      id: 'banco', nombre: 'Puerta Banco', icono: '⌂', color: '#fde68a', precio: 55,
      desc: (l) => `+${round1(2.5 * l)} de oro, y otro tanto por cada 10 vueltas de la etapa.`,
      fire: (run, l, p) => { apiGold(run, (2.5 * l + 2.5 * l * Math.floor(run.lapsStage / 10)) * (p || 1), run.lastSlot); },
    },
    {
      id: 'comodin', nombre: 'Puerta Comodín', icono: '⧉', color: '#e2e8f0', precio: 70,
      desc: () => 'Cuenta como la puerta anterior para las combinaciones.',
      fire: (run) => {
        const prev = run.lastGateDef ? run.lastGateDef.id : null;
        run.lapSeq.push(prev || 'puntos');
        run._seqOverride = true;
        flash(run, run.lastSlot, 'COMODÍN', '#e2e8f0');
      },
    },
    {
      id: 'reflejo', nombre: 'Puerta Reflejo', icono: '⇄', color: '#38bdf8', precio: 75,
      desc: (l) => `Repite la puerta anterior al ${Math.round((1.1 + 0.2 * l) * 100)}%.`,
      fire: (run, l, p) => {
        if (run.lastGateDef) { run.lastGateDef.fire(run, run.lastGateLvl, (1.1 + 0.2 * l) * p); flash(run, run.lastSlot, 'REFLEJO', '#38bdf8'); }
      },
    },
    {
      id: 'ancla', nombre: 'Puerta Ancla', icono: '⚓', color: '#94a3b8', precio: 40,
      desc: () => 'No acumulas desgaste en esta vuelta.',
      fire: (run) => { run.lapWearLock = true; flash(run, run.lastSlot, 'SIN DESGASTE', '#94a3b8'); },
    },
    {
      id: 'imanoro', nombre: 'Puerta Imán', icono: '◈', color: '#fcd34d', precio: 60,
      desc: () => 'Duplica el oro de esta vuelta (tope x8).',
      fire: (run, l, p) => {
        run.lapGoldMult = Math.min(8, (run.lapGoldMult || 1) * (1 + Math.min(1, p || 1)));
        flash(run, run.lastSlot, 'ORO x' + round1(run.lapGoldMult), '#fcd34d');
      },
    },
    {
      id: 'hiper', nombre: 'Puerta Hiperespacio', icono: '»', color: '#22d3ee', precio: 65,
      desc: (l) => `+${Math.round(15 * l)}% de la velocidad base durante la etapa.`,
      fire: (run, l) => { run.stageSpeed += CFG.baseSpeed * 0.15 * l; refreshSpeed(run); flash(run, run.lastSlot, 'HIPER', '#22d3ee'); },
    },
    {
      id: 'tributo', nombre: 'Puerta Tributo', icono: '◎', color: '#fbbf24', precio: 55,
      desc: (l) => `+${Math.round(8 * l)}% de tu oro actual como puntos base (máx ${Math.round(120 * l)}).`,
      fire: (run, l, p) => pot(run, Math.min(120 * l, run.gold * 0.08 * l), p),
    },
    {
      id: 'prisma', nombre: 'Puerta Prisma', icono: '◭', color: '#c084fc', precio: 70,
      desc: (l) => `Multiplica x${(1.1 + 0.1 * l).toFixed(2)} el botín de la vuelta (máx ${CFG.potMultMax} por vuelta).`,
      fire: (run, l, p) => {
        multPot(run, 1 + (0.1 + 0.1 * l) * Math.min(1, p || 1));
        flash(run, run.lastSlot, run.lapMultBlocked ? 'PRISMA · TOPE' : 'PRISMA', '#c084fc');
      },
    },
    {
      id: 'anillo', nombre: 'Puerta Anillo', icono: '◯', color: '#f9a8d4', precio: 60,
      desc: (l) => `Las combinaciones de esta vuelta valen +${Math.round(20 * l)}%.`,
      fire: (run, l) => { run.comboBoost += 0.2 * l; flash(run, run.lastSlot, 'COMBO+', '#f9a8d4'); },
    },
    {
      id: 'sifon', nombre: 'Puerta Sifón', icono: '⊘', color: '#fb923c', precio: 65,
      desc: (l) => `Convierte TODO tu desgaste en puntos (x${(3 + l).toFixed(0)}) y lo repara.`,
      fire: (run, l, p) => {
        const w = run.wear;
        run.wear = 0;
        pot(run, w * (3 + l), p);
        flash(run, run.lastSlot, `-${Math.round(w)}=`, '#fb923c');
      },
    },
    {
      id: 'dado', nombre: 'Puerta Dado', icono: '⚄', color: '#e879f9', precio: 50,
      desc: (l) => `Efecto aleatorio al doble: puntos, oro o turbo (x${l}).`,
      fire: (run, l, p) => {
        const r = rnd01();
        if (r < 0.34) { pot(run, 28 * l, p); flash(run, run.lastSlot, 'PUNTOS', '#e879f9'); }
        else if (r < 0.67) { apiGold(run, 7 * l, run.lastSlot); }
        else { run.stageSpeed += 12 * l; refreshSpeed(run); flash(run, run.lastSlot, 'TURBO', '#e879f9'); }
      },
    },
    {
      id: 'onda', nombre: 'Puerta Onda', icono: '≋', color: '#5eead4', precio: 60,
      desc: (l) => `+${Math.round(20 * l)} puntos base por cada puerta distinta tocada en la vuelta.`,
      fire: (run, l, p) => pot(run, 20 * l * Math.max(1, new Set(run.lapSeq).size), p),
    },
    {
      id: 'faro', nombre: 'Puerta Faro', icono: '☼', color: '#fde047', precio: 55,
      desc: (l) => `+${round1(1.4 * l)} de oro por cada puerta distinta de la vuelta.`,
      fire: (run, l, p) => apiGold(run, 1.4 * l * (p || 1) * Math.max(1, new Set(run.lapSeq).size), run.lastSlot),
    },
    {
      id: 'conversor', nombre: 'Puerta Conversora', icono: '⌁', color: '#a78bfa', precio: 50,
      desc: (l) => `Convierte ${round1(0.4 * l)} de vuelta en +${Math.round(25 * l)} puntos base.`,
      fire: (run, l, p) => {
        const want = 0.4 * l * p;
        const cost = Math.min(run.fuel, want);
        run.fuel -= cost;
        pot(run, 25 * l * p * (want > 0 ? cost / want : 0), 1);
      },
    },
  ];
  /* v22 · POOL DE PUERTAS: 36 puertas con 6 ranuras diluían la oferta (el jugador
     tocaba 6-8 por run y 12 no se veían nunca). Se retiran del pool 12 redundantes;
     siguen existiendo para cartas, reliquias y partidas guardadas. */
  const GATE_RETIRED = ['fantasma', 'tributo', 'onda', 'hito', 'turbo', 'conversor',
    'amortiguador', 'inyeccionp', 'derrape', 'freno', 'dado', 'tormenta'];
  const GATE_BY_ID = {};
  GATE_DEFS.push(
    { id: 'amortiguador', nombre: 'Puerta Amortiguador', icono: '◼', color: '#94a3b8', precio: 35,
      req: { k: 'runs', n: 5 },
      desc: (l) => `-${Math.round(8 * l)} de desgaste al pasar.`,
      fire: (run, l, p) => { run.wear = Math.max(0, run.wear - 8 * l * p); flash(run, run.lastSlot, '-' + Math.round(8 * l * p) + ' desgaste', '#94a3b8'); } },
    { id: 'inyeccionp', nombre: 'Puerta Inyección', icono: '◑', color: '#4ade80', precio: 40,
      req: { k: 'combos', n: 10 },
      desc: (l) => `+${round1(0.4 * l)} de combustible al pasar.`,
      fire: (run, l, p) => { const add = 0.4 * l * p; run.fuel = Math.min(run.fuelMax, run.fuel + add); flash(run, run.lastSlot, '+' + round1(add) + ' vuelta', '#4ade80'); } }
  );
  GATE_DEFS.forEach((g) => (GATE_BY_ID[g.id] = g));

  /* ------------------------------------------------------------------
     CARTAS (32) — se draftean y se mejoran
     stats(lvl) devuelve modificadores acumulables
     hooks: onLap / onGate / onStageStart
     ------------------------------------------------------------------ */
  const CARDS = [
    // ---- Pasivas de puntuación
    { id: 'motor', nombre: 'Motor Forjado', icono: '✇', rareza: 'comun', precio: 40, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(9 * l)}% de puntuación por vuelta.`, stats: (l) => ({ scoreMult: 0.09 * l }) },
    { id: 'apuesta', nombre: 'Apuesta Salvaje', icono: '◉', rareza: 'rara', precio: 55, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(38 * l)}% de puntuación, pero +${Math.round(18 * l)}% de desgaste.`,
      stats: (l) => ({ scoreMult: 0.38 * l, wear: 0.18 * l }) },
    { id: 'banquero', nombre: 'Banquero', icono: '▤', rareza: 'rara', precio: 50, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(14 * l)}% de oro, -${Math.round(5 * l)}% de puntuación.`,
      stats: (l) => ({ goldMult: 0.14 * l, scoreMult: -0.05 * l }) },
    { id: 'amplificador', nombre: 'Amplificador', icono: '⌁', rareza: 'epica', precio: 70, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(20 * l)}% de potencia en las puertas.`, stats: (l) => ({ gatePow: 0.2 * l }) },
    { id: 'condensador', nombre: 'Condensador', icono: '◍', rareza: 'comun', precio: 45, tipo: 'Pasiva',
      desc: (l) => `Cada coche fantasma puntúa +${Math.round(30 * l)}% más.`, stats: (l) => ({ ghostMult: 0.3 * l }) },

    // ---- Pasivas de velocidad
    { id: 'aleron', nombre: 'Alerón Activo', icono: '➶', rareza: 'comun', precio: 45, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(12 * l)}% de velocidad.`, stats: (l) => ({ speedMult: 0.12 * l }) },
    { id: 'sobrecarga', nombre: 'Sobrecarga', icono: '▬', rareza: 'rara', precio: 55, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(28 * l)}% de velocidad y +${Math.round(14 * l)}% de consumo.`,
      stats: (l) => ({ speedMult: 0.28 * l, fuel: 0.04 * l }) },
    { id: 'chasis', nombre: 'Chasis Ligero', icono: '✒', rareza: 'comun', precio: 50, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(8 * l)}% de velocidad y +${Math.round(6 * l)}% de desgaste.`,
      stats: (l) => ({ speedMult: 0.08 * l, wear: 0.06 * l }) },
    { id: 'tunel', nombre: 'Túnel de Viento', icono: '≫', rareza: 'comun', precio: 40, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(26 * l)} px/s fijos de velocidad.`, stats: (l) => ({ speedFlat: 26 * l }) },

    // ---- Pasivas de recursos
    { id: 'deposito', nombre: 'Depósito Extra', icono: '▭', rareza: 'comun', precio: 40, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(8 * l)}% de vueltas de combustible.`, stats: (l) => ({ fuelMaxMult: 0.08 * l }) },
    { id: 'inyeccion', nombre: 'Inyección Magra', icono: '◌', rareza: 'rara', precio: 50, tipo: 'Pasiva',
      desc: (l) => `-${Math.round(10 * l)}% de consumo por vuelta (máx 60%).`, stats: (l) => ({ fuelEff: 0.1 * l }) },
    { id: 'neumaticos', nombre: 'Neumáticos Blandos', icono: '◎', rareza: 'comun', precio: 45, tipo: 'Pasiva',
      desc: (l) => `-${Math.round(12 * l)}% de desgaste por vuelta (máx 65%).`, stats: (l) => ({ wearEff: 0.12 * l }) },
    { id: 'iman', nombre: 'Imán de Oro', icono: '⊂', rareza: 'comun', precio: 40, tipo: 'Pasiva',
      desc: (l) => `+${2 * l} de oro fijo por vuelta.`, stats: (l) => ({ goldFlat: 2 * l }) },
    { id: 'trebol', nombre: 'Trébol de Cinco', icono: '✤', rareza: 'rara', precio: 50, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(14 * l)}% de suerte (afecta a todo lo aleatorio).`, stats: (l) => ({ luck: 0.14 * l }) },

    // ---- Disparos por vuelta
    { id: 'chispa', nombre: 'Chispa', icono: '✧', rareza: 'comun', precio: 35, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${Math.round(16 * l)} de puntuación base.`,
      onLap: (run, l, api) => api.score(40 * l) },
    { id: 'interes', nombre: 'Interés Compuesto', icono: '↗', rareza: 'epica', precio: 75, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${(0.4 * l).toFixed(1)}% al multiplicador de etapa (se acumula).`,
      onLap: (run, l) => { addStageMult(run, 0.004 * l); } },
    { id: 'lucido', nombre: 'Sueño Lúcido', icono: 'z', rareza: 'rara', precio: 55, tipo: 'Vuelta',
      desc: (l) => `Cada 5 vueltas: +${Math.round(45 * l)} de puntuación base.`,
      onLap: (run, l, api) => { if (run.lapsStage % 5 === 0) api.score(110 * l); } },
    { id: 'fiebre', nombre: 'Fiebre de Combustible', icono: '△', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `Con menos del 35% de combustible: +${Math.round(45 * l)}% de puntuación esa vuelta.`,
      onLap: (run, l, api) => { if (run.fuel < run.fuelMax * 0.35) api.mult(0.45 * l); } },
    { id: 'ultima', nombre: 'Última Vuelta', icono: '⏱', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `A partir de la vuelta 30 de la etapa: +${Math.round(22 * l)}% de puntuación.`,
      onLap: (run, l, api) => { if (run.lapsStage >= 30) api.mult(0.22 * l); } },
    { id: 'derrape', nombre: 'Derrape Largo', icono: '◎', rareza: 'comun', precio: 45, tipo: 'Vuelta',
      desc: (l) => `Con más de 55 de desgaste: +${Math.round(40 * l)} de puntuación base por vuelta.`,
      onLap: (run, l, api) => { if (run.wear > 55) api.score(40 * l); } },
    { id: 'fantasmal', nombre: 'Eco Fantasmal', icono: '≋', rareza: 'rara', precio: 55, tipo: 'Vuelta',
      desc: (l) => `Cada 4 vueltas aparece 1 coche fantasma (máx ${8 + 2 * l}).`,
      onLap: (run, l, api) => { if (run.lapsStage % 4 === 0) api.ghost(1); } },
    { id: 'marea', nombre: 'Marea', icono: '≈', rareza: 'comun', precio: 40, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${2 * l} px/s permanentes durante la etapa.`,
      onLap: (run, l) => { run.stageSpeed += 2 * l; } },
    { id: 'doble', nombre: 'Doble o Nada', icono: '▦', rareza: 'epica', precio: 70, tipo: 'Vuelta',
      desc: (l) => `${Math.round(10 + 2 * l)}% por vuelta de x3 puntuación y +6 de desgaste.`,
      onLap: (run, l, api) => { if (api.chance(0.1 + 0.02 * l)) { api.mult(2); run.wear += 6; } } },
    { id: 'hito', nombre: 'Hito de Vuelta', icono: '⚑', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${Math.round(2.4 * l)} de puntuación base por vuelta llevada en la etapa.`,
      onLap: (run, l, api) => api.score(6 * l * run.lapsStage) },
    { id: 'recoleccion', nombre: 'Recolección', icono: '◈', rareza: 'comun', precio: 40, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${Math.round(3 * l)} de oro.`,
      onLap: (run, l, api) => api.gold(5 * l) },

    // ---- Disparos por puerta
    { id: 'mult_puerta', nombre: 'Resonancia de Puerta', icono: '⊟', rareza: 'epica', precio: 70, tipo: 'Puerta',
      desc: (l) => `Cada puerta: +${(0.6 * l).toFixed(1)}% al multiplicador de etapa.`,
      onGate: (run, l) => { addStageMult(run, 0.006 * l); } },
    { id: 'dorada', nombre: 'Toque Dorado', icono: '◆', rareza: 'comun', precio: 40, tipo: 'Puerta',
      desc: (l) => `Cada puerta: +${Math.round(1.6 * l)} de oro.`,
      onGate: (run, l, api) => api.gold(1.6 * l) },
    { id: 'rapida', nombre: 'Paso Rápido', icono: '≋', rareza: 'comun', precio: 45, tipo: 'Puerta',
      desc: (l) => `Cada puerta: +${2 * l} px/s durante la etapa.`,
      onGate: (run, l) => { run.stageSpeed += 2 * l; } },
    { id: 'fria', nombre: 'Puerta Fría', icono: '❄', rareza: 'comun', precio: 45, tipo: 'Puerta',
      desc: (l) => `Cada puerta: -${round1(1.2 * l)} de desgaste.`,
      onGate: (run, l) => { run.wear = Math.max(0, run.wear - 1.2 * l); } },
    { id: 'afinidad', nombre: 'Afinidad', icono: '▩', rareza: 'rara', precio: 55, tipo: 'Puerta',
      desc: (l) => `Cada 5ª puerta de la vuelta: +${Math.round(60 * l)} de puntuación base.`,
      onGate: (run, l, api) => { if (run.gatesThisLap > 0 && run.gatesThisLap % 5 === 0) api.score(150 * l); } },
    { id: 'rele', nombre: 'Relé', icono: '⌁', rareza: 'rara', precio: 55, tipo: 'Puerta',
      desc: (l) => `Si la puerta es de puntos, riesgo, derrape o suerte: +${Math.round(14 * l)} base extra.`,
      onGate: (run, l, api, g) => { if (['puntos', 'riesgo', 'derrape', 'suerte', 'hito'].includes(g.id)) api.score(32 * l); } },

    // ---- Meta / etapa
    { id: 'contrato', nombre: 'Contrato', icono: '▤', rareza: 'comun', precio: 45, tipo: 'Etapa',
      desc: (l) => `Al empezar cada etapa: +${Math.round(30 * l)} de oro.`,
      onStageStart: (run, l, api) => api.gold(30 * l) },
    { id: 'prima', nombre: 'Prima de Seguro', icono: '⛨', rareza: 'comun', precio: 50, tipo: 'Etapa',
      desc: (l) => `+${Math.round(8 * l)}% de vueltas de combustible en cada ciega.`,
      stats: (l) => ({ fuelMaxMult: 0.08 * l }) },
    { id: 'legado', nombre: 'Legado', icono: '★', rareza: 'epica', precio: 80, tipo: 'Etapa',
      desc: (l) => `Al empezar cada etapa: +${Math.round(25 * l)}% al multiplicador de etapa.`,
      onStageStart: (run, l) => { addStageMult(run, 0.25 * l); } },
    { id: 'limite', nombre: 'Límite de Velocidad', icono: '⚠', rareza: 'comun', precio: 40, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(16 * l)}% de puntuación y -${Math.round(10 * l)}% de desgaste, pero -${Math.round(8 * l)}% de velocidad.`,
      stats: (l) => ({ scoreMult: 0.16 * l, wearEff: 0.1 * l, speedMult: -0.08 * l }) },
    { id: 'tanque', nombre: 'Tanque Sellado', icono: '⛨', rareza: 'rara', precio: 55, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(6 * l)}% de vueltas de combustible y -${Math.round(6 * l)}% de desgaste.`,
      stats: (l) => ({ fuelMaxMult: 0.06 * l, wearEff: 0.06 * l }) },
    { id: 'patrocinador', nombre: 'Patrocinador', icono: '➤', rareza: 'rara', precio: 55, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(18 * l)}% de oro y +${2 * l} de oro fijo por vuelta.`,
      stats: (l) => ({ goldMult: 0.18 * l, goldFlat: 2 * l }) },
    { id: 'combustion', nombre: 'Postcombustión', icono: '✹', rareza: 'comun', precio: 45, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta quema 0.2 de vuelta extra y da +${Math.round(30 * l)} de puntuación base.`,
      onLap: (run, l, api) => { run.fuel = Math.max(0, run.fuel - 0.2); api.score(70 * l); } },
    { id: 'mecanico', nombre: 'Equipo Mecánico', icono: '✇', rareza: 'rara', precio: 55, tipo: 'Vuelta',
      desc: (l) => `Cada 10 vueltas repara ${Math.round(4 * l)} de desgaste.`,
      onLap: (run, l) => { if (run.lapsStage % 10 === 0) run.wear = Math.max(0, run.wear - 4 * l); } },
    { id: 'inversor', nombre: 'Inversor', icono: '↗', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${Math.round(1.5 * l)}% de tu oro actual (máx 30).`,
      onLap: (run, l, api) => api.gold(Math.min(30, run.gold * 0.015 * l)) },
    { id: 'frenesi', nombre: 'Frenesí', icono: '✹', rareza: 'epica', precio: 70, tipo: 'Vuelta',
      desc: (l) => `Cada 3ª vuelta: x2 puntuación de la vuelta y +3 de desgaste.`,
      onLap: (run, l, api) => { if (run.lapsStage % 3 === 0) { api.mult(1); run.wear += 3; } } },
    { id: 'cadena_oro', nombre: 'Cadena Dorada', icono: '⛓', rareza: 'comun', precio: 45, tipo: 'Puerta',
      desc: (l) => `Cada 4ª puerta de la vuelta: +${Math.round(9 * l)} de oro.`,
      onGate: (run, l, api) => { if (run.gatesThisLap > 0 && run.gatesThisLap % 4 === 0) api.gold(9 * l); } },
    { id: 'fiebre_oro', nombre: 'Fiebre de Oro', icono: '◈', rareza: 'rara', precio: 55, tipo: 'Vuelta',
      desc: (l) => `Si tienes más de 400 de oro: +${Math.round(22 * l)} de puntuación base por vuelta.`,
      onLap: (run, l, api) => { if (run.gold > 400) api.score(22 * l); } },
    { id: 'seguro', nombre: 'Todo Riesgo Cubierto', icono: '▤', rareza: 'rara', precio: 55, tipo: 'Vuelta',
      desc: (l) => `Una vez por etapa, si el desgaste pasa de 70 se repara hasta ${Math.round(70 - 18 * l)}.`,
      onLap: (run, l) => {
        if (!run.wearSafe && run.wear > 70) { run.wearSafe = true; run.wear = Math.max(0, 70 - 18 * l); }
      } },

    // ---- v3: sinergia con combinaciones y sistemas nuevos
    { id: 'malabarista', nombre: 'Malabarista', icono: '✷', rareza: 'rara', precio: 65, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: las combinaciones valen +${Math.round(30 * l)}%.`,
      onLap: (run, l, api) => api.combo(0.3 * l) },
    { id: 'coreografo', nombre: 'Coreógrafo', icono: '♪', rareza: 'epica', precio: 80, tipo: 'Vuelta',
      desc: (l) => `Cada combinación activa: +${Math.round(12 * l)}% de puntuación esa vuelta.`,
      onLap: (run, l, api) => { const n = run.lapComboCount || 0; if (n) api.mult(0.12 * l * n); } },
    { id: 'contorsionista', nombre: 'Contorsionista', icono: '✳', rareza: 'comun', precio: 45, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(9 * l)}% de puntuación y +${Math.round(9 * l)}% de velocidad.`,
      stats: (l) => ({ scoreMult: 0.09 * l, speedMult: 0.09 * l }) },
    { id: 'prestidigitador', nombre: 'Prestidigitador', icono: '⌃', rareza: 'comun', precio: 45, tipo: 'Puerta',
      desc: (l) => `Cada puerta: ${Math.round(10 * l)}% de probabilidad de +3 oro.`,
      onGate: (run, l, api) => { if (api.chance(0.1 * l)) api.gold(3); } },
    { id: 'ecopuro', nombre: 'Eco Puro', icono: '↻', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta repite la última puerta disparada al ${Math.round((30 + 8 * l))}%.`,
      onLap: (run, l) => { if (run.lastGateDef) run.lastGateDef.fire(run, run.lastGateLvl, (0.3 + 0.08 * l)); } },
    { id: 'acumulador', nombre: 'Acumulador', icono: '▬', rareza: 'comun', precio: 45, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${round1(2 * l)} de puntuación base por la raíz de las vueltas de la etapa.`,
      onLap: (run, l, api) => api.score(5 * l * Math.sqrt(Math.max(1, run.lapsStage))) },
    { id: 'pirotecnico', nombre: 'Pirotécnico', icono: '✸', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `Cada 5 vueltas: +${Math.round(90 * l)} de puntuación base y +5 de desgaste.`,
      onLap: (run, l, api) => { if (run.lapsStage % 5 === 0) { api.score(220 * l); run.wear += 5; } } },
    { id: 'ingeniero', nombre: 'Ingeniero', icono: '✇', rareza: 'comun', precio: 50, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${round1(0.6 * l)} de oro por cada puerta colocada.`,
      onLap: (run, l, api) => api.gold(0.6 * l * run.slots.filter((x) => x != null).length) },
    { id: 'metronomo', nombre: 'Metrónomo', icono: '♫', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `Si el multiplicador de etapa pasa de 4: +${Math.round(25 * l)}% de puntuación.`,
      onLap: (run, l, api) => { if (run.stageMult > 4) api.mult(0.25 * l); } },
    { id: 'seguro_vida', nombre: 'Seguro de Vida', icono: '⛨', rareza: 'comun', precio: 50, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(18 * l)}% de combustible máximo y -${Math.round(8 * l)}% de desgaste.`,
      stats: (l) => ({ fuelMaxMult: 0.06 * l, wearEff: 0.08 * l }) },
    { id: 'casino', nombre: 'Casino', icono: '▦', rareza: 'rara', precio: 60, tipo: 'Vuelta',
      desc: (l) => `${Math.round(8 + 2 * l)}% por vuelta de duplicar el oro de esa vuelta.`,
      onLap: (run, l, api) => { if (api.chance(0.08 + 0.02 * l)) run.lapGoldMult = (run.lapGoldMult || 1) * 2; } },
    { id: 'ferrocarril', nombre: 'Ferrocarril', icono: '⊟', rareza: 'rara', precio: 60, tipo: 'Etapa',
      desc: (l) => `Al empezar cada etapa: +${round1(0.3 * l)} al multiplicador de etapa.`,
      onStageStart: (run, l) => { addStageMult(run, 0.3 * l); } },
    { id: 'brujula', nombre: 'Brújula', icono: '✧', rareza: 'rara', precio: 55, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(15 * l)}% de potencia de las puertas.`,
      stats: (l) => ({ gatePow: 0.15 * l }) },
    { id: 'colibri', nombre: 'Colibrí', icono: '➤', rareza: 'comun', precio: 45, tipo: 'Vuelta',
      desc: (l) => `Cada vuelta: +${4 * l} px/s permanentes en la etapa.`,
      onLap: (run, l) => { run.stageSpeed += 4 * l; } },
    { id: 'doble_vida', nombre: 'Segunda Oportunidad', icono: '♥', rareza: 'epica', precio: 85, tipo: 'Etapa',
      desc: () => 'Una vez por run: si el coche va a morir, sobrevive con 30 de combustible y 55 de desgaste.',
      onStageStart: (run) => { run.doubleLife = true; } },
    { id: 'cronos', nombre: 'Cronos', icono: '⏳', rareza: 'rara', precio: 55, tipo: 'Pasiva',
      desc: (l) => `+${Math.round(24 * l)}% de velocidad, -${Math.round(10 * l)}% de combustible máximo.`,
      stats: (l) => ({ speedMult: 0.24 * l, fuelMaxMult: -0.04 * l }) },
  ];

  /* ------------------------------------------------------------------
     KITS INICIALES: con qué empiezas la run (decisión de build temprana)
     ------------------------------------------------------------------ */
  const KITS = [
    { id: 'clasico', nombre: 'Clásico', icono: '=', color: '#7bdff2',
      desc: '2× Puntos + Multiplicadora. La primera vuelta ya hace Doblete.',
      gates: ['puntos', 'puntos', 'mult'] },
    { id: 'turbo', nombre: 'Turbo', icono: '»', color: '#38bdf8',
      desc: 'Puntos + Turbo + Multiplicadora. Arranca más rápido, puntúa antes.',
      gates: ['puntos', 'turbo', 'mult'] },
    { id: 'comercio', nombre: 'Comercio', icono: '◈', color: '#ffd166',
      desc: '2× Puntos + Dorada. Menos chispa, pero la primera tienda se paga sola.',
      gates: ['puntos', 'oro', 'interes'] },
  ];
  const KIT_BY_ID = {};
  KITS.forEach((k) => (KIT_BY_ID[k.id] = k));

  /* ------------------------------------------------------------------
     CIEGAS Y JEFES (estructura tipo Balatro)
     3 ciegas por ante: pequeña → grande → JEFE. Solo los jefes y las
     ciegas grandes alteran las reglas.
     ------------------------------------------------------------------ */
  const BLINDS = [
    // mult = exigencia de la ciega. v22: sube el listón para que ninguna ciega sea
    // un trámite (antes 0,8 / 1,0 / 1,4 y se superaban el 100 % con el doble de margen).
    { id: 'small', nombre: 'Ciega pequeña', icono: '▸', color: '#7bdff2', mult: 1.15, clear: 1.0, corto: 'PEQUEÑA' },
    { id: 'big', nombre: 'Ciega grande', icono: '▸▸', color: '#c084fc', mult: 1.7, clear: 1.5, corto: 'GRANDE' },
    { id: 'boss', nombre: 'Ciega jefe', icono: '☠', color: '#ef4444', mult: 2.0, clear: 2.2, corto: 'JEFE' },
  ];
  const BLIND_BY_ID = {};
  BLINDS.forEach((b) => (BLIND_BY_ID[b.id] = b));

  const BOSSES = [
    { id: 'oxidado', nombre: 'El Óxido', icono: '✖', color: '#f97316', desc: 'El desgaste no se puede reparar.', mod: { noRepair: true } },
    { id: 'recaudador', nombre: 'El Recaudador', icono: '◈', color: '#fbbf24', desc: 'Las puertas no dan oro (la base por vuelta sí).', mod: { noGold: true } },
    { id: 'apagon', nombre: 'Apagón', icono: '◐', color: '#a78bfa', desc: 'Las combinaciones no dan multiplicador.', mod: { noCombo: true } },
    { id: 'sequia', nombre: 'Sequía Total', icono: '▽', color: '#f59e0b', desc: 'Ninguna puerta repone combustible.', mod: { noFuel: true } },
    { id: 'contador', nombre: 'El Contador', icono: '▤', color: '#38bdf8', desc: 'La potencia de las puertas se reduce a la mitad.', mod: { gatePow: 0.5 } },
    { id: 'muro', nombre: 'El Muro', icono: '▮', color: '#94a3b8', desc: 'Meta +40%, pero el oro al superarla se duplica.', mod: { goal: 1.4, clearGold: 2 } },
    { id: 'gemelo', nombre: 'El Gemelo', icono: '⧗', color: '#22d3ee', desc: 'Solo se disparan las 4 primeras ranuras.', mod: { slotsCut: 4 } },
    { id: 'sifon', nombre: 'El Sifón', icono: '∇', color: '#34d399', desc: 'Pierdes 0,4 de vuelta extra por vuelta.', mod: { fuelDrain: 0.4 } },
    { id: 'caos', nombre: 'Caos', icono: '⌁', color: '#f472b6', desc: 'Tus puertas se barajan al azar cada vuelta.', mod: { shuffle: true } },
    { id: 'vacio', nombre: 'Coro Vacío', icono: '✥', color: '#c084fc', desc: 'Los coches fantasma no puntúan.', mod: { noGhost: true } },
    { id: 'canicula', nombre: 'Canícula', icono: '△', color: '#fb923c', desc: '+70% de desgaste por vuelta.', mod: { wear: 1.7 } },
    { id: 'letargo', nombre: 'Letargo', icono: '≪', color: '#7dd3fc', desc: 'Un 30% menos de velocidad.', mod: { speed: 0.7 } },
    { id: 'avaro', nombre: 'El Avaro', icono: '⌸', color: '#eab308', desc: 'Sin intereses y la meta sube un 20%.', mod: { goal: 1.2, noInterest: true } },
    { id: 'arquitecto', nombre: 'El Arquitecto', icono: '▦', color: '#818cf8', desc: 'Una puerta repetida justo después de sí misma rinde la mitad.', mod: { repeatPenalty: 0.5 } },
  ];
  const BOSS_BY_ID = {};
  BOSSES.forEach((b) => (BOSS_BY_ID[b.id] = b));

  /* ------------------------------------------------------------------
     RELIQUIAS (charms) — tercera capa, solo 3 a la vez
     ------------------------------------------------------------------ */
  const CHARMS = [
    { id: 'corona', nombre: 'Corona Rota', icono: '♛', rareza: 'epica', precio: 110, tipo: 'Reliquia',
      desc: () => '+40% de puntuación en todas las vueltas.', stats: () => ({ scoreMult: 0.4 }) },
    { id: 'balanza', nombre: 'Balanza de Oro', icono: '≡', rareza: 'rara', precio: 95, tipo: 'Reliquia',
      desc: () => '+40% de oro y +2 de oro fijo por vuelta.', stats: () => ({ goldMult: 0.4, goldFlat: 2 }) },
    { id: 'motor_eterno', nombre: 'Motor Eterno', icono: '▲', rareza: 'rara', precio: 100, tipo: 'Reliquia',
      desc: () => '+30% de velocidad y -5% de vueltas de combustible.', stats: () => ({ speedMult: 0.3, fuelMaxMult: -0.05 }) },
    { id: 'corazon_acero', nombre: 'Corazón de Acero', icono: '♥', rareza: 'rara', precio: 95, tipo: 'Reliquia',
      desc: () => '-30% de desgaste y +10% de vueltas de combustible.', stats: () => ({ wearEff: 0.3, fuelMaxMult: 0.1 }) },
    { id: 'ojo_combo', nombre: 'Ojo de Combos', icono: '◉', rareza: 'epica', precio: 120, tipo: 'Reliquia',
      desc: () => 'Las combinaciones de cada vuelta valen +50%.',
      onLap: (run, l, api) => api.combo(0.5) },
    { id: 'trebol_oro', nombre: 'Trébol de Oro', icono: '✤', rareza: 'comun', precio: 80, tipo: 'Reliquia',
      desc: () => '+60% de suerte.', stats: () => ({ luck: 0.6 }) },
    { id: 'espejo_roto', nombre: 'Espejo Roto', icono: '◫', rareza: 'rara', precio: 100, tipo: 'Reliquia',
      desc: () => '+25% de potencia de las puertas.', stats: () => ({ gatePow: 0.25 }) },
    { id: 'pacto', nombre: 'Pacto Oscuro', icono: '⍟', rareza: 'epica', precio: 120, tipo: 'Reliquia',
      desc: () => '+70% de puntuación, pero +35% de desgaste.', stats: () => ({ scoreMult: 0.7, wear: 0.35 }) },
    { id: 'iman_eterno', nombre: 'Imán Eterno', icono: '◉', rareza: 'comun', precio: 85, tipo: 'Reliquia',
      desc: () => '+1 coche fantasma cada 3 vueltas.',
      onLap: (run) => { if (run.lapsStage % 3 === 0) run.ghosts = Math.min(CFG.ghostsMax, run.ghosts + 1); } },
    { id: 'reliquia_interes', nombre: 'Sello del Banquero', icono: '⌸', rareza: 'rara', precio: 100, tipo: 'Reliquia',
      desc: () => 'Los intereses al cerrar etapa se duplican.',
      onStageStart: (run) => { run.interestX2 = true; } },
    { id: 'reliquia_inicio', nombre: 'Cetro de Etapa', icono: '✦', rareza: 'rara', precio: 105, tipo: 'Reliquia',
      desc: () => 'Empiezas cada etapa con +2 al multiplicador de etapa.',
      onStageStart: (run) => { addStageMult(run, 2); } },
    { id: 'reliquia_eco', nombre: 'Eco Constante', icono: '≈', rareza: 'comun', precio: 85, tipo: 'Reliquia',
      desc: () => 'Cada vuelta: +45 de puntuación base.',
      onLap: (run, l, api) => api.score(45) },
    { id: 'reliquia_meta', nombre: 'Atajo', icono: '⚿', rareza: 'epica', precio: 130, tipo: 'Reliquia',
      desc: () => 'Todas las metas son un 12% más bajas.',
      onStageStart: (run) => { run.goalMult = 0.88; } },
    { id: 'reliquia_fantasma', nombre: 'Coro Espectral', icono: '✥', rareza: 'rara', precio: 100, tipo: 'Reliquia',
      desc: () => '+3 fantasmas al empezar y su puntuación x1.6.',
      onStageStart: (run) => { run.ghosts += 3; },
      stats: () => ({ ghostMult: 0.6 }) },
  ];

  // ---- contenido desbloqueable (se añade a los pools de la tienda) ----
  CARDS.push(
    { id: 'estela', nombre: 'Estela de Nyx', icono: '⤳', rareza: 'rara', precio: 60, tipo: 'Pasiva',
      req: { k: 'wins', n: 1 },
      desc: (l) => `+${Math.round(18 * l)}% de puntuación y +${Math.round(9 * l)}% de velocidad.`,
      stats: (l) => ({ scoreMult: 0.18 * l, speedMult: 0.09 * l }) },
    { id: 'aliento', nombre: 'Último Aliento', icono: '◕', rareza: 'rara', precio: 55, tipo: 'Pasiva',
      req: { k: 'bestAnte', n: 4 },
      desc: (l) => `+${Math.round(22 * l)}% de vueltas de combustible y -${Math.round(7 * l)}% de puntuación.`,
      stats: (l) => ({ fuelMaxMult: 0.22 * l, scoreMult: -0.07 * l }) },
    { id: 'sinfonia', nombre: 'Sinfonía de Puertas', icono: '♬', rareza: 'epica', precio: 85, tipo: 'Pasiva',
      req: { k: 'bestStage', n: 20 },
      desc: (l) => `+${Math.round(32 * l)}% de potencia en las puertas.`,
      stats: (l) => ({ gatePow: 0.32 * l }) }
  );
  CHARMS.push(
    { id: 'pacto_nyx', nombre: 'Pacto de Nyx', icono: '⍟', rareza: 'epica', precio: 140, tipo: 'Reliquia',
      req: { k: 'bosses', n: 6 },
      desc: () => '+55% de puntuación y +18% de velocidad, pero +25% de desgaste.',
      stats: () => ({ scoreMult: 0.55, speedMult: 0.18, wear: 0.25 }) }
  );
  const CARD_BY_ID = {};
  CARDS.forEach((c) => (CARD_BY_ID[c.id] = c));
  const CHARM_BY_ID = {};
  CHARMS.forEach((c) => { CHARM_BY_ID[c.id] = c; CARD_BY_ID[c.id] = c; });

  /* ------------------------------------------------------------------
     COMBINACIONES DE PISTA  (la "mano" de cada vuelta)
     Se evalúa la secuencia ordenada de puertas que han disparado.
     ------------------------------------------------------------------ */
  function hasRun(seq, n) {
    for (let i = 0; i + n <= seq.length; i++) {
      let ok = true;
      for (let k = 1; k < n; k++) if (seq[i + k] !== seq[i]) { ok = false; break; }
      if (ok) return true;
    }
    return false;
  }
  function hasSeq(seq, pat) {
    for (let i = 0; i + pat.length <= seq.length; i++) {
      let ok = true;
      for (let k = 0; k < pat.length; k++) if (pat[k] !== '*' && seq[i + k] !== pat[k]) { ok = false; break; }
      if (ok) return true;
    }
    return false;
  }
  function distinctRun(seq, n) {
    for (let i = 0; i + n <= seq.length; i++) if (new Set(seq.slice(i, i + n)).size === n) return true;
    return false;
  }
  const countOf = (seq, ids) => seq.filter((x) => ids.indexOf(x) >= 0).length;

  const COMBOS = [
    {
      id: 'doblete', nombre: 'Doblete', icono: '=', color: '#7bdff2', orden: 1,
      pista: 'Dos puertas iguales seguidas.', mult: 1.15,
      test: (seq) => hasRun(seq, 2),
    },
    {
      id: 'trio', nombre: 'Trío', icono: '≡', color: '#38bdf8', orden: 2,
      pista: 'Tres puertas iguales seguidas.', mult: 1.45,
      test: (seq) => hasRun(seq, 3),
    },
    {
      id: 'sandwich', nombre: 'Sándwich', icono: '×', color: '#f472b6', orden: 3,
      pista: 'Multiplicadora · algo · Multiplicadora.', mult: 1.6,
      test: (seq) => hasSeq(seq, ['mult', '*', 'mult']),
    },
    {
      id: 'escalera', nombre: 'Escalera', icono: '▲', color: '#c084fc', orden: 4,
      pista: 'Cuatro tipos distintos seguidos.', mult: 1.5,
      test: (seq) => distinctRun(seq, 4),
    },
    {
      id: 'real', nombre: 'Escalera Real', icono: '★', color: '#fde047', orden: 5,
      pista: 'Cinco tipos distintos seguidos.', mult: 2.3,
      test: (seq) => distinctRun(seq, 5),
    },
    {
      id: 'doblefilo', nombre: 'Doble Filo', icono: '◆', color: '#f472b6', orden: 6,
      pista: 'Dos o más multiplicadoras en la misma vuelta.',
      apply: (run) => { addStageMult(run, 0.2 * run.stats.gatePow); },
      test: (seq) => countOf(seq, ['mult']) >= 2,
    },
    {
      id: 'cosecha', nombre: 'Cosecha', icono: '$', color: '#fbbf24', orden: 7,
      pista: 'Tres o más puertas de oro en la misma vuelta.',
      goldMult: 1.6,
      test: (seq) => countOf(seq, ['oro', 'banco', 'ladron', 'interes']) >= 3,
    },
    {
      id: 'cadenarota', nombre: 'Cadena Rota', icono: '≈', color: '#fda4af', orden: 8,
      pista: 'Cadena seguida de puntos o multiplicadora.', mult: 1.8,
      test: (seq) => hasSeq(seq, ['cadena', 'puntos']) || hasSeq(seq, ['cadena', 'mult']),
    },
    {
      id: 'ecoperfecto', nombre: 'Eco Perfecto', icono: '↻', color: '#94a3b8', orden: 9,
      pista: 'Eco justo después de una multiplicadora.',
      apply: (run) => { addStageMult(run, 0.25 * run.stats.gatePow); },
      test: (seq) => hasSeq(seq, ['mult', 'eco']),
    },
    {
      id: 'poker', nombre: 'Póker', icono: '▮', color: '#f43f5e', orden: 11,
      pista: 'Cuatro puertas iguales seguidas.', mult: 2.0,
      test: (seq) => hasRun(seq, 4),
    },
    {
      id: 'full', nombre: 'Full', icono: '⊕', color: '#fb7185', orden: 12,
      pista: 'Un trío y una pareja en la misma vuelta.', mult: 1.7,
      test: (seq) => {
        const cnt = {};
        seq.forEach((x) => { cnt[x] = (cnt[x] || 0) + 1; });
        const vals = Object.values(cnt).sort((a, b) => b - a);
        return vals[0] >= 3 && vals[1] >= 2;
      },
    },
    {
      id: 'color', nombre: 'Color', icono: '◈', color: '#ffd166', orden: 13,
      pista: 'Tres puertas de puntuación en la vuelta.', mult: 1.35,
      test: (seq) => countOf(seq, ['puntos', 'hito', 'riesgo', 'derrape']) >= 3,
    },
    {
      id: 'doblecadena', nombre: 'Doble Cadena', icono: '⛓', color: '#fda4af', orden: 14,
      pista: 'Dos puertas cadena en la misma vuelta.', mult: 1.6,
      test: (seq) => countOf(seq, ['cadena']) >= 2,
    },
    {
      id: 'simetria', nombre: 'Simetría', icono: '◇', color: '#7dd3fc', orden: 15,
      pista: 'La secuencia de la vuelta es un palíndromo (mínimo 4).', mult: 1.8,
      test: (seq) => seq.length >= 4 && seq.join() === seq.slice().reverse().join(),
    },
    {
      id: 'crescendo', nombre: 'Crescendo', icono: '⤊', color: '#f472b6', orden: 16,
      pista: 'Tres multiplicadoras seguidas.', mult: 2.1,
      test: (seq) => hasRun(seq, 3) && seq.some((x, i) => x === 'mult' && seq[i + 1] === 'mult' && seq[i + 2] === 'mult'),
    },
    {
      id: 'reflejo', nombre: 'Reflejo', icono: '↔', color: '#94a3b8', orden: 17,
      pista: 'La vuelta acaba en Eco.',
      apply: (run) => { addStageMult(run, 0.3 * run.stats.gatePow); },
      test: (seq) => seq.length > 1 && seq[seq.length - 1] === 'eco',
    },
    {
      id: 'perfecta', nombre: 'Tormenta Perfecta', icono: '✷', color: '#fde047', orden: 18,
      pista: 'Seis o más puertas distintas en la misma vuelta.', mult: 2.6,
      test: (seq) => new Set(seq).size >= 6,
    },
    {
      id: 'turbina', nombre: 'Turbina', icono: '◉', color: '#22d3ee', orden: 10,
      pista: 'Dos o más turbos en la misma vuelta.',
      apply: (run) => { run.stageSpeed += CFG.baseSpeed * 0.2; },
      test: (seq) => countOf(seq, ['turbo']) >= 2,
    },
  ];
  const COMBO_BY_ID = {};
  COMBOS.forEach((c) => (COMBO_BY_ID[c.id] = c));

  function evalCombos(seq) {
    const out = [];
    if (!seq.length) return out;
    for (const c of COMBOS) {
      if (!c.test || c.test(seq)) out.push(c);
    }
    return out;
  }

  /* ------------------------------------------------------------------
     LEGADO / DESBLOQUEOS (metaprogresión persistente)
     ------------------------------------------------------------------ */
  const UNLOCKS = [
    { id: 'car_dado', tipo: 'car', ref: 'dado', coste: 8, nombre: 'Coche: Dado Cargado' },
    { id: 'car_tractor', tipo: 'car', ref: 'tractor', coste: 14, nombre: 'Coche: Tractor' },
    { id: 'track_gema', tipo: 'track', ref: 'gema', coste: 20, nombre: 'Circuito: Gema Pentagonal' },
    { id: 'track_hora', tipo: 'track', ref: 'hora', coste: 30, nombre: 'Circuito: Reloj de Arena' },
    { id: 'perk_gold', tipo: 'perk', ref: 'startGold', coste: 38, nombre: 'Perk: +45 de oro inicial' },
    { id: 'car_cohete', tipo: 'car', ref: 'cohete', coste: 48, nombre: 'Coche: Cohete' },
    { id: 'car_espectro', tipo: 'car', ref: 'espectro', coste: 60, nombre: 'Coche: Espectro' },
    { id: 'track_petalos', tipo: 'track', ref: 'petalos', coste: 75, nombre: 'Circuito: Flor de Seis' },
    { id: 'track_ciclone', tipo: 'track', ref: 'ciclone', coste: 90, nombre: 'Circuito: Ciclón' },
    { id: 'car_alquimista', tipo: 'car', ref: 'alquimista', coste: 110, nombre: 'Coche: Alquimista' },
    { id: 'perk_card', tipo: 'perk', ref: 'startCard', coste: 130, nombre: 'Perk: empiezas con una carta' },
    { id: 'track_nudo', tipo: 'track', ref: 'nudo', coste: 150, nombre: 'Circuito: Nudo' },
    { id: 'perk_pow', tipo: 'perk', ref: 'gatePow', coste: 175, nombre: 'Perk: +10% de potencia de puertas' },
    { id: 'perk_fuel', tipo: 'perk', ref: 'fuel', coste: 220, nombre: 'Perk: +15% de combustible máximo' },
    { id: 'perk_startgold2', tipo: 'perk', ref: 'startGold2', coste: 280, nombre: 'Perk: +45 de oro inicial (II)' },
    { id: 'perk_pow2', tipo: 'perk', ref: 'gatePow2', coste: 350, nombre: 'Perk: +10% de potencia de puertas (II)' },
  ];

  /* Contenido que NO está desde el principio: se abre cumpliendo hitos.
     `req.k` es una estadística persistente y `req.n` lo que hace falta. */
  const CONTENT_UNLOCKS = [
    { id: 'u_estela', tipo: 'card', ref: 'estela', nombre: 'Estela de Nyx',
      req: { k: 'wins', n: 1 }, pista: 'Gana una run completa' },
    { id: 'u_aliento', tipo: 'card', ref: 'aliento', nombre: 'Último Aliento',
      req: { k: 'bestAnte', n: 4 }, pista: 'Llega al ante 4' },
    { id: 'u_pacto_nyx', tipo: 'charm', ref: 'pacto_nyx', nombre: 'Pacto de Nyx',
      req: { k: 'bosses', n: 6 }, pista: 'Derrota 6 jefes en total' },
    { id: 'u_amortiguador', tipo: 'gate', ref: 'amortiguador', nombre: 'Amortiguador',
      req: { k: 'runs', n: 5 }, pista: 'Juega 5 runs' },
    { id: 'u_inyeccionp', tipo: 'gate', ref: 'inyeccionp', nombre: 'Inyección',
      req: { k: 'combos', n: 10 }, pista: 'Descubre 10 combinaciones' },
    { id: 'u_sinfonia', tipo: 'card', ref: 'sinfonia', nombre: 'Sinfonía de Puertas',
      req: { k: 'bestStage', n: 20 }, pista: 'Llega a la ciega 20 en una run' },
  ];
  const UNLOCK_ID = (def) => 'u_' + def.id;
  function reqMet(req, meta) { return !!req && ((meta && meta[req.k]) || 0) >= req.n; }
  // todo lo desbloqueado ahora mismo: legado acumulado + hitos cumplidos
  function unlockSet(legacy, meta) {
    const set = legacyUnlocked(legacy);
    for (const u of CONTENT_UNLOCKS) if (reqMet(u.req, meta)) set[u.id] = true;
    return set;
  }
  function unlockProgress(u, legacy, meta) {
    if (u.req) return { cur: Math.min(u.req.n, (meta && meta[u.req.k]) || 0), max: u.req.n, kind: u.req.k, pista: u.pista };
    return { cur: Math.min(u.coste, Math.floor(legacy || 0)), max: u.coste, kind: 'legado', pista: 'Acumula ◈ ' + u.coste + ' de legado' };
  }
  // ¿puede salir en tienda/draft? (el contenido nuevo necesita su hito)
  function isOpen(def, unlocks) { return !def.req || !!(unlocks && unlocks[UNLOCK_ID(def)]); }
  // el hito más cercano a cumplirse (motiva: "casi lo tengo")
  function nextContentUnlock(legacy, meta) {
    let best = null, bestR = -1;
    for (const u of CONTENT_UNLOCKS) {
      if (reqMet(u.req, meta)) continue;
      const r = ((meta && meta[u.req.k]) || 0) / u.req.n;
      if (r > bestR) { bestR = r; best = u; }
    }
    return best;
  }

  function legacyUnlocked(total) {
    const set = {};
    for (const u of UNLOCKS) if (total >= u.coste) set[u.id] = true;
    return set;
  }
  function nextUnlock(total) {
    return UNLOCKS.find((u) => total < u.coste) || null;
  }

  /* ------------------------------------------------------------------
     MODIFICADORES DE ETAPA (varían cada etapa a partir de la 3)
     ------------------------------------------------------------------ */
  /* ---------------- EVENTOS METEOROLÓGICOS (v22) ----------------
     Se sortean al entrar en cada ciega normal (la de jefe la manda Nyx).
     Todos los efectos son numéricos y se anuncian en el HUD: el jugador puede
     jugar CON el tiempo o contra él, pero nunca a ciegas. */
  /* ------------------------------------------------------------------
     v24 · CLIMAS CON MECÁNICA PROPIA
     Cada clima no es un multiplicador: tiene UNA regla que cambia cómo se
     conduce esa ciega. `mec` la describe para el motor; `mecDesc`, para el
     jugador. Los `boss: true` son climas EXTREMOS: sólo salen en ciegas de
     jefe y son el escenario del combate.
     ------------------------------------------------------------------ */
  const WEATHERS = [
    { id: 'despejado', nombre: 'Despejado', icono: '☼', color: '#8ba0c2', peso: 30,
      desc: 'Sin efecto: pista limpia.', mecDesc: 'Ninguna regla extra.', mod: {} },
    { id: 'lluvia', nombre: 'Lluvia', icono: '☂', color: '#7bdff2', peso: 11,
      desc: '+25 % de desgaste por vuelta.',
      mecDesc: 'Derrape: 1 de cada 4 vueltas la ÚLTIMA puerta resbala y no dispara.',
      mec: { id: 'derrape', p: 0.25 }, mod: { wear: 1.25 } },
    { id: 'viento', nombre: 'Viento cruzado', icono: '≫', color: '#a7f3d0', peso: 11,
      desc: 'Cada vuelta el viento sopla a favor o en contra.',
      mecDesc: 'Racha: cada vuelta ×1,6 o ×0,7 a la puntuación (50/50). Se anuncia al empezar.',
      mec: { id: 'racha', alta: 1.6, baja: 0.7 }, mod: { wear: 1.1 } },
    { id: 'niebla', nombre: 'Niebla', icono: '≋', color: '#94a3b8', peso: 10,
      desc: '-5 % de puntuación y +40 % de oro.',
      mecDesc: 'Punto ciego: la PRIMERA puerta de cada vuelta no dispara (no la ves llegar).',
      mec: { id: 'puntoCiego' }, mod: { score: 0.95, gold: 1.4 } },
    { id: 'calor', nombre: 'Ola de calor', icono: '☀', color: '#f59e0b', peso: 10,
      desc: '+10 % de puntuación; si la vuelta anterior fue rápida, el motor se calienta.',
      mecDesc: 'Recalentamiento: si vienes rápido, esta vuelta pagas ×2 de desgaste y haces +15 %.',
      mec: { id: 'recalentamiento', wearX: 2, scoreX: 1.15 }, mod: { wear: 1.2 } },
    { id: 'tormenta', nombre: 'Tormenta', icono: '⚡', color: '#c084fc', peso: 8,
      desc: '+20 % de puntuación y +0,2 de combustible por vuelta.',
      mecDesc: 'Rayo: cada 3.ª vuelta un rayo funde una puerta al azar, pero esa vuelta puntúa ×2.',
      mec: { id: 'rayo', cada: 3, scoreX: 2 }, mod: { score: 1.2, fuel: 0.2 } },
    { id: 'granizo', nombre: 'Granizo', icono: '❄', color: '#bae6fd', peso: 7,
      desc: 'Una de cada cuatro puertas no dispara.',
      mecDesc: 'Abolladura: 1 de cada 4 puertas no dispara y cada fallo abolla +1,5 de desgaste.',
      mec: { id: 'abolladura', wearPerMiss: 1.5 }, mod: { miss: 0.25 } },
    { id: 'nieve', nombre: 'Nieve', icono: '✳', color: '#e0f2fe', peso: 7,
      desc: '-15 % de velocidad y -30 % de desgaste.',
      mecDesc: 'Hielo: 3 de cada 10 vueltas el coche derrapa y NO se te rompe la cadena.',
      mec: { id: 'hielo', p: 0.3 }, mod: { speed: 0.85, wear: 0.7 } },
    { id: 'ventisca', nombre: 'Ventisca', icono: '✷', color: '#dbeafe', peso: 6,
      desc: '-25 % de velocidad y +20 % de oro.',
      mecDesc: 'Ceguera: sin previsión en la pantalla de ciega. Conduce a ciegas, pero pagan más.',
      mec: { id: 'ceguera' }, mod: { speed: 0.75, gold: 1.2 } },

    { id: 'tornado', nombre: 'Tornado', icono: '◍', color: '#5eead4', peso: 9,
      desc: 'Cada vuelta se barajan de sitio tus puertas.',
      mecDesc: 'Giro: al empezar cada vuelta, tus puertas cambian de ranura. El orden lo pone el viento.',
      mec: { id: 'giro' }, mod: { score: 1.15, gold: 1.15 } },
    { id: 'calma', nombre: 'Calma chicha', icono: '☍', color: '#a3b3c2', peso: 9,
      desc: 'Nada se mueve: ni el aire ni tu suerte.',
      mecDesc: 'Calma: sin azar de ningún tipo (todas las puertas disparan) a cambio de -3 % de puntuación.',
      mec: { id: 'calma' }, mod: { score: 0.97, wear: 0.8 } },
    { id: 'acida', nombre: 'Lluvia ácida', icono: '☣', color: '#a3e635', peso: 8,
      desc: 'El agua corroe: cada vuelta que pasa desgasta más.',
      mecDesc: 'Corrosión: el desgaste de cada vuelta sube +0,3 por vuelta transcurrida (una cuenta atrás).',
      mec: { id: 'corrosion', porVuelta: 0.3 }, mod: { wear: 0.9, gold: 1.25, score: 1.12 } },
    { id: 'aurora', nombre: 'Aurora', icono: '⌇', color: '#67e8f9', peso: 8,
      desc: 'Cielo de luz: pagan por cada puerta que disparas.',
      mecDesc: 'Cosecha: +2 ◈ por cada puerta que disparas, pero la meta puntúa -4 %.',
      mec: { id: 'cosecha', goldPerGate: 2 }, mod: { score: 0.96, gold: 1.1 } },
    { id: 'marea', nombre: 'Marea', icono: '≈', color: '#38bdf8', peso: 8,
      desc: 'El agua sube y la meta sube con ella.',
      mecDesc: 'Creciente: la meta sube +2,5 % por cada vuelta transcurrida. Cuanto antes cierres, más barato.',
      mec: { id: 'marea', goalPorVuelta: 0.025 }, mod: { score: 1.2, fuel: 0.1 } },

    /* ---------- EXTREMOS: sólo en ciegas de jefe ---------- */
    { id: 'eclipse', nombre: 'Eclipse de Nyx', icono: '◑', color: '#a78bfa', peso: 25,
      boss: true, extremo: true,
      desc: 'El sol se apaga sobre tu ciega: una puerta se queda a oscuras cada vuelta.',
      mecDesc: 'Apagón: 1 puerta al azar no dispara cada vuelta, pero todo lo demás puntúa +45 %.',
      mec: { id: 'eclipse', scoreX: 1.45 }, mod: { score: 1.1, wear: 1.1, gold: 1.2 } },
    { id: 'vendaval', nombre: 'Vendaval', icono: '⌁', color: '#22d3ee', peso: 25,
      boss: true, extremo: true,
      desc: 'Dos cielos en uno: la racha cambia de sentido en cada vuelta.',
      mecDesc: 'Vaivén: las vueltas alternan ×0,55 y ×1,9. Ni una sola vuelta es neutra.',
      mec: { id: 'vaiven', alta: 1.9, baja: 0.55 }, mod: { wear: 1.3, speed: 0.9 } },
    { id: 'asfalto', nombre: 'Asfalto fundido', icono: '✹', color: '#fb7185', peso: 25,
      boss: true, extremo: true,
      desc: 'El suelo arde: el motor sufre y la pista se come el depósito.',
      mecDesc: 'Fundido: desgaste ×2,2. Cada vuelta que cierres sin pisar ninguna puerta se bebe 1 de combustible.',
      mec: { id: 'fundido', fuelNoGate: 1 }, mod: { wear: 2.2, score: 1.35 } },
    { id: 'supercelula', nombre: 'Supercélula', icono: '⛈', color: '#818cf8', peso: 25,
      boss: true, extremo: true,
      desc: 'Una tormenta con dos rayos por descarga: el cielo se parte en dos.',
      mecDesc: 'Dos rayos: cada 2.ª vuelta DOS puertas se apagan, pero esa vuelta puntúa ×2,4.',
      mec: { id: 'dosRayos', cada: 2, scoreX: 2.4 }, mod: { score: 1.15, fuel: 0.3, wear: 1.1 } },
    { id: 'mareanegra', nombre: 'Marea negra', icono: '≣', color: '#0ea5e9', peso: 25,
      boss: true, extremo: true,
      desc: 'El asfalto se inunda de crudo: la meta crece en cada vuelta.',
      mecDesc: 'Creciente negra: la meta sube +6 % por vuelta, pero cada litro sobrante se paga ×3.',
      mec: { id: 'marea', goalPorVuelta: 0.06 }, mod: { score: 1.3, speed: 0.95, fuel: 0.2 }, fuelPay: 3 },
    { id: 'ceniza', nombre: 'Ceniza', icono: '⁂', color: '#94a3b8', peso: 25,
      boss: true, extremo: true,
      desc: 'El cielo escupe ceniza: el filtro se atasca y el sobrante vale el doble.',
      mecDesc: 'Filtro: +50 % de consumo, pero cada litro que sobre se paga ×2,5.',
      mec: { id: 'filtro' }, mod: { fuel: 0.5, wear: 0.85, score: 1.1 }, fuelPay: 2.5 },
  ];
  const WEATHER_BY_ID = {};
  WEATHERS.forEach((w) => (WEATHER_BY_ID[w.id] = w));
  const WEATHER_MEC_DESC = {};
  WEATHERS.forEach((w) => (WEATHER_MEC_DESC[w.id] = w.mecDesc || ''));
  function rollWeather(run, info) {
    const isBoss = !!(info && info.blind && info.blind.id === 'boss');
    const hist = ((run && run.wxHistory) || []).slice(-2);
    // los jefes se pelean con un cielo EXTREMO; las ciegas normales, con el cielo de siempre
    let pool = WEATHERS.filter((w) => (isBoss ? !!w.boss : !w.boss));
    const fresh = pool.filter((w) => hist.indexOf(w.id) < 0);
    if (fresh.length) pool = fresh;
    let total = 0;
    for (const w of pool) total += w.peso;
    let r = rnd01() * total;
    for (const w of pool) { r -= w.peso; if (r <= 0) return w; }
    return pool[0] || WEATHER_BY_ID.despejado;
  }

  const STAGE_MODS = [
    { id: 'nada', nombre: 'Etapa limpia', icono: '·', color: '#8ba0c2', desc: 'Sin modificadores.', mod: {} },
    { id: 'viento', nombre: 'Viento a favor', icono: '≫', color: '#7bdff2', desc: '+25% de velocidad.', mod: { speed: 1.25 } },
    { id: 'calor', nombre: 'Ola de calor', icono: '☀', color: '#f59e0b', desc: '+50% de desgaste por vuelta.', mod: { wear: 1.5 } },
    { id: 'sequia', nombre: 'Sequía', icono: '▽', color: '#f87171', desc: '-15% de vueltas de combustible.', mod: { fuel: 0.85 } },
    { id: 'fiebre', nombre: 'Fiebre', icono: '↑', color: '#f472b6', desc: '+30% de puntuación y +15% de desgaste.', mod: { score: 1.3, wear: 1.15 } },
    { id: 'avaricia', nombre: 'Avaricia', icono: '◈', color: '#fbbf24', desc: '+60% de oro, -20% de puntuación.', mod: { gold: 1.6, score: 0.8 } },
    { id: 'meta', nombre: 'Meta exigente', icono: '▲', color: '#c084fc', desc: 'Meta +25%, pero el doble de oro al superarla.', mod: { goal: 1.25, clearGold: 2 } },
    { id: 'niebla', nombre: 'Niebla', icono: '≈', color: '#94a3b8', desc: 'Las combinaciones valen +30%.', mod: { combo: 0.3 } },
    { id: 'lluvia', nombre: 'Lluvia de fantasmas', icono: '◌', color: '#c084fc', desc: '+1 coche fantasma cada 5 vueltas.', mod: { ghost: 1 } },
    { id: 'gravedad', nombre: 'Gravedad', icono: '↓', color: '#38bdf8', desc: '-20% de velocidad, +35% de puntuación.', mod: { speed: 0.8, score: 1.35 } },
    { id: 'premio', nombre: 'Sin intereses', icono: '★', color: '#fde047', desc: 'Oro x2 en las vueltas, pero sin intereses al cerrar.', mod: { gold: 2, noInterest: 1 } },
    { id: 'asfalto', nombre: 'Asfalto suelto', icono: '⇄', color: '#818cf8', desc: 'Tus puertas se barajan de sitio al empezar la ciega.', mod: { shuffleStart: true } },
  ];
  const MOD_BY_ID = {};
  STAGE_MODS.forEach((m) => (MOD_BY_ID[m.id] = m));

  /* ------------------------------------------------------------------
     v32 · MODOS DE JUEGO
     Cinco modos que cambian la RESTRICCIÓN, no el motor: la misma ciega,
     el mismo doLap y la misma tienda, con otra cosa en juego.
       - arch   · A la fuerza: un arquetipo manda; si lo mantienes, ×1,3
       - rush   · Vuelta rápida: 90 segundos, una ciega, sin tienda
       - season · Temporada: 5 circuitos encadenados, 1 ciega por circuito
       - duel   · Duelo: Nyx corre a la vez y si llega antes, pierdes
       - lab    · Laboratorio: puzles de una ciega con build fija
     ------------------------------------------------------------------ */
  const MODES = [
    { id: 'classic', nombre: 'Clásica', icono: '▦', color: '#8ba0c2',
      desc: 'La run de siempre: 8 antes, tienda entre ciegas.', largo: '20-30 min' },
    { id: 'arch', nombre: 'A la fuerza', icono: '◈', color: '#4ade80',
      desc: 'Te dan un arquetipo al azar manda. Si lo mantienes, todo puntúa ×1,3; si lo pierdes, te quedas a pelo.', largo: '20-30 min' },
    { id: 'rush', nombre: 'Vuelta rápida', icono: '◷', color: '#7bdff2',
      desc: 'Una sola ciega de 90 segundos, sin tienda. Sprint puro.', largo: '2 min' },
    { id: 'season', nombre: 'Temporada', icono: '⇉', color: '#fbbf24',
      desc: 'Cinco circuitos encadenados, una ciega por circuito y una tienda entre medias.', largo: '15-20 min' },
    { id: 'duel', nombre: 'Duelo', icono: '⚔', color: '#f87171',
      desc: 'Nyx corre a la vez que tú. Si llega antes a la meta, se acabó.', largo: '20-30 min' },
    { id: 'lab', nombre: 'Laboratorio', icono: '⊞', color: '#c084fc',
      desc: 'Puzles de una sola ciega con build fija. Aquí se aprende a encadenar.', largo: '1-3 min' },
  ];
  const MODE_BY_ID = {};
  for (const m of MODES) MODE_BY_ID[m.id] = m;

  const ARCHS = [
    { id: 'fantasma', nombre: 'Con coro', icono: '✥', color: '#c084fc', desc: 'mantén 2+ coches fantasma', keep: (r) => (r.ghosts || 0) >= 2 },
    { id: 'combo', nombre: 'Encadenado', icono: '⊘', color: '#7bdff2', desc: 'cierra cada vuelta con 1+ combinación', keep: (r) => (r.lapComboCount || 0) >= 1 },
    { id: 'oro', nombre: 'Banquero', icono: '◈', color: '#fbbf24', desc: 'no bajes de 40 de oro', keep: (r) => (r.gold || 0) >= 40 },
    { id: 'vel', nombre: 'A fondo', icono: '➤', color: '#f97316', desc: 'mantén la velocidad a 1,2× la base', keep: (r) => r.speed >= CFG.baseSpeed * 1.2 },
    { id: 'puertas', nombre: 'Lleno de puertas', icono: '▮', color: '#818cf8', desc: 'ten el 75 % de ranuras ocupadas', keep: (r) => r.gates.length >= Math.ceil(r.slots.length * 0.75) },
    { id: 'cartas', nombre: 'Biblioteca', icono: '▤', color: '#94a3b8', desc: 'lleva 4+ cartas', keep: (r) => r.cards.length >= 4 },
  ];
  const ARCH_BY_ID = {};
  for (const a of ARCHS) ARCH_BY_ID[a.id] = a;

  /* ---- laboratorio: puzles de una sola ciega ---- */
  const LABS = [
    { id: 'lab1', nombre: 'Dos puertas, una meta', track: 'ovalo', car: 'escarabajo', kit: 'clasico',
      gates: ['puntos', 'puntos'], cards: [], charms: [], goal: 410,
      desc: 'Dos puertas de puntos y a llegar. El puzle más tonto: sirve para ver el motor.' },
    { id: 'lab2', nombre: 'El orden importa', track: 'ovalo', car: 'escarabajo', kit: 'clasico',
      gates: ['puntos', 'mult', 'mult'], cards: [], charms: [], goal: 630,
      desc: 'Los puntos primero y los multiplicadores después. Cámbialas de sitio y mira la diferencia.' },
    { id: 'lab3', nombre: 'Cadena de tres', track: 'ocho', car: 'cometa', kit: 'clasico',
      gates: ['puntos', 'mult', 'eco'], cards: [], charms: [], goal: 1630,
      desc: 'Busca una combinación de tres puertas seguidas: el eco devuelve lo que ya has lanzado.' },
    { id: 'lab4', nombre: 'Un fantasma ayuda', track: 'ovalo', car: 'espectro', kit: 'clasico',
      gates: ['fantasma', 'puntos', 'mult'], cards: ['motor'], charms: [], goal: 2530,
      desc: 'El fantasma suma cada vuelta: colócalo pronto y deja que trabaje.' },
    { id: 'lab5', nombre: 'Sin frenos', track: 'gema', car: 'rayo', kit: 'turbo',
      gates: ['turbo', 'puntos', 'mult'], cards: [], charms: ['ojo_combo'], goal: 1170,
      desc: 'Velocidad y reliquia de combos: puntúa alto, desgasta más.' },
    { id: 'lab6', nombre: 'El puente', track: 'ciclone', car: 'dado', kit: 'clasico',
      gates: ['puntos', 'eco', 'mult', 'puntos'], cards: ['banquero'], charms: [], goal: 850,
      desc: 'Cuatro puertas y una carta de oro: encadena sin romper el orden.' },
    { id: 'lab7', nombre: 'Coro completo', track: 'infinito', car: 'espectro', kit: 'clasico',
      gates: ['fantasma', 'fantasma', 'puntos', 'mult'], cards: ['chasis'], charms: ['reliquia_fantasma'], goal: 5000,
      desc: 'Dos fantasmas, reliquia espectral y a sumar vueltas.' },
    { id: 'lab8', nombre: 'La vuelta perfecta', track: 'corazon', car: 'cisterna', kit: 'turbo',
      gates: ['mult', 'puntos', 'eco', 'mult', 'puntos'], cards: ['motor', 'sobrecarga'], charms: ['motor_eterno'],
      goal: 4150, desc: 'Cinco puertas, dos cartas y una reliquia. El examen final del Laboratorio.' },
  ];

  // el catálogo se ordena por meta: el 1 es el tutorial y el último, el examen
  LABS.sort((a, b) => a.goal - b.goal);
  LABS.forEach((l, i) => { l.id = 'lab' + (i + 1); });
  function labById(id) { return LABS.find((l) => l.id === id) || LABS[0]; }

  /* ------------------------------------------------------------------
     v30 · NYX ADAPTATIVA
     Nyx no es una IA: son seis contadores. Al cerrar cada ciega mira cómo has
     ganado (fantasmas, combos, oro, velocidad, cartas, puertas) y, si tienes
     una muleta clara, te la quita en la ciega siguiente con una regla propia y
     una frase suya. Nunca dos veces seguidas el mismo golpe, y en las ciegas
     de jefe no cambia la regla: sólo aprieta la meta un 8 %.
     ------------------------------------------------------------------ */
  const NYX_COUNTERS = [
    { habit: 'fantasma', id: 'nyx_fantasma', nombre: 'Coro vacío', icono: '✥', color: '#c084fc',
      desc: 'Tus coches fantasma puntúan la mitad esta ciega.', mod: { ghostHalf: true },
      say: 'Te gusta llegar con coro, ¿eh? Pues hoy cantas tú solo.',
      label: 'coches fantasma' },
    { habit: 'combo', id: 'nyx_combo', nombre: 'Pista en silencio', icono: '⊘', color: '#7bdff2',
      desc: 'Las combinaciones dan la mitad de multiplicador.', mod: { comboHalf: true },
      say: 'Muy bonitas tus cadenas. Esta vuelta las he borrado.',
      label: 'combinaciones de pista' },
    { habit: 'oro', id: 'nyx_peaje', nombre: 'Peaje', icono: '◈', color: '#fbbf24',
      desc: 'Sin intereses al cerrar y meta +5 %.', mod: { noInterest: 1, goal: 1.05 },
      say: 'Ahorrando para el taller, ¿verdad? El peaje lo cobro yo.',
      label: 'oro guardado' },
    { habit: 'vel', id: 'nyx_zona', nombre: 'Zona roja', icono: '⚠', color: '#f87171',
      desc: '+50 % de desgaste por vuelta.', mod: { wear: 1.5 },
      say: 'Corres mucho para alguien que no sabe frenar.',
      label: 'velocidad' },
    { habit: 'cartas', id: 'nyx_revision', nombre: 'Revisión técnica', icono: '▤', color: '#94a3b8',
      desc: '-10 % de puntuación y meta +5 %.', mod: { score: 0.9, goal: 1.05 },
      say: 'Tantas piezas y tan poco motor. A revisión.',
      label: 'cartas en el build' },
    { habit: 'puertas', id: 'nyx_aduana', nombre: 'Aduana', icono: '▮', color: '#818cf8',
      desc: 'La meta sube un 15 %.', mod: { goal: 1.15 },
      say: 'Con esas puertas tan mejoradas, la meta se sube sola.',
      label: 'puertas mejoradas' },
  ];
  const NYX_BY_HABIT = {};
  for (const c of NYX_COUNTERS) NYX_BY_HABIT[c.habit] = c;
  const NYX_MIN_LAPS = 4;        // no te lee hasta que hay vueltas que mirar
  /* ------------------------------------------------------------------
     v31 · RESENTIMIENTO DE NYX (0-100, se guarda entre runs)
     Cuanto más la humillas, más se pica: te lee antes, aprieta más las metas
     de jefe… y paga mejor cuando le aguantas la jugada. Riesgo y premio en la
     misma barra, y una razón para que la siguiente run no sea igual.
     ------------------------------------------------------------------ */
  const NYX_TIERS = [
    { n: 0, min: 0,  nombre: 'Ni te conoce',        umbral: 0.75, pago: 1.00, jefe: 1.04, color: '#8ba0c2' },
    { n: 1, min: 20, nombre: 'Le caes mal',         umbral: 0.68, pago: 1.04, jefe: 1.07, color: '#7bdff2' },
    { n: 2, min: 45, nombre: 'Te tiene fichado',    umbral: 0.60, pago: 1.09, jefe: 1.10, color: '#c084fc' },
    { n: 3, min: 70, nombre: 'Está picada',         umbral: 0.50, pago: 1.15, jefe: 1.14, color: '#f472b6' },
    { n: 4, min: 90, nombre: 'Le has tocado el motor', umbral: 0.42, pago: 1.22, jefe: 1.20, color: '#f87171' },
  ];
  function nyxTier(heat) {
    const h = Math.max(0, Math.min(100, heat || 0));
    let t = NYX_TIERS[0];
    for (const x of NYX_TIERS) if (h >= x.min) t = x;
    return t;
  }
  const NYX_HEAT = { aguante: 7, jefe: 10, victoria: 15 };   // cuánto sube el resentimiento

  // ¿cuál es tu muleta? Devuelve la contramedida o null
  function nyxRead(run) {
    const TH = (run && run.nyxUmbral) || 0.65;
    if (!run || !run.hab) return null;
    const h = run.hab;
    const n = Math.max(1, h.laps);
    if (h.laps < NYX_MIN_LAPS || (run.stage || 1) < 3) return null;
    const rows = [
      ['fantasma', h.fantasma / n], ['combo', h.combo / n], ['oro', h.oro / n],
      ['vel', h.vel / n], ['cartas', h.cartas / n], ['puertas', h.puertas / n],
    ].sort((a, b) => b[1] - a[1]);
    // sin muleta clara o la misma que ya castigó: no hay lectura
    if (rows[0][1] < TH) return null;
    const best = NYX_BY_HABIT[rows[0][0]];
    if (!best || best.habit === run.nyxLast) return null;
    return { habit: best.habit, share: rows[0][1], def: best };
  }

  /* ------------------------------------------------------------------
     LOGROS (persistentes)
     ------------------------------------------------------------------ */
  const ACHIEVEMENTS = [
    { id: 'first_combo', nombre: 'Primera mano', desc: 'Descubre tu primera combinación.' },
    { id: 'combo5', nombre: 'Fuegos artificiales', desc: 'Activa 5 combinaciones en una sola vuelta.' },
    { id: 'real', nombre: 'Escalera Real', desc: 'Consigue la combinación Escalera Real.' },
    { id: 'super', nombre: 'Súper Vuelta', desc: 'Consigue una vuelta dorada x3.' },
    { id: 'stage10', nombre: 'Veterano', desc: 'Supera 10 ciegas en una run.' },
    { id: 'stage20', nombre: 'Leyenda', desc: 'Supera 20 ciegas en una run.' },
    { id: 'million', nombre: 'Millonario', desc: 'Alcanza 1.000.000 de puntos.' },
    { id: 'tenm', nombre: 'Imparable', desc: 'Alcanza 10.000.000 de puntos.' },
    { id: 'fast', nombre: 'A toda máquina', desc: 'Llega a 1.500 de velocidad.' },
    { id: 'fullslots', nombre: 'Pista completa', desc: 'Coloca una puerta en cada ranura.' },
    { id: 'charms3', nombre: 'Coleccionista', desc: 'Ten 3 reliquias a la vez.' },
    { id: 'boss1', nombre: 'Cazajefes', desc: 'Derrota a tu primer jefe.' },
    { id: 'boss3', nombre: 'Verdugo', desc: 'Derrota a 3 jefes en una run.' },
    { id: 'win1', nombre: 'Leyenda de la pista', desc: 'Gana una run completa (8 antes).' },
    { id: 'noslots', nombre: 'Al límite', desc: 'Supera una ciega con menos de 10 de combustible.' },
  ];

  /* ------------------------------------------------------------------
     HELPERS DE API PARA HOOKS DE CARTAS
     ------------------------------------------------------------------ */
  const round1 = (v) => Math.round(v * 10) / 10;

  function flash(run, slotIdx, txt, color) {
    if (slotIdx == null || !run.track.slotList[slotIdx]) return;
    const s = run.track.slotList[slotIdx];
    run.floats.push({ x: s.x, y: s.y - 26, txt, color, t: 0, life: 1.0, size: 15 });
  }
  function apiGold(run, amount, slotIdx) {
    if (amount <= 0) return;
    let g = amount * run.stats.goldMult;
    run.goldGainPending += g;
    if (slotIdx != null) flash(run, slotIdx, `+${Math.round(g)}◈`, '#fbbf24');
  }
  function apiChance(run, p) { return rnd01() < clamp(p * (1 + run.stats.luck), 0, 1); }

  function makeApi(run) {
    return {
      score: (n) => { run.lapFlat += n; },
      mult: (m) => { run.lapMult *= 1 + m; },
      gold: (n) => { run.goldGainPending += n * run.stats.goldMult; },
      fuel: (n) => { run.fuel = clamp(run.fuel + n, 0, run.fuelMax); },
      wear: (n) => { run.wear = clamp(run.wear + n, 0, CFG.wearMax); },
      speed: (n) => { run.stageSpeed += n; },
      ghost: (n) => { run.ghosts = Math.min(CFG.ghostsMax * 2, run.ghosts + n); },
      chance: (p) => apiChance(run, p),
      combo: (m) => { run.comboBoost += m; },
    };
  }

  /* ------------------------------------------------------------------
     ESTADÍSTICAS DERIVADAS
     ------------------------------------------------------------------ */
  function computeStats(run) {
    const s = {
      scoreMult: 1, goldMult: 1, goldFlat: 0, speedMult: 1, speedFlat: 0,
      fuelMaxMult: 1, fuelEff: 0, wearEff: 0, wear: 0, gatePow: 1, ghostMult: 1,
      luck: 0, fuel: 0, ghosts: 0, scoreFlatLap: 0,
    };
    const car = carById(run.carId);
    const cs = car.stats || {};
    s.scoreMult += cs.scoreMult || 0;
    s.goldMult += cs.goldMult || 0;
    s.speedMult += cs.speedMult || 0;
    s.fuelMaxMult += cs.fuelMaxMult || 0;
    s.gatePow += cs.gatePow || 0;
    s.ghostMult += cs.ghostMult || 0;
    s.luck += cs.luck || 0;
    s.ghosts += cs.ghosts || 0;
    if (car.comboHelp) s.comboHelp = (s.comboHelp || 0) + car.comboHelp;

    eachOwned(run, (def, c) => {
      if (!def.stats) return;
      const st = def.stats(c.lvl);
      for (const k in st) s[k] = (s[k] || 0) + st[k];
    });
    // modificador de etapa
    const md = (run.stageMod && run.stageMod.mod) || {};
    if (md.score) s.scoreMult *= md.score;
    if (md.gold) s.goldMult *= md.gold;
    // clima de la ciega: siempre numérico y siempre visible en el HUD
    const wm = (run.weather && run.weather.mod) || {};
    // (desgaste y combustible del clima se aplican al final, cuando ya están calculados)
    if (wm.speed) s.speedMult *= wm.speed;
    if (wm.gold) s.goldMult *= wm.gold;
    if (md.speed) s.speedMult *= md.speed;
    if (md.wear) s.wear = (s.wear || 0) + (md.wear - 1);
    if (md.fuel) s.fuelMaxMult *= md.fuel;
    if (md.gatePow) s.gatePow *= md.gatePow;
    run.modCombo = md.combo || 0;

    // traits del circuito
    const tr = run.track.trait || {};
    s.scoreMult *= tr.score || 1;
    s.goldMult *= tr.gold || 1;
    s.speedMult *= tr.speed || 1;
    s.gatePow *= tr.gatePow || 1;
    s.fuelMaxMult *= tr.fuel || 1;
    s.wear = (s.wear || 0) + ((tr.wear || 1) - 1);

    // límites
    s.scoreMult = Math.max(0.1, s.scoreMult);
    s.fuelEff = clamp(s.fuelEff, 0, 0.6);
    s.wearEff = clamp(s.wearEff, 0, 0.65);
    s.gatePow = Math.max(0.2, s.gatePow) + (run.perkGatePow || 0);
    s.fuelMaxMult += run.perkFuel || 0;
    s.ghostMult = Math.max(0.1, s.ghostMult);
    s.luck = clamp(s.luck, 0, 3);
    // la exigencia de supervivencia sube con el ante (presión real en el late game)
    const anteK = Math.max(0, (run.ante || 1) - 1);
    s.fuelPerLap = CFG.fuelPerLap * (1 + (s.fuel || 0)) * (1 - s.fuelEff) * (1 + 0.13 * anteK) + (wm.fuel || 0);
    s.wearPerLap = CFG.wearPerLap * (1 + (s.wear || 0)) * (1 - s.wearEff) * (1 + 0.04 * anteK) * (wm.wear || 1);
    run.stats = s;

    const baseSpd = CFG.baseSpeed;
    run.speed = clamp((baseSpd + run.stageSpeed + s.speedFlat) * s.speedMult, CFG.speedMin, CFG.speedMax);
    const lapBase = run.lapBase || CFG.fuelMax;
    run.fuelMax = Math.max(4, Math.round(lapBase * s.fuelMaxMult));
    run.lapCap = run.fuelMax;
    return s;
  }

  function refreshSpeed(run) {
    const s = run.stats;
    if (!s) return;
    run.speed = clamp((CFG.baseSpeed + run.stageSpeed + s.speedFlat) * s.speedMult, CFG.speedMin, CFG.speedMax);
  }

  // itera cartas y reliquias con el mismo interfaz
  function eachOwned(run, fn) {
    for (let i = 0; i < run.cards.length; i++) { const c = run.cards[i]; const d = CARD_BY_ID[c.id]; if (d) fn(d, c); }
    for (let i = 0; i < run.charms.length; i++) { const c = run.charms[i]; const d = CARD_BY_ID[c.id]; if (d) fn(d, c); }
  }

  /* ------------------------------------------------------------------
     CREAR / GESTIONAR RUN
     ------------------------------------------------------------------ */
  let uidCounter = 1;

  function createRun(opts) {
    const track = trackById(opts.trackId);
    const car = carById(opts.carId);
    const run = {
      track, carId: car.id, car,
      phase: 'run',            // run | shop | dead
      paused: false,
      stage: 1,
      score: 0, scoreStage: 0,
      goal: goalFor(1),
      gold: 0, goldEarned: 0, goldGainPending: 0,
      laps: 0, lapsStage: 0,
      speed: CFG.baseSpeed,
      stageSpeed: 0,
      stageMult: 1,
      lapPot: 0, lapFlat: 0, lapMult: 1, lapMultN: 0, lapMultBlocked: false,
      chain: 1, gatesThisLap: 0,
      lastGateDef: null, lastGateLvl: 1, lastSlot: null,
      fuel: 12, fuelMax: 12, lapBase: 12, lapCap: 12, extraLaps: 0, boxes: 0, prevGateId: null,
      wear: 0,
      ghosts: 0,
      cards: [],
      charms: [],
      gates: [],
      slots: new Array(track.slotList.length).fill(null),
      cursor: 0,
      floats: [],
      best: 0,
      log: [],
      stats: null,
      totLapScore: 0, totLapGold: 0, gateTicks: 0, lapTicks: 0,
      lapSeq: [], lastCombos: [], comboMult: 1, superLap: false,
      comboBoost: 0, lapComboCount: 0, modCombo: 0, lapWearLock: false,
      stageMod: null, stat: { maxCombos: 0, gotReal: false, superLaps: 0, gatesBought: 0, cardsBought: 0, maxSpeed: 0, maxLap: 0 },
      achv: {}, newAchv: [],
      discovered: new Set(), newCombos: [],
      halfDone: false, lastInterest: 0, legacyEarned: 0,
      unlocks: opts.unlocks || legacyUnlocked(opts.legacy || 0),
      deadReason: null,
      // v28 · Bucle maldito y espectro
      loop: Math.max(0, opts.loop || 0),
      curses: (opts.curses || []).slice(),
      curve: [],                       // puntos acumulados al cerrar cada ciega (lo usa el espectro)
      contract: null, cMod: null, contractOffers: null,
      // v31 · resentimiento de Nyx (viene del meta, se guarda al acabar la run)
      nyxHeat: Math.max(0, Math.min(100, opts.nyxHeat || 0)),
      nyxHeatGain: 0,
      nyxTier: nyxTier(opts.nyxHeat || 0).n,
      nyxUmbral: nyxTier(opts.nyxHeat || 0).umbral,
      nyxPay: nyxTier(opts.nyxHeat || 0).pago,
    };
    run.mode = opts.mode || 'classic';
    if (run.mode === 'arch') run.arch = ARCH_BY_ID[opts.arch] || ARCHS[(rnd01() * ARCHS.length) | 0];
    if (run.mode === 'rush') { run.rush = { total: CFG.rushTime, left: CFG.rushTime }; }
    if (run.mode === 'season') {
      const pool = opts.seasonTracks && opts.seasonTracks.length ? opts.seasonTracks.slice() : null;
      const tracks = [];
      while (tracks.length < CFG.seasonLegs) {
        const t = pool && pool.length ? pool.splice((rnd01() * pool.length) | 0, 1)[0]
          : TRACKS[(rnd01() * TRACKS.length) | 0].id;
        if (tracks.indexOf(t) < 0) tracks.push(t);
        if (tracks.length >= CFG.seasonLegs) break;
      }
      // v32: el circuito que has elegido abre la temporada; los otros cuatro se sortean
      const _pick = opts.trackId && trackById(opts.trackId);
      if (_pick && tracks.indexOf(_pick.id) !== 0) {
        const _i = tracks.indexOf(_pick.id);
        if (_i > 0) tracks.splice(_i, 1);
        tracks.unshift(_pick.id);
        if (tracks.length > CFG.seasonLegs) tracks.length = CFG.seasonLegs;
      }
      run.season = { legs: CFG.seasonLegs, leg: 1, tracks };
    }
    // kit inicial (elegido en el menú)
    const kit = KIT_BY_ID[opts.kit] || KITS[0];
    run.kit = kit.id;
    kit.gates.forEach((id) => run.gates.push({ uid: uidCounter++, defId: id, lvl: 1, fired: 0 }));
    autoPlace(run);
    applyPerks(run);
    if (car.comboHelp) run.comboBoostCar = car.comboHelp;
    run.stats = computeStats(run);
    run.fuel = run.fuelMax;
    run.ghosts = run.stats.ghosts || 0;
    run.bossHistory = [];
    run.stat.bossesBeaten = 0;
    if (run.mode === 'season') {
      run.track = trackById(run.season.tracks[0]);
      run.slots = new Array(run.track.slotList.length).fill(null);
      autoPlace(run);
      applyBlind(run, seasonInfo(run, 1));
    } else {
      applyBlind(run, blindAt(run, 1));
    }
    startStage(run, true);
    // v28 · carta heredada del Bucle: entra al build con su nivel intacto
    if (opts.carry && CARD_BY_ID[opts.carry]) {
      addCard(run, opts.carry);
      const c = run.cards.find((x) => x.id === opts.carry);
      if (c && opts.carryLvl > 1) c.lvl = Math.min(c.maxLvl || 4, opts.carryLvl);
      computeStats(run); run.fuel = Math.min(run.fuelMax, run.fuel);
    }

    if (run.unlocks.perk_card) {
      const pool = CARDS.filter((c) => c.rareza === 'comun');
      addCard(run, pool[(rnd01() * pool.length) | 0].id);
    }
    return run;
  }

  // v32 · arranca un puzle del Laboratorio: build fija, una ciega, sin tienda
  function createLabRun(labId, opts) {
    const lab = labById(labId);
    const ops = opts || {};
    const run = createRun({
      trackId: lab.track, carId: lab.car, kit: 'clasico',
      legacy: ops.legacy || 0, unlocks: ops.unlocks || legacyUnlocked(ops.legacy || 0),
      mode: 'lab', nyxHeat: 0,
    });
    run.mode = 'lab';
    run.lab = { id: lab.id, nombre: lab.nombre, goal: lab.goal };
    // build exacta: fuera lo que traiga el kit, dentro lo del puzle
    run.gates.length = 0; run.slots = new Array(run.track.slotList.length).fill(null);
    for (const gid of lab.gates) if (GATE_BY_ID[gid]) run.gates.push({ uid: uidCounter++, defId: gid, lvl: 1, fired: 0 });
    run.cards.length = 0;
    for (const cid of lab.cards) if (CARD_BY_ID[cid]) addCard(run, cid);
    run.charms.length = 0;
    for (const ch of lab.charms) if (CHARM_BY_ID[ch]) run.charms.push({ id: ch, lvl: 1 });
    autoPlace(run);
    computeStats(run);
    run.gold = 0; run.goldEarned = 0;
    run.blindBase = lab.goal;
    startStage(run, true);
    run.goal = lab.goal;                       // la meta del puzle manda
    run.fuel = run.fuelMax;
    run.phase = 'run';
    return run;
  }

  function applyPerks(run) {
    const u = run.unlocks || {};
    if (u.perk_gold) run.gold += 45;
    if (u.perk_pow) run.perkGatePow = 0.1;
    if (u.perk_fuel) run.perkFuel = 0.15;
    if (run.gold) run.goldEarned += run.gold;
  }

  function cardLvl(run, id) { const c = run.cards.find((x) => x.id === id); return c ? c.lvl : 0; }

  /* ---- estructura de ciegas ---- */
  function blindInfoFor(run, stage) {
    const ante = Math.max(1, Math.floor((stage - 1) / 3) + 1);
    const idx = (stage - 1) % 3;
    const blind = BLINDS[idx];
    let boss = null, modDef = MOD_BY_ID.nada;
    if (blind.id === 'boss') {
      const used = run.bossHistory || [];
      let pool = BOSSES.filter((b) => used.indexOf(b.id) < 0);
      if (!pool.length) pool = BOSSES.slice();
      boss = pool[(rnd01() * pool.length) | 0];
      modDef = boss;
    } else if (blind.id === 'big' && ante >= 1) {
      const pool = STAGE_MODS.filter((m) => m.id !== 'nada' && (!run.stageMod || m.id !== run.stageMod.id));
      modDef = pool[(rnd01() * pool.length) | 0] || MOD_BY_ID.nada;
    }
    const base = Math.round(goalFor(ante) * blind.mult);
    const info = { stage, ante, idx, blind, boss, modDef, base };
    // v23 · el cielo de la ciega se sortea al planificar el ante, no al entrar:
    // así Nyx puede "vestir" el clima de la próxima ciega en la tienda.
    info.weather = rollWeather(run, info);
    return info;
  }
  // plan del ante: las 3 ciegas se deciden al entrar y se pueden ver todas
  function anteBlinds(run, ante) {
    run.plans = run.plans || {};
    if (!run.plans[ante]) {
      run.plans[ante] = [0, 1, 2].map((i) => blindInfoFor(run, (ante - 1) * 3 + i + 1));
    }
    return run.plans[ante];
  }
  function blindAt(run, stage) {
    const ante = Math.max(1, Math.floor((stage - 1) / 3) + 1);
    return anteBlinds(run, ante)[(stage - 1) % 3];
  }
  // información de la ciega que viene (cacheada para que el menú y la partida coincidan)
  function peekNext(run) { return blindAt(run, run.stage + 1); }
  function applyBlind(run, info) {
    run.stage = info.stage;
    run.ante = info.ante;
    run.blindIdx = info.idx;
    run.blind = info.blind;
    run.boss = info.boss || null;
    run.stageMod = info.modDef || MOD_BY_ID.nada;
    run.blindBase = info.base;
    // clima de la ciega (el jefe va sin clima)
    run.weather = info.weather || rollWeather(run, info);
    run.weatherChanged = true;
    run.wxHistory = (run.wxHistory || []).concat([run.weather.id]).slice(-4);
    run.wxLap = null;
    if (run.boss) {
      run.bossHistory = (run.bossHistory || []);
      run.bossHistory.push(run.boss.id);
      if (run.bossHistory.length > 3) run.bossHistory.shift();
      run.stat.bossFought = (run.stat.bossFought || 0) + 1;
    }
    run.nyxNow = null;
    run.nyxGoal = 1;
    if (run.nyxNext) {
      const cx = run.nyxNext;
      if (run.boss) {
        run.nyxGoal = nyxTier(run.nyxHeat).jefe;   // con jefe no se cambia la regla: sólo la meta
      } else {
        run.stageMod = cx.def;                    // te cambia el ambiente por el suyo
      }
      run.nyxNow = { habit: cx.habit, share: cx.share, id: cx.def.id, nombre: cx.def.nombre,
        icono: cx.def.icono, color: cx.def.color, desc: cx.boss || cx.def.desc, say: cx.def.say, label: cx.def.label };
      run.nyxLast = cx.habit;
      run.stat.nyxReads = (run.stat.nyxReads || 0) + 1;
      run.nyxNext = null;
    }
    run.bossDefeated = false;
    run.bossRewardTaken = false;
  }

  function startStage(run, first) {
    if (!run.blind) applyBlind(run, blindInfoFor(run, run.stage || 1));
    run.scoreStage = 0;
    run.lapsStage = 0;
    run.stageSpeed = 0;
    run.stageMult = 1;
    run.lapPot = 0;
    run.chain = 1;
    run.lapSeq = [];
    run.lastCombos = [];
    run.comboMult = 1;
    run.halfDone = false;
    run.wearSafe = false;
    run.superLap = false;
    run.milestoneFlash = null;
    run.phase = 'run';
    run.cursor = 0;
    // vueltas de combustible de esta ciega (pequeña 10 / grande 12 / jefe 14) + taller de boxes
    const bid = (run.blind && run.blind.id) || 'big';
    run.lapBase = (CFG.laps[bid] || CFG.fuelMax) + (run.extraLaps || 0);
    computeStats(run);
    run.fuel = run.fuelMax;
    run.wear = 0;
    run.reUse = {};
    run.prevGateId = null;
    const api = makeApi(run);
    eachOwned(run, (def, c) => { if (def.onStageStart) def.onStageStart(run, c.lvl, api); });
    computeStats(run);
    run.fuel = Math.min(run.fuelMax, run.fuel);
    run.wear = 0;
    // la meta se calcula al final para que cuenten las reliquias de inicio
    const gmod = ((run.stageMod && run.stageMod.mod.goal) || 1) * (run.nyxGoal || 1);
    run.goal = Math.max(10, Math.round((run.blindBase || goalFor(run.ante || 1)) * gmod * (run.goalMult || 1)));
    // Asfalto suelto: las puertas se barajan de sitio al empezar
    if (run.stageMod && run.stageMod.mod && run.stageMod.mod.shuffleStart) {
      const slots = run.slots;
      for (let i = slots.length - 1; i > 0; i--) {
        const j = (rnd01() * (i + 1)) | 0;
        const t = slots[i]; slots[i] = slots[j]; slots[j] = t;
      }
    }
    // v28 · maldiciones del Bucle (se aplican a cada ciega, no al crearla)
    const _lm = loopMods(run);
    run.curseGold = _lm.gold;
    run.curseScore = _lm.score;
    if (_lm.goal !== 1) run.goal = Math.max(10, Math.round(run.goal * _lm.goal));
    if (_lm.laps) run.fuel = Math.max(1, run.fuel + _lm.laps);
    if (_lm.wear0) run.wear = Math.min(CFG.wearMax - 1, run.wear + _lm.wear0);
    run.wxLap = wxLapPrep(run);      // v24: la primera vuelta también tiene cielo
    run.lastSpeed = 0;
    run.wxMissed = 0;
    // v32 · modo vuelta rápida: una sola ciega con depósito de sprint
    if (run.mode === 'rush') {
      run.fuelMax = CFG.rushLaps;
      run.fuel = CFG.rushLaps;
      const _tid = (run.track && run.track.id) || run.trackId;
      run.goal = CFG.rushGoalByTrack[_tid] || CFG.rushGoal;
    }
    // v32 · modo duelo: Nyx sale a tu mismo ritmo, un poco por delante
    if (run.mode === 'duel') {
      const laps = Math.max(4, run.lapBase || CFG.laps.big);
      run.duel = { nyx: Math.round(run.goal * CFG.duelStart), rate: (run.goal / laps) / CFG.duelK, lap: 0 };
    }
    if (run.mode === 'arch' && run.arch) run.archOn = run.arch.keep(run);
    void first;
  }

  /* ------------------------------------------------------------------
     v24 · MOTOR DE MECÁNICAS DEL CLIMA
     Una vuelta se "arma" antes de conducirse (`wxLapPrep`) y se "cobra"
     al cerrarse (`wxLapEnd`). Las puertas consultan el estado de la vuelta
     en `fireSlot`. Así cada clima tiene UNA regla propia y no toca nada más.
     ------------------------------------------------------------------ */
  function lastFilledSlot(run) {
    for (let i = run.slots.length - 1; i >= 0; i--) if (run.slots[i] != null) return i;
    return -1;
  }
  function randFilledSlot(run, except) {
    const occ = [];
    for (let i = 0; i < run.slots.length; i++) if (run.slots[i] != null && i !== except) occ.push(i);
    if (!occ.length) return -1;
    return occ[(rnd01() * occ.length) | 0];
  }
  function shuffleSlots(run) {                 // v24 · tornado: el viento reordena tus puertas
    const occ = [];
    for (let i = 0; i < run.slots.length; i++) if (run.slots[i] != null) occ.push(i);
    const vals = occ.map((i) => run.slots[i]);
    for (let i = vals.length - 1; i > 0; i--) {
      const j = (rnd01() * (i + 1)) | 0;
      const t = vals[i]; vals[i] = vals[j]; vals[j] = t;
    }
    occ.forEach((idx, k) => { run.slots[idx] = vals[k]; });
    return vals.length > 1;
  }
  function wxFloat(run, txt, color) {
    const p = run.track.at(run.cursor);
    run.floats.push({ x: p.x, y: p.y - 78, txt: txt, color: color || '#ffffff', t: 0, life: 1.15, size: 14 });
  }
  function wxLapPrep(run) {
    const w = run.weather || null;
    const m = (w && w.mec) || null;
    const o = { id: (m && m.id) || null, mult: 1, keepChain: false, deadSlot: -1, deadSlot2: -1,
      blindFirst: false, wearX: 0, noForecast: false, txt: '', col: (w && w.color) || '#ffffff' };
    if (!m) return o;
    const lp = (run.lapsStage || 0) + 1;
    switch (m.id) {
      case 'derrape':
        if (rnd01() < m.p) { o.deadSlot = lastFilledSlot(run); o.txt = 'DERRAPE'; }
        break;
      case 'puntoCiego':
        o.blindFirst = true;
        break;
      case 'racha':
        o.mult = rnd01() < 0.5 ? m.alta : m.baja;
        o.txt = o.mult > 1 ? 'RACHA A FAVOR ×' + m.alta : 'RACHA EN CONTRA ×' + m.baja;
        break;
      case 'recalentamiento': {
        const hot = (run.lastSpeed || 0) > CFG.baseSpeed * 1.02;
        if (hot) { o.wearX = m.wearX; o.mult = m.scoreX; o.txt = 'MOTOR AL ROJO ×' + m.wearX; }
        break;
      }
      case 'rayo':
        if (lp % m.cada === 0) { o.deadSlot = randFilledSlot(run); o.mult = m.scoreX; o.txt = '¡RAYO! ×' + m.scoreX; }
        break;
      case 'hielo':
        if (rnd01() < m.p) { o.keepChain = true; o.txt = 'DERRA PA · cadena intacta'; }
        break;
      case 'ceguera':
        o.noForecast = true;
        break;
      case 'eclipse':
        o.deadSlot = randFilledSlot(run);
        o.mult = m.scoreX;
        o.txt = 'APAGÓN · +' + Math.round((m.scoreX - 1) * 100) + ' %';
        break;
      case 'vaiven': {
        const par = ((run.lapsStage || 0) % 2) === 0;
        o.mult = par ? m.alta : m.baja;
        o.txt = par ? 'VENDAVAL A FAVOR ×' + m.alta : 'VENDAVAL EN CONTRA ×' + m.baja;
        break;
      }
      case 'giro':
        if (shuffleSlots(run)) o.txt = 'GIRO DE PUERTAS';
        break;
      case 'calma':
        o.mult = 1; o.txt = '';
        break;
      case 'corrosion':
        o.txt = ''; break;
      case 'cosecha':
        o.txt = ''; break;
      case 'marea':
        o.txt = ''; break;
      case 'dosRayos':
        if (lp % m.cada === 0) {
          o.deadSlot = randFilledSlot(run);
          o.deadSlot2 = randFilledSlot(run, o.deadSlot);
          o.mult = m.scoreX;
          o.txt = '¡DOS RAYOS! ×' + m.scoreX;
        }
        break;
      case 'fundido': o.txt = ''; break;
      case 'filtro': o.txt = ''; break;
    }
    return o;
  }
  function wxLapEnd(run, o) {
    if (!o) return;
    const st = run.stats;
    const m = (run.weather && run.weather.mec) || {};
    if (o.wearX) run.wear = clamp(run.wear + (st.wearPerLap || 0) * (o.wearX - 1), 0, 999);
    if (m.id === 'abolladura' && run.wxMissed) run.wear = clamp(run.wear + (m.wearPerMiss || 0) * run.wxMissed, 0, 999);
    if (m.id === 'fundido' && (run.gatesThisLap || 0) === 0) run.fuel = Math.max(0, run.fuel - (m.fuelNoGate || 1));
    // v24 · mecánicas de acumulación
    if (m.id === 'corrosion') {
      const extra = (m.porVuelta || 0.3) * Math.max(0, (run.lapsStage || 0) - 1);
      if (extra > 0) run.wear = clamp(run.wear + extra, 0, 999);
    }
    if (m.id === 'cosecha') {
      const g = (m.goldPerGate || 2) * (run.gatesThisLap || 0);
      if (g) {
        run.gold += g; run.goldEarned += g;
        run.wxCosecha = (run.wxCosecha || 0) + g;
        wxFloat(run, 'COSECHA +' + g + '◈', '#fbbf24');
      }
    }
    if (m.id === 'marea') {
      const p = m.goalPorVuelta || 0.05;
      const sube = Math.round(run.goal * p);
      run.goal += sube;
      if (sube) wxFloat(run, 'LA MAREA SUBE +' + fmt(sube), (run.weather && run.weather.color) || '#38bdf8');
    }
    run.wxMissed = 0;
    if (o.txt) wxFloat(run, o.txt, o.col);
  }

  /* ------------------------------------------------------------------
     SIMULACIÓN
     ------------------------------------------------------------------ */
  function doLap(run) {
    const st = run.stats;
    run.hotSwaps = 0;          // una permuta en caliente por vuelta
    run.laps++;
    run.lapsStage++;
    run.lapTicks++;

    const speedFactor = Math.pow(run.speed / CFG.baseSpeed, CFG.speedExp);
    const bmd = (run.stageMod && run.stageMod.mod) || {};
    const ghostScore = (bmd.noGhost ? 0 : run.ghosts * 14 * st.ghostMult) * (bmd.ghostHalf ? 0.5 : 1);
    if (ghostScore) run.lapPot += ghostScore * run.stageMult;
    run.lapFlat = CFG.baseScorePerLap + st.scoreFlatLap + ghostScore + run.lapPot;
    run.lapMult = st.scoreMult * speedFactor * (((run.weather && run.weather.mod) || {}).score || 1);

    /* ---------- COMBINACIONES DE PISTA (se evalúan antes de las cartas) ---------- */
    const combos = evalCombos(run.lapSeq);
    run.lastCombos = combos;
    run.newCombos = [];
    // los combos se suman con peso decreciente (antes se multiplicaban entre sí: x87)
    const cmults = combos.filter((c) => c.mult).map((c) => c.mult).sort((a, b) => b - a);
    let comboBase = 1;
    for (let i = 0; i < cmults.length; i++) comboBase += (cmults[i] - 1) * Math.pow(0.6, i);
    for (const c of combos) {
      if (c.apply) c.apply(run);
      if (!run.discovered.has(c.id)) { run.discovered.add(c.id); run.newCombos.push(c.id); }
    }
    run.lapComboCount = combos.length;
    // v30 · lo que Nyx vigila: cada vuelta se apunta en qué te apoyas
    if (!run.hab) run.hab = { laps: 0, fantasma: 0, combo: 0, oro: 0, vel: 0, cartas: 0, puertas: 0 };
    run.hab.laps++;
    if (run.ghosts >= 4) run.hab.fantasma++;
    if (combos.length >= 2) run.hab.combo++;
    if (run.gold >= 60) run.hab.oro++;
    if (run.speed >= CFG.baseSpeed * 1.35) run.hab.vel++;
    if (run.cards.length >= 6) run.hab.cartas++;
    if (run.gates.length && run.gates.reduce((a, g) => a + (g.lvl || 1), 0) / run.gates.length >= 2) run.hab.puertas++;
    if (combos.length > (run.stat.maxCombos || 0)) run.stat.maxCombos = combos.length;
    if (combos.some((c) => c.id === 'real')) run.stat.gotReal = true;

    const api = makeApi(run);
    eachOwned(run, (def, c) => { if (def.onLap) def.onLap(run, c.lvl, api); });

    const comboFull = bmd.noCombo ? 1 : comboBase * (1 + run.comboBoost + (run.modCombo || 0) + (run.stats.comboHelp || 0));
    const comboMult = bmd.comboHalf ? 1 + (comboFull - 1) * 0.5 : comboFull;   // v30 · Nyx a medias
    run.comboMult = comboMult;

    /* ---------- SÚPER VUELTA (jackpot intermitente) ---------- */
    const superChance = Math.min(0.06, 0.015 * (1 + (st.luck || 0)));
    run.superLap = rnd01() < superChance;
    const superMult = run.superLap ? CFG.superMult : 1;

    // v24 · el clima puede doblar o hundir la vuelta (racha, rayo, eclipse, vaivén…)
    const wx = run.wxLap || wxLapPrep(run);
    run.wxNow = wx;
    // v28 · bucle (permanente) + contrato de la ciega (temporal): todo suma en la misma cifra
    // v32 · arquetipo forzado: si lo mantienes, todo puntúa ×1,3 (y Nyx lo sabe)
    if (run.mode === 'arch' && run.arch) run.archOn = !!run.arch.keep(run);
    const archK = (run.mode === 'arch' && run.archOn) ? CFG.archMult : 1;
    const bonusK = loopScore(run) * ((run.cMod && run.cMod.score) || 1) * (run.curseScore || 1) * archK;
    const gained = run.lapFlat * run.lapMult * comboMult * superMult * (wx.mult || 1) * bonusK;
    run.score += gained;
    run.scoreStage += gained;
    run.totLapScore = gained;
    // histórico de vueltas: la previsión de la pantalla de ciega usa la varianza real
    run.lapScores = run.lapScores || [];
    run.lapScores.push(gained);
    if (run.lapScores.length > 12) run.lapScores.shift();

    let cosecha = 1;
    for (const c of combos) if (c.goldMult) cosecha *= c.goldMult;
    let goldGain = ((CFG.baseGoldPerLap + st.goldFlat) * st.goldMult + run.goldGainPending) * cosecha * (run.lapGoldMult || 1);
    if (run.superLap) goldGain *= 3;
    run.gold += goldGain;
    run.goldEarned += goldGain;
    run.goldGainPending = 0;
    run.totLapGold = goldGain;

    if (run.stageMod && run.stageMod.mod.ghost && run.lapsStage % 5 === 0) run.ghosts = Math.min(CFG.ghostsMax, run.ghosts + 1);
    run.fuel = Math.max(0, run.fuel - st.fuelPerLap - (bmd.fuelDrain || 0));
    if (!run.lapWearLock) run.wear = clamp(run.wear + st.wearPerLap * Math.pow(run.speed / CFG.baseSpeed, CFG.wearExp), 0, 999);
    wxLapEnd(run, wx);                        // v24: cobra el clima de la vuelta
    run.lastSpeed = run.speed;
    if (run.superLap) run.stat.superLaps++;
    if (run.speed > (run.stat.maxSpeed || 0)) run.stat.maxSpeed = run.speed;

    run.wxLap = wxLapPrep(run);                // v24: se arma la siguiente vuelta
    run.lapPot = 0;
    run.lapMultN = 0;
    run.lapMultBlocked = false;
    if (!wx.keepChain) run.chain = 1;          // v24 · hielo: la cadena aguanta el derrape
    run.gatesThisLap = 0;
    run.lapSeq = [];
    run.comboBoost = 0;
    run.lapWearLock = false;
    run.lapGoldMult = 1;
    // jefe Caos: se barajan las puertas colocadas
    if (bmd.shuffle) {
      const occupied = [];
      for (let i = 0; i < run.slots.length; i++) if (run.slots[i] != null) occupied.push(i);
      const vals = occupied.map((i) => run.slots[i]);
      for (let i = vals.length - 1; i > 0; i--) { const j = (rnd01() * (i + 1)) | 0; const t2 = vals[i]; vals[i] = vals[j]; vals[j] = t2; }
      occupied.forEach((idx, k) => { run.slots[idx] = vals[k]; });
    }

    /* ---------- feedback ---------- */
    const carPos = run.track.at(run.cursor);
    const big = gained >= (run.goal * 0.12);
    run.floats.push({
      x: carPos.x, y: carPos.y - 34, txt: `+${fmt(gained)}`,
      color: run.superLap ? '#fde047' : (comboMult > 1 ? '#7bdff2' : '#ffffff'),
      t: 0, life: big ? 1.35 : 0.95, size: big ? 22 : 17,
    });
    if (goldGain >= 1) run.floats.push({ x: carPos.x, y: carPos.y - 4, txt: `+${fmt(goldGain)}◈`, color: '#fbbf24', t: 0, life: 0.9, size: 13 });
    combos.forEach((c, i) => {
      run.floats.push({ x: carPos.x, y: carPos.y - 58 - i * 17, txt: c.nombre, color: c.color, t: 0, life: 1.25 + i * 0.05, size: 13 });
    });
    if (run.superLap) run.floats.push({ x: carPos.x, y: carPos.y - 58 - combos.length * 17, txt: '¡SÚPER VUELTA x' + CFG.superMult + '!', color: '#fde047', t: 0, life: 1.5, size: 16 });

    /* ---------- hito de mitad de etapa ---------- */
    if (!run.halfDone && run.scoreStage >= run.goal * 0.5) {
      run.halfDone = true;
      const bonus = 14 + 6 * run.stage;
      run.gold += bonus;
      run.goldEarned += bonus;
      run.fuel = Math.min(run.fuelMax, run.fuel + 1);
      run.milestoneFlash = { txt: '¡MITAD!', sub: `+${bonus}◈ · +1 vuelta` };
    }

    // v32 · duelo: Nyx corre a la vez; si llega a la meta antes que tú, se acabó
    if (run.mode === 'duel' && run.duel) {
      run.duel.lap = run.lapsStage;
      run.duel.nyx += run.duel.rate;        // Nyx suma un tramo por cada vuelta que cierras
      if (run.duel.nyx >= run.goal && run.scoreStage < run.goal) {
        run.phase = 'dead';
        run.deadReason = 'Nyx ha cruzado la meta antes que tú. Te ha sacado ' + Math.round(run.duel.nyx - run.scoreStage) + ' puntos.';
        run.duelLost = true;
        run.defecit = 0;
        run.legacyEarned = Math.round(run.stage * 2 + Math.min(30, Math.sqrt(run.score) / 30));
        run.best = Math.max(run.best, run.score);
        checkAchv(run);
        return;
      }
    }
    // ¿etapa superada / fin?
    if (run.scoreStage >= run.goal) {
      // v32 · remates por modo
      if (run.mode === 'rush') { run.phase = 'win'; run.won = true; run.rushLeft = Math.max(0, run.rush ? run.rush.left : 0); run.stat.bossesBeaten = run.stat.bossesBeaten || 0; grant(run, 'win1'); checkAchv(run); return; }
      if (run.mode === 'lab') { run.phase = 'win'; run.won = true; run.labDone = true; grant(run, 'win1'); checkAchv(run); return; }
      if (run.mode === 'season' && run.season && run.season.leg >= run.season.legs) {
        run.phase = 'win'; run.won = true; grant(run, 'win1'); run.legacyEarned = (run.legacyEarned || 0) + 30; checkAchv(run); return;
      }
      const lastBoss = !!(run.blind && run.blind.id === 'boss') && (run.ante || 1) >= CFG.anteMax && !run.endless;
      run.phase = lastBoss ? 'win' : 'shop';
      if (lastBoss) {
        run.won = true;
        run.stat.bossesBeaten = (run.stat.bossesBeaten || 0) + 1;
        run.nyxHeatGain += NYX_HEAT.victoria;      // v31 · ganarle la run la deja tocada
        grant(run, 'win1');
        run.legacyEarned += 40;
        checkAchv(run);
        return;
      }
      const cg = (run.stageMod && run.stageMod.mod.clearGold) || 1;
      const bm = (run.blind && run.blind.clear) || 1;
      const bossDown = !!(run.blind && run.blind.id === 'boss');
      run.bossDefeated = bossDown;
      const payK = ((run.cMod && run.cMod.pay) || 1) * (run.curseGold || 1) * (run.nyxPay || 1)   // v28 + v31
        * (run.mode === 'season' ? CFG.seasonGoldK : 1);
      const bonus = Math.round(CFG.clearGold(run.stage) * cg * bm * payK);
      run.gold += bonus;
      run.goldEarned += bonus;
      run.lastClearBonus = bonus;
      // v22 · DEPÓSITO SOBRANTE: llegar sobrado paga. Es el equivalente a las manos
      // que te quedan en Balatro y convierte la eficiencia en economía.
      const left = Math.max(0, run.fuel);
      const wg = (((run.stageMod && run.stageMod.mod.gold) || 1)) * (((run.weather && run.weather.mod) || {}).gold || 1) *
        ((run.weather && run.weather.fuelPay) || 1);
      run.lastFuelBonus = (run.cMod && run.cMod.noFuelPay) ? 0 : Math.round(left * CFG.leftFuel(run.stage) * wg * payK);
      run.lastFuelLeft = round1(left);
      run.gold += run.lastFuelBonus;
      run.goldEarned += run.lastFuelBonus;
      // intereses: recompensa por ahorrar
      const noInt = run.stageMod && run.stageMod.mod.noInterest;
      run.lastInterest = noInt ? 0 : Math.min(run.interestX2 ? 24 : 12, Math.floor(run.gold / 10) * (run.interestX2 ? 2 : 1));
      run.gold += run.lastInterest;
      run.goldEarned += run.lastInterest;
      if (run.fuel < 10) grant(run, 'noslots');
      checkAchv(run);
      if (bossDown) {
        run.stat.bossesBeaten = (run.stat.bossesBeaten || 0) + 1;
        grant(run, 'boss1');
        if ((run.stat.bossesBeaten || 0) >= 3) grant(run, 'boss3');
      }
      run.pendingOffers = makeOffers(run);
      // v28 · ritmo para el espectro: puntos de la ciega, vueltas y total acumulado
      // v31 · si te ha leído en esta ciega y la has cerrado igual, sube el resentimiento
      if (run.nyxNow) run.nyxHeatGain += NYX_HEAT.aguante;
      if (run.boss) run.nyxHeatGain += NYX_HEAT.jefe;
      run.nyxNext = nyxRead(run);        // v30 · lo que Nyx te va a quitar en la próxima
      run.curve.push({ stage: run.stage, stageSc: run.scoreStage, sc: run.score,
        stageLaps: run.lapsStage, laps: run.laps, ante: run.ante || 1 });
      return;
    }
    if (run.fuel <= 0 || run.wear >= CFG.wearMax) {
      if (run.doubleLife && !run.doubleLifeUsed) {
        run.doubleLifeUsed = true;
        run.fuel = Math.max(run.fuel, 30);
        run.wear = Math.min(run.wear, 55);
        run.revivedFlash = true;
        return;
      }
      run.phase = 'dead';
      run.deadReason = run.fuel <= 0
        ? 'Te has quedado sin vueltas: el depósito se vació antes de llegar a la meta.'
        : 'El desgaste ha destrozado el coche: demasiada velocidad para tan pocas vueltas.';
      checkAchv(run);
      run.deficit = Math.max(0, run.goal - run.scoreStage);
      run.legacyEarned = Math.round(run.stage * 2 + Math.min(40, Math.sqrt(run.score) / 25));
      run.best = Math.max(run.best, run.score);
    }
  }

  function grant(run, id) {
    if (run.achv[id]) return;
    run.achv[id] = true;
    run.newAchv.push(id);
  }
  function checkAchv(run) {
    if (run.discovered.size >= 1) grant(run, 'first_combo');
    if (run.stat.maxCombos >= 5) grant(run, 'combo5');
    if (run.stat.gotReal) grant(run, 'real');
    if (run.stat.superLaps >= 1) grant(run, 'super');
    if (run.stage > 10) grant(run, 'stage10');
    if (run.stage > 20) grant(run, 'stage20');
    if (run.score >= 1e6) grant(run, 'million');
    if (run.score >= 1e7) grant(run, 'tenm');
    if (run.speed >= 1500) grant(run, 'fast');
    if (run.slots.every((x) => x != null)) grant(run, 'fullslots');
    if (run.charms.length >= 3) grant(run, 'charms3');
  }

  function fireSlot(run, slotIdx) {
    const md = (run.stageMod && run.stageMod.mod) || {};
    if (md.slotsCut && slotIdx >= md.slotsCut) { run.lastSlot = slotIdx; return; }
    const gUid = run.slots[slotIdx];
    if (!gUid) { run.lastSlot = slotIdx; return; }
    const g = run.gates.find((x) => x.uid === gUid);
    if (!g) { run.slots[slotIdx] = null; return; }
    const def = GATE_BY_ID[g.defId];
    run.lastSlot = slotIdx;
    const wx = run.wxLap;
    if (wx) {                                  // v24 · reglas del cielo, puerta a puerta
      if (wx.deadSlot === slotIdx || wx.deadSlot2 === slotIdx) {
        flash(run, slotIdx, wx.id === 'rayo' ? '¡RAYO!' : wx.id === 'eclipse' ? 'A OSCURAS' : 'DERRAPE', wx.col);
        run.wxMissed = (run.wxMissed || 0) + 1;
        run.weatherMissed = (run.weatherMissed || 0) + 1;
        return;
      }
      if (wx.blindFirst) {                     // niebla: la primera puerta no la ves
        wx.blindFirst = false;
        flash(run, slotIdx, 'PUNTO CIEGO', wx.col);
        run.wxMissed = (run.wxMissed || 0) + 1;
        run.weatherMissed = (run.weatherMissed || 0) + 1;
        return;
      }
    }
    const wMiss = ((run.weather && run.weather.mod) || {}).miss || 0;
    if (wMiss && rnd01() < wMiss) {
      flash(run, slotIdx, '¡GRANIZO!', '#bae6fd');
      run.weatherMissed = (run.weatherMissed || 0) + 1;
      run.wxMissed = (run.wxMissed || 0) + 1;
      return;
    }
    run.gateTicks++;
    run.gatesThisLap++;
    g.fired = (g.fired || 0) + 1;

    const repeat = !!(md.repeatPenalty && run.prevGateId === def.id);
    const power = run.chain * (repeat ? md.repeatPenalty : 1);
    run.chain = 1;
    const wearBefore = run.wear, fuelBefore = run.fuel, pendBefore = run.goldGainPending;
    def.fire(run, g.lvl, power);
    // reglas de jefe
    if (md.noRepair && run.wear < wearBefore) run.wear = wearBefore;
    if (md.noFuel && run.fuel > fuelBefore) run.fuel = fuelBefore;
    if (md.noGold && run.goldGainPending > pendBefore) run.goldGainPending = pendBefore;
    if (run._seqOverride) run._seqOverride = false;
    else run.lapSeq.push(def.id);

    const api = makeApi(run);
    eachOwned(run, (cd, c) => { if (cd.onGate) cd.onGate(run, c.lvl, api, def); });

    // las puertas que *repite*n la anterior no pueden guardarse como "última"
    // (si no, Reflejo se llamaría a sí misma infinitamente)
    run.prevGateId = def.id;
    if (['mult', 'cadena', 'eco', 'reflejo', 'comodin', 'onda'].indexOf(def.id) < 0) {
      run.lastGateDef = def;
      run.lastGateLvl = g.lvl;
    }
    // sólo recalculamos la velocidad (barato) en vez de todas las estadísticas
    refreshSpeed(run);
  }

  function advance(run, dist) {
    const L = run.track.length;
    let guard = 0;
    while (dist > 1e-9 && guard++ < 6000) {
      let nextPos = Infinity;
      for (let i = 0; i < run.track.slotList.length; i++) {
        const p = run.track.slotList[i].pos;
        if (p > run.cursor + 1e-6 && p < nextPos) nextPos = p;
      }
      const limit = Math.min(nextPos - run.cursor, L - run.cursor);
      if (dist < limit) { run.cursor += dist; dist = 0; }
      else {
        run.cursor += limit;
        dist -= limit;
        if (run.cursor >= L - 1e-6) { run.cursor = 0; doLap(run); if (run.phase !== 'run') break; }
        else {
          // índice de la ranura en nextPos
          let idx = -1;
          for (let i = 0; i < run.track.slotList.length; i++) if (Math.abs(run.track.slotList[i].pos - nextPos) < 1e-4) { idx = i; break; }
          if (idx >= 0) fireSlot(run, idx);
        }
      }
    }
  }

  function step(run, dt) {
    if (run.phase !== 'run' || run.paused) {
      // las animaciones de texto siguen avanzando
      for (const f of run.floats) f.t += dt;
      run.floats = run.floats.filter((f) => f.t < f.life);
      return;
    }
    const dtc = Math.min(dt, 0.12);
    // v32 · vuelta rápida: el reloj es el límite
    if (run.mode === 'rush' && run.rush) {
      run.rush.left = Math.max(0, run.rush.left - dtc);
      if (run.rush.left <= 0 && run.phase === 'run') {
        run.phase = 'dead';
        run.deadReason = 'Se acabó el tiempo: ' + CFG.rushTime + ' segundos y no llegaste a la meta.';
        run.rushOut = true;
        run.legacyEarned = Math.round(3 + Math.min(30, Math.sqrt(run.score) / 30));
        checkAchv(run);
        return;
      }
    }
    const dist = run.speed * dtc;
    advance(run, dist);
    for (const f of run.floats) f.t += dt;
    run.floats = run.floats.filter((f) => f.t < f.life);
    if (run.floats.length > 60) run.floats.splice(0, run.floats.length - 60);
  }

  /* ------------------------------------------------------------------
     COMPRAS / COLOCACIÓN / TIENDA
     ------------------------------------------------------------------ */
  function makeOffers(run) {
    const owned = new Set(run.cards.map((c) => c.id));
    const pool = CARDS.filter((c) => !owned.has(c.id) && isOpen(c, run.unlocks));
    const rarityBoost = (r) => (r === 'comun' ? 6 : r === 'rara' ? 3 : 1.4);
    const draw = (n, from) => {
      const out = [];
      const bag = from.slice();
      while (out.length < n && bag.length) {
        let total = 0;
        for (const c of bag) total += rarityBoost(c.rareza);
        let r = rnd01() * total, idx = 0, acc = 0;
        for (let i = 0; i < bag.length; i++) {
          acc += rarityBoost(bag[i].rareza);
          if (r <= acc) { idx = i; break; }
        }
        out.push(bag.splice(idx, 1)[0]);
      }
      return out;
    };
    const cardOffers = draw(3, pool).filter(Boolean).map((c) => c.id);
    const gatePool = GATE_DEFS.filter((g) => isOpen(g, run.unlocks) && GATE_RETIRED.indexOf(g.id) < 0);
    const gateOffers = [];
    while (gateOffers.length < 3 && gatePool.length) {
      const g = gatePool.splice((rnd01() * gatePool.length) | 0, 1)[0];
      gateOffers.push(g.id);
    }
    let charmOffer = null;
    if (run.charms.length < CFG.charmMax) {
      const owned = new Set(run.charms.map((c) => c.id));
      const cpool = CHARMS.filter((c) => !owned.has(c.id) && isOpen(c, run.unlocks));
      if (cpool.length) charmOffer = cpool[(rnd01() * cpool.length) | 0].id;
    }
    return { cards: cardOffers, gates: gateOffers, charm: charmOffer, bought: {}, taken: false };
  }

  function rerollOffers(run) {
    const off = run.pendingOffers;
    if (!off) return false;
    const cost = 12 + 8 * (off.rerolls || 0);
    if (run.gold < cost) return false;
    run.gold -= cost;
    run.rerolls = 0;
    const fresh = makeOffers(run);
    fresh.rerolls = (off.rerolls || 0) + 1;
    fresh.rerollCost = cost;
    run.pendingOffers = fresh;
    return true;
  }
  function skipDraft(run) {
    const off = run.pendingOffers;
    if (!off || off.taken) return false;
    off.taken = true;
    run.gold += 45;
    run.goldEarned += 45;
    return true;
  }
  function rerollCost(run) {
    const off = run.pendingOffers;
    return 12 + 8 * (off && off.rerolls ? off.rerolls : 0);
  }

  function addCharm(run, id) {
    if (run.charms.length >= CFG.charmMax) return false;
    run.charms.push({ id, lvl: 1 });
    computeStats(run);
    return true;
  }
  function addCard(run, id) {
    const ex = run.cards.find((c) => c.id === id);
    if (ex) { ex.lvl = Math.min(CFG.cardMaxLvl, ex.lvl + 1); computeStats(run); return true; }
    if (run.cards.length >= CFG.cardMax) return false;
    run.stat.cardsBought = (run.stat.cardsBought || 0) + 1;
    run.cards.push({ id, lvl: 1 });
    computeStats(run);
    return true;
  }
  // vender una carta: libera hueco y devuelve parte del oro
  function sellCard(run, id) {
    const i = run.cards.findIndex((c) => c.id === id);
    if (i < 0) return 0;
    const def = CARD_BY_ID[id];
    const c = run.cards[i];
    const back = Math.max(8, Math.round((def && def.precio ? def.precio : 30) * 0.35 * c.lvl));
    run.cards.splice(i, 1);
    run.gold += back; run.goldEarned += back;
    computeStats(run);
    return back;
  }
  // --- puertas = comodines: cada una ocupa una ranura del circuito ---
  function gateCapacity(run) { return run && run.slots ? run.slots.length : 6; }
  function gateCount(run) { return run && run.gates ? run.gates.length : 0; }
  function gateFreeSlots(run) { return Math.max(0, gateCapacity(run) - gateCount(run)); }
  // todas las puertas que tienes están SIEMPRE en pista: no hay inventario aparte
  function addGate(run, defId, lvl) {
    const def = GATE_BY_ID[defId];
    if (!def) return 'none';
    if (gateCount(run) >= gateCapacity(run)) {
      // sin ranura: la recompensa se convierte en +1 nivel a la puerta más floja
      const weak = run.gates.slice().sort((a, b) => a.lvl - b.lvl)[0];
      if (weak && weak.lvl < CFG.gateMaxLvl) { weak.lvl += 1; return 'upgraded'; }
      return 'full';
    }
    run.stat.gatesBought = (run.stat.gatesBought || 0) + 1;
    run.gates.push({ uid: uidCounter++, defId, lvl: lvl || 1, fired: 0 });
    autoPlace(run);
    return 'placed';
  }
  // v22 · compactar: dos puertas del mismo tipo -> una con +1 nivel (libera ranura)
  function compactGates(run, defId) {
    const same = run.gates.filter((g) => g.defId === defId).sort((a, b) => b.lvl - a.lvl);
    if (same.length < 2) return 'need2';
    if (run.gold < CFG.compactPrice) return 'gold';
    const keep = same[0], eat = same[1];
    if (keep.lvl >= CFG.gateMaxLvl) return 'max';
    run.gold -= CFG.compactPrice;
    keep.lvl = Math.min(CFG.gateMaxLvl, keep.lvl + 1);
    const i = run.gates.indexOf(eat);
    if (i >= 0) run.gates.splice(i, 1);
    const sl = run.slots.indexOf(eat.uid);
    if (sl >= 0) run.slots[sl] = null;
    autoPlace(run);
    computeStats(run);
    return 'ok';
  }
  // v22 · cambio en caliente: durante la carrera puedes intercambiar dos ranuras
  // una vez por vuelta, pagando desgaste. El circuito deja de estar congelado.
  function hotSwap(run, i, j) {
    if (!run || run.phase !== 'run') return false;
    if (i === j || i < 0 || j < 0 || i >= run.slots.length || j >= run.slots.length) return false;
    if ((run.hotSwaps || 0) >= 1) return false;
    if (run.slots[i] == null && run.slots[j] == null) return false;
    const t = run.slots[i]; run.slots[i] = run.slots[j]; run.slots[j] = t;
    run.hotSwaps = (run.hotSwaps || 0) + 1;
    run.wear = Math.min(CFG.wearMax - 0.5, run.wear + CFG.hotSwapWear);
    run.lapSeq = [];
    return true;
  }
  function sellGate(run, uid) {
    const i = run.gates.findIndex((x) => x.uid === uid);
    if (i < 0) return 0;
    const g = run.gates[i], def = GATE_BY_ID[g.defId];
    const refund = Math.max(1, Math.round(((def && def.precio) || 10) * CFG.sellRatio * (1 + (g.lvl - 1) * 0.25)));
    run.gates.splice(i, 1);
    for (let k = 0; k < run.slots.length; k++) if (run.slots[k] === uid) run.slots[k] = null;
    autoPlace(run);
    run.gold += refund;
    return refund;
  }
  function gateRefund(run, uid) {
    const g = run.gates.find((x) => x.uid === uid);
    if (!g) return 0;
    const def = GATE_BY_ID[g.defId];
    return Math.max(1, Math.round(((def && def.precio) || 10) * CFG.sellRatio * (1 + (g.lvl - 1) * 0.25)));
  }
  function buyCard(run, id) {
    const def = CARD_BY_ID[id];
    if (!def || run.gold < def.precio) return false;
    run.gold -= def.precio;
    addCard(run, id);
    return true;
  }
  // ¿se puede comprar? devuelve el motivo para poder explicarlo en la interfaz
  function canBuyGate(run, defId) {
    const def = GATE_BY_ID[defId];
    if (!def) return { ok: false, why: 'noexiste' };
    if (gateCount(run) >= gateCapacity(run)) return { ok: false, why: 'ranuras' };
    if (run.gold < def.precio) return { ok: false, why: 'oro' };
    return { ok: true };
  }
  function buyGate(run, defId) {
    const c = canBuyGate(run, defId);
    if (!c.ok) return false;
    run.gold -= GATE_BY_ID[defId].precio;
    addGate(run, defId, 1);
    return true;
  }
  function upgradeCard(run, id) {
    const c = run.cards.find((x) => x.id === id);
    if (!c || c.lvl >= CFG.cardMaxLvl) return false;
    const price = CFG.cardUpPrice(c.lvl);
    if (run.gold < price) return false;
    run.gold -= price;
    c.lvl++;
    computeStats(run);
    return true;
  }
  function upgradeGate(run, uid) {
    const g = run.gates.find((x) => x.uid === uid);
    if (!g || g.lvl >= CFG.gateMaxLvl) return false;
    const price = CFG.gateUpPrice(g.lvl);
    if (run.gold < price) return false;
    run.gold -= price;
    g.lvl++;
    return true;
  }

  function autoPlace(run) {
    const placed = new Set(run.slots.filter((x) => x !== null));
    const free = run.gates.filter((g) => !placed.has(g.uid));
    for (let i = 0; i < run.slots.length && free.length; i++) {
      if (run.slots[i] === null) run.slots[i] = free.shift().uid;
    }
  }
  function placeGate(run, uid, slotIdx) {
    const g = run.gates.find((x) => x.uid === uid);
    if (!g) return;
    const prevIdx = run.slots.indexOf(uid);
    if (prevIdx >= 0) run.slots[prevIdx] = null;
    run.slots[slotIdx] = uid;
  }
  function unplaceGate(run, slotIdx) { run.slots[slotIdx] = null; }
  function swapSlots(run, a, b) {
    const t = run.slots[a]; run.slots[a] = run.slots[b]; run.slots[b] = t;
  }
  // taller de boxes: +1 vuelta de combustible en todas las ciegas (sumidero de oro del late game)
  function boxesPrice(run) { return CFG.boxesPrice(run.boxes || 0); }
  function buyBoxes(run) {
    const n = run.boxes || 0;
    if (n >= CFG.maxBoxes) return false;
    const price = CFG.boxesPrice(n);
    if (run.gold < price) return false;
    run.gold -= price;
    run.boxes = n + 1;
    run.extraLaps = (run.extraLaps || 0) + 1;
    return true;
  }

  function continueEndless(run) {
    if (!run.won || run.endless) return false;
    run.endless = true;
    run.phase = 'shop';
    run.pendingOffers = makeOffers(run);
    return true;
  }
  function nextStage(run) {
    if (run.mode === 'season') return advanceSeason(run);
    const info = blindAt(run, run.stage + 1);
    applyBlind(run, info);
    run.pendingOffers = null;
    run.contract = null; run.cMod = null; run.contractOffers = null;   // v28
    // v30: `nyxNow`/`nyxGoal` los fija `applyBlind` para ESTA ciega; no se borran aquí
    run.shopsOpened = (run.shopsOpened || 0) + 1;
    startStage(run, false);
  }
  // v32 · ciega de una Temporada: siempre una ciega grande, meta por circuito
  function seasonInfo(run, leg) {
    const blind = BLINDS[1] || BLINDS[0];
    const info = {
      stage: leg, ante: leg, idx: 1, blind, boss: null, modDef: MOD_BY_ID.nada,
      // la Temporada tiene su propia curva: 5 tiendas no dan para el salto de ante
      base: Math.round(goalFor(1) * Math.pow(CFG.seasonStep, leg - 1) * (blind.mult || 1)),
    };
    info.weather = rollWeather(run, info);
    return info;
  }
  // avanza la temporada: cambia de circuito conservando la build
  function advanceSeason(run) {
    const s = run.season;
    if (!s || s.leg >= s.legs) return false;
    s.leg++;
    const t = trackById(s.tracks[s.leg - 1]);
    if (t) {
      run.track = t;
      run.slots = new Array(t.slotList.length).fill(null);
      autoPlace(run);
      run.trackChanged = true;      // la UI tiene que repintar la pista
    }
    applyBlind(run, seasonInfo(run, s.leg));
    run.pendingOffers = null;
    run.contract = null; run.cMod = null; run.contractOffers = null;
    startStage(run, false);
    return true;
  }
  // saltar ciega: oro rápido a cambio de no jugarla (no se puede saltar un jefe)
  function skipBlind(run) {
    const nb = peekNext(run);
    if (nb && nb.blind.id === 'boss') return false;
    const gold = Math.round(CFG.clearGold(run.stage) * 0.7);
    run.gold += gold; run.goldEarned += gold;
    run.lastSkipGold = gold;
    nextStage(run);
    return true;
  }

  function fmt(n) {
    if (n >= 1e12) return (n / 1e12).toFixed(2) + 'B';
    if (n >= 1e9) return (n / 1e9).toFixed(2) + 'MM';
    if (n >= 1e6) return (n / 1e6).toFixed(2) + 'M';
    if (n >= 1e4) return (n / 1e3).toFixed(1) + 'k';
    return Math.round(n).toLocaleString('es-ES');
  }

  /* ------------------------------------------------------------------
     v28 · CONTRATOS (apuestas de la ciega) Y MALDICIONES DEL BUCLE
     Un contrato es un riesgo OPCIONAL que eliges antes de correr: aprieta la
     ciega y paga más. Una maldición es el precio de entrar en el Bucle: se
     acumula para siempre y a cambio todo puntúa más. Ninguno toca el motor de
     vueltas: sólo retocan cifras al empezar la ciega (meta, depósito, desgaste)
     y dos multiplicadores en `doLap`.
     ------------------------------------------------------------------ */
  const CONTRACTS = [
    { id: 'ciego', nombre: 'A ciegas', icono: '◍', color: '#7dd3fc', pago: 1.40,
      desc: 'Sin previsión: no ves rango ni riesgo.', fx: { noForecast: true } },
    { id: 'seco', nombre: 'Depósito seco', icono: '◐', color: '#fbbf24', pago: 1.50,
      desc: 'Sales con 2 vueltas menos de combustible.', fx: { laps: -2 } },
    { id: 'frenos', nombre: 'Sin frenos', icono: '⊗', color: '#f87171', pago: 1.35,
      desc: 'Empiezas con el motor al 25 % de desgaste.', fx: { wear: 0.25 } },
    { id: 'meta', nombre: 'Meta alta', icono: '▲', color: '#c084fc', pago: 1.20,
      desc: 'La meta sube un 30 %… pero todo puntúa ×1.25.', fx: { goal: 1.3, score: 1.25 } },
    { id: 'sobra', nombre: 'Sin propina', icono: '◇', color: '#94a3b8', pago: 1.90,
      desc: 'El combustible que te sobre no se paga.', fx: { noFuelPay: true } },
    { id: 'limpio', nombre: 'Carrera limpia', icono: '✦', color: '#4ade80', pago: 1.00,
      desc: 'Sin trucos: no hay pago extra, pero tampoco riesgo.', fx: {} },
  ];
  const CONTRACT_BY_ID = {};
  for (const c of CONTRACTS) CONTRACT_BY_ID[c.id] = c;

  const CURSES = [
    { id: 'peso', nombre: 'Peso muerto', icono: '▼', color: '#94a3b8', desc: 'La meta de cada ciega sube un 12 %.', fx: { goal: 1.12 } },
    { id: 'sed', nombre: 'Sed', icono: '◐', color: '#fbbf24', desc: 'Sales con una vuelta menos de combustible.', fx: { laps: -1 } },
    { id: 'tasa', nombre: 'Tasa', icono: '◈', color: '#8ba0c2', desc: 'Todo el oro que ganas baja un 18 %.', fx: { gold: 0.82 } },
    { id: 'oxido', nombre: 'Óxido', icono: '✖', color: '#f97316', desc: 'Empiezas cada ciega con 12 puntos de desgaste.', fx: { wear0: 12 } },
    { id: 'eco', nombre: 'Eco', icono: '≋', color: '#c084fc', desc: 'La meta sube un 8 %, pero todo puntúa ×1.15.', fx: { goal: 1.08, score: 1.15 } },
  ];
  const CURSE_BY_ID = {};
  for (const c of CURSES) CURSE_BY_ID[c.id] = c;
  const LOOP_SCORE = 0.30;          // +30 % de puntuación por cada vuelta del Bucle
  const LOOP_CURSES = 3;            // maldiciones ofrecidas al entrar en el Bucle

  // tres contratos al azar para la ciega que viene (sin repetir)
  function contractOffers() {
    const pool = CONTRACTS.slice();
    const out = [];
    while (out.length < 3 && pool.length) out.push(pool.splice((rnd01() * pool.length) | 0, 1)[0]);
    return out;
  }
  // el jugador acepta (o no) un contrato justo antes de correr
  function applyContract(run, def) {
    run.contract = def || null;
    run.cMod = null;
    if (!def) return null;
    const fx = def.fx || {};
    run.cMod = { pay: def.pago || 1, score: fx.score || 1, noForecast: !!fx.noForecast, noFuelPay: !!fx.noFuelPay };
    if (fx.goal) run.goal = Math.max(10, Math.round(run.goal * fx.goal));
    if (fx.laps) run.fuel = Math.max(1, run.fuel + fx.laps);
    if (fx.wear) run.wear = Math.min(CFG.wearMax - 1, run.wear + fx.wear * CFG.wearMax);
    return run.cMod;
  }
  function nyxCounterOf(id) { return id ? NYX_BY_HABIT[id] || null : null; }
  function loopScore(run) { return 1 + LOOP_SCORE * ((run && run.loop) || 0); }
  // multiplicadores acumulados de las maldiciones del Bucle
  function loopMods(run) {
    const m = { goal: 1, laps: 0, gold: 1, wear0: 0, score: 1 };
    const list = (run && run.curses) || [];
    for (const id of list) {
      const d = CURSE_BY_ID[id];
      if (!d) continue;
      const fx = d.fx || {};
      if (fx.goal) m.goal *= fx.goal;
      if (fx.laps) m.laps += fx.laps;
      if (fx.gold) m.gold *= fx.gold;
      if (fx.wear0) m.wear0 += fx.wear0;
      if (fx.score) m.score *= fx.score;
    }
    return m;
  }
  function curseOffers(run) {
    const have = (run && run.curses) || [];
    const pool = CURSES.filter((c) => have.indexOf(c.id) < 0);
    const out = [];
    while (out.length < LOOP_CURSES && pool.length) out.push(pool.splice((rnd01() * pool.length) | 0, 1)[0]);
    return out;
  }

  /* ------------------------------------------------------------------
     v29 · DESAFÍO DIARIO
     Una fecha = una semilla = la misma run para todos. El circuito, el coche
     y el kit también salen de la semilla, así que dos personas con el mismo
     día juegan exactamente lo mismo sin conexión ni servidores.
     ------------------------------------------------------------------ */
  function dailyInfo(day) {
    const d = day || '1970-01-01';
    const seed = seedOf('loopler-daily:' + d);
    const t = TRACKS[seed % TRACKS.length];
    const c = CARS[(seed >>> 7) % CARS.length];
    const k = KITS[(seed >>> 15) % KITS.length];
    return { day: d, seed, track: t.id, trackName: t.nombre, car: c.id, carName: c.nombre, kit: k.id, kitName: k.nombre };
  }

  /* v22 · barrido de precios (x2,2) al cargar el módulo.
     Los ingresos NO cambian: se gana parecido y se paga el doble, así que el oro
     vuelve a ser una decisión y las puertas de oro, un multiplicador de verdad. */
  for (const g of GATE_DEFS) g.precio = Math.round((g.precio || 30) * CFG.priceK);
  for (const c of CARDS) c.precio = Math.round((c.precio || 40) * CFG.priceK);
  for (const ch of CHARMS) ch.precio = Math.round((ch.precio || 90) * CFG.priceK);

  /* ------------------------------------------------------------------
     EXPORT
     ------------------------------------------------------------------ */
  const CORE = {
    CFG, WORLD, TRACKS, trackById, CARS, carById, CARDS, CARD_BY_ID,
    GATE_DEFS, GATE_BY_ID, goalFor, createRun, step, startStage,
    gateCapacity, gateCount, gateFreeSlots, canBuyGate, sellGate, gateRefund,
    COMBOS, COMBO_BY_ID, evalCombos, UNLOCKS, legacyUnlocked, nextUnlock,
    CONTENT_UNLOCKS, UNLOCK_ID, unlockSet, unlockProgress, isOpen, nextContentUnlock, reqMet,
    STAGE_MODS, MOD_BY_ID, ACHIEVEMENTS, addCharm, refreshSpeed, CHARMS, CHARM_BY_ID, eachOwned,
    BLINDS, BLIND_BY_ID, BOSSES, BOSS_BY_ID, blindInfoFor, anteBlinds, blindAt, peekNext, skipBlind, continueEndless,
    KITS, KIT_BY_ID,
    rerollOffers, skipDraft, rerollCost,
    computeStats, makeOffers, addCard, addGate, buyCard, buyGate, sellCard,
    compactGates, hotSwap, WEATHERS, WEATHER_BY_ID, GATE_RETIRED, rollWeather,
    upgradeCard, upgradeGate, autoPlace, placeGate, unplaceGate, swapSlots, boxesPrice, buyBoxes,
    nextStage, cardLvl, fmt, round1, clamp,
    setSeed, getSeed, seedOf, dailyInfo,
    NYX_COUNTERS, NYX_BY_HABIT, nyxRead, NYX_MIN_LAPS,
    NYX_TIERS, nyxTier, NYX_HEAT,
    MODES, MODE_BY_ID, ARCHS, ARCH_BY_ID, LABS, labById, createLabRun, advanceSeason, seasonInfo,
    CONTRACTS, CONTRACT_BY_ID, contractOffers, applyContract, CURSES, CURSE_BY_ID, curseOffers, loopMods, loopScore, LOOP_SCORE,
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = CORE;
  global.CORE = CORE;
})(typeof window !== 'undefined' ? window : globalThis);
