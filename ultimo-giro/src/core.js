/* =====================================================================
   ÚLTIMO GIRO — motor puro (sin DOM)
   Roguelite de peonzas: montas, lanzas y no tocas. Cada duelo es contra
   Nyx, que estudia cómo ganas y viene preparada contra ello.
   Se usa igual en el navegador y en Node (tests de balance).
   ===================================================================== */
(function (global) {
  'use strict';

  const TAU = Math.PI * 2;
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

  /* ------------------------------------------------------------------
     AZAR SEMBRABLE — todo el azar del motor pasa por rnd01().
     Con semilla, la run es idéntica para todo el mundo (reto diario).
     ------------------------------------------------------------------ */
  let SEED = null, seedState = 0;
  function rnd01() {
    if (SEED === null) return Math.random();
    seedState = (seedState + 0x6D2B79F5) | 0;
    let t = Math.imul(seedState ^ (seedState >>> 15), 1 | seedState);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }
  function setSeed(s) {
    SEED = (s === null || s === undefined) ? null : (s >>> 0);
    seedState = SEED === null ? 0 : SEED | 0;
    return SEED;
  }
  const getSeed = () => SEED;
  // para guardar y retomar una run sembrada exactamente donde estaba
  const rngState = () => ({ seed: SEED, state: seedState });
  function rngRestore(o) { if (!o || o.seed === null || o.seed === undefined) { SEED = null; seedState = 0; } else { SEED = o.seed >>> 0; seedState = o.state | 0; } }
  function seedOf(str) {
    let h = 2166136261;
    for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619); }
    return h >>> 0;
  }
  const rnd = (a, b) => a + rnd01() * (b - a);
  const pick = (arr) => arr[(rnd01() * arr.length) | 0];
  function shuffle(arr) {
    const a = arr.slice();
    for (let i = a.length - 1; i > 0; i--) { const j = (rnd01() * (i + 1)) | 0; const t = a[i]; a[i] = a[j]; a[j] = t; }
    return a;
  }

  /* ------------------------------------------------------------------
     CONFIGURACIÓN — todas las perillas de balance viven aquí
     ------------------------------------------------------------------ */
  const CFG = {
    version: '0.2.0',
    dt: 1 / 120,                 // paso fijo de simulación
    barrios: 7, duelsPer: 3,     // 21 duelos; el tercero de cada barrio es de jefe
    // giro de la peonza de Nyx por barrio (medido con test/balance.js, no una fórmula)
    goalTable: [500, 1700, 4200, 8000, 14000, 25000, 44000], duelMult: [0.7, 1.0, 1.5],
    goalScale: 1.12,             // perilla global de dificultad (medida con bots tras los 20 climas)
    giroBase: 100,               // giro del jugador (su «vida» y su reloj)
    decay: 0.021,                // fracción de giro máximo que se pierde por segundo
    nyxDecay: 0.0025,
    sudden: 50, suddenK: 3,      // a partir de 50 s el desgaste se triplica
    vRef: 260, vMax: 950,        // velocidad de referencia de un choque «normal»
    comboWindow: 2.4,            // segundos para mantener la racha
    hitCd: 0.16,
    hungerK: 0.55, hungerMax: 1.6, // atracción que crece con el tiempo sin chocar
    nyxF0: 0.85, nyxF1: 0.085,   // fuerza de Nyx contra ti: F0 + F1·etapa
    startGold: 6, slots: 5, slotMax: 7, slotPrice: 20,
    priceSticker: [0, 5, 8, 12], pricePiece: [0, 5, 8, 11],
    upCost: (lvl) => 5 + 4 * (lvl - 1), lvlMax: 5,
    reroll0: 2,
    winGold: [4, 5, 8], goldPerBarrio: 1, spareStep: 20, ahorroPer: 5, ahorroMax: 5,
    outK: 8, outSelf: 0.18,      // sacar a Nyx = golpe ×8; que te saquen = −18 % de giro
    perfect: [0.80, 0.94], perfectBonus: 0.12,
    maxTime: 90,
  };
  const TOTAL = CFG.barrios * CFG.duelsPer;
  const ASCENSION_RULES = ['goal', 'force', 'spin', 'toll'];
  const SLOTS = ['punta', 'anillo', 'peso', 'nucleo'];
  const SLOT_NAME = {
    punta: ['Punta', 'Tip'], anillo: ['Anillo', 'Ring'], peso: ['Peso', 'Weight'], nucleo: ['Núcleo', 'Core'],
  };

  /* ------------------------------------------------------------------
     ESTADIOS
     ------------------------------------------------------------------ */
  const ARENAS = [
    { id: 'cuenco', n: ['El Cuenco', 'The Bowl'], R: 280, kb: 2.2, drag: 1, gaps: [],
      d: ['Estadio clásico, sin sorpresas.', 'The classic stadium. No surprises.'] },
    { id: 'plato', n: ['El Plato', 'The Dish'], R: 300, kb: 1.3, drag: 0.9, gaps: [],
      d: ['Casi plano: órbitas largas y choques a toda velocidad.', 'Nearly flat: long orbits, high-speed clashes.'] },
    { id: 'embudo', n: ['El Embudo', 'The Funnel'], R: 255, kb: 3.6, drag: 1.05, gaps: [],
      d: ['Muy inclinado: todo acaba en el centro, a golpes.', 'Steep: everything ends up brawling in the middle.'] },
    { id: 'azotea', n: ['La Azotea', 'The Rooftop'], R: 285, kb: 2.0, drag: 1, gaps: [{ a: 0, w: 0.5 }, { a: Math.PI, w: 0.5 }],
      d: ['Dos huecos en el muro: se puede salir volando.', 'Two gaps in the wall: tops can fly out.'] },
    { id: 'herradura', n: ['La Herradura', 'The Horseshoe'], R: 290, kb: 1.8, drag: 1, gaps: [{ a: Math.PI / 2, w: 0.9 }],
      d: ['Un lado entero abierto.', 'One whole side is open.'] },
    { id: 'tapa', n: ['La Tapa', 'The Lid'], R: 240, kb: 2.4, drag: 0.95, gaps: [{ a: 0.8, w: 0.34 }, { a: 2.9, w: 0.34 }, { a: 5.0, w: 0.34 }],
      d: ['Pequeño y con tres huecos: no hay donde esconderse.', 'Small, with three gaps: nowhere to hide.'] },
  ];
  const ARENA_BY_ID = {};
  for (const a of ARENAS) ARENA_BY_ID[a.id] = a;

  /* ------------------------------------------------------------------
     CLIMAS — cada uno actúa de forma única; los extremos, sólo en jefes
     ------------------------------------------------------------------ */
  const WEATHERS = [
    { id: 'despejado', ext: false, n: ['Despejado', 'Clear'], c: '#8ba0c2',
      d: ['Sin efecto.', 'No effect.'] },
    { id: 'lluvia', ext: false, n: ['Lluvia', 'Rain'], c: '#7bdff2', drag: 0.6,
      d: ['Suelo mojado: las peonzas resbalan y chocan más rápido.', 'Wet floor: tops slide and clash faster.'] },
    { id: 'viento', ext: false, n: ['Viento cruzado', 'Crosswind'], c: '#a7f3d0', wind: 130,
      d: ['Un viento fijo empuja a las dos peonzas hacia un lado.', 'A steady wind shoves both tops to one side.'] },
    { id: 'niebla', ext: false, n: ['Niebla', 'Fog'], c: '#cbd5e1', miss: 0.75,
      d: ['Los choques flojos no hacen daño a nadie.', 'Weak clashes hurt nobody.'] },
    { id: 'calor', ext: false, n: ['Ola de calor', 'Heatwave'], c: '#fb923c', decay: 1.25,
      d: ['Las dos peonzas se desgastan un 25 % más rápido.', 'Both tops wear down 25% faster.'] },
    { id: 'nieve', ext: false, n: ['Nieve', 'Snow'], c: '#e0f2fe', drag: 0.8, rebote: 0.12,
      d: ['Suelo helado: rebotes más vivos contra el muro y entre peonzas.', 'Icy floor: livelier bounces off walls and tops.'] },
    { id: 'granizo', ext: false, n: ['Granizo', 'Hail'], c: '#bae6fd', hail: 1.4,
      d: ['Caen piedras: os golpean a las dos cada poco.', 'Hailstones smack both tops every so often.'] },
    { id: 'tormenta', ext: false, n: ['Tormenta', 'Storm'], c: '#c084fc', bolt: 4.2,
      d: ['Un rayo cada 4 s sobre la peonza más cercana: a Nyx le duele ×3 tu golpe.', 'A bolt every 4s on the nearest top: Nyx takes 3× your hit.'] },
    { id: 'tornado', ext: false, n: ['Tornado', 'Twister'], c: '#5eead4', wind: 160, spin: 0.9,
      d: ['Un viento que va girando arrastra todo el estadio.', 'A turning wind drags the whole stadium around.'] },
    { id: 'calma', ext: false, n: ['Calma chicha', 'Dead calm'], c: '#a3b3c2', noCrit: true, decay: 0.8,
      d: ['Ni aire ni azar: nadie hace críticos y el giro dura un 20 % más.', 'No air, no luck: nobody crits and Spin lasts 20% longer.'] },
    { id: 'acida', ext: false, n: ['Lluvia ácida', 'Acid rain'], c: '#a3e635', acid: 0.006, decayP: 1.3,
      d: ['Lluvia que muerde: tu desgaste sube un 30 % y su peonza pierde giro sola.', 'Rain that bites: your wear goes up 30% and her top loses Spin by itself.'] },
    { id: 'aurora', ext: false, n: ['Aurora', 'Aurora'], c: '#67e8f9', harvest: 6,
      d: ['Cosechas luz: 1 ◈ por cada 6 golpes (máx. 4).', 'You harvest light: 1 ◈ per 6 hits (max 4).'] },
    { id: 'marea', ext: false, n: ['Marea', 'Tide'], c: '#38bdf8', tide: 0.7,
      d: ['El estadio sube y baja: os aprieta contra el centro y luego os suelta.', 'The stadium rises and falls: it squeezes you into the middle, then lets go.'] },
    /* ---- extremos: sólo en duelos de jefe ---- */
    { id: 'ventisca', ext: true, n: ['Ventisca', 'Blizzard'], c: '#dbeafe', drag: 0.55, decay: 1.2,
      d: ['Hielo y frío: se resbala muchísimo y el giro dura menos.', 'Ice and cold: slippery as hell, and Spin fades faster.'] },
    { id: 'eclipse', ext: true, n: ['Eclipse de Nyx', "Nyx's eclipse"], c: '#a78bfa', amp: 1.45,
      d: ['A oscuras, todos los golpes hacen un 45 % más. Los suyos también.', 'In the dark, every hit deals 45% more. Hers too.'] },
    { id: 'vendaval', ext: true, n: ['Vendaval', 'Gale'], c: '#22d3ee', wind: 260, flip: 3,
      d: ['Un viento brutal que cambia de sentido cada 3 s.', 'A brutal wind that flips direction every 3s.'] },
    { id: 'asfalto', ext: true, n: ['Suelo fundido', 'Molten floor'], c: '#fb7185', decay: 1.5, ampP: 1.35,
      d: ['El suelo arde: el giro de las dos dura mucho menos, pero tú pegas un 35 % más.', 'The floor is on fire: both Spins fade much faster, but you hit 35% harder.'] },
    { id: 'supercelula', ext: true, n: ['Supercélula', 'Supercell'], c: '#818cf8', bolt: 2.6, bolts: 2,
      d: ['Dos rayos cada 2,6 s.', 'Two bolts every 2.6s.'] },
    { id: 'mareanegra', ext: true, n: ['Marea negra', 'Black tide'], c: '#0ea5e9', drag: 1.7, regen: 0.006,
      d: ['Crudo hasta el eje: todo va lento y su peonza recupera giro sola.', 'Crude up to the axle: everything crawls and her top regrows Spin.'] },
    { id: 'ceniza', ext: true, n: ['Ceniza', 'Ashfall'], c: '#94a3b8', decayP: 1.4, spare: 2,
      d: ['Tu desgaste sube un 40 %, pero el giro que te sobre se paga doble.', 'Your wear goes up 40%, but leftover Spin pays double.'] },
  ];
  const WEATHER_BY_ID = {};
  for (const w of WEATHERS) WEATHER_BY_ID[w.id] = w;

  /* ------------------------------------------------------------------
     PIEZAS — cuatro huecos. El nivel es del hueco, no de la pieza:
     puedes cambiar de pieza sin perder lo invertido.
     ------------------------------------------------------------------ */
  const pc = (x) => Math.round(x * 100);
  const PIECES = [
    /* ---- PUNTAS: cómo se mueve ---- */
    { id: 'aguja', slot: 'punta', rar: 1, n: ['Aguja', 'Needle'],
      d: ['Estable, se queda cerca del centro. −{a} % de desgaste.', 'Stable, stays near the centre. −{a}% wear.'],
      a: (l) => 6 + 4 * l,
      st(S, l) { S.orbita *= 0.7; S.busca += 0.05; S.agarre *= 1.1; S.decay *= 1 - (0.06 + 0.04 * l); } },
    { id: 'goma', slot: 'punta', rar: 1, n: ['Goma', 'Rubber'],
      d: ['Persigue a Nyx. +{a} de fuerza, +12 % de desgaste.', 'Chases Nyx. +{a} Force, +12% wear.'],
      a: (l) => 2 + 2 * l,
      st(S, l) { S.busca += 0.5 + 0.05 * l; S.agarre *= 1.2; S.fuerza += 2 + 2 * l; S.decay *= 1.12; } },
    { id: 'bola', slot: 'punta', rar: 2, n: ['Bola', 'Ball'],
      d: ['Órbita amplia y rápida. +{a} de multi.', 'Wide, fast orbit. +{a} Multi.'],
      a: (l) => (0.2 + 0.15 * l).toFixed(2),
      st(S, l) { S.orbita *= 1.6; S.agarre *= 0.7; S.multi += 0.2 + 0.15 * l; } },
    { id: 'muelle', slot: 'punta', rar: 2, n: ['Muelle', 'Spring'],
      d: ['Rebota más. Los golpes contra el muro hacen +{a} %.', 'Bouncier. Wall slams deal +{a}%.'],
      a: (l) => 40 + 20 * l,
      st(S, l) { S.rebote += 0.15; S.muro += 0.4 + 0.2 * l; } },
    { id: 'taladro', slot: 'punta', rar: 2, n: ['Taladro', 'Drill'],
      d: ['Se pega y roza: {a} % de tu golpe por segundo mientras tocas a Nyx.', 'Sticks and grinds: {a}% of your hit per second while touching Nyx.'],
      a: (l) => 14 + 8 * l,
      st(S, l) { S.busca += 0.35; S.roce += 0.14 + 0.08 * l; } },
    { id: 'zigzag', slot: 'punta', rar: 3, n: ['Zigzag', 'Zigzag'],
      d: ['Da acelerones hacia Nyx. +{a} % de crítico.', 'Lunges at Nyx. +{a}% crit.'],
      a: (l) => 4 + 3 * l,
      st(S, l) { S.zig = 1.6; S.crit += 0.04 + 0.03 * l; } },

    /* ---- ANILLOS: cómo pega ---- */
    { id: 'liso', slot: 'anillo', rar: 1, n: ['Liso', 'Smooth'],
      d: ['+{a} de fuerza.', '+{a} Force.'],
      a: (l) => 6 + 4 * l,
      st(S, l) { S.fuerza += 6 + 4 * l; } },
    { id: 'sierra', slot: 'anillo', rar: 1, n: ['Sierra', 'Saw'],
      d: ['+{a} de fuerza y +{b} % de crítico.', '+{a} Force and +{b}% crit.'],
      a: (l) => 3 + 3 * l, b: (l) => 10 + 2 * l,
      st(S, l) { S.fuerza += 3 + 3 * l; S.crit += 0.10 + 0.02 * l; } },
    { id: 'martillo', slot: 'anillo', rar: 2, n: ['Martillo', 'Hammer'],
      d: ['+{a} de fuerza, pero los choques flojos hacen la mitad.', '+{a} Force, but weak clashes deal half.'],
      a: (l) => 10 + 7 * l,
      st(S, l) { S.fuerza += 10 + 7 * l; },
      hit(h) { if (h.impact < 1) h.x *= 0.5; } },
    { id: 'gancho', slot: 'anillo', rar: 2, n: ['Gancho', 'Hook'],
      d: ['+{a} de fuerza. Cada golpe de racha suma +{b} de multi.', '+{a} Force. Each streak hit adds +{b} Multi.'],
      a: (l) => 3 + 2 * l, b: (l) => (0.06 + 0.05 + 0.02 * l).toFixed(2),
      st(S, l) { S.fuerza += 3 + 2 * l; S.racha += 0.05 + 0.02 * l; } },
    { id: 'corona', slot: 'anillo', rar: 3, n: ['Corona', 'Crown'],
      d: ['+2 de fuerza y +{a} de multi.', '+2 Force and +{a} Multi.'],
      a: (l) => (0.3 + 0.2 * l).toFixed(1),
      st(S, l) { S.fuerza += 2; S.multi += 0.3 + 0.2 * l; } },
    { id: 'erizo', slot: 'anillo', rar: 2, n: ['Erizo', 'Urchin'],
      d: ['+{a} de fuerza. Cuando te golpean, devuelves el {b} % de tu golpe.', '+{a} Force. When hit, you return {b}% of your hit.'],
      a: (l) => 4 + 3 * l, b: (l) => 30 + 10 * l,
      st(S, l) { S.fuerza += 4 + 3 * l; S.espinas += 0.3 + 0.1 * l; } },

    /* ---- PESOS: cuánto aguanta ---- */
    { id: 'disco', slot: 'peso', rar: 1, n: ['Disco', 'Disc'],
      d: ['+{a} de giro.', '+{a} Spin.'],
      a: (l) => 15 + 10 * l,
      st(S, l) { S.giroMax += 15 + 10 * l; } },
    { id: 'plomo', slot: 'peso', rar: 2, n: ['Plomo', 'Lead'],
      d: ['Pesada: +{a} de giro y empujas más de lo que te empujan.', 'Heavy: +{a} Spin, and you shove more than you get shoved.'],
      a: (l) => 30 + 15 * l,
      st(S, l) { S.masa += 0.6; S.giroMax += 30 + 15 * l; S.agarre *= 1.15; } },
    { id: 'pluma', slot: 'peso', rar: 1, n: ['Pluma', 'Feather'],
      d: ['Ligera y rápida: +{a} % de crítico, +5 de giro.', 'Light and fast: +{a}% crit, +5 Spin.'],
      a: (l) => 6 + 2 * l,
      st(S, l) { S.masa -= 0.25; S.crit += 0.06 + 0.02 * l; S.agarre *= 0.85; S.giroMax += 5; } },
    { id: 'volante', slot: 'peso', rar: 2, n: ['Volante', 'Flywheel'],
      d: ['−{a} % de desgaste: tu giro dura más.', '−{a}% wear: your spin lasts longer.'],
      a: (l) => 12 + 4 * l,
      st(S, l) { S.decay *= 1 - (0.12 + 0.04 * l); } },
    { id: 'aro', slot: 'peso', rar: 2, n: ['Aro ancho', 'Wide rim'],
      d: ['Más grande: chocas más. +{a} de fuerza, +10 de giro.', 'Bigger: more clashes. +{a} Force, +10 Spin.'],
      a: (l) => 2 + 2 * l,
      st(S, l) { S.radio += 6; S.fuerza += 2 + 2 * l; S.giroMax += 10; } },
    { id: 'lastre', slot: 'peso', rar: 3, n: ['Lastre', 'Ballast'],
      d: ['Algo más pesada. Recibes un {a} % menos de daño.', 'Somewhat heavier. You take {a}% less damage.'],
      a: (l) => 8 + 4 * l,
      st(S, l) { S.masa += 0.3; S.armor *= 1 - (0.08 + 0.04 * l); } },

    /* ---- NÚCLEOS: su truco ---- */
    { id: 'dinamo', slot: 'nucleo', rar: 1, n: ['Dinamo', 'Dynamo'],
      d: ['Cada golpe recupera un {a} % de tu giro.', 'Each hit restores {a}% of your Spin.'],
      a: (l) => (0.6 + 0.3 * l).toFixed(1),
      hit(h, d, l) { if (!h.mini) heal(d, d.P.giroMax * (0.006 + 0.003 * l)); } },
    { id: 'eco', slot: 'nucleo', rar: 2, n: ['Eco', 'Echo'],
      d: ['Uno de cada 4 golpes hace ×{a}.', 'Every 4th hit deals ×{a}.'],
      a: (l) => (2 + 0.5 * l).toFixed(1),
      hit(h, d, l) { if (h.n % 4 === 0) { h.x *= 2 + 0.5 * l; h.tag = 'eco'; } } },
    { id: 'chispa', slot: 'nucleo', rar: 2, n: ['Chispa', 'Spark'],
      d: ['Cada crítico suma +{a} de multi hasta el final del duelo.', 'Each crit adds +{a} Multi for the rest of the duel.'],
      a: (l) => (0.1 + 0.05 * l).toFixed(2),
      hit(h, d, l) { if (h.crit) d.dMulti += 0.1 + 0.05 * l; } },
    { id: 'turbina', slot: 'nucleo', rar: 1, n: ['Turbina', 'Turbine'],
      d: ['+{a} de multi por cada segundo de duelo.', '+{a} Multi per second of the duel.'],
      a: (l) => (0.02 + 0.01 * l).toFixed(2),
      tick(d, dt, l) { d.dMulti += (0.02 + 0.01 * l) * dt; } },
    { id: 'yunque', slot: 'nucleo', rar: 2, n: ['Yunque', 'Anvil'],
      d: ['Los golpes contra el muro hacen +{a} %.', 'Wall slams deal +{a}%.'],
      a: (l) => 80 + 40 * l,
      st(S, l) { S.muro += 0.8 + 0.4 * l; } },
    { id: 'furia', slot: 'nucleo', rar: 3, n: ['Furia', 'Fury'],
      d: ['Cuanto menos giro te queda, más pegas: hasta ×{a}.', 'The less Spin you have left, the harder you hit: up to ×{a}.'],
      a: (l) => (1.6 + 0.2 * l).toFixed(1),
      hit(h, d, l) { h.x *= 1 + (0.6 + 0.2 * l) * (1 - clamp(d.P.giro / d.P.giroMax, 0, 1)); } },
  ];
  const PIECE_BY_ID = {};
  for (const p of PIECES) PIECE_BY_ID[p.id] = p;

  /* ------------------------------------------------------------------
     PEGATINAS — modificadores pasivos (hasta 5; ampliable a 7)
     ------------------------------------------------------------------ */
  const STICKERS = [
    { id: 'tiza', rar: 1, n: ['Tiza', 'Chalk'], d: ['+6 de fuerza.', '+6 Force.'],
      st(S) { S.fuerza += 6; } },
    { id: 'cinta', rar: 1, n: ['Cinta americana', 'Duct tape'], d: ['+3 de fuerza por cada pegatina que lleves.', '+3 Force per sticker you own.'],
      st(S, run) { S.fuerza += 3 * run.stickers.length; } },
    { id: 'plomillo', rar: 1, n: ['Plomillo', 'Sinker'], d: ['+12 de fuerza, −10 % de giro.', '+12 Force, −10% Spin.'],
      st(S) { S.fuerza += 12; S.giroK *= 0.9; } },
    { id: 'callo', rar: 2, n: ['Callo', 'Callus'], d: ['+2 de fuerza para siempre por cada duelo que ganes.', '+2 Force forever for each duel you win.'],
      cnt: (it) => '+' + (it.n || 0),
      st(S, run, it) { S.fuerza += it.n || 0; }, won(run, d, it) { it.n = (it.n || 0) + 2; } },
    { id: 'relampago', rar: 1, n: ['Relámpago', 'Lightning'], d: ['+0,5 de multi.', '+0.5 Multi.'],
      st(S) { S.multi += 0.5; } },
    { id: 'ojo', rar: 2, n: ['Ojo de tigre', 'Tiger eye'], d: ['+0,05 de multi por golpe dado en el duelo (máx. +2).', '+0.05 Multi per hit landed this duel (max +2).'],
      hit(h, d) { h.multi += Math.min(2, 0.05 * d.hits); } },
    { id: 'metronomo', rar: 1, n: ['Metrónomo', 'Metronome'], d: ['+1 de multi con racha de 5 o más.', '+1 Multi at a streak of 5 or more.'],
      hit(h, d) { if (d.racha >= 5) h.multi += 1; } },
    { id: 'espuela', rar: 1, n: ['Espuela', 'Spur'], d: ['+1,5 de multi durante los primeros 8 s.', '+1.5 Multi for the first 8s.'],
      hit(h, d) { if (d.t < 8) h.multi += 1.5; } },
    { id: 'aliento', rar: 2, n: ['Último aliento', 'Last breath'], d: ['+2 de multi con tu giro por debajo del 30 %.', '+2 Multi while your Spin is below 30%.'],
      hit(h, d) { if (d.P.giro / d.P.giroMax < 0.3) h.multi += 2; } },
    { id: 'diente', rar: 2, n: ['Diente de oro', 'Gold tooth'], d: ['×1,5 de multi si empiezas el duelo con 20 ◈ o más.', '×1.5 Multi if you start the duel with 20 ◈ or more.'],
      st(S, run) { if (run.gold >= 20) S.xmulti *= 1.5; } },
    { id: 'doble', rar: 2, n: ['Doble fondo', 'False bottom'], d: ['×1,3 de multi.', '×1.3 Multi.'],
      st(S) { S.xmulti *= 1.3; } },
    { id: 'trebol', rar: 3, n: ['Trébol', 'Clover'], d: ['Los críticos hacen ×2 más.', 'Crits deal an extra ×2.'],
      hit(h) { if (h.crit) h.x *= 2; } },
    { id: 'hueco', rar: 2, n: ['Hueco', 'Blank'], d: ['×1,25 de multi por cada hueco de pegatina vacío.', '×1.25 Multi per empty sticker slot.'],
      st(S, run) { S.xmulti *= Math.pow(1.25, Math.max(0, run.slots - run.stickers.length)); } },
    { id: 'cometa', rar: 2, n: ['Cometa', 'Comet'], d: ['Cuanto más rápido vas al chocar, más pegas: hasta ×2.', 'The faster you are on impact, the harder you hit: up to ×2.'],
      hit(h) { h.x *= 1 + Math.min(1, h.speed / 700); } },
    { id: 'mazo', rar: 2, n: ['Mazo', 'Maul'], d: ['Los choques fuertes hacen ×2.', 'Heavy clashes deal ×2.'],
      hit(h) { if (h.impact >= 1.5) { h.x *= 2; h.tag = 'mazo'; } } },
    { id: 'cuentavueltas', rar: 3, n: ['Cuentavueltas', 'Rev counter'], d: ['Uno de cada 10 golpes hace ×5.', 'Every 10th hit deals ×5.'],
      hit(h) { if (h.n % 10 === 0) { h.x *= 5; h.tag = 'x5'; } } },
    { id: 'dado', rar: 1, n: ['Dado trucado', 'Loaded die'], d: ['+15 % de crítico.', '+15% crit.'],
      st(S) { S.crit += 0.15; } },
    { id: 'navaja', rar: 2, n: ['Navaja', 'Switchblade'], d: ['Los críticos multiplican +1 más.', 'Crits multiply by +1 more.'],
      st(S) { S.critMult += 1; } },
    { id: 'aceite', rar: 1, n: ['Aceite', 'Oil'], d: ['−20 % de desgaste.', '−20% wear.'],
      st(S) { S.decay *= 0.8; } },
    { id: 'venda', rar: 1, n: ['Venda', 'Bandage'], d: ['Cada crítico recupera un 2 % de tu giro.', 'Each crit restores 2% of your Spin.'],
      hit(h, d) { if (h.crit && !h.mini) heal(d, d.P.giroMax * 0.02); } },
    { id: 'cascara', rar: 1, n: ['Cáscara', 'Shell'], d: ['Recibes un 25 % menos de daño.', 'You take 25% less damage.'],
      st(S) { S.armor *= 0.75; } },
    { id: 'espinas', rar: 2, n: ['Espinas', 'Thorns'], d: ['Cuando te golpean, devuelves el 50 % de tu golpe.', 'When hit, you return 50% of your hit.'],
      st(S) { S.espinas += 0.5; } },
    { id: 'resorte', rar: 1, n: ['Resorte', 'Coil'], d: ['Los golpes contra el muro hacen +100 %.', 'Wall slams deal +100%.'],
      st(S) { S.muro += 1; } },
    { id: 'patada', rar: 2, n: ['Patada', 'Boot'], d: ['Sacar a Nyx del estadio hace el doble.', 'Knocking Nyx out of the stadium deals double.'],
      st(S) { S.out *= 2; } },
    { id: 'lima', rar: 2, n: ['Lima', 'File'], d: ['Rozas: 30 % de tu golpe por segundo mientras tocas a Nyx.', 'You grind: 30% of your hit per second while touching Nyx.'],
      st(S) { S.roce += 0.3; } },
    { id: 'hucha', rar: 1, n: ['Hucha', 'Piggy bank'], d: ['+3 ◈ por duelo ganado.', '+3 ◈ per duel won.'],
      won(run, d, it, pay) { pay.push(['hucha', 3]); } },
    { id: 'apuesta', rar: 1, n: ['Apuesta', 'Wager'], d: ['+1 ◈ por cada 10 % de giro que te sobre.', '+1 ◈ per 10% of Spin you have left.'],
      won(run, d, it, pay) { const g = Math.floor(clamp(d.P.giro / d.P.giroMax, 0, 1) * 10); if (g > 0) pay.push(['apuesta', g]); } },
    { id: 'chatarrero', rar: 2, n: ['Chatarrero', 'Scrapper'], d: ['Vendes pegatinas por su precio entero y ganas +3 de fuerza por cada una vendida.', 'Stickers sell for full price, and you gain +3 Force per sticker sold.'],
      cnt: (it) => '+' + (it.n || 0),
      st(S, run, it) { S.fuerza += it.n || 0; } },
    { id: 'rencor', rar: 3, n: ['Rencor', 'Grudge'], d: ['+0,4 de multi para siempre cada vez que Nyx te contrarresta.', '+0.4 Multi forever each time Nyx counters you.'],
      cnt: (it) => '+' + (it.n || 0).toFixed(1),
      st(S, run, it) { S.multi += it.n || 0; } },
    { id: 'trofeo', rar: 3, n: ['Trofeo', 'Trophy'], d: ['+0,5 de multi por cada jefe vencido en esta run.', '+0.5 Multi per boss beaten this run.'],
      cnt: (it, run) => '+' + (0.5 * (run.bosses || 0)).toFixed(1),
      st(S, run) { S.multi += 0.5 * (run.bosses || 0); } },
    { id: 'gemela', rar: 3, n: ['Peonza gemela', 'Twin top'], d: ['Lanzas además una peonza pequeña que pega al 35 %.', 'You also launch a small top that hits at 35%.'],
      st(S) { S.minis += 1; } },
    { id: 'iman', rar: 1, n: ['Imán', 'Magnet'], d: ['Tu peonza busca más a Nyx: más choques.', 'Your top seeks Nyx harder: more clashes.'],
      st(S) { S.busca += 0.35; } },
    { id: 'eje', rar: 3, n: ['Eje torcido', 'Bent axle'], d: ['×2 de multi, pero −30 % de giro.', '×2 Multi, but −30% Spin.'],
      st(S) { S.xmulti *= 2; S.giroK *= 0.7; } },
    { id: 'veleta', rar: 2, n: ['Veleta', 'Weathervane'], d: ['×1,5 de multi cuando el clima no es despejado.', '×1.5 Multi whenever the weather is not clear.'],
      start(d) { if (d.wx.id !== 'despejado') d.S.xmulti *= 1.5; } },
    { id: 'careta', rar: 2, n: ['Careta de Nyx', 'Nyx mask'], d: ['×1,6 de multi en los duelos de jefe.', '×1.6 Multi in boss duels.'],
      start(d) { if (d.info.boss) d.S.xmulti *= 1.6; } },
  ];
  const STICKER_BY_ID = {};
  for (const s of STICKERS) STICKER_BY_ID[s.id] = s;

  /* ------------------------------------------------------------------
     BOTÍN DE JEFE — al vencer a un jefe eliges 1 de 3. Se acumulan.
     Es lo que hace que tu golpe crezca de barrio en barrio.
     ------------------------------------------------------------------ */
  const BOONS = [
    { id: 'temple', n: ['Temple', 'Temper'], d: ['×1,5 de multi para siempre.', '×1.5 Multi for good.'],
      st(S) { S.xmulti *= 1.5; } },
    { id: 'filo', n: ['Filo', 'Edge'], d: ['×1,5 de fuerza para siempre.', '×1.5 Force for good.'],
      st(S) { S.fuerzaK *= 1.5; } },
    { id: 'pulso', n: ['Pulso', 'Pulse'], d: ['+0,75 de multi y +8 % de crítico.', '+0.75 Multi and +8% crit.'],
      st(S) { S.multi += 0.75; S.crit += 0.08; } },
    { id: 'rodamiento', n: ['Rodamiento', 'Bearing'], d: ['+25 % de giro y −10 % de desgaste.', '+25% Spin and −10% wear.'],
      st(S) { S.giroK *= 1.25; S.decay *= 0.9; } },
    { id: 'cicatriz', n: ['Cicatriz', 'Scar'], d: ['Recibes un 20 % menos de daño y devuelves el 30 % de tu golpe.', 'You take 20% less damage and return 30% of your hit.'],
      st(S) { S.armor *= 0.8; S.espinas += 0.3; } },
    { id: 'contrapeso', n: ['Contrapeso', 'Counterweight'], d: ['+1 hueco de pegatina.', '+1 sticker slot.'],
      take(run) { run.slots++; } },
    { id: 'engrase', n: ['Engrase', 'Grease job'], d: ['Tus cuatro piezas suben un nivel.', 'All four of your pieces gain a level.'],
      take(run) { for (const k of SLOTS) run.lv[k] = Math.min(CFG.lvlMax, run.lv[k] + 1); } },
    { id: 'cartera', n: ['Cartera de Nyx', "Nyx's wallet"], d: ['+18 ◈ ahora mismo.', '+18 ◈ right now.'],
      take(run) { run.gold += 18; recordGold(run, 'cartera', 18); } },
  ];
  const BOON_BY_ID = {};
  for (const b of BOONS) BOON_BY_ID[b.id] = b;

  /* ------------------------------------------------------------------
     PEONZAS DE SALIDA
     ------------------------------------------------------------------ */
  const KITS = [
    { id: 'clasica', n: ['La Clásica', 'The Classic'], pieces: { punta: 'aguja', anillo: 'liso', peso: 'disco', nucleo: 'dinamo' },
      d: ['Equilibrada y resistente. Para aprender.', 'Balanced and sturdy. Good for learning.'], req: null },
    { id: 'brava', n: ['La Brava', 'The Fierce'], pieces: { punta: 'goma', anillo: 'sierra', peso: 'pluma', nucleo: 'chispa' },
      d: ['Persigue y busca el crítico. Frágil.', 'Chases and hunts for crits. Fragile.'], req: { k: 'bestStage', n: 6, t: ['Llega al barrio 3', 'Reach district 3'] } },
    { id: 'pesada', n: ['La Pesada', 'The Heavy'], pieces: { punta: 'muelle', anillo: 'martillo', peso: 'plomo', nucleo: 'yunque' },
      d: ['Lenta. Estampa a Nyx contra el muro.', 'Slow. Slams Nyx into the wall.'], req: { k: 'bosses', n: 5, t: ['Vence a 5 jefes en total', 'Beat 5 bosses in total'] } },
  ];
  const KIT_BY_ID = {};
  for (const k of KITS) KIT_BY_ID[k.id] = k;
  function kitOpen(kit, meta) { return !kit.req || ((meta && meta[kit.req.k]) || 0) >= kit.req.n; }

  /* ------------------------------------------------------------------
     LAS PEONZAS DE NYX
     ------------------------------------------------------------------ */
  const NYX_TOPS = [
    { id: 'trompo', n: ['Trompo', 'Whipper'], c: '#c084fc', d: ['La de diario.', 'Her everyday top.'] },
    { id: 'avispa', n: ['Avispa', 'Wasp'], c: '#fde047', masa: 0.8, busca: 0.45, fK: 0.9, agarre: 0.85,
      d: ['Ligera y pesada de aguantar: no para de buscarte.', 'Light and relentless: it keeps coming at you.'] },
    { id: 'tortuga', n: ['Tortuga', 'Turtle'], c: '#86efac', masa: 1.6, gK: 1.12, fK: 0.75, agarre: 1.2,
      d: ['Pesada y con más giro, pero pega flojo.', 'Heavy with extra Spin, but hits softly.'] },
    { id: 'cuchilla', n: ['Cuchilla', 'Razor'], c: '#f87171', gK: 0.9, fK: 1.3,
      d: ['Menos giro, pero cada choque te duele más.', 'Less Spin, but every clash hurts you more.'] },
    { id: 'satelite', n: ['Satélite', 'Satellite'], c: '#7bdff2', orbita: 1.7, agarre: 0.8,
      d: ['Da vueltas por fuera y entra a toda velocidad.', 'Circles wide and comes in at full speed.'] },
  ];
  const BOSSES = [
    { id: 'coraza', n: ['La Coraza', 'The Shell'], c: '#94a3b8', masa: 1.3, rule: { weakHalf: true },
      d: ['Los choques flojos le hacen la mitad de daño.', 'Weak clashes deal half damage to it.'] },
    { id: 'sedienta', n: ['La Sedienta', 'The Thirsty'], c: '#fb7185', rule: { decay: 1.6 },
      d: ['Tu giro se desgasta un 60 % más rápido.', 'Your Spin wears down 60% faster.'] },
    { id: 'gemelas', n: ['Las Gemelas', 'The Twins'], c: '#f0abfc', rule: { twins: true }, fK: 0.7,
      d: ['Son dos. Tienes que parar a las dos.', 'There are two. You must stop both.'] },
    { id: 'ancla', n: ['El Ancla', 'The Anchor'], c: '#60a5fa', masa: 3, agarre: 1.5, rule: { noOut: true },
      d: ['Pesadísima: casi no se mueve y no hay quien la saque.', 'Massive: barely moves and cannot be knocked out.'] },
    { id: 'puas', n: ['La Púas', 'The Spikes'], c: '#f97316', rule: { recoil: 0.012 },
      d: ['Cada golpe que le das te cuesta un 1,2 % de giro.', 'Every hit you land costs you 1.2% Spin.'] },
    { id: 'espejo', n: ['El Espejo', 'The Mirror'], c: '#e2e8f0', rule: { noCrit: true },
      d: ['Tus críticos le hacen daño normal.', 'Your crits deal normal damage to it.'] },
  ];
  const FINAL = { id: 'nyx', n: ['La Negra', 'The Black One'], c: '#f472b6', masa: 1.3, fK: 1.1, gK: 1.15, rule: { final: true },
    d: ['La peonza de Nyx. A media vida se enfada: pega más y saca una segunda.', "Nyx's own top. At half Spin she gets angry: hits harder and launches a second one."] };
  const BOSS_BY_ID = {};
  for (const b of BOSSES) BOSS_BY_ID[b.id] = b;
  BOSS_BY_ID[FINAL.id] = FINAL;
  // Segunda fase sólo para jefes de barrio; La Negra conserva su enfado final.
  const BOSS_PHASES = {
    coraza: { trigger: 'half', label: ['LA CORAZA SE ABRE', 'THE SHELL CRACKS'] },
    sedienta: { trigger: 'half', label: ['LA SEDIENTA APRIETA', 'THE THIRSTY TOP TIGHTENS'] },
    gemelas: { trigger: 'one-left', label: ['QUEDA UNA GEMELA', 'ONLY ONE TWIN LEFT'] },
    ancla: { trigger: 'half', label: ['EL ANCLA DESPIERTA', 'THE ANCHOR WAKES'] },
    puas: { trigger: 'half', label: ['LAS PÚAS MUERDEN MÁS', 'THE SPIKES BITE HARDER'] },
    espejo: { trigger: 'half', label: ['EL ESPEJO ACELERA', 'THE MIRROR SPEEDS UP'] },
  };
  const NYXTOP_BY_ID = {};
  for (const t of NYX_TOPS) NYXTOP_BY_ID[t.id] = t;

  /* ------------------------------------------------------------------
     NYX TE LEE — seis contadores deterministas que miran CÓMO ganas.
     Si dependes demasiado de algo, viene preparada al duelo siguiente.
     ------------------------------------------------------------------ */
  const NYX_COUNTERS = [
    { habit: 'crit', id: 'forro', n: ['Forro', 'Padding'], c: '#f87171', mod: { critHalf: true },
      label: ['los críticos', 'crits'],
      d: ['Tus críticos multiplican la mitad.', 'Your crits multiply by half as much.'],
      say: ['Mucho critiquito, ¿no? Hoy vengo forrada.', 'Lots of little crits, huh? I came padded today.'] },
    { habit: 'racha', id: 'escurridiza', n: ['Escurridiza', 'Slippery'], c: '#7bdff2', mod: { comboHalf: true },
      label: ['las rachas', 'streaks'],
      d: ['Tu racha se corta antes y suma la mitad.', 'Your streak breaks sooner and adds half as much.'],
      say: ['Te gusta pegarme seguido. Pues hoy no me pillas dos veces.', "You like hitting me in a row. Today you won't catch me twice."] },
    { habit: 'roce', id: 'aceitada', n: ['Aceitada', 'Greased'], c: '#fcd34d', mod: { roceHalf: true },
      label: ['el roce', 'grinding'],
      d: ['Tu roce hace la mitad de daño.', 'Your grinding deals half damage.'],
      say: ['Deja de restregarte. Me he dado aceite.', "Stop rubbing up on me. I've greased up."] },
    { habit: 'muro', id: 'acolchado', n: ['Muro acolchado', 'Padded wall'], c: '#818cf8', mod: { muroHalf: true },
      label: ['el muro', 'the wall'],
      d: ['Los golpes contra el muro y las salidas hacen la mitad.', 'Wall slams and knock-outs deal half.'],
      say: ['Me tienes harta de comerme la pared. He puesto colchones.', "I'm sick of eating wall. I brought mattresses."] },
    { habit: 'recup', id: 'sequia', n: ['Sequía', 'Drought'], c: '#fb923c', mod: { recupHalf: true },
      label: ['recuperar giro', 'restoring Spin'],
      d: ['Recuperas la mitad de giro.', 'You restore half as much Spin.'],
      say: ['Tú no te gastas nunca, ¿eh? Hoy te seco.', 'You never run down, huh? Today I dry you out.'] },
    { habit: 'oro', id: 'peaje', n: ['Peaje', 'Toll'], c: '#fbbf24', mod: { peaje: true },
      label: ['el oro guardado', 'hoarded gold'],
      d: ['Este duelo no cobras ahorro, y su peonza trae un 8 % más de giro.', "No savings payout this duel, and her top has 8% more Spin."],
      say: ['Ahorrando, qué mono. El peaje lo cobro yo.', "Saving up, how cute. I'm collecting the toll."] },
  ];
  const NYX_BY_HABIT = {};
  for (const c of NYX_COUNTERS) NYX_BY_HABIT[c.habit] = c;

  // Resentimiento (0-100, persiste entre runs): te lee antes y sus jefes
  // traen más giro; a cambio, aguantarle una contramedida paga mejor.
  const NYX_TIERS = [
    { n: 0, min: 0, name: ['Ni te conoce', "Doesn't know you"], umbral: 0.62, pago: 0, jefe: 1.00, c: '#8ba0c2' },
    { n: 1, min: 20, name: ['Le caes mal', 'Dislikes you'], umbral: 0.56, pago: 1, jefe: 1.04, c: '#7bdff2' },
    { n: 2, min: 45, name: ['Te tiene fichado', 'Has your number'], umbral: 0.50, pago: 2, jefe: 1.08, c: '#c084fc' },
    { n: 3, min: 70, name: ['Está picada', 'Is riled up'], umbral: 0.44, pago: 3, jefe: 1.12, c: '#f472b6' },
    { n: 4, min: 90, name: ['Va a por ti', 'Is out for you'], umbral: 0.38, pago: 4, jefe: 1.18, c: '#f87171' },
  ];
  function nyxTier(heat) {
    const h = clamp(heat || 0, 0, 100);
    let t = NYX_TIERS[0];
    for (const x of NYX_TIERS) if (h >= x.min) t = x;
    return t;
  }
  const NYX_HEAT = { aguante: 6, jefe: 8, victoria: 15, derrota: -4 };

  function nyxRead(run) {
    const h = run.hab;
    if (!h || h.n < 2 || run.stage < 2) return null;
    const TH = nyxTier(run.heat).umbral;
    const rows = ['crit', 'racha', 'roce', 'muro', 'recup', 'oro']
      .map((k) => [k, h[k] / h.n]).sort((a, b) => b[1] - a[1]);
    if (rows[0][1] < TH) return null;
    const best = NYX_BY_HABIT[rows[0][0]];
    if (!best || best.habit === run.nyxLast) return null;
    return { habit: best.habit, share: rows[0][1], def: best };
  }

  const NYX_SAY = {
    intro: [
      ['¿Otra vez tú? Venga, lanza.', 'You again? Go on, launch.'],
      ['A ver cuánto te dura el giro hoy.', "Let's see how long your spin lasts today."],
      ['No toques nada. Total, no sabes.', "Don't touch anything. You wouldn't know how."],
      ['Bonita peonza. Qué pena.', 'Nice top. Shame.'],
      ['Mi barrio, mis reglas, mi estadio.', 'My turf, my rules, my stadium.'],
      ['Hoy vengo con prisa, así que cae rápido.', "I'm in a hurry today, so go down quick."],
    ],
    boss: [
      ['Esta no es la de diario. Esta muerde.', "This isn't my everyday one. This one bites."],
      ['Se acabó el calentamiento, guapo.', 'Warm-up is over, sweetheart.'],
      ['A esta le tengo cariño. No me la rayes.', "I'm fond of this one. Don't scratch it."],
    ],
    lose: [
      ['Vale. Esa te la apunto.', "Fine. I'm writing that one down."],
      ['Suerte. Ha sido suerte.', 'Luck. That was luck.'],
      ['Ni se te ocurra sonreír.', "Don't you dare smile."],
      ['Me has pillado fría.', 'You caught me cold.'],
    ],
    win: [
      ['A casa. Y llévate esa chatarra.', 'Go home. And take that scrap with you.'],
      ['¿Eso era todo? Qué pereza.', 'Was that it? What a bore.'],
      ['Vuelve cuando gire de verdad.', 'Come back when it actually spins.'],
      ['Te lo dije. Mi estadio.', 'Told you. My stadium.'],
    ],
    angry: [
      ['Ya está. Ahora sí que me has cabreado.', "That's it. Now you've really pissed me off."],
    ],
    final: [
      ['Has llegado hasta mí. No te acostumbres.', "You made it to me. Don't get used to it."],
    ],
    beaten: [
      ['…Vale. Hoy el barrio es tuyo. Mañana ya veremos.', "…Fine. Today the turf is yours. Tomorrow we'll see."],
    ],
  };

  /* ------------------------------------------------------------------
     LOGROS — los ids son estables: son los que usará Steam
     ------------------------------------------------------------------ */
  const ACHIEVEMENTS = [
    { id: 'ACH_FIRST_WIN', n: ['Primer giro', 'First spin'], d: ['Gana un duelo.', 'Win a duel.'] },
    { id: 'ACH_FIRST_BOSS', n: ['Se acabó el calentamiento', 'Warm-up is over'], d: ['Vence a un jefe.', 'Beat a boss.'] },
    { id: 'ACH_RUN_WIN', n: ['El barrio es tuyo', 'The turf is yours'], d: ['Vence a La Negra.', 'Beat The Black One.'] },
    { id: 'ACH_HIT_10K', n: ['Eso ha dolido', 'That hurt'], d: ['Haz 10.000 de daño en un solo golpe.', 'Deal 10,000 damage in a single hit.'] },
    { id: 'ACH_HIT_1M', n: ['Cifra que estalla', 'Number go boom'], d: ['Haz 1.000.000 de daño en un solo golpe.', 'Deal 1,000,000 damage in a single hit.'] },
    { id: 'ACH_STREAK_15', n: ['No la sueltes', "Don't let go"], d: ['Encadena una racha de 15.', 'Chain a streak of 15.'] },
    { id: 'ACH_CLUTCH', n: ['Por los pelos', 'By a hair'], d: ['Gana un duelo con menos del 5 % de giro.', 'Win a duel with under 5% Spin left.'] },
    { id: 'ACH_OUT', n: ['A la calle', 'Out on the street'], d: ['Saca a Nyx del estadio.', 'Knock Nyx out of the stadium.'] },
    { id: 'ACH_PERFECT_10', n: ['Muñeca fina', 'Smooth wrist'], d: ['Haz 10 lanzamientos perfectos.', 'Land 10 perfect launches.'] },
    { id: 'ACH_COUNTER_5', n: ['Ni preparada', 'Not even prepared'], d: ['Gana 5 duelos en los que Nyx te contrarrestaba.', 'Win 5 duels in which Nyx countered you.'] },
    { id: 'ACH_HEAT_MAX', n: ['Va a por ti', 'Out for you'], d: ['Lleva el resentimiento de Nyx al máximo.', "Push Nyx's resentment to the max."] },
    { id: 'ACH_FLAWLESS', n: ['Sin despeinarse', 'Not a scratch'], d: ['Gana un duelo de jefe con más del 70 % de giro.', 'Win a boss duel with over 70% Spin left.'] },
    { id: 'ACH_ALL_KITS', n: ['Colección completa', 'Full collection'], d: ['Gana una run con cada peonza de salida.', 'Win a run with every starting top.'] },
  ];
  const ACH_BY_ID = {};
  for (const a of ACHIEVEMENTS) ACH_BY_ID[a.id] = a;

  /* ------------------------------------------------------------------
     ESTADÍSTICAS DE LA PEONZA
     ------------------------------------------------------------------ */
  function buildStats(run) {
    const S = {
      giroMax: CFG.giroBase, giroK: 1, fuerzaK: 1, fuerza: 4, multi: 1, xmulti: 1, masa: 1, radio: 24,
      agarre: 1, orbita: 1, busca: 0.25, rebote: 0.85, crit: 0.05, critMult: 2,
      decay: CFG.decay, racha: 0.06, muro: 1, roce: 0, armor: 1, espinas: 0, minis: 0,
      out: 1, zig: 0,
    };
    for (const slot of SLOTS) {
      const def = PIECE_BY_ID[run.pieces[slot]];
      if (def && def.st) def.st(S, run.lv[slot], run);
    }
    for (const it of run.stickers) {
      const def = STICKER_BY_ID[it.id];
      if (def && def.st) def.st(S, run, it);
    }
    for (const id of run.boons) { const def = BOON_BY_ID[id]; if (def && def.st) def.st(S, run); }
    S.fuerza *= S.fuerzaK;
    S.giroMax = Math.max(20, Math.round(S.giroMax * S.giroK));
    S.crit = clamp(S.crit, 0, 1);
    S.masa = Math.max(0.4, S.masa);
    return S;
  }
  // golpe «de ficha»: lo que enseña la interfaz como FUERZA × MULTI
  function power(S) { return S.fuerza * S.multi * S.xmulti; }

  function collectHooks(run) {
    const hooks = [];
    for (const slot of SLOTS) {
      const def = PIECE_BY_ID[run.pieces[slot]];
      if (def) hooks.push({ def, level: run.lv[slot], item: null });
    }
    for (const item of run.stickers) {
      const def = STICKER_BY_ID[item.id];
      if (def) hooks.push({ def, level: 1, item });
    }
    return hooks;
  }

  function descOf(def, lvl, lang) {
    const li = lang === 'en' ? 1 : 0;
    let s = def.d[li];
    if (def.a) s = s.replace('{a}', String(def.a(lvl || 1)));
    if (def.b) s = s.replace('{b}', String(def.b(lvl || 1)));
    if (li === 0) s = s.replace(/(\d)\.(\d)/g, '$1,$2');
    return s;
  }

  /* ------------------------------------------------------------------
     CONTRATOS DE NYX · objetivos opcionales con recompensa en oro.
     La selección se guarda en la run y sólo paga si se gana el duelo.
     ------------------------------------------------------------------ */
  const CONTRACTS = [
    { id: 'perfect', reward: 5, title: ['Lanzamiento perfecto', 'Perfect launch'], desc: ['Acierta la zona dorada al lanzar.', 'Hit the gold zone on launch.'] },
    { id: 'swift', reward: 6, title: ['Victoria relámpago', 'Swift victory'], desc: ['Gana este duelo en 18 segundos o menos.', 'Win this duel in 18 seconds or less.'] },
    { id: 'reserve', reward: 8, title: ['Con giro de sobra', 'Spin to spare'], desc: ['Gana conservando al menos el 40 % de tu giro.', 'Win with at least 40% of your Spin left.'] },
    { id: 'streak', reward: 7, title: ['Sin perder el ritmo', 'Keep the chain'], desc: ['Gana con una racha máxima de 8 golpes.', 'Win with a best streak of 8 hits.'] },
    { id: 'wall', reward: 7, title: ['Contra las cuerdas', 'Wall banger'], desc: ['Gana tras hacer daño de muro a Nyx.', 'Win after dealing wall-slam damage to Nyx.'] },
    { id: 'counter', reward: 9, title: ['Aguanta su lectura', 'Take her counter'], desc: ['Gana aunque Nyx venga preparada contra ti.', 'Win even though Nyx came prepared for you.'] },
  ];
  function contractOffers(run) {
    const growth = Math.floor((run && run.stage || 0) / 3);
    // First offer set teaches the three cleanest objectives. Later sets rotate
    // deterministically from a run-local seed, without consuming combat RNG.
    let picked;
    if (!run || run.stage === 0) picked = ['perfect', 'swift', 'reserve'];
    else {
      const pool = CONTRACTS.filter((c) => c.id !== 'counter' || !!(run.next && run.next.counter));
      const start = ((run.contractSeed || run.seed || 0) + run.stage * 3) % pool.length;
      picked = [0, 1, 2].map((i) => pool[(start + i) % pool.length].id);
    }
    return picked.map((id) => {
      const c = CONTRACTS.find((x) => x.id === id);
      return Object.assign({}, c, { reward: c.reward + growth });
    });
  }
  const LEDGER_KINDS = new Set(['start', 'opening', 'duelo', 'sobrante', 'aurora', 'ahorro', 'aguante', 'contrato', 'cartera', 'hucha', 'apuesta', 'reroll', 'sticker', 'piece', 'venta', 'upgrade', 'slot', 'ascension']);
  function ensureLedger(run, openingBalance) {
    if (!run.ledger || typeof run.ledger !== 'object') {
      const opening = Math.max(0, Number.isFinite(openingBalance) ? openingBalance : (Number.isFinite(run.gold) ? run.gold : 0));
      run.ledger = { in: opening, out: 0, entries: opening ? [[run.stage || 0, 'opening', opening, opening]] : [] };
    }
    return run.ledger;
  }
  function recordGold(run, kind, amount, stage) {
    if (!run || !Number.isFinite(amount) || !amount) return;
    const ledger = ensureLedger(run, run.gold - amount);
    if (amount > 0) ledger.in += amount; else ledger.out -= amount;
    ledger.entries.push([Number.isInteger(stage) ? stage : (run.stage || 0), kind, amount, run.gold]);
    if (ledger.entries.length > 32) ledger.entries.shift();
  }
  function resolveContract(run, duel, won) {
    const active = run && run.contract;
    if (run) run.contract = null;
    if (!active) return null;
    const left = duel && duel.P && duel.P.giroMax > 0 ? duel.P.giro / duel.P.giroMax : 0;
    const done = !!won && (
      (active.id === 'perfect' && !!duel.perfect) ||
      (active.id === 'swift' && duel.t <= 18) ||
      (active.id === 'reserve' && left >= 0.4) ||
      (active.id === 'streak' && duel.bestRacha >= 8) ||
      (active.id === 'wall' && !!(duel.src && duel.src.muro > 0)) ||
      (active.id === 'counter' && !!duel.counter)
    );
    const reward = done ? Math.max(0, active.reward | 0) : 0;
    if (reward) { run.gold += reward; recordGold(run, 'contrato', reward, Number.isInteger(active.stage) ? active.stage : run.stage); }
    return { id: active.id, success: done, reward };
  }

  /* ------------------------------------------------------------------
     RUN
     ------------------------------------------------------------------ */
  function createRun(opts) {
    opts = opts || {};
    if (opts.seed !== undefined && opts.seed !== null) setSeed(opts.seed); else setSeed(null);
    const kit = KIT_BY_ID[opts.kit] || KITS[0];
    const runSeed = getSeed();
    const run = {
      v: CFG.version, seed: runSeed, contractSeed: runSeed === null ? (Math.random() * 0x100000000) >>> 0 : runSeed, mode: opts.mode || 'torneo', kit: kit.id,
      ascension: opts.mode === 'ascension' && opts.ascension ? { level: opts.ascension.level, rules: Object.assign({}, opts.ascension.rules) } : null,
      stage: 0, gold: CFG.startGold, slots: CFG.slots,
      ledger: { in: CFG.startGold, out: 0, entries: [[0, 'start', CFG.startGold, CFG.startGold]] },
      pieces: Object.assign({}, kit.pieces), lv: { punta: 1, anillo: 1, peso: 1, nucleo: 1 },
      stickers: [], boons: [], loot: null, shop: null, next: null,
      hab: { n: 0, crit: 0, racha: 0, roce: 0, muro: 0, recup: 0, oro: 0 },
      nyxLast: null, heat: clamp(opts.heat || 0, 0, 100), heat0: clamp(opts.heat || 0, 0, 100),
      bosses: 0, wins: 0, counterWins: 0, perfects: 0, bestHit: 0, bestRacha: 0, dealt: 0,
      bossOrder: shuffle(BOSSES.map((b) => b.id)),
      over: false, won: false, achv: [], contract: null,
    };
    reseed(run, 'next');
    run.next = rollDuel(run);
    return run;
  }

  // Rechaza runs corruptas antes de restaurarlas; nunca muta ni intenta repararlas.
  function isValidRunState(run) {
    if (!run || typeof run !== 'object' || Array.isArray(run) || run.over || !Number.isInteger(run.stage) || run.stage < 0) return false;
    const bonusSlots = Array.isArray(run.boons) ? run.boons.filter((id) => id === 'contrapeso').length : 0;
    if (!KIT_BY_ID[run.kit] || !Number.isFinite(run.gold) || run.gold < 0 || !Number.isInteger(run.slots) || run.slots < 0 || run.slots > CFG.slotMax + bonusSlots) return false;
    if (run.mode === 'ascension') {
      const a = run.ascension;
      if (!a || !Number.isInteger(a.level) || a.level < 1 || !a.rules || typeof a.rules !== 'object' || Array.isArray(a.rules)) return false;
      const counts = ASCENSION_RULES.map((k) => a.rules[k]);
      if (Object.keys(a.rules).some((k) => !ASCENSION_RULES.includes(k)) || counts.some((n) => !Number.isInteger(n) || n < 0 || n > a.level) || counts.reduce((sum, n) => sum + n, 0) !== a.level) return false;
    } else if (run.ascension !== null && run.ascension !== undefined) return false;
    if (run.ledger !== undefined) {
      const L = run.ledger;
      if (!L || !Number.isFinite(L.in) || L.in < 0 || !Number.isFinite(L.out) || L.out < 0 || !Array.isArray(L.entries) || L.entries.length > 32 ||
        !L.entries.every((e) => Array.isArray(e) && e.length === 4 && Number.isInteger(e[0]) && e[0] >= 0 && LEDGER_KINDS.has(e[1]) && Number.isFinite(e[2]) && e[2] !== 0 && Number.isFinite(e[3]) && e[3] >= 0)) return false;
    }
    if (!run.pieces || !SLOTS.every((slot) => PIECE_BY_ID[run.pieces[slot]] && PIECE_BY_ID[run.pieces[slot]].slot === slot)) return false;
    if (!run.lv || !SLOTS.every((slot) => Number.isInteger(run.lv[slot]) && run.lv[slot] >= 1 && run.lv[slot] <= CFG.lvlMax)) return false;
    if (!Array.isArray(run.stickers) || run.stickers.length > run.slots || !run.stickers.every((it) => it && STICKER_BY_ID[it.id] && Number.isFinite(it.n || 0))) return false;
    if (!Array.isArray(run.boons) || !run.boons.every((id) => !!BOON_BY_ID[id])) return false;
    if (!Array.isArray(run.bossOrder) || !run.bossOrder.length || !run.bossOrder.every((id) => !!BOSS_BY_ID[id])) return false;
    if (!run.next || !(BOSS_BY_ID[run.next.top] || NYXTOP_BY_ID[run.next.top]) || !ARENA_BY_ID[run.next.arena] || !WEATHER_BY_ID[run.next.wx] || !Number.isFinite(run.next.goal) || run.next.goal <= 0) return false;
    if (!run.hab || !['n', 'crit', 'racha', 'roce', 'muro', 'recup', 'oro'].every((key) => Number.isFinite(run.hab[key]))) return false;
    if (run.loot !== null && (!Array.isArray(run.loot) || !run.loot.length || !run.loot.every((id) => !!BOON_BY_ID[id]))) return false;
    if (run.shop !== null) {
      const shop = run.shop;
      if (!shop || !Array.isArray(shop.stickers) || !Array.isArray(shop.pieces) || !Number.isInteger(shop.rerolls) || shop.rerolls < 0) return false;
      if (!shop.stickers.every((o) => o && STICKER_BY_ID[o.id] && Number.isFinite(o.price) && o.price >= 0 && typeof o.sold === 'boolean')) return false;
      if (!shop.pieces.every((o) => o && PIECE_BY_ID[o.id] && PIECE_BY_ID[o.id].slot === o.slot && Number.isFinite(o.price) && o.price >= 0 && typeof o.sold === 'boolean')) return false;
    }
    return true;
  }
  function isResumableSave(save) {
    if (!save || save.v !== 1 || !['pre', 'shop'].includes(save.phase) || !isValidRunState(save.run)) return false;
    if (!save.rng || !(save.rng.seed === null || (Number.isInteger(save.rng.seed) && save.rng.seed >= 0 && save.rng.seed <= 0xFFFFFFFF)) || !Number.isInteger(save.rng.state)) return false;
    if (save.phase === 'shop' && !save.run.shop) return false;
    return true;
  }

  function goalFor(stage) {
    const barrio = Math.floor(stage / CFG.duelsPer);
    const idx = stage % CFG.duelsPer;
    const T = CFG.goalTable, base = barrio < T.length ? T[barrio] : T[T.length - 1] * Math.pow(1.8, barrio - T.length + 1);
    return base * CFG.duelMult[idx] * CFG.goalScale;
  }

  // Sortea el duelo que viene (se guarda en run.next para poder enseñarlo antes)
  function rollDuel(run) {
    const stage = run.stage;
    const barrio = Math.floor(stage / CFG.duelsPer) + 1;
    const idx = stage % CFG.duelsPer;
    const boss = idx === CFG.duelsPer - 1;
    const final = stage === TOTAL - 1 || (run.endless && idx === CFG.duelsPer - 1 && barrio % 3 === 0);
    const tier = nyxTier(run.heat);
    let top;
    if (final) top = FINAL;
    else if (boss) top = BOSS_BY_ID[run.bossOrder[(barrio - 1) % run.bossOrder.length]];
    else top = stage === 0 ? NYX_TOPS[0] : pick(NYX_TOPS);
    // estadio: el primer duelo siempre en el Cuenco; los huecos, a partir del barrio 2
    let arena;
    if (stage === 0) arena = ARENAS[0];
    else {
      const pool = ARENAS.filter((a) => barrio >= 2 || a.gaps.length === 0);
      arena = pick(pool);
    }
    // clima: los extremos sólo salen en duelos de jefe
    let wx = WEATHERS[0];
    if (stage > 0) {
      if (boss && rnd01() < 0.5) wx = pick(WEATHERS.filter((w) => w.ext));
      else if (rnd01() < 0.55) wx = pick(WEATHERS.filter((w) => !w.ext && w.id !== 'despejado'));
    }
    const read = nyxRead(run);
    let goal = goalFor(stage) * (top.gK || 1);
    if (boss) goal *= tier.jefe;
    if (read && read.def.mod.peaje) goal *= 1.08;
    if (run.ascension && run.ascension.rules.goal) goal *= 1 + 0.04 * run.ascension.rules.goal;
    goal = Math.round(goal);
    return {
      stage, barrio, idx, boss, final, top: top.id, arena: arena.id, wx: wx.id,
      goal, counter: read ? read.habit : null, share: read ? read.share : 0,
      windA: rnd(0, TAU),
    };
  }

  /* ------------------------------------------------------------------
     DUELO
     ------------------------------------------------------------------ */
  function mkBody(team, main, o) {
    return {
      team, main, x: 0, y: 0, vx: 0, vy: 0,
      giro: o.giro, giroMax: o.giro, R: o.R, m: o.m,
      agarre: o.agarre, orbita: o.orbita, busca: o.busca, rebote: o.rebote, decay: o.decay,
      fuerza: o.fuerza || 0, pow: o.pow === undefined ? 1 : o.pow, zig: o.zig || 0,
      alive: true, lastHitT: -9, slamT: -9, outT: -9, burstT: o.zig || 0, ang: 0, hitT: -9,
      color: o.color || null,
    };
  }

  function startDuel(run) {
    const info = run.next;
    const arena = ARENA_BY_ID[info.arena];
    const wx = WEATHER_BY_ID[info.wx];
    const top = BOSS_BY_ID[info.top] || NYXTOP_BY_ID[info.top];
    const counter = info.counter ? NYX_BY_HABIT[info.counter] : null;
    const rule = Object.assign({}, top.rule || {});
    // Rencor: sube ANTES de calcular las estadísticas de este duelo
    if (counter) for (const it of run.stickers) if (it.id === 'rencor') it.n = (it.n || 0) + 0.4;
    reseed(run, 'duel');               // con semilla: mismo lanzamiento → mismo duelo exacto
    const S = buildStats(run);
    const d = {
      run, info, arena, wx, top, rule, S, hooks: null,
      mods: counter ? Object.assign({}, counter.mod) : {},
      counter: counter ? counter.habit : null,
      t: 0, acc: 0, phase: 'aim', over: false, win: false, cause: null,
      bossPhase: 1, bossPhaseAt: null, phaseEnabled: true,
      bodies: [], P: null, N: null,
      racha: 0, bestRacha: 0, lastHit: -9, hits: 0, dMulti: 0,
      dealt: 0, taken: 0, healed: 0, bestHit: 0, bestClash: 0, bestClashDetail: null, outs: 0, perfect: false,
      src: { base: 0, crit: 0, racha: 0, roce: 0, muro: 0, espinas: 0, clima: 0 },
      roceAcc: 0, roceT: 0, acidT: 0, flipT: 0, harvest: 0, wxT: wx.bolt || wx.hail || 0, windA: info.windA,
      pairCd: {}, ev: [], angry: false, goal: info.goal, startGold: run.gold,
    };
    d.hooks = collectHooks(run);
    for (let i = 0; i < d.hooks.length; i++) { const h = d.hooks[i], fn = h.def.start; if (fn) fn(d, h.level, h.item); }
    const stageK = CFG.nyxF0 + CFG.nyxF1 * info.stage;
    const decayP = S.decay * (wx.decay || 1) * (wx.decayP || 1) * (rule.decay || 1);
    d.P = mkBody(0, true, {
      giro: S.giroMax, R: S.radio, m: S.masa, agarre: S.agarre, orbita: S.orbita, busca: S.busca,
      rebote: S.rebote + (wx.rebote || 0), decay: decayP, zig: S.zig,
    });
    d.bodies.push(d.P);
    for (let i = 0; i < S.minis; i++) {
      const m = mkBody(0, false, {
        giro: S.giroMax * 0.45, R: 15, m: S.masa * 0.5, agarre: S.agarre, orbita: S.orbita * 1.3,
        busca: S.busca + 0.3, rebote: S.rebote, decay: decayP * 1.1, pow: 0.35,
      });
      d.bodies.push(m);
    }
    const nyxBody = (giro, k) => mkBody(1, true, {
      giro, R: (top.R || 26) * (k || 1), m: (top.masa || 1) * (1 + 0.03 * info.stage) * (k || 1),
      agarre: top.agarre || 1, orbita: top.orbita || 1, busca: top.busca === undefined ? 0.3 : top.busca,
      rebote: 0.85 + (wx.rebote || 0), decay: CFG.nyxDecay * (wx.decay || 1),
      fuerza: stageK * (top.fK || 1), color: top.c,
    });
    if (rule.twins) {
      d.bodies.push(nyxBody(info.goal / 2, 0.85));
      d.bodies.push(nyxBody(info.goal / 2, 0.85));
    } else d.bodies.push(nyxBody(info.goal, 1));
    d.N = d.bodies.find((b) => b.team === 1);
    const asc = run.ascension && run.ascension.rules;
    if (asc && asc.force) for (const b of d.bodies) if (b.team === 1) b.fuerza *= 1 + 0.04 * asc.force;
    if (asc && asc.spin) {
      const k = Math.max(0.4, 1 - 0.04 * asc.spin);
      for (const b of d.bodies) if (b.team === 0) { b.giro *= k; b.giroMax *= k; }
    }
    // colocación provisional (antes del lanzamiento): Nyx ya espera en su lado
    placeNyx(d, Math.PI * 0.5);
    return d;
  }

  function placeNyx(d, baseA) {
    const A = d.arena;
    let i = 0;
    for (const b of d.bodies) {
      if (b.team !== 1) continue;
      const a = baseA + i * 0.7;
      const r = A.R * 0.55;
      b.x = Math.cos(a) * r; b.y = Math.sin(a) * r;
      b.vx = 0; b.vy = 0;
      i++;
    }
  }

  // ángulo: desde qué punto del borde lanzas. potencia: 0..1 (zona perfecta en CFG.perfect)
  function launch(d, angle, power01) {
    if (d.phase !== 'aim') return false;
    const A = d.arena, P = d.P;
    const p = clamp(power01, 0, 1);
    const perfect = p >= CFG.perfect[0] && p <= CFG.perfect[1];
    d.perfect = perfect;
    if (perfect) { P.giroMax = Math.round(P.giroMax * (1 + CFG.perfectBonus)); P.giro = P.giroMax; d.run.perfects++; }
    const rim = A.R - P.R - 8;
    const ux = Math.cos(angle), uy = Math.sin(angle);
    const sp = 240 + 300 * p;
    let k = 0;
    for (const b of d.bodies) {
      if (b.team !== 0) continue;
      const a = angle + k * 0.45;
      b.x = Math.cos(a) * rim; b.y = Math.sin(a) * rim;
      b.vx = -Math.cos(a) * sp - Math.sin(a) * 170;
      b.vy = -Math.sin(a) * sp + Math.cos(a) * 170;
      k++;
    }
    // Nyx lanza desde el lado contrario
    const na = angle + Math.PI + rnd(-0.5, 0.5);
    let i = 0;
    for (const b of d.bodies) {
      if (b.team !== 1) continue;
      const a = na + i * 0.6;
      const r = A.R - b.R - 8;
      b.x = Math.cos(a) * r; b.y = Math.sin(a) * r;
      b.vx = -Math.cos(a) * 420 + Math.sin(a) * 170;
      b.vy = -Math.sin(a) * 420 - Math.cos(a) * 170;
      i++;
    }
    d.phase = 'spin';
    d.ev.push({ t: 'launch', perfect, x: ux * rim, y: uy * rim });
    return true;
  }

  function heal(d, amount) {
    const P = d.P;
    const a = amount * (d.mods.recupHalf ? 0.5 : 1);
    const before = P.giro;
    P.giro = Math.min(P.giroMax, P.giro + a);
    d.healed += P.giro - before;
  }

  function hurtNyx(d, nb, dmg, kind, x, y, extra) {
    if (!(dmg > 0) || !nb.alive) return 0;
    nb.giro -= dmg;
    nb.hitT = d.t;
    d.dealt += dmg;
    d.src[kind] = (d.src[kind] || 0) + dmg;
    if (dmg > d.bestHit) d.bestHit = dmg;
    const e = Object.assign({ t: 'dmg', kind, dmg, x: x === undefined ? nb.x : x, y: y === undefined ? nb.y : y }, extra || {});
    d.ev.push(e);
    // La Negra se enfada a media vida
    if (d.rule.final && !d.angry && nb.giro > 0 && nb.giro <= nb.giroMax * 0.5) {
      d.angry = true;
      nb.fuerza *= 1.4; nb.busca += 0.3;
      const m = mkBody(1, true, {
        giro: d.goal * 0.12, R: 18, m: nb.m * 0.6, agarre: 0.9, orbita: 1.5, busca: 0.5,
        rebote: nb.rebote, decay: CFG.nyxDecay, fuerza: nb.fuerza * 0.6, color: '#fb7185',
      });
      m.x = nb.x * 0.5; m.y = nb.y * 0.5; m.vx = -nb.vy; m.vy = nb.vx;
      d.bodies.push(m);
      d.ev.push({ t: 'angry', x: nb.x, y: nb.y });
    }
    return dmg;
  }

  function hurtPlayer(d, pb, dmg, nb, x, y) {
    if (!(dmg > 0)) return;
    if (!pb.main) { pb.giro -= dmg; return; }
    const e = { dmg: dmg * d.S.armor };
    const hooks = d.hooks;
    for (let i = 0; i < hooks.length; i++) { const h = hooks[i], fn = h.def.hurt; if (fn) fn(e, d, h.level, h.item); }
    pb.giro -= e.dmg;
    pb.hitT = d.t;
    d.taken += e.dmg;
    d.ev.push({ t: 'hurt', dmg: e.dmg, x: x === undefined ? pb.x : x, y: y === undefined ? pb.y : y });
    if (d.S.espinas > 0 && nb && nb.alive) {
      hurtNyx(d, nb, d.S.espinas * curPower(d), 'espinas', nb.x, nb.y);
    }
  }

  function triggerBossPhase(d) {
    if (!d.phaseEnabled || !d.info.boss || d.info.final || d.bossPhase !== 1) return;
    const enemies = d.bodies.filter((b) => b.team === 1 && b.alive);
    if (!enemies.length) return;
    const def = BOSS_PHASES[d.info.top];
    if (!def) return;
    const remaining = enemies.reduce((sum, b) => sum + Math.max(0, b.giro), 0);
    const ready = def.trigger === 'one-left' ? enemies.length === 1 : remaining > 0 && remaining <= d.goal * 0.5;
    if (!ready) return;
    d.bossPhase = 2;
    d.bossPhaseAt = d.t;
    switch (d.info.top) {
      case 'coraza': d.rule.weakHalf = false; for (const b of enemies) b.busca += 0.2; break;
      case 'sedienta': d.P.decay *= 1.18; break;
      case 'gemelas': for (const b of enemies) { b.fuerza *= 1.18; b.busca += 0.25; } break;
      case 'ancla': for (const b of enemies) { b.fuerza *= 1.12; b.busca += 0.35; b.agarre *= 0.9; } break;
      case 'puas': d.rule.recoil = 0.014; break;
      case 'espejo': for (const b of enemies) { b.fuerza *= 1.12; b.busca += 0.2; } break;
    }
    d.ev.push({ t: 'bossPhase', id: d.info.top });
  }

  const curPower = (d) => d.S.fuerza * (d.S.multi + d.dMulti) * d.S.xmulti;

  function playerHit(d, pb, nb, impact, share, cx, cy) {
    const S = d.S;
    const win = CFG.comboWindow * (d.mods.comboHalf ? 0.5 : 1);
    d.racha = (d.t - d.lastHit <= win) ? d.racha + 1 : 1;
    d.lastHit = d.t;
    d.hits++;
    if (d.racha > d.bestRacha) d.bestRacha = d.racha;
    const comboAdd = S.racha * (d.racha - 1) * (d.mods.comboHalf ? 0.5 : 1);
    const h = {
      fuerza: S.fuerza, multi: S.multi + d.dMulti + comboAdd, x: S.xmulti, crit: false,
      impact, share, speed: Math.hypot(pb.vx, pb.vy), n: d.hits, mini: !pb.main, tag: null,
    };
    let critK = 1;
    if (!d.wx.noCrit && rnd01() < S.crit) {
      h.crit = true;
      critK = S.critMult;
      if (d.mods.critHalf) critK = 1 + (critK - 1) * 0.5;
      if (d.rule.noCrit) critK = 1;
      h.x *= critK;
    }
    const hooks = d.hooks;
    for (let i = 0; i < hooks.length; i++) { const q = hooks[i], fn = q.def.hit; if (fn) fn(h, d, q.level, q.item); }
    if (d.rule.weakHalf && impact < 1) h.x *= 0.5;
    const contact = 0.6 + 0.8 * share;
    const weather = (d.wx.amp || 1) * (d.wx.ampP || 1);
    const multi = h.multi * h.x;
    const dmg = h.fuerza * multi * impact * contact * pb.pow * weather;
    if (dmg > d.bestClash) {
      d.bestClash = dmg;
      d.bestClashDetail = { dmg, fuerza: h.fuerza, multi, impact, contact, body: pb.pow, weather };
    }
    if (d.wx.harvest && d.hits % d.wx.harvest === 0 && d.harvest < 4) { d.harvest++; d.ev.push({ t: 'coin', x: cx, y: cy }); }
    hurtNyx(d, nb, dmg, 'base', cx, cy, {
      crit: h.crit, racha: d.racha, impact, fuerza: h.fuerza, multi, tag: h.tag, hit: true,
    });
    // de dónde sale tu daño (lo que Nyx lee)
    d.src.base -= dmg;
    let rest = dmg;
    if (h.crit && critK > 1) { const c = dmg * (1 - 1 / critK); d.src.crit += c; rest -= c; }
    const r = rest * (comboAdd / h.multi); d.src.racha += r; rest -= r;
    d.src.base += rest;
    if (d.rule.recoil && pb.main) { pb.giro -= pb.giroMax * d.rule.recoil; d.taken += pb.giroMax * d.rule.recoil; }
  }

  function inGap(arena, ang) {
    for (const g of arena.gaps) {
      let dlt = Math.abs(((ang - g.a) % TAU + TAU + Math.PI) % TAU - Math.PI);
      if (dlt < g.w / 2) return true;
    }
    return false;
  }

  function nearestEnemy(d, b) {
    let best = null, bd = 1e18;
    for (const o of d.bodies) {
      if (!o.alive || o.team === b.team) continue;
      const dx = o.x - b.x, dy = o.y - b.y, q = dx * dx + dy * dy;
      if (q < bd) { bd = q; best = o; }
    }
    return best;
  }

  function physStep(d, dt) {
    const A = d.arena, W = d.wx, S = d.S;
    d.t += dt;
    const sudden = d.t > CFG.sudden ? CFG.suddenK : 1;
    // viento
    let wx = 0, wy = 0;
    if (W.wind) {
      if (W.spin) d.windA += W.spin * dt;
      if (W.flip) { d.flipT += dt; if (d.flipT >= W.flip) { d.flipT = 0; d.windA += Math.PI; d.ev.push({ t: 'gust' }); } }
      wx = Math.cos(d.windA) * W.wind; wy = Math.sin(d.windA) * W.wind;
    }
    const dragK = A.drag * (W.drag || 1);
    const kb = A.kb * (W.tide ? 1 + W.tide * Math.sin(d.t * 1.1) : 1);
    for (const b of d.bodies) {
      if (!b.alive) continue;
      const sf = clamp(b.giro / b.giroMax, 0, 1);
      const r = Math.hypot(b.x, b.y) || 1e-6, ux = b.x / r, uy = b.y / r;
      let ax = -kb * b.x + wx, ay = -kb * b.y + wy;
      const dir = b.team === 0 ? 1 : -1;
      // la órbita «respira»: las peonzas entran y salen del centro en roseta
      const orb = b.orbita * 300 * (0.35 + 0.65 * sf) * (0.6 + 0.4 * Math.sin(d.t * 1.3 + (b.team ? 2.1 : 0)));
      ax += -uy * dir * orb; ay += ux * dir * orb;
      const tg = nearestEnemy(d, b);
      if (tg) {
        const dx = tg.x - b.x, dy = tg.y - b.y, ds = Math.hypot(dx, dy) || 1;
        // «hambre»: cuanto más tiempo sin chocar, más se buscan (no hay duelos muertos)
        const hunger = Math.min(CFG.hungerMax, (d.t - Math.max(b.lastHitT, 0)) * CFG.hungerK);
        const sk = (b.busca + hunger) * 260;
        ax += dx / ds * sk; ay += dy / ds * sk;
        if (b.zig > 0) {
          b.burstT -= dt;
          if (b.burstT <= 0) { b.burstT = b.zig; b.vx = dx / ds * 520; b.vy = dy / ds * 520; d.ev.push({ t: 'dash', x: b.x, y: b.y }); }
        }
      }
      if (sf < 0.25) { const w = (0.25 - sf) * 1400; ax += (rnd01() - 0.5) * w; ay += (rnd01() - 0.5) * w; }
      b.vx += ax * dt; b.vy += ay * dt;
      const dr = Math.exp(-0.9 * b.agarre * dragK * dt);
      b.vx *= dr; b.vy *= dr;
      const sp = Math.hypot(b.vx, b.vy);
      if (sp > CFG.vMax) { b.vx *= CFG.vMax / sp; b.vy *= CFG.vMax / sp; }
      b.x += b.vx * dt; b.y += b.vy * dt;
      b.ang += dir * (6 + 34 * sf) * dt;
      b.giro -= b.giroMax * b.decay * sudden * dt;
      // muro y huecos
      const r2 = Math.hypot(b.x, b.y) || 1e-6, lim = A.R - b.R;
      if (r2 > lim) {
        const nx = b.x / r2, ny = b.y / r2, vn = b.vx * nx + b.vy * ny;
        const ang = Math.atan2(b.y, b.x);
        const canOut = A.gaps.length && inGap(A, ang) && vn > 110 && d.t - b.outT > 1 && !(b.team === 1 && d.rule.noOut);
        if (canOut) {
          b.outT = d.t; d.outs++;
          b.x = nx * (lim - 30); b.y = ny * (lim - 30);
          b.vx = -nx * 300; b.vy = -ny * 300;
          if (b.team === 1) {
            const k = CFG.outK * S.out * (d.mods.muroHalf ? 0.5 : 1);
            hurtNyx(d, b, curPower(d) * k, 'muro', nx * A.R, ny * A.R, { out: true });
            d.nyxOut = true;
          } else if (b.main) {
            const loss = b.giroMax * CFG.outSelf;
            b.giro -= loss; d.taken += loss;
            d.ev.push({ t: 'selfout', dmg: loss, x: nx * A.R, y: ny * A.R });
          } else b.giro -= b.giroMax * 0.3;
        } else {
          b.x = nx * lim; b.y = ny * lim;
          if (vn > 0) {
            const e = clamp(b.rebote, 0.3, 1.1);
            b.vx -= (1 + e) * vn * nx; b.vy -= (1 + e) * vn * ny;
            if (vn > 150 && d.t - b.lastHitT < 0.9 && d.t - b.slamT > 0.5) {
              b.slamT = d.t;
              const im = clamp(vn / CFG.vRef, 0.4, 2);
              if (b.team === 1) {
                const k = 0.6 * S.muro * (d.mods.muroHalf ? 0.5 : 1);
                hurtNyx(d, b, curPower(d) * k * im, 'muro', nx * A.R, ny * A.R, { wall: true });
              } else if (b.main) hurtPlayer(d, b, d.N.fuerza * 0.5 * im, null, nx * A.R, ny * A.R);
            } else if (vn > 120) d.ev.push({ t: 'wall', x: nx * A.R, y: ny * A.R, v: vn });
          }
        }
      }
    }
    // choques
    const B = d.bodies;
    for (let i = 0; i < B.length; i++) {
      const a = B[i]; if (!a.alive) continue;
      for (let j = i + 1; j < B.length; j++) {
        const b = B[j]; if (!b.alive) continue;
        const dx = b.x - a.x, dy = b.y - a.y, min = a.R + b.R;
        const q = dx * dx + dy * dy;
        if (q >= min * min) continue;
        const ds = Math.sqrt(q) || 1e-6, nx = dx / ds, ny = dy / ds;
        const ov = min - ds, tm = a.m + b.m;
        a.x -= nx * ov * (b.m / tm); a.y -= ny * ov * (b.m / tm);
        b.x += nx * ov * (a.m / tm); b.y += ny * ov * (a.m / tm);
        const van = a.vx * nx + a.vy * ny, vbn = b.vx * nx + b.vy * ny;
        const rvn = vbn - van;
        if (rvn >= 0) continue;
        const sfa = clamp(a.giro / a.giroMax, 0, 1), sfb = clamp(b.giro / b.giroMax, 0, 1);
        const e = clamp((a.rebote + b.rebote) / 2, 0.3, 1.1);
        const kick = 60 + 150 * (sfa + sfb) * 0.5;
        const jj = (-(1 + e) * rvn + kick) / (1 / a.m + 1 / b.m);
        a.vx -= jj / a.m * nx; a.vy -= jj / a.m * ny;
        b.vx += jj / b.m * nx; b.vy += jj / b.m * ny;
        if (a.team === b.team) continue;
        const key = i * 16 + j;
        if (d.t - (d.pairCd[key] || -9) < CFG.hitCd) continue;
        d.pairCd[key] = d.t;
        const impact = clamp((-rvn + kick * 0.4) / CFG.vRef, 0.3, 2.5);
        const pa = Math.max(van, 0), pb = Math.max(-vbn, 0);
        const shA = (pa + 20) / (pa + pb + 40);
        const cx = a.x + nx * a.R, cy = a.y + ny * a.R;
        const p = a.team === 0 ? a : b, n = a.team === 0 ? b : a;
        const shP = a.team === 0 ? shA : 1 - shA;
        p.lastHitT = d.t; n.lastHitT = d.t;
        if (W.miss && impact < W.miss) { d.ev.push({ t: 'miss', x: cx, y: cy }); continue; }
        d.ev.push({ t: 'clash', x: cx, y: cy, impact });
        playerHit(d, p, n, impact, shP, cx, cy);
        hurtPlayer(d, p, n.fuerza * impact * (0.6 + 0.8 * (1 - shP)) * (W.amp || 1), n, cx, cy);
      }
    }
    // roce
    if (S.roce > 0 && d.P.alive) {
      const tg = nearestEnemy(d, d.P);
      if (tg && Math.hypot(tg.x - d.P.x, tg.y - d.P.y) < d.P.R + tg.R + 18) {
        d.roceAcc += curPower(d) * S.roce * (d.mods.roceHalf ? 0.5 : 1) * dt;
      }
      d.roceT += dt;
      if (d.roceT >= 0.3) {
        d.roceT = 0;
        if (d.roceAcc > 0 && tg) { hurtNyx(d, tg, d.roceAcc, 'roce', (tg.x + d.P.x) / 2, (tg.y + d.P.y) / 2, { grind: true }); d.roceAcc = 0; }
      }
    }
    // pasivas por tiempo
    const hooks = d.hooks;
    for (let i = 0; i < hooks.length; i++) { const h = hooks[i], fn = h.def.tick; if (fn) fn(d, dt, h.level, h.item); }
    // clima activo
    if (W.bolt || W.hail) {
      d.wxT -= dt;
      if (d.wxT <= 0) {
        if (W.bolt) {
          d.wxT = W.bolt;
          for (let nb = 0; nb < (W.bolts || 1); nb++) {
            const px = rnd(-0.6, 0.6) * A.R, py = rnd(-0.6, 0.6) * A.R;
            let best = null, bd = 1e18;
            for (const b of B) { if (!b.alive) continue; const q = (b.x - px) * (b.x - px) + (b.y - py) * (b.y - py); if (q < bd) { bd = q; best = b; } }
            if (!best) continue;
            d.ev.push({ t: 'bolt', x: best.x, y: best.y });
            if (best.team === 1) hurtNyx(d, best, curPower(d) * 3, 'clima', best.x, best.y, { wx: true });
            else if (best.main) hurtPlayer(d, best, best.giroMax * 0.06, null);
            else best.giro -= best.giroMax * 0.2;
          }
        } else {
          d.wxT = W.hail;
          for (const b of B) {
            if (!b.alive) continue;
            d.ev.push({ t: 'hail', x: b.x, y: b.y });
            if (b.team === 1) hurtNyx(d, b, curPower(d) * 0.5, 'clima', b.x, b.y, { wx: true });
            else if (b.main) hurtPlayer(d, b, b.giroMax * 0.015, null);
          }
        }
      }
    }
    if (W.acid) {
      d.acidT += dt;
      if (d.acidT >= 1) { d.acidT = 0; for (const b of B) if (b.alive && b.team === 1) hurtNyx(d, b, b.giroMax * W.acid, 'clima', b.x, b.y, { wx: true, acid: true }); }
    }
    if (W.regen) for (const b of B) if (b.alive && b.team === 1) b.giro = Math.min(b.giroMax, b.giro + b.giroMax * W.regen * dt);
    // bajas y final
    let nyxAlive = 0;
    for (const b of B) {
      if (b.alive && b.giro <= 0) {
        b.giro = 0;
        if (b !== d.P) { b.alive = false; d.ev.push({ t: 'stop', team: b.team, x: b.x, y: b.y }); }
      }
      if (b.alive && b.team === 1) nyxAlive++;
    }
    triggerBossPhase(d);
    if (nyxAlive === 0) { d.over = true; d.win = true; d.cause = 'parada'; }
    else if (d.P.giro <= 0) { d.over = true; d.win = false; d.cause = d.t > CFG.sudden ? 'tiempo' : 'giro'; d.P.alive = false; }
    else if (d.t >= CFG.maxTime) { d.over = true; d.win = false; d.cause = 'tiempo'; }
    if (d.over) d.ev.push({ t: 'end', win: d.win });
  }

  // avanza `dt` segundos reales con paso fijo (determinista con semilla)
  function step(d, dt) {
    if (d.phase !== 'spin' || d.over) return;
    d.acc += dt;
    let n = 0;
    while (d.acc >= CFG.dt && !d.over && n < 240) { physStep(d, CFG.dt); d.acc -= CFG.dt; n++; }
    if (n >= 240) d.acc = 0;
  }

  // duelo entero sin interfaz (bots y tests)
  function simulate(run, angle, power01) {
    const d = startDuel(run);
    launch(d, angle === undefined ? rnd(0, TAU) : angle, power01 === undefined ? 0.87 : power01);
    while (!d.over) { physStep(d, CFG.dt); d.ev.length = 0; }
    return d;
  }

  /* ------------------------------------------------------------------
     FIN DE DUELO, ORO Y LECTURA DE NYX
     ------------------------------------------------------------------ */
  function reseed(run, tag) {
    if (run.seed !== null && run.seed !== undefined) setSeed(seedOf(run.seed + ':' + run.stage + ':' + tag));
  }
  function grant(run, id) { if (run.achv.indexOf(id) < 0) run.achv.push(id); }

  function finishDuel(run, d) {
    const info = d.info;
    const res = { win: d.win, pay: [], gold: 0, counter: d.counter, heat: 0, time: d.t, cause: d.cause };
    run.dealt += d.dealt;
    if (d.bestHit > run.bestHit) run.bestHit = d.bestHit;
    if (d.bestRacha > run.bestRacha) run.bestRacha = d.bestRacha;
    if (d.bestHit >= 1e4) grant(run, 'ACH_HIT_10K');
    if (d.bestHit >= 1e6) grant(run, 'ACH_HIT_1M');
    if (d.bestRacha >= 15) grant(run, 'ACH_STREAK_15');
    if (d.nyxOut) grant(run, 'ACH_OUT');
    if (!d.win) {
      run.over = true; run.won = false;
      run.heat = clamp(run.heat + NYX_HEAT.derrota, 0, 100);
      res.heat = NYX_HEAT.derrota;
      return res;
    }
    const sp = clamp(d.P.giro / d.P.giroMax, 0, 1);
    const pay = res.pay;
    pay.push(['duelo', CFG.winGold[info.idx] + Math.floor((info.barrio - 1) * CFG.goldPerBarrio)]);
    const spare = Math.floor(sp * 100 / CFG.spareStep);
    if (spare > 0) pay.push(['sobrante', spare * (d.wx.spare || 1)]);
    if (d.harvest > 0) pay.push(['aurora', d.harvest]);
    if (!d.mods.peaje) {
      const ah = Math.min(CFG.ahorroMax, Math.floor(run.gold / CFG.ahorroPer));
      if (ah > 0) pay.push(['ahorro', ah]);
    }
    const tier = nyxTier(run.heat);
    if (d.counter && tier.pago > 0) pay.push(['aguante', tier.pago]);
    const hooks = d.hooks || collectHooks(run);
    for (let i = 0; i < hooks.length; i++) { const h = hooks[i], fn = h.def.won; if (fn) fn(run, d, h.item, pay); }
    const toll = run.ascension && run.ascension.rules.toll ? Math.min(0.5, 0.05 * run.ascension.rules.toll) : 0;
    const tithe = Math.floor(pay.reduce((sum, p) => sum + p[1], 0) * toll);
    if (tithe > 0) pay.push(['ascension', -tithe]);
    for (const p of pay) { res.gold += p[1]; run.gold += p[1]; recordGold(run, p[0], p[1]); }
    run.wins++;
    grant(run, 'ACH_FIRST_WIN');
    if (sp < 0.05) grant(run, 'ACH_CLUTCH');
    if (info.boss) { run.bosses++; grant(run, 'ACH_FIRST_BOSS'); if (sp > 0.7) grant(run, 'ACH_FLAWLESS'); }
    // lo que Nyx aprende de este duelo
    const tot = Math.max(1, d.dealt), h = run.hab;
    h.n++;
    h.crit += d.src.crit / tot;
    h.racha += d.src.racha / tot;
    h.roce += d.src.roce / tot;
    h.muro += d.src.muro / tot;
    h.recup += clamp(d.healed / d.P.giroMax / 0.6, 0, 1);
    h.oro += d.startGold >= 20 ? 1 : 0;
    let heat = 0;
    if (d.counter) { run.counterWins++; heat += NYX_HEAT.aguante; run.nyxLast = d.counter; }
    else run.nyxLast = null;
    if (info.boss) heat += NYX_HEAT.jefe;
    run.stage++;
    if (run.stage >= TOTAL && !run.endless) {
      run.over = true; run.won = true;
      heat += NYX_HEAT.victoria;
      grant(run, 'ACH_RUN_WIN');
    }
    run.heat = clamp(run.heat + heat, 0, 100);
    res.heat = heat;
    if (run.heat >= 100) grant(run, 'ACH_HEAT_MAX');
    if (!run.over) {
      reseed(run, 'next');
      run.next = rollDuel(run); makeShop(run);
      if (info.boss) run.loot = shuffle(BOONS.map((b) => b.id)).slice(0, 3);
    }
    return res;
  }

  // tras vencer a La Negra: seguir sin fin, con metas que crecen ×1,8 por barrio
  function continueEndless(run) {
    if (!run.won) return false;
    run.endless = true; run.over = false;
    reseed(run, 'next');
    run.next = rollDuel(run); makeShop(run);
    return true;
  }
  function takeLoot(run, i) {
    if (!run.loot || !run.loot[i]) return false;
    const def = BOON_BY_ID[run.loot[i]];
    run.boons.push(def.id);
    if (def.take) def.take(run);
    run.loot = null;
    return true;
  }

  /* ------------------------------------------------------------------
     TIENDA
     ------------------------------------------------------------------ */
  function rollRar(run) {
    const b = Math.floor(run.stage / CFG.duelsPer);
    const r = rnd01();
    const pr = 0.04 + 0.02 * b, pu = 0.26 + 0.03 * b;
    return r < pr ? 3 : r < pr + pu ? 2 : 1;
  }
  function pickByRar(pool, run) {
    if (!pool.length) return null;
    for (let tries = 0; tries < 6; tries++) {
      const rar = rollRar(run);
      const sub = pool.filter((x) => x.rar === rar);
      if (sub.length) return pick(sub);
    }
    return pick(pool);
  }
  function makeShop(run, keepRerolls) {
    const owned = {};
    for (const it of run.stickers) owned[it.id] = 1;
    const stickers = [];
    let pool = STICKERS.filter((s) => !owned[s.id]);
    for (let i = 0; i < 3; i++) {
      const s = pickByRar(pool, run);
      if (!s) break;
      pool = pool.filter((x) => x !== s);
      stickers.push({ id: s.id, price: CFG.priceSticker[s.rar], sold: false });
    }
    const pieces = [];
    let pp = PIECES.filter((p) => run.pieces[p.slot] !== p.id);
    for (let i = 0; i < 2; i++) {
      const p = pickByRar(pp, run);
      if (!p) break;
      pp = pp.filter((x) => x !== p && x.slot !== p.slot);
      pieces.push({ id: p.id, slot: p.slot, price: CFG.pricePiece[p.rar], sold: false });
    }
    run.shop = { stickers, pieces, rerolls: keepRerolls ? run.shop.rerolls : 0 };
    return run.shop;
  }
  const rerollCost = (run) => CFG.reroll0 + (run.shop ? run.shop.rerolls : 0);
  function reroll(run) {
    const c = rerollCost(run);
    if (!run.shop || run.gold < c) return false;
    run.gold -= c; recordGold(run, 'reroll', -c); run.shop.rerolls++;
    makeShop(run, true);
    return true;
  }
  function shopPreview(run, kind, index) {
    if (!run || !run.shop) return null;
    const clone = JSON.parse(JSON.stringify(run));
    if (kind === 'sticker') {
      const o = run.shop.stickers[index];
      if (!o || o.sold) return null;
      clone.stickers.push({ id: o.id, n: 0 });
    } else if (kind === 'piece') {
      const o = run.shop.pieces[index];
      if (!o || o.sold) return null;
      clone.pieces[o.slot] = o.id;
    } else return null;
    const project = (r) => {
      const s = buildStats(r);
      return { force: s.fuerza, multi: s.multi * s.xmulti, spin: s.giroMax, power: power(s) };
    };
    const before = project(run), after = project(clone);
    const changed = ['force', 'multi', 'spin'].some((key) => Math.abs(before[key] - after[key]) > 0.001);
    return { before, after, changed };
  }

  function buySticker(run, i) {
    const o = run.shop && run.shop.stickers[i];
    if (!o || o.sold || run.gold < o.price || run.stickers.length >= run.slots) return false;
    run.gold -= o.price; recordGold(run, 'sticker', -o.price); o.sold = true;
    run.stickers.push({ id: o.id, n: 0 });
    return true;
  }
  function buyPiece(run, i) {
    const o = run.shop && run.shop.pieces[i];
    if (!o || o.sold || run.gold < o.price) return false;
    run.gold -= o.price; recordGold(run, 'piece', -o.price); o.sold = true;
    run.pieces[o.slot] = o.id;
    return true;
  }
  function sellValue(run, idx) {
    const it = run.stickers[idx];
    if (!it) return 0;
    const full = CFG.priceSticker[STICKER_BY_ID[it.id].rar];
    const chat = run.stickers.some((s) => s.id === 'chatarrero') && it.id !== 'chatarrero';
    return chat ? full : Math.floor(full / 2);
  }
  function sellSticker(run, idx) {
    const it = run.stickers[idx];
    if (!it) return false;
    const value = sellValue(run, idx);
    run.gold += value; recordGold(run, 'venta', value);
    run.stickers.splice(idx, 1);
    for (const s of run.stickers) if (s.id === 'chatarrero') s.n = (s.n || 0) + 3;
    return true;
  }
  const upgradeCost = (run, slot) => CFG.upCost(run.lv[slot]);
  function upgrade(run, slot) {
    if (run.lv[slot] >= CFG.lvlMax) return false;
    const c = upgradeCost(run, slot);
    if (run.gold < c) return false;
    run.gold -= c; recordGold(run, 'upgrade', -c); run.lv[slot]++;
    return true;
  }
  function buySlot(run) {
    if (run.slots >= CFG.slotMax || run.gold < CFG.slotPrice) return false;
    run.gold -= CFG.slotPrice; recordGold(run, 'slot', -CFG.slotPrice); run.slots++;
    return true;
  }

  /* ------------------------------------------------------------------
     UTILIDADES
     ------------------------------------------------------------------ */
  function fmt(n, lang) {
    const es = lang !== 'en';
    const f = (v, dg) => { const s = v.toFixed(dg); return es ? s.replace('.', ',') : s; };
    if (n >= 1e12) return f(n / 1e12, 2) + (es ? 'B' : 'T');
    if (n >= 1e9) return f(n / 1e9, 2) + (es ? 'MM' : 'B');
    if (n >= 1e6) return f(n / 1e6, 2) + 'M';
    if (n >= 1e4) return f(n / 1e3, 1) + 'k';
    return Math.round(n).toLocaleString(es ? 'es-ES' : 'en-US');
  }
  // reto diario: la misma semilla para todo el mundo, por fecha UTC
  function dailyInfo(date) {
    const dt = date || new Date();
    const day = dt.getUTCFullYear() + '-' + String(dt.getUTCMonth() + 1).padStart(2, '0') + '-' + String(dt.getUTCDate()).padStart(2, '0');
    const seed = seedOf('ultimo-giro:' + day);
    const kit = KITS[seed % KITS.length].id;
    return { day, seed, kit };
  }

  const CORE = {
    CFG, TOTAL, ASCENSION_RULES, SLOTS, SLOT_NAME, TAU, clamp,
    rnd01, rnd, pick, setSeed, getSeed, seedOf, rngState, rngRestore,
    ARENAS, ARENA_BY_ID, WEATHERS, WEATHER_BY_ID,
    PIECES, PIECE_BY_ID, STICKERS, STICKER_BY_ID, KITS, KIT_BY_ID, kitOpen, BOONS, BOON_BY_ID, takeLoot, continueEndless,
    NYX_TOPS, NYXTOP_BY_ID, BOSSES, BOSS_BY_ID, BOSS_PHASES, FINAL,
    NYX_COUNTERS, NYX_BY_HABIT, NYX_TIERS, NYX_HEAT, NYX_SAY, nyxTier, nyxRead,
    ACHIEVEMENTS, ACH_BY_ID,
    buildStats, power, curPower, descOf, createRun, isValidRunState, isResumableSave, goalFor, rollDuel,
    startDuel, launch, step, physStep, simulate, finishDuel, inGap,
    CONTRACTS, contractOffers, resolveContract,
    makeShop, reroll, rerollCost, shopPreview, buySticker, buyPiece, sellSticker, sellValue,
    upgrade, upgradeCost, buySlot, fmt, dailyInfo,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = CORE;
  else global.GIRO = CORE;
})(typeof window !== 'undefined' ? window : globalThis);
