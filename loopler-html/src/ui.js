/* =====================================================================
   THE LOOPLER — UI / render / juice
   Canvas optimizado (cachés + pool de partículas), HUD con throttle,
   panel lateral con pestañas, responsive y hojas modales.
   ===================================================================== */
(function () {
  'use strict';
  const C = window.CORE;
  if (!C) return;
  const CFG = C.CFG, TRACKS = C.TRACKS, CARS = C.CARS, CARDS = C.CARDS,
    CARD_BY_ID = C.CARD_BY_ID, GATE_DEFS = C.GATE_DEFS, GATE_BY_ID = C.GATE_BY_ID,
    COMBOS = C.COMBOS, CHARMS = C.CHARMS, CHARM_BY_ID = C.CHARM_BY_ID,
    ACHIEVEMENTS = C.ACHIEVEMENTS, UNLOCKS = C.UNLOCKS;
  const $ = (id) => document.getElementById(id);
  const fmt = C.fmt;
  const cl = (v, a, b) => (v < a ? a : v > b ? b : v);
  const D = (d, lvl) => { try { return typeof d.desc === 'function' ? d.desc(lvl || 1) : (d.desc || ''); } catch (e) { return ''; } };

  /* ============================ PERSISTENCIA ============================ */
  const KEY = { best: 'loopler_html_best', legacy: 'loopler_legacy', combos: 'loopler_combos', achv: 'loopler_achv', set: 'loopler_set', meta: 'loopler_meta', intro: 'loopler_intro',
    ghost: 'loopler_ghost', loop: 'loopler_loop', daily: 'loopler_daily', seed: 'loopler_seed' };   // v28 · v29 · v32
  function load(k, d) { try { const v = localStorage.getItem(k); return v == null ? d : JSON.parse(v); } catch (e) { return d; } }
  function save(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) { } }

  const SET = Object.assign({ sound: true, quality: 'auto', reduce: false, pixel: 2, crt: 'soft', music: true, vol: 0.6,
    crtfx: 'auto' }, load(KEY.set, {}));   // v27: 'auto' | 'css' (máxima) | 'canvas' (rápido)
  const hasLS = (function () { try { localStorage.setItem('__t', '1'); localStorage.removeItem('__t'); return true; } catch (e) { return false; } })();

  const S = {
    run: null, speed: 1, paused: false,
    best: load(KEY.best, 0), legacy: load(KEY.legacy, 0),
    seen: new Set(load(KEY.combos, [])), achv: load(KEY.achv, {}),
    meta: Object.assign({ runs: 0, wins: 0, bosses: 0, combos: 0, bestAnte: 0, bestStage: 0, loopBest: 0, nyxHeat: 0 }, load(KEY.meta, {})),
    ghost: load(KEY.ghost, null),      // v28 · ritmo de tu mejor run en cada circuito
    daily: load(KEY.daily, { done: null, score: 0, best: 0, streak: 0, lastDay: null, history: [] }),  // v29
    dailyRun: null,                    // { day, seed } mientras se juega el desafío
    loop: load(KEY.loop, null),        // v28 · { n, curses:[ids], card, lvl } → el Bucle maldito
    contractSel: null,
    trackId: 'ovalo', carId: 'escarabajo', kit: 'clasico',
    mode: 'classic', labId: 'lab1',      // v32 · modo de juego y puzle elegido
    customSeed: load(KEY.seed, null),    // v32 · semilla compartible (null = aleatoria)
    selGate: null, pickSlot: null, tab: 'puertas', panelOpen: false,
    overlay: null, // 'setup' | 'shop' | 'dead' | 'pause' | 'settings'
  };

  /* ============================ AUDIO ============================ */
  const A = { ctx: null, master: null, on: SET.sound !== false };
  function audioInit() {
    if (A.ctx) return;
    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      A.ctx = new AC();
      A.master = A.ctx.createGain();
      A.master.gain.value = 0.3;   // cabeza de mezcla: música y efectos al mismo nivel
      A.master.connect(A.ctx.destination);
    } catch (e) { A.ctx = null; }
  }
  function beep(freq, dur, type, vol, slide) {
    if (!A.on || !A.ctx) return;
    const t = A.ctx.currentTime;
    const o = A.ctx.createOscillator(), g = A.ctx.createGain();
    o.type = type || 'triangle';
    o.frequency.setValueAtTime(freq, t);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(30, freq * slide), t + dur);
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(vol == null ? 0.5 : vol, t + 0.012);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g); g.connect(A.master);
    o.start(t); o.stop(t + dur + 0.02);
  }
  const PENTA = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24];
  function note(i, dur, vol, type) { beep(220 * Math.pow(2, PENTA[((i % PENTA.length) + PENTA.length) % PENTA.length] / 12), dur || 0.16, type || 'triangle', vol); }
  function sfx(kind, n) {
    if (!A.on) return;
    audioInit();
    switch (kind) {
      case 'gate': note(2 + (n | 0), 0.09, 0.28, 'square'); break;
      case 'lap': note(5, 0.14, 0.3); break;
      case 'combo': note(8, 0.2, 0.42); note(10, 0.26, 0.3); break;
      case 'super': [6, 8, 10, 12].forEach((x, i) => setTimeout(() => note(x, 0.2, 0.35), i * 62)); break;
      case 'gold': note(7, 0.1, 0.24, 'sine'); break;
      case 'buy': note(4, 0.08, 0.3, 'square'); break;
      case 'clear': [4, 7, 9, 12].forEach((x, i) => setTimeout(() => note(x, 0.24, 0.32), i * 85)); break;
      case 'dead': [9, 6, 3, 0].forEach((x, i) => setTimeout(() => note(x, 0.3, 0.34, 'sawtooth'), i * 130)); break;
      case 'click': beep(340, 0.05, 'square', 0.16); break;
      case 'achv': [12, 14, 16].forEach((x, i) => setTimeout(() => note(x, 0.22, 0.3, 'sine'), i * 90)); break;
      case 'boss': {
        // riser: barrido de sierra ascendente + impacto grave
        if (!A.ctx) break;
        const t = A.ctx.currentTime;
        const o = A.ctx.createOscillator(), g = A.ctx.createGain(), lp = A.ctx.createBiquadFilter();
        o.type = 'sawtooth'; lp.type = 'lowpass';
        o.frequency.setValueAtTime(70, t); o.frequency.exponentialRampToValueAtTime(430, t + 0.75);
        lp.frequency.setValueAtTime(300, t); lp.frequency.exponentialRampToValueAtTime(2600, t + 0.75);
        g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(0.4, t + 0.7);
        g.gain.exponentialRampToValueAtTime(0.0001, t + 0.95);
        o.connect(lp); lp.connect(g); g.connect(A.master);
        o.start(t); o.stop(t + 1);
        beep(52, 0.5, 'sine', 0.55, 0.55);
        break;
      }
    }
  }

  /* ============================== NYX ==============================
     Nyx, la Piloto del Abismo. Personaje dibujado 100 % con Canvas 2D:
     armadura angular, visor-ranura, cuernos asimétricos, melena de cables
     de neón y dos látigos (lashers) que se mueven con física. Nueve
     expresiones, parpadeo, boca sincronizada al hablar y giro de cabeza
     con muelle. Sin imágenes.
     ================================================================ */
  const NYX = { list: [], raf: 0, seed: Math.random() * 100, talkUntil: 0, sayExpr: null,
    tilt: 0, blinkAt: 0, blinkUntil: 0, lookX: 0, lookY: 0,
    pending: null, pendingAt: 0 };
  // ---------- expresiones ----------
  const NYX_EXPR = {
    neutral: { eye: 'almond', brow: 0, mouth: 'none', tilt: -2, lash: 1.0, blush: 0.18, glow: 1 },
    taunt: { eye: 'almond', brow: -5, mouth: 'smirk', tilt: -7, lash: 1.5, blush: 0.24, glow: 1.1 },
    laugh: { eye: 'arc', brow: -8, mouth: 'open', tilt: 5, lash: 2.4, blush: 0.34, glow: 1.2 },
    angry: { eye: 'narrow', brow: -16, mouth: 'teeth', tilt: -4, lash: 2.8, blush: 0, glow: 1.4, visor: 1 },
    hurt: { eye: 'wide', brow: 13, mouth: 'open', tilt: 9, lash: 0.7, blush: 0.16, glow: 0.75 },
    shock: { eye: 'wide', brow: 7, mouth: 'open', tilt: 2, lash: 1.8, blush: 0.28, glow: 1.2 },
    wink: { eye: 'wink', brow: -4, mouth: 'smirk', tilt: -9, lash: 1.2, blush: 0.5, glow: 1.1 },
    smug: { eye: 'almond', brow: -9, mouth: 'smirk', tilt: -3, lash: 1.1, blush: 0.3, glow: 1 },
    dead: { eye: 'dead', brow: 0, mouth: 'none', tilt: 11, lash: 0.15, blush: 0, glow: 0.35, crack: true, visor: 1 },
  };
  function exprFor(state) {
    if (NYX_EXPR[state]) return state; // admite directamente el nombre de la expresión
    return ({ taunt: 'taunt', punish: 'angry', hurt: 'hurt', win: 'dead', neutral: 'neutral', defeat: 'dead' })[state] || 'neutral';
  }
  // ---------- frases con emoción ----------
  const NYX_LINES = {
    taunt: [
      { t: 'Menudo cacharro traes, chaval. Eso suena a chatarra con ruedas.', e: 'smug' },
      { t: 'Aquí no se corre: aquí se sufre. Y tú vas de paseo.', e: 'taunt' },
      { t: 'Vas de flipao y llevas el depósito tiritando.', e: 'wink' },
      { t: 'Otra vuelta y te recojo con la escoba.', e: 'laugh' },
      { t: 'Ese motor lo has sacado de un mercadillo, ¿a que sí?', e: 'smug' },
      { t: 'Chaval, esto no es un circuito: es mi garaje. Y yo barro cuando quiero.', e: 'taunt' },
      { t: 'Te lo digo de buen rollo: no llegas ni al segundo ante.', e: 'smug' },
      { t: 'Anda, aprieta, que me estoy aburriendo. Y aburrida soy peor.', e: 'laugh' },
      { t: '¿Eso es un coche o un carrito de la compra con pegatinas?', e: 'wink' },
      { t: 'Tronco, que se te oye el miedo desde aquí.', e: 'taunt' },
      { t: 'Te has traído una caja de cambios o una caja de galletas, listo.', e: 'laugh' },
      { t: 'Yo no corro contra ti. Yo te espero. Es distinto.', e: 'smug' },
    ],
    combo: [
      { t: '¡Vale, vale! Eso ha sido una jugarreta y lo sabes.', e: 'angry' },
      { t: 'Tienes manos, cabrón. No te me subas.', e: 'shock' },
      { t: 'Un combo de mierda no te salva del desguace.', e: 'taunt' },
      { t: 'Otra vez esa cadena y te quito la pista.', e: 'angry' },
      { t: 'Me estás calentando, chaval. Y caliente conduzco raro. Ya veremos.', e: 'laugh' },
    ],
    hurt: [
      { t: 'Se te cae el motor a cachos, tronco. Ahí va otro tornillo.', e: 'smug' },
      { t: 'Huele a quemado. Huele a ti.', e: 'taunt' },
      { t: 'Un poco más y te recojo con una pala y un cubo.', e: 'laugh' },
      { t: 'Da pena verlo. Y un poco de risa, para qué mentir.', e: 'wink' },
    ],
    punish: [
      { t: 'Te lo dije, flipao: este asfalto es mío.', e: 'smug' },
      { t: 'Otro que se queda en el garaje. Qué pereza me dais todos.', e: 'laugh' },
      { t: 'Vuelve cuando sepas frenar, chaval.', e: 'taunt' },
      { t: 'Tu motor ya tiene sitio en mi pared. Al lado de los otros pringaos.', e: 'wink' },
    ],
    win: [
      { t: '¿Pero qué cojones…? Repite eso. Ahora.', e: 'shock' },
      { t: 'Me has ganado. Limpio. Y me jode cosa mala.', e: 'hurt' },
      { t: 'No te creas el rey del garaje por una vuelta, chaval.', e: 'angry' },
      { t: 'Anda… el pringao tenía truco.', e: 'hurt' },
    ],
    hello: [
      { t: 'Buenas, tronco. Garaje 13: aquí el peaje se paga en vueltas.', e: 'wink' },
      { t: 'Soy Nyx. No necesito caerte bien para dejarte correr. Ni para reírme de ti.', e: 'taunt' },
      { t: 'Casco puesto y a callar, que empieza el espectáculo.', e: 'laugh' },
    ],
    moodRace: [
      { t: 'Se acabó el calentamiento. Ahora esto va en serio.', e: 'smug' },
      { t: 'Subo el ritmo. Tú sube las vueltas o aparta.', e: 'taunt' },
      { t: '¿Notas el pellizco? Ese compás lo marco yo, guapo.', e: 'wink' },
    ],
    moodBoss: [
      { t: '126. Ni un golpe de más. Aquí mando yo, chaval.', e: 'angry' },
      { t: 'Cuando el bombo cae fuerte es que me he cabreado.', e: 'taunt' },
      { t: 'Ese coro lo canto yo. Tú sólo aguanta el ritmo.', e: 'laugh' },
      { t: 'Cuatro golpes por compás. Cuenta los que te quedan.', e: 'smug' },
    ],
    moodFinal: [
      { t: '140 y subiendo. Última puerta, listo: o pasas o te quedas.', e: 'angry' },
      { t: 'Aquí se acaba el jueguecito. Mío o tuyo.', e: 'taunt' },
      { t: 'No pienso bajar el reloj ni un pelo por ti.', e: 'laugh' },
    ],
    moodCalm: [
      { t: 'Baja el ritmo, compra algo y vuelve cuando tengas motor.', e: 'smug' },
      { t: 'Aquí mando yo hasta que salgas a la pista. Y después también.', e: 'wink' },
    ],
    // v31 · cuando ya te tiene manía (resentimiento alto)
    picada: [
      { t: 'Te tengo fichado, tronco. Sé hasta cuándo aguantas.', e: 'angry' },
      { t: 'No me hagas sacar el martillo, que lo saco.', e: 'taunt' },
      { t: 'Me estás tocando lo que no suena, chaval.', e: 'angry' },
      { t: 'Vas de sobrado porque te he dejado. Que lo sepas.', e: 'smug' },
    ],
    picadaMax: [
      { t: 'Me has tocado el motor, cabrón. Ahora corre con el mío.', e: 'angry' },
      { t: 'Se acabó el respeto: te desmonto pieza a pieza.', e: 'angry' },
      { t: 'No vas a salir del garaje con las ruedas puestas.', e: 'laugh' },
      { t: 'Te he aguantado mucho. Se me ha acabado la paciencia.', e: 'taunt' },
    ],
  };

  /* ============================================================
     v23 · NYX Y EL CLIMA — nueve modelos para nueve cielos
     Cada estado meteorológico le cambia la paleta, le pone un objeto
     (gafas de sol, paraguas, bufanda, escafandra, costra de hielo…)
     y le mete la intemperie dentro del lienzo (lluvia, copos, piedra,
     niebla, rayos, calor, viento). Todo vectorial: nada de imágenes.
     El clima se pide al montar el lienzo con `{ weather: id }`.
     ============================================================ */
  const NYX_WX = {
    despejado: {
      tint: 'rgba(255,214,150,.08)', prop: 'none', air: 'glint',
      lines: [
        { t: 'Cielo limpio. Ni una excusa que echarme.', e: 'smug' },
        { t: 'Pista seca y ni una nube. A ver cuánto aguantas sin excusas, chaval.', e: 'taunt' },
      ],
    },
    calor: {
      tint: 'rgba(255,150,60,.16)', prop: 'gafas', air: 'calor', aura: 'rgba(255,150,40,',
      lines: [
        { t: 'He subido el termómetro. Tú verás si aguantas el viaje.', e: 'wink' },
        { t: 'Calor. Tu motor suda; el mío se ríe.', e: 'smug' },
        { t: 'Cuarenta grados en el asfalto. Yo me he traído gafas.', e: 'wink' },
      ],
    },
    lluvia: {
      tint: 'rgba(60,120,190,.22)', prop: 'paraguas', air: 'lluvia', aura: 'rgba(70,140,220,',
      lines: [
        { t: 'Llueve. El asfalto se come tus ruedas, no las mías.', e: 'taunt' },
        { t: 'Un poco de agua y tu motor pide la baja.', e: 'smug' },
        { t: 'Traigo paraguas. Tú traes excusas.', e: 'wink' },
      ],
    },
    niebla: {
      tint: 'rgba(150,170,200,.20)', prop: 'none', air: 'niebla', aura: 'rgba(150,175,215,',
      lines: [
        { t: 'No te veo. Pero sé exactamente en qué curva te vas a romper.', e: 'smug' },
        { t: 'Aquí la niebla la pongo yo, y la quito cuando me ronca.', e: 'taunt' },
      ],
    },
    nieve: {
      tint: 'rgba(150,210,255,.20)', prop: 'bufanda', air: 'nieve', aura: 'rgba(140,200,255,',
      lines: [
        { t: 'Nieve, tronco. Aquí hasta el cronómetro va pedo.', e: 'smug' },
        { t: 'Copos en mi visor. Tú resbala, que yo miro.', e: 'wink' },
        { t: 'Me he traído bufanda. Tu caja de cambios, no.', e: 'laugh' },
      ],
    },
    ventisca: {
      tint: 'rgba(120,180,255,.26)', prop: 'escafandra', air: 'ventisca', aura: 'rgba(120,180,255,',
      lines: [
        { t: 'Ventisca: no se ve la meta, pero se paga mejor. Corre.', e: 'taunt' },
        { t: 'Blanco y sordo. Si llegas te lo reconozco; si no, pal cubo.', e: 'smug' },
      ],
    },
    tormenta: {
      tint: 'rgba(120,90,190,.24)', prop: 'pararrayos', air: 'tormenta', aura: 'rgba(160,120,255,',
      lines: [
        { t: '¿Oyes el trueno? Ese bombo lo marco yo desde arriba.', e: 'laugh' },
        { t: 'Un rayo por cada vuelta que no llegas. Voy contando.', e: 'taunt' },
        { t: 'La tormenta te da puntos. También te los quita del depósito.', e: 'smug' },
      ],
    },
    viento: {
      tint: 'rgba(170,240,210,.18)', prop: 'melena', air: 'viento', aura: 'rgba(140,235,200,',
      lines: [
        { t: 'Viento a favor. Lástima que sople para mí.', e: 'smug' },
        { t: 'Con este viento hasta tú pareces rápida.', e: 'laugh' },
        { t: 'Se me despeina el cable. Eso es que voy lanzada y tú no.', e: 'wink' },
      ],
    },
    granizo: {
      tint: 'rgba(150,215,255,.22)', prop: 'hielo', air: 'granizo', aura: 'rgba(160,220,255,',
      lines: [
        { t: 'Granizo. Una de cada cuatro puertas te va a traicionar. Adivina cuál.', e: 'smug' },
        { t: 'Piedra del cielo. Y no, no hay descuento.', e: 'taunt' },
        { t: 'Te he puesto hielo en el casco. A ti te toca en los dientes.', e: 'laugh' },
      ],
    },
    tornado: {
      tint: 'rgba(45,212,191,.18)', prop: 'melena', air: 'giro', aura: 'rgba(45,212,191,',
      lines: [
        { t: 'El viento te ordena las puertas a su gusto. Reza para que sepa contar.', e: 'laugh' },
        { t: 'Cada vuelta te barajo la pista. No es trampa: es meteorología.', e: 'smug' },
        { t: 'Si te sabes tu build de memoria, esto no te hace nada. ¿Te la sabes?', e: 'wink' },
      ],
    },
    calma: {
      tint: 'rgba(200,215,235,.10)', prop: 'none', air: 'calma', aura: 'rgba(190,205,225,',
      lines: [
        { t: 'Ni aire, ni azar, ni sorpresas. Sólo tú y las cuentas. A ver si te llegan.', e: 'taunt' },
        { t: 'Hoy no hay viento que echarte la culpa. Puntúas menos y lo sabes.', e: 'smug' },
      ],
    },
    acida: {
      tint: 'rgba(150,220,60,.18)', prop: 'paraguas', air: 'acida', aura: 'rgba(163,230,53,',
      lines: [
        { t: 'Esta lluvia no moja: muerde. Y cada vuelta muerde más.', e: 'laugh' },
        { t: 'El chasis se te disuelve vuelta a vuelta. Corre o quédate sin coche.', e: 'smug' },
        { t: 'Traje el paraguas con agujeros. Como tus planes.', e: 'wink' },
      ],
    },
    aurora: {
      tint: 'rgba(120,230,255,.16)', prop: 'none', air: 'aurora', aura: 'rgba(103,232,249,',
      lines: [
        { t: 'Mira el cielo, listo: cada puerta que pisas la pagas en luz.', e: 'wink' },
        { t: 'Cosecha todo lo que quieras, que la meta la subo yo.', e: 'smug' },
      ],
    },
    marea: {
      tint: 'rgba(56,189,248,.18)', prop: 'none', air: 'marea', aura: 'rgba(56,189,248,',
      lines: [
        { t: 'El agua sube y la meta sube con ella. Cada vuelta que pierdes te cuesta más.', e: 'taunt' },
        { t: 'Corre, que esto acaba siendo un puerto y tú no sabes nadar.', e: 'smug' },
      ],
    },
    /* ---------- v24 · CIELOS EXTREMOS (sólo en ciegas de jefe) ---------- */
    eclipse: {
      tint: 'rgba(70,30,110,.30)', prop: 'corona', air: 'eclipse', aura: 'rgba(150,110,255,', extremo: true,
      lines: [
        { t: 'Se apaga el sol y se enciende mi pared. Una puerta a oscuras por vuelta.', e: 'smug' },
        { t: 'Mira arriba: ese anillo soy yo. Tú tropezón y al hoyo.', e: 'taunt' },
        { t: 'Con la luz fuera, todo lo que puntúa vale más. También lo que falla.', e: 'wink' },
      ],
    },
    vendaval: {
      tint: 'rgba(30,190,205,.20)', prop: 'melena', air: 'vendaval', aura: 'rgba(34,211,238,', extremo: true,
      lines: [
        { t: 'Dos cielos en uno: la racha cambia de sentido cada vuelta. Aguanta.', e: 'laugh' },
        { t: 'Una vuelta te empuja, la siguiente te frena. Yo sólo soplo.', e: 'taunt' },
        { t: 'Aquí no hay vueltas neutras. Ni mías ni tuyas.', e: 'smug' },
      ],
    },
    asfalto: {
      tint: 'rgba(255,80,55,.17)', prop: 'gafas', air: 'brasas', aura: 'rgba(255,110,60,', extremo: true,
      lines: [
        { t: 'El suelo arde. Tu motor suda grasa y el depósito se evapora.', e: 'laugh' },
        { t: 'Si cierras una vuelta sin pisar una puerta, el asfalto se bebe un litro.', e: 'smug' },
        { t: 'Pisa algo. Cualquier cosa. Se paga caro el silencio.', e: 'taunt' },
      ],
    },
    supercelula: {
      tint: 'rgba(110,110,240,.24)', prop: 'pararrayos', air: 'supercelula', aura: 'rgba(129,140,248,', extremo: true,
      lines: [
        { t: 'Dos rayos por descarga. Dos puertas menos cada dos vueltas. Y el doble de puntos.', e: 'laugh' },
        { t: 'El cielo se ha partido en dos y las dos mitades me obedecen.', e: 'taunt' },
        { t: 'Aguanta la descarga y te llevas ×2,4. No aguantes y te quedas aquí.', e: 'smug' },
      ],
    },
    mareanegra: {
      tint: 'rgba(10,90,140,.30)', prop: 'mascarilla', air: 'mareaNegra', aura: 'rgba(14,165,233,', extremo: true,
      lines: [
        { t: 'Crudo hasta el eje. La meta crece un 10 % por vuelta: el reloj también es mío.', e: 'taunt' },
        { t: 'Cada litro que te sobre lo pago a ×3. Si llegas a tenerlo.', e: 'wink' },
        { t: 'Esto no es una carrera, es una inundación con peaje.', e: 'laugh' },
      ],
    },
    ceniza: {
      tint: 'rgba(150,150,160,.26)', prop: 'mascarilla', air: 'ceniza', aura: 'rgba(170,170,185,', extremo: true,
      lines: [
        { t: 'El filtro se atasca: +50 % de consumo. Pero el sobrante lo pago a ×2,5.', e: 'smug' },
        { t: 'Ceniza en los pulmones del motor. Corre limpio y te forras.', e: 'taunt' },
        { t: 'Todo el cielo es gris. Menos el oro que te sobra.', e: 'wink' },
      ],
    },
  };
  function nyxWxCfg(id) { return NYX_WX[id] || null; }
  function nyxWxLine(id) {
    const c = nyxWxCfg(id);
    if (!c || !c.lines || !c.lines.length) return null;
    return c.lines[(Math.random() * c.lines.length) | 0];
  }
  // azar estable por índice: cada lienzo tiene su propia intemperie
  function wxRnd(i, seed) {
    const x = Math.sin(i * 127.1 + seed * 31.7) * 43758.5453;
    return x - Math.floor(x);
  }

  /* ---------------- intemperie en el lienzo (espacio de pantalla) ---------------- */
  function nyxWeatherAir(ctx, id, k, W, H, seed) {
    const R = (i) => wxRnd(i, seed);
    ctx.save();
    if (id === 'lluvia' || id === 'tormenta') {
      const col = id === 'tormenta' ? 'rgba(196,178,255,.6)' : 'rgba(150,205,255,.5)';
      ctx.strokeStyle = col; ctx.lineWidth = 1.5;
      for (let i = 0; i < 30; i++) {
        const sp = 280 + R(i) * 220;
        const x = R(i + 40) * (W + 60) - 30 + Math.sin(k * 0.7 + i) * 4;
        const y = ((k * sp + R(i + 80) * (H + 80)) % (H + 60)) - 30;
        const len = 8 + R(i + 120) * 12;
        ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - 5, y + len); ctx.stroke();
      }
      if (id === 'tormenta') {
        // rayo: aparece a golpes, no siempre
        const beat = Math.sin(k * 2.1) * Math.sin(k * 0.73);
        if (beat > 0.72) {
          const bx = W * (0.1 + 0.08 * R(3)), by = 2;
          ctx.strokeStyle = 'rgba(255,252,220,.98)'; ctx.lineWidth = 3.2;
          ctx.shadowColor = 'rgba(255,240,150,.95)'; ctx.shadowBlur = 18;
          ctx.beginPath(); ctx.moveTo(bx, by);
          ctx.lineTo(bx + 22, by + 34); ctx.lineTo(bx + 6, by + 40);
          ctx.lineTo(bx + 30, by + 82); ctx.lineTo(bx + 12, by + 86); ctx.lineTo(bx + 40, by + 132);
          ctx.stroke();
          if (R(9) > 0.55) {
            const bx2 = W * 0.84;
            ctx.beginPath(); ctx.moveTo(bx2, by);
            ctx.lineTo(bx2 - 16, by + 30); ctx.lineTo(bx2 - 2, by + 36); ctx.lineTo(bx2 - 22, by + 74);
            ctx.stroke();
          }
          ctx.shadowBlur = 0;
          ctx.fillStyle = 'rgba(210,200,255,.06)'; ctx.fillRect(0, 0, W, H);
        }
      }
    } else if (id === 'nieve' || id === 'ventisca') {
      const fast = id === 'ventisca';
      const n = fast ? 46 : 30;
      for (let i = 0; i < n; i++) {
        const sp = fast ? 300 + R(i) * 240 : 40 + R(i) * 55;
        const dr = fast ? 120 + R(i + 10) * 90 : 18 + R(i + 10) * 26;
        const x = ((R(i + 20) * (W + 80) + k * dr + Math.sin(k * 1.4 + i) * (fast ? 6 : 12)) % (W + 80)) - 40;
        const y = ((k * sp + R(i + 60) * (H + 60)) % (H + 60)) - 30;
        const rr = fast ? 1 + R(i + 90) * 1.5 : 1.4 + R(i + 90) * 1.8;
        ctx.fillStyle = 'rgba(235,248,255,' + (fast ? 0.55 : 0.72) + ')';
        ctx.beginPath(); ctx.arc(x, y, rr, 0, 6.283); ctx.fill();
      }
      if (fast) {                                   // rachas horizontales
        ctx.strokeStyle = 'rgba(220,240,255,.28)'; ctx.lineWidth = 1.2;
        for (let i = 0; i < 8; i++) {
          const y = R(i + 7) * H;
          const x = (W - ((k * 420 + R(i) * W * 2) % (W + 120))) + 60;
          ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + 46, y + 4); ctx.stroke();
        }
      }
    } else if (id === 'granizo') {
      for (let i = 0; i < 16; i++) {
        const sp = 420 + R(i) * 260;
        const x = ((R(i + 30) * (W + 40) + Math.sin(k * 2 + i) * 3) % (W + 40)) - 20;
        const y = ((k * sp + R(i + 70) * (H + 60)) % (H + 60)) - 24;
        ctx.fillStyle = 'rgba(226,244,255,.85)';
        ctx.beginPath(); ctx.arc(x, y, 2 + R(i + 5) * 1.6, 0, 6.283); ctx.fill();
        ctx.strokeStyle = 'rgba(160,215,255,.5)'; ctx.lineWidth = 1;
        ctx.beginPath(); ctx.moveTo(x, y - 3); ctx.lineTo(x, y - 10); ctx.stroke();
      }
    } else if (id === 'niebla') {
      for (let i = 0; i < 5; i++) {
        const y = H * (0.22 + i * 0.16) + Math.sin(k * 0.5 + i) * 5;
        const x = ((k * (14 + i * 6) + R(i) * W) % (W + 160)) - 80;
        const g = ctx.createLinearGradient(x - 70, y, x + 70, y);
        g.addColorStop(0, 'rgba(200,215,235,0)');
        g.addColorStop(0.5, 'rgba(200,215,235,.22)');
        g.addColorStop(1, 'rgba(200,215,235,0)');
        ctx.fillStyle = g;
        ctx.beginPath(); ctx.ellipse(x, y, 95, 15 + i * 2, 0, 0, 6.283); ctx.fill();
      }
    } else if (id === 'calor') {
      ctx.strokeStyle = 'rgba(255,170,80,.32)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 7; i++) {                 // ondulación de calor
        const x0 = R(i + 11) * W;
        ctx.beginPath();
        for (let y = H; y > H * 0.1; y -= 6) {
          const xx = x0 + Math.sin(y * 0.06 + k * 2.4 + i) * 6;
          if (y === H) ctx.moveTo(xx, y); else ctx.lineTo(xx, y);
        }
        ctx.stroke();
      }
      const sx = W * 0.84, sy = H * 0.16;           // sol duro
      ctx.globalCompositeOperation = 'lighter';
      const sg = ctx.createRadialGradient(sx, sy, 2, sx, sy, 50);
      sg.addColorStop(0, 'rgba(255,246,205,.95)');
      sg.addColorStop(0.35, 'rgba(255,196,80,.42)');
      sg.addColorStop(1, 'rgba(255,150,40,0)');
      ctx.fillStyle = sg; ctx.beginPath(); ctx.arc(sx, sy, 50, 0, 6.283); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
    } else if (id === 'viento') {
      ctx.strokeStyle = 'rgba(190,240,220,.34)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 11; i++) {
        const y = R(i + 3) * H;
        const x = (W - ((k * (360 + R(i) * 320) + R(i + 9) * W * 2) % (W + 160))) + 40;
        const len = 26 + R(i + 33) * 54;
        ctx.beginPath(); ctx.moveTo(x, y);
        ctx.quadraticCurveTo(x + len * 0.5, y - 4, x + len, y);
        ctx.stroke();
      }
    } else if (id === 'giro') {
      // tornado: escombros girando en espiral
      for (let i = 0; i < 26; i++) {
        const ph = k * (1.1 + R(i) * 0.8) + R(i + 4) * 6.283;
        const rr = (0.1 + R(i + 12) * 0.55) * Math.min(W, H) * 1.4;
        const y = H * 0.5 + Math.sin(ph * 0.7 + i) * rr * 0.55;
        const x = W / 2 + Math.cos(ph) * rr;
        const sz = 1.4 + R(i + 30) * 2.6;
        ctx.save();
        ctx.translate(x, y); ctx.rotate(ph);
        ctx.fillStyle = 'rgba(160,255,235,' + (0.18 + R(i + 7) * 0.35) + ')';
        ctx.fillRect(-sz, -sz * 0.35, sz * 2, sz * 0.7);
        ctx.restore();
      }
    } else if (id === 'calma') {
      for (let i = 0; i < 14; i++) {                 // motas casi quietas
        const x = R(i + 2) * W + Math.sin(k * 0.35 + i) * 3;
        const y = R(i + 22) * H + Math.cos(k * 0.3 + i) * 2;
        ctx.fillStyle = 'rgba(225,235,250,' + (0.1 + R(i + 40) * 0.22) + ')';
        ctx.beginPath(); ctx.arc(x, y, 1 + R(i + 9) * 1.3, 0, 6.283); ctx.fill();
      }
    } else if (id === 'acida') {
      ctx.strokeStyle = 'rgba(170,240,80,.45)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 24; i++) {                 // gotas corrosivas
        const sp = 240 + R(i) * 200;
        const x = R(i + 18) * (W + 40) - 20;
        const y = ((k * sp + R(i + 66) * (H + 60)) % (H + 60)) - 30;
        ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - 2, y + 12 + R(i) * 8); ctx.stroke();
      }
      const vgA = ctx.createLinearGradient(0, H, 0, H * 0.4);
      vgA.addColorStop(0, 'rgba(140,220,60,.16)');
      vgA.addColorStop(1, 'rgba(120,200,50,0)');
      ctx.fillStyle = vgA; ctx.fillRect(0, 0, W, H);
    } else if (id === 'aurora') {
      for (let b = 0; b < 4; b++) {                  // cintas de luz
        const yy = H * (0.12 + b * 0.09);
        const g = ctx.createLinearGradient(0, yy, W, yy + 26);
        g.addColorStop(0, 'rgba(103,232,249,0)');
        g.addColorStop(0.35, 'rgba(103,232,249,' + (0.1 + 0.06 * b) + ')');
        g.addColorStop(0.6, 'rgba(180,120,255,' + (0.1 + 0.05 * b) + ')');
        g.addColorStop(1, 'rgba(120,255,210,0)');
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.moveTo(0, yy);
        for (let x = 0; x <= W; x += 12) {
          ctx.lineTo(x, yy + Math.sin(x * 0.03 + k * (0.7 + b * 0.2) + b) * (10 + b * 4));
        }
        ctx.lineTo(W, yy + 30); ctx.lineTo(0, yy + 30); ctx.closePath();
        ctx.fill();
      }
    } else if (id === 'marea' || id === 'mareaNegra') {
      const dark = id === 'mareaNegra';
      const lvl = H * (0.78 + 0.03 * Math.sin(k * 0.8));
      const col = dark ? '10,60,95' : '56,189,248';
      const g2 = ctx.createLinearGradient(0, lvl, 0, H);
      g2.addColorStop(0, 'rgba(' + col + ',' + (dark ? 0.5 : 0.35) + ')');
      g2.addColorStop(1, 'rgba(' + col + ',' + (dark ? 0.85 : 0.6) + ')');
      ctx.fillStyle = g2;
      ctx.beginPath(); ctx.moveTo(0, H);
      for (let x = 0; x <= W; x += 8) {
        ctx.lineTo(x, lvl + Math.sin(x * 0.05 + k * 2.2) * 4 + Math.sin(x * 0.013 + k) * 3);
      }
      ctx.lineTo(W, H); ctx.closePath(); ctx.fill();
      ctx.strokeStyle = dark ? 'rgba(120,210,255,.55)' : 'rgba(190,240,255,.75)';
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      for (let x = 0; x <= W; x += 8) {
        const y = lvl + Math.sin(x * 0.05 + k * 2.2) * 4;
        if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      }
      ctx.stroke();
      if (dark) {                                   // brillo de crudo
        for (let i = 0; i < 6; i++) {
          const x = ((k * 30 + R(i) * W) % (W + 60)) - 30, y = lvl + 12 + R(i + 5) * (H - lvl - 12);
          ctx.fillStyle = 'rgba(140,220,255,' + (0.12 + R(i) * 0.2) + ')';
          ctx.beginPath(); ctx.ellipse(x, y, 10 + R(i + 3) * 14, 2.4, 0, 0, 6.283); ctx.fill();
        }
      }
    } else if (id === 'supercelula') {
      // dos frentes de lluvia cruzados + rayos dobles
      ctx.strokeStyle = 'rgba(200,190,255,.42)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 26; i++) {
        const sp = 300 + R(i) * 240;
        const x = R(i + 40) * (W + 60) - 30;
        const y = ((k * sp + R(i + 80) * (H + 80)) % (H + 60)) - 30;
        const dx = i % 2 ? 6 : -6;
        ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + dx, y + 14); ctx.stroke();
      }
      const beat = Math.sin(k * 2.4) * Math.sin(k * 0.9);
      if (beat > 0.2) {
        ctx.strokeStyle = 'rgba(235,230,255,.95)'; ctx.lineWidth = 2.6;
        ctx.shadowColor = 'rgba(190,180,255,.95)'; ctx.shadowBlur = 16;
        for (const bx of [W * 0.2, W * 0.78]) {
          ctx.beginPath(); ctx.moveTo(bx, 0);
          ctx.lineTo(bx + 14, H * 0.16); ctx.lineTo(bx + 2, H * 0.2);
          ctx.lineTo(bx + 20, H * 0.3); ctx.lineTo(bx + 8, H * 0.34);
          ctx.stroke();
        }
        ctx.shadowBlur = 0;
        ctx.fillStyle = 'rgba(200,195,255,.07)'; ctx.fillRect(0, 0, W, H);
      }
    } else if (id === 'eclipse') {
      // corona de eclipse: anillo oscuro con borde de luz y chispas
      const ex = W * 0.8, ey = H * 0.2, er = Math.min(W, H) * 0.12;
      const cg2 = ctx.createRadialGradient(ex, ey, er * 0.6, ex, ey, er * 1.9);
      cg2.addColorStop(0, 'rgba(150,110,255,0)');
      cg2.addColorStop(0.45, 'rgba(190,150,255,.35)');
      cg2.addColorStop(1, 'rgba(120,60,220,0)');
      ctx.fillStyle = cg2; ctx.beginPath(); ctx.arc(ex, ey, er * 1.9, 0, 6.283); ctx.fill();
      ctx.fillStyle = 'rgba(6,4,12,.92)';
      ctx.beginPath(); ctx.arc(ex, ey, er, 0, 6.283); ctx.fill();
      ctx.strokeStyle = 'rgba(235,215,255,' + (0.5 + 0.35 * Math.sin(k * 1.4)) + ')';
      ctx.lineWidth = 2.2;
      ctx.beginPath(); ctx.arc(ex, ey, er, 0, 6.283); ctx.stroke();
      for (let i = 0; i < 9; i++) {                 // chispas de la corona
        const a2 = R(i) * 6.283 + k * 0.25;
        const rr = er * (1.05 + R(i + 30) * 0.5);
        ctx.fillStyle = 'rgba(220,200,255,' + (0.25 + 0.5 * Math.abs(Math.sin(k * 2 + i))) + ')';
        ctx.fillRect(ex + Math.cos(a2) * rr, ey + Math.sin(a2) * rr, 2, 2);
      }
      // oscuridad en los bordes
      const dg = ctx.createLinearGradient(0, 0, 0, H);
      dg.addColorStop(0, 'rgba(4,2,10,.55)');
      dg.addColorStop(1, 'rgba(4,2,10,.12)');
      ctx.fillStyle = dg; ctx.fillRect(0, 0, W, H);
    } else if (id === 'vendaval') {
      ctx.strokeStyle = 'rgba(190,250,255,.3)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 16; i++) {
        const y = R(i + 5) * H;
        const x = (W - ((k * (900 + R(i) * 700) + R(i + 21) * W * 2) % (W + 220))) + 60;
        const len = 40 + R(i + 44) * 90;
        ctx.beginPath(); ctx.moveTo(x, y);
        ctx.quadraticCurveTo(x + len * 0.5, y - 9, x + len, y - 2);
        ctx.stroke();
      }
      for (let i = 0; i < 7; i++) {                 // escombros girando
        const a2 = k * (1.6 + R(i) * 1.4) + i;
        const rr = (0.16 + R(i + 60) * 0.42) * Math.min(W, H) * 1.5;
        const x = W / 2 + Math.cos(a2) * rr, y = H * 0.55 + Math.sin(a2) * rr * 0.42;
        ctx.save();
        ctx.translate(x, y); ctx.rotate(a2 * 1.7);
        ctx.fillStyle = 'rgba(215,250,255,.55)';
        ctx.fillRect(-4, -1.6, 8, 3.2);
        ctx.restore();
      }
    } else if (id === 'brasas') {
      ctx.globalCompositeOperation = 'lighter';
      for (let i = 0; i < 22; i++) {
        const sp = 60 + R(i) * 110;
        const x = R(i + 12) * W + Math.sin(k * 1.6 + i) * 8;
        const y = H - ((k * sp + R(i + 55) * H) % (H + 40));
        const a2 = 0.25 + 0.55 * Math.abs(Math.sin(k * 3 + i * 1.7));
        ctx.fillStyle = 'rgba(255,' + (110 + Math.round(90 * R(i))) + ',40,' + a2 + ')';
        ctx.beginPath(); ctx.arc(x, y, 1.2 + R(i + 90) * 1.8, 0, 6.283); ctx.fill();
      }
      ctx.globalCompositeOperation = 'source-over';
      const fgl = ctx.createLinearGradient(0, H, 0, H * 0.35);
      fgl.addColorStop(0, 'rgba(255,90,30,.28)');
      fgl.addColorStop(1, 'rgba(255,60,20,0)');
      ctx.fillStyle = fgl; ctx.fillRect(0, 0, W, H);
    } else if (id === 'ceniza') {
      for (let i = 0; i < 34; i++) {
        const sp = 22 + R(i) * 40;
        const x = ((R(i + 14) * (W + 60) + Math.sin(k * 0.9 + i) * 14) % (W + 60)) - 30;
        const y = ((k * sp + R(i + 48) * (H + 40)) % (H + 40)) - 20;
        ctx.fillStyle = 'rgba(190,190,198,' + (0.25 + R(i + 7) * 0.45) + ')';
        ctx.beginPath(); ctx.arc(x, y, 0.9 + R(i + 33) * 1.6, 0, 6.283); ctx.fill();
      }
      const vg3 = ctx.createLinearGradient(0, 0, 0, H);
      vg3.addColorStop(0, 'rgba(120,120,126,.22)');
      vg3.addColorStop(1, 'rgba(80,78,84,.06)');
      ctx.fillStyle = vg3; ctx.fillRect(0, 0, W, H);
    } else {                                        // despejado: destellos
      for (let i = 0; i < 4; i++) {
        const x = W * (0.16 + 0.22 * i) + Math.sin(k * 0.9 + i) * 6;
        const y = H * (0.2 + 0.13 * ((i * 3) % 4)) + Math.cos(k * 0.7 + i) * 5;
        const a = 0.25 + 0.35 * Math.abs(Math.sin(k * 1.6 + i * 2));
        ctx.strokeStyle = 'rgba(255,240,200,' + a + ')'; ctx.lineWidth = 1.4;
        ctx.beginPath(); ctx.moveTo(x - 4, y); ctx.lineTo(x + 4, y);
        ctx.moveTo(x, y - 4); ctx.lineTo(x, y + 4); ctx.stroke();
      }
    }
    ctx.restore();
  }

  /* ---------------- objetos del modelo (espacio de la figura) ---------------- */
  function nyxWeatherProp(ctx, id, k, dead) {
    const INK = '#1c0f26';
    const sway = Math.sin(k * 1.7) * 2;
    if (id === 'calor') {                                    // gafas de sol
      ctx.save();
      for (const sd of [-1, 1]) {
        ctx.beginPath(); ctx.ellipse(sd * 14, -12, 12.4, 8.8, sd * 0.1, 0, 6.283);
        const lg = ctx.createLinearGradient(sd * 14 - 8, -20, sd * 14 + 8, -4);
        lg.addColorStop(0, dead ? 'rgba(90,80,90,.7)' : 'rgba(150,225,255,.55)');
        lg.addColorStop(0.45, dead ? 'rgba(40,32,40,.9)' : 'rgba(26,14,34,.96)');
        lg.addColorStop(1, dead ? 'rgba(60,50,60,.8)' : 'rgba(10,6,16,.98)');
        ctx.fillStyle = lg; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 3.4; ctx.stroke();
        ctx.strokeStyle = dead ? 'rgba(190,180,190,.5)' : 'rgba(255,186,92,.95)';
        ctx.lineWidth = 2.2;
        ctx.beginPath(); ctx.ellipse(sd * 14, -12, 12.4, 8.8, sd * 0.1, 0, 6.283); ctx.stroke();
        ctx.strokeStyle = 'rgba(255,255,255,.85)'; ctx.lineWidth = 2.6; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(sd * 14 - 5.5, -16); ctx.lineTo(sd * 14 + 1.5, -8.5); ctx.stroke();
      }
      ctx.strokeStyle = INK; ctx.lineWidth = 3.4;
      ctx.beginPath(); ctx.moveTo(-2.5, -13); ctx.lineTo(2.5, -13); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(-26, -15); ctx.lineTo(-33, -20); ctx.moveTo(26, -15); ctx.lineTo(33, -20); ctx.stroke();
      ctx.restore();
    } else if (id === 'lluvia') {                             // paraguas
      ctx.save();
      const hx = 38, hy = -46 + sway * 0.35, rad = 43;
      ctx.rotate(-0.12);
      ctx.strokeStyle = '#000'; ctx.lineWidth = 5;
      ctx.beginPath(); ctx.moveTo(52, 46); ctx.lineTo(hx, hy - 4); ctx.stroke();
      ctx.strokeStyle = '#93a9c6'; ctx.lineWidth = 2.2;
      ctx.beginPath(); ctx.moveTo(52, 46); ctx.lineTo(hx, hy - 4); ctx.stroke();
      ctx.beginPath();                                     // copa con festón
      ctx.moveTo(hx - rad, hy);
      ctx.quadraticCurveTo(hx - rad * 0.72, hy - 40, hx, hy - 42);
      ctx.quadraticCurveTo(hx + rad * 0.72, hy - 40, hx + rad, hy);
      for (let i = 3; i >= 0; i--) {
        const x1 = hx - rad + i * (rad / 2), x2 = x1 + rad / 2;
        ctx.quadraticCurveTo((x1 + x2) / 2, hy + 12, x1, hy);
      }
      ctx.closePath();
      const ug = ctx.createLinearGradient(0, hy - 44, 0, hy + 10);
      ug.addColorStop(0, dead ? '#443c4a' : '#3a2450');
      ug.addColorStop(1, dead ? '#171419' : '#0d0816');
      ctx.fillStyle = ug; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3.4; ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(170,150,170,.45)' : 'rgba(255,120,190,.85)';
      ctx.lineWidth = 2;
      for (let i = 1; i < 4; i++) {                        // varillas
        const x = hx - rad + i * (rad / 2);
        ctx.beginPath(); ctx.moveTo(hx, hy - 42);
        ctx.quadraticCurveTo((hx + x) / 2, hy - 24, x, hy); ctx.stroke();
      }
      ctx.strokeStyle = dead ? 'rgba(200,220,235,.35)' : 'rgba(190,225,255,.75)';
      ctx.lineWidth = 1.6;
      ctx.beginPath(); ctx.moveTo(hx - rad, hy); ctx.quadraticCurveTo(hx, hy - 46, hx + rad, hy); ctx.stroke();
      ctx.fillStyle = 'rgba(200,230,255,.75)';             // gotas resbalando
      for (let i = 0; i < 3; i++) {
        const t = ((k * 0.6 + i * 0.33) % 1);
        ctx.beginPath(); ctx.arc(hx - rad + 18 + i * 14, hy + 2 + t * 26, 1.6, 0, 6.283); ctx.fill();
      }
      ctx.restore();
    } else if (id === 'nieve') {                             // bufanda + nieve en las orejas
      ctx.save();
      ctx.beginPath();
      ctx.moveTo(-30, 25); ctx.quadraticCurveTo(0, 38, 30, 25);
      ctx.lineTo(29, 40); ctx.quadraticCurveTo(0, 52, -29, 40); ctx.closePath();
      const bg = ctx.createLinearGradient(0, 24, 0, 52);
      bg.addColorStop(0, dead ? '#7b7180' : '#ff9ec6');
      bg.addColorStop(1, dead ? '#463c4a' : '#b4124f');
      ctx.fillStyle = bg; ctx.fill(); ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.stroke();
      ctx.beginPath();                                       // cola al viento
      ctx.moveTo(-24, 38);
      ctx.bezierCurveTo(-38 + sway, 56, -34 + sway, 74, -20 + sway * 0.6, 86);
      ctx.lineTo(-8, 80);
      ctx.bezierCurveTo(-18, 68, -16, 54, -10, 40);
      ctx.closePath();
      ctx.fillStyle = bg; ctx.fill(); ctx.strokeStyle = INK; ctx.lineWidth = 2.8; ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(200,190,200,.45)' : 'rgba(255,255,255,.7)';
      ctx.lineWidth = 2.2;
      for (let i = 0; i < 3; i++) {                          // rayas de la bufanda
        const y = 29 + i * 5.5;
        ctx.beginPath(); ctx.moveTo(-22, y); ctx.quadraticCurveTo(0, y + 6, 22, y); ctx.stroke();
      }
      ctx.fillStyle = 'rgba(242,250,255,.95)';               // nieve posada
      ctx.beginPath(); ctx.ellipse(-17, -66, 7, 4, -0.2, 0, 6.283); ctx.fill();
      ctx.beginPath(); ctx.ellipse(17, -66, 7, 4, 0.2, 0, 6.283); ctx.fill();
      ctx.beginPath(); ctx.ellipse(-24, -48, 4.5, 2.6, -0.4, 0, 6.283); ctx.fill();
      ctx.restore();
    } else if (id === 'ventisca') {                          // escafandra de ventisca
      ctx.save();
      ctx.beginPath();
      if (ctx.roundRect) ctx.roundRect(-36, -30, 72, 32, 13); else ctx.rect(-36, -30, 72, 32);
      ctx.fillStyle = dead ? '#20242c' : '#0d1220'; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
      for (const sd of [-1, 1]) {
        ctx.beginPath(); ctx.arc(sd * 14, -14, 9.8, 0, 6.283);
        const lg = ctx.createRadialGradient(sd * 14 - 3, -18, 1, sd * 14, -14, 10);
        lg.addColorStop(0, dead ? 'rgba(150,170,190,.5)' : 'rgba(205,240,255,.9)');
        lg.addColorStop(1, dead ? 'rgba(60,70,85,.7)' : 'rgba(50,110,205,.9)');
        ctx.fillStyle = lg; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.6; ctx.stroke();
        ctx.strokeStyle = 'rgba(255,255,255,.6)'; ctx.lineWidth = 1.8;
        ctx.beginPath(); ctx.moveTo(sd * 14 - 5, -19); ctx.lineTo(sd * 14 + 3, -11); ctx.stroke();
      }
      ctx.strokeStyle = dead ? 'rgba(160,150,170,.5)' : 'rgba(140,200,255,.8)';
      ctx.lineWidth = 3;                                     // correa
      ctx.beginPath(); ctx.moveTo(-36, -16); ctx.lineTo(-44, -22); ctx.moveTo(36, -16); ctx.lineTo(44, -22); ctx.stroke();
      ctx.fillStyle = 'rgba(240,250,255,.9)';               // escarcha
      for (const p of [[-30, -28], [-16, -31], [8, -30], [26, -27]]) {
        ctx.beginPath(); ctx.arc(p[0], p[1], 2.6, 0, 6.283); ctx.fill();
      }
      ctx.restore();
    } else if (id === 'tormenta') {                          // pararrayos en el casco
      ctx.save();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 4;
      ctx.beginPath(); ctx.moveTo(0, -48); ctx.lineTo(0, -76); ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(190,180,200,.65)' : '#e0d2ff'; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(0, -48); ctx.lineTo(0, -76); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(-9, -68); ctx.lineTo(9, -68); ctx.stroke();
      const glow = 0.5 + 0.5 * Math.sin(k * 6.2);
      const gg = ctx.createRadialGradient(0, -80, 1, 0, -80, 12);
      gg.addColorStop(0, dead ? 'rgba(210,200,220,.5)' : 'rgba(255,245,170,' + (0.6 + glow * 0.4) + ')');
      gg.addColorStop(1, 'rgba(255,220,120,0)');
      ctx.fillStyle = gg; ctx.beginPath(); ctx.arc(0, -80, 12, 0, 6.283); ctx.fill();
      ctx.fillStyle = dead ? 'rgba(215,205,220,.8)' : 'rgba(255,250,190,.95)';
      ctx.beginPath(); ctx.arc(0, -80, 3.6, 0, 6.283); ctx.fill();
      ctx.strokeStyle = dead ? 'rgba(210,200,220,.55)' : 'rgba(255,240,150,.9)';
      ctx.lineWidth = 1.8;
      ctx.beginPath(); ctx.moveTo(-11, -86); ctx.lineTo(-4, -80); ctx.lineTo(-10, -74); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(11, -86); ctx.lineTo(4, -80); ctx.lineTo(10, -74); ctx.stroke();
      ctx.restore();
    } else if (id === 'eclipse') {                           // corona de eclipse
      ctx.save();
      ctx.translate(0, -46);
      const gl = 0.55 + 0.45 * Math.sin(k * 1.6);
      const rg = ctx.createLinearGradient(0, -34, 0, 12);
      rg.addColorStop(0, dead ? 'rgba(180,170,200,.5)' : 'rgba(245,235,255,' + (0.75 + gl * 0.25) + ')');
      rg.addColorStop(1, 'rgba(150,110,255,0)');
      ctx.strokeStyle = rg; ctx.lineWidth = 5;
      ctx.beginPath(); ctx.arc(0, 0, 34, Math.PI * 0.08, Math.PI * 0.92, true); ctx.stroke();
      ctx.strokeStyle = 'rgba(255,255,255,' + (0.35 + gl * 0.4) + ')'; ctx.lineWidth = 1.6;
      ctx.beginPath(); ctx.arc(0, 0, 40, Math.PI * 0.1, Math.PI * 0.9, true); ctx.stroke();
      ctx.fillStyle = 'rgba(250,245,255,.95)';
      for (let i = -2; i <= 2; i++) {                        // puntas de la corona
        const a2 = Math.PI * (0.5 + i * 0.17);
        const x = Math.cos(a2) * 34, y = -Math.sin(a2) * 34;
        ctx.beginPath(); ctx.arc(x, y, 2.6, 0, 6.283); ctx.fill();
      }
      ctx.restore();
    } else if (id === 'ceniza') {                            // mascarilla de filtro
      ctx.save();
      ctx.beginPath();
      if (ctx.roundRect) ctx.roundRect(-19, 6, 38, 20, 9); else ctx.rect(-19, 6, 38, 20);
      const mg = ctx.createLinearGradient(0, 6, 0, 26);
      mg.addColorStop(0, dead ? '#4a464e' : '#27242c');
      mg.addColorStop(1, dead ? '#2a262c' : '#121016');
      ctx.fillStyle = mg; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 2.8; ctx.stroke();
      for (const sd of [-1, 1]) {                            // cartuchos
        ctx.beginPath(); ctx.arc(sd * 13, 16, 5.2, 0, 6.283);
        ctx.fillStyle = dead ? '#3a3640' : '#1b1820'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2; ctx.stroke();
        ctx.strokeStyle = dead ? 'rgba(180,175,190,.4)' : 'rgba(200,205,215,.55)';
        ctx.lineWidth = 1.2;
        for (let r0 = 1; r0 <= 3; r0++) { ctx.beginPath(); ctx.arc(sd * 13, 16, r0 * 1.6, 0, 6.283); ctx.stroke(); }
      }
      ctx.strokeStyle = 'rgba(190,195,205,.5)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 5; i++) {                          // rejilla
        ctx.beginPath(); ctx.moveTo(-14 + i * 7, 8); ctx.lineTo(-14 + i * 7, 24); ctx.stroke();
      }
      ctx.restore();
    } else if (id === 'viento') {                            // melena al viento
      ctx.save();
      ctx.lineCap = 'round';
      for (let i = 0; i < 4; i++) {
        const y0 = -40 + i * 11 + (i % 2 ? 3 : 0);
        const bend = Math.sin(k * 3.2 + i * 1.3) * 4 + (i % 2 ? 5 : -3);
        const xx = 62 + i * 7;
        const path = () => {
          ctx.beginPath(); ctx.moveTo(34, y0);
          ctx.bezierCurveTo(50, y0 - 9 + bend, xx - 4, y0 - 7 + bend, xx + 12, y0 + 2 + bend);
        };
        ctx.strokeStyle = '#000'; ctx.lineWidth = 6.4 - i * 0.5; path(); ctx.stroke();
        ctx.strokeStyle = dead ? 'rgba(186,172,188,.65)' : (i % 2 ? '#ffc4e2' : '#f79ecb');
        ctx.lineWidth = 3.9 - i * 0.35; path(); ctx.stroke();
      }
      ctx.strokeStyle = dead ? 'rgba(150,135,155,.35)' : 'rgba(217,103,174,.7)';
      ctx.lineWidth = 1.6;
      for (let i = 0; i < 3; i++) {
        const y0 = -30 + i * 14;
        ctx.beginPath(); ctx.moveTo(30, y0);
        ctx.quadraticCurveTo(48, y0 + Math.sin(k * 3.6 + i) * 6, 66, y0 + 12);
        ctx.stroke();
      }
      ctx.restore();
    } else if (id === 'granizo') {                           // costra de hielo + impactos
      ctx.save();
      ctx.beginPath();                                       // costra sobre el casco
      ctx.moveTo(-33, -40);
      for (let i = 0; i <= 6; i++) {
        const x = -33 + i * 11;
        ctx.lineTo(x, -40 - (i % 2 ? 9 : 4));
      }
      ctx.lineTo(33, -40); ctx.lineTo(30, -32); ctx.lineTo(-30, -32);
      ctx.closePath();
      const ig = ctx.createLinearGradient(0, -52, 0, -30);
      ig.addColorStop(0, 'rgba(255,255,255,.98)');
      ig.addColorStop(1, 'rgba(176,226,255,.9)');
      ctx.fillStyle = ig; ctx.fill();
      ctx.strokeStyle = 'rgba(70,150,215,.95)'; ctx.lineWidth = 2; ctx.stroke();
      ctx.fillStyle = 'rgba(214,244,255,.95)';               // carámbanos
      for (let i = 0; i < 5; i++) {
        const x = -26 + i * 13, ln = 8 + (i % 3) * 5;
        ctx.beginPath(); ctx.moveTo(x - 3, -32); ctx.lineTo(x, -32 + ln); ctx.lineTo(x + 3, -32);
        ctx.closePath(); ctx.fill();
      }
      for (let i = 0; i < 3; i++) {                          // piedras rebotando
        const ph = (k * 3.1 + i * 1.7) % 2.4;
        if (ph > 1.1) continue;
        const x = -40 + i * 36, y = -86 + ph * 28;
        ctx.fillStyle = 'rgba(240,252,255,.95)';
        ctx.beginPath(); ctx.arc(x, y, 2.8, 0, 6.283); ctx.fill();
        if (ph > 0.75) {
          ctx.strokeStyle = 'rgba(255,255,255,' + (1.1 - ph) + ')'; ctx.lineWidth = 1.5;
          for (const a of [0, 1.05, 2.1, 3.14, 4.2, 5.25]) {
            ctx.beginPath(); ctx.moveTo(x + Math.cos(a) * 4, y + Math.sin(a) * 4);
            ctx.lineTo(x + Math.cos(a) * 9, y + Math.sin(a) * 9); ctx.stroke();
          }
        }
      }
      ctx.restore();
    }
  }

  // Nyx narra el cambio de música: ella es la que lleva el reloj
  function nyxAnnounceMood(mood) {
    if (!MUS.started) return;
    const kind = mood === 'boss' ? 'moodBoss' : mood === 'final' ? 'moodFinal' : mood === 'race' ? 'moodRace' : 'moodCalm';
    const p = nyxPick(kind);
    NYX.pending = p; NYX.pendingAt = performance.now();  // el vigía aún no existe: se la guardamos
    nyxSay(p.t, p.e);
    nyxLastSay = performance.now();      // acaba de hablar: que no la pise una reacción
  }
  function nyxHeatNow() {
    const r = S && S.run;
    if (r && r.nyxHeat != null) return r.nyxHeat;
    return (S && S.meta && S.meta.nyxHeat) || 0;
  }
  function nyxPick(kind) {
    // v31 · si está picada, de vez en cuando suelta bilis de la buena
    if (kind === 'taunt' || kind === 'punish' || kind === 'combo') {
      const h = nyxHeatNow();
      if (h >= 45 && Math.random() < 0.45) {
        const pool = NYX_LINES[h >= 90 ? 'picadaMax' : 'picada'];
        if (pool && pool.length) return pool[(Math.random() * pool.length) | 0];
      }
    }
    const arr = NYX_LINES[kind] || NYX_LINES.taunt;
    return arr[(Math.random() * arr.length) | 0];
  }
  function nyxLine(kind) { return nyxPick(kind).t; }
  // ---------- trasfondo ----------
  const NYX_LORE = {
    lema: '«Corres en mi circuito. Yo cobro el peaje.»',
    parrafos: [
      'Nadie la vio llegar. Cuando abrieron el garaje de la avenida 13, la máquina de slot cars ya estaba encendida y en la pista daba vueltas un coche sin matrícula que nadie había traído.',
      'Los mecánicos cuentan que Nyx fue la primera piloto que apostó su nombre al asfalto, y que perdió. Desde entonces corre con el casco cerrado: el visor dibuja su pulso en ámbar y su risa en puntos de luz, y se pone rojo cuando se cabrea. Sólo se lo levanta cuando quiere que veas lo que hay debajo. Nadie ha aguantado esa mirada dos veces.',
      'No corre por dinero. Corre para coleccionar motores: cada rival que cae en su ciega deja el suyo colgado de la pared del garaje. Dice que el tuyo todavía huele a nuevo.',
      'Sus reglas son suyas y las cambia cuando se aburre. Si la bates, te deja pasar una carrera. Si le caes bien, te deja intentarlo otra vez.',
    ],
    ficha: [
      ['Apodo', 'La Piloto del Abismo'],
      ['Dorsal', '13'],
      ['Circuito', 'cualquiera donde se apueste algo'],
      ['Motor', 'no tiene: se lo cambia a los rivales'],
      ['Casco', 'visor de pulso: ámbar si se aburre, rojo si se cabrea'],
      ['Sin visor', 'sólo en esta ficha: nadie aguanta esa mirada dos veces'],
      ['Debilidad', 'que la miren a los ojos'],
      ['Lo que quiere', 'tu nombre en su pared'],
    ],
  };
  // ---------- registro de lienzos ----------
  function nyxMount(cvId, state, variant, opts) {
    nyxUnmount(cvId);
    const cv = $(cvId);
    if (!cv || !cv.getContext) return;
    const dims = variant === 'mini' ? [112, 112] : variant === 'set' ? [150, 150]
      : variant === 'eyes' ? [104, 62] : variant === 'hero' ? [360, 270]
      : variant === 'big' ? [420, 320] : [290, 205];
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    cv.width = Math.round(dims[0] * dpr); cv.height = Math.round(dims[1] * dpr);
    cv.style.width = dims[0] + 'px'; cv.style.height = dims[1] + 'px';
    const wxIn = opts && opts.weather;
    const entry = { id: cvId, cv: cv, ctx: cv.getContext('2d'), w: dims[0], h: dims[1], dpr: dpr,
      state: state || 'taunt', variant: variant || 'full', seed: Math.random() * 100, t0: performance.now(),
      intro: false, face: false,
      weather: wxIn ? (typeof wxIn === 'string' ? wxIn : wxIn.id || null) : null };
    if (opts) Object.assign(entry, opts);
    NYX.list.push(entry);
    nyxFrame();
    nyxStart();
  }
  function nyxUnmount(id) {
    if (id) NYX.list = NYX.list.filter((o) => o.id !== id);
    else NYX.list = [];
    if (!NYX.list.length && NYX.raf) { cancelAnimationFrame(NYX.raf); NYX.raf = 0; }
  }
  function nyxSetState(state, id) {
    NYX.list.forEach((o) => { if (!id || o.id === id) o.state = state; });
    nyxFrame();
  }
  function nyxStart() {
    if (NYX.raf || SET.reduce) return;
    const loop = () => {
      NYX.raf = requestAnimationFrame(loop);
      if (!NYX.list.length) { cancelAnimationFrame(NYX.raf); NYX.raf = 0; return; }
      nyxFrame();
    };
    NYX.raf = requestAnimationFrame(loop);
  }
  function nyxFrame() {
    const ms = performance.now();
    // suelta lienzos que ya no están en el documento (overlays que se cerraron)
    if (NYX.list.some((o) => o.cv && o.cv.isConnected === false)) {
      NYX.list = NYX.list.filter((o) => o.cv && o.cv.isConnected !== false);
      if (!NYX.list.length && NYX.raf) { cancelAnimationFrame(NYX.raf); NYX.raf = 0; return; }
    }
    // parpadeo esporádico (rápido: 90 ms)
    if (!NYX.blinkAt) NYX.blinkAt = ms + 2200 + Math.random() * 3000;
    if (ms > NYX.blinkAt && NYX.blinkUntil < ms) { NYX.blinkUntil = ms + 90; NYX.blinkAt = ms + 2400 + Math.random() * 3800; }
    NYX.list.forEach((o) => nyxPaint(o, ms - o.t0, ms));
  }

  /* ---------------- pintor ----------------
     Nyx, waifu-creepy: cara pálida con mentón afilado, ojos grandes de
     depredadora, melena de cable con mechones, cuernos asimétricos, traje
     de piloto con gargantilla y núcleo rojo. El visor sólo aparece cuando
     está caída (modo 'dead'), como chatarra.                            */
  /* ---------------- boca del visor (matriz de puntos) ----------------
     Devuelve fn(fila, col) -> encendido. 4 filas x 7 columnas.        */
  function visorMouth(expr, talking, k) {
    if (expr === 'dead') return () => false;
    if (expr === 'angry') return (r, c) => ((r === 1 || r === 2) && c !== 3) || (r === 0 && (c === 0 || c === 6));
    if (expr === 'shock') return (r, c) => c >= 2 && c <= 4 && (r === 1 || r === 3 || c !== 3);
    if (expr === 'hurt') return (r, c) => (r === 2 && c >= 1 && c <= 5) || (r === 1 && (c === 2 || c === 4));
    if (expr === 'laugh' || (talking && expr !== 'smug' && expr !== 'wink')) {
      const h = 1 + Math.round(Math.abs(Math.sin(k * 13)) * 2);
      return (r, c) => c >= 1 && c <= 5 && r >= 4 - h && r <= 3;
    }
    const row = (expr === 'smug' || expr === 'wink') ? [3, 2, 2, 1, 1, 0, 0] : [1, 2, 3, 3, 3, 2, 1];
    return (r, c) => r === row[c];
  }

  /* ---------------- pintor v14 · TRON ----------------
     Nyx según los conceptos: melena rosa, casco con orejas de gata y
     VISOR DE PULSO (electrocardiograma ámbar como ojos + boca de matriz
     de puntos), heterocromía hipnótica (espiral / estrella rosa),
     colmillos, cuernos de carnero segmentados y traje negro con líneas
     de circuito rojas y violetas.
     Regla de lectura: visor CERRADO = máquina (furiosa, caída, vigía);
     visor LEVANTADO = la cara del demonio. En la cinemática el casco se
     levanta solo: primero el pulso, luego los dientes.
     -------------------------------------------------- */
  function nyxPaint(o, ms, nowMs) {
    const ctx = o.ctx;
    if (!ctx) return;
    const W = o.w, H = o.h, variant = o.variant;
    const full = variant === 'full' || variant === 'hero' || variant === 'big';
    const eyesOnly = variant === 'eyes';
    const k = ms / 1000;
    const talking = nowMs < NYX.talkUntil;
    const exprName = talking && NYX.sayExpr ? NYX.sayExpr : exprFor(o.state);
    const E = NYX_EXPR[exprName] || NYX_EXPR.neutral;
    const dead = exprName === 'dead';
    const faceMode = !!o.face && !E.visor;   // sin visor: sólo en la ficha
    const visorMode = !faceMode || eyesOnly;
    const blink = nowMs < NYX.blinkUntil && !dead;
    NYX.tilt += ((E.tilt + (talking ? Math.sin(k * 9) * 2.4 : 0)) - NYX.tilt) * 0.12;
    const sc = variant === 'big' ? 1.42 : variant === 'hero' ? 1.26 : variant === 'mini' ? 0.52
      : variant === 'set' ? 0.66 : eyesOnly ? 0.5 : 0.9;
    ctx.setTransform(o.dpr, 0, 0, o.dpr, 0, 0);
    ctx.clearRect(0, 0, W, H);
    const cx = W / 2, cy = H * (full ? 0.46 : eyesOnly ? 0.62 : 0.5);
    // v23 · el clima tiñe su aura y le pone modelo
    const WXC = nyxWxCfg(o.weather);
    const AC = (WXC && WXC.aura) || 'rgba(138,0,255,';
    const pulse = 0.5 + 0.5 * Math.sin(k * (visorMode ? 8 : 3.1));
    const breathe = Math.sin(k * 1.9) * 1.4;
    const sway = Math.sin(k * 1.3) * 3 + (talking ? Math.sin(k * 8) * 1.4 : 0);

    // casco: p=0 visor cerrado (por defecto) · p=1 gorra echada atrás (ficha)
    const p = faceMode ? 1 : 0;
    // arranque del visor en la cinemática: plano -> chisporroteo -> pulso
    let bootAmp = 1, bootMouth = true;
    if (o.intro) {
      if (k < 0.85) { bootAmp = 0; bootMouth = false; }
      else if (k < 1.45) {
        bootAmp = (0.35 + 0.65 * Math.abs(Math.sin(k * 25))) * ((k - 0.85) / 0.6);
        bootMouth = Math.sin(k * 18) > -0.3;
      }
    }

    // paleta
    const HAIR_A = dead ? '#c9b6c4' : '#ffc4e2', HAIR_B = dead ? '#77607a' : '#d967ae';
    const HAIR_C = dead ? '#e0d3dd' : '#ffe2f1';
    const SKIN_A = dead ? '#d8ccd6' : '#fff1f6', SKIN_B = dead ? '#9c8b9c' : '#f2c3d9';
    const INK = '#1c0f26';
    const LINE = dead ? 'rgba(150,120,140,.5)' : '#ff2244';
    const VIO = dead ? 'rgba(140,110,150,.5)' : '#c44bff';
    const AMB = dead ? 'rgba(200,190,160,.8)' : '#ffb300';

    // ---------------- aura + partículas ----------------
    const auraR = (eyesOnly ? 40 : 92) * sc + pulse * 9;
    const ag = ctx.createRadialGradient(cx, cy, 6, cx, cy, auraR);
    ag.addColorStop(0, AC + (dead ? 0.08 : 0.24 + pulse * 0.16) + ')');
    ag.addColorStop(0.62, AC + (dead ? 0.05 : 0.11) + ')');
    ag.addColorStop(1, AC + '0)');
    ctx.fillStyle = ag; ctx.beginPath(); ctx.arc(cx, cy, auraR, 0, 6.283); ctx.fill();
    if (!eyesOnly) {
      const nd = full ? 46 : 16;
      for (let i = 0; i < nd; i++) {
        const a2 = (i / nd) * 6.283 + k * 0.35;
        const rr = (48 + ((i * 37 + o.seed) % 34)) * sc;
        ctx.fillStyle = 'rgba(190,90,255,' + (dead ? 0.07 : 0.16 + ((i % 5) * 0.04)) + ')';
        ctx.fillRect(Math.round(cx + Math.cos(a2) * rr), Math.round(cy + Math.sin(a2) * rr * 0.82), 3, 3);
      }
    }
    if (!dead && full) {
      ctx.lineWidth = 3;
      for (let i = 0; i < 6; i++) {
        const yy = cy - 66 * sc + i * (23 * sc);
        const len = (20 + ((i * 13 + Math.floor(k * 60)) % 26)) * sc;
        ctx.strokeStyle = 'rgba(255,0,60,' + (0.14 + pulse * 0.3) + ')';
        ctx.beginPath(); ctx.moveTo(cx - 132 * sc, yy); ctx.lineTo(cx - 132 * sc + len, yy); ctx.stroke();
        ctx.beginPath(); ctx.moveTo(cx + 132 * sc, yy); ctx.lineTo(cx + 132 * sc - len, yy); ctx.stroke();
      }
    }

    ctx.save();
    ctx.translate(cx, cy + breathe * sc);
    ctx.scale(sc, sc);
    ctx.rotate((NYX.tilt * Math.PI) / 180 + Math.sin(k * 0.7) * 0.012);

    // ---------------- estelas de luz (cintas TRON) ----------------
    if (!eyesOnly) {
      for (const sd of [-1, 1]) {
        const ph = k * 2.2 + sd;
        ctx.save();
        ctx.strokeStyle = dead ? 'rgba(150,120,140,.25)' : 'rgba(255,34,68,.5)';
        ctx.lineWidth = 3; ctx.shadowColor = ctx.strokeStyle; ctx.shadowBlur = 8;
        ctx.beginPath();
        ctx.moveTo(sd * 46, 88);
        ctx.bezierCurveTo(sd * 84, 66 + Math.sin(ph) * 6, sd * 98, 20 + Math.cos(ph * 1.3) * 8,
          sd * 106, -26 + Math.sin(ph * 0.8) * 10);
        ctx.stroke();
        ctx.restore();
      }
    }

    // ---------------- melena rosa de fondo ----------------
    if (!eyesOnly) {
      ctx.beginPath();
      ctx.moveTo(-26, -50);
      ctx.bezierCurveTo(-62, -44, -70, 2, -61, 40);
      ctx.lineTo(-66, 54 + sway * 0.4); ctx.lineTo(-53, 50);
      ctx.lineTo(-56, 72 + sway * 0.6); ctx.lineTo(-44, 62);
      ctx.lineTo(-44, 84 + sway); ctx.lineTo(-33, 70);
      ctx.lineTo(-26, 86 + sway); ctx.lineTo(-17, 72);
      ctx.lineTo(16, 72);
      ctx.lineTo(25, 86 + sway); ctx.lineTo(31, 70);
      ctx.lineTo(42, 84 + sway); ctx.lineTo(42, 62);
      ctx.lineTo(54, 72 + sway * 0.6); ctx.lineTo(51, 50);
      ctx.lineTo(64, 54 + sway * 0.4); ctx.lineTo(60, 40);
      ctx.bezierCurveTo(70, 2, 60, -44, 26, -50);
      ctx.closePath();
      const hb = ctx.createLinearGradient(0, -56, 0, 96);
      hb.addColorStop(0, HAIR_C); hb.addColorStop(0.45, HAIR_A); hb.addColorStop(1, HAIR_B);
      ctx.fillStyle = hb; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(90,70,90,.5)' : 'rgba(216,90,160,.55)';
      ctx.lineWidth = 2;
      for (const gx of [-44, -20, 20, 44]) {
        ctx.beginPath(); ctx.moveTo(gx * 0.8, -20);
        ctx.quadraticCurveTo(gx * 1.15, 24, gx + sway * 0.4, 62);
        ctx.stroke();
      }
    }

    // ---------------- traje con líneas de circuito ----------------
    if (!eyesOnly) {
      ctx.fillStyle = faceMode ? SKIN_B : '#171120'; ctx.fillRect(-7, 26, 14, 14);   // cuello
      ctx.beginPath();
      ctx.moveTo(-56, 108);
      ctx.bezierCurveTo(-54, 72, -42, 54, -24, 48);
      ctx.lineTo(24, 48);
      ctx.bezierCurveTo(42, 54, 54, 72, 56, 108);
      ctx.closePath();
      const sg = ctx.createLinearGradient(0, 48, 0, 108);
      sg.addColorStop(0, dead ? '#241d26' : '#241b2e');
      sg.addColorStop(1, '#0a0810');
      ctx.fillStyle = sg; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
      for (const sd of [-1, 1]) {                              // hombreras
        ctx.beginPath();
        ctx.moveTo(sd * 22, 52);
        ctx.bezierCurveTo(sd * 40, 50, sd * 50, 60, sd * 52, 76);
        ctx.lineTo(sd * 40, 80);
        ctx.bezierCurveTo(sd * 36, 64, sd * 30, 58, sd * 20, 58);
        ctx.closePath();
        ctx.fillStyle = dead ? '#1a151c' : '#191320'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.4; ctx.stroke();
        ctx.save();
        ctx.strokeStyle = VIO; ctx.lineWidth = 2; ctx.shadowColor = VIO; ctx.shadowBlur = 7;
        ctx.beginPath(); ctx.arc(sd * 40, 70, 5.5, 0, 6.283); ctx.stroke();
        ctx.restore();
      }
      ctx.save();                                              // circuitos
      ctx.strokeStyle = LINE; ctx.lineWidth = 2; ctx.shadowColor = LINE; ctx.shadowBlur = 8;
      ctx.beginPath();
      ctx.moveTo(0, 56); ctx.lineTo(0, 78);
      ctx.moveTo(0, 64); ctx.lineTo(-13, 70); ctx.lineTo(-13, 92);
      ctx.moveTo(0, 64); ctx.lineTo(13, 70); ctx.lineTo(13, 92);
      ctx.moveTo(-24, 62); ctx.lineTo(-30, 74); ctx.lineTo(-30, 96);
      ctx.moveTo(24, 62); ctx.lineTo(30, 74); ctx.lineTo(30, 96);
      ctx.stroke();
      ctx.restore();
      ctx.save();                                              // carbono del pecho
      ctx.beginPath(); ctx.moveTo(-16, 56); ctx.lineTo(16, 56); ctx.lineTo(20, 98); ctx.lineTo(-20, 98); ctx.closePath();
      ctx.clip();
      ctx.strokeStyle = 'rgba(255,255,255,.06)'; ctx.lineWidth = 1;
      for (let hx = -26; hx < 26; hx += 4) { ctx.beginPath(); ctx.moveTo(hx, 54); ctx.lineTo(hx - 12, 100); ctx.stroke(); }
      ctx.restore();
      ctx.save();                                              // piping violeta
      ctx.strokeStyle = VIO; ctx.lineWidth = 1.6; ctx.shadowColor = VIO; ctx.shadowBlur = 5;
      ctx.beginPath();
      ctx.moveTo(-19, 52); ctx.quadraticCurveTo(-25, 72, -23, 98);
      ctx.moveTo(19, 52); ctx.quadraticCurveTo(25, 72, 23, 98);
      ctx.stroke();
      ctx.restore();
      ctx.save();                                              // núcleo
      const cg = ctx.createRadialGradient(0, 86, 1, 0, 86, 7);
      cg.addColorStop(0, dead ? '#8a7a86' : '#ff8fa5'); cg.addColorStop(1, dead ? '#3a2f38' : '#8a0020');
      ctx.fillStyle = cg; ctx.shadowColor = dead ? 'rgba(150,120,140,.5)' : 'rgba(255,40,80,.9)';
      ctx.shadowBlur = 12;
      ctx.beginPath(); ctx.arc(0, 86, 5.4, 0, 6.283); ctx.fill();
      ctx.restore();
      ctx.beginPath();                                         // cuello alto
      if (ctx.roundRect) ctx.roundRect(-16, 38, 32, 14, 5); else ctx.rect(-16, 38, 32, 14);
      ctx.fillStyle = dead ? '#1c161e' : '#171120'; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
      ctx.strokeStyle = LINE; ctx.lineWidth = 1.4;
      ctx.beginPath(); ctx.moveTo(0, 40); ctx.lineTo(0, 50); ctx.stroke();
    }

    // ---------------- cabeza ----------------
    if (!eyesOnly && p > 0.02) {
      for (const sd of [-1, 1]) {                              // orejas élficas
        ctx.beginPath();
        ctx.moveTo(sd * 30, -4); ctx.lineTo(sd * 45, -13); ctx.lineTo(sd * 31, 8);
        ctx.closePath();
        ctx.fillStyle = SKIN_A; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 2.4; ctx.stroke();
      }
      ctx.beginPath();
      ctx.moveTo(-31, -14);
      ctx.bezierCurveTo(-33, 6, -26, 22, -12, 28);
      ctx.bezierCurveTo(-5, 31, 5, 31, 12, 28);
      ctx.bezierCurveTo(26, 22, 33, 6, 31, -14);
      ctx.bezierCurveTo(30, -34, 18, -44, 0, -44);
      ctx.bezierCurveTo(-18, -44, -30, -34, -31, -14);
      ctx.closePath();
      const fg = ctx.createLinearGradient(0, -44, 0, 30);
      fg.addColorStop(0, SKIN_A); fg.addColorStop(1, SKIN_B);
      ctx.fillStyle = fg; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.stroke();
    }

    // ---------------- cara (heterocromía + colmillos) ----------------
    if (!eyesOnly && p > 0.02) {
      ctx.save(); ctx.globalAlpha = Math.min(1, p);
      const EX = 14.5, EY = -8;
      ctx.strokeStyle = dead ? '#8a7a88' : '#d8699f'; ctx.lineWidth = 2.4; ctx.lineCap = 'round';
      for (const sd of [-1, 1]) {                              // cejas
        ctx.beginPath();
        ctx.moveTo(sd * 7, EY - 12 + (E.brow < 0 ? -E.brow * 0.45 : -E.brow * 0.5));
        ctx.lineTo(sd * 22, EY - 15 + (E.brow > 0 ? -E.brow * 0.35 : E.brow * 0.15));
        ctx.stroke();
      }
      const lid = exprName === 'smug' ? 0.6 : 1;
      for (const sd of [-1, 1]) {
        const ex = sd * EX, ey = EY;
        const wide = E.eye === 'wide' ? 1.22 : 1;
        if (E.eye === 'arc' || (exprName === 'wink' && sd === 1)) {
          ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.lineCap = 'round';
          ctx.beginPath(); ctx.arc(ex, ey + 4, 8.5, Math.PI * 1.15, Math.PI * 1.85); ctx.stroke();
          ctx.beginPath(); ctx.moveTo(ex + sd * 8, ey); ctx.lineTo(ex + sd * 12, ey - 3); ctx.stroke();
          continue;
        }
        const rh = 9.5 * wide * (blink ? 0.12 : lid);
        ctx.beginPath(); ctx.ellipse(ex, ey, 8.6 * wide, rh, 0, 0, 6.283);
        ctx.fillStyle = '#fff6fb'; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 2.6; ctx.stroke();
        if (rh > 2.2) {
          ctx.save();
          ctx.beginPath(); ctx.ellipse(ex, ey, 8.6 * wide, rh, 0, 0, 6.283); ctx.clip();
          if (sd === -1) {
            // ojo hipnótico: espiral girando
            const spin = k * (E.eye === 'wide' ? 5 : 1.6);
            ctx.strokeStyle = dead ? '#6f5f70' : '#241238'; ctx.lineWidth = 2.1;
            ctx.beginPath();
            for (let a = 0; a < 6.283 * 2.35; a += 0.22) {
              const rr = 0.8 + a * 1.15;
              const xx = ex + Math.cos(a + spin) * rr;
              const yy = ey + Math.sin(a + spin) * rr * 0.92;
              if (a === 0) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy);
            }
            ctx.stroke();
          } else {
            // iris rosa con pupila de estrella
            const ig = ctx.createRadialGradient(ex, ey, 1, ex, ey, 8);
            ig.addColorStop(0, dead ? '#9c8b9c' : '#ff8fc0');
            ig.addColorStop(1, dead ? '#5c4c5c' : '#c2186b');
            ctx.fillStyle = ig;
            ctx.beginPath(); ctx.arc(ex, ey, 7.4 * (E.eye === 'wide' ? 0.82 : 1), 0, 6.283); ctx.fill();
            const pr = E.eye === 'wide' ? 3.4 : 4.6;
            ctx.fillStyle = dead ? '#2f2530' : '#33081f';
            ctx.beginPath();
            ctx.moveTo(ex, ey - pr * 1.5); ctx.quadraticCurveTo(ex + 1.2, ey - 1.2, ex + pr * 1.5, ey);
            ctx.quadraticCurveTo(ex + 1.2, ey + 1.2, ex, ey + pr * 1.5);
            ctx.quadraticCurveTo(ex - 1.2, ey + 1.2, ex - pr * 1.5, ey);
            ctx.quadraticCurveTo(ex - 1.2, ey - 1.2, ex, ey - pr * 1.5);
            ctx.fill();
            ctx.fillStyle = 'rgba(255,255,255,.95)';
            ctx.beginPath(); ctx.arc(ex - 2.4, ey - 2.6, 1.5, 0, 6.283); ctx.fill();
          }
          ctx.restore();
        }
        ctx.strokeStyle = INK; ctx.lineWidth = 3.2; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.arc(ex, ey + 1, 9.4 * wide, Math.PI * 1.08, Math.PI * 1.92); ctx.stroke();
        ctx.beginPath(); ctx.moveTo(ex + sd * 8.6, ey - 2.5); ctx.lineTo(ex + sd * 13, ey - 6); ctx.stroke();
        if (lid < 1 && !blink) {
          ctx.strokeStyle = INK; ctx.lineWidth = 2.2;
          ctx.beginPath(); ctx.moveTo(ex - 9 * wide, ey - rh + 0.4); ctx.lineTo(ex + 9 * wide, ey - rh + 0.4); ctx.stroke();
        }
      }
      if (E.blush > 0.02) {
        ctx.fillStyle = 'rgba(255,90,150,' + E.blush + ')';
        for (const sd of [-1, 1]) { ctx.beginPath(); ctx.ellipse(sd * 22, 4, 6.5, 3.4, sd * 0.25, 0, 6.283); ctx.fill(); }
      }
      ctx.strokeStyle = 'rgba(28,15,38,.4)'; ctx.lineWidth = 1.5;   // nariz
      ctx.beginPath(); ctx.moveTo(0, 4); ctx.lineTo(1.6, 7.5); ctx.stroke();
      const my = 16 + (talking ? Math.sin(k * 22) * 0.8 : 0);       // boca
      ctx.strokeStyle = INK; ctx.lineWidth = 2.6; ctx.lineCap = 'round';
      const m = E.mouth;
      if (m === 'open' || (talking && m !== 'smirk')) {
        const oh = 5.5 + (talking ? Math.abs(Math.sin(k * 14)) * 4 : 2);
        ctx.beginPath(); ctx.ellipse(0, my + 2, 8, oh, 0, 0, 6.283);
        ctx.fillStyle = dead ? '#4a3a48' : '#5c0f2c'; ctx.fill(); ctx.stroke();
        ctx.fillStyle = dead ? '#6f5f6c' : '#ff6f9f';
        ctx.beginPath(); ctx.ellipse(0, my + 3 + oh * 0.45, 5, oh * 0.5, 0, 0, 6.283); ctx.fill();
        ctx.fillStyle = '#fff';
        ctx.beginPath(); ctx.moveTo(-5.5, my - 3.4); ctx.lineTo(-3.2, my + 1.6); ctx.lineTo(-1.4, my - 3.2); ctx.closePath(); ctx.fill();
        ctx.beginPath(); ctx.moveTo(5.5, my - 3.4); ctx.lineTo(3.2, my + 1.6); ctx.lineTo(1.4, my - 3.2); ctx.closePath(); ctx.fill();
      } else if (m === 'smirk') {
        ctx.beginPath(); ctx.moveTo(-7, my); ctx.quadraticCurveTo(2, my + 6, 8, my - 2); ctx.stroke();
        ctx.fillStyle = '#fff';
        ctx.beginPath(); ctx.moveTo(6.4, my - 1.4); ctx.lineTo(8.6, my + 3.4); ctx.lineTo(9.4, my - 2.2); ctx.closePath(); ctx.fill();
      } else {
        ctx.beginPath(); ctx.moveTo(-5, my + 1); ctx.quadraticCurveTo(0, my + 3, 5, my + 1); ctx.stroke();
        ctx.fillStyle = '#fff';
        ctx.beginPath(); ctx.moveTo(4, my + 0.6); ctx.lineTo(5.6, my + 4); ctx.lineTo(6.6, my + 0.2); ctx.closePath(); ctx.fill();
      }
      ctx.restore();
    }

    // ---------------- flequillo y mechones ----------------
    if (!eyesOnly) {
      ctx.beginPath();
      ctx.moveTo(-32, -12);
      ctx.bezierCurveTo(-34, -36, -20, -48, 0, -48);
      ctx.bezierCurveTo(20, -48, 34, -36, 32, -12);
      ctx.lineTo(26, -16); ctx.lineTo(22, -6); ctx.lineTo(17, -16);
      ctx.lineTo(12, -8); ctx.lineTo(6, -18); ctx.lineTo(0, -7);
      ctx.lineTo(-6, -18); ctx.lineTo(-12, -8); ctx.lineTo(-17, -16);
      ctx.lineTo(-22, -6); ctx.lineTo(-26, -16);
      ctx.closePath();
      const bg2 = ctx.createLinearGradient(0, -48, 0, -4);
      bg2.addColorStop(0, HAIR_C); bg2.addColorStop(1, HAIR_A);
      ctx.fillStyle = bg2; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 2.6; ctx.stroke();
      for (const sd of [-1, 1]) {
        ctx.beginPath();
        ctx.moveTo(sd * 30, -18);
        ctx.bezierCurveTo(sd * 38, -6, sd * 37, 16, sd * 32, 34 + sway * 0.3);
        ctx.lineTo(sd * 26, 26);
        ctx.bezierCurveTo(sd * 29, 10, sd * 28, -6, sd * 24, -16);
        ctx.closePath();
        ctx.fillStyle = HAIR_A; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 2.4; ctx.stroke();
      }
    }

    // ---------------- cuernos de carnero segmentados ----------------
    {
      for (const sd of [-1, 1]) {
        const pts = [[sd * 28, -32]];
        const q = (a, c, b, n) => {
          for (let i = 1; i <= n; i++) {
            const t2 = i / n, u = 1 - t2;
            pts.push([u * u * a[0] + 2 * u * t2 * c[0] + t2 * t2 * b[0],
              u * u * a[1] + 2 * u * t2 * c[1] + t2 * t2 * b[1]]);
          }
        };
        q([sd * 30, -36], [sd * 62, -44], [sd * 68, -18], 6);
        q([sd * 68, -18], [sd * 72, 8], [sd * 52, 12], 6);
        q([sd * 52, 12], [sd * 40, 14], [sd * 38, 0], 5);
        const hg2 = ctx.createLinearGradient(sd * 30, -36, sd * 52, 12);
        hg2.addColorStop(0, dead ? '#4a3c48' : '#463444');
        hg2.addColorStop(1, dead ? '#1c161c' : '#150e16');
        ctx.lineCap = 'round';
        for (let i = 1; i < pts.length; i++) {                  // sombra
          const w = 13 * (1 - i / pts.length) + 2.5;
          ctx.strokeStyle = 'rgba(0,0,0,.75)'; ctx.lineWidth = w + 3;
          ctx.beginPath(); ctx.moveTo(pts[i - 1][0], pts[i - 1][1]); ctx.lineTo(pts[i][0], pts[i][1]); ctx.stroke();
        }
        for (let i = 1; i < pts.length; i++) {                  // cuerpo
          const w = 13 * (1 - i / pts.length) + 2.5;
          ctx.strokeStyle = hg2; ctx.lineWidth = w;
          ctx.beginPath(); ctx.moveTo(pts[i - 1][0], pts[i - 1][1]); ctx.lineTo(pts[i][0], pts[i][1]); ctx.stroke();
        }
        ctx.strokeStyle = dead ? 'rgba(150,120,140,.45)' : 'rgba(165,120,150,.75)';
        ctx.lineWidth = 1.3;
        for (let i = 2; i < pts.length - 1; i += 2) {           // anillos
          const dx = pts[i + 1][0] - pts[i - 1][0], dy = pts[i + 1][1] - pts[i - 1][1];
          const L = Math.hypot(dx, dy) || 1, nx = -dy / L, ny = dx / L;
          const w = (13 * (1 - i / pts.length) + 2.5) * 0.48;
          ctx.beginPath();
          ctx.moveTo(pts[i][0] + nx * w, pts[i][1] + ny * w);
          ctx.lineTo(pts[i][0] - nx * w, pts[i][1] - ny * w);
          ctx.stroke();
        }
      }
    }

    // ---------------- mano enguantada saludando ----------------
    if (!eyesOnly && variant !== 'mini') {
      const wave = Math.sin(k * (talking ? 9 : 3)) * 0.12;
      ctx.save();
      ctx.lineCap = 'round';
      ctx.strokeStyle = '#000'; ctx.lineWidth = 13;              // antebrazo
      ctx.beginPath(); ctx.moveTo(48, 78); ctx.lineTo(57, 44); ctx.stroke();
      ctx.strokeStyle = dead ? '#241d26' : '#191320'; ctx.lineWidth = 9;
      ctx.beginPath(); ctx.moveTo(48, 78); ctx.lineTo(57, 44); ctx.stroke();
      ctx.save();
      ctx.strokeStyle = LINE; ctx.lineWidth = 1.6; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
      ctx.beginPath(); ctx.moveTo(52.5, 60); ctx.lineTo(59, 57); ctx.stroke();
      ctx.restore();
      ctx.translate(58, 36); ctx.rotate(-0.15 + wave);
      const GLOVE = dead ? '#241d26' : '#1b1424';
      for (let f = 0; f < 5; f++) {                              // dedos
        const a2 = f === 4 ? -0.15 : -2.45 + f * 0.55;
        const ln = f === 4 ? 13 : 17 - Math.abs(f - 1.4) * 2;
        for (const [lw, col] of [[6.6, '#000'], [4.2, GLOVE]]) {
          ctx.lineWidth = lw; ctx.strokeStyle = col;
          ctx.beginPath(); ctx.moveTo(Math.cos(a2) * 6, -2 + Math.sin(a2) * 6);
          ctx.lineTo(Math.cos(a2) * ln, -2 + Math.sin(a2) * ln); ctx.stroke();
        }
      }
      ctx.beginPath(); ctx.ellipse(0, -1, 8, 9, 0, 0, 6.283);    // palma
      ctx.fillStyle = GLOVE; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
      ctx.save();
      ctx.fillStyle = VIO; ctx.shadowColor = VIO; ctx.shadowBlur = 5;
      for (const kd of [[-3, -4], [1, -5], [4, -2]]) { ctx.beginPath(); ctx.arc(kd[0], kd[1], 1.4, 0, 6.283); ctx.fill(); }
      ctx.restore();
      ctx.restore();
    }

    // ---------------- casco + visor de pulso ----------------
    {
      // --- gorra echada atrás (cara visible) ---
      if (p > 0.02 && !eyesOnly) {
        ctx.save(); ctx.globalAlpha = Math.min(1, p);
        ctx.translate(0, -2); ctx.rotate(-0.22); ctx.translate(0, -36); ctx.scale(1.12, 1.12);
        ctx.beginPath();
        ctx.moveTo(-30, 4);
        ctx.bezierCurveTo(-33, -16, -18, -26, 0, -26);
        ctx.bezierCurveTo(18, -26, 33, -16, 30, 4);
        ctx.quadraticCurveTo(0, 12, -30, 4);
        ctx.closePath();
        const cg2 = ctx.createLinearGradient(0, -26, 0, 10);
        cg2.addColorStop(0, dead ? '#2a2430' : '#2b2135');
        cg2.addColorStop(1, '#0b0810');
        ctx.fillStyle = cg2; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
        for (const sd of [-1, 1]) {
          ctx.beginPath();
          ctx.moveTo(sd * 8, -22); ctx.lineTo(sd * 14, -42); ctx.lineTo(sd * 20, -20);
          ctx.closePath();
          ctx.fillStyle = dead ? '#221c26' : '#1b1424'; ctx.fill();
          ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
          ctx.save();
          ctx.strokeStyle = LINE; ctx.lineWidth = 1.6; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
          ctx.beginPath(); ctx.moveTo(sd * 10, -22); ctx.lineTo(sd * 14, -38); ctx.stroke();
          ctx.restore();
        }
        ctx.save();
        ctx.strokeStyle = LINE; ctx.lineWidth = 2; ctx.shadowColor = LINE; ctx.shadowBlur = 8;
        ctx.beginPath();
        ctx.moveTo(-24, -2); ctx.quadraticCurveTo(0, -14, 24, -2);
        ctx.moveTo(0, -24); ctx.lineTo(0, -12);
        ctx.stroke();
        ctx.restore();
        ctx.restore();
      }
      // --- casco cerrado con visor ---
      ctx.save();
      const baseA = eyesOnly ? 1 : Math.max(0, 1 - p);
      ctx.globalAlpha = Math.min(1, baseA + 0.001);
      ctx.translate(0, -6 - p * 10);
      ctx.beginPath();
      ctx.moveTo(-35, 4);
      ctx.bezierCurveTo(-37, -30, -20, -50, 0, -50);
      ctx.bezierCurveTo(20, -50, 37, -30, 35, 4);
      ctx.lineTo(28, 8); ctx.lineTo(-28, 8);
      ctx.closePath();
      const hg = ctx.createLinearGradient(0, -50, 0, 8);
      hg.addColorStop(0, dead ? '#2a2430' : '#2b2135');
      hg.addColorStop(1, '#0b0810');
      ctx.fillStyle = hg; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
      for (const sd of [-1, 1]) {                               // orejas de gata
        ctx.beginPath();
        ctx.moveTo(sd * 8, -46); ctx.lineTo(sd * 17, -70); ctx.lineTo(sd * 24, -42);
        ctx.closePath();
        ctx.fillStyle = dead ? '#221c26' : '#1b1424'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.4; ctx.stroke();
        ctx.save();
        ctx.strokeStyle = LINE; ctx.lineWidth = 1.8; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
        ctx.beginPath(); ctx.moveTo(sd * 10, -46); ctx.lineTo(sd * 17, -66); ctx.stroke();
        ctx.restore();
      }
      ctx.save();                                               // trim rojo
      ctx.strokeStyle = LINE; ctx.lineWidth = 2; ctx.shadowColor = LINE; ctx.shadowBlur = 8;
      ctx.beginPath();
      ctx.moveTo(0, -48); ctx.lineTo(0, -34);
      ctx.moveTo(0, -40); ctx.lineTo(-14, -34); ctx.lineTo(-20, -22);
      ctx.moveTo(0, -40); ctx.lineTo(14, -34); ctx.lineTo(20, -22);
      ctx.stroke();
      ctx.fillStyle = LINE;
      ctx.fillRect(-30, -18, 5, 3); ctx.fillRect(25, -18, 5, 3);
      ctx.restore();
      const va = baseA;
      if (va > 0.02) {
        ctx.save(); ctx.globalAlpha = va;
        ctx.beginPath();
        if (ctx.roundRect) ctx.roundRect(-29, -30, 58, 42, 10); else ctx.rect(-29, -30, 58, 42);
        ctx.fillStyle = '#07060c'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.6; ctx.stroke();
        ctx.save(); ctx.clip();
        ctx.fillStyle = 'rgba(255,190,60,.07)';                 // malla
        for (let yy = -28; yy < 12; yy += 3) for (let xx = -27; xx < 28; xx += 3) ctx.fillRect(xx, yy, 1.2, 1.2);
        const WV = {
          dead:  { amp: 0.14, fq: 0.7, sp: 3,  col: 'rgba(200,190,160,.75)', noise: 0.4 },
          angry: { amp: 2.1,  fq: 2.6, sp: 26, col: '#ff2244' },
          shock: { amp: 1.8,  fq: 1.5, sp: 20, col: '#ffd76a' },
          laugh: { amp: 1.25, fq: 1.7, sp: 15, col: AMB },
          hurt:  { amp: 1.3,  fq: 2.2, sp: 18, col: AMB, noise: 0.9 },
          wink:  { amp: 1.1,  fq: 1.2, sp: 12, col: AMB, winkL: 1 },
          smug:  { amp: 0.75, fq: 0.6, sp: 8,  col: AMB },
          taunt: { amp: 1.15, fq: 1.3, sp: 13, col: AMB },
        }[exprName] || { amp: 1, fq: 1, sp: 11, col: AMB };
        const amp = WV.amp * (blink ? 0.15 : 1) * (talking ? 1.25 : 1) * bootAmp;
        const wcol = WV.col;
        ctx.strokeStyle = wcol; ctx.lineWidth = 2; ctx.shadowColor = wcol; ctx.shadowBlur = 9;
        ctx.beginPath();                                        // pulso (ojos)
        for (let xx = -26; xx <= 26; xx += 1.5) {
          const g1 = Math.exp(-((xx + 13) * (xx + 13)) / 26);
          const g2 = Math.exp(-((xx - 13) * (xx - 13)) / 26);
          const sp = Math.sin(xx * 1.9 * WV.fq + k * WV.sp);
          const yy = -14 + (g1 * (WV.winkL ? 0.12 : 1) + g2) * sp * 7 * amp +
            (WV.noise ? Math.sin(xx * 7 + k * 40) * WV.noise : 0);
          if (xx === -26) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy);
        }
        ctx.stroke();
        const mo = visorMouth(exprName, talking, k);            // boca de puntos
        ctx.shadowBlur = 5; ctx.shadowColor = wcol; ctx.fillStyle = wcol;
        for (let r = 0; r < 4; r++) for (let c = 0; c < 7; c++) {
          if (!bootMouth || !mo(r, c)) continue;
          ctx.globalAlpha = va * (0.6 + 0.4 * Math.sin(k * 7 + c + r));
          ctx.beginPath(); ctx.arc((c - 3) * 3.6, -1 + r * 3.4, 1.25, 0, 6.283); ctx.fill();
        }
        ctx.globalAlpha = va;
        ctx.shadowBlur = 0;                                     // brillo del cristal
        ctx.fillStyle = 'rgba(255,255,255,.05)';
        ctx.beginPath(); ctx.moveTo(-29, -30); ctx.lineTo(6, -30); ctx.lineTo(-14, 12); ctx.lineTo(-29, 12);
        ctx.closePath(); ctx.fill();
        ctx.restore();
        if (dead) {
          ctx.strokeStyle = 'rgba(255,255,255,.5)'; ctx.lineWidth = 1.4;
          ctx.beginPath();
          ctx.moveTo(-16, -28); ctx.lineTo(-8, -14); ctx.lineTo(-14, -2); ctx.lineTo(-4, 10);
          ctx.moveTo(14, -24); ctx.lineTo(6, -8); ctx.lineTo(16, 4);
          ctx.stroke();
        }
        ctx.restore();
      }
      if (va > 0.5 && !eyesOnly) {                              // mentonera
        ctx.beginPath();
        if (ctx.roundRect) ctx.roundRect(-22, 10, 44, 14, 6); else ctx.rect(-22, 10, 44, 14);
        ctx.fillStyle = '#120d18'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
        ctx.save();
        ctx.strokeStyle = LINE; ctx.lineWidth = 1.6; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
        ctx.beginPath(); ctx.moveTo(-14, 17); ctx.lineTo(14, 17); ctx.stroke();
        ctx.restore();
      }
      ctx.restore();
    }

    // v23 · modelo del clima: gafas, paraguas, bufanda, escafandra, hielo…
    if (WXC && WXC.prop && WXC.prop !== 'none' && !eyesOnly) nyxWeatherProp(ctx, o.weather, k, dead);

    ctx.restore();

    // ---------------- glitch de castigo ----------------
    if (exprName === 'angry' && !SET.reduce && full) {
      const gy = Math.floor((k * 110) % 44) - 22;
      try { ctx.drawImage(o.cv, 0, (cy + gy) * o.dpr, o.cv.width, 3 * o.dpr, 3, cy + gy, W - 6, 3); } catch (e) {}
    }
    // ---------------- v23 · el cielo de Nyx ----------------
    if (WXC) {
      if (WXC.tint && WXC.tint !== 'none') {          // tinte sólo sobre la figura
        ctx.save();
        ctx.globalCompositeOperation = 'source-atop';
        ctx.fillStyle = WXC.tint;
        ctx.fillRect(0, 0, W, H);
        ctx.restore();
      }
      if (WXC.air) nyxWeatherAir(ctx, WXC.air, k, W, H, o.seed);
    }
    // ---------------- viñeta ----------------
    const vg2 = ctx.createRadialGradient(cx, cy, (full ? 70 : 32) * sc, cx, cy, (full ? 150 : 60) * sc);
    vg2.addColorStop(0, 'rgba(0,0,0,0)'); vg2.addColorStop(1, 'rgba(3,1,6,0.3)');
    ctx.fillStyle = vg2; ctx.fillRect(0, 0, W, H);
  }

  // ---------- tarjeta heroica (pantalla de jefe) ----------
  function nyxCard(state, boss, goal, ante, wx) {
    const label = { neutral: 'TE ESTÁ MIDIENDO', taunt: 'PROVOCACIÓN', punish: 'CASTIGO', hurt: 'TE HUELE LA SANGRE', defeat: 'CAÍDA', win: 'LA HAS BATIDO' }[state] || 'PROVOCACIÓN';
    const pick = nyxPick(state === 'win' ? 'win' : state === 'punish' ? 'punish' : 'taunt');
    return '<div class="nyxhero ' + state + '">' +
      '<div class="nyxhero-glow"></div>' +
      '<div class="nyxhero-top"><span class="nyxtag">' + (ante ? 'ANTE ' + ante : 'ASFALTO DE NYX') + '</span>' +
      '<span class="nyxhead">DESAFÍO DE NYX</span>' +
      '<span class="nyxtag alt">' + label + '</span></div>' +
      '<div class="nyxhero-body">' +
      '<div class="nyxart"><canvas id="nyxCv" class="nyxcv hero" aria-hidden="true"></canvas></div>' +
      '<div class="nyxpanel">' +
      '<div class="nyxbubble" id="nyxBubble" data-expr="' + pick.e + '">' + pick.t + '</div>' +
      '<div class="nyxname">NYX <span>· LA PILOTO DEL ABISMO</span></div>' +
      (boss ? '<div class="nyxrule"><b>' + boss.nombre + '</b><br>' + boss.desc + '</div>' : '') +
      (wx && wx.extremo ? '<div class="nyxrule wxr"><b>' + wx.icono + ' ' + wx.nombre + '</b><br>' + (wx.mecDesc || wx.desc) + '</div>' : '') +
      (goal ? '<div class="nyxgoal"><span>META</span><b>' + fmt(goal) + '</b></div>' : '') +
      (state === 'punish' ? '<div class="nyxverdict">TE QUEDAS EN EL GARAJE</div>'
        : state === 'win' ? '<div class="nyxverdict ok">PASA. POR AHORA.</div>' : '') +
      '<div class="nyxmeta2">' + (state === 'win' ? 'La has dejado sin réplica. Por eso te mira así.' :
        state === 'punish' ? 'Cada motor de su pared era de alguien que iba a pasar.' :
        'Gana y te deja pasar. Pierde y te quedas en el garaje.') +
      ' <button class="nyxwho" id="btnNyxWho">¿quién es?</button></div>' +
      '</div></div></div>';
  }
  // ---------- decir algo (con emoción) ----------
  function nyxSay(text, expr) {
    NYX.sayExpr = expr || 'taunt';
    NYX.talkUntil = performance.now() + Math.min(4200, 900 + text.length * 45);
    const b = $('nyxBubble');
    if (b) {
      b.textContent = text; b.dataset.expr = NYX.sayExpr;
      b.classList.remove('pop'); void b.offsetWidth; b.classList.add('pop');
    }
    const w = $('nyxWatcherLine');
    if (w) { w.textContent = text; w.classList.remove('pop'); void w.offsetWidth; w.classList.add('pop'); }
    const h = $('nyxHudLine');
    if (h) { h.textContent = text; h.classList.remove('pop'); void h.offsetWidth; h.classList.add('pop'); }
  }
  // ---------- reacciones con freno ----------
  let nyxLastSay = 0, nyxSeen = {}, nyxWhoFrom = null;
  function nyxReact(kind, run) {
    if (!run || !run.boss) return;
    const now = performance.now();
    const gap = (MUS.mood === 'boss' ? 4200 : MUS.mood === 'race' ? 5600 : 8000);
    if (now - nyxLastSay < gap) return;
    const watcher = $('nyxWatch');
    const onCard = $('nyxBubble');
    if (!watcher && !onCard) return;
    let pick = null;
    if (kind === 'combo') {
      if (!nyxSeen.combo) { nyxSeen.combo = 1; pick = nyxPick('combo'); }
      else if (Math.random() < 0.35) pick = nyxPick('combo');
    } else if (kind === 'hurt') {
      if (Math.random() < 0.6) pick = nyxPick('hurt');
    } else {
      const lapsMax = CFG.laps[run.blind.id] || CFG.fuelMax;
      const fuelK = lapsMax ? run.fuel / lapsMax : 1;
      if (fuelK < 0.34 || (run.wear || 0) > 70) { if (Math.random() < 0.75) pick = nyxPick('hurt'); }
      else if (Math.random() < 0.4) pick = nyxPick('taunt');
    }
    if (!pick) return;
    nyxLastSay = now;
    nyxSay(pick.t, pick.e);
    if (watcher) { watcher.classList.remove('pop'); void watcher.offsetWidth; watcher.classList.add('pop'); }
  }
  // ---------- vigía durante la ciega de jefe ----------
  function nyxWatcherMount() {
    const run = S.run;
    if (!run || run.phase !== 'run') { nyxWatcherUnmount(); return; }
    if ($('nyxWatch')) return;
    const mood = MUS.mood || 'race';
    const d = document.createElement('div');
    d.id = 'nyxWatch';
    d.className = 'nyxwatch' + (mood === 'boss' ? ' onboss' : '');
    const fresh = NYX.pending && performance.now() - NYX.pendingAt < 5000 ? NYX.pending : nyxPick('taunt');
    NYX.pending = null;
    d.innerHTML = '<canvas id="nyxEyes" class="nyxeyes" aria-hidden="true"></canvas>' +
      '<div class="nyxw-txt"><b>NYX</b><span id="nyxHudLine">' + fresh.t + '</span>' +
      '<em id="nyxHudBpm">' + Math.round(MUS.tempo) + ' BPM</em></div>';
    document.body.appendChild(d);
    nyxMount('nyxEyes', watcherExpr(mood), 'eyes', { weather: S.run && S.run.weather && S.run.weather.id });
    if (mood === 'boss') document.body.classList.add('bossrun');
  }
  function watcherExpr(mood) {
    return mood === 'boss' ? 'angry' : mood === 'race' ? 'smug' : 'taunt';
  }
  // el vigía cambia de cara y de número cuando cambia el estado
  function nyxWatcherSync() {
    const d = $('nyxWatch');
    if (!d) return;
    const mood = MUS.mood || 'race';
    d.classList.toggle('onboss', mood === 'boss');
    const bpm = $('nyxHudBpm');
    if (bpm) bpm.textContent = Math.round(MUS.tempo) + ' BPM';
    const cv = $('nyxEyes');
    if (cv) { const o = NYX.list.find((x) => x.id === 'nyxEyes'); if (o) o.state = watcherExpr(mood); }
  }
  function nyxWatcherUnmount() {
    const d = $('nyxWatch');
    if (d) d.remove();
    nyxUnmount('nyxEyes');
    document.body.classList.remove('bossrun');
  }
  // ---------- entrada cinematográfica al jefe ----------
  function nyxIntro(cb) {
    const run = S.run;
    if (!run || !run.boss || SET.reduce) { cb(); return; }
    nyxWatcherUnmount(); nyxUnmount();
    const d = document.createElement('div');
    d.id = 'nyxIntro';
    d.className = 'nyxintro';
    d.innerHTML = '<div class="ni-inner">' +
      '<canvas id="niCv" class="ni-cv" aria-hidden="true"></canvas>' +
      '<div class="ni-txt"><div class="ni-k">ANTE ' + (run.ante || 1) + ' · CIEGA DE JEFE</div>' +
      '<div class="ni-t">DESAFÍO DE NYX</div>' +
      '<div class="ni-b">' + run.boss.nombre + ' — ' + run.boss.desc + '</div>' +
      '<div class="ni-g">META <b>' + fmt(run.goal) + '</b></div></div></div>' +
      '<div class="ni-skip">toca para entrar</div>';
    document.body.appendChild(d);
    nyxMount('niCv', 'taunt', 'big', { intro: true });
    sfx('boss');
    let done = false;
    const go = () => {
      if (done) return;
      done = true;
      clearTimeout(t);
      d.classList.add('out');
      nyxUnmount('niCv');
      setTimeout(() => { d.remove(); cb(); }, 260);
    };
    const t = setTimeout(go, 2400);
    d.onclick = go;
  }
  // ---------- ficha de personaje ----------
  function openNyxWho() {
    let h = '<h1>Nyx <span>· la piloto del abismo</span></h1>';
    h += '<div class="nyxwho-top"><canvas id="nyxWhoCv" class="nyxcv big" aria-hidden="true"></canvas>' +
      '<div class="nyxwho-quote">' + NYX_LORE.lema + '<div class="nyxwho-lema">— lo dice en cada salida</div></div></div>';
    h += '<div class="nyxwho-lore">' + NYX_LORE.parrafos.map((x) => '<p>' + x + '</p>').join('') + '</div>';
    h += '<div class="nyxwho-ficha">' + NYX_LORE.ficha.map(([k2, v]) =>
      '<div class="nwf"><span>' + k2 + '</span><b>' + v + '</b></div>').join('') + '</div>';
    h += '<div class="btnrow"><button class="btn small" id="btnNyxTalk">Que hable ▸</button>' +
      '<button class="btn primary" id="btnNyxWhoClose">Volver</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    nyxMount('nyxWhoCv', 'taunt', 'big', { face: true });
    $('btnNyxTalk').onclick = () => {
      const p = nyxPick(['taunt', 'combo', 'hurt', 'hello'][(Math.random() * 4) | 0]);
      nyxSay(p.t, p.e);
      const q = document.querySelector('.nyxwho-quote');
      if (q) { q.textContent = '"' + p.t + '"'; q.classList.remove('pop'); void q.offsetWidth; q.classList.add('pop'); }
      sfx('click');
    };
    $('btnNyxWhoClose').onclick = () => {
      const run = S.run;
      const from = nyxWhoFrom; nyxWhoFrom = null;
      nyxUnmount('nyxWhoCv');
      sfx('click');
      if (from && from !== 'nyx') ovOpen(from);
      else if (run && run.phase === 'run') ovClose();
      else ovOpen(run ? 'pause' : 'setup');
    };
  }
  /* ==================== AUDIO · «LOOP HIPNÓTICO» ====================
     Referencias analizadas:
       · Balatro (main theme): Mi menor, 105 BPM, compases con séptimas e
         inversiones, 98 % diatónico, síncopa suelta, un solo bucle que no
         cambia de sección — hipnosis por repetición y filtro, no por eventos.
       · DEMON'S SHOT (Aiobahn +81 / DEMONDICE, PUKEY GODDESS SHOT TRICK):
         electro con pulso saltarín y actitud canalla; swing en los 16avos.
     De ahí: groove lento con swing, Rhodes con séptimas, bajo de contrabajo
     sincopado, célula melódica de 4 notas que se repite, cinta con wow y
     vinilo de fondo. Nada de estribillos ni hooks nuevos cada 8 compases.
     ============================================================== */
  const MUS = {
    started: false, built: false, bus: null, comp: null, duck: null, padBus: null,
    send: null, sendFb: null, step: 0, bar: 0, next: 0, timer: 0,
    intensity: 0, boss: false, musicOn: SET.music !== false, vol: SET.vol == null ? 0.6 : +SET.vol,
    tempo: 105, baseTempo: 105, bossTempo: 112,
    q: 10, wave: 'sine', acid: 0, swing: 0.16, layer: 1, tone: null,
    mood: 'calm', moodName: 'garaje',
    drone: [], droneG: null, droneF: null, droneLfo: null, droneLfoG: null,
    noise: null, lastBoss: false, lastT: 0,
    section: 'bucle', curVoice: null, prevVoice: null, crackleAt: 0,
  };
  /* ---- armonía: i–VI–iv–V en Mi menor (dos compases por acorde) ---- */
  const CHORDS_LOOP = [
    { name: 'Em7', root: 40, tones: [55, 59, 62, 66] },
    { name: 'Cmaj7', root: 36, tones: [55, 60, 64, 67] },
    { name: 'Am7', root: 45, tones: [57, 60, 64, 67] },
    { name: 'B7', root: 47, tones: [59, 63, 66, 69] },
  ];
  /* ---- jefe: La menor teatral · | Am9 | Fmaj7 | Dm9 | E7(b9) |
     Am9 presenta el centro oscuro, Fmaj7 abre color sin resolver, Dm9 prepara
     la vuelta y E7(b9) mete la tensión antes de caer otra vez en Am.
     (Receta de composición inspirada en «DEMON'S SHOT», no transcripción.) ---- */
  const CHORDS_BOSS = [
    { name: 'Am9', root: 45, tones: [57, 60, 64, 71] },
    { name: 'Fmaj7', root: 41, tones: [53, 57, 60, 64] },
    { name: 'Dm9', root: 38, tones: [50, 53, 57, 64] },
    { name: 'E7(b9)', root: 40, tones: [56, 59, 62, 65] },
  ];
  /* ---- tres estados: garaje (calma) · carrera · jefe ----
     El mismo bucle y los mismos acordes; cambia el reloj y la densidad. */
  const MOODS = {
    calm: { tempo: 105, tone: 4400, label: 'garaje' },
    race: { tempo: 120, tone: 5800, label: 'carrera' },
    // 126 BPM: el tempo del rebote de club. A 126 un compás dura 1,905 s y
    // una frase de 4 compases 7,62 s: lo justo para que el bucle respire.
    boss: { tempo: 126, tone: 6400, label: 'jefe · rebote 126' },
    final: { tempo: 140, tone: 7200, label: 'jefe final · 140' },
  };
  const KICK_PAT = {
    calm: [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0],
    race: [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0],
    boss: [1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1],
  };
  const BRUSH_PAT = {
    calm: [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1],
    race: [0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 1],
    boss: [0, 0, 0, 1, 1, 0, 0, 0, 0, 1, 0, 1, 1, 0, 1, 1],
  };
  // pares [paso, intervalo sobre la fundamental]
  const BASS_PAT = {
    calm: [[0, 0], [3, 7], [6, 0], [8, 0], [11, 7], [14, 12]],
    race: [[0, 0], [2, 0], [3, 7], [6, 12], [8, 0], [10, 0], [11, 7], [14, 12]],
    boss: [[0, 0], [2, 12], [4, 7], [6, 12], [8, 0], [10, 12], [12, 7], [14, 12]],
  };
  const RHODES_PAT = { calm: [4, 10, 14], race: [4, 7, 10, 14], boss: [2, 5, 7, 10, 13, 14] };
  /* ---------- JEFE · el rebote ----------
     Bombo a negras (4x4) · clap en 2 y 4 · hats en contratiempos · bajo plucky
     en los huecos del bombo · stabs cortos fuera de tiempo · chops vocales con
     formantes (Nyx «rapea» sin letra). Densidad por capas, nunca por secciones. */
  const BOSS_KICK = [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0];
  const BOSS_CLAP = [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0];
  const BOSS_HAT  = [0, 0, 0.5, 0, 0, 0, 0.5, 0, 0, 0, 0.5, 0, 0, 0, 0.5, 0.65];
  const BOSS_BASS = [[2, 0], [6, 12], [10, 7], [14, 12]];        // contratiempos: el hueco empuja
  const BOSS_STAB = [0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0];
  const BOSS_VOX = {   // [nota MIDI, vocal] por compás: ritmo de rap, 4 compases de frase
    0: { 6: [69, 'a'], 7: [71, 'e'], 11: [67, 'o'] },
    1: { 2: [64, 'a'], 3: [67, 'a'], 6: [69, 'e'], 10: [71, 'o'], 11: [69, 'o'] },
    2: { 6: [64, 'e'], 15: [71, 'a'] },
    3: { 12: [69, 'a'], 13: [71, 'e'], 14: [74, 'o'] },
  };
  const BOSS_MOTIF = [  // motivo de 3-4 notas, identificable en menos de dos segundos
    { 0: 76, 3: 74, 6: 71, 10: 69 },   // A: sube y cae
    { 0: 69, 4: 71, 8: 72, 12: 74 },   // respuesta ascendente
    { 0: 76, 6: 79, 10: 76 },          // arco
    { 0: 77, 2: 76, 4: 74, 12: 71 },   // B: descendente y nota sostenida
  ];
  const HAT_EVERY = { calm: 2, race: 2, boss: 1 };
  // célula melódica hipnótica (MIDI, Mi menor): se repite casi igual todo el rato
  const MOTIF = [64, null, 67, null, 71, null, 67, null, 64, null, 67, 71, null, 67, null, null];
  const MOTIF_B = [67, null, 69, null, 71, null, 69, null, 67, null, 66, 62, null, 64, null, null];

  function midiHz(n) { return 440 * Math.pow(2, (n - 69) / 12); }
  function noiseBuffer(c) {
    const len = Math.floor(c.sampleRate * 2);
    const buf = c.createBuffer(1, len, c.sampleRate);
    const d = buf.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
    return buf;
  }
  // wow de cinta: un detune lento que desafina un pelín todas las voces
  function wobble(now) { return Math.sin(now * 0.42) * 5 + Math.sin(now * 0.11) * 3; }
  function voicing(chord) {
    const opts = [];
    for (let r = 0; r < 4; r++) opts.push(chord.tones.map((m, i) => (i < r ? m + 12 : m)));
    const prev = MUS.prevVoice;
    let best = opts[0], bestD = Infinity;
    for (const v of opts) {
      const d = prev ? v.reduce((a, m, i) => a + Math.abs(m - prev[i]), 0) : 0;
      if (d < bestD) { bestD = d; best = v; }
    }
    MUS.prevVoice = best.slice();
    return best;
  }
  function chordFor(bar) {
    const prog = MUS.boss ? CHORDS_BOSS : CHORDS_LOOP;
    return prog[bar % 4];
  }

  /* ---------- grafo: se construye UNA vez ---------- */
  function musicBuild() {
    if (MUS.built) return true;
    const c = A.ctx;
    if (!c) return false;
    try {
      MUS.comp = c.createDynamicsCompressor();
      MUS.comp.threshold.value = -14; MUS.comp.knee.value = 22; MUS.comp.ratio.value = 3;
      MUS.comp.attack.value = 0.006; MUS.comp.release.value = 0.22;
      MUS.bus = c.createGain(); MUS.bus.gain.value = 0;
      // color de cinta: el bucle pierde chispa arriba (calidez tipo Balatro)
      MUS.tone = c.createBiquadFilter(); MUS.tone.type = 'lowpass';
      MUS.tone.frequency.value = 5200; MUS.tone.Q.value = 0.6;
      MUS.bus.connect(MUS.tone); MUS.tone.connect(MUS.comp); MUS.comp.connect(A.master);
      MUS.duck = c.createGain(); MUS.duck.gain.value = 1; MUS.duck.connect(MUS.bus);
      MUS.padBus = c.createGain(); MUS.padBus.gain.value = 1; MUS.padBus.connect(MUS.duck);
      // eco corto tipo cinta (compartido: antes se creaba uno por nota)
      MUS.send = c.createDelay(0.6); MUS.send.delayTime.value = 0.28;
      MUS.sendFb = c.createGain(); MUS.sendFb.gain.value = 0.34;
      const wet = c.createGain(); wet.gain.value = 0.4;
      MUS.send.connect(MUS.sendFb); MUS.sendFb.connect(MUS.send);
      MUS.send.connect(wet); wet.connect(MUS.bus);
      MUS.noise = noiseBuffer(c);
      MUS.built = true;
      return true;
    } catch (e) { return false; }
  }
  function droneStart() {
    const c = A.ctx;
    if (!c || MUS.drone.length) return;
    try {
      MUS.droneF = c.createBiquadFilter(); MUS.droneF.type = 'lowpass';
      MUS.droneF.frequency.value = 240; MUS.droneF.Q.value = 4;
      MUS.droneG = c.createGain(); MUS.droneG.gain.value = 0.015;
      MUS.droneLfo = c.createOscillator(); MUS.droneLfo.type = 'sine';
      MUS.droneLfo.frequency.value = 0.16;
      MUS.droneLfoG = c.createGain(); MUS.droneLfoG.gain.value = 180;
      MUS.droneLfo.connect(MUS.droneLfoG); MUS.droneLfoG.connect(MUS.droneF.frequency);
      MUS.droneF.connect(MUS.droneG); MUS.droneG.connect(MUS.bus);
      [82.4, 82.9].forEach((hz) => {
        const o = c.createOscillator();
        o.type = 'sawtooth'; o.frequency.value = hz;
        o.connect(MUS.droneF); o.start(); MUS.drone.push(o);
      });
      MUS.droneLfo.start();
      // cama de vinilo: un bucle de ruido muy filtrado, siempre encendido
      const s = c.createBufferSource();
      s.buffer = MUS.noise; s.loop = true;
      const hp = c.createBiquadFilter(); hp.type = 'highpass'; hp.frequency.value = 900;
      const lp = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 5200;
      const g = c.createGain(); g.gain.value = 0.008;
      s.connect(hp); hp.connect(lp); lp.connect(g); g.connect(MUS.bus);
      s.start();
      MUS.vinyl = s; MUS.vinylG = g;
    } catch (e) {}
  }
  function droneStop() {
    MUS.drone.forEach((o) => { try { o.stop(); o.disconnect(); } catch (e) {} });
    MUS.drone.length = 0;
    try { MUS.droneLfo.stop(); MUS.droneLfo.disconnect(); } catch (e) {}
    try { if (MUS.vinyl) { MUS.vinyl.stop(); MUS.vinyl.disconnect(); MUS.vinyl = null; } } catch (e) {}
    MUS.droneLfo = null; MUS.droneF = null; MUS.droneG = null; MUS.droneLfoG = null;
  }
  function musicInit() {
    if (MUS.started || !A.ctx) return;
    if (!musicBuild()) return;
    try {
      MUS.started = true; MUS.step = 0; MUS.bar = 0;
      MUS.next = A.ctx.currentTime + 0.1;
      MUS.bus.gain.setTargetAtTime(0.24, A.ctx.currentTime, 0.4);
      droneStart();
      clearInterval(MUS.timer);
      MUS.timer = setInterval(musicSchedule, 25);
    } catch (e) { MUS.started = false; }
  }
  function musicStop() {
    if (!MUS.started) return;
    MUS.started = false;
    clearInterval(MUS.timer); MUS.timer = 0;
    try {
      MUS.bus.gain.setTargetAtTime(0, A.ctx.currentTime, 0.15);
      MUS.padBus.gain.setTargetAtTime(0, A.ctx.currentTime, 0.15);
    } catch (e) {}
    setTimeout(() => { droneStop(); try { MUS.padBus.gain.value = 1; } catch (e) {} }, 600);
  }

  /* ---------- instrumentos ---------- */
  function playKick(t) {
    const c = A.ctx;
    const o = c.createOscillator(), g = c.createGain();
    o.type = 'sine';
    o.frequency.setValueAtTime(MUS.boss ? 104 : 88, t);
    o.frequency.exponentialRampToValueAtTime(MUS.boss ? 55 : 38, t + 0.16);
    g.gain.setValueAtTime(MUS.boss ? 0.42 : 0.72, t);
    g.gain.exponentialRampToValueAtTime(0.0008, t + (MUS.boss ? 0.26 : 0.34));
    o.connect(g); g.connect(MUS.bus);
    o.start(t); o.stop(t + 0.36);
    duckPad(t);
  }
  function duckPad(t) {
    if (!MUS.duck) return;
    const g = MUS.duck.gain;
    g.cancelScheduledValues(t);
    g.setValueAtTime(0.6, t);
    g.linearRampToValueAtTime(1, t + 0.2);
  }
  // escobilla: ruido filtrado, cola media, sin chasquido
  function playBrush(t, vel) {
    const c = A.ctx;
    const s = c.createBufferSource(); s.buffer = MUS.noise;
    const bp = c.createBiquadFilter(); bp.type = 'bandpass';
    bp.frequency.value = 1500; bp.Q.value = 0.7;
    const g = c.createGain();
    g.gain.setValueAtTime(0.16 * (vel == null ? 1 : vel), t);
    g.gain.exponentialRampToValueAtTime(0.0008, t + 0.26);
    s.connect(bp); bp.connect(g); g.connect(MUS.bus);
    s.start(t); s.stop(t + 0.28);
  }
  function playShaker(t, accent, mul) {
    const c = A.ctx;
    const s = c.createBufferSource(); s.buffer = MUS.noise;
    const hp = c.createBiquadFilter(); hp.type = 'highpass'; hp.frequency.value = 6400;
    const g = c.createGain();
    g.gain.setValueAtTime((accent ? 0.03 : 0.016) * (mul == null ? 1 : mul), t);
    g.gain.exponentialRampToValueAtTime(0.0004, t + 0.06);
    s.connect(hp); hp.connect(g); g.connect(MUS.bus);
    s.start(t); s.stop(t + 0.08);
  }
  // bajo de contrabajo: cuerpo redondo y poca chispa
  function playUpright(t, midi, dur, vel) {
    const c = A.ctx;
    const o = c.createOscillator(), o2 = c.createOscillator();
    const f = c.createBiquadFilter(), g = c.createGain();
    o.type = 'triangle'; o.frequency.value = midiHz(midi);
    o.detune.value = wobble(t);
    o2.type = 'sine'; o2.frequency.value = midiHz(midi - 12);
    f.type = 'lowpass'; f.frequency.value = 420 + MUS.intensity * 420; f.Q.value = 1.2;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.5 * (vel || 1), t + 0.02);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(f); o2.connect(f); f.connect(g); g.connect(MUS.bus);
    o.start(t); o.stop(t + dur + 0.02); o2.start(t); o2.stop(t + dur + 0.02);
  }
  // Rhodes: seno + armónico, ataque suave y caída larga
  function playRhodes(t, midi, dur, vel) {
    const c = A.ctx;
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.085 * (vel || 1), t + 0.012);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    const f = c.createBiquadFilter(); f.type = 'lowpass';
    f.frequency.value = 1900 + MUS.intensity * 900;
    f.connect(g);
    g.connect(MUS.padBus); g.connect(MUS.send);
    [[0, 1], [12, 0.32], [19, 0.12]].forEach(([oct, amp]) => {
      const o = c.createOscillator();
      o.type = 'sine';
      o.frequency.value = midiHz(midi + oct);
      o.detune.value = wobble(t);
      const gg = c.createGain(); gg.gain.value = amp;
      o.connect(gg); gg.connect(f);
      o.start(t); o.stop(t + dur + 0.02);
    });
  }
  // célula hipnótica: madera/pluck con eco de cinta
  function playMotif(t, midi, dur) {
    const c = A.ctx;
    const o = c.createOscillator(), f = c.createBiquadFilter(), g = c.createGain();
    o.type = 'triangle';
    o.frequency.value = midiHz(midi);
    o.detune.value = wobble(t) * 1.4;
    f.type = 'lowpass'; f.frequency.value = 900 + MUS.intensity * 700;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(MUS.mood === 'boss' || MUS.mood === 'final' ? 0.12 : 0.085, t + 0.014);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(f); f.connect(g);
    g.connect(MUS.bus); g.connect(MUS.send);
    o.start(t); o.stop(t + dur + 0.02);
  }
  /* ---------- instrumentos del jefe ---------- */
  // clap de club: tres ráfagas de ruido filtrado en vez de una escobilla
  function playClap(t, vel) {
    const c = A.ctx;
    for (let i = 0; i < 3; i++) {
      const t0 = t + i * 0.011;
      const s = c.createBufferSource(); s.buffer = MUS.noise;
      const bp = c.createBiquadFilter(); bp.type = 'bandpass';
      bp.frequency.value = 1500 + i * 260; bp.Q.value = 1.1;
      const hp = c.createBiquadFilter(); hp.type = 'highpass'; hp.frequency.value = 700;
      const g = c.createGain();
      g.gain.setValueAtTime(0.0001, t0);
      g.gain.exponentialRampToValueAtTime(0.42 * (vel == null ? 1 : vel) * (i === 0 ? 1 : 0.55), t0 + 0.003);
      g.gain.exponentialRampToValueAtTime(0.0004, t0 + 0.13);
      s.connect(bp); bp.connect(hp); hp.connect(g); g.connect(MUS.bus); g.connect(MUS.send);
      s.start(t0, Math.random() * 1.2, 0.2); s.stop(t0 + 0.18);
    }
  }
  // bajo plucky: saw + subgrave, filtro con envolvente corta y sidechain
  function playPluckBass(t, midi, dur, vel, duck) {
    const c = A.ctx;
    const o = c.createOscillator(), sub = c.createOscillator();
    const f = c.createBiquadFilter(), g = c.createGain();
    o.type = 'sawtooth'; o.frequency.value = midiHz(midi); o.detune.value = wobble(t) * 0.5;
    sub.type = 'sine'; sub.frequency.value = midiHz(midi - 12);
    f.type = 'lowpass'; f.Q.value = 7;
    f.frequency.setValueAtTime(2600, t);
    f.frequency.exponentialRampToValueAtTime(420, t + 0.1);
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.3 * (vel || 1), t + 0.008);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(f); sub.connect(f); f.connect(g); g.connect(MUS.bus);
    o.start(t); o.stop(t + dur + 0.02); sub.start(t); sub.stop(t + dur + 0.02);
    if (duck) duckPad(t);
  }
  // stab: acorde corto y brillante, siempre fuera de tiempo
  function playStab(t, midi, dur) {
    const c = A.ctx;
    const f = c.createBiquadFilter(); f.type = 'bandpass';
    f.frequency.value = 1400 + MUS.intensity * 1100; f.Q.value = 1.5;
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.085, t + 0.006);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    const o = c.createOscillator(); o.type = 'square'; o.frequency.value = midiHz(midi);
    const o2 = c.createOscillator(); o2.type = 'sawtooth';
    o2.frequency.value = midiHz(midi); o2.detune.value = -9;
    o.connect(f); o2.connect(f); f.connect(g);
    g.connect(MUS.padBus); g.connect(MUS.send);   // padBus = ducked por el bombo
    o.start(t); o.stop(t + dur + 0.02); o2.start(t); o2.stop(t + dur + 0.02);
  }
  // chop vocal: saw con tres formantes (a / e / o) → una voz que no dice nada
  const FORMANTS = { a: [800, 1150, 2900], e: [500, 1750, 2600], o: [450, 800, 2700] };
  function playVocalChop(t, midi, vowel, dur) {
    const c = A.ctx;
    const src = c.createOscillator();
    src.type = 'sawtooth';
    src.frequency.setValueAtTime(midiHz(midi), t);
    src.frequency.exponentialRampToValueAtTime(midiHz(midi) * 0.985, t + dur);   // caída de voz
    const out = c.createGain();
    out.gain.setValueAtTime(0.0001, t);
    out.gain.exponentialRampToValueAtTime(0.55, t + 0.012);
    out.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    out.connect(MUS.padBus); out.connect(MUS.send);
    const fm = FORMANTS[vowel] || FORMANTS.a;
    fm.forEach((hz, i) => {
      const bp = c.createBiquadFilter(); bp.type = 'bandpass';
      bp.frequency.value = hz; bp.Q.value = i === 0 ? 6 : 8;
      const gg = c.createGain(); gg.gain.value = i === 0 ? 1 : 0.55;
      src.connect(bp); bp.connect(gg); gg.connect(out);
    });
    src.start(t); src.stop(t + dur + 0.02);
  }
  // acento metálico (ficha / cadena): personalidad, no ruido constante
  function playClank(t) {
    const c = A.ctx;
    [1450, 2237, 3170].forEach((hz, i) => {
      const o = c.createOscillator(); o.type = 'square';
      o.frequency.value = hz * (1 + wobble(t) * 0.002);
      const bp = c.createBiquadFilter(); bp.type = 'bandpass';
      bp.frequency.value = 3200; bp.Q.value = 2;
      const g = c.createGain();
      g.gain.setValueAtTime(0.0001, t);
      g.gain.exponentialRampToValueAtTime(0.05 / (i + 1), t + 0.004);
      g.gain.exponentialRampToValueAtTime(0.0001, t + 0.09);
      o.connect(bp); bp.connect(g); g.connect(MUS.bus); g.connect(MUS.send);
      o.start(t); o.stop(t + 0.11);
    });
  }
  // subida de tensión: ruido barrido hacia arriba al cerrar el bucle
  function playRiser(t, dur, amt) {
    const c = A.ctx;
    const s = c.createBufferSource(); s.buffer = MUS.noise;
    const bp = c.createBiquadFilter(); bp.type = 'bandpass'; bp.Q.value = 1.3;
    bp.frequency.setValueAtTime(700, t);
    bp.frequency.exponentialRampToValueAtTime(5200, t + dur);
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.08 * (amt || 1), t + dur * 0.85);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    s.connect(bp); bp.connect(g); g.connect(MUS.bus);
    s.start(t); s.stop(t + dur + 0.02);
  }
  // chasquido de vinilo suelto, muy bajito
  function playCrackle(t) {
    const c = A.ctx;
    const s = c.createBufferSource(); s.buffer = MUS.noise;
    const hp = c.createBiquadFilter(); hp.type = 'highpass'; hp.frequency.value = 2600;
    const g = c.createGain();
    g.gain.setValueAtTime(0.05, t);
    g.gain.exponentialRampToValueAtTime(0.0004, t + 0.012);
    s.connect(hp); hp.connect(g); g.connect(MUS.bus);
    s.start(t, Math.random() * 1.5, 0.02); s.stop(t + 0.03);
  }

  /* ---------- secuenciador con swing ---------- */
  function stepTime(t, st, spb) {
    // los 16avos impares caen un pelín tarde: el "bounce" de Demon's Shot
    return st % 2 ? t + spb * MUS.swing : t;
  }
  /* ---------- paso del jefe: el rebote ---------- */
  function bossStep(t, tt, st, spb, bar, chord, lay, fin) {
    if (BOSS_KICK[st]) playKick(tt);
    if (BOSS_CLAP[st]) playClap(tt, 1);
    if (bar === 3 && st === 14) playClap(tt, 0.4);              // fantasma antes del drop
    const hv = BOSS_HAT[st];
    if (hv) playShaker(tt, hv > 0.55, 2.6);
    if (lay >= 3 && st % 2 === 1) playShaker(t + spb * 0.14, false, 2.2);   // 16avos solo arriba
    if (lay >= 2 && bar % 2 === 1 && st === 15) playClank(tt);
    // bajo en los huecos del bombo: el contratiempo empuja
    const bs = BOSS_BASS.find((x) => x[0] === st);
    if (bs) playPluckBass(tt, chord.root + bs[1], spb * (bs[1] ? 1.0 : 1.5), 0.95, true);
    // stab corto (el acorde no se sostiene: se golpea)
    if (BOSS_STAB[st]) {
      const v = voicing(chord);
      v.forEach((m, i) => playStab(t + i * 0.007, m, spb * 1.3));
    }
    // chop vocal: ritmo de rap en 4 compases; arriba una octava si aprieta
    const vx = BOSS_VOX[bar % 4][st];
    if (vx) playVocalChop(tt, vx[0] + (lay >= 3 ? 12 : 0), vx[1], spb * 1.15);
    // motivo: 3-4 notas por compás, nunca una melodía larga
    const cell = BOSS_MOTIF[bar % 4];
    if (cell[st] != null) {
      playMotif(tt, cell[st], spb * 2.4);
      if (lay >= 2) playMotif(tt + 0.006, cell[st] + 12, spb * 1.4);
    }
    // respiración: medio compás de subida y el bombo desaparece antes del drop
    if (bar === 3 && st === 8) playRiser(t, spb * 8, fin ? 1.6 : 1.3);
    if (bar % 4 === 0 && st === 0) playClank(t);
  }
  function musicStepAt(t, st, spb) {
    const bar = MUS.bar, chord = chordFor(bar), I = MUS.intensity;
    const M = MUS.mood, MB = M === 'final' ? 'boss' : M;
    MUS.layer = I > 0.62 ? 3 : I > 0.3 ? 2 : 1;
    const tt = stepTime(t, st, spb);
    if (MB === 'boss') { bossStep(t, tt, st, spb, bar, chord, MUS.layer, M === 'final'); return; }
    // --- percusión
    if (KICK_PAT[M][st]) playKick(tt);
    if (BRUSH_PAT[M][st]) playBrush(tt, st === 15 ? 0.45 : 1);
    if (st % HAT_EVERY[M] === 0) playShaker(tt, st % 8 === 0);
    if (Math.random() < 0.012) playCrackle(tt);
    // --- bajo
    const bs = BASS_PAT[M].find((x) => x[0] === st);
    if (bs) {
      const first = bs[0] === 0;
      playUpright(tt, chord.root + bs[1], spb * (first ? 3 : 1.7), first ? 1 : 0.75);
    }
    // --- Rhodes: acorde en los contratiempos, siempre el mismo dibujo
    const rp = RHODES_PAT[M].indexOf(st);
    if (rp >= 0) {
      const v = voicing(chord);
      const vel = st === 14 ? 0.6 : 0.9;
      v.forEach((m, i) => {
        if (i === 3 && MUS.layer < 2) return;
        playRhodes(t + i * 0.012, m, spb * (st === 14 ? 2 : 3.4), vel);
      });
    }
    // --- célula melódica hipnótica
    const cell = (bar % 4 === 3) ? MOTIF_B : MOTIF;
    if (cell[st] != null) {
      playMotif(tt, cell[st], spb * 2.2);
      if (M !== 'calm' && MUS.layer >= 2) playMotif(tt + 0.006, cell[st] + 12, spb * 1.5);
      if (M === 'boss') playMotif(tt, cell[st] - 12, spb * 2.6);
    }
    // --- capa 3: acorde sostenido que rellena el hueco
    if (MUS.layer >= 3 && (st === 0 || st === 8)) {
      voicing(chord).forEach((m) => playRhodes(t, m - 12, spb * 7.6, 0.5));
    }
    // --- tensión al cerrar el bucle (más fuerte en jefe)
    if (bar === 3 && st === 12) playRiser(t, spb * 4, M === 'boss' ? 1.4 : M === 'race' ? 0.8 : 0.4);
  }
  function musicSchedule() {
    if (!MUS.started || !A.ctx) return;
    const c = A.ctx;
    if (c.state !== 'running' || document.hidden) { MUS.next = c.currentTime + 0.06; return; }
    const spb = 60 / MUS.tempo / 4;
    let guard = 0;
    while (MUS.next < c.currentTime + 0.14 && guard++ < 48) {
      musicStepAt(MUS.next, MUS.step, spb);
      MUS.next += spb;
      MUS.step = (MUS.step + 1) % 16;
      if (MUS.step === 0) MUS.bar = (MUS.bar + 1) % 4;
    }
  }
  /* la partida abre el filtro y añade capas; el tempo casi no se mueve
     (un bucle hipnótico no debe acelerarse: cambia el color, no el reloj) */
  function musicUpdate(run) {
    if (!MUS.started) return;
    const nowMs = performance.now();
    if (nowMs - (MUS.lastT || 0) < 120) return;
    MUS.lastT = nowMs;
    // qué música toca: garaje (menús/tienda), carrera o jefe
    const inRun = !!(run && run.phase === 'run' && !S.overlay);
    const mood = !inRun ? 'calm'
      : (run.blind && run.blind.id === 'boss'
        ? ((run.ante || 1) >= (CFG.anteMax || 8) || run.endless ? 'final' : 'boss')
        : 'race');
    if (mood !== MUS.mood) { MUS.mood = mood; MUS.moodName = MOODS[mood].label; nyxAnnounceMood(mood); }
    const boss = mood === 'boss' || mood === 'final';
    MUS.boss = boss;
    let I = 0.2, warm = 0.2, tempoAdd = 0;
    if (run) {
      const cn = combosOf(run).length;
      const spdK = run.speed / CFG.baseSpeed;
      I = 0.24 + cn * 0.06 + Math.max(0, spdK - 1) * 0.16;
      const cm = run.comboMult || 1;
      warm = Math.min(1, cn / 7 + Math.max(0, cm - 1) * 0.12 + Math.max(0, spdK - 1) * 0.25);
      const lapsMax = CFG.laps[run.blind.id] || CFG.fuelMax;
      if (lapsMax && run.fuel != null && run.fuel / lapsMax < 0.34) { I += 0.14; tempoAdd += 2; }
      if (boss) I = Math.max(I, 0.6);
      I = Math.max(0, Math.min(1, I));
    }
    MUS.intensity += (I - MUS.intensity) * 0.05;
    MUS.acid += (warm - MUS.acid) * 0.06;
    const tempoTarget = MOODS[mood].tempo + tempoAdd;
    MUS.tempo += (tempoTarget - MUS.tempo) * (boss ? 0.09 : 0.06);
    MUS.q = 6 + MUS.acid * 6;
    MUS.wave = boss ? 'sawtooth' : 'sine';
    const on = A.on && MUS.musicOn;
    const target = on ? (0.3 + MUS.intensity * 0.22) * (0.4 + MUS.vol * 1.2) : 0;
    try {
      MUS.bus.gain.setTargetAtTime(target, A.ctx.currentTime, 0.3);
      if (MUS.droneG) {
        MUS.droneG.gain.setTargetAtTime(on ? (0.012 + MUS.intensity * 0.02 + (boss ? 0.03 : 0)) : 0, A.ctx.currentTime, 0.6);
        MUS.droneF.frequency.setTargetAtTime(220 + MUS.intensity * 220, A.ctx.currentTime, 0.5);
        MUS.droneLfo.frequency.setTargetAtTime(boss ? 0.24 : 0.16, A.ctx.currentTime, 0.7);
        MUS.droneLfoG.gain.setTargetAtTime(150 + MUS.intensity * 160, A.ctx.currentTime, 0.6);
        if (MUS.tone) MUS.tone.frequency.setTargetAtTime(MOODS[mood].tone + MUS.intensity * 1800, A.ctx.currentTime, 0.8);
      }
      const mn = $('musNow');
      if (mn) mn.textContent = musicLabel();
      if (boss !== MUS.lastBoss) {
        MUS.lastBoss = boss;
        if (boss && on) sfx('boss');
      }
    } catch (e) {}
  }
  function musicLabel() {
    if (!MUS.started) return 'motor apagado';
    return Math.round(MUS.tempo) + ' BPM · ' + MUS.moodName + ' · capa ' + MUS.layer;
  }

  /* ============================ RENDER ============================ */
  const R = {
    cv: null, ctx: null, dpr: 1, w: 1, h: 1,
    bg: null, bgW: 0, bgH: 0,
    track: null, path: null, view: { s: 1, ox: 0, oy: 0 },
    parts: [], MAX: 320,
    rings: [], trail: [], ti: 0,
  };
  const J = { shake: 0, flash: 0, flashCol: '#ffffff', hitstop: 0, aura: 0, psyPulse: 0 };

  function makePool() {
    R.parts.length = 0;
    for (let i = 0; i < R.MAX; i++) R.parts.push({ on: false, x: 0, y: 0, vx: 0, vy: 0, t: 0, life: 1, sz: 3, col: '#fff', type: 0, rot: 0, vr: 0, grav: 0, fade: 1 });
  }
  let pCursor = 0;
  function spawn(type, x, y, o) {
    const p = R.parts[pCursor];
    pCursor = (pCursor + 1) % R.MAX;
    p.on = true; p.x = x; p.y = y;
    p.vx = o.vx || 0; p.vy = o.vy || 0; p.t = 0;
    p.life = o.life || 0.6; p.sz = o.sz || 3;
    p.col = o.col || '#fff'; p.type = type;
    p.rot = o.rot || 0; p.vr = o.vr || 0;
    p.grav = o.grav || 0; p.fade = o.fade == null ? 1 : o.fade;
    return p;
  }
  function burst(x, y, n, col, opt) {
    opt = opt || {};
    n = Math.min(n, 26);
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2, sp = (opt.sp || 90) * (0.35 + Math.random());
      spawn(opt.type == null ? 0 : opt.type, x, y, {
        vx: Math.cos(a) * sp, vy: Math.sin(a) * sp,
        life: (opt.life || 0.55) * (0.6 + Math.random() * 0.8),
        sz: (opt.sz || 3.2) * (0.6 + Math.random() * 0.9),
        col: Array.isArray(col) ? col[(Math.random() * col.length) | 0] : col,
        rot: Math.random() * 6.28, vr: (Math.random() - 0.5) * 14,
        grav: opt.grav == null ? 40 : opt.grav,
      });
    }
  }
  function ring(x, y, col, sz, life) {
    if (R.rings.length > 14) R.rings.shift();
    R.rings.push({ x, y, col: col || '#fff', t: 0, life: life || 0.5, r: sz || 20 });
  }

  // factor de pixelado: 1 = nativo, 2 = pixel doble, 3 = triple (más retro)
  function pixelScale() {
    const px = +SET.pixel || 1;
    return px > 1 ? px : 1;
  }
  // multiplicador de tamaño de letra cuando el lienzo está pixelado
  function pxText() { const k = pixelScale(); return k > 1 ? 1 + (k - 1) * 0.55 : 1; }

  function fitCanvas() {
    const cv = R.cv;
    const rect = cv.getBoundingClientRect();
    const w = Math.max(80, Math.round(rect.width)), h = Math.max(80, Math.round(rect.height));
    const cap = SET.quality === 'low' ? 1 : SET.quality === 'mid' ? 1.5 : 2;
    const px = pixelScale();
    const dpr = Math.max(0.34, Math.min(window.devicePixelRatio || 1, cap) / px);
    if (cv.width === Math.round(w * dpr) && cv.height === Math.round(h * dpr) && R.w === w && R.h === h) return;
    R.w = w; R.h = h; R.dpr = dpr;
    cv.width = Math.round(w * dpr); cv.height = Math.round(h * dpr);
    cv.style.imageRendering = px > 1 ? 'pixelated' : 'auto';
    buildBg();
    R.tlKey = '';                      // el tamaño cambió: la pista se vuelve a cachear
    computeView();
  }
  function computeView() {
    const t = R.track;
    if (!t) return;
    let minx = 1e9, maxx = -1e9, miny = 1e9, maxy = -1e9;
    for (let i = 0; i < t.pts.length; i++) {
      const p = t.pts[i];
      if (p[0] < minx) minx = p[0];
      if (p[0] > maxx) maxx = p[0];
      if (p[1] < miny) miny = p[1];
      if (p[1] > maxy) maxy = p[1];
    }
    const pad = R.w < 520 ? 22 : 34;
    const bw = Math.max(40, maxx - minx), bh = Math.max(40, maxy - miny);
    // en pantallas verticales giramos la pista 90º para aprovechar el alto
    const rot = R.h > R.w * 1.15 ? -Math.PI / 2 : 0;
    const rw = rot ? bh : bw, rh = rot ? bw : bh;
    const s = Math.min((R.w - pad * 2) / rw, (R.h - pad * 2) / rh);
    R.view.s = s;
    R.view.rot = rot;
    R.view.cx = (minx + maxx) / 2;
    R.view.cy = (miny + maxy) / 2;
    R.view.cxs = R.w / 2;
    R.view.cys = R.h / 2;
  }
  // aplica la transformación mundo->pantalla (con dpr)
  function applyViewShift(ctx, sx, sy) {
    const v = R.view, dpr = R.dpr;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.translate(v.cxs * dpr + (sx || 0), v.cys * dpr + (sy || 0));
    if (v.rot) ctx.rotate(v.rot);
    const s = v.s * dpr;
    ctx.scale(s, s);
    ctx.translate(-v.cx, -v.cy);
  }
  function applyView(ctx, shake) {
    const sh = shake || 0;
    const sx = sh ? (Math.random() - 0.5) * sh * R.dpr : 0;
    const sy = sh ? (Math.random() - 0.5) * sh * R.dpr : 0;
    R.shx = sx; R.shy = sy;
    applyViewShift(ctx, sx, sy);
  }

  /* --- v27 · la pista es ESTÁTICA: se dibuja una vez y se reutiliza (1 drawImage
     por frame en lugar de 8 trazos gigantes con lineWidth 50→29) --- */
  function buildTrackLayer() {
    const t = R.track, cv = R.cv;
    if (!t || !cv) return;
    const w = cv.width, h = cv.height;
    const la = t.look || {};
    const key = t.id + '|' + w + 'x' + h + '|' + (la.a || '') + (la.b || '');
    if (R.tlKey === key && R.tl) return;
    if (!R.tl) R.tl = document.createElement('canvas');
    R.tl.width = w; R.tl.height = h;
    const g = R.tl.getContext('2d');
    g.clearRect(0, 0, w, h);
    g.lineJoin = 'round'; g.lineCap = 'round';
    applyViewShift(g, 0, 0);
    g.strokeStyle = 'rgba(0,0,0,0.8)'; g.lineWidth = 50; strokeTrack(g);
    g.strokeStyle = 'rgba(57,255,136,0.30)'; g.lineWidth = 45; strokeTrack(g);
    g.strokeStyle = '#02040a'; g.lineWidth = 41; strokeTrack(g);
    g.strokeStyle = '#13251e'; g.lineWidth = 36; strokeTrack(g);
    g.strokeStyle = '#0a1013'; g.lineWidth = 30; strokeTrack(g);
    g.strokeStyle = 'rgba(57,255,136,0.06)'; g.lineWidth = 22; strokeTrack(g);
    g.strokeStyle = 'rgba(57,255,136,0.34)'; g.lineWidth = 32; strokeTrack(g);
    g.strokeStyle = '#0a1013'; g.lineWidth = 29.5; strokeTrack(g);
    g.strokeStyle = la.a || '#2b3f60'; g.globalAlpha = 0.75; g.lineWidth = 1.6; strokeTrack(g); g.globalAlpha = 1;
    // línea de meta (también estática)
    const p0 = t.at(0);
    g.save();
    g.translate(p0.x, p0.y); g.rotate(p0.ang);
    const cell = 8;
    for (let r = 0; r < 5; r++) {
      for (let c = 0; c < 2; c++) {
        g.fillStyle = ((r + c) % 2) ? 'rgba(233,238,251,0.85)' : 'rgba(16,26,43,0.9)';
        g.fillRect(-cell + c * cell, -20 + r * cell, cell, cell);
      }
    }
    g.restore();
    R.tlKey = key;
  }
  // pantalla -> mundo
  function toWorld(px, py) {
    const v = R.view;
    let x = (px - v.cxs) / v.s, y = (py - v.cys) / v.s;
    if (v.rot) { const c = Math.cos(-v.rot), sn = Math.sin(-v.rot); const nx = x * c - y * sn, ny = x * sn + y * c; x = nx; y = ny; }
    return { x: x + v.cx, y: y + v.cy };
  }

  /* ==================================================================
     v26 · INMERSIÓN DEL CLIMA
     Cada cielo cambia el FONDO de la pista, añade partículas propias y
     tiene su propia capa de audio procedural (nada de samples, nada de MP3).
     Tres tablas: WX_SKY (fondo), WX_FX (partículas/efectos), WX_AUD (audio).
     ================================================================== */
  const WX_SKY = {
    despejado:  { a: '#08120f', b: '#070b14', c: '#0c0918', g1: 'rgba(57,255,136,0.18)', g2: 'rgba(138,0,255,0.22)', grid: 'rgba(57,255,136,0.05)' },
    lluvia:     { a: '#05101a', b: '#04080f', c: '#08131f', g1: 'rgba(56,132,220,0.26)', g2: 'rgba(46,74,150,0.20)', grid: 'rgba(120,190,255,0.06)' },
    viento:     { a: '#06140f', b: '#050c0c', c: '#08161a', g1: 'rgba(45,212,191,0.20)', g2: 'rgba(30,120,140,0.18)', grid: 'rgba(120,255,230,0.05)' },
    niebla:     { a: '#0d1218', b: '#0a0f15', c: '#10161d', g1: 'rgba(170,190,210,0.20)', g2: 'rgba(120,140,170,0.16)', grid: 'rgba(200,220,240,0.04)' },
    calor:      { a: '#150b06', b: '#0d0705', c: '#1a0c06', g1: 'rgba(255,140,40,0.26)', g2: 'rgba(200,60,20,0.18)', grid: 'rgba(255,180,90,0.06)' },
    tormenta:   { a: '#08101e', b: '#050a13', c: '#0a0f1f', g1: 'rgba(90,110,255,0.24)', g2: 'rgba(150,60,220,0.20)', grid: 'rgba(170,190,255,0.06)' },
    granizo:    { a: '#08131a', b: '#060e15', c: '#0a1822', g1: 'rgba(120,220,255,0.24)', g2: 'rgba(70,140,200,0.18)', grid: 'rgba(190,240,255,0.07)' },
    nieve:      { a: '#0b141c', b: '#090f18', c: '#101a24', g1: 'rgba(200,230,255,0.22)', g2: 'rgba(120,170,220,0.16)', grid: 'rgba(230,245,255,0.06)' },
    ventisca:   { a: '#0a1119', b: '#080d14', c: '#0c141d', g1: 'rgba(180,210,235,0.24)', g2: 'rgba(110,150,190,0.16)', grid: 'rgba(210,230,250,0.05)' },
    tornado:    { a: '#06130f', b: '#050b0d', c: '#07161a', g1: 'rgba(45,212,191,0.24)', g2: 'rgba(20,140,120,0.20)', grid: 'rgba(150,255,235,0.06)' },
    calma:      { a: '#0a0f14', b: '#080c11', c: '#0d1218', g1: 'rgba(190,205,225,0.16)', g2: 'rgba(120,140,170,0.12)', grid: 'rgba(210,225,245,0.04)' },
    acida:      { a: '#0a1206', b: '#070d05', c: '#0d1608', g1: 'rgba(150,220,60,0.26)', g2: 'rgba(90,170,40,0.20)', grid: 'rgba(190,255,110,0.07)' },
    aurora:     { a: '#07131c', b: '#060b16', c: '#0a1420', g1: 'rgba(103,232,249,0.26)', g2: 'rgba(170,110,255,0.22)', grid: 'rgba(180,240,255,0.07)' },
    marea:      { a: '#061420', b: '#050c16', c: '#071a28', g1: 'rgba(56,189,248,0.28)', g2: 'rgba(20,90,160,0.22)', grid: 'rgba(140,225,255,0.06)' },
    eclipse:    { a: '#04060a', b: '#02040a', c: '#060409', g1: 'rgba(90,60,160,0.20)', g2: 'rgba(160,40,120,0.16)', grid: 'rgba(140,140,200,0.04)' },
    vendaval:   { a: '#070f16', b: '#050b12', c: '#08131c', g1: 'rgba(90,160,220,0.20)', g2: 'rgba(60,100,160,0.18)', grid: 'rgba(150,200,255,0.05)' },
    asfalto:    { a: '#160705', b: '#0d0504', c: '#1b0906', g1: 'rgba(255,90,40,0.28)', g2: 'rgba(180,30,20,0.22)', grid: 'rgba(255,140,90,0.06)' },
    supercelula:{ a: '#080a1d', b: '#05060f', c: '#0a0b22', g1: 'rgba(120,110,255,0.28)', g2: 'rgba(90,40,200,0.22)', grid: 'rgba(180,180,255,0.07)' },
    mareanegra: { a: '#04121c', b: '#030a12', c: '#04161f', g1: 'rgba(14,165,233,0.26)', g2: 'rgba(6,60,110,0.24)', grid: 'rgba(120,220,255,0.06)' },
    ceniza:     { a: '#121013', b: '#0b0a0c', c: '#161318', g1: 'rgba(180,170,180,0.20)', g2: 'rgba(120,100,110,0.16)', grid: 'rgba(210,200,210,0.05)' },
  };
  // partículas y efectos de pantalla (todo barato: un puñado de trazos por frame)
  const WX_FX = {
    despejado:  { n: 10, k: 'star', fog: 0, tint: '' },
    lluvia:     { n: 150, k: 'rain', fog: 0.10, tint: 'rgba(40,90,170,0.10)', wet: 1 },
    viento:     { n: 60, k: 'streak', fog: 0.05, tint: 'rgba(30,150,140,0.07)', wind: 1 },
    niebla:     { n: 0, k: '', fog: 0.55, tint: 'rgba(180,195,215,0.10)', blind: 1 },
    calor:      { n: 40, k: 'ember', fog: 0.06, tint: 'rgba(255,120,30,0.10)', haze: 1 },
    tormenta:   { n: 170, k: 'rain', fog: 0.12, tint: 'rgba(60,70,160,0.12)', bolt: 1, boltCol: 'rgba(220,225,255,' },
    granizo:    { n: 130, k: 'hail', fog: 0.08, tint: 'rgba(120,200,240,0.09)' },
    nieve:      { n: 120, k: 'snow', fog: 0.14, tint: 'rgba(200,225,255,0.09)' },
    ventisca:   { n: 170, k: 'snow', fog: 0.34, tint: 'rgba(190,215,240,0.12)', wind: 1 },
    tornado:    { n: 90, k: 'spin', fog: 0.10, tint: 'rgba(40,200,180,0.09)', wind: 1 },
    calma:      { n: 14, k: 'star', fog: 0.04, tint: '' },
    acida:      { n: 130, k: 'rain', fog: 0.14, tint: 'rgba(150,220,60,0.11)', acid: 1 },
    aurora:     { n: 34, k: 'star', fog: 0.06, tint: 'rgba(120,220,255,0.08)', ribbons: 1 },
    marea:      { n: 40, k: 'spray', fog: 0.10, tint: 'rgba(56,189,248,0.10)', water: 1 },
    eclipse:    { n: 26, k: 'star', fog: 0.05, tint: 'rgba(10,6,18,0.34)', dark: 1 },
    vendaval:   { n: 140, k: 'streak', fog: 0.18, tint: 'rgba(90,150,200,0.10)', wind: 1 },
    asfalto:    { n: 60, k: 'ember', fog: 0.12, tint: 'rgba(255,80,30,0.12)', haze: 1 },
    supercelula:{ n: 190, k: 'rain', fog: 0.16, tint: 'rgba(90,90,200,0.14)', bolt: 1, boltCol: 'rgba(235,230,255,' },
    mareanegra: { n: 70, k: 'spray', fog: 0.16, tint: 'rgba(8,60,100,0.16)', water: 1 },
    ceniza:     { n: 110, k: 'ash', fog: 0.20, tint: 'rgba(150,145,150,0.12)' },
  };
  // audio procedural por clima: ruido filtrado + LFOs + eventos (truenos, olas, campanas)
  const WX_AUD = {
    despejado:  { kind: 'air',    gain: 0.05, f: 700 },
    lluvia:     { kind: 'rain',   gain: 0.16, f: 2600 },
    viento:     { kind: 'wind',   gain: 0.15, f: 520, lfo: 0.13, depth: 420 },
    niebla:     { kind: 'hiss',   gain: 0.07, f: 900 },
    calor:      { kind: 'air',    gain: 0.10, f: 420, lfo: 0.07, depth: 180 },
    tormenta:   { kind: 'rain',   gain: 0.18, f: 2200, bolt: 5200 },
    granizo:    { kind: 'hail',   gain: 0.16, f: 3400, ticks: 1 },
    nieve:      { kind: 'hiss',   gain: 0.10, f: 1400 },
    ventisca:   { kind: 'wind',   gain: 0.20, f: 760, lfo: 0.24, depth: 520 },
    tornado:    { kind: 'wind',   gain: 0.22, f: 380, lfo: 0.42, depth: 300 },
    calma:      { kind: 'air',    gain: 0.04, f: 500 },
    acida:      { kind: 'hiss',   gain: 0.14, f: 2400, ticks: 1 },
    aurora:     { kind: 'chime',  gain: 0.12, f: 1800, chime: 2600 },
    marea:      { kind: 'wave',   gain: 0.18, f: 900, lfo: 0.11, depth: 700 },
    eclipse:    { kind: 'drone',  gain: 0.14, f: 90 },
    vendaval:   { kind: 'wind',   gain: 0.20, f: 620, lfo: 0.33, depth: 600 },
    asfalto:    { kind: 'drone',  gain: 0.12, f: 70, ticks: 1 },
    supercelula:{ kind: 'rain',   gain: 0.20, f: 2400, bolt: 3400 },
    mareanegra: { kind: 'wave',   gain: 0.20, f: 620, lfo: 0.09, depth: 520 },
    ceniza:     { kind: 'hiss',   gain: 0.11, f: 1200, ticks: 1 },
  };

  const WXP = { id: null, list: [], w: 0, h: 0, boltAt: 0, boltT: 0, bolts: 0, last: 0 };
  function WXFXDump() { const f = wxFx(WXP.id); return { k: f.k, n: f.n, fog: f.fog || 0, bolt: !!f.bolt, water: !!f.water, tint: f.tint || '' }; }
  function wxSky(id) { return WX_SKY[id] || WX_SKY.despejado; }
  function wxFx(id) { return WX_FX[id] || WX_FX.despejado; }

  function wxSeedParticles(id, w, h) {
    const fx = wxFx(id);
    WXP.id = id; WXP.w = w; WXP.h = h;
    WXP.list = [];
    const n = fx.n || 0;
    for (let i = 0; i < n; i++) WXP.list.push(wxSpawn(fx, w, h, true));
  }
  function wxSpawn(fx, w, h, anywhere) {
    const k = fx.k;
    const r = Math.random;
    const p = { k: k, x: r() * w, y: anywhere ? r() * h : -20 - r() * 60, a: 0.2 + r() * 0.6, s: 0.5 + r() };
    if (k === 'rain') { p.vx = -140 - r() * 90; p.vy = 900 + r() * 700; p.s = 0.6 + r() * 0.8; }
    else if (k === 'hail') { p.vx = -60 - r() * 40; p.vy = 1000 + r() * 500; p.s = 1.2 + r() * 1.8; }
    else if (k === 'snow') { p.vx = -20 - r() * 30; p.vy = 60 + r() * 110; p.s = 1 + r() * 2.2; p.ph = r() * 6.28; }
    else if (k === 'ash') { p.vx = -10 - r() * 25; p.vy = 30 + r() * 70; p.s = 0.8 + r() * 1.6; p.ph = r() * 6.28; }
    else if (k === 'ember') { p.vx = -6 + r() * 12; p.vy = -30 - r() * 70; p.s = 0.8 + r() * 1.6; p.ph = r() * 6.28; }
    else if (k === 'streak') { p.vx = -420 - r() * 520; p.vy = 20 + r() * 90; p.s = 0.5 + r() * 1.1; }
    else if (k === 'spin') { p.ph = r() * 6.28; p.rad = (0.1 + r() * 0.9); p.sp = 0.5 + r() * 1.6; p.y = r() * h; p.x = w * 0.5 + Math.cos(p.ph) * p.rad * w * 0.6; p.vx = 0; p.vy = -40 - r() * 120; }
    else if (k === 'spray') { p.vx = -30 - r() * 60; p.vy = -10 - r() * 30; p.s = 1 + r() * 2; p.ph = r() * 6.28; }
    else { p.vx = 0; p.vy = 0; p.s = 0.8 + r() * 1.6; p.ph = r() * 6.28; }
    return p;
  }
  function wxParticles(dt, w, h) {
    const fx = wxFx(WXP.id);
    const windK = fx.wind ? (1.6 + Math.sin(WXP.last * 0.0007) * 0.9) : 1;
    for (let i = 0; i < WXP.list.length; i++) {
      const p = WXP.list[i];
      p.x += p.vx * windK * dt;
      p.y += p.vy * dt;
      if (p.k === 'spin') {
        p.ph += p.sp * dt * 2;
        p.x = w * 0.5 + Math.cos(p.ph) * p.rad * w * 0.55;
        p.y += p.vy * dt;
      }
      if (p.k === 'snow' || p.k === 'ash' || p.k === 'ember' || p.k === 'spray') p.ph += dt * 2.4;
      const fuera = (p.y > h + 40) || (p.y < -80) || (p.x < -80) || (p.x > w + 80);
      if (fuera) WXP.list[i] = wxSpawn(fx, w, h, false);
    }
  }

  /* --- fondo: capa de cielo (detrás de la pista) --- */
  function wxSkyLayer(ctx, id, now, w, h) {
    const fx = wxFx(id), sk = wxSky(id);
    if (fx.tint) { ctx.fillStyle = fx.tint; ctx.fillRect(0, 0, w, h); }
    if (fx.ribbons) {                                  // aurora: cintas de luz
      for (let b = 0; b < 3; b++) {
        const yy = h * (0.12 + b * 0.1);
        const g = ctx.createLinearGradient(0, yy, w, yy + 30);
        g.addColorStop(0, 'rgba(103,232,249,0)');
        g.addColorStop(0.4, 'rgba(103,232,249,' + (0.10 + b * 0.05) + ')');
        g.addColorStop(0.65, 'rgba(170,110,255,' + (0.10 + b * 0.04) + ')');
        g.addColorStop(1, 'rgba(120,255,210,0)');
        ctx.fillStyle = g;
        ctx.beginPath(); ctx.moveTo(0, yy);
        for (let x = 0; x <= w; x += 16) ctx.lineTo(x, yy + Math.sin(x * 0.012 + now * 0.0006 + b) * (12 + b * 6));
        ctx.lineTo(w, yy + 34); ctx.lineTo(0, yy + 34); ctx.closePath(); ctx.fill();
      }
    }
    if (fx.fog > 0) {                                  // niebla / calima: bandas que se cruzan
      for (let i = 0; i < 3; i++) {
        const y = h * (0.3 + i * 0.2) + Math.sin(now * 0.0004 + i) * 12;
        const g = ctx.createLinearGradient(0, y - 40, 0, y + 40);
        g.addColorStop(0, 'rgba(190,205,225,0)');
        g.addColorStop(0.5, 'rgba(195,210,230,' + (fx.fog * 0.5) + ')');
        g.addColorStop(1, 'rgba(190,205,225,0)');
        ctx.fillStyle = g;
        ctx.fillRect(0, y - 40, w, 80);
      }
    }
    if (fx.haze) {                                     // calor: espejismo ondulante
      ctx.globalAlpha = 0.10 + Math.sin(now * 0.003) * 0.03;
      ctx.strokeStyle = 'rgba(255,170,90,0.6)'; ctx.lineWidth = 2;
      for (let i = 0; i < 5; i++) {
        ctx.beginPath();
        const yy = h * (0.55 + i * 0.09);
        for (let x = 0; x <= w; x += 14) ctx.lineTo(x, yy + Math.sin(x * 0.03 + now * 0.004 + i) * 4);
        ctx.stroke();
      }
      ctx.globalAlpha = 1;
    }
    if (fx.water) {                                    // marea: el agua sube
      const lvl = h * (0.80 + Math.sin(now * 0.0006) * 0.02);
      const dark = id === 'mareanegra';
      const col = dark ? '10,60,95' : '56,189,248';
      const g2 = ctx.createLinearGradient(0, lvl, 0, h);
      g2.addColorStop(0, 'rgba(' + col + ',' + (dark ? 0.46 : 0.30) + ')');
      g2.addColorStop(1, 'rgba(' + col + ',' + (dark ? 0.80 : 0.55) + ')');
      ctx.fillStyle = g2;
      ctx.beginPath(); ctx.moveTo(0, h);
      for (let x = 0; x <= w; x += 10) ctx.lineTo(x, lvl + Math.sin(x * 0.03 + now * 0.002) * 4 + Math.sin(x * 0.008 + now * 0.0007) * 3);
      ctx.lineTo(w, h); ctx.closePath(); ctx.fill();
      ctx.strokeStyle = dark ? 'rgba(120,210,255,0.55)' : 'rgba(190,240,255,0.75)';
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      for (let x = 0; x <= w; x += 10) {
        const y = lvl + Math.sin(x * 0.03 + now * 0.002) * 4;
        if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      }
      ctx.stroke();
    }
    if (fx.dark) {                                     // eclipse: el mundo se apaga
      const g = ctx.createRadialGradient(w * 0.5, h * 0.5, Math.min(w, h) * 0.12, w * 0.5, h * 0.5, Math.max(w, h) * 0.75);
      g.addColorStop(0, 'rgba(2,2,8,0.10)');
      g.addColorStop(1, 'rgba(1,1,5,0.55)');
      ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
    }
    if (fx.wet) {                                      // lluvia: reflejo mojado en el asfalto
      const g = ctx.createLinearGradient(0, h * 0.55, 0, h);
      g.addColorStop(0, 'rgba(120,190,255,0)');
      g.addColorStop(1, 'rgba(120,190,255,0.10)');
      ctx.fillStyle = g; ctx.fillRect(0, 0, w, h);
    }
    return sk;
  }

  /* --- partículas delante de todo + rayo de tormenta --- */
  function wxFrontLayer(ctx, id, now, dt, w, h) {
    const fx = wxFx(id);
    if (WXP.id !== id || !WXP.list.length || WXP.w !== w || WXP.h !== h) {
      WXP.boltAt = 0; WXP.boltT = 0;
      wxSeedParticles(id, w, h);
    }
    wxParticles(dt, w, h);
    ctx.save();
    for (const p of WXP.list) {
      if (p.k === 'rain') {
        ctx.strokeStyle = fx.acid ? 'rgba(170,240,80,' + (0.25 + p.a * 0.5) + ')' : 'rgba(170,215,255,' + (0.18 + p.a * 0.42) + ')';
        ctx.lineWidth = p.s;
        ctx.beginPath(); ctx.moveTo(p.x, p.y); ctx.lineTo(p.x - p.vx * 0.02, p.y - 14 - p.s * 8); ctx.stroke();
      } else if (p.k === 'hail') {
        ctx.fillStyle = 'rgba(225,245,255,' + (0.5 + p.a * 0.4) + ')';
        ctx.beginPath(); ctx.arc(p.x, p.y, p.s, 0, 6.283); ctx.fill();
      } else if (p.k === 'snow') {
        ctx.fillStyle = 'rgba(240,250,255,' + (0.3 + p.a * 0.5) + ')';
        ctx.beginPath(); ctx.arc(p.x + Math.sin(p.ph) * 6, p.y, p.s, 0, 6.283); ctx.fill();
      } else if (p.k === 'ash') {
        ctx.fillStyle = 'rgba(190,185,190,' + (0.2 + p.a * 0.4) + ')';
        ctx.fillRect(p.x + Math.sin(p.ph) * 5, p.y, p.s, p.s);
      } else if (p.k === 'ember') {
        ctx.fillStyle = 'rgba(255,' + (120 + ((p.ph * 40) | 0) % 90) + ',60,' + (0.25 + p.a * 0.5) + ')';
        ctx.beginPath(); ctx.arc(p.x, p.y + Math.sin(p.ph) * 4, p.s * 0.9, 0, 6.283); ctx.fill();
      } else if (p.k === 'streak') {
        ctx.strokeStyle = 'rgba(200,235,255,' + (0.08 + p.a * 0.18) + ')';
        ctx.lineWidth = 1.1;
        ctx.beginPath(); ctx.moveTo(p.x, p.y); ctx.lineTo(p.x + 90 + p.s * 40, p.y + 6); ctx.stroke();
      } else if (p.k === 'spin') {
        ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.ph);
        ctx.fillStyle = 'rgba(160,255,235,' + (0.12 + p.a * 0.3) + ')';
        ctx.fillRect(-p.s * 2, -p.s * 0.4, p.s * 4, p.s * 0.8);
        ctx.restore();
      } else if (p.k === 'spray') {
        ctx.fillStyle = 'rgba(190,240,255,' + (0.16 + p.a * 0.3) + ')';
        ctx.beginPath(); ctx.arc(p.x, p.y + Math.sin(p.ph) * 3, p.s, 0, 6.283); ctx.fill();
      } else {                                          // star
        ctx.fillStyle = 'rgba(220,235,255,' + (0.10 + p.a * 0.22) + ')';
        ctx.fillRect(p.x + Math.sin(p.ph) * 4, p.y, p.s, p.s);
      }
    }
    ctx.restore();

    // rayo: destello + dos columnas de luz, cada 1,6-4 s (nunca dos veces por frame)
    if (fx.bolt) {
      if (!WXP.boltAt) WXP.boltAt = now + 900 + Math.random() * 2200;
      if (now > WXP.boltAt) {
        WXP.boltAt = now + 1500 + Math.random() * 2600;
        WXP.boltT = now + 190;                          // el destello dura ~190 ms
        WXP.bolts++;
        if (typeof wxThunder === 'function') wxThunder(id);
      }
      if (now < WXP.boltT) {
        const k = 1 - (WXP.boltT - now) / 190;
        const col = (fx.boltCol || 'rgba(220,225,255,') + (0.20 * (1 - k) + 0.05) + ')';
        ctx.fillStyle = col; ctx.fillRect(0, 0, w, h);
        ctx.strokeStyle = (fx.boltCol || 'rgba(220,225,255,') + (0.9 * (1 - k)) + ')';
        ctx.lineWidth = 2.4; ctx.shadowColor = col; ctx.shadowBlur = 18;
        for (const bx of [w * (0.22 + k * 0.05), w * (0.74 - k * 0.04)]) {
          ctx.beginPath(); ctx.moveTo(bx, 0);
          ctx.lineTo(bx + 16, h * 0.18); ctx.lineTo(bx + 3, h * 0.24); ctx.lineTo(bx + 22, h * 0.42);
          ctx.stroke();
        }
        ctx.shadowBlur = 0;
      }
    }
  }

  /* ---------------- AUDIO AMBIENTAL POR CLIMA (procedural) ---------------- */
  const WXA = { id: null, nodes: [], noise: null, gain: null, filt: null, lfo: null, tmr: null, boltTmr: null };
  function wxNoiseBuffer() {
    if (WXA.noise || !A.ctx) return WXA.noise;
    const c = A.ctx, len = Math.floor(c.sampleRate * 2);
    const b = c.createBuffer(1, len, c.sampleRate);
    const d = b.getChannelData(0);
    let last = 0;
    for (let i = 0; i < len; i++) {
      const w = Math.random() * 2 - 1;
      last = (last + 0.02 * w) / 1.02;                  // ruido rosa barato
      d[i] = last * 3.2;
    }
    WXA.noise = b;
    return b;
  }
  function wxAudioStop() {
    if (WXA.tmr) { clearInterval(WXA.tmr); WXA.tmr = null; }
    if (WXA.boltTmr) { clearTimeout(WXA.boltTmr); WXA.boltTmr = null; }
    for (const n of WXA.nodes) { try { n.stop ? n.stop() : n.disconnect(); } catch (e) { } }
    WXA.nodes = [];
    WXA.id = null;
  }
  function wxAudioStart(id) {
    if (!A.on) return;
    audioInit();
    if (!A.ctx) return;
    if (WXA.id === id) return;
    wxAudioStop();
    const cfg = WX_AUD[id] || WX_AUD.despejado;
    const c = A.ctx, t = c.currentTime;
    const master = c.createGain();
    master.gain.value = 0;
    master.gain.linearRampToValueAtTime(cfg.gain, t + 1.2);   // entra suave
    master.connect(A.master);
    const filt = c.createBiquadFilter();
    const nodes = [master, filt];
    let src = null;
    if (cfg.kind === 'drone') {                          // dron grave (eclipse, asfalto)
      const o = c.createOscillator(), o2 = c.createOscillator();
      o.type = 'sawtooth'; o2.type = 'sine';
      o.frequency.value = cfg.f; o2.frequency.value = cfg.f * 1.5;
      const lp = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 260;
      o.connect(lp); o2.connect(lp); lp.connect(master);
      o.start(t); o2.start(t);
      nodes.push(o, o2, lp);
      src = o;
    } else {
      const buf = wxNoiseBuffer();
      if (!buf) { try { master.disconnect(); } catch (e) { } return; }
      const s2 = c.createBufferSource();
      s2.buffer = buf; s2.loop = true;
      filt.type = (cfg.kind === 'rain' || cfg.kind === 'hail' || cfg.kind === 'hiss') ? 'bandpass' : 'lowpass';
      filt.frequency.value = cfg.f;
      filt.Q.value = cfg.kind === 'rain' ? 0.7 : (cfg.kind === 'hail' ? 1.4 : 0.9);
      s2.connect(filt); filt.connect(master);
      s2.start(t);
      nodes.push(s2);
      src = s2;
      if (cfg.lfo) {                                     // rachas / olas: el filtro respira
        const lfo = c.createOscillator(), lg = c.createGain();
        lfo.frequency.value = cfg.lfo; lg.gain.value = cfg.depth || 300;
        lfo.connect(lg); lg.connect(filt.frequency);
        lfo.start(t);
        nodes.push(lfo, lg);
        const g2 = c.createGain();                        // y el volumen también
        lfo.connect(g2); g2.gain.value = cfg.gain * 0.5;
        g2.connect(master.gain);
        nodes.push(g2);
      }
    }
    WXA.id = id; WXA.nodes = nodes; WXA.gain = master; WXA.filt = filt;
    if (cfg.bolt) {                                       // truenos a su bola
      const loop = () => {
        if (WXA.id !== id) return;
        wxRumble(0.5 + Math.random() * 0.5);
        WXA.boltTmr = setTimeout(loop, cfg.bolt + Math.random() * 3000);
      };
      WXA.boltTmr = setTimeout(loop, 1200);
    }
    if (cfg.ticks) {                                      // granizo/ácido/ceniza: chasquidos
      let n = 0;
      WXA.tmr = setInterval(() => {
        if (WXA.id !== id || !A.ctx) return;
        if (++n % 2) return;
        wxTick(1100 + Math.random() * 2600, 0.02 + Math.random() * 0.03);
      }, 260);
    }
    if (cfg.chime) {                                      // aurora: campanas lejanas
      WXA.tmr = setInterval(() => {
        if (WXA.id !== id || !A.ctx) return;
        const f = 520 * Math.pow(2, (Math.floor(Math.random() * 7) * 2) / 12);
        beep(f, 1.4, 'sine', 0.10);
        beep(f * 1.5, 1.1, 'sine', 0.05);
      }, cfg.chime);
    }
  }
  function wxTick(freq, vol) {
    if (!A.ctx || !A.on) return;
    const c = A.ctx, t = c.currentTime;
    const o = c.createOscillator(), g = c.createGain();
    o.type = 'square'; o.frequency.value = freq;
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.0001, t + 0.05);
    o.connect(g); g.connect(A.master);
    o.start(t); o.stop(t + 0.06);
  }
  function wxRumble(vol) {                                // trueno / retumbo
    if (!A.ctx || !A.on) return false;
    const c = A.ctx, t = c.currentTime;
    const buf = wxNoiseBuffer();
    if (!buf) return false;
    const s2 = c.createBufferSource(); s2.buffer = buf;
    const lp = c.createBiquadFilter(); lp.type = 'lowpass';
    lp.frequency.setValueAtTime(420, t);
    lp.frequency.exponentialRampToValueAtTime(90, t + 1.1);
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.55 * vol, t + 0.06);
    g.gain.exponentialRampToValueAtTime(0.0001, t + 1.4);
    s2.connect(lp); lp.connect(g); g.connect(A.master);
    s2.start(t); s2.stop(t + 1.5);
    return true;
  }
  function wxThunder(id) { wxRumble(id === 'supercelula' ? 1 : 0.8); }

  // arranca/para la capa según el estado real del juego (barato: se llama en syncFxState y al pausar)
  function wxAudioSync() {
    const run = S.run;
    const want = (run && run.phase === 'run' && !run.paused && !S.overlay && !document.hidden && A.on && run.weather)
      ? run.weather.id : null;
    if (want && WXA.id !== want) wxAudioStart(want);
    else if (!want && WXA.id) wxAudioStop();
  }

  function buildBg() {
    const w = Math.max(1, Math.round(R.w)), h = Math.max(1, Math.round(R.h));
    if (R.bgW === w && R.bgH === h) return;
    R.bgW = w; R.bgH = h;
    if (!R.bg) R.bg = document.createElement('canvas');
    R.bg.width = w; R.bg.height = h;
    const g = R.bg.getContext('2d');
    // --- v26: el cielo del clima tiñe todo el fondo de la pista
    const sky = wxSky(R.bgWx || 'despejado');
    const grd = g.createLinearGradient(0, 0, w * 0.45, h);
    grd.addColorStop(0, sky.a); grd.addColorStop(0.42, sky.b); grd.addColorStop(1, sky.c);
    g.fillStyle = grd; g.fillRect(0, 0, w, h);
    const blobs = [[0.18, 0.04, sky.g1], [0.92, 0.12, sky.g2],
      [0.5, 1.06, sky.g1], [0.5, 0.34, 'rgba(255,0,60,0.04)'],
      [0.02, 0.84, sky.g2]];
    for (const b of blobs) {
      const rg = g.createRadialGradient(w * b[0], h * b[1], 0, w * b[0], h * b[1], Math.max(w, h) * 0.55);
      rg.addColorStop(0, b[2]); rg.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = rg; g.fillRect(0, 0, w, h);
    }
    // rejilla fina
    const step = 36;
    g.strokeStyle = sky.grid || 'rgba(57,255,136,0.05)'; g.lineWidth = 1;
    g.beginPath();
    for (let x = 0; x <= w; x += step) { g.moveTo(x + 0.5, 0); g.lineTo(x + 0.5, h); }
    for (let y = 0; y <= h; y += step) { g.moveTo(0, y + 0.5); g.lineTo(w, y + 0.5); }
    g.stroke();
    // grano del fieltro (determinista)
    let seed = 1337;
    const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
    for (let i = 0; i < 1500; i++) {
      const x = rnd() * w, y = rnd() * h, a = 0.02 + rnd() * 0.03;
      g.fillStyle = 'rgba(255,255,255,' + a.toFixed(3) + ')';
      g.fillRect(x, y, 1, 1);
    }
    // viñeta
    const vg = g.createRadialGradient(w / 2, h * 0.46, Math.min(w, h) * 0.28, w / 2, h * 0.46, Math.max(w, h) * 0.78);
    vg.addColorStop(0, 'rgba(0,0,0,0)'); vg.addColorStop(1, 'rgba(1,2,6,0.82)');
    g.fillStyle = vg; g.fillRect(0, 0, w, h);
  }

  function setTrack(t) {
    R.track = t;
    R.path = null;
    R.tlKey = '';                      // v27: invalida la capa estática de la pista
    if (typeof Path2D !== 'undefined') {
      try {
        const p = new Path2D();
        const pts = t.pts;
        p.moveTo(pts[0][0], pts[0][1]);
        for (let i = 1; i < pts.length; i++) p.lineTo(pts[i][0], pts[i][1]);
        p.closePath();
        R.path = p;
      } catch (e) { R.path = null; }
    }
    computeView();
  }
  // traza la pista (usa Path2D cacheado si existe) y aplica el trazo actual
  function strokeTrack(ctx, stroke) {
    if (R.path) { ctx.stroke(R.path); return; }
    const pts = R.track.pts;
    ctx.beginPath();
    ctx.moveTo(pts[0][0], pts[0][1]);
    for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1]);
    ctx.closePath();
    ctx.stroke();
  }

  /* ---------------- dibujo ---------------- */
  /* --- v27 · CRT DIBUJADO EN EL CANVAS (modo rápido) ---
     Mismo aspecto que las capas CSS, pero sin apilar elementos a pantalla completa
     encima de un lienzo que se repinta 60 veces por segundo (eso es lo que hundía
     los fps). Tres drawImage por frame en lugar de 5 capas compuestas. */
  const CRTC = { glass: null, psy: null, sweep: null, key: '' };
  const CRTFX = { slow: 0 };
  function crtCanvasMode() { return SET.crtfx === 'canvas' && SET.crt !== 'off' && !SET.reduce; }
  function crtBuild(w, h) {
    const key = w + 'x' + h + '|' + (SET.crt || 'soft');
    if (CRTC.key === key && CRTC.glass) return;
    CRTC.key = key;
    const hard = (SET.crt || 'soft') === 'hard';
    // --- cristal: scanlines + aberración cromática + viñeta, todo en una imagen
    if (!CRTC.glass) CRTC.glass = document.createElement('canvas');
    const g = CRTC.glass;
    g.width = w; g.height = h;
    const c = g.getContext('2d');
    c.clearRect(0, 0, w, h);
    const scanA = hard ? 0.22 : 0.11;
    for (let y = 0; y < h; y += 2) {              // scanlines alineadas al píxel
      c.fillStyle = 'rgba(0,0,0,' + scanA + ')';
      c.fillRect(0, y, w, 1);
    }
    const rgb = (x0, col) => {
      const rg = c.createRadialGradient(x0, h * 0.5, 0, x0, h * 0.5, w * 0.62);
      rg.addColorStop(0, col); rg.addColorStop(1, 'rgba(0,0,0,0)');
      c.fillStyle = rg; c.fillRect(0, 0, w, h);
    };
    c.globalAlpha = hard ? 0.18 : 0.14;
    rgb(0, 'rgba(255,40,90,0.9)');
    rgb(w, 'rgba(40,190,255,0.9)');
    c.globalAlpha = 1;
    const vg = c.createRadialGradient(w / 2, h / 2, Math.min(w, h) * 0.30, w / 2, h / 2, Math.max(w, h) * 0.72);
    vg.addColorStop(0, 'rgba(0,0,0,0)');
    vg.addColorStop(1, hard ? 'rgba(2,4,9,0.72)' : 'rgba(2,4,9,0.50)');
    c.fillStyle = vg; c.fillRect(0, 0, w, h);
    // --- lavado de color (psicodelia), imagen pequeña que se rota
    if (!CRTC.psy) CRTC.psy = document.createElement('canvas');
    const pz = CRTC.psy;
    pz.width = 256; pz.height = 256;
    const p2 = pz.getContext('2d');
    const blob = (x, y, col, r) => {
      const rg = p2.createRadialGradient(x, y, 0, x, y, r);
      rg.addColorStop(0, col); rg.addColorStop(1, 'rgba(0,0,0,0)');
      p2.fillStyle = rg; p2.fillRect(0, 0, 256, 256);
    };
    blob(72, 82, 'rgba(255,90,120,0.95)', 150);
    blob(184, 97, 'rgba(120,90,255,0.9)', 155);
    blob(118, 200, 'rgba(60,200,255,0.8)', 155);
    blob(159, 56, 'rgba(90,255,170,0.7)', 145);
    blob(190, 180, 'rgba(255,200,90,0.6)', 130);
    // --- banda rodante
    if (!CRTC.sweep) CRTC.sweep = document.createElement('canvas');
    const sw = CRTC.sweep;
    sw.width = 4; sw.height = Math.max(8, Math.round(h * 0.26));
    const s2 = sw.getContext('2d');
    const lg = s2.createLinearGradient(0, 0, 0, sw.height);
    lg.addColorStop(0, 'rgba(180,225,255,0)');
    lg.addColorStop(0.5, 'rgba(180,225,255,0.055)');
    lg.addColorStop(1, 'rgba(180,225,255,0)');
    s2.fillStyle = lg; s2.fillRect(0, 0, 4, sw.height);
  }
  function drawCRT(ctx, now, h) {
    if (!crtCanvasMode()) return;
    const w = R.cv.width, hh = R.cv.height;
    crtBuild(w, hh);
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    // lavado de color girando (equivale al mix-blend screen del CSS)
    ctx.save();
    ctx.globalCompositeOperation = 'screen';
    ctx.globalAlpha = J.psyPulse > 0 ? 0.13 + J.psyPulse * 0.28 : 0.13;
    ctx.translate(w / 2, hh / 2);
    ctx.rotate(now * 0.000098);                    // una vuelta cada ~64 s
    const sc = Math.max(w, hh) * 1.15 / 256;
    ctx.drawImage(CRTC.psy, -128 * sc, -128 * sc, 256 * sc, 256 * sc);
    ctx.restore();
    // banda rodante
    const sh = CRTC.sweep.height;
    const y = ((now * 0.00042) % 1.4 - 0.3) * hh;
    ctx.globalAlpha = 0.9;
    ctx.drawImage(CRTC.sweep, 0, y, w, sh);
    ctx.globalAlpha = 1;
    // scanlines + aberración + viñeta
    ctx.drawImage(CRTC.glass, 0, 0, w, hh);
  }

  const PERF = { on: false, acc: {}, n: 0, t: 0 };
  function pt(name, t0) { const d = performance.now() - t0; PERF.acc[name] = (PERF.acc[name] || 0) + d; }
  function draw(now) {
    const ctx = R.ctx, t = R.track, run = S.run;
    if (!ctx) return;
    let tMark = PERF.on ? performance.now() : 0;
    fitCanvas();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, R.cv.width, R.cv.height);
    // v26: si cambia el clima, el fondo se repinta con su paleta
    const wid = (run && run.weather && run.weather.id) || 'despejado';
    if (R.bgWx !== wid) { R.bgWx = wid; R.bgW = 0; buildBg(); }
    if (PERF.on) { pt('bg', tMark); tMark = performance.now(); }
    if (R.bg) ctx.drawImage(R.bg, 0, 0, R.cv.width, R.cv.height);
    // cielo del clima (aurora, niebla, agua, eclipse, tinte) detrás de la pista
    const wdt = Math.max(0, Math.min(0.1, WXP.last ? (now - WXP.last) / 1000 : 0.016));
    WXP.last = now;
    wxSkyLayer(ctx, wid, now, R.w, R.h);
    if (PERF.on) { pt('sky', tMark); tMark = performance.now(); }

    const shk = J.shake || 0;
    const sx = shk ? (Math.random() - 0.5) * shk * R.dpr : 0;
    const sy = shk ? (Math.random() - 0.5) * shk * R.dpr : 0;
    R.shx = sx; R.shy = sy;
    if (!t) return;

    // pista estática cacheada en un canvas aparte
    buildTrackLayer();
    if (R.tl) { ctx.setTransform(1, 0, 0, 1, sx, sy); ctx.drawImage(R.tl, 0, 0); }
    if (PERF.on) { pt('track', tMark); tMark = performance.now(); }
    applyViewShift(ctx, sx, sy);

    // línea central animada (lo único de la pista que se mueve)
    const la = t.look || {};
    ctx.lineJoin = 'round'; ctx.lineCap = 'round';
    ctx.save();
    ctx.setLineDash([13, 20]);
    ctx.lineDashOffset = -((now * 0.045) % 33);
    ctx.strokeStyle = la.b || '#7bdff2';
    ctx.globalAlpha = run && run.superLap ? 0.95 : 0.62;
    ctx.lineWidth = 2.6;
    strokeTrack(ctx);
    ctx.restore();

    drawSlots(ctx, run, t);
    if (PERF.on) { pt('slots', tMark); tMark = performance.now(); }
    drawTrail(ctx);
    drawGhosts(ctx, run, t);
    drawSpectre(ctx, run, t);            // v28 · tu mejor run, corriendo a tu lado
    drawCar(ctx, run, t, now);
    if (PERF.on) { pt('car', tMark); tMark = performance.now(); }
    drawParts(ctx);
    drawSpeedLines(ctx, run, t);
    drawFloats(ctx, run);

    // partículas del clima por delante de todo (lluvia, nieve, granizo, chispas, rayo)
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    wxFrontLayer(ctx, wid, now, wdt, R.w, R.h);
    if (PERF.on) { pt('front', tMark); tMark = performance.now(); PERF.n++; }

    // ambiente de jefe: viñeta roja pulsante
    if (run && run.boss) {
      if (!R.bossVig || R.bossVigW !== R.w || R.bossVigH !== R.h) {
        const g2 = ctx.createRadialGradient(R.w / 2, R.h / 2, Math.min(R.w, R.h) * 0.28, R.w / 2, R.h / 2, Math.max(R.w, R.h) * 0.72);
        g2.addColorStop(0, 'rgba(120,10,20,0)');
        g2.addColorStop(1, 'rgba(150,16,28,0.62)');
        R.bossVig = g2; R.bossVigW = R.w; R.bossVigH = R.h;
      }
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalAlpha = 0.55 + Math.sin(now * 0.0022) * 0.18;
      ctx.fillStyle = R.bossVig;
      ctx.fillRect(0, 0, R.w, R.h);
      ctx.globalAlpha = 1;
    }
    drawCRT(ctx, now, R.h);
    // flash
    if (J.flash > 0.01) {
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalAlpha = Math.min(0.5, J.flash * 0.5);
      ctx.fillStyle = J.flashCol;
      ctx.fillRect(0, 0, R.cv.width, R.cv.height);
      ctx.globalAlpha = 1;
    }
  }

  function drawSlots(ctx, run, t) {
    const list = t.slotList;
    const pick = S.pickSlot;
    const cutM = (run && run.stageMod && run.stageMod.mod && run.stageMod.mod.slotsCut) || 99;
    for (let i = 0; i < list.length; i++) {
      const sl = list[i];
      const uid = run ? run.slots[i] : null;
      const g = uid != null && run ? run.gates.find((x) => x.uid === uid) : null;
      const def = g ? GATE_BY_ID[g.defId] : null;
      const blocked = i >= cutM;
      const R0 = 20;
      ctx.save();
      ctx.translate(sl.x, sl.y);
      if (R.view.rot) ctx.rotate(-R.view.rot);
      // hexágono
      ctx.beginPath();
      for (let k = 0; k < 6; k++) {
        const a = (k / 6) * Math.PI * 2 - Math.PI / 2;
        const x = Math.cos(a) * R0, y = Math.sin(a) * R0;
        if (k === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      }
      ctx.closePath();
      if (blocked) {
        ctx.fillStyle = 'rgba(40,10,14,0.85)'; ctx.fill();
        ctx.strokeStyle = 'rgba(239,68,68,0.55)'; ctx.lineWidth = 2; ctx.setLineDash([4, 3]); ctx.stroke(); ctx.setLineDash([]);
        ctx.fillStyle = 'rgba(239,68,68,0.85)';
        ctx.font = '700 ' + Math.round(15 * pxText()) + 'px ui-monospace,monospace';
        ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
        ctx.fillText('✕', 0, 1);
        ctx.restore();
        continue;
      }
      if (def) {
        ctx.fillStyle = 'rgba(10,16,27,0.95)';
        ctx.fill();
        ctx.strokeStyle = pick === i ? '#39ff88' : def.color; ctx.lineWidth = pick === i ? 3.4 : 2.4; ctx.stroke();
        ctx.globalAlpha = 0.16; ctx.fillStyle = def.color; ctx.fill(); ctx.globalAlpha = 1;
        ctx.fillStyle = def.color;
        ctx.font = '700 ' + Math.round(17 * pxText()) + 'px ui-monospace,monospace';
        ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
        ctx.fillText(def.icono, 0, 1);
        if (g.lvl > 1) {
          ctx.font = '700 ' + Math.round(10 * pxText()) + 'px ui-monospace,monospace';
          ctx.fillStyle = '#ffd166';
          ctx.fillText('L' + g.lvl, 0, R0 - 3);
        }
      } else {
        const hot = pick === i;
        ctx.fillStyle = hot ? 'rgba(18,60,50,0.9)' : 'rgba(14,22,36,0.8)';
        ctx.fill();
        ctx.strokeStyle = hot ? '#39ff88' : 'rgba(110,150,200,0.55)';
        ctx.lineWidth = hot ? 2.6 : 1.8;
        ctx.setLineDash(hot ? [6, 3] : [3, 4]);
        ctx.stroke();
        ctx.setLineDash([]);
        if (hot) {
          ctx.globalAlpha = 0.16; ctx.fillStyle = '#39ff88'; ctx.fill(); ctx.globalAlpha = 1;
        }
      }
      ctx.restore();
    }

  }

  function drawTrail(ctx) {
    const tr = R.trail;
    if (tr.length < 3) return;
    for (let i = 0; i < tr.length; i++) {
      const p = tr[i];
      if (!p) continue;
      const k = i / tr.length;
      ctx.globalAlpha = 0.04 + k * 0.3;
      ctx.fillStyle = '#7bdff2';
      const sz = 1.4 + k * 4;
      ctx.beginPath(); ctx.arc(p.x, p.y, sz, 0, 6.283); ctx.fill();
    }
    ctx.globalAlpha = 1;
  }

  /* ------------------------------------------------------------------
     v29 · DESAFÍO DIARIO
     Una fecha = una semilla = la misma run para todos, sin conexión: el núcleo
     genera todo (clima, jefes, tienda) con un PRNG sembrado. Un intento al día,
     racha de días y legado como premio por presentarse.
     ------------------------------------------------------------------ */
  function todayKey() {
    const d = new Date();
    return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
  }
  function dayLabel(key) {
    const MES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    const p = (key || '').split('-');
    if (p.length !== 3) return key || '';
    return p[2] + ' ' + (MES[(parseInt(p[1], 10) || 1) - 1] || '') + ' ' + p[0];
  }
  function dailyToday() { return C.dailyInfo(todayKey()); }
  function dailyDone(key) { return S.daily && S.daily.done === (key || todayKey()); }
  function saveDaily() { save(KEY.daily, S.daily); }
  function yesterdayOf(key) {
    const p = (key || '').split('-').map((x) => parseInt(x, 10));
    const d = new Date(p[0], (p[1] || 1) - 1, p[2] || 1);
    d.setDate(d.getDate() - 1);
    return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
  }
  // se llama al terminar una run del diario (muerte o victoria)
  function finishDaily(run) {
    if (!run || !run.daily) return null;
    const day = run.daily.day;
    const d = S.daily;
    const prev = d.lastDay;
    d.streak = prev === yesterdayOf(day) ? (d.streak || 0) + 1 : 1;
    d.lastDay = day;
    d.done = day;
    d.score = Math.round(run.score);
    d.best = Math.max(d.best || 0, d.score);
    const reward = 5 + Math.min(10, d.streak);          // legado por presentarse
    S.legacy += reward; save(KEY.legacy, S.legacy);
    d.history = (d.history || []).concat([{ day, score: d.score, streak: d.streak }]).slice(-14);
    saveDaily();
    run.dailyReward = reward;
    S.dailyRun = null;
    return { day, score: d.score, best: d.best, streak: d.streak, reward };
  }

  /* ------------------------------------------------------------------
     v28 · EL ESPECTRO — compites contra ti mismo
     Se guarda el ritmo (puntos y vueltas de cada ciega) de tu mejor run en
     CADA circuito. En la run siguiente, un coche espectral recorre la pista a
     ese ritmo: si vas por delante, se queda atrás; si vas por detrás, se te
     escapa. Cero trabajo de cálculo por frame (una búsqueda en un array corto).
     ------------------------------------------------------------------ */
  function ghostFor(run) {
    const g = S.ghost;
    if (!g || !g.curve || !g.curve.length || !run) return null;
    if (g.track && run.track && g.track !== run.track.id) return null;   // sólo comparable en el mismo circuito
    return g;
  }
  function spectreInfo(run) {
    const g = ghostFor(run);
    if (!g || !run || run.phase !== 'run') return null;
    const past = g.curve.filter((e) => e.stage < run.stage);
    const entry = g.curve.find((e) => e.stage === run.stage);
    if (!entry) {
      // el espectro murió antes: has aguantado más que tu mejor run
      return { gone: true, ahead: true, diff: run.scoreStage, lapsAhead: 1.4, entry: null, pace: 1 };
    }
    const base = past.length ? past[past.length - 1].stageSc : 0;
    const target = Math.max(1, entry.stageSc - base);        // puntos que hizo el espectro en ESTA ciega
    const diff = run.scoreStage - target;
    const pace = target / Math.max(1, entry.stageLaps);      // puntos por vuelta del espectro
    const lapsAhead = Math.round(cl(diff / Math.max(1, pace), -1.6, 1.6) * 100) / 100;
    return { gone: false, ahead: diff >= 0, diff, target, lapsAhead, entry, pace };
  }
  const SPDBG = { calls: 0, draws: 0, last: null };
  function drawSpectre(ctx, run, t) {
    SPDBG.calls++;
    const sp = spectreInfo(run);
    if (!sp) return;
    const d = run.cursor - sp.lapsAhead * run.track.length;
    const p = t.at(d);
    SPDBG.draws++;
    SPDBG.last = { d: Math.round(d), x: Math.round(p.x), y: Math.round(p.y), laps: sp.lapsAhead };
    ctx.save();
    ctx.translate(p.x, p.y); ctx.rotate(p.ang);
    const col = sp.gone ? '#ffd166' : sp.ahead ? '#6ee7b7' : '#c084fc';
    // halo suave para que se lea sobre cualquier cielo
    const halo = ctx.createRadialGradient(0, 0, 1, 0, 0, 16);
    halo.addColorStop(0, sp.ahead ? 'rgba(110,231,183,0.40)' : 'rgba(192,132,252,0.40)');
    halo.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = halo;
    ctx.beginPath(); ctx.arc(0, 0, 16, 0, 6.283); ctx.fill();
    // carrocería espectral
    ctx.globalAlpha = 0.55;
    ctx.fillStyle = col;
    ctx.fillRect(-8, -5, 16, 10);
    ctx.globalAlpha = 0.95;
    ctx.strokeStyle = col; ctx.lineWidth = 1.5;
    ctx.setLineDash([3, 2.5]);
    ctx.strokeRect(-8, -5, 16, 10);
    ctx.setLineDash([]);
    ctx.fillStyle = '#06090f';
    ctx.globalAlpha = 0.75;
    ctx.fillRect(-4, -2.5, 8, 5);
    ctx.restore();
    // etiqueta (sin rotación, para que se lea siempre) — sólo cuando está cerca,
    // para no llenar la pista de carteles cuando el espectro va media vuelta lejos
    if (Math.abs(sp.lapsAhead) > 0.7) { ctx.textAlign = 'left'; return; }
    ctx.save();
    ctx.globalAlpha = 0.92;
    ctx.font = '900 8px ui-monospace,monospace';
    ctx.textAlign = 'center';
    const tw = ctx.measureText('ESPECTRO').width + 8;
    ctx.fillStyle = 'rgba(6,9,15,0.78)';
    ctx.fillRect(p.x - tw / 2, p.y - 22, tw, 11);
    ctx.strokeStyle = col; ctx.lineWidth = 1;
    ctx.strokeRect(p.x - tw / 2, p.y - 22, tw, 11);
    ctx.fillStyle = col;
    ctx.fillText('ESPECTRO', p.x, p.y - 13.5);
    ctx.restore();
    ctx.textAlign = 'left';
  }
  // guarda el ritmo de la run si supera el del espectro actual
  function saveGhost(run) {
    if (!run || !run.curve || !run.curve.length) return false;
    const g = ghostFor(run);
    const best = g && run.track && g.track === run.track.id ? Math.max(0, g.score || 0) : -1;
    if (best >= 0 && run.score <= best) return false;
    S.ghost = { score: Math.round(run.score), track: run.track && run.track.id, car: run.carId,
      ante: run.ante || 1, loop: run.loop || 0, curve: run.curve.slice(-30) };
    save(KEY.ghost, S.ghost);
    return true;
  }

  function drawGhosts(ctx, run, t) {
    if (!run || !run.ghosts) return;
    const n = Math.min(run.ghosts, 12);
    ctx.globalAlpha = 0.26;
    for (let i = 1; i <= n; i++) {
      const d = run.cursor - i * 26;
      const p = t.at(d);
      ctx.save();
      ctx.translate(p.x, p.y); ctx.rotate(p.ang);
      ctx.fillStyle = '#c084fc';
      ctx.fillRect(-7, -4.5, 14, 9);
      ctx.restore();
    }
    ctx.globalAlpha = 1;
  }

  function drawCar(ctx, run, t, now) {
    if (!run) return;
    const p = t.at(run.cursor);
    const car = C.carById(run.carId) || CARS[0];
    const col = car.color || '#ffd166';
    const spdK = cl(run.speed / CFG.baseSpeed, 0.4, 3);
    // aura si combo activo
    if (J.aura > 0.02) {
      ctx.globalAlpha = J.aura * 0.5;
      const g = ctx.createRadialGradient(p.x, p.y, 2, p.x, p.y, 34 + spdK * 10);
      g.addColorStop(0, '#ffd166'); g.addColorStop(1, 'rgba(255,209,102,0)');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(p.x, p.y, 34 + spdK * 10, 0, 6.283); ctx.fill();
      ctx.globalAlpha = 1;
    }
    ctx.save();
    ctx.translate(p.x, p.y); ctx.rotate(p.ang);
    // sombra
    ctx.globalAlpha = 0.45; ctx.fillStyle = '#000';
    ctx.fillRect(-10, -6, 20, 12);
    ctx.globalAlpha = 1;
    // cuerpo
    ctx.fillStyle = col;
    ctx.beginPath();
    const w = 19, hh = 10;
    if (ctx.roundRect) { ctx.roundRect(-w / 2, -hh / 2, w, hh, 3); ctx.fill(); }
    else ctx.fillRect(-w / 2, -hh / 2, w, hh);
    ctx.fillStyle = 'rgba(0,0,0,0.42)';
    ctx.fillRect(w / 2 - 4.5, -hh / 2 + 1, 3, hh - 2);
    ctx.fillStyle = '#eaf2ff';
    ctx.fillRect(w / 2 - 1.5, -hh / 2 + 1.6, 2.2, hh - 3.2);
    ctx.restore();
    // halo de velocidad
    if (spdK > 1.35) {
      ctx.globalAlpha = Math.min(0.5, (spdK - 1.35) * 0.5);
      ctx.strokeStyle = col; ctx.lineWidth = 1.4;
      ctx.beginPath(); ctx.arc(p.x, p.y, 13 + spdK * 3, 0, 6.283); ctx.stroke();
      ctx.globalAlpha = 1;
    }
  }

  function drawSpeedLines(ctx, run, t) {
    if (!run) return;
    const k = run.speed / CFG.baseSpeed;
    if (k < 1.5) return;
    const n = Math.min(9, Math.floor((k - 1.4) * 5));
    ctx.globalAlpha = Math.min(0.3, (k - 1.4) * 0.16);
    ctx.strokeStyle = '#9fd8ff'; ctx.lineWidth = 1.2;
    for (let i = 0; i < n; i++) {
      const d = run.cursor + 24 + i * 15;
      const a = t.at(d), b = t.at(d + 10 + k * 5);
      ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
    }
    ctx.globalAlpha = 1;
  }

  function drawParts(ctx) {
    const P = R.parts;
    for (let i = 0; i < P.length; i++) {
      const p = P[i];
      if (!p.on) continue;
      const k = p.t / P[i].life;
      ctx.globalAlpha = Math.max(0, 1 - k) * p.fade;
      ctx.fillStyle = p.col;
      if (p.type === 0) {
        ctx.beginPath(); ctx.arc(p.x, p.y, p.sz * (1 - k * 0.55), 0, 6.283); ctx.fill();
      } else if (p.type === 1) {
        ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.rot);
        ctx.fillRect(-p.sz, -p.sz * 0.5, p.sz * 2, p.sz);
        ctx.restore();
      } else if (p.type === 2) {
        ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.rot);
        const s2 = p.sz * (1 - k * 0.4);
        ctx.beginPath();
        ctx.moveTo(0, -s2); ctx.lineTo(s2 * 0.3, -s2 * 0.3); ctx.lineTo(s2, 0);
        ctx.lineTo(s2 * 0.3, s2 * 0.3); ctx.lineTo(0, s2); ctx.lineTo(-s2 * 0.3, s2 * 0.3);
        ctx.lineTo(-s2, 0); ctx.lineTo(-s2 * 0.3, -s2 * 0.3);
        ctx.closePath(); ctx.fill();
        ctx.restore();
      } else if (pixelScale() > 1) {
        // píxeles cuadrados con estela de motion-blur
        const s3 = Math.ceil(p.sz * (0.7 + k * 1.4));
        const sp2 = Math.abs(p.vx) + Math.abs(p.vy);
        const g = sp2 > 420 ? 3 : sp2 > 180 ? 2 : 0;
        if (g) {
          const a0 = Math.max(0, 1 - k) * p.fade;
          for (let t = g; t >= 1; t--) {
            ctx.globalAlpha = a0 * 0.16 * (1 - t / (g + 1));
            const tx = Math.round(p.x - p.vx * 0.014 * t), ty = Math.round(p.y - p.vy * 0.014 * t);
            ctx.fillRect(tx - (s3 >> 1), ty - (s3 >> 1), s3, s3);
          }
          ctx.globalAlpha = Math.max(0, 1 - k) * p.fade;
        }
        ctx.fillRect(Math.round(p.x - s3 / 2), Math.round(p.y - s3 / 2), s3, s3);
      } else {
        ctx.beginPath(); ctx.arc(p.x, p.y, p.sz * (0.6 + k * 1.6), 0, 6.283); ctx.fill();
      }
    }
    ctx.globalAlpha = 1;
    // anillos
    for (let i = R.rings.length - 1; i >= 0; i--) {
      const r = R.rings[i];
      const k = r.t / r.life;
      ctx.globalAlpha = (1 - k) * 0.8;
      ctx.strokeStyle = r.col; ctx.lineWidth = 3 * (1 - k) + 0.6;
      ctx.beginPath(); ctx.arc(r.x, r.y, r.r * (0.3 + k * 1.6), 0, 6.283); ctx.stroke();
    }
    ctx.globalAlpha = 1;
  }

  function drawFloats(ctx, run) {
    if (!run || !run.floats.length) return;
    const dpr = R.dpr, v = R.view;
    const cos = Math.cos(v.rot || 0), sin = Math.sin(v.rot || 0);
    const kS = Math.max(0.62, Math.min(1.25, v.s));
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    for (let i = 0; i < run.floats.length; i++) {
      const f = run.floats[i];
      const k = f.t / f.life;
      const dx = (f.x - v.cx) * v.s, dy = (f.y - v.cy) * v.s;
      let sx = v.cxs + dx * cos - dy * sin;
      let sy = v.cys + dx * sin + dy * cos;
      sy -= (12 + k * 40) * kS;
      sx = cl(sx, 46, Math.max(48, R.w - 46));
      sy = cl(sy, 22, R.h - 14);
      ctx.globalAlpha = Math.max(0, 1 - k * k);
      ctx.font = '800 ' + Math.round(cl((f.size || 12) * kS * pxText(), 10, 34)) + 'px ui-monospace,monospace';
      ctx.lineWidth = 3.5; ctx.strokeStyle = 'rgba(0,0,0,0.75)';
      ctx.strokeText(f.txt, sx, sy);
      ctx.fillStyle = f.color || '#fff';
      ctx.fillText(f.txt, sx, sy);
    }
    ctx.globalAlpha = 1;
  }

  /* ---------------- update de partículas/efectos ---------------- */
  function updateFx(dt, now) {
    const P = R.parts;
    for (let i = 0; i < P.length; i++) {
      const p = P[i];
      if (!p.on) continue;
      p.t += dt;
      if (p.t >= p.life) { p.on = false; continue; }
      p.vy += p.grav * dt;
      p.x += p.vx * dt; p.y += p.vy * dt;
      p.vx *= 0.985; p.vy *= 0.985;
      p.rot += p.vr * dt;
    }
    for (let i = R.rings.length - 1; i >= 0; i--) {
      R.rings[i].t += dt;
      if (R.rings[i].t >= R.rings[i].life) R.rings.splice(i, 1);
    }
    J.shake = Math.max(0, J.shake - dt * 34);
    J.flash = Math.max(0, J.flash - dt * 3.4);
    J.aura = Math.max(0, J.aura - dt * 1.1);
    if (J.hitstop > 0) J.hitstop -= dt;
  }

  /* ============================ DETECCIÓN DE SUCESOS ============================ */
  const FX = { fired: 0, laps: 0, gold: 0, combos: 0, super: false, score: 0, achv: 0, revived: false, half: false, comboKey: '' };

  function syncFxState(run) {
    if (!run) return;
    wxAudioSync();                       // v26: capa de audio del clima
    FX.fired = 0;
    for (const g of run.gates) FX.fired += g.fired;
    FX.laps = run.laps;
    FX.gold = run.gold;
    FX.combos = run.lastCombos ? run.lastCombos.length : 0;
    FX.super = !!run.superLap;
    FX.score = run.scoreStage;
    FX.achv = run.newAchv.length;
    FX.half = !!run.halfDone;
    FX.revived = !!run.revivedFlash;
  }

  function detectEvents(run) {
    if (!run || !R.track) return;
    const t = R.track;
    // puerta disparada
    let fired = 0;
    for (const g of run.gates) fired += g.fired;
    if (fired > FX.fired) {
      const sl = t.slotList[run.lastSlot] || { x: 520, y: 240 };
      const def = run.lastGateDef;
      const col = (def && def.color) || '#7bdff2';
      burst(sl.x, sl.y, 9, col, { sp: 110, sz: 3, life: 0.5, grav: 60 });
      ring(sl.x, sl.y, col, 16, 0.42);
      J.shake = Math.min(3, J.shake + 0.7);
      sfx('gate', Math.min(9, Math.floor(fired / 3)));
      FX.fired = fired;
    }
    // vuelta
    if (run.laps > FX.laps) {
      const p = t.at(run.cursor);
      const cbs = combosOf(run);
      const comboN = cbs.length;
      // texto de puntos de la vuelta
      const lapScore = run.totLapScore || 0;
      if (lapScore > 0) {
        run.floats.push({ x: p.x, y: p.y + 34, txt: '+' + fmt(lapScore), color: '#eaf2ff', t: 0, life: 1.1, size: 17 });
        if (run.floats.length > 60) run.floats.shift();
      }
      // banner de combinaciones
      const ck = cbs.map((c) => c.id).join(',');
      if (comboN >= 3 || run.superLap) psyPulse(Math.min(3, comboN / 3));
      const prevCombo = FX.comboN || 0; FX.comboN = comboN;
      nyxReact(comboN >= 3 ? 'combo' : (prevCombo >= 3 && comboN === 0 ? 'hurt' : 'lap'), run);
      if (comboN && ck !== FX.comboKey) {
        const names = cbs.slice(0, 3).map((c) => c.nombre).join(' + ');
        banner(names + (cbs.length > 3 ? ' +' + (cbs.length - 3) : ''), 'mid', cbs[0].color);
      }
      FX.comboKey = ck;
      burst(p.x, p.y, run.superLap ? 22 : 8, run.superLap ? ['#fde047', '#fb923c', '#f472b6'] : '#7bdff2', { sp: 130, sz: 3.2, life: 0.7, grav: 30 });
      ring(p.x, p.y, run.superLap ? '#fde047' : '#7bdff2', 26, 0.55);
      J.shake = Math.min(7, J.shake + (run.superLap ? 5 : 1.3));
      if (run.superLap) { J.hitstop = 0.07; J.flash = 0.5; J.flashCol = '#ffe9a8'; sfx('super'); }
      else { sfx('lap'); }
      if (comboN > 0) { J.aura = 1; sfx('combo'); }
      FX.laps = run.laps;
      FX.super = run.superLap;
      FX.combos = comboN;
    }
    // aurora mientras haya combo activo
    if (run.lastCombos && run.lastCombos.length) J.aura = Math.max(J.aura, 0.34);
    // oro
    if (run.gold > FX.gold) {
      const p = t.at(run.cursor);
      for (let i = 0; i < 3; i++)
        spawn(3, p.x + (Math.random() - 0.5) * 20, p.y, { vx: (Math.random() - 0.5) * 30, vy: -40 - Math.random() * 40, life: 0.7, sz: 2.6, col: '#ffd166', grav: 90 });
      FX.gold = run.gold;
    } else FX.gold = run.gold;
    // mitad
    if (run.halfDone && !FX.half && run.milestoneFlash) {
      J.flash = 0.35; J.flashCol = '#7bdff2'; sfx('gold');
      banner('¡MITAD!', 'mid', '#7bdff2');
      FX.half = true;
    }
    // revivir
    if (run.revivedFlash && !FX.revived) {
      J.flash = 0.7; J.flashCol = '#4ade80'; J.shake = 8;
      banner('¡SEGUNDA OPORTUNIDAD!', 'mid', '#4ade80');
      FX.revived = true;
    }
    // logros
    if (run.newAchv.length > FX.achv) {
      const id = run.newAchv[run.newAchv.length - 1];
      const a = ACHIEVEMENTS.find((x) => x.id === id);
      if (a) { banner('LOGRO · ' + a.nombre, 'mid', '#c084fc'); toast('LOGRO: ' + a.nombre); S.achv[id] = true; save(KEY.achv, S.achv); sfx('achv'); }
      FX.achv = run.newAchv.length;
    }
    // combos nuevos descubiertos
    if (run.newCombos && run.newCombos.length) {
      setTimeout(() => { try { checkContentUnlocks(); } catch (e) {} }, 900);
      for (const id of run.newCombos) {
        const cb = C.COMBO_BY_ID[id];
        if (cb && !S.seen.has(id)) { S.seen.add(id); save(KEY.combos, Array.from(S.seen)); renderTab('combos'); }
      }
      run.newCombos.length = 0;
    }
  }

  /* ============================ BANNERS / TOAST ============================ */
  function banner(txt, size, col) {
    const box = $('banners');
    if (!box) return;
    const el = document.createElement('div');
    el.className = 'banner ' + (size || 'mid');
    el.textContent = txt;
    if (col) el.style.color = col;
    box.appendChild(el);
    if (box.children.length > 3) box.removeChild(box.firstChild);
    setTimeout(() => { if (el.parentNode) el.parentNode.removeChild(el); }, 1300);
  }
  let toastT = 0;
  function toast(txt) {
    let el = document.querySelector('.toast');
    if (el) el.remove();
    el = document.createElement('div');
    el.className = 'toast';
    el.textContent = txt;
    document.body.appendChild(el);
    clearTimeout(toastT);
    toastT = setTimeout(() => el.remove(), 2200);
  }

  /* ============================ HUD ============================ */
  const H = { t: 0, last: {}, sp: '' };
  function setTxt(id, v) {
    if (H.last[id] === v) return;
    H.last[id] = v;
    const el = $(id);
    if (el) el.textContent = v;
  }
  function puff(el, cls) {
    if (!el) return;
    el.classList.remove(cls || 'punch');
    void el.offsetWidth;
    el.classList.add(cls || 'punch');
  }
  function updateHUD(force) {
    const run = S.run;
    if (!run) return;
    const now = performance.now();
    if (!force && now - H.t < 55) return;
    H.t = now;
    setTxt('hStage', run.mode === 'season' && run.season
      ? run.season.leg + '/' + run.season.legs
      : run.endless ? (run.ante || 1) + ' \u221e' : (run.ante || 1) + '/' + CFG.anteMax);
    const stEl = $('hStage') && $('hStage').closest('.stat');
    if (stEl) stEl.classList.toggle('endless', !!run.endless);
    const bl = run.blind || (C.BLINDS && C.BLINDS[0]) || { corto: 'PEQ', color: '#7bdff2' };
    setTxt('hBlind', run.boss ? run.boss.nombre.toUpperCase() : bl.corto);
    const bs = $('hBlind') && $('hBlind').closest('.blindstat');
    if (bs) {
      const key = (run.boss ? run.boss.id : bl.id) + '|' + (run.boss ? 1 : 0);
      if (bs.dataset.k !== key) {
        bs.dataset.k = key;
        bs.classList.toggle('boss', !!run.boss);
        $('hBlind').style.color = run.boss ? '#ef4444' : bl.color;
        $('hBlind').title = run.boss ? run.boss.nombre + ': ' + run.boss.desc : (bl.nombre || '');
      }
    }
    setTxt('hScore', fmt(run.scoreStage));
    setTxt('hGold', String(Math.floor(run.gold)));
    setTxt('hLaps', String(run.lapsStage));
    setTxt('hSpeed', String(Math.round(run.speed)));
    setTxt('hMult', 'x' + run.stageMult.toFixed(2));
    const wx = run.weather;
    const hw = $('hWeather');
    if (hw && wx) {
      hw.textContent = wx.icono + ' ' + wx.nombre;
      hw.style.color = wx.color;
      const wtip = wx.nombre + ' · ' + (wx.mecDesc || wx.desc) + (wx.desc && wx.mecDesc ? ' (' + wx.desc + ')' : '');
      hw.title = wtip;
      const stw = hw.closest('.stat');
      if (stw) stw.title = wtip;
      if (wx.extremo) hw.classList.add('wxext'); else hw.classList.remove('wxext');
    }
    // v32 · chapa del modo (reloj, Nyx, temporada, arquetipo, puzle)
    const mhEl = $('modeHud');
    if (mhEl) {
      const mh = modeHudHTML(run);
      if (H.lastMH !== mh) {
        H.lastMH = mh;
        mhEl.innerHTML = mh;
        mhEl.classList.toggle('hidden', !mh);
      }
    }
    // v28 · espectro: diferencia con tu mejor run en la misma ciega
    const spe = $('spectre');
    if (spe) {
      const sp = spectreInfo(run);
      let txt = '';
      if (sp) {
        txt = sp.gone ? 'ESPECTRO SUPERADO'
          : 'ESPECTRO ' + (sp.diff >= 0 ? '+' : '\u2212') + fmt(Math.abs(sp.diff));
      }
      if (txt !== H.sp) {
        H.sp = txt;
        if (!txt) spe.classList.add('hidden');
        else {
          spe.classList.remove('hidden');
          spe.classList.toggle('up', !!(sp && sp.ahead && !sp.gone));
          spe.classList.toggle('gone', !!(sp && sp.gone));
          spe.innerHTML = '<b>◈</b> ' + txt;
          spe.title = sp && sp.gone
            ? 'Tu mejor run cayó antes de esta ciega: ya la has superado.'
            : 'Tu mejor run hizo ' + fmt(sp ? sp.target : 0) + ' puntos en esta misma ciega.';
        }
      }
    }
    const gp = cl(run.scoreStage / run.goal, 0, 1);
    const bG = $('bGoal');
    if (bG) { bG.style.width = (gp * 100).toFixed(1) + '%'; }
    setTxt('lGoal', fmt(run.scoreStage) + ' / ' + fmt(run.goal));
    const bF = $('bFuel'), bW = $('bWear');
    if (bF) bF.style.width = cl(run.fuel / run.fuelMax, 0, 1) * 100 + '%';
    if (bW) bW.style.width = cl(run.wear / CFG.wearMax, 0, 1) * 100 + '%';
    const fpl = (run.stats && run.stats.fuelPerLap) || 1;
    setTxt('lFuel', Math.ceil(run.fuel) + '/' + Math.round(run.fuelMax) + ' ≈' + Math.floor(run.fuel / fpl) + ' vueltas');
    setTxt('lWear', Math.round(run.wear) + '');
    const barG = bG && bG.closest('.bar');
    if (barG) barG.classList.toggle('near', gp > 0.82 && gp < 1);
    const barF = bF && bF.closest('.bar');
    if (barF) barF.classList.toggle('crit', run.fuel < run.fuelMax * 0.2);
    const barW = bW && bW.closest('.bar');
    if (barW) barW.classList.toggle('crit', run.wear > CFG.wearMax * 0.8);
    renderHandMini(run);
    updateModChip(run);
  }
  // vista previa: qué combos haría la colocación actual (antes de la 1ª vuelta)
  function previewCombos(run) {
    if (!run || run.lapsStage > 0) return null;
    const seq = [];
    for (const uid of run.slots) {
      if (uid == null) continue;
      const g = run.gates.find((x) => x.uid === uid);
      if (g) seq.push(g.defId);
    }
    if (!seq.length) return null;
    try { return C.evalCombos(seq) || []; } catch (e) { return null; }
  }
  // lastCombos puede venir como objetos (core) o ids
  function combosOf(run) {
    return (run && run.lastCombos ? run.lastCombos : [])
      .map((c) => (typeof c === 'string' ? C.COMBO_BY_ID[c] : c))
      .filter(Boolean);
  }
  function renderHandMini(run) {
    const box = $('handMini');
    if (!box) return;
    let cbs = combosOf(run);
    let prev = false;
    if (!cbs.length) { const pv = previewCombos(run); if (pv && pv.length) { cbs = pv; prev = true; } }
    const key = cbs.map((c) => c.id).join(',') + '|' + run.comboMult.toFixed(2) + '|' + (prev ? 'p' : '');
    if (box.dataset.k === key) return;
    box.dataset.k = key;
    if (!cbs.length) {
      box.innerHTML = '<span class="lbl">Mano</span><span style="color:#5f7495;font-size:11px">coloca puertas para combinarlas</span>';
      return;
    }
    let html = '<span class="lbl">' + (prev ? 'Prevista' : 'Mano') + '</span>';
    cbs.forEach((c, i) => {
      if (i) html += '<span class="plus">+</span>';
      html += '<span class="chipc" style="color:' + c.color + ';border-color:' + c.color + '66;background:' + c.color + '1a">' + c.icono + ' ' + c.nombre + '</span>';
    });
    if (!prev) html += '<span class="multv">x' + run.comboMult.toFixed(2) + '</span>';
    box.innerHTML = html;
  }
  function updateModChip(run) {
    const el = $('modChip');
    if (!el) return;
    const m = run.stageMod;
    if (!m || m.id === 'nada') { el.classList.add('hidden'); return; }
    el.classList.remove('hidden');
    const key = run.stage + m.id;
    if (el.dataset.k === key) return;
    el.dataset.k = key;
    el.style.color = m.color;
    el.innerHTML = '<span class="ic">' + m.icono + '</span>' + m.nombre;
    el.title = m.desc;
    el.onclick = () => toast(m.nombre + ': ' + m.desc);
  }

  /* ============================ PANELES ============================ */
  function setTab(name) {
    S.tab = name;
    document.querySelectorAll('.tabs button').forEach((b) => b.classList.toggle('on', b.dataset.tab === name));
    document.querySelectorAll('.tabpage').forEach((p) => p.classList.toggle('hidden', p.id !== 'tab-' + name));
    renderTab(name);
  }
  function renderTab(name) {
    if (!S.run && name !== 'combos') return;
    if (name === 'puertas') renderGates();
    else if (name === 'ranuras') renderSlots();
    else if (name === 'cartas') renderCards();
    else if (name === 'reliquias') renderCharms();
    else if (name === 'combos') renderCombos();
  }
  function renderAllPanels() { renderGates(); renderSlots(); renderCards(); renderCharms(); renderCombos(); }
  function renderAll() { renderAllPanels(); }

  function shortGate(def) { return String(def.nombre || '').replace('Puerta de ', '').replace('Puerta ', '').replace(' de la ', ' '); }
  function renderGates() {
    const run = S.run, box = $('gateInv');
    if (!run || !box) return;
    const cap = C.gateCapacity(run), n = run.gates.length;
    const byUid = {};
    for (const g of run.gates) byUid[g.uid] = g;
    let html = '<div class="slotbar">' +
      '<div class="slotbar-h"><b>RANURAS DE PUERTA</b><span class="cnt">' + n + '/' + cap + '</span></div>' +
      '<div class="slotbar-t">Cada puerta ocupa una ranura y está siempre en pista. Se disparan <b>en el orden del circuito</b>: pulsa una y luego otra para intercambiarlas.</div>' +
      '<div class="slotgrid">';
    for (let i = 0; i < run.slots.length; i++) {
      const uid = run.slots[i], g = uid != null ? byUid[uid] : null;
      const def = g ? GATE_BY_ID[g.defId] : null;
      if (def) {
        html += '<button class="slotcard' + (S.pickSlot === i ? ' sel' : '') + '" data-slotpick="' + i + '" title="' + D(def, g.lvl) + ' · pulsa para mover">' +
          '<span class="sn">' + (i + 1) + '</span>' +
          '<span class="ic" style="color:' + def.color + '">' + def.icono + '</span>' +
          '<span class="nm">' + shortGate(def) + '</span>' +
          (g.lvl > 1 ? '<span class="lv">L' + g.lvl + '</span>' : '') +
          '</button>';
      } else {
        html += '<div class="slotcard empty"><span class="sn">' + (i + 1) + '</span><span class="nm">libre</span></div>';
      }
    }
    html += '</div>';
    if (n < cap) html += '<div class="slothint ok">Te queda' + (cap - n === 1 ? '' : 'n') + ' <b>' + (cap - n) + '</b> ranura' + (cap - n === 1 ? '' : 's') + ' libre' + (cap - n === 1 ? '' : 's') + ' para comprar en la tienda.</div>';
    else html += '<div class="slothint full">Ranuras llenas: para comprar otra puerta, <b>vende</b> una.</div>';
    html += '</div>';

    if (!n) html += '<div class="sect-empty">No tienes puertas todavía. La primera ciega las reparte; también se compran en la tienda.</div>';
    else {
      html += '<h3 style="margin-top:11px"><span>Mejorar o vender</span><em>▲ sube nivel · ✕ devuelve oro</em></h3><div class="upgrid">';
      const up = run.gates.slice().sort((x, y) => y.lvl - x.lvl);
      for (const g of up) {
        const def = GATE_BY_ID[g.defId];
        if (!def) continue;
        const max = g.lvl >= CFG.gateMaxLvl;
        html += '<div class="uprow"><span style="color:' + def.color + '">' + def.icono + '</span><span class="nm">' + shortGate(def) + '</span>' +
          '<span class="sp"></span><span class="lv">L' + g.lvl + '</span>' +
          '<span class="mv">' + (S.run.phase === 'shop' && !max ? '<button data-upg="' + g.uid + '" title="Subir nivel · ◈ ' + CFG.gateUpPrice(g.lvl) + '">▲</button>' : '') +
          '<button data-gsell="' + g.uid + '" title="Vender y liberar ranura · ◈ ' + C.gateRefund(run, g.uid) + '">✕</button></span></div>';
      }
      html += '</div>';
    }
    box.innerHTML = html;
    // intercambiar dos puertas de ranura (el orden importa para las cadenas)
    box.querySelectorAll('[data-slotpick]').forEach((b) => {
      b.onclick = () => {
        const i = +b.dataset.slotpick;
        if (S.pickSlot == null) { S.pickSlot = i; sfx('click'); renderGates(); return; }
        const prev = S.pickSlot;
        S.pickSlot = null;
        if (prev === i) { renderGates(); return; }
        if (run.phase === 'run') {
          // v22: en plena carrera el cambio cuesta desgaste y sólo vale una vez por vuelta
          if (C.hotSwap(run, prev, i)) { sfx('gate', 1); toast('Cambio en caliente · -' + C.CFG.hotSwapWear.toFixed(1) + ' de desgaste'); }
          else toast(run.hotSwaps ? 'Ya has cambiado de sitio esta vuelta' : 'No puedes cambiar esas ranuras');
        } else {
          C.swapSlots(run, prev, i);
          sfx('click'); toast('Puertas intercambiadas de ranura');
        }
        renderGates();
      };
    });
    box.querySelectorAll('[data-gsell]').forEach((b) => {
      b.onclick = () => {
        const uid = +b.dataset.gsell;
        const g = run.gates.find((x) => x.uid === uid);
        const nm = g ? shortGate(GATE_BY_ID[g.defId]) : 'puerta';
        const got = C.sellGate(run, uid);
        if (got) {
          sfx('gold'); toast('Vendida ' + nm + ' · +◈ ' + got);
          S.pickSlot = null;
          renderGates(); updateHUD(true);
        }
      };
    });
    box.querySelectorAll('[data-upg]').forEach((b) => {
      b.onclick = () => {
        if (C.upgradeGate(run, +b.dataset.upg)) {
          sfx('buy'); toast('Puerta mejorada');
          renderGates(); updateHUD(true);
        } else toast('No te llega el oro');
      };
    });
  }

  function renderSlots() {
    const run = S.run, box = $('slotList'), hp = $('handPreview');
    if (!run || !box) return;
    if (hp) hp.innerHTML = handPreviewHTML(run);
    let html = '';
    run.slots.forEach((uid, i) => {
      const g = uid != null ? run.gates.find((x) => x.uid === uid) : null;
      const def = g ? GATE_BY_ID[g.defId] : null;
      const cutM2 = (run.stageMod && run.stageMod.mod && run.stageMod.mod.slotsCut) || 99;
      if (i >= cutM2) {
        html += '<div class="uprow" style="opacity:.5"><span class="lv">' + (i + 1) + '</span><span style="color:#ef4444">✕</span>' +
          '<span class="nm" style="color:#f87171">bloqueada por el jefe</span></div>';
        return;
      }
      html += '<div class="uprow"><span class="lv">' + (i + 1) + '</span>' +
        (def ? '<span style="color:' + def.color + '">' + def.icono + '</span><span class="nm">' + shortGate(def) + '</span><span class="sp"></span><span class="lv">L' + g.lvl + '</span>'
          : '<span style="color:#3c4f6e">·</span><span class="nm" style="color:#5f7495">vacía</span>') +
        '</div>';
    });
    box.innerHTML = html;
  }
  function handPreviewHTML(run) {
    const cbs = combosOf(run);
    let h = '<span class="lbl">Vuelta anterior</span>';
    if (!cbs.length) h += '<span style="color:#5f7495">—</span>';
    cbs.forEach((c, i) => {
      if (i) h += '<span class="plus">+</span>';
      h += '<span class="chipc" style="color:' + c.color + ';border-color:' + c.color + '66">' + c.nombre + '</span>';
    });
    h += '<span class="multv">x' + run.comboMult.toFixed(2) + '</span>';
    return h;
  }

  function renderCards() {
    const run = S.run, box = $('cardList');
    if (!run || !box) return;
    if (!run.cards.length) { box.innerHTML = '<div class="empty">Sin cartas todavía. Elige una en el draft al cerrar cada etapa.</div>'; $('cardCount').textContent = '0'; return; }
    let html = '';
    for (const c of run.cards) {
      const d = CARD_BY_ID[c.id];
      if (!d) continue;
      html += '<div class="cardrow r-' + (d.rareza || 'comun') + '"><span class="ic">' + d.icono + '</span><span><span class="nm">' + d.nombre + '</span>' +
        '<div class="ds">' + D(d, c.lvl) + '</div></span><span class="lv">L' + c.lvl + '</span></div>';
    }
    box.innerHTML = html;
    $('cardCount').textContent = run.cards.length + ' · ' + run.cards.reduce((a, c) => a + c.lvl, 0) + ' niveles';
  }

  function renderCharms() {
    const run = S.run, box = $('charmList');
    if (!run || !box) return;
    if (!run.charms.length) { box.innerHTML = '<div class="empty">Sin reliquias. Son objetos raros de la tienda que dan bonus permanentes: solo puedes llevar ' + CFG.charmMax + '.</div>'; }
    else {
      let html = '';
      for (const c of run.charms) {
        const d = CHARM_BY_ID[c.id];
        if (!d) continue;
        html += '<div class="cardrow r-Reliquia"><span class="ic">' + d.icono + '</span><span><span class="nm">' + d.nombre + '</span>' +
          '<div class="ds">' + D(d, c.lvl) + '</div></span></div>';
      }
      box.innerHTML = html;
    }
    $('charmCount').textContent = run.charms.length + '/' + CFG.charmMax;
  }

  function renderCombos() {
    const box = $('comboList');
    if (!box) return;
    const list = COMBOS.slice().sort((a, b) => (a.orden || 0) - (b.orden || 0));
    let html = '<div class="sect-empty" style="margin-bottom:6px">' + S.seen.size + '/' + COMBOS.length + ' descubiertos · se guardan entre runs</div>';
    for (const c of list) {
      const known = S.seen.has(c.id);
      const eff = c.mult ? 'x' + c.mult.toFixed(2) : 'efecto';
      html += '<div class="comborow' + (known ? '' : ' unk') + '"><span class="ic" style="color:' + c.color + '">' + (known ? c.icono : '?') + '</span>' +
        '<span><span class="nm" style="color:' + (known ? c.color : '#6b7f9e') + '">' + (known ? c.nombre : '???') + '</span>' +
        '<div class="ds">' + c.pista + '</div></span>' +
        '<span class="eff">' + (known ? eff : '') + '</span></div>';
    }
    box.innerHTML = html;
    $('comboCount').textContent = S.seen.size + '/' + COMBOS.length;
  }

  /* ============================ OVERLAYS ============================ */
  /* ---------- v22 · CERO SCROLL ----------
     Si el contenido de una hoja no cabe en la ventana, la escalamos un poco en
     lugar de pedir scroll: todo lo interactivo sigue visible y a un clic. */
  function fitSheetSoon() {
    if (S._fitT) return;
    S._fitT = setTimeout(() => { S._fitT = 0; fitSheet(); }, 0);
    // segunda pasada: los retratos y las listas tardías cambian la altura
    setTimeout(fitSheet, 180);
  }

  function fitSheet() {
    const sh = $('ovSheet');
    if (!sh || !sh.firstChild) return;
    sh.style.zoom = '';
    sh.style.maxHeight = '';
    const full = sh.scrollHeight;
    const wide = sh.scrollWidth;
    const maxV = window.innerHeight * 0.955;
    const maxW = window.innerWidth * 0.96;
    // v25.1: el suelo era 0,6 y con contenidos altos dejaba la hoja MÁS ALTA que la
    // ventana (el botón «Empezar run» quedaba inalcanzable). El zoom ahora se calcula
    // también en horizontal y baja hasta 0,42 antes de rendirse.
    sh.style.paddingBottom = '';
    // El MENÚ es una pantalla de navegación (caja de scroll + barra fija); el JUEGO
    // (build, ciega, tienda, muerte) no puede pedir scroll para interactuar.
    const esMenu = !!sh.querySelector('.setup-pane, .setup2');
    sh.classList.toggle('menu', esMenu);
    const fit = Math.min(maxV / (full || 1), maxW / (wide || 1));
    if (fit >= 0.995) return;                      // cabe tal cual
    if (esMenu) {                                  // el menú manda: caja de scroll + barra fija (CSS)
      sh.style.zoom = '';
      sh.style.maxHeight = '';
      sh.style.overflowY = '';
      sh.style.paddingBottom = '';
      return;
    }
    if (!esMenu || fit >= 0.8) {
      sh.style.zoom = Math.max(0.55, fit) * 0.998;
      sh.style.maxHeight = 'none';
      sh.style.overflowY = 'auto';
      if (fit >= 0.55) return;
    }
    // Mucho contenido: mejor texto a tamaño normal y la barra de acción pegada abajo
    // (sticky) que texto de 6 px. Nunca se queda un botón inalcanzable.
    sh.style.zoom = '';
    sh.style.maxHeight = '94dvh';
    sh.style.overflowY = 'auto';
    // el sticky deja de funcionar si la barra está dentro de una columna que no se ve:
    // se sube al final de la hoja y se reserva el hueco para que no tape contenido
    const rows = sh.querySelectorAll('.btnrow');
    const bar = rows[rows.length - 1];
    if (bar) {
      if (bar.parentElement !== sh) sh.appendChild(bar);
      bar.classList.add('sticky');
      bar.style.position = 'sticky';
      bar.style.bottom = '0px';
      const hh = bar.offsetHeight || 56;
      sh.style.paddingBottom = (hh + 14) + 'px';
    }
  }

  let settingsFrom = null;   // de dónde se entró a Ajustes y si la carrera estaba en pausa
  let blindPending = false;  // el menú de pausa se abrió desde la ciega: «Continuar» vuelve a ella
  function ovOpen(kind) {
    if (kind === 'settings' && S.overlay !== 'settings') settingsFrom = { back: S.overlay, paused: S.paused };
    S.overlay = kind;
    const ov = $('overlay');
    ov.classList.remove('hidden');
    wxAudioSync();                       // con una pantalla encima no suena la carrera
    if (kind === 'blind') openBlind();
    else if (kind === 'win') openWin();
    else if (kind === 'setup') openSetup();
    else if (kind === 'shop') openShop();
    else if (kind === 'dead') openDead();
    else if (kind === 'pause') openPause();
    else if (kind === 'settings') openSettings();
    else if (kind === 'help') openHelp();
    else if (kind === 'prog') openProgress();
    else if (kind === 'nyx') openNyxWho();
    else if (kind === 'daily') openDaily();          // v29
    else if (kind === 'lab') openLab();              // v32
    else if (kind === 'seed') openSeed();            // v32
  }
  function ovClose() {
    nyxUnmount();
    wxAudioSync();
    S.overlay = null;
    blindPending = false;
    $('overlay').classList.add('hidden');
    $('ovSheet').innerHTML = '';
    if (S.run) S.run.paused = false;
    S.paused = false;
    updateSpeedUI();
  }

  function svgPreview(track) {
    const pts = track.pts;
    let minx = 1e9, maxx = -1e9, miny = 1e9, maxy = -1e9;
    for (const p of pts) { minx = Math.min(minx, p[0]); maxx = Math.max(maxx, p[0]); miny = Math.min(miny, p[1]); maxy = Math.max(maxy, p[1]); }
    const w = 100, h = 46, s = Math.min((w - 6) / (maxx - minx), (h - 6) / (maxy - miny));
    const ox = w / 2 - ((minx + maxx) / 2) * s, oy = h / 2 - ((miny + maxy) / 2) * s;
    let d = '';
    for (let i = 0; i < pts.length; i += 7) {
      const x = (pts[i][0] * s + ox).toFixed(1), y = (pts[i][1] * s + oy).toFixed(1);
      d += (i === 0 ? 'M' : 'L') + x + ' ' + y;
    }
    d += 'Z';
    const a = (track.look && track.look.a) || '#7bdff2';
    return '<svg class="svgprev" viewBox="0 0 ' + w + ' ' + h + '"><path d="' + d + '" fill="none" stroke="' + a + '" stroke-width="2" stroke-linejoin="round" opacity="0.85"/></svg>';
  }

  function unlockset() { return C.unlockSet(S.legacy, S.meta); }

  /* ---------- metaprogresión visible (v19) ---------- */
  function allUnlocks() { return C.UNLOCKS.concat(C.CONTENT_UNLOCKS); }
  function countOpen() {
    const un = unlockset();
    return allUnlocks().filter((u) => un[u.id]).length;
  }
  function syncMeta(run) {
    const before = unlockset();
    S.meta.bestAnte = Math.max(S.meta.bestAnte || 0, (run && run.ante) || 1);
    S.meta.bestStage = Math.max(S.meta.bestStage || 0, (run && run.stage) || 0);
    if (run && run.stat && run.stat.nyxReads) S.meta.nyxReads = Math.max(S.meta.nyxReads || 0, run.stat.nyxReads);
    S.meta.combos = Math.max(S.meta.combos || 0, S.seen.size);
    if (run && run.won && !run.metaWin) { run.metaWin = true; S.meta.wins = (S.meta.wins || 0) + 1; }
    if (run && !run.metaBoss) {
      run.metaBoss = true;
      S.meta.bosses = (S.meta.bosses || 0) + ((run.stat && run.stat.bossesBeaten) || 0);
    }
    save(KEY.meta, S.meta);
    const after = unlockset();
    return allUnlocks().filter((u) => after[u.id] && !before[u.id]);
  }
  function checkContentUnlocks() {
    const before = unlockset();
    S.meta.combos = Math.max(S.meta.combos || 0, S.seen.size);
    save(KEY.meta, S.meta);
    const after = unlockset();
    const fresh = allUnlocks().filter((u) => after[u.id] && !before[u.id]);
    for (const u of fresh) {
      banner('DESBLOQUEADO · ' + u.nombre, 'mid', '#ffc400');
      toast('Desbloqueado: ' + u.nombre);
    }
    if (fresh.length) sfx('achv');
    return fresh;
  }
  function unlockHTML(list) {
    if (!list || !list.length) return '';
    let h = '<div class="unlockwrap"><h2>Desbloqueado en esta run</h2><div class="unlockgrid">';
    for (const u of list) {
      h += '<div class="unlockcard"><span class="ic">✦</span><span><b>' + u.nombre + '</b>' +
        '<div class="ds">' + (u.pista || 'Ya puede aparecer en la tienda') + '</div></span></div>';
    }
    return h + '</div><div class="unlockhint">Entra en la tienda desde la próxima run. Se queda para siempre.</div></div>';
  }
  function newTag(d) { return (d && d.req) ? '<span class="newtag">✦ nueva</span>' : ''; }
  function pct(v, m) { return cl((v / Math.max(1, m)) * 100, 0, 100).toFixed(0) + '%'; }

  /* ---------- ayuda: botón «?» y teclas H / ? ----------
     Abrirla para la carrera; al cerrarla se vuelve a la pantalla de la que venías
     y la pausa queda como estaba. */
  const HELP_FROM = [null, 'setup', 'blind', 'pause'];   // tienda, ajustes, etc. no se pisan
  let helpWasPaused = null;
  function helpShow() {
    sfx('click');
    S.helpBack = S.overlay;
    helpWasPaused = S.paused;
    S.paused = true;
    if (S.run) S.run.paused = true;
    ovOpen('help');
  }

  function settingsClose() {
    const from = settingsFrom || {};
    settingsFrom = null;
    if (from.back) ovOpen(from.back);
    else if (S.run && S.run.phase === 'run') { ovClose(); S.paused = S.run.paused = !!from.paused; updateSpeedUI(); }
    else ovOpen(S.run ? 'pause' : 'setup');
  }

  /* Esc: cierra lo que haya encima; si no hay nada, abre ajustes.
     Tienda y fin de run no se cierran, y Ajustes no las pisa. */
  const ESC_CLOSE = ['btnHelpClose', 'btnNyxWhoClose', 'btnSetClose', 'btnProgBack', 'btnSeedBack',
    'btnLabBack', 'btnDailyBack', 'btnLoopBack', 'btnResume'];
  const ESC_OPEN = [null, 'setup', 'blind'];
  function escKey() {
    const intro = $('nyxIntro');
    if (intro) { intro.click(); return; }
    if (S.overlay) {
      const back = ESC_CLOSE.map((id) => $(id)).find(Boolean);
      if (back) { back.click(); return; }
    } else if (S.panelOpen && $('btnPanel').offsetParent) { $('btnPanel').click(); return; }
    if (ESC_OPEN.includes(S.overlay)) { sfx('click'); ovOpen('settings'); }
  }

  function openHelp() {
    const run = S.run;
    const cap = run ? C.gateCapacity(run) : 6, n = run ? run.gates.length : 0;
    let h = '<h1>Cómo se juega <span>· en 30 segundos</span></h1>';
    h += '<div class="helpstep"><span class="hs-n">1</span><div><div class="hs-t">El coche corre solo</div>' +
      '<div class="hs-d">Da vueltas al circuito sin que toques nada. Tú no conduces: <b>construyes</b>.</div></div></div>';
    h += '<div class="helpstep"><span class="hs-n">2</span><div><div class="hs-t">Tus puertas son comodines</div>' +
      '<div class="hs-d">Cada puerta ocupa <b>una ranura</b> del circuito (aquí tienes ' + cap + ') y está siempre en pista. ' +
      'Se disparan al pasar el coche, <b>en el orden del circuito</b>: cambiar el orden cambia las combinaciones que se forman.</div></div></div>';
    h += '<div class="helpstep"><span class="hs-n">3</span><div><div class="hs-t">Llega a la meta antes de romperte</div>' +
      '<div class="hs-d">Cada vuelta gasta <b>combustible</b> y acumula <b>desgaste</b>. Si una barra llega a cero, pierdes. ' +
      'Al superar una ciega abres tienda: cartas, reliquias y puertas nuevas.</div></div></div>';
    h += '<div class="helpstep"><span class="hs-n">4</span><div><div class="hs-t">Las ciegas y Nyx</div>' +
      '<div class="hs-d">Cada ante tiene 3 ciegas: pequeña, grande y <b>jefe</b>. La del jefe la pone Nyx y cambia las reglas. ' +
      'Puedes saltarte una ciega normal a cambio de oro.</div></div></div>';
    if (run) h += '<div class="howto" style="margin-top:12px">Ahora mismo: <b>' + n + '/' + cap + '</b> ranuras ocupadas' +
      (n >= cap ? ' — están llenas, vende una puerta para cambiar de estrategia' : ' — te quedan ' + (cap - n) + ' libres') + '.</div>';
    h += '<div class="howto" style="margin-top:10px">Atajos: ' +
      '<b>clic</b> en una ranura para elegirla y en otra para intercambiar · <b>1/2/4</b> velocidad · <b>Espacio</b> pausa · <b>A</b> autojuego · <b>Esc</b> cierra o abre ajustes · <b>H</b> o <b>?</b> esta ayuda.</div>';
    h += '<div class="btnrow"><button class="btn small" id="btnNyxLore">Ficha de Nyx ▸</button><button class="btn primary" id="btnHelpClose">Entendido</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    $('btnHelpClose').onclick = () => {
      const back = S.helpBack, paused = helpWasPaused;
      S.helpBack = null; helpWasPaused = null;
      if (back) ovOpen(back);
      else if (run && run.phase === 'run') ovClose();
      else ovOpen(run ? 'pause' : 'setup');
      if (paused != null) { S.paused = paused; if (S.run) S.run.paused = paused; updateSpeedUI(); }
    };
  }

  function openProgress() {
    const run = S.run;
    const un = unlockset();
    const all = allUnlocks();
    const open = all.filter((u) => un[u.id]).length;
    const next = C.nextContentUnlock(S.legacy, S.meta);
    const roam = next ? C.unlockProgress(next, S.legacy, S.meta) : null;
    const backTo = run ? 'pause' : 'setup';
    let h = '<h1>Progreso <span>· ' + open + '/' + all.length + ' desbloqueado</span></h1>';
    h += '<div class="sub">Cada run deja algo: aunque pierdas, sumas <b>legado ◈</b> y avanzas <b>hitos</b>. Cuando un hito se cumple, ese contenido entra en la tienda y ya no se vuelve a bloquear.</div>';
    h += '<div class="result">' + box('Runs', String(S.meta.runs || 0)) + box('Victorias', String(S.meta.wins || 0)) +
      box('Jefes', String(S.meta.bosses || 0)) + box('Mejor ante', String(S.meta.bestAnte || 0)) +
      box('Mejor ciega', String(S.meta.bestStage || 0)) + box('Combos', S.seen.size + '/' + COMBOS.length) +
      box('Legado', '◈ ' + Math.floor(S.legacy)) + box('Récord', fmt(S.best)) + '</div>';
    if (next && roam) {
      h += '<div class="nextup"><div class="nu-t">Siguiente desbloqueo</div>' +
        '<div class="nu-n">' + next.nombre + '</div>' +
        '<div class="nu-d">' + (next.pista || '') + '</div>' +
        '<div class="legacybar big"><div style="width:' + pct(roam.cur, roam.max) + '"></div></div>' +
        '<div class="nu-p">' + roam.cur + ' / ' + roam.max + '</div></div>';
    } else {
      h += '<div class="nextup done"><div class="nu-t">Metaprogresión</div><div class="nu-n">Todo el contenido está abierto</div>' +
        '<div class="nu-d">Sigue subiendo récord: el legado todavía desbloquea circuitos y coches.</div></div>';
    }
    h += '<div class="unlockgrid wide">';
    for (const u of all) {
      const isOpenNow = !!un[u.id];
      const pr = C.unlockProgress(u, S.legacy, S.meta);
      h += '<div class="unlockcard ' + (isOpenNow ? 'on' : 'off') + '">' +
        '<span class="ic">' + (isOpenNow ? '✦' : '✕') + '</span><span><b>' + u.nombre + '</b>' +
        '<div class="ds">' + (u.pista || '') + '</div>' +
        (isOpenNow ? '<div class="ok">desbloqueado</div>'
          : '<div class="legacybar"><div style="width:' + pct(pr.cur, pr.max) + '"></div></div><div class="cnt">' + pr.cur + ' / ' + pr.max + '</div>') +
        '</span></div>';
    }
    h += '</div>';
    h += historyHTML();
    h += '<div class="btnrow"><button class="btn" id="btnProgBack">Volver</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    $('btnProgBack').onclick = () => { sfx('click'); ovOpen(backTo); };
  }


  /* ------------------------------------------------------------------
     v32 · MODOS DE JUEGO (UI)
     El modo no cambia el motor: cambia lo que está en juego. Por eso aquí
     sólo hay tres cosas: el selector del menú, la chapa del HUD en carrera
     y un par de pantallas propias (Laboratorio y remates de fin).
     ------------------------------------------------------------------ */
  function modeOf(id) { return C.MODE_BY_ID[id || S.mode] || C.MODES[0]; }
  // v32 · semilla personalizada: la misma run para dos personas, sin red
  function seedText() { return S.customSeed == null ? 'aleatoria' : String(S.customSeed); }
  function setCustomSeed(v) {
    const n = parseInt(String(v || '').trim().replace(/\D/g, ''), 10);
    S.customSeed = isFinite(n) && n > 0 ? n : null;
    save(KEY.seed, S.customSeed);
    return S.customSeed;
  }
  // v32 · historial: las últimas 20 runs, en una línea cada una
  function pushHistory(run, won) {
    if (!run) return null;
    const h = Array.isArray(S.meta.history) ? S.meta.history : [];
    const row = { t: Date.now(), mode: run.mode || 'classic', tr: (run.track && run.track.id) || '?',
      car: run.carId || '?', score: Math.round(run.score || 0), stage: run.stage || 1, ante: run.ante || 1,
      won: !!won, seed: run.seed == null ? null : run.seed };
    h.unshift(row);
    if (h.length > 20) h.length = 20;
    S.meta.history = h;
    save(KEY.meta, S.meta);
    return row;
  }
  function historyHTML() {
    const h = (S.meta.history || []).slice(0, 8);
    if (!h.length) return '<div class="howto">Todavía no hay runs cerradas. El historial guarda las 20 últimas.</div>';
    const best = {};
    for (const r of S.meta.history || []) best[r.mode] = Math.max(best[r.mode] || 0, r.score);
    let out = '<h2 class="histh">Historial · últimas 20</h2><div class="histlist">';
    for (const r of h) {
      const m = modeOf(r.mode);
      const d = new Date(r.t);
      out += '<div class="histrow' + (r.won ? ' won' : '') + '">' +
        '<span class="hr-ic" style="color:' + m.color + '">' + m.icono + '</span>' +
        '<span class="hr-m">' + m.nombre + '</span>' +
        '<span class="hr-t">' + (C.trackById(r.tr) || {}).nombre + ' · ' + ((C.carById(r.car) || {}).nombre || '') + '</span>' +
        '<span class="hr-s">' + fmt(r.score) + '</span>' +
        '<span class="hr-d">' + d.getDate() + '/' + (d.getMonth() + 1) + ' ' + String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0') + '</span>' +
        '<span class="hr-x">' + (r.won ? '✓' : '·') + '</span></div>';
    }
    out += '</div><div class="howto">Récord por modo: ' +
      Object.keys(best).map((k) => modeOf(k).nombre + ' ' + fmt(best[k])).join(' · ') + '</div>';
    return out;
  }
  function modeColor(run) { return (C.MODE_BY_ID[(run && run.mode) || S.mode] || C.MODES[0]).color; }
  function rushGoalFor(trackId) { return (C.CFG.rushGoalByTrack || {})[trackId] || C.CFG.rushGoal; }
  function labRec(id) { return (S.meta.lab && S.meta.lab[id]) || { best: 0, wins: 0, tries: 0 }; }
  function labSave(id, score, won) {
    S.meta.lab = S.meta.lab || {};
    const r = labRec(id);
    r.tries = (r.tries || 0) + 1;
    r.best = Math.max(r.best || 0, Math.round(score));
    if (won) r.wins = (r.wins || 0) + 1;
    S.meta.lab[id] = r;
    save(KEY.meta, S.meta);
    return r;
  }
  function labIndex(id) { return Math.max(0, C.LABS.findIndex((l) => l.id === id)); }

  // selector del menú: 6 tarjetas, sin scroll, con la info del modo debajo
  function modeStripHTML() {
    let h = '<div class="modestrip" role="radiogroup" aria-label="Modo de juego">';
    for (const m of C.MODES) {
      h += '<button class="modechip' + (S.mode === m.id ? ' on' : '') + '" data-mode="' + m.id + '" ' +
        'role="radio" aria-checked="' + (S.mode === m.id ? 'true' : 'false') + '" style="--mc:' + m.color + '" ' +
        'title="' + m.nombre + ' · ' + m.largo + ' — ' + m.desc + '">' +
        '<span class="mc-ic">' + m.icono + '</span><span class="mc-n">' + m.nombre + '</span>' +
        '<span class="mc-t">' + m.largo + '</span></button>';
    }
    h += '</div>';
    const m = modeOf();
    let extra = '';
    if (S.mode === 'arch') extra = 'Se sortea al empezar entre 6 arquetipos: ' + C.ARCHS.map((a) => a.icono).join(' ') + '.';
    else if (S.mode === 'rush') extra = 'Meta de ' + ((C.trackById(S.trackId) || {}).nombre || 'este circuito') + ': <b>' + fmt(rushGoalFor(S.trackId)) + '</b> en ' + C.CFG.rushTime + ' s.';
    else if (S.mode === 'season') extra = C.CFG.seasonLegs + ' circuitos encadenados · 1 ciega por circuito y tienda entre medias.';
    else if (S.mode === 'duel') extra = 'Nyx llega a la meta en ~' + (C.CFG.duelK).toFixed(2) + ' × tus vueltas previstas. Su barra corre en carrera.';
    else if (S.mode === 'lab') extra = '<button class="btn small mode-go" id="btnLab">Abrir el Laboratorio ▸</button>';
    h += '<div class="modeinfo" style="--mc:' + m.color + '"><span class="mi-ic">' + m.icono + '</span>' +
      '<span class="mi-t"><b>' + m.nombre + '</b> · ' + m.desc + (extra ? ' <em>' + extra + '</em>' : '') + '</span></div>';
    return h;
  }

  // chapa de modo dentro de la carrera (HUD sobre la pista)
  function modeHudHTML(run) {
    if (!run || !run.mode || run.mode === 'classic') return '';
    if (run.mode === 'rush' && run.rush) {
      const left = Math.max(0, run.rush.left);
      const p = Math.max(0, Math.min(1, run.scoreStage / Math.max(1, run.goal)));
      const hot = left <= 15;
      return '<div class="mh rush' + (hot ? ' hot' : '') + '" style="--mc:#7bdff2">' +
        '<div class="mh-top"><span class="mh-ic">' + C.MODE_BY_ID.rush.icono + '</span><b>' + Math.ceil(left) + ' s</b>' +
        '<span class="mh-sub">meta ' + fmt(run.goal) + ' · ' + fmt(run.scoreStage) + '</span></div>' +
        '<div class="mh-bar"><span style="width:' + (p * 100).toFixed(1) + '%"></span></div></div>';
    }
    if (run.mode === 'duel' && run.duel) {
      const g = Math.max(1, run.goal);
      const you = Math.max(0, Math.min(1, run.scoreStage / g));
      const nyx = Math.max(0, Math.min(1, run.duel.nyx / g));
      const lead = run.scoreStage - run.duel.nyx;
      return '<div class="mh duel" style="--mc:#f87171">' +
        '<div class="mh-top"><span class="mh-ic">' + C.MODE_BY_ID.duel.icono + '</span><b>NYX</b>' +
        '<span class="mh-sub">' + (lead >= 0 ? '+' : '\\u2212') + fmt(Math.abs(lead)) + ' tuya</span></div>' +
        '<div class="mh-dual"><span class="you" style="width:' + (you * 100).toFixed(1) + '%"></span>' +
        '<span class="nyx" style="width:' + (nyx * 100).toFixed(1) + '%"></span></div></div>';
    }
    if (run.mode === 'season' && run.season) {
      const s = run.season;
      let dots = '';
      for (let i = 1; i <= s.legs; i++) dots += '<i class="' + (i < s.leg ? 'done' : i === s.leg ? 'cur' : '') + '"></i>';
      return '<div class="mh season" style="--mc:#fbbf24">' +
        '<div class="mh-top"><span class="mh-ic">' + C.MODE_BY_ID.season.icono + '</span><b>Circuito ' + s.leg + '/' + s.legs + '</b>' +
        '<span class="mh-sub">' + ((run.track && run.track.nombre) || '').toUpperCase() + '</span></div>' +
        '<div class="mh-dots">' + dots + '</div></div>';
    }
    if (run.mode === 'arch' && run.arch) {
      const on = !!run.archOn;
      return '<div class="mh arch' + (on ? ' on' : ' off') + '" style="--mc:' + run.arch.color + '">' +
        '<div class="mh-top"><span class="mh-ic">' + run.arch.icono + '</span><b>' + run.arch.nombre + '</b>' +
        '<span class="mh-sub">' + (on ? '×' + C.CFG.archMult.toFixed(1) + ' activo' : 'PERDIDO · sin bonus') + '</span></div></div>';
    }
    if (run.mode === 'lab' && run.lab) {
      return '<div class="mh lab" style="--mc:#c084fc">' +
        '<div class="mh-top"><span class="mh-ic">' + C.MODE_BY_ID.lab.icono + '</span><b>' + run.lab.nombre + '</b>' +
        '<span class="mh-sub">meta ' + fmt(run.goal) + ' · ' + fmt(run.scoreStage) + '</span></div></div>';
    }
    return '';
  }

  // bloque explicativo que va arriba en la pantalla de ciega
  function modeKickerHTML(run) {
    if (!run || !run.mode || run.mode === 'classic') return '';
    const col = modeColor(run);
    if (run.mode === 'arch' && run.arch) {
      const on = !!run.archOn;
      return '<div class="modekick" style="--mc:' + run.arch.color + '"><span class="mk-ic">' + run.arch.icono + '</span>' +
        '<span><b>A LA FUERZA · ' + run.arch.nombre + '</b><em>' + run.arch.desc +
        '. Si lo mantienes, todo puntúa <b>×' + C.CFG.archMult.toFixed(1) + '</b>; si lo pierdes, a pelo.</em></span>' +
        '<span class="mk-flag ' + (on ? 'on' : 'off') + '">' + (on ? 'ACTIVO' : 'PERDIDO') + '</span></div>';
    }
    if (run.mode === 'rush' && run.rush) {
      return '<div class="modekick" style="--mc:#7bdff2"><span class="mk-ic">' + C.MODE_BY_ID.rush.icono + '</span>' +
        '<span><b>VUELTA RÁPIDA · ' + C.CFG.rushTime + ' segundos</b><em>Una sola ciega y el reloj en contra: ' +
        'no hay tienda, no hay segunda vuelta rápida. Se gana llegando a la meta antes de que el cronómetro diga cero.</em></span>' +
        '<span class="mk-flag on">META ' + fmt(run.goal) + '</span></div>';
    }
    if (run.mode === 'season' && run.season) {
      const s = run.season;
      let list = '';
      for (let i = 0; i < s.tracks.length; i++) {
        const t = C.trackById(s.tracks[i]) || {};
        list += '<span class="sk' + (i + 1 < s.leg ? ' done' : i + 1 === s.leg ? ' cur' : '') + '">' +
          (i + 1) + '· ' + (t.nombre || s.tracks[i]) + '</span>';
      }
      return '<div class="modekick season" style="--mc:#fbbf24"><span class="mk-ic">' + C.MODE_BY_ID.season.icono + '</span>' +
        '<span><b>TEMPORADA · CIRCUITO ' + s.leg + ' DE ' + s.legs + '</b><em>Una ciega por circuito. ' +
        'Al ganarla pasas al siguiente con la build puesta; si pierdes, la temporada se acaba aquí.</em>' +
        '<span class="skrow">' + list + '</span></span></div>';
    }
    if (run.mode === 'duel' && run.duel) {
      return '<div class="modekick" style="--mc:#f87171"><span class="mk-ic">' + C.MODE_BY_ID.duel.icono + '</span>' +
        '<span><b>DUELO CONTRA NYX</b><em>Nyx corre a la vez que tú con su propia máquina: va <b>' + fmt(run.duel.nyx) + '</b> de ' +
        fmt(run.goal) + ' puntos. Si cruza la meta antes que tú, la run se acaba.</em></span>' +
        '<span class="mk-flag on">NYX ' + Math.round(100 * run.duel.nyx / Math.max(1, run.goal)) + ' %</span></div>';
    }
    if (run.mode === 'lab' && run.lab) {
      const lab = C.labById(run.lab.id);
      return '<div class="modekick" style="--mc:' + col + '"><span class="mk-ic">' + C.MODE_BY_ID.lab.icono + '</span>' +
        '<span><b>LABORATORIO · ' + lab.nombre + '</b><em>' + (lab.desc || '') + '</em></span>' +
        '<span class="mk-flag on">META ' + fmt(run.goal) + '</span></div>';
    }
    return '';
  }

  // semilla compartible: sin red, se copia a mano
  function openSeed() {
    let h = '<h1>Semilla <span>· jugar la misma run</span></h1>';
    h += '<div class="sub">El circuito, el coche, los climas, los jefes y la tienda salen de este número. ' +
      'Pásaselo a alguien y jugaréis exactamente lo mismo. Sin conexión ni cuentas.</div>';
    h += '<div class="seedbox"><label for="seedIn">Semilla</label>' +
      '<input id="seedIn" inputmode="numeric" autocomplete="off" spellcheck="false" value="' + (S.customSeed == null ? '' : S.customSeed) + '" placeholder="p. ej. 12345">' +
      '<button class="btn small" id="btnSeedRnd">Al azar</button>' +
      '<button class="btn small" id="btnSeedOff">Aleatoria</button></div>';
    const info = C.dailyInfo(new Date().toISOString().slice(0, 10));
    h += '<div class="howto">Tu semilla ahora mismo: <b>' + seedText() + '</b>' +
      (S.customSeed == null ? '' : ' · la run empezará igual siempre que la dejes puesta') + '.</div>';
    h += '<div class="howto">La del desafío de hoy es <b>' + info.seed + '</b> (' + info.trackName + ' · ' + info.carName + ' · ' + info.kitName + ').</div>';
    h += '<div class="btnrow"><button class="btn" id="btnSeedBack">Volver</button>' +
      '<button class="btn primary" id="btnSeedPlay">Jugar con esta semilla</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    const inp = $('seedIn');
    $('btnSeedRnd').onclick = () => { inp.value = String(10000 + Math.floor(Math.random() * 89999)); sfx('click'); };
    $('btnSeedOff').onclick = () => { inp.value = ''; setCustomSeed(null); toast('Semilla aleatoria'); openSeed(); };
    $('btnSeedBack').onclick = () => { sfx('click'); ovOpen(S.run ? 'pause' : 'setup'); };
    $('btnSeedPlay').onclick = () => {
      const v = setCustomSeed(inp.value);
      if (v == null) { toast('Escribe un número (o pulsa Al azar)'); return; }
      sfx('click');
      S.run = null;
      startRun();
    };
  }

  // pantalla propia del Laboratorio: 8 puzles, su meta y tu récord
  function openLab() {
    let h = '<h1>Laboratorio <span>· ' + C.LABS.length + ' puzles</span></h1>';
    h += '<div class="sub">Una ciega, una build fija y una meta. Aquí no hay suerte ni tienda: se aprende qué hace cada puerta ' +
      'y en qué orden. Cada puzle guarda tu mejor puntuación.</div>';
    h += '<div class="labgrid">';
    C.LABS.forEach((lab, i) => {
      const rec = labRec(lab.id);
      const t = C.trackById(lab.track) || {};
      const car = C.carById(lab.car) || {};
      const on = S.labId === lab.id;
      h += '<button class="labcard' + (on ? ' on' : '') + '" data-lab="' + lab.id + '">' +
        '<div class="lc-h"><span class="lc-n">' + (i + 1) + '</span><b>' + lab.nombre + '</b>' +
        (rec.wins ? '<span class="lc-done">✓</span>' : '') + '</div>' +
        '<div class="lc-d">' + (lab.desc || '') + '</div>' +
        '<div class="lc-tags"><span class="lc-tag">' + t.nombre + '</span><span class="lc-tag">' + car.icono + ' ' + car.nombre + '</span>' +
        '<span class="lc-tag gold">meta ' + fmt(lab.goal) + '</span>' +
        (rec.best ? '<span class="lc-tag best">récord ' + fmt(rec.best) + '</span>' : '') + '</div>' +
        '<div class="lc-gates">' + lab.gates.map((g) => '<span class="lc-g">' + ((GATE_BY_ID[g] || {}).icono || '▮') + '</span>').join('') +
        (lab.cards.length || lab.charms.length ? '<span class="lc-g plus">+' + (lab.cards.length + lab.charms.length) + '</span>' : '') +
        '</div></button>';
    });
    h += '</div>';
    h += '<div class="btnrow"><button class="btn" id="btnLabBack">Volver</button>' +
      '<button class="btn primary" id="btnLabPlay">Jugar el puzle ' + (labIndex(S.labId) + 1) + '</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    $('ovSheet').querySelectorAll('[data-lab]').forEach((b) => {
      b.onclick = () => { S.labId = b.dataset.lab; S.mode = 'lab'; sfx('click'); openLab(); };
    });
    $('btnLabBack').onclick = () => { sfx('click'); ovOpen('setup'); };
    $('btnLabPlay').onclick = () => { sfx('click'); startRun(); };
  }

  function openSetup() {
    const un = unlockset();
    const next = C.nextUnlock(S.legacy);
    let h = '<div class="mscroll">';         // v25.2: zona que se desplaza (la barra va fuera)
    h += '<h1>THE <span>LOOPLER</span></h1>';
    h += '<div class="sub">Coloca puertas en las ranuras del circuito y encadénalas para formar <b>combinaciones</b>. Supera la meta de cada etapa, gasta el oro en cartas, reliquias y mejoras, y aguanta lo máximo posible.</div>';
    h += '<div class="topbar2"><div class="legacybox"><div><div class="t">Legado</div><div class="n">◈ ' + Math.floor(S.legacy) + '</div>' +
      (next ? '<div class="nx">Siguiente: ' + next.nombre + ' (' + next.coste + ')</div>' : '<div class="nx">Todo desbloqueado</div>') +
      (next ? '<div class="legacybar"><div style="width:' + cl((S.legacy / next.coste) * 100, 0, 100).toFixed(0) + '%"></div></div>' : '') +
      '</div><div style="text-align:right"><div class="nx">Récord</div><div class="n">' + fmt(S.best) + '</div><div class="nx">' + S.seen.size + '/' + COMBOS.length + ' combos</div></div></div>';
    const _un = unlockset(), _all = allUnlocks();
    const _open = _all.filter((u) => _un[u.id]).length;
    const _nextC = C.nextContentUnlock(S.legacy, S.meta);
    const _roam = _nextC ? C.unlockProgress(_nextC, S.legacy, S.meta) : null;
    h += '<button class="progstrip" id="btnProg">' +
      '<span class="ps-ic">✦</span>' +
      '<span class="ps-txt"><b>Progreso · ' + _open + '/' + _all.length + ' desbloqueado</b>' +
      '<em>' + (_nextC && _roam ? 'Siguiente: ' + _nextC.nombre + ' · ' + _roam.cur + '/' + _roam.max : 'Todo abierto · sigue subiendo el récord') + '</em>' +
      (_nextC && _roam ? '<span class="legacybar"><span style="width:' + pct(_roam.cur, _roam.max) + '"></span></span>' : '') +
      '</span><span class="ps-go">▸</span></button></div>';

    if (S.loop) {
      const cs = (S.loop.curses || []).map((id) => (C.CURSE_BY_ID[id] || {}).nombre).filter(Boolean);
      h += '<div class="loopactive"><span class="la-ic">◍</span><span class="la-t"><b>BUCLE ' + S.loop.n + ' en curso</b>' +
        '<em>×' + (1 + 0.30 * S.loop.n).toFixed(2) + ' puntos · maldiciones: ' + (cs.length ? cs.join(', ') : 'ninguna') +
        (S.loop.card ? ' · te llevas ' + ((C.CARD_BY_ID[S.loop.card] || {}).nombre || S.loop.card) : '') + '</em></span>' +
        '<button class="btn small" id="btnLoopDrop">Abandonar</button></div>';
    }
    h += '<div class="nyxsetup">' +
      '<canvas id="nyxSetCv" class="nyxcv set" aria-hidden="true"></canvas>' +
      '<div class="nyxs-txt"><b>NYX · LA PILOTO DEL ABISMO</b><span id="nyxSetLine">' + nyxLine('hello') + '</span>' +
      '<div class="nyxset-row"><button class="nyxwho" id="btnNyxWho">¿quién es?</button>' +
      '<span class="heat" style="--hc:' + C.nyxTier(S.meta.nyxHeat || 0).color + '" title="' +
      'Resentimiento de Nyx: cuanto más la humillas, antes te lee y más aprieta; a cambio paga más oro. Sube al aguantarle una contramedida, al tumbar un jefe y al ganar la run.">' +
      '☠ ' + Math.round(S.meta.nyxHeat || 0) + '<em>' + C.nyxTier(S.meta.nyxHeat || 0).nombre + '</em></span>' +
      '</div></div></div>';
    // v32 · el selector de modo ocupa el sitio que ocupaba la ayuda rápida (que ya vive en «Cómo se juega»)
    h += modeStripHTML();
    // ---------- v26: PESTAÑAS (Circuito / Coche / Kit) — cero scroll interno ----------
    S.setupTab = S.setupTab || 'circuito';
    const tab = S.setupTab;
    const tSel = TRACKS.find((x) => x.id === S.trackId) || TRACKS[0];
    const cSel = CARS.find((x) => x.id === S.carId) || CARS[0];
    const kSel = C.KITS.find((x) => x.id === S.kit) || C.KITS[0];
    const nT = TRACKS.length, nC = CARS.length, nK = C.KITS.length;
    h += '<div class="setup-tabs" role="tablist">' +
      '<button class="setup-tab' + (tab === 'circuito' ? ' on' : '') + '" data-tab-setup="circuito">' +
      '<span class="st-ic">◎</span> Circuito <b>' + nT + '</b></button>' +
      '<button class="setup-tab' + (tab === 'coche' ? ' on' : '') + '" data-tab-setup="coche">' +
      '<span class="st-ic">▤</span> Coche <b>' + nC + '</b></button>' +
      '<button class="setup-tab' + (tab === 'kit' ? ' on' : '') + '" data-tab-setup="kit">' +
      '<span class="st-ic">⛭</span> Kit <b>' + nK + '</b></button>' +
      '<button class="setup-tab seedtab" id="btnSeedTab" title="Semilla compartible"><span class="st-ic">⚄</span> Semilla <b>' + seedText() + '</b></button>' +
      '<span class="setup-sel">' + tSel.nombre + ' · ' + cSel.nombre + ' · ' + kSel.nombre + '</span></div>';

    h += '<div class="setup-pane pane-' + tab + '">';
    if (tab === 'circuito') {
      h += '<div class="grid tracks wide">';
      for (const t of TRACKS) {
        const u = UNLOCKS.find((x) => x.tipo === 'track' && x.ref === t.id);
        const locked = u && !un[u.id];
        const on = S.trackId === t.id && !locked;
        h += '<button class="pickable' + (on ? ' on' : '') + (locked ? ' locked' : '') + '" data-track="' + t.id + '">' +
          svgPreview(t) + '<div class="nm">' + t.nombre + '</div><div class="ds">' + (t.desc || '') + '</div>' +
          '<div class="tags"><span class="tag">' + t.slotList.length + ' ranuras</span>' +
          (t.tags || []).map((x) => '<span class="tag">' + x + '</span>').join('') + '</div>' +
          (locked ? '<span class="lockbadge">◈ ' + u.coste + '</span>' : '') + '</button>';
      }
      h += '</div>';
    } else if (tab === 'coche') {
      h += '<div class="grid cars wide">';
      for (const c of CARS) {
        const u = UNLOCKS.find((x) => x.tipo === 'car' && x.ref === c.id);
        const locked = u && !un[u.id];
        h += '<button class="pickable' + (S.carId === c.id && !locked ? ' on' : '') + (locked ? ' locked' : '') + '" data-car="' + c.id + '">' +
          '<div class="nm"><span style="color:' + c.color + '">' + c.icono + '</span> ' + c.nombre + '</div>' +
          '<div class="ds">' + c.desc + '</div>' +
          (locked ? '<span class="lockbadge">◈ ' + u.coste + '</span>' : '') + '</button>';
      }
      h += '</div>';
    } else {
      h += '<div class="grid kits wide">';
      for (const k of C.KITS) {
        h += '<button class="pickable' + (S.kit === k.id ? ' on' : '') + '" data-kit="' + k.id + '">' +
          '<div class="nm"><span style="color:' + k.color + '">' + k.icono + '</span> ' + k.nombre + '</div>' +
          '<div class="ds">' + k.desc + '</div>' +
          '<div class="tags">' + k.gates.map((g) => '<span class="tag">' + (GATE_BY_ID[g] ? GATE_BY_ID[g].nombre.replace('Puerta de ', '').replace('Puerta ', '') : g) + '</span>').join('') + '</div></button>';
      }
      h += '</div>';
      // los logros viven aquí plegados: no ocupan alto salvo que los abras
      h += '<details class="achwrap"><summary>Logros (' + Object.keys(S.achv).length + '/' + ACHIEVEMENTS.length + ')</summary><div class="achlist">';
      for (const a of ACHIEVEMENTS) {
        const got = !!S.achv[a.id];
        h += '<div class="ach' + (got ? '' : ' un') + '"><span class="ic" style="color:' + (got ? '#ffd166' : '#4b5f80') + '">' + (got ? '★' : '☆') + '</span>' +
          '<span><span class="nm">' + a.nombre + '</span><div class="ds">' + a.desc + '</div></span></div>';
      }
      h += '</div></details>';
    }
    h += '</div>';
    // descripción de lo elegido: así las tarjetas pueden ir sólo con nombre y miniatura
    h += '<div class="setup-desc">' + (tab === 'circuito'
      ? '<b>' + tSel.nombre + '</b> · ' + tSel.slotList.length + ' ranuras · ' + (tSel.desc || '')
      : tab === 'coche'
        ? '<b>' + cSel.nombre + '</b> · ' + cSel.desc
        : '<b>' + kSel.nombre + '</b> · ' + kSel.desc) + '</div>';

    // una sola línea de atajos (el texto largo sigue en «Cómo se juega»)
    h += '<div class="howto one"><b>Atajos:</b> <span><b>Espacio</b> pausa · <b>1/2/4</b> velocidad · <b>A</b> colocar todo · <b>H</b> ayuda.</span>' +
      '<button class="btn small inline" id="btnHelp2">Cómo se juega ▸</button></div>';

    h += '</div>';                           // cierra .mscroll: la barra va FUERA
    const _dt = dailyToday(), _dd = dailyDone(_dt.day);
    h += '<div class="btnrow"><button class="btn small" id="btnReset">Borrar progreso</button><button class="btn" id="btnSetFromMenu">Ajustes</button>' +
      '<button class="btn daily' + (_dd ? ' done' : '') + '" id="btnDaily">' + (_dd ? '✓ Diario' : '◈ Diario') +
      ((S.daily && S.daily.streak > 1) ? ' <em>◈' + S.daily.streak + '</em>' : '') + '</button>' +
      '<button class="btn primary" id="btnPlay">Empezar run</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    setTimeout(() => nyxMount('nyxSetCv', 'taunt', 'set'), 0);   // Nyx recibe en el menú
    $('ovSheet').querySelectorAll('[data-tab-setup]').forEach((b) => {
      b.onclick = () => { S.setupTab = b.dataset.tabSetup; sfx('click'); openSetup(); };
    });
    $('ovSheet').querySelectorAll('[data-track]').forEach((b) => {
      b.onclick = () => { if (b.classList.contains('locked')) { toast('Necesitas ' + S.legacy + '/' + (UNLOCKS.find((x) => x.tipo === 'track' && x.ref === b.dataset.track) || {}).coste + ' de legado'); return; } S.trackId = b.dataset.track; sfx('click'); openSetup(); };
    });
    $('ovSheet').querySelectorAll('[data-car]').forEach((b) => {
      b.onclick = () => { if (b.classList.contains('locked')) { toast('Necesitas más legado'); return; } S.carId = b.dataset.car; sfx('click'); openSetup(); };
    });
    $('ovSheet').querySelectorAll('[data-kit]').forEach((b) => {
      b.onclick = () => { S.kit = b.dataset.kit; sfx('click'); openSetup(); };
    });
    const _bs = $('btnSeedTab');
    if (_bs) _bs.onclick = () => { sfx('click'); ovOpen('seed'); };
    $('ovSheet').querySelectorAll('[data-mode]').forEach((b) => {
      b.onclick = () => { S.mode = b.dataset.mode; sfx('click'); openSetup(); };
    });
    const _bl2 = $('btnLab');
    if (_bl2) _bl2.onclick = () => { sfx('click'); ovOpen('lab'); };
    const _bh2 = $('btnHelp2');
    if (_bh2) _bh2.onclick = () => { sfx('click'); S.helpBack = 'setup'; ovOpen('help'); };
    $('btnPlay').onclick = () => { sfx('click'); startRun(); };
    $('btnDaily').onclick = () => { sfx('click'); ovOpen('daily'); };
    const ld = $('btnLoopDrop');
    if (ld) ld.onclick = () => { S.loop = null; save(KEY.loop, null); S.loopPick = null; sfx('click'); toast('Bucle abandonado'); openSetup(); };
    $('btnSetFromMenu').onclick = () => ovOpen('settings');
    $('btnReset').onclick = () => {
      if (!confirm('¿Borrar todo el progreso guardado (legado, récord, combos y logros)?')) return;
      S.legacy = 0; S.best = 0; S.seen = new Set(); S.achv = {};
    S.ghost = null; S.loop = null; save(KEY.ghost, null); save(KEY.loop, null);   // v28
      save(KEY.legacy, 0); save(KEY.best, 0); save(KEY.combos, []); save(KEY.achv, {});
      S.meta = { runs: 0, wins: 0, bosses: 0, combos: 0, bestAnte: 0, bestStage: 0 }; save(KEY.meta, S.meta);
      toast('Progreso borrado'); openSetup();
    };
  }

  /* ---------- v22 · REVANCHA: repetir la ciega que te mató ----------
     Se guarda un retrato del run al abrir cada pantalla de ciega. Al morir puedes
     volver a esa ciega con tu build: así la lección no caduca antes de usarla. */
  function snapRun() {
    const run = S.run;
    if (!run) return null;
    try {
      const rev = (k, v) => (v instanceof Set ? { __set: [...v] } : v);
      // el circuito y el coche llevan métodos: se guarda su id y se reenganchan al volver
      return JSON.stringify({ trackId: run.track && run.track.id, carId: run.carId, run }, rev);
    } catch (e) { return null; }
  }
  function restoreSnap(json) {
    if (!json) return null;
    try {
      const o = JSON.parse(json, (k, v) => (v && v.__set ? new Set(v.__set) : v));
      const run = o && o.run ? o.run : o;          // compatibilidad con retratos ya guardados
      run.track = C.trackById(o.trackId || (run.track && run.track.id) || S.trackId);
      run.car = C.carById(o.carId || run.carId) || run.car;
      run.phase = 'run'; run.paused = false; run.deadReason = null; run.deadReason = '';
      run.hotSwaps = 0;
      if (!(run.discovered instanceof Set)) run.discovered = new Set(run.discovered || []);
      try { run.stats = C.computeStats(run); } catch (e) {}
      return run;
    } catch (e) { return null; }
  }

  function startRun(opts) {
    if (A.on && MUS.musicOn) musicInit();
    const dr = (opts && opts.daily) || null;
    S.dailyRun = dr ? { day: dr.day, seed: dr.seed } : null;
    C.setSeed(dr ? dr.seed : (S.customSeed || null));   // v29 · semilla fija en el diario · v32 · semilla propia
    S.snapJson = null; S.snapUsed = false;     // la revancha nunca cruza de una run a otra
    const _unlB = unlockset();
    S.meta.runs = (S.meta.runs || 0) + 1;
    save(KEY.meta, S.meta);
    const _unlA = unlockset();
    const _unlF = allUnlocks().filter((u) => _unlA[u.id] && !_unlB[u.id]);
    if (_unlF.length) setTimeout(() => {
      for (const u of _unlF) { banner('DESBLOQUEADO · ' + u.nombre, 'mid', '#ffc400'); toast('Desbloqueado: ' + u.nombre); }
      sfx('achv');
    }, 1100);
    const lp = dr ? null : S.loop;
    const _mode = dr ? 'classic' : (S.mode || 'classic');
    const run = _mode === 'lab'
      ? C.createLabRun(S.labId, { legacy: S.legacy, unlocks: unlockset() })
      : C.createRun({ trackId: dr ? dr.track : S.trackId, carId: dr ? dr.car : S.carId, kit: dr ? dr.kit : S.kit,
        legacy: S.legacy, unlocks: unlockset(), nyxHeat: S.meta.nyxHeat || 0, mode: _mode,
        loop: lp ? lp.n : 0, curses: lp ? lp.curses : [], carry: lp ? lp.card : null, carryLvl: lp ? lp.lvl : 1 });
    run.seed = (dr ? dr.seed : (S.customSeed != null ? S.customSeed : C.getSeed()));
    if (dr) { run.daily = { day: dr.day, seed: dr.seed, label: dayLabel(dr.day) }; run.noRetry = true; }
    else if (S.customSeed != null) setTimeout(() => toast('Semilla ' + S.customSeed + ' · misma run para quien la use'), 700);
    if (run.mode && run.mode !== 'classic') {
      const _m = C.MODE_BY_ID[run.mode];
      setTimeout(() => { banner(_m.icono + ' ' + _m.nombre.toUpperCase(), 'mid', _m.color); }, 420);
      if (run.mode === 'arch' && run.arch) toast('Arquetipo sorteado: ' + run.arch.nombre + ' — ' + run.arch.desc);
      if (run.mode === 'lab') run.noRetry = true;      // el puzle se reintenta entero desde el Laboratorio
    }
    S.run = run;
    S.selGate = null;
    S.pickSlot = null;
    setTrack(run.track);
    R.trail.length = 0;
    makePool();
    J.shake = 0; J.flash = 0; J.aura = 0;
    syncFxState(run);
    ovClose();
    setTab('puertas');
    updateHUD(true);
    renderAll();
    S.paused = true;
    run.paused = true;
    ovOpen('blind');
    if (dr) setTimeout(() => {
      banner('DESAFÍO DIARIO · ' + dayLabel(dr.day), 'big', '#7bdff2');
      toast('Misma semilla para todos · un intento · racha ' + (S.daily.streak || 0));
    }, 500);
    if (lp) setTimeout(() => {
      banner('BUCLE ' + lp.n, 'big', '#c084fc');
      toast('Bucle ' + lp.n + ': ×' + C.loopScore(run).toFixed(2) + ' puntos · ' + lp.curses.length + ' maldicion' + (lp.curses.length === 1 ? '' : 'es'));
    }, 500);
    // onboarding: la primera vez que se juega, la ayuda se abre sola (una sola vez)
    try {
      if (!load(KEY.intro, false)) {
        save(KEY.intro, true);
        setTimeout(() => {
          if (S.run && S.run.phase === 'run') { S.helpBack = 'blind'; S.overlay = 'help'; $('overlay').classList.remove('hidden'); openHelp(); }
        }, 350);
      }
    } catch (e) { }
  }

  /* ---------------- tienda / draft ---------------- */
  function openShop() {
    const run = S.run;
    if (!run) return;
    const off = run.pendingOffers || (run.pendingOffers = C.makeOffers(run));
    const wasBoss = !!run.bossDefeated;
    let h = run.mode === 'season'
      ? '<h1>Circuito superado <span>· temporada ' + run.season.leg + '/' + run.season.legs + '</span></h1>'
      : '<h1>' + (wasBoss ? '¡Jefe derrotado!' : 'Ciega superada') + ' <span>· ante ' + (run.ante || 1) + '</span></h1>';
    h += '<div class="sub">+◈ ' + (run.lastClearBonus || 0) + ' de ciega' +
      (run.lastInterest ? ' · +' + run.lastInterest + ' de intereses' : '') +
      (run.lastFuelBonus ? ' · <b style="color:#4ade80">+' + run.lastFuelBonus + ' por depósito sobrante (' + run.lastFuelLeft + ' l)</b>' : '') +
      '. Elige una carta gratis y refuerza la build pensando en la próxima ciega.</div>';
    // Nyx siempre está en la tienda: es la que te dice qué viene
    try {
      const nx = C.peekNext(run);
      const nextBoss = !!(nx && nx.blind && nx.blind.id === 'boss');
      // v23 · en la tienda Nyx ya lleva el cielo de la ciega que viene
      const nwx = nx && nx.weather;
      const wxP = !nextBoss && nwx && nwx.id !== 'despejado' ? nyxWxLine(nwx.id) : null;
      const line = wxP ? wxP.t : nextBoss
        ? nyxLine('moodBoss')
        : wasBoss ? nyxLine('moodCalm') : nyxLine('taunt');
      h += '<div class="nyxstrip' + (nextBoss ? ' boss' : '') + '" id="nyxStrip" title="' +
        (nwx ? nwx.nombre + ' · ' + (nwx.mecDesc || nwx.desc) : '') + '">' +
        '<canvas id="nyxMini" class="nyxmini" aria-hidden="true"></canvas>' +
        '<div class="nyxs-txt"><b>NYX</b><span id="nyxWatcherLine">' + line + '</span>' +
        '<em class="nyxstrip-bpm">' + Math.round(MUS.tempo) + ' BPM · garaje' +
        (nwx && nwx.id !== 'despejado' ? ' · ' + nwx.icono + ' ' + nwx.nombre.toLowerCase() : '') + '</em></div></div>';
      setTimeout(() => nyxMount('nyxMini', wxP ? wxP.e : nextBoss ? 'taunt' : 'smug', 'mini',
        { weather: nwx && nwx.id }), 0);
    } catch (e) {}
    // v30 · Nyx ya te ha leído: te lo dice en la tienda, antes de que elijas
    if (run.nyxNext) {
      const cx = run.nyxNext;
      const nb = C.peekNext(run);
      h += '<div class="nyxread" style="--nc:' + cx.def.color + '">' +
        '<span class="nr-ic">' + cx.def.icono + '</span>' +
        '<span class="nr-txt"><b>NYX TE HA LEÍDO</b>' +
        '<span class="nr-say">«' + cx.def.say + '»</span>' +
        '<em>' + (nb && nb.blind && nb.blind.id === 'boss'
          ? 'En la ciega de jefe subirá la meta un ' + Math.round((C.NYX_BOSS_GOAL || 1.08) * 100 - 100) + ' %. No cambia su regla: no le hace falta.'
          : 'En la próxima ciega: <b>' + cx.def.nombre + '</b> · ' + cx.def.desc) +
        ' <span class="nr-why">Tu muleta: ' + cx.def.label + ' (' + Math.round(cx.share * 100) + ' % de las vueltas).</span></em>' +
        '<span class="nr-tier">☠ ' + Math.round(run.nyxHeat || 0) + '/100 · ' + C.nyxTier(run.nyxHeat || 0).nombre + '</span></span></div>';
    }
    try {
      if (run.mode === 'season') {
        const _nid = run.season.tracks[run.season.leg];
        const _t = C.trackById(_nid) || {};
        const _ni = C.seasonInfo(run, run.season.leg + 1);
        h += '<div class="nextblind" style="border-color:#3a2f14;background:linear-gradient(90deg,#1b1408,#0b1220)">' +
          '<span style="font-size:17px;color:#fbbf24">⇉</span>' +
          '<span><div class="nb-t">Siguiente · circuito ' + (run.season.leg + 1) + '/' + run.season.legs + '</div>' +
          '<div class="nb-n">' + (_t.nombre || _nid) + ' · ' + ((_t.slotList || []).length) + ' ranuras</div></span>' +
          '<span class="nb-g" style="color:#fbbf24">' + fmt(_ni.base) + '</span></div>';
      } else {
      const nb = C.peekNext(run);
      h += '<div class="nextblind"><span style="font-size:17px;color:' + nb.blind.color + '">' + nb.blind.icono + '</span>' +
        '<span><div class="nb-t">Siguiente · ante ' + nb.ante + '</div><div class="nb-n">' + (nb.boss ? 'JEFE · ' + nb.boss.nombre : nb.blind.nombre) + '</div></span>' +
        '<span class="nb-g">' + fmt(Math.round(nb.base * ((nb.modDef && nb.modDef.mod && nb.modDef.mod.goal) || 1) * (run.goalMult || 1))) + '</span></div>';
      if (nb.boss) h += '<div class="bossfx" style="margin:-4px 0 10px 4px"><span class="ic">' + nb.boss.icono + '</span><span>' + nb.boss.desc + '</span></div>';
      }
    } catch (e) { }

    // recompensa de jefe
    if (wasBoss && !run.bossRewardTaken) {
      h += '<h2>Recompensa del jefe · elige 1</h2><div class="shopgrid" id="bossRewards">' +
        '<button class="sitem" data-br="charm"><div class="nm">◈ Reliquia</div><div class="ds">Una reliquia aleatoria que no tengas.</div><div class="p"><span>gratis</span><span>◈ 0</span></div></button>' +
        '<button class="sitem" data-br="card"><div class="nm">▲ Carta</div><div class="ds">+2 niveles a una carta al azar.</div><div class="p"><span>gratis</span><span>◈ 0</span></div></button>' +
        '<button class="sitem" data-br="gate"><div class="nm">★ Puerta</div><div class="ds">Una puerta nueva a nivel 2.</div><div class="p"><span>gratis</span><span>◈ 0</span></div></button></div>';
    }

    h += '<div class="shop2col"><div class="shopcol a">';
    h += '<h2>Draft · elige 1 carta gratis</h2><div class="grid draft">';
    for (const id of off.cards) {
      const d = CARD_BY_ID[id];
      if (!d) continue;
      const got = off.bought[id];
      const own = run.cards.find((c) => c.id === id);
      const full = run.cards.length >= CFG.cardMax && !own;
      // nivel real: si ya la tienes, el draft sube 1 nivel (no crea una copia)
      const nxt = own ? Math.min(CFG.cardMaxLvl, own.lvl + 1) : 1;
      const dsHTML = own
        ? '<div class="ds"><span class="lvlnxt">L' + nxt + ': ' + D(d, nxt) + '</span>' +
          '<span class="lvlnow">ahora L' + own.lvl + ': ' + D(d, own.lvl) + '</span></div>'
        : '<div class="ds">' + D(d, 1) + '</div>';
      h += '<button class="dcard ' + (got || full ? 'dis' : '') + '" data-card="' + id + '" style="--rc:' + rcColor(d.rareza) + '">' +
        (full ? '<span class="lockbadge">colección llena</span>' : own ? '<span class="lvlbadge">+' + (nxt - own.lvl) + ' nivel</span>' : '') +
        '<div class="top"><span class="ic" style="color:' + rcColor(d.rareza) + '">' + d.icono + '</span><span><div class="nm">' + d.nombre + newTag(d) + '</div><div class="ty">' + (d.rareza || 'comun') + ' · ' + (d.tipo || '') + '</div></span></div>' +
        dsHTML + '</button>';
    }
    h += '</div>';

    if (off.charm && CHARM_BY_ID[off.charm] && run.charms.length < CFG.charmMax) {
      const d = CHARM_BY_ID[off.charm];
      h += '<h2>Reliquia disponible</h2><button class="dcard charm" data-charm="' + d.id + '" style="--rc:#fbbf24;width:100%">' +
        '<div class="top"><span class="ic" style="color:#fbbf24">' + d.icono + '</span><span><div class="nm">' + d.nombre + newTag(d) + '</div>' +
        '<div class="ty" style="color:#fbbf24">reliquia · ◈ ' + d.precio + '</div></span><span style="margin-left:auto;font-family:var(--mono);color:#ffd166;font-weight:800">' + d.precio + '</span></div>' +
        '<div class="ds">' + D(d, 1) + '</div></button>';
    }

    const gCap = C.gateCapacity(run), gN = run.gates.length, gFull = gN >= gCap;
    h += '<h2>Puertas en venta · ranuras ' + gN + '/' + gCap +
      '<span style="font-weight:400;letter-spacing:0;text-transform:none;color:#5f7495">' +
      (gFull ? ' — llenas: vende una para hacer hueco' : ' — cada puerta ocupa 1 ranura') + '</span></h2><div class="shopgrid">';
    for (const id of off.gates) {
      const d = GATE_BY_ID[id];
      if (!d) continue;
      const bought = off.bought[id];
      const bloqueada = gFull && !bought;
      const mine = run.gates.filter((g) => g.defId === id);
      const lvlTxt = mine.length
        ? '<div class="lvlnow">ya tienes ' + mine.length + ': ' + mine.map((g) => 'L' + g.lvl).join(' + ') + ' → la nueva ocupa otra ranura</div>'
        : '';
      h += '<button class="sitem' + (bought ? ' bought' : '') + (bloqueada ? ' noslot' : '') + '" data-gate="' + id + '"' + (bloqueada ? ' title="No queda ranura libre: vende una puerta en la pestaña Puertas"' : '') + '>' +
        '<div class="nm"><span style="color:' + d.color + '">' + d.icono + '</span> ' + d.nombre.replace('Puerta de ', '').replace('Puerta ', '') + newTag(d) + '</div>' +
        '<div class="ds">' + D(d, 1) + '</div>' + lvlTxt +
        '<div class="p"><span>' + (bought ? 'comprada' : bloqueada ? 'sin ranura' : 'comprar · 1 ranura') + '</span><span>◈ ' + d.precio + '</span></div></button>';
    }
    h += '</div>';

    h += '</div><div class="shopcol b">';
    if (run.cards.length) {
      h += '<h2>Cartas · ' + run.cards.length + '/' + CFG.cardMax + ' <span style="font-weight:400;letter-spacing:0;text-transform:none;color:#5f7495">— vende para hacer hueco</span></h2><div class="upgrid">';
      for (const c of run.cards) {
        const d = CARD_BY_ID[c.id];
        if (!d) continue;
        const max = c.lvl >= CFG.cardMaxLvl;
        h += '<div class="uprow"><span style="color:' + rcColor(d.rareza) + '">' + d.icono + '</span><span class="nm">' + d.nombre + '</span><span class="sp"></span>' +
          '<span class="lv">L' + c.lvl + '</span><span class="mv">' + (max ? '' : '<button data-cup="' + c.id + '" title="subir ◈ ' + CFG.cardUpPrice(c.lvl) + '">▲</button>') +
          '<button data-sell="' + c.id + '" title="vender">✕</button></span></div>';
      }
      h += '</div>';
    }

    const bN = run.boxes || 0, bMax = CFG.maxBoxes, bPrice = C.boxesPrice(run);
    const lMax = bN >= bMax;
    h += '<h2>Taller de boxes</h2>' +
      '<button class="sitem boxes' + (lMax ? ' bought' : '') + '" data-boxes="1"' + (lMax ? ' disabled' : '') + '>' +
      '<div class="nm"><span style="color:#4ade80">\u2692</span> Vueltas extra</div>' +
      '<div class="ds">+1 vuelta de combustible en <b>todas</b> las ciegas, para siempre. Llevas <b>' + bN + '/' + bMax + '</b>' +
      (bN ? ' (+' + bN + ' vueltas por ciega)' : '') + '.</div>' +
      '<div class="p"><span>' + (lMax ? 'al máximo' : 'instalar') + '</span><span>' + (lMax ? '—' : '◈ ' + bPrice) + '</span></div></button>';
    // v22 · compactar: fundir dos puertas iguales en una de +1 nivel (libera ranura)
    const dupes = {};
    for (const g of run.gates) dupes[g.defId] = (dupes[g.defId] || 0) + 1;
    const dupIds = Object.keys(dupes).filter((k) => dupes[k] >= 2);
    if (dupIds.length) {
      h += '<h2>Compactar <span style="font-weight:400;letter-spacing:0;text-transform:none;color:#5f7495">— dos iguales se funden en una de +1 nivel</span></h2><div class="shopgrid">';
      for (const id of dupIds) {
        const d = GATE_BY_ID[id];
        if (!d) continue;
        const top = run.gates.filter((g) => g.defId === id).sort((a, b) => b.lvl - a.lvl)[0];
        const maxed = top.lvl >= CFG.gateMaxLvl;
        h += '<button class="sitem' + (maxed ? ' bought' : '') + '" data-compact="' + id + '"' + (maxed ? ' disabled' : '') + '>' +
          '<div class="nm"><span style="color:' + d.color + '">' + d.icono + '</span> ' + d.nombre.replace('Puerta de ', '').replace('Puerta ', '') + '</div>' +
          '<div class="ds">Tienes ' + dupes[id] + ' · la mejor en L' + top.lvl + ' → L' + Math.min(CFG.gateMaxLvl, top.lvl + 1) + ' y liberas una ranura.</div>' +
          '<div class="p"><span>' + (maxed ? 'al máximo' : 'fundir') + '</span><span>' + (maxed ? '—' : '◈ ' + CFG.compactPrice) + '</span></div></button>';
      }
      h += '</div>';
    }
    h += '</div></div>';
    // v22.1 · el resumen de la build va a todo el ancho: así la tienda cabe sin scroll
    h += '<h2>Tu build</h2><div id="shopBuild"></div>';
    h += '<div class="btnrow sticky"><span class="goldpill">◈ ' + Math.floor(run.gold) + '</span><span class="spacer"></span>' +
      '<button class="btn small" id="btnReroll">Reintentar draft (◈ ' + C.rerollCost(run) + ')</button>' +
      '<button class="btn small" id="btnSkip">Saltar draft (+45 ◈)</button>' +
      '<button class="btn primary" id="btnGo">Siguiente ciega ▸</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    renderAllPanels();

    const refresh = () => openShop();
    $('ovSheet').querySelectorAll('[data-compact]').forEach((b) => {
      b.onclick = () => {
        const res = C.compactGates(run, b.dataset.compact);
        if (res === 'ok') { sfx('buy'); toast('Puertas fundidas: +1 nivel y ranura libre'); refresh(); }
        else if (res === 'gold') toast('No te llega el oro');
        else if (res === 'max') toast('Esa puerta ya está al máximo');
        else toast('Necesitas dos puertas iguales');
      };
    });
    const bx = $('ovSheet').querySelector('[data-boxes]');
    if (bx) bx.onclick = () => {
      if (C.buyBoxes(run)) { sfx('buy'); toast('Vueltas extra: +1 por ciega'); refresh(); }
      else toast('No te llega el oro');
    };
    $('ovSheet').querySelectorAll('[data-card]').forEach((b) => {
      b.onclick = () => {
        const id = b.dataset.card;
        if (off.bought[id] || off.taken2) return;
        C.addCard(run, id); off.bought[id] = true; off.taken2 = true;
        sfx('buy'); toast('Carta adquirida: ' + (CARD_BY_ID[id] || {}).nombre);
        refresh();
      };
    });
    const ch = $('ovSheet').querySelector('[data-charm]');
    if (ch) ch.onclick = () => {
      const d = CHARM_BY_ID[ch.dataset.charm];
      if (run.gold < d.precio) { toast('Oro insuficiente'); return; }
      run.gold -= d.precio;
      C.addCharm(run, d.id);
      off.charm = null;
      sfx('buy'); banner('RELIQUIA · ' + d.nombre, 'mid', '#fbbf24');
      refresh();
    };
    $('ovSheet').querySelectorAll('[data-gate]').forEach((b) => {
      b.onclick = () => {
        const id = b.dataset.gate, d = GATE_BY_ID[id];
        if (off.bought[id]) return;
        const chk = C.canBuyGate(run, id);
        if (!chk.ok) {
          toast(chk.why === 'ranuras' ? 'Ranuras llenas: vende una puerta para comprar otra' : 'Oro insuficiente');
          if (chk.why === 'ranuras') { setTab('puertas'); sfx('click'); }
          return;
        }
        if (C.buyGate(run, id)) { off.bought[id] = true; sfx('buy'); toast('Puerta colocada en la primera ranura libre'); refresh(); }
      };
    });
    $('ovSheet').querySelectorAll('[data-sell]').forEach((b) => {
      b.onclick = (e) => {
        e.stopPropagation();
        const got = C.sellCard(run, b.dataset.sell);
        if (got) { sfx('buy'); toast('Vendida por ◈ ' + got); refresh(); }
      };
    });
    $('ovSheet').querySelectorAll('[data-cup]').forEach((b) => {
      b.onclick = () => { if (C.upgradeCard(run, b.dataset.cup)) { sfx('buy'); refresh(); } else toast('Oro insuficiente'); };
    });
    $('btnReroll').onclick = () => {
      if (C.rerollOffers(run)) { sfx('click'); refresh(); }
      else toast('Oro insuficiente');
    };
    $('btnSkip').onclick = () => { if (C.skipDraft(run)) { sfx('buy'); refresh(); } };
    $('btnGo').onclick = () => {
      C.nextStage(run);
      // v32 · temporada: el circuito cambia y hay que repintar la pista
      if (run.trackChanged) {
        run.trackChanged = false;
        setTrack(run.track); R.trail.length = 0; makePool();
        if (run.mode === 'season') banner('CIRCUITO ' + run.season.leg + '/' + run.season.legs + ' · ' + run.track.nombre.toUpperCase(), 'mid', '#fbbf24');
      }
      ovClose();
      syncFxState(run);
      setTab('puertas');
      updateHUD(true);
      renderAll();
      S.paused = true; run.paused = true;
      ovOpen('blind');
    };
    $('ovSheet').querySelectorAll('[data-br]').forEach((b) => {
      b.onclick = () => {
        const kind = b.dataset.br;
        if (kind === 'charm') {
          const owned = new Set(run.charms.map((c) => c.id));
          const pool = CHARMS.filter((c) => !owned.has(c.id));
          if (!pool.length || run.charms.length >= CFG.charmMax) { toast('Sin espacio para más reliquias'); return; }
          const d = pool[(Math.random() * pool.length) | 0];
          C.addCharm(run, d.id);
          banner('RELIQUIA · ' + d.nombre, 'mid', '#fbbf24');
        } else if (kind === 'card') {
          if (!run.cards.length) { C.addCard(run, CARDS[(Math.random() * CARDS.length) | 0].id); }
          else {
            const c = run.cards[(Math.random() * run.cards.length) | 0];
            C.addCard(run, c.id); C.addCard(run, c.id);
            toast('Carta mejorada: ' + (CARD_BY_ID[c.id] || {}).nombre);
          }
        } else {
          const d = GATE_DEFS[(Math.random() * GATE_DEFS.length) | 0];
          C.addGate(run, d.id, 2);
          toast('Puerta L2: ' + d.nombre);
        }
        run.bossRewardTaken = true;
        sfx('buy');
        openShop();
      };
    });
    // panel de build dentro de la tienda
    const bi = $('ovSheet').querySelector('#shopBuild');
    if (bi) bi.innerHTML = buildHTML(run);
    fitSheetSoon();
  }
  function rcColor(r) { return r === 'rara' ? '#7bdff2' : r === 'epica' ? '#c084fc' : '#8ba0c2'; }

  function openDead() {
    const run = S.run;
    if (!run) return;
    const rec = run.score > S.best;
    if (rec) { S.best = Math.round(run.score); save(KEY.best, S.best); }
    const ghostNew = saveGhost(run);                       // v28
    const dailyRes = finishDaily(run);                     // v29
    const heatRes = applyNyxHeat(run);                     // v31
    pushHistory(run, false);                               // v32 · historial
    const brokenLoop = (run.loop || 0) > 0 && S.loop;
    if (brokenLoop) { S.loop = null; save(KEY.loop, null); }
    if (run.legacyEarned) { S.legacy += run.legacyEarned; save(KEY.legacy, S.legacy); }
    const tr = run.track;
    const _mk = C.MODE_BY_ID[run.mode] || C.MODE_BY_ID.classic;
    let h = '<h1>' + (run.mode === 'rush' ? 'Se acabó el tiempo'
      : run.mode === 'lab' ? 'Puzle no superado'
        : run.mode === 'duel' ? 'Fin del duelo'
          : run.mode === 'season' ? 'Fin de la temporada' : 'Fin de la run') +
      ' <span>· ' + (run.mode === 'classic' ? 'ante ' + (run.ante || 1) : _mk.nombre.toLowerCase()) + '</span></h1>';
    h += '<div class="sub">' + (run.deadReason || 'La run ha terminado.') + '</div>';
    // v32 · qué modo era y qué te ha faltado en sus términos
    if (run.mode === 'rush') {
      h += '<div class="modekick" style="--mc:#7bdff2"><span class="mk-ic">◷</span><span><b>VUELTA RÁPIDA · ' +
        fmt(run.scoreStage) + ' de ' + fmt(run.goal) + '</b><em>Te quedaste a <b>' + fmt(Math.max(0, run.goal - run.scoreStage)) +
        '</b> puntos en ' + Math.round(run.lapsStage) + ' vueltas. ' + (run.rushOut ? 'El reloj llegó antes que la meta.' : 'El motor dijo basta antes que el reloj.') +
        '</em></span></div>';
    } else if (run.mode === 'season' && run.season) {
      h += '<div class="modekick season" style="--mc:#fbbf24"><span class="mk-ic">⇉</span><span><b>TEMPORADA · CIRCUITO ' +
        run.season.leg + ' DE ' + run.season.legs + '</b><em>Llegaste a ' + ((run.track && run.track.nombre) || '') +
        ' y ahí se acabó. Cada circuito que pasas se queda en el currículum.</em></span></div>';
    } else if (run.mode === 'duel') {
      h += '<div class="modekick" style="--mc:#f87171"><span class="mk-ic">⚔</span><span><b>DUELO · NYX ' +
        (run.duelLost ? 'HA GANADO' : 'no te ha pillado') + '</b><em>' +
        (run.duelLost ? 'Te sacó <b>' + fmt(Math.max(0, (run.duel ? run.duel.nyx : 0) - run.scoreStage)) +
          '</b> puntos en el último tramo. La revancha se paga con vueltas, no con excusas.' : 'Has llegado a la meta de la ciega.') +
        '</em></span></div>';
    } else if (run.mode === 'lab' && run.lab) {
      const rec = labSave(run.lab.id, run.scoreStage, false);
      h += '<div class="modekick" style="--mc:#c084fc"><span class="mk-ic">⊞</span><span><b>PUZLE · ' + run.lab.nombre +
        '</b><em>Meta ' + fmt(run.goal) + ', te quedaste en ' + fmt(run.scoreStage) + ' (récord ' + fmt(rec.best) +
        ' tras ' + rec.tries + ' intento' + (rec.tries === 1 ? '' : 's') + ').</em></span></div>';
    } else if (run.mode === 'arch' && run.arch) {
      h += '<div class="modekick" style="--mc:' + run.arch.color + '"><span class="mk-ic">' + run.arch.icono +
        '</span><span><b>A LA FUERZA · ' + run.arch.nombre + '</b><em>Arquetipo ' + (run.archOn ? 'mantenido' : 'perdido') +
        ' en la última vuelta. El bonus era ×' + C.CFG.archMult.toFixed(1) + '.</em></span></div>';
    }
    h += nyxCard('punish', null, 0, run.ante || 1);
    if (rec) h += '<div class="banner big" style="position:static;display:inline-block;margin-bottom:10px">¡NUEVO RÉCORD!</div>';
    if (brokenLoop) h += '<div class="endlessbar loopbar"><span class="eb-ic">◍</span><span><b>El Bucle ' + run.loop + ' se ha roto.</b> Vuelves al asfalto normal: las maldiciones se quedan atrás… y el récord de Bucle (' + (S.meta.loopBest || run.loop) + ') se guarda.</span></div>';
    if (ghostNew) h += '<div class="howto ghostbar">👻 <b>Nuevo espectro.</b> Tu ritmo queda guardado en ' + (run.track ? run.track.nombre : 'este circuito') + ': la próxima run correrás contra él.</div>';
    if (dailyRes) h += dailyResultHTML(dailyRes);
    if (heatRes) h += nyxHeatHTML(heatRes);
    h += '<div class="result">' +
      box('Puntuación', fmt(run.score)) + box('Ante', String(run.ante || 1)) + box('Ciegas', String(run.stage)) + box('Jefes', String(run.stat.bossesBeaten || 0)) + box('Vueltas', String(run.laps)) +
      box('Oro ganado', fmt(run.goldEarned)) + box('Mejor combo', 'x' + (run.comboMult || 1).toFixed(2)) +
      box('Vel. máx.', Math.round(run.stat.maxSpeed || 0) + '') + box('Super vueltas', String(run.stat.superLaps || 0)) +
      box('Cartas', String(run.cards.length)) + box('Reliquias', String(run.charms.length)) + box('Legado +' + (run.legacyEarned || 0), '◈ ' + Math.floor(S.legacy)) +
      '</div>';
    h += '<div class="howto"><span><b>Circuito:</b> ' + tr.nombre + ' · <b>Coche:</b> ' + (C.carById(run.carId) || {}).nombre +
      ' · <b>Combos:</b> ' + S.seen.size + '/' + COMBOS.length + ' descubiertos</span></div>';
    const _fresh = syncMeta(run);
    if (_fresh.length) { h += unlockHTML(_fresh); sfx('achv'); }
    if (run.newAchv && run.newAchv.length) {
      h += '<h2>Logros desbloqueados</h2><div class="achlist">';
      for (const id of run.newAchv) { const a = ACHIEVEMENTS.find((x) => x.id === id); if (a) h += '<div class="ach"><span class="ic" style="color:#ffd166">★</span><span><span class="nm">' + a.nombre + '</span><div class="ds">' + a.desc + '</div></span></div>'; }
      h += '</div>';
    }
    // post-mortem con cifras: qué faltó y cuánto
    const lack = Math.max(0, run.deficit || 0);
    const ppl = Math.max(1, Math.round(run.totLapScore || 0));
    const need = Math.max(1, Math.round(run.goal / Math.max(1, Math.round(run.lapsStage || 1))));
    h += '<div class="howto"><b>Qué ha pasado:</b> te faltaron <b>' + fmt(lack) + '</b> puntos (' +
      Math.round(100 * lack / Math.max(1, run.goal)) + ' % de la meta). En la última vuelta hacías <b>' + fmt(ppl) +
      '</b> y esta ciega pedía <b>' + fmt(need) + '</b> por vuelta: ' +
      (ppl < need ? 'te faltaba potencia, no suerte.' : 'llegaste, pero el depósito se quedó corto.') + '</div>';
    const _dup = run.mode === 'lab' || run.mode === 'rush';          // v32: estos modos se repiten enteros
    const canRetry = !!S.snapJson && !S.snapUsed && !run.noRetry && !_dup;   // v29: el diario no tiene revancha
    h += '<div class="btnrow"><button class="btn" id="btnMenu2">Menú</button>' +
      (canRetry ? '<button class="btn primary" id="btnRetry">Repetir la ciega que te mató</button>' : '') +
      '<button class="btn' + (canRetry ? '' : ' primary') + '" id="btnAgain">Nueva run</button></div>' +
      (canRetry ? '<div class="howto" style="margin-top:8px">Una revancha por run: vuelves a la misma ciega con el mismo build y el mismo tiempo.</div>' : '');
    $('ovSheet').innerHTML = h; fitSheetSoon();
    nyxMount('nyxCv', 'punish', 'hero', { weather: run.weather && run.weather.id });
    $('btnAgain').onclick = () => { sfx('click'); S.mode = run.mode || S.mode; if (run.mode === 'lab' && run.lab) S.labId = run.lab.id; startRun(); };
    const _again2 = $('btnAgain');
    if (_again2) {
      if (run.mode === 'lab') _again2.textContent = 'Repetir el puzle';
      else if (run.mode === 'rush') _again2.textContent = 'Otra vuelta rápida';
      else if (run.mode === 'season') _again2.textContent = 'Nueva temporada';
    }
    const _bLab = $('btnMenu2');
    if (_bLab) _bLab.onclick = () => {
      S.run = null;
      if (run.mode === 'lab') { S.mode = 'lab'; ovOpen('lab'); } else ovOpen('setup');
    };
    $('btnMenu2').onclick = () => { S.run = null; ovOpen('setup'); };
    const br = $('btnRetry');
    if (br) br.onclick = () => {
      sfx('click');
      const back = restoreSnap(S.snapJson);
      if (!back) { toast('No se pudo recuperar la ciega'); return; }
      S.snapUsed = true;
      S.run = back; S.selGate = null; S.pickSlot = null;
      setTrack(back.track); R.trail.length = 0; makePool();
      J.shake = 0; J.flash = 0; J.aura = 0;
      syncFxState(back);
      setTab('puertas');
      updateHUD(true); renderAll();
      ovOpen('blind');
      toast('Revancha: misma ciega, mismo build');
    };
    sfx('dead');
  }
  function box(k, v) { return '<div class="resbox"><div class="k">' + k + '</div><div class="v">' + v + '</div></div>'; }
  // v29 · bloque de resultado del desafío diario (muerte y victoria)
  // v31 · el resentimiento que has ganado esta run se queda para siempre (tope 100)
  function applyNyxHeat(run) {
    if (!run || !run.nyxHeatGain) return null;
    const before = S.meta.nyxHeat || 0;
    const after = Math.min(100, before + run.nyxHeatGain);
    S.meta.nyxHeat = after; save(KEY.meta, S.meta);
    return { before, after, gain: run.nyxHeatGain, tier: C.nyxTier(after) };
  }
  function nyxHeatHTML(h) {
    if (!h) return '';
    const up = h.after > h.before;
    return '<div class="nyxread heats" style="--nc:' + h.tier.color + '">' +
      '<span class="nr-ic">☠</span>' +
      '<span class="nr-txt"><b>NYX · RESENTIMIENTO ' + h.after + '/100' + (up ? ' <em class="hg">+' + h.gain + '</em>' : '') + '</b>' +
      '<span class="nr-say">' + (h.tier.n >= 3 ? '«Vas a pagar cada vuelta que me has aguantado.»' : h.tier.n >= 1 ? '«Me acuerdo de tu cara, tronco.»' : '«Ni te había visto, la verdad.»') + '</span>' +
      '<em><b>' + h.tier.nombre + '</b> · te lee a partir del ' + Math.round(h.tier.umbral * 100) + ' % de vueltas, ' +
      'paga <b>+' + Math.round((h.tier.pago - 1) * 100) + ' %</b> de oro y sube la meta de los jefes un <b>' + Math.round((h.tier.jefe - 1) * 100) + ' %</b>.</em></span></div>';
  }
  function dailyResultHTML(r) {
    return '<div class="endlessbar dailybar"><span class="eb-ic">◈</span><span><b>Desafío diario ' + dayLabel(r.day) + ' · ' + fmt(r.score) + ' puntos.</b> ' +
      'Racha <b>' + r.streak + ' día' + (r.streak === 1 ? '' : 's') + '</b> · mejor diario ' + fmt(r.best) +
      ' · +◈' + r.reward + ' de legado por presentarte. Vuelve mañana para no romper la cadena.</span></div>';
  }

  function openWin() {
    const run = S.run;
    if (!run) return;
    run.won = true;
    const ghostNewW = saveGhost(run);                      // v28
    const dailyResW = finishDaily(run);                    // v29
    const heatResW = applyNyxHeat(run);                    // v31
    pushHistory(run, true);                                // v32 · historial
    if (run.score > S.best) { S.best = Math.round(run.score); save(KEY.best, S.best); }
    if (run.legacyEarned) { S.legacy += run.legacyEarned; save(KEY.legacy, S.legacy); run.legacyEarned = 0; }
    const _mw = C.MODE_BY_ID[run.mode] || C.MODE_BY_ID.classic;
    const _modoWin = run.mode && run.mode !== 'classic';
    let h = _modoWin
      ? '<h1>' + (run.mode === 'rush' ? '¡Vuelta rápida superada!' : run.mode === 'lab' ? '¡Puzle superado!'
        : run.mode === 'season' ? '¡Temporada completada!' : run.mode === 'duel' ? '¡Le has ganado el duelo a Nyx!' : '¡Run completada!') +
        ' <span>· ' + _mw.nombre.toLowerCase() + '</span></h1>'
      : '<h1>¡Run completada! <span>· ' + CFG.anteMax + ' ante</span></h1>';
    h += '<div class="sub">' + (_modoWin
      ? (run.mode === 'rush' ? 'Meta de ' + fmt(run.goal) + ' en ' + Math.round(run.rush ? run.rush.total - run.rush.left : 0) + ' s. Has hecho <b>' + fmt(run.scoreStage) + '</b>.'
        : run.mode === 'lab' ? 'Has resuelto el puzle con <b>' + fmt(run.scoreStage) + '</b> puntos.'
          : run.mode === 'season' ? 'Los ' + run.season.legs + ' circuitos, del tirón. Puntuación final: <b>' + fmt(run.score) + '</b>.'
            : 'Has llegado a la meta antes que Nyx (' + fmt(run.duel ? run.duel.nyx : 0) + ' puntos suyos). Total: <b>' + fmt(run.score) + '</b>.')
      : 'Has superado el último jefe. Puntuación final: <b>' + fmt(run.score) + '</b>.') + '</div>';
    if (run.mode === 'lab' && run.lab) {
      const rec = labSave(run.lab.id, run.scoreStage, true);
      h += '<div class="modekick" style="--mc:#c084fc"><span class="mk-ic">⊞</span><span><b>LABORATORIO · ' + run.lab.nombre +
        '</b><em>Meta ' + fmt(run.goal) + ' batida con ' + fmt(run.scoreStage) + '. Récord: ' + fmt(rec.best) +
        ' · puzles resueltos: ' + C.LABS.filter((l) => labRec(l.id).wins > 0).length + '/' + C.LABS.length + '.</em></span></div>';
    }
    if (run.mode === 'season' && run.season) {
      h += '<div class="modekick season" style="--mc:#fbbf24"><span class="mk-ic">⇉</span><span><b>TEMPORADA COMPLETA · ' +
        run.season.legs + ' CIRCUITOS</b><em>' + run.season.tracks.map((id) => (C.trackById(id) || {}).nombre || id).join(' · ') + '</em></span></div>';
      const _sb = S.meta.seasonBest || 0;
      if (run.score > _sb) { S.meta.seasonBest = Math.round(run.score); save(KEY.meta, S.meta); }
    }
    h += nyxCard('win', null, 0, run.ante || 1);
    h += '<div class="result">' + box('Puntuación', fmt(run.score)) + box('Antes', String(run.ante)) + box('Ciegas', String(run.stage)) +
      box('Jefes', String(run.stat.bossesBeaten || 0)) + box('Vueltas', String(run.laps)) + box('Mejor combo', 'x' + (run.comboMult || 1).toFixed(2)) +
      box('Cartas', String(run.cards.length)) + box('Reliquias', String(run.charms.length)) + box('Legado', '◈ ' + Math.floor(S.legacy)) + '</div>';
    const _freshW = syncMeta(run);
    if (_freshW.length) { h += unlockHTML(_freshW); }
    h += '<div class="howto"><span><b>¿Y ahora?</b> Puedes seguir en <b>modo sin fin</b>: las metas siguen creciendo y el récord y el legado siguen contando.</span></div>';
    if (ghostNewW) h += '<div class="howto ghostbar">👻 <b>Nuevo espectro.</b> Tu ritmo queda guardado: la próxima run en este circuito correrá contra él.</div>';
    if (heatResW) h += nyxHeatHTML(heatResW);
    if (dailyResW) {
      h += dailyResultHTML(dailyResW);
      h += '<div class="btnrow" style="margin-top:10px"><button class="btn" id="btnDailySee">Ver el desafío de hoy</button></div>';
    }
    const lv = (run.loop || 0) + 1;
    if (_modoWin) {
      h += '<div class="btnrow"><button class="btn" id="btnWinMenu">Menú</button>' +
        '<button class="btn primary" id="btnWinNew">' + (run.mode === 'lab' ? 'Siguiente puzle' : run.mode === 'rush' ? 'Otra vuelta rápida' : 'Nueva run') + '</button></div>';
      $('ovSheet').innerHTML = h; fitSheetSoon();
      nyxMount('nyxCv', 'win', 'hero', { weather: run.weather && run.weather.id });
      sfx('clear');
      $('btnWinMenu').onclick = () => { S.run = null; S.loop = null; save(KEY.loop, null); ovOpen(run.mode === 'lab' ? 'lab' : 'setup'); };
      $('btnWinNew').onclick = () => {
        sfx('click');
        if (run.mode === 'lab' && run.lab) {
          const nx = C.LABS[labIndex(run.lab.id) + 1];
          if (nx) { S.labId = nx.id; S.mode = 'lab'; S.run = null; startRun(); return; }
          S.mode = 'lab'; S.run = null; ovOpen('lab'); return;
        }
        S.mode = run.mode; S.run = null; startRun();
      };
      return;
    }
    h += '<div class="loopstrip"><div class="ls-t"><b>◍ EL BUCLE ' + lv + '</b>' +
      '<em>Vuelve a empezar con lo puesto: te llevas <b>1 carta</b> y aceptas <b>1 maldición</b> más. ' +
      'A cambio, todo puntúa <b>×' + (1 + 0.30 * lv).toFixed(2) + '</b> desde la primera vuelta.</em></div>' +
      '<button class="btn primary" id="btnWinLoop">Entrar en el Bucle ▸</button></div>';
    h += '<div class="btnrow"><button class="btn" id="btnWinMenu">Menú</button><button class="btn" id="btnWinEndless">Seguir sin fin</button><button class="btn" id="btnWinNew">Nueva run</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    nyxMount('nyxCv', 'win', 'hero', { weather: run.weather && run.weather.id });
    sfx('clear');
    const toMenu = () => { S.run = null; S.loop = null; save(KEY.loop, null); ovOpen('setup'); };
    $('btnWinNew').onclick = toMenu;
    const bds = $('btnDailySee');
    if (bds) bds.onclick = () => { sfx('click'); ovOpen('daily'); };
    const bl = $('btnWinLoop');
    if (bl) bl.onclick = () => { sfx('click'); openLoop(); };
    $('btnWinMenu').onclick = toMenu;
    $('btnWinEndless').onclick = () => {
      if (C.continueEndless(run)) {
        ovClose(); syncFxState(run); setTab('puertas'); updateHUD(true);
        banner('MODO SIN FIN', 'big', '#c084fc');
        ovOpen(run.phase === 'shop' ? 'shop' : 'blind');
      }
    };
  }

  function openDaily() {
    const info = dailyToday();
    const d = S.daily;
    const done = dailyDone(info.day);
    let h = '<h1>Desafío diario <span>· ' + dayLabel(info.day) + '</span></h1>';
    h += '<div class="sub">Una fecha, una semilla: <b>la misma run para todo el mundo</b> (mismo circuito, mismo coche, ' +
      'mismos climas, mismos jefes y misma tienda). Un solo intento. Sin conexión: la semilla sale de la fecha.</div>';
    h += '<div class="dailyinfo">' +
      '<div class="dibox"><span class="dk">Circuito</span><span class="dv">' + info.trackName + '</span></div>' +
      '<div class="dibox"><span class="dk">Coche</span><span class="dv">' + info.carName + '</span></div>' +
      '<div class="dibox"><span class="dk">Kit</span><span class="dv">' + info.kitName + '</span></div>' +
      '<div class="dibox"><span class="dk">Semilla</span><span class="dv">' + info.seed + '</span></div>' +
      '</div>';
    h += '<div class="dailyinfo">' +
      '<div class="dibox"><span class="dk">Racha</span><span class="dv gold">' + (d.streak || 0) + ' día' + ((d.streak || 0) === 1 ? '' : 's') + '</span></div>' +
      '<div class="dibox"><span class="dk">Tu mejor diario</span><span class="dv">' + fmt(d.best || 0) + '</span></div>' +
      '<div class="dibox"><span class="dk">Hoy</span><span class="dv ' + (done ? 'ok' : '') + '">' + (done ? fmt(d.score) + ' pts' : 'sin jugar') + '</span></div>' +
      '<div class="dibox"><span class="dk">Premio</span><span class="dv">+◈ ' + (5 + Math.min(10, d.streak || 0)) + ' al terminar</span></div>' +
      '</div>';
    if (d.history && d.history.length) {
      h += '<h2>Últimos días<span class="h2sub">tu tabla, en este navegador</span></h2><div class="dailyhist">';
      for (const r of d.history.slice().reverse().slice(0, 6)) {
        h += '<div class="dhrow' + (r.day === info.day ? ' cur' : '') + '"><span class="dhd">' + dayLabel(r.day) + '</span>' +
          '<span class="dhs">' + fmt(r.score) + '</span><span class="dhy">' + (r.streak > 1 ? '◈' + r.streak : '') + '</span></div>';
      }
      h += '</div>';
    }
    h += '<div class="btnrow"><button class="btn" id="btnDailyBack">Volver</button>' +
      (done ? '' : '<button class="btn primary" id="btnDailyGo">Jugar el desafío ▸</button>') + '</div>';
    if (done) h += '<div class="howto">Ya está jugado hoy. Vuelve mañana: si no rompes la cadena, la racha sube y el legado también.</div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    $('btnDailyBack').onclick = () => { sfx('click'); ovOpen('setup'); };
    const go = $('btnDailyGo');
    if (go) go.onclick = () => {
      sfx('click');
      S.trackId = info.track; S.carId = info.car; S.kit = info.kit;
      startRun({ daily: info });
    };
  }

  /* ------------------------------------------------------------------
     v28 · EL BUCLE MALDITO (prestigio)
     Al ganar puedes reempezar llevándote una carta y aceptando una maldición
     nueva. Las maldiciones se acumulan para siempre; la puntuación sube +30 %
     por cada vuelta del Bucle. Es la excusa para «una run más».
     ------------------------------------------------------------------ */
  function openLoop() {
    const run = S.run;
    if (!run) { ovOpen('setup'); return; }
    const lv = (run.loop || 0) + 1;
    const cards = run.cards.slice().sort((a, b) => (b.lvl || 1) - (a.lvl || 1) || (b.precio || 0) - (a.precio || 0));
    const shown = cards.slice(0, 12);
    const curses = C.curseOffers(run);
    const fresh = !!S.loopPick && S.loopPick.loop === lv ? S.loopPick : (S.loopPick = {
      loop: lv,
      card: shown.length ? shown[0].id : null,
      lvl: shown.length ? (shown[0].lvl || 1) : 1,
      curse: curses.length ? curses[0].id : null,
    });
    let h = '<h1>El Bucle ' + lv + ' <span>· prestigio</span></h1>';
    h += '<div class="sub">Dejas atrás el ante y vuelves al primer circuito, pero <b>no vuelves con las manos vacías</b>: ' +
      'te llevas una carta de tu build y aceptas una maldición más. Todo lo que hagas puntúa <b>×' + (1 + 0.30 * lv).toFixed(2) + '</b>.</div>';
    if (run.curses.length) {
      h += '<div class="curselist"><b>Maldiciones activas</b>' + run.curses.map((id) => {
        const d = C.CURSE_BY_ID[id];
        return d ? '<span class="cursechip" style="--cc:' + d.color + '">' + d.icono + ' ' + d.nombre + '</span>' : '';
      }).join('') + '</div>';
    }
    h += '<h2>Te llevas una carta<span class="h2sub">' + (cards.length > shown.length ? 'las ' + shown.length + ' más fuertes de ' + cards.length : cards.length + ' en tu build') + '</span></h2>';
    if (!shown.length) h += '<div class="howto">No tienes cartas: entrarás al Bucle sólo con las maldiciones. Valiente.</div>';
    else {
      h += '<div class="loopcards">';
      for (const c of shown) {
        const d = C.CARD_BY_ID[c.id];
        if (!d) continue;
        h += '<button class="loopcard' + (fresh.card === c.id ? ' on' : '') + '" data-card="' + c.id + '" data-lvl="' + (c.lvl || 1) + '">' +
          '<span class="lc-ic">' + (d.icono || '▣') + '</span><span class="lc-n">' + d.nombre +
          ((c.lvl || 1) > 1 ? ' <em>niv ' + c.lvl + '</em>' : '') + '</span></button>';
      }
      h += '</div>';
    }
    h += '<h2>Y aceptas una maldición<span class="h2sub">para siempre</span></h2>';
    if (!curses.length) h += '<div class="howto">Ya cargas con todas las maldiciones que existen. El Bucle sólo te da la bonificación.</div>';
    else {
      h += '<div class="contracts curses">';
      for (const d of curses) {
        h += '<button class="contract' + (fresh.curse === d.id ? ' on' : '') + '" data-curse="' + d.id + '" style="--cc:' + d.color + '">' +
          '<span class="ci">' + d.icono + '</span><span class="cn">' + d.nombre + '</span><span class="cd">' + d.desc + '</span></button>';
      }
      h += '</div>';
    }
    h += '<div class="btnrow"><button class="btn" id="btnLoopBack">Volver</button><button class="btn primary" id="btnLoopGo">Empezar el Bucle ' + lv + ' ▸</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    document.querySelectorAll('[data-card]').forEach((b) => {
      b.onclick = () => {
        fresh.card = b.dataset.card; fresh.lvl = parseInt(b.dataset.lvl, 10) || 1;
        document.querySelectorAll('[data-card]').forEach((x) => x.classList.toggle('on', x === b));
        sfx('click');
      };
    });
    document.querySelectorAll('[data-curse]').forEach((b) => {
      b.onclick = () => {
        fresh.curse = b.dataset.curse;
        document.querySelectorAll('[data-curse]').forEach((x) => x.classList.toggle('on', x === b));
        sfx('click');
      };
    });
    $('btnLoopBack').onclick = () => { sfx('click'); ovOpen(run.won ? 'win' : 'dead'); };
    $('btnLoopGo').onclick = () => {
      sfx('click');
      S.loop = { n: lv, curses: run.curses.concat(fresh.curse ? [fresh.curse] : []), card: fresh.card, lvl: fresh.lvl || 1 };
      save(KEY.loop, S.loop);
      S.meta.loopBest = Math.max(S.meta.loopBest || 0, lv); save(KEY.meta, S.meta);
      S.trackId = run.track ? run.track.id : S.trackId;
      S.carId = run.carId || S.carId;
      S.kit = run.kit || S.kit;
      S.loopPick = null;
      startRun();
    };
  }

  function openPause() {
    const run = S.run;
    if (!run) { ovOpen('setup'); return; }
    let h = '<h1>Pausa <span>· ante ' + (run.ante || 1) + ' · ' + (run.boss ? run.boss.nombre : run.blind.nombre) + '</span></h1>';
    h += '<div class="result">' + box('Puntos', fmt(run.scoreStage) + ' / ' + fmt(run.goal)) + box('Oro', String(Math.floor(run.gold))) +
      box('Vueltas', String(run.lapsStage)) + box('Velocidad', Math.round(run.speed) + '') + '</div>';
    if (run.boss) h += '<div class="nextblind" style="border-color:#7f2b2b"><span style="color:#ef4444;font-size:16px">' + run.boss.icono + '</span><span><div class="nb-t" style="color:#f87171">Jefe</div><div class="nb-n">' + run.boss.nombre + ' — ' + run.boss.desc + '</div></span></div>';
    h += '<div class="howto"><span><b>Colocación:</b> clic en una puerta y luego en una ranura vacía · clic en una puerta ya colocada la retira · <b>A</b> recoloca todo automáticamente.</span></div>';
    h += '<div class="btnrow"><button class="btn" id="btnAbandon">Abandonar</button><button class="btn" id="btnProg3">Progreso</button><button class="btn" id="btnSet2">Ajustes</button><button class="btn primary" id="btnResume">Continuar</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    $('btnResume').onclick = () => { if (blindPending) ovOpen('blind'); else ovClose(); };
    $('btnSet2').onclick = () => ovOpen('settings');
    $('btnProg3').onclick = () => { sfx('click'); ovOpen('prog'); };
    $('btnAbandon').onclick = () => {
      if (!confirm('¿Abandonar la run? Contará como derrota.')) return;
      run.phase = 'dead';
      run.deadReason = 'Abandonaste la run.';
      run.legacyEarned = Math.round(run.stage * 1.2);
      ovOpen('dead');
    };
  }

  function blurInfo(b, run) {
    const gm = (b.modDef && b.modDef.mod && b.modDef.mod.goal) || 1;
    return Math.round(b.base * gm * (run.goalMult || 1));
  }
  function buildHTML(run) {
    const st = run.stats || {};
    const cell = (k, v, c) => '<div><div class="bk">' + k + '</div><div class="bv" style="color:' + (c || '#e9eefb') + '">' + v + '</div></div>';
    let h = '<div class="buildbox">';
    h += cell('Combos', 'x' + (run.comboMult || 1).toFixed(2), '#7bdff2');
    h += cell('Puntuación', 'x' + (st.scoreMult || 1).toFixed(2), '#f472b6');
    h += cell('Oro', 'x' + (st.goldMult || 1).toFixed(2), '#ffd166');
    h += cell('Puertas', 'x' + (st.gatePow || 1).toFixed(2), '#c084fc');
    h += cell('Velocidad', Math.round(run.speed), '#e9eefb');
    h += cell('Desgaste/vuelta', (st.wearPerLap || 0).toFixed(2), '#fbbf24');
    h += cell('Vueltas/ciega', Math.round(((run.lapBase || CFG.fuelMax) * (st.fuelMaxMult || 1))), '#4ade80');
    h += '</div>';
    const anteN = run.ante || 1;
    const wMul = 1 + 0.09 * (anteN - 1);
    h += '<div class="press' + (anteN >= 5 ? ' hard' : '') + '">Presión del ante ' + anteN +
      ': desgaste x' + wMul.toFixed(2) +
      (anteN >= 5 ? ' — el motor sufre: o compras <b>vueltas</b> (taller) o bajas el desgaste (refrigeración, límite de velocidad).'
        : ' — cada ante suma +9 % de desgaste por vuelta. El combustible son tus <b>vueltas</b>: cada puerta de Repostaje te devuelve una.') + '</div>';
    let chips = '';
    for (const c of run.charms) { const d = CHARM_BY_ID[c.id]; if (d) chips += '<span style="border-color:#4a3a1a;color:#fbbf24">' + d.icono + ' ' + d.nombre + '</span>'; }
    const topCards = run.cards.slice().sort((a, b) => b.lvl - a.lvl).slice(0, 5);
    for (const c of topCards) { const d = CARD_BY_ID[c.id]; if (d) chips += '<span>' + d.icono + ' ' + d.nombre + (c.lvl > 1 ? ' L' + c.lvl : '') + '</span>'; }
    const big = run.gates.filter((g) => g.lvl >= 3).slice(0, 3);
    for (const g of big) { const d = GATE_BY_ID[g.defId]; if (d) chips += '<span style="color:' + d.color + '">' + d.icono + ' ' + shortGate(d) + ' L' + g.lvl + '</span>'; }
    if (chips) h += '<div class="buildchips">' + chips + '</div>';
    return h;
  }

  function openBlind() {
    const run = S.run;
    if (!run) { ovOpen('setup'); return; }
    // retrato del estado justo ANTES de jugar esta ciega (para la revancha)
    if (!S.snapUsed && !run.noRetry) S.snapJson = snapRun();
    const ante = run.ante || 1;
    const plan = C.anteBlinds(run, ante);
    const idx = run.blindIdx || 0;
    const isBoss = run.blind && run.blind.id === 'boss';
    // v32 · el laboratorio y la vuelta rápida no tienen antes: una sola ciega y ya
    if (run.mode === 'lab' || run.mode === 'rush') {
      const esLab = run.mode === 'lab';
      const m = C.MODE_BY_ID[run.mode];
      const lab = esLab ? C.labById(run.lab.id) : null;
      let hh = '<h1>' + (esLab ? 'Puzle ' + (labIndex(run.lab.id) + 1) + ' <span>· ' + lab.nombre + '</span>'
        : m.icono + ' Vuelta rápida <span>· ' + C.CFG.rushTime + ' segundos</span>') + '</h1>';
      hh += modeKickerHTML(run);
      hh += '<div class="blindrow solo"><div class="blindcard cur" style="color:' + (esLab ? '#c084fc' : '#7bdff2') + '">' +
        '<div class="bh" style="color:' + (esLab ? '#c084fc' : '#7bdff2') + '">' +
        (esLab ? C.MODE_BY_ID.lab.icono + ' ' + lab.nombre : C.MODE_BY_ID.rush.icono + ' ' + ((run.track && run.track.nombre) || 'Vuelta rápida')) + '</div>' +
        '<div class="bg" style="color:' + (esLab ? '#c084fc' : '#7bdff2') + '">' + fmt(run.goal) + '</div>' +
        '<div class="bd">' + (esLab ? lab.gates.length + ' puertas fijas · ' + (lab.cards.length + lab.charms.length) + ' piezas extra'
          : 'Meta del circuito · reloj de ' + C.CFG.rushTime + ' s') + '</div></div></div>';
      // previsión honesta: vueltas que te quedan y puntos por vuelta que necesitas
      const lapsAv = Math.max(1, Math.round(run.fuelMax || C.CFG.laps.big));
      hh += '<div class="howto"><span><b>Meta ' + fmt(run.goal) + '</b> · te quedan <b>' + lapsAv + '</b> vueltas de combustible · ' +
        'necesitas <b>' + fmt(Math.ceil(run.goal / lapsAv)) + '</b> por vuelta' +
        (esLab ? ' · build: ' + lab.gates.map((g) => (C.GATE_BY_ID[g] || {}).nombre || g).join(' + ') : '') + '.</span></div>';
      hh += '<div class="btnrow"><button class="btn" id="btnModeMenu">Menú</button>' +
        (esLab ? '<button class="btn" id="btnModeLab">Laboratorio</button>' : '') +
        '<button class="btn primary" id="btnModeGo">' + (esLab ? 'Empezar el puzle' : 'Arrancar el cronómetro') + '</button></div>';
      $('ovSheet').innerHTML = hh; fitSheetSoon();
      $('btnModeGo').onclick = () => { sfx('click'); ovClose(); if (S.run) { S.run.paused = false; S.paused = false; updateSpeedUI(); } };
      $('btnModeMenu').onclick = () => { S.run = null; ovOpen('setup'); };
      const bl2 = $('btnModeLab');
      if (bl2) bl2.onclick = () => { S.run = null; ovOpen('lab'); };
      return;
    }
    let h = run.mode === 'season'
      ? '<h1>Temporada ' + run.season.leg + '/' + run.season.legs + ' <span>· ' + ((run.track && run.track.nombre) || '') + '</span></h1>'
      : '<h1>Ante ' + ante + ' <span>· ' + (isBoss ? 'ciega jefe' : (run.blind.nombre || '').toLowerCase()) + '</span></h1>';
    h += '<div class="sub">Supera la meta de la ciega sin quedarte sin combustible ni romper el motor. Cada ciega superada abre la tienda; los <b>jefes</b> cambian las reglas.</div>';
    if (run.daily) h += '<div class="endlessbar dailybar"><span class="eb-ic">◈</span><span><b>Desafío diario · ' + run.daily.label +
      ' (semilla ' + run.daily.seed + ').</b> Misma run para todo el mundo: mismo circuito, mismos climas, mismos jefes y misma tienda. ' +
      'Un solo intento, sin revancha.</span></div>';
    if (run.endless) h += '<div class="endlessbar"><span class="eb-ic">\u221e</span><span><b>Modo sin fin</b> — ya no hay techo: cada ante sube la meta y el desgaste. Aquí solo se trata de aguantar y de hacer récord.</span></div>';
    if (run.mode && run.mode !== 'classic') h += modeKickerHTML(run);
    h += '<div class="blindrow">';
    plan.forEach((b, i) => {
      const cls = i < idx ? 'done' : i === idx ? 'cur' : 'future';
      const col = b.blind.color;
      h += '<div class="blindcard ' + cls + (b.blind.id === 'boss' ? ' boss' : '') + '" style="color:' + col + '">' +
        '<div class="bh" style="color:' + col + '">' + b.blind.icono + ' ' + b.blind.nombre + '</div>' +
        '<div class="bg" style="color:' + col + '">' + fmt(blurInfo(b, run)) + '</div>' +
        (i === idx ? '<span class="nowbadge" style="background:' + col + '">AHORA</span>' : '') +
        '<div class="bd">' + (b.boss ? 'Jefe: ' + b.boss.nombre : (b.blind.id === 'big' && b.modDef && b.modDef.id !== 'nada' ? 'Ambiente: ' + b.modDef.nombre : 'Sin reglas especiales')) + '</div>' +
        (b.boss ? '<div class="bossfx"><span class="ic">' + b.boss.icono + '</span><span>' + b.boss.desc + '</span></div>' : '') +
        '</div>';
    });
    h += '</div>';
    if (isBoss) {
      // la tarjeta de Nyx ya lleva la regla del jefe y el cielo extremo: no se repite
      h += nyxCard('taunt', run.boss, run.goal, run.ante || 1, run.weather);
    }
    if (!isBoss) h += '<div class="nextblind" style="background:linear-gradient(90deg,#101a29,#0b1220);border-color:#24344f">' +
      '<span><div class="nb-t">Meta de la ciega</div><div class="nb-n">' + (run.boss ? run.boss.nombre + ' · ' + fmt(run.goal) : run.blind.nombre + ' · ' + fmt(run.goal)) + '</div></span>' +
      '<span class="nb-g" style="color:#ffd166">◈ ' + Math.floor(run.gold) + '</span>' +
      '<span style="font-family:var(--mono);color:#8ba0c2;font-size:11.5px">' + (run.cards.length + run.charms.length) + ((run.cards.length + run.charms.length) === 1 ? ' pieza de build' : ' piezas de build') + '</span></div>';
    // v30 · la contramedida de Nyx, dicha en su cara antes de correr
    if (run.nyxNow) {
      const nz = run.nyxNow;
      h += '<div class="nyxread" style="--nc:' + nz.color + '">' +
        '<span class="nr-ic">' + nz.icono + '</span>' +
        '<span class="nr-txt"><b>NYX TE HA LEÍDO</b>' +
        '<span class="nr-say">«' + nz.say + '»</span>' +
        '<em><b>' + nz.nombre + '</b> · ' + nz.desc +
        (run.boss ? ' <span class="nr-why">No toca la regla del jefe: sólo aprieta la meta.</span>' : '') +
        ' <span class="nr-why">Tu muleta: ' + nz.label + ' (' + Math.round(nz.share * 100) + ' % de las vueltas).</span></em></span></div>';
    }
    // v22/v23 · el clima de la ciega: Nyx se pone el modelo del cielo y lo dice
    let wxSay = null;
    if (run.weather) {
      const w = run.weather;
      const l = nyxWxLine(w.id);
      wxSay = l;
      h += '<div class="nyxstrip wxstrip' + (w.extremo ? ' extremo' : '') + '" style="--wx:' + w.color + '">' +
        '<canvas id="nyxWxCv" class="nyxmini" aria-hidden="true"></canvas>' +
        '<div class="nyxs-txt"><b style="color:' + w.color + '">NYX · ' + w.icono + ' ' + w.nombre.toUpperCase() +
        (w.extremo ? '<span class="wxbadge">CIELO EXTREMO</span>' : '') + '</b>' +
        '<span>' + (l ? l.t : w.desc) + '</span>' +
        '<em class="nyxstrip-bpm"><b>REGLA</b> ' + (w.mecDesc || w.desc) + '</em></div></div>';
    }
    const lapsAvail = Math.max(1, Math.round(((CFG.laps[run.blind.id] || CFG.fuelMax) + (run.extraLaps || 0)) * ((run.stats && run.stats.fuelMaxMult) || 1)));
    const hasData = (run.laps || 0) > 0;
    const est = Math.max(1, Math.round((CFG.baseScorePerLap + ((run.stats && run.stats.scoreFlatLap) || 0)) *
      ((run.stats && run.stats.scoreMult) || 1) * Math.pow(run.speed / CFG.baseSpeed, CFG.speedExp)));
    const ppl = hasData ? Math.max(1, Math.round(run.totLapScore || 0)) : est;
    const need = Math.ceil(run.goal / lapsAvail);
    const ok = ppl >= need;
    // v22: la previsión deja de ser un oráculo. Se da un RANGO y el riesgo.
    const hist = (run.lapScores || []).slice(-6).filter((x) => x > 0);
    const sd = hist.length >= 3
      ? Math.sqrt(hist.reduce((a, x) => a + (x - ppl) * (x - ppl), 0) / hist.length) / Math.max(1, ppl)
      : 0.22;                        // varianza típica cuando aún no hay datos
    const lo = Math.max(1, Math.round(ppl * (1 - sd)));
    const hi = Math.max(lo + 1, Math.round(ppl * (1 + sd)));
    const risk = Math.max(0, Math.min(100, Math.round(100 * (need - lo) / Math.max(1, hi - lo))));
    const wxMec = (run.weather && run.weather.mec && run.weather.mec.id) || '';
    const noForecast = wxMec === 'ceguera' || run.contractSel === 'ciego';   // v24 ventisca · v28 contrato «A ciegas»
    h += '<div class="wall' + (!hasData ? ' mid' : ok ? ' ok' : ' bad') + (noForecast ? ' blind' : '') + '">' +
      '<div><div class="wk">Haces por vuelta</div><div class="wv">' + (noForecast ? '— ?' : fmt(lo) + '-' + fmt(hi)) + '</div></div>' +
      '<div><div class="wk">Necesitas por vuelta</div><div class="wv">' + fmt(need) + '</div></div>' +
      '<div><div class="wk">Combustible</div><div class="wv">' + Math.round(run.fuel) + ' l</div></div>' +
      '<div class="wmsg">' + (noForecast
        ? '<b>Ceguera:</b> la ventisca te tapa la previsión. Sabes lo que necesitas, no lo que vas a hacer.'
        : !hasData
        ? 'Primera vuelta de la run: el rango sale de tu build actual. Da una vuelta y se afina.'
        : risk <= 0
          ? 'Vas sobrado: hasta con tu peor vuelta llegas. Si cierras pronto, el combustible que te sobre <b>se paga en oro</b>.'
          : risk >= 100
            ? 'No llegas ni con tu mejor vuelta: <b>compra potencia o vueltas antes de entrar</b>.'
            : 'Vas justo: <b>' + risk + '%</b> de las vueltas te dejarían corto. Aquí se decide la ciega.') +
      '</div></div>';
    h += '<div class="howto" style="margin:8px 0 10px"><b>Combustible = límite</b>: la ciega acaba cuando llegas a la meta o cuando vacías el depósito. ' +
      'Cada litro que te sobre al cerrar se paga a <b>' + CFG.leftFuel(run.stage).toFixed(1) + ' ◈</b>.</div>';
    // ---- v28 · CONTRATO OPCIONAL: riesgo a cambio de oro ----
    if (!run.contractOffers || run.contractOffers.stage !== run.stage) {
      run.contractOffers = { stage: run.stage, list: C.contractOffers() };
      run.contractSel = null;
    }
    const cOffs = run.contractOffers.list;
    h += '<h2>Contrato <span class="h2sub">opcional · se cobra en oro al cerrar</span></h2><div class="contracts">';
    for (const d of cOffs) {
      const on = run.contractSel === d.id;
      h += '<button class="contract' + (on ? ' on' : '') + '" data-c="' + d.id + '" style="--cc:' + d.color + '">' +
        '<span class="ci">' + d.icono + '</span><span class="cn">' + d.nombre + '</span>' +
        '<span class="cd">' + d.desc + '</span>' +
        '<span class="cp">' + (d.pago > 1 ? '◈ +' + Math.round((d.pago - 1) * 100) + ' %' : 'sin prima') + '</span></button>';
    }
    h += '</div>';
    h += '<h2>Tu build<span class="h2sub">puertas ' + run.gates.length + '/' + C.gateCapacity(run) + ' ranuras</span></h2>' + buildHTML(run);
    const skipGold = Math.round(CFG.clearGold(run.stage) * 0.7);
    h += '<div class="btnrow"><button class="btn small" id="btnBlindMenu">Menú</button>' +
      (isBoss ? '' : '<button class="btn small" id="btnSkipBlind">Saltar ciega (+◈ ' + skipGold + ')</button>') +
      '<button class="btn primary" id="btnPlayBlind">Jugar ciega ▸</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    $('btnPlayBlind').onclick = () => {
      sfx('click');
      const esJefe = !!run.boss;
      const empezar = () => {
      // v28 · el contrato se aplica aquí: retoca meta, depósito o desgaste de ESTA ciega
      const cdef = run.contractSel ? C.CONTRACT_BY_ID[run.contractSel] : null;
      if (run.contractApplied !== run.stage) {        // una vez por ciega (revancha incluida)
        C.applyContract(run, cdef);
        run.contractApplied = run.stage;
      }
      if (cdef) setTimeout(() => banner('CONTRATO · ' + cdef.nombre, 'mid', cdef.color), 720);
      ovClose();
      renderAll();
      updateHUD(true);
      const bt = run.boss ? 'JEFE · ' + run.boss.nombre : 'ANTE ' + (run.ante || 1) + ' · ' + (run.blind.corto || '');
      banner(bt, 'big', run.boss ? '#ef4444' : run.blind.color);
      if (run.boss) setTimeout(() => banner(run.boss.desc, 'mid', '#f87171'), 380);
      else if (run.stageMod && run.stageMod.id !== 'nada') setTimeout(() => banner(run.stageMod.nombre + ' · ' + run.stageMod.desc, 'mid', run.stageMod.color), 380);
      if (run.nyxNow) setTimeout(() => banner('NYX · ' + run.nyxNow.nombre, 'mid', run.nyxNow.color), 760);   // v30
      };
      if (esJefe) nyxIntro(() => { empezar(); setTimeout(() => nyxReact('start', S.run), 900); }); else empezar();
    };
    if (run.weather) {
      setTimeout(() => {
        const cvs = $('nyxWxCv');
        if (cvs) nyxMount('nyxWxCv', wxSay ? wxSay.e : 'smug', 'mini', { weather: run.weather.id, face: run.weather.id === 'despejado' });
      }, 0);
    }
    if (isBoss) {
      nyxMount('nyxCv', 'taunt', 'hero', { weather: run.weather && run.weather.id });
      if (!S.nyxMet) {
        S.nyxMet = true;
        const hi = nyxPick('hello');
        setTimeout(() => nyxSay(hi.t, hi.e), 500);
      }
    }
    document.querySelectorAll('.contract').forEach((b) => {
      b.onclick = () => {
        run.contractSel = run.contractSel === b.dataset.c ? null : b.dataset.c;
        document.querySelectorAll('.contract').forEach((x) => x.classList.toggle('on', x.dataset.c === run.contractSel));
        sfx('click');
      };
    });
    $('btnBlindMenu').onclick = () => { blindPending = true; ovOpen('pause'); };
    const sk = $('btnSkipBlind');
    if (sk) sk.onclick = () => {
      if (C.skipBlind(run)) {
        syncFxState(run);
        toast('Ciega saltada · +◈ ' + (run.lastSkipGold || skipGold));
        sfx('buy');
        updateHUD(true);
        ovOpen('blind');
      } else toast('No puedes saltar una ciega de jefe');
    };
  }

  // aplica el filtro CRT (atributo en <body>, lo hace todo el CSS)
  function applyCrt() {
    const mode = SET.crt || 'soft';
    document.body.dataset.crt = crtCanvasMode() ? 'off' : mode;   // v27: en modo canvas no hay capas CSS
    document.documentElement.dataset.crt = mode;
    CRTC.key = '';                                                // se rehace el cristal
    if (R.bgWx !== undefined) R.bgW = R.bgW;
  }
  // pulso psicodélico corto (combos grandes, súper vuelta, jefe derrotado)
  let psyTimer = 0;
  function psyPulse(strength) {
    if (SET.reduce || (SET.crt || 'soft') === 'off') return;
    document.body.classList.remove('psy-pulse');
    void document.body.offsetWidth;
    document.body.classList.add('psy-pulse');
    J.psyPulse = Math.min(1, 0.55 + 0.25 * (strength || 1));      // v27: el CRT del canvas también pulsa
    clearTimeout(psyTimer);
    psyTimer = setTimeout(() => document.body.classList.remove('psy-pulse'), 700 + 400 * (strength || 1));
  }

  function openSettings() {
    let h = '<h1>Ajustes</h1><div class="sub">Preferencias guardadas en este navegador.</div>';
    h += '<div class="settingsrow"><span>Sonido</span><div class="seg" data-seg="sound"><button data-v="1" class="' + (A.on ? 'on' : '') + '">Sí</button><button data-v="0" class="' + (A.on ? '' : 'on') + '">No</button></div></div>';
    h += '<div class="settingsrow"><span>Calidad gráfica</span><div class="seg" data-seg="quality">' +
      ['auto', 'high', 'mid', 'low'].map((q) => '<button data-v="' + q + '" class="' + (SET.quality === q ? 'on' : '') + '">' + ({ auto: 'Auto', high: 'Alta', mid: 'Media', low: 'Baja' })[q] + '</button>').join('') + '</div></div>';
    h += '<div class="settingsrow"><span>Ahora suena</span><span class="musnow" id="musNow">' +
      musicLabel() +
      '</span></div>';
    h += '<div class="settingsrow"><span>Música</span><div class="seg" data-seg="music"><button data-v="1" class="' + (MUS.musicOn ? 'on' : '') + '">Sí</button><button data-v="0" class="' + (MUS.musicOn ? '' : 'on') + '">No</button></div></div>';
    h += '<div class="settingsrow"><span>Volumen</span><div class="seg" data-seg="vol">' +
      [[0.3, 'Bajo'], [0.6, 'Medio'], [0.9, 'Alto']].map(([v, t]) => '<button data-v="' + v + '" class="' + (Math.abs((SET.vol == null ? 0.6 : +SET.vol) - v) < 0.05 ? 'on' : '') + '">' + t + '</button>').join('') + '</div></div>';
    h += '<div class="settingsrow"><span>Píxeles</span><div class="seg" data-seg="pixel">' +
      [[1, 'Nítido'], [2, 'Retro x2'], [3, 'Retro x3']].map(([v, t]) => '<button data-v="' + v + '" class="' + (+SET.pixel === v ? 'on' : '') + '">' + t + '</button>').join('') + '</div></div>';
    h += '<div class="settingsrow"><span>CRT rápido <em style="opacity:.6;font-style:normal">(sin perder el look)</em></span><div class="seg" data-seg="crtfx">' +
      [['auto', 'Auto'], ['css', 'Máxima'], ['canvas', 'Rápido']].map(([v, t]) => '<button data-v="' + v + '" class="' + (SET.crtfx === v ? 'on' : '') + '">' + t + '</button>').join('') + '</div></div>';
    h += '<div class="settingsrow"><span>Filtro CRT</span><div class="seg" data-seg="crt">' +
      [['off', 'Sin'], ['soft', 'Suave'], ['hard', 'Fuerte']].map(([v, t]) => '<button data-v="' + v + '" class="' + (SET.crt === v ? 'on' : '') + '">' + t + '</button>').join('') + '</div></div>';
    h += '<div class="settingsrow"><span>Reducir movimiento</span><div class="seg" data-seg="reduce"><button data-v="1" class="' + (SET.reduce ? 'on' : '') + '">Sí</button><button data-v="0" class="' + (SET.reduce ? '' : 'on') + '">No</button></div></div>';
    h += '<div class="howto" style="margin-top:12px"><b>Píxeles</b> dibuja el circuito a menos resolución y lo escala: cuanto más «retro», más píxel gordo. <b>Filtro CRT</b> añade scanlines, aberración cromática y curvatura; si te marea, ponlo en «Sin». Si notas tirones, baja la calidad gráfica: reduce la resolución del canvas y las partículas, y «Auto» se ajusta sola si detecta pocos FPS.</div>';
    h += '<div class="btnrow"><button class="btn primary" id="btnSetClose">Cerrar</button></div>';
    $('ovSheet').innerHTML = h; fitSheetSoon();
    $('ovSheet').querySelectorAll('.seg').forEach((seg) => {
      seg.querySelectorAll('button').forEach((b) => {
        b.onclick = () => {
          const k = seg.dataset.seg, v = b.dataset.v;
          if (k === 'sound') { A.on = v === '1'; audioInit(); }
          else if (k === 'quality') { SET.quality = v; R.bgW = 0; buildBg(); fitCanvas(); }
          else if (k === 'reduce') { SET.reduce = v === '1'; }
          else if (k === 'pixel') { SET.pixel = +v; R.bgW = 0; buildBg(); fitCanvas(); }
          else if (k === 'crt') { SET.crt = v; applyCrt(); }
          else if (k === 'crtfx') { SET.crtfx = v; applyCrt(); save(KEY.set, SET); }
          else if (k === 'music') { SET.music = v === '1'; MUS.musicOn = SET.music; if (SET.music && A.on) { audioInit(); musicInit(); } }
          else if (k === 'vol') { SET.vol = +v; MUS.vol = +v; }
          save(KEY.set, SET);
          sfx('click');
          openSettings();
        };
      });
    });
    $('btnSetClose').onclick = settingsClose;
  }

  /* ============================ BUCLE ============================ */
  let raf = 0, last = 0, hidden = false, fpsAcc = 0, fpsN = 0, fpsTimer = 0;
  let wxAudT = 0;
  function frame(ts) {
    raf = requestAnimationFrame(frame);
    if (hidden) return;
    const now = ts || performance.now();
    if (!last) last = now;
    let dt = (now - last) / 1000;
    last = now;
    if (!isFinite(dt) || dt < 0) dt = 0;
    if (dt > 0.1) dt = 0.1;

    if (J.psyPulse > 0) J.psyPulse = Math.max(0, J.psyPulse - dt * 1.5);

    // el audio del clima se re-sincroniza cada ~0,5 s (barato y a prueba de pausas)
    wxAudT += dt;
    if (wxAudT > 0.5) { wxAudT = 0; wxAudioSync(); }

    // fps adaptativo
    fpsAcc += dt; fpsN++; fpsTimer += dt;
    if (fpsTimer > 1.6) {
      const fps = fpsN / fpsAcc;
      if (SET.quality === 'auto' && fps < 44 && R.MAX > 90) {
        R.MAX = 140; makePool();
      }
      // v27: si el equipo no aguanta las capas CSS del CRT, se cambia solo al CRT
      // dibujado en el canvas (mismo aspecto, una fracción del coste)
      if (SET.crtfx === 'auto' && SET.crt !== 'off' && !crtCanvasMode()) {
        if (fps < 42) CRTFX.slow++; else CRTFX.slow = 0;
        if (CRTFX.slow >= 2) {                 // dos muestras seguidas: no es un pico puntual
          SET.crtfx = 'canvas';
          CRTFX.slow = 0;
          applyCrt(); save(KEY.set, SET);
          toast('CRT rápido activado solo (' + Math.round(fps) + ' fps) · cámbialo en Ajustes');
        }
      }
      fpsAcc = 0; fpsN = 0; fpsTimer = 0;
    }

    const run = S.run;
    musicUpdate(run);
    // Nyx vigila (y provoca) durante la ciega de jefe
    const inBlind = !!(run && run.phase === 'run' && !S.overlay);
    if (inBlind !== !!$('nyxWatch')) { if (inBlind) nyxWatcherMount(); else nyxWatcherUnmount(); }
    if (inBlind) nyxWatcherSync();
    // con cualquier pantalla encima (pausa, ajustes, ayuda…) la carrera no avanza
    const active = run && run.phase === 'run' && !S.overlay && !S.paused && J.hitstop <= 0;
    if (active) {
      let rem = dt * S.speed, guard = 0;
      const stepDt = 1 / 60;
      while (rem > 1e-6 && guard++ < 40) {
        const d = Math.min(rem, stepDt);
        C.step(run, d);
        rem -= d;
        if (run.phase !== 'run') break;
      }
      if (run.phase === 'run') {
        detectEvents(run);
        // estela
        const t = R.track;
        if (t) {
          const p = t.at(run.cursor);
          R.trail.push({ x: p.x, y: p.y });
          if (R.trail.length > 18) R.trail.shift();
        }
        updateHUD(false);
      }
    }
    // transiciones de fase (también si vienen de fuera del bucle)
    if (run && run.phase === 'shop' && S.overlay !== 'shop') { updateHUD(true); renderAll(); ovOpen('shop'); }
    else if (run && run.phase === 'dead' && S.overlay !== 'dead') { updateHUD(true); ovOpen('dead'); }
    else if (run && run.phase === 'win' && S.overlay !== 'win') { updateHUD(true); ovOpen('win'); }
    if (run && run.phase === 'run' && !active && !S.overlay) {
      // pausa / hit-stop: solo se animan los textos
      C.step(run, dt);
      updateHUD(false);
    }
    if (run && run.floats) {
      // el core avanza los floats solo cuando hace step; aquí nos aseguramos de limpiar
      if (run.phase !== 'run') { for (const f of run.floats) f.t += dt; run.floats = run.floats.filter((f) => f.t < f.life); }
    }
    updateFx(dt * (SET.reduce ? 0.4 : 1), now);
    draw(now);
  }

  function updateSpeedUI() {
    document.querySelectorAll('.speedbtns button').forEach((b) => {
      const v = +b.dataset.spd;
      b.classList.toggle('on', (S.paused && v === 0) || (!S.paused && v === S.speed && v !== 0));
    });
  }
  function setSpeed(v) {
    if (v === 0) S.paused = true;
    else { S.paused = false; S.speed = v; }
    if (S.run) S.run.paused = S.paused;
    updateSpeedUI();
    sfx('click');
  }

  /* ============================ INPUT ============================ */
  function canvasClick(ev) {
    const run = S.run;
    if (!run || !R.track) return;
    const rect = R.cv.getBoundingClientRect();
    const w = toWorld(ev.clientX - rect.left, ev.clientY - rect.top);
    const wx = w.x, wy = w.y;
    let best = -1, bd = 1e9;
    const list = R.track.slotList;
    for (let i = 0; i < list.length; i++) {
      const d = Math.hypot(list[i].x - wx, list[i].y - wy);
      if (d < bd) { bd = d; best = i; }
    }
    if (best < 0 || bd > 30) return;
    if (S.pickSlot != null && S.pickSlot !== best) {
      C.swapSlots(run, S.pickSlot, best);
      S.pickSlot = null;
      const p = list[best];
      burst(p.x, p.y, 8, '#39ff88', { sp: 70, sz: 2.4, life: 0.4 });
      sfx('click');
      toast('Puertas intercambiadas de ranura');
      renderGates(); updateHUD(true);
    } else if (S.pickSlot == null) {
      S.pickSlot = best;
      const p = list[best];
      ring(p.x, p.y, '#39ff88', 24, 0.4);
      sfx('click');
      renderGates();
      toast(best ? 'Ranura elegida: toca otra para intercambiar' : 'Ranura elegida');
    } else {
      S.pickSlot = null; renderGates();
    }
  }

  function bind() {
    R.cv = $('cv');
    R.ctx = R.cv.getContext('2d', { alpha: false });
    document.querySelectorAll('.tabs button').forEach((b) => {
      b.onclick = () => { setTab(b.dataset.tab); sfx('click'); };
    });
    document.querySelectorAll('.speedbtns button').forEach((b) => {
      b.onclick = () => setSpeed(+b.dataset.spd);
    });
    $('btnAuto').onclick = () => {
      if (!S.run) return;
      C.autoPlace(S.run);
      S.run.slots.forEach((uid, i) => {
        if (uid != null) { const p = R.track.slotList[i]; burst(p.x, p.y, 4, '#4ade80', { sp: 60, sz: 2, life: 0.35 }); }
      });
      sfx('buy'); renderGates(); renderSlots(); updateHUD(true);
    };
    $('btnHelp').onclick = () => { if (S.overlay !== 'help') helpShow(); };
    // el botón de ayuda del menú se pinta más tarde: delegación de eventos
    document.addEventListener('click', (e) => {
      if (!e.target || !e.target.closest) return;
      if (e.target.closest('#btnHelp2')) { sfx('click'); ovOpen('help'); }
      if (e.target.closest('#btnProg')) { sfx('click'); ovOpen('prog'); }
      if (e.target.closest('#btnNyxWho') || e.target.closest('#btnNyxLore')) {
        nyxWhoFrom = S.overlay; sfx('click'); ovOpen('nyx');
      }
    });
    $('btnSound').onclick = () => {
      A.on = !A.on; audioInit();
      $('btnSound').classList.toggle('off', !A.on);
      save(KEY.set, SET);
      if (A.on) sfx('click');
    };
    $('btnSound').classList.toggle('off', !A.on);
    $('btnSettings').onclick = () => ovOpen('settings');
    $('btnMenu').onclick = () => { if (S.run) ovOpen('pause'); else ovOpen('setup'); };
    $('btnPanel').onclick = () => {
      S.panelOpen = !S.panelOpen;
      $('sidePanel').classList.toggle('open', S.panelOpen);
      sfx('click');
    };
    $('cv').addEventListener('pointerdown', canvasClick);
    window.addEventListener('resize', () => {
    if (S.overlay) fitSheet(); R.bgW = 0; fitCanvas(); computeView(); }, { passive: true });
    if (window.ResizeObserver) {
      const ro = new ResizeObserver(() => { R.bgW = 0; fitCanvas(); computeView(); });
      ro.observe($('cv'));
    }
    document.addEventListener('visibilitychange', () => {
      hidden = document.hidden; last = 0;
      wxAudioSync();
      // con la pestaña oculta no suena nada: el zumbido y el vinilo seguirían solos
      if (A.ctx && A.ctx.suspend) {
        const p = hidden ? A.ctx.suspend() : A.ctx.resume();
        if (p && p.catch) p.catch(() => {});
      }
    });
    window.addEventListener('keydown', (e) => {
      // Esc va primero: también tiene que cerrar la pantalla desde la casilla de la semilla
      if (e.key === 'Escape') { if (!(e.repeat || e.ctrlKey || e.metaKey || e.altKey)) escKey(); return; }
      // si se está escribiendo (la semilla), ninguna otra tecla es un atajo
      if (e.target && e.target.closest && e.target.closest('input,textarea,select,[contenteditable]')) return;
      if (e.key === 'h' || e.key === 'H' || e.key === '?') {
        // ni combinaciones del navegador, ni tecla mantenida, ni durante la entrada de Nyx
        if (e.ctrlKey || e.metaKey || e.altKey || e.repeat || $('nyxIntro')) return;
        if (S.overlay === 'help') $('btnHelpClose').click();
        else if (HELP_FROM.includes(S.overlay)) helpShow();
        return;
      }
      // con la ayuda abierta, los demás atajos no actúan por detrás
      if (S.overlay === 'help') { if (e.key === ' ') e.preventDefault(); return; }
      if (e.key === ' ') { e.preventDefault(); if (S.run && S.run.phase === 'run') setSpeed(S.paused ? S.speed || 1 : 0); }
      else if (e.key === '1') setSpeed(1);
      else if (e.key === '2') setSpeed(2);
      else if (e.key === '4') setSpeed(4);
      else if (e.key === 'a' || e.key === 'A') $('btnAuto').click();
    });
    // tooltips simples en chips
    const tip = $('tip');
    document.addEventListener('mousemove', (e) => {
      const t = e.target.closest && e.target.closest('.gchip,.dcard,.sitem');
      if (!t || !t.title) { tip.style.display = 'none'; return; }
      tip.style.display = 'block';
      tip.textContent = t.title;
      const x = Math.min(window.innerWidth - 260, e.clientX + 14);
      const y = Math.min(window.innerHeight - 60, e.clientY + 16);
      tip.style.left = x + 'px'; tip.style.top = y + 'px';
    }, { passive: true });

    // audio en el primer gesto
    const unlockAudio = () => {
      audioInit();
      if (A.ctx && A.ctx.state === 'suspended') A.ctx.resume();
      if (A.on && MUS.musicOn) musicInit();
      window.removeEventListener('pointerdown', unlockAudio);
    };
    window.addEventListener('pointerdown', unlockAudio);
  }

  /* ============================ INIT ============================ */
  function boot() {
    if (!hasLS) { /* sin localStorage: el progreso no persiste */ }
    makePool();
    bind();
    applyCrt();
    const t0 = C.trackById(S.trackId) || TRACKS[0];
    setTrack(t0);
    updateSpeedUI();
    fitCanvas();
    ovOpen('setup');
    raf = requestAnimationFrame(frame);

    // hook de depuración / tests
    window.__L = {
      S, R, C,
      start(trackId, carId) { if (trackId) S.trackId = trackId; if (carId) S.carId = carId; startRun(); return S.run; },
      hud: () => ({ etapa: $('hStage').textContent, score: $('hScore').textContent, mano: ($('handMini').textContent || '').trim(), oro: $('hGold').textContent }),
      overlay: () => S.overlay,
      particles: () => R.parts.filter((p) => p.on).length,
      shop: () => ovOpen('shop'),
      blind: () => ovOpen('blind'),
      close: () => ovClose(),
      dead: () => ovOpen('dead'),
      win: () => ovOpen('win'),
      nyxwho: () => ovOpen('nyx'),
      tap: () => ({ ctx: A.ctx, master: A.master }),   // pruebas de audio: enganchar un analizador
      nyx: (id, variant, state, opts) => nyxMount(id, state || 'taunt', variant || 'full', opts),
      // v26 · depuración de la inmersión del clima (para los tests)
      wxDebug: () => ({
        id: WXP.id, particles: WXP.list.length, bolts: WXP.bolts,
        audio: WXA.id, sky: Object.keys(WX_SKY).length, fx: Object.keys(WX_FX).length, aud: Object.keys(WX_AUD).length,
        fxNow: WXFXDump(),
      }),
      wxForceBolt: () => { WXP.boltAt = 0; WXP.boltT = performance.now() + 200; return true; },
      setCrtFx: (v) => { SET.crtfx = v; CRTFX.slow = 0; applyCrt(); return SET.crtfx; },
      crtInfo: () => ({ setting: SET.crtfx, mode: crtCanvasMode() ? 'canvas' : 'css',
        css: document.body.dataset.crt, glass: CRTC.glass ? CRTC.glass.width + 'x' + CRTC.glass.height : null,
        smoothing: SET.crt }),
      spectre: (run) => spectreInfo(run || S.run),
      dailyToday: () => dailyToday(),
      nyxCounters: () => C.NYX_COUNTERS.map((c) => ({ habit: c.habit, nombre: c.nombre, desc: c.desc })),
      nyxNow: () => (S.run && S.run.nyxNow) || null,
      nyxNext: () => (S.run && S.run.nyxNext) || null,
      nyxHeat: () => ({ meta: S.meta.nyxHeat || 0, run: S.run ? S.run.nyxHeat : null,
        tier: C.nyxTier(S.meta.nyxHeat || 0) }),
      nyxLines: () => Object.keys(NYX_LINES).map((k) => ({ pool: k, n: NYX_LINES[k].length })),
      nyxSayTest: (kind, times) => { const out = []; for (let i = 0; i < (times || 8); i++) out.push(nyxPick(kind).t); return out; },
      nyxForce: (habit) => {
        const r = S.run; if (!r) return null;
        const def = C.NYX_BY_HABIT[habit];
        r.nyxNext = { habit, share: 0.8, def };
        return def ? def.nombre : null;
      },
      dailyState: () => S.daily,
      openDaily: () => ovOpen('daily'),
      startDaily: (info) => { const i = info || dailyToday(); startRun({ daily: i }); return S.run; },
      spectreDebug: () => Object.assign({}, SPDBG, { last: SPDBG.last && Object.assign({}, SPDBG.last) }),
      ghost: () => S.ghost,
      loop: () => S.loop,
      contractOffers: () => C.contractOffers(),
      // v32 · modos
      modes: () => C.MODES.map((m) => ({ id: m.id, nombre: m.nombre, largo: m.largo })),
      modeInfo: () => ({ sel: S.mode, mode: (S.run && S.run.mode) || null, lab: S.labId,
        arch: S.run && S.run.arch ? { id: S.run.arch.id, on: !!S.run.archOn } : null,
        rush: S.run && S.run.rush ? { left: +S.run.rush.left.toFixed(1), goal: S.run.goal } : null,
        duel: S.run && S.run.duel ? { nyx: Math.round(S.run.duel.nyx), goal: S.run.goal } : null,
        season: S.run && S.run.season ? { leg: S.run.season.leg, legs: S.run.season.legs, tracks: S.run.season.tracks.slice() } : null,
        hud: (($('modeHud') || {}).textContent || '').trim() }),
      setMode: (id) => { S.mode = id; ovOpen('setup'); return S.mode; },
      seed: (v) => { if (v === undefined) return { custom: S.customSeed, run: S.run && S.run.seed, live: C.getSeed() }; return setCustomSeed(v); },
      history: () => (S.meta.history || []).slice(),
      openSeed: () => { ovOpen('seed'); return seedText(); },
      openLab: () => { ovOpen('lab'); return S.labId; },
      labList: () => C.LABS.map((l) => ({ id: l.id, nombre: l.nombre, goal: l.goal, track: l.track, car: l.car,
        gates: l.gates.slice(), rec: labRec(l.id) })),
      startLab: (id) => { if (id) S.labId = id; S.mode = 'lab'; startRun(); return S.run; },
      archPick: (id) => { S.mode = 'arch'; S.run = null; const r = C.createRun({ trackId: S.trackId, carId: S.carId, kit: S.kit, mode: 'arch', arch: id, legacy: S.legacy, unlocks: unlockset() }); S.run = r; setTrack(r.track); updateHUD(true); return r.arch; },
      perf: (on) => { PERF.on = !!on; PERF.acc = {}; PERF.n = 0; return PERF.on; },
      perfGet: () => { const o = {}; for (const k in PERF.acc) o[k] = +(PERF.acc[k] / Math.max(1, PERF.n)).toFixed(2); return { frames: PERF.n, ms: o, canvas: R.cv.width + 'x' + R.cv.height }; },
      wxTables: (id) => ({ sky: !!WX_SKY[id], fx: !!WX_FX[id], aud: !!WX_AUD[id],
        audOn: !!A.on, ctx: !!A.ctx, ambience: WXA.id }),
      wxAudioOff: () => { A.on = false; wxAudioStop(); return true; },
      wxAudioOn: () => { A.on = true; return true; },
      wxPixel: (x, y) => {
        const c = R.cv; if (!c || !R.ctx) return null;
        try {
          const d = R.ctx.getImageData(Math.max(0, Math.min(c.width - 1, x | 0)), Math.max(0, Math.min(c.height - 1, y | 0)), 1, 1).data;
          return [d[0], d[1], d[2]];
        } catch (e) { return null; }
      },
      // prueba de arreglo musical sin depender del reloj real: dispara UN paso
      // args: mood, bar, step, [tAbs], [intensidad]
      mus: (mood, bar, st, when, inten) => {
        if (!A.ctx) audioInit();
        if (!A.ctx) return { error: 'sin audio' };
        if (!musicBuild()) return { error: 'sin grafo' };
        MUS.started = true; MUS.musicOn = true;
        MUS.mood = mood || 'boss';
        MUS.boss = MUS.mood === 'boss' || MUS.mood === 'final';
        MUS.tempo = (MOODS[MUS.mood] || MOODS.boss).tempo;
        MUS.bar = bar || 0;
        MUS.intensity = inten == null ? 0.8 : inten;
        try { if (MUS.bus.gain.value === 0) { MUS.bus.gain.value = 0.55; MUS.padBus.gain.value = 1; } } catch (e) {}
        const spb = 60 / MUS.tempo / 4;
        musicStepAt(when == null ? A.ctx.currentTime + 0.02 : when, st | 0, spb);
        return { mood: MUS.mood, tempo: MUS.tempo, bar: MUS.bar, step: st | 0, spb: +spb.toFixed(4), layer: MUS.layer };
      },
      music: () => ({
        tempo: Math.round(MUS.tempo), mood: MUS.mood, boss: MUS.boss, label: musicLabel(),
        chords: [0, 1, 2, 3].map((i) => (MUS.boss ? CHORDS_BOSS : CHORDS_LOOP)[i].name),
      }),
      nyxsay: (t, e) => nyxSay(t, e),
      tab: setTab,
      audio: () => ({ started: MUS.started, tempo: Math.round(MUS.tempo), q: Math.round(MUS.q),
        wave: MUS.wave, boss: MUS.boss, intensity: +MUS.intensity.toFixed(2), acid: +MUS.acid.toFixed(2),
        vol: MUS.vol, musicOn: MUS.musicOn, running: !!MUS.timer,
        step: MUS.step, bar: MUS.bar, chord: chordFor(MUS.bar, MUS.step).name,
        section: MUS.section, label: musicLabel() }),
      // salta directo a la ciega de jefe (para capturas y pruebas)
      boss: () => {
        const run = S.run; if (!run) return null;
        const ante = run.ante || 1;
        const info = C.anteBlinds(run, ante)[2];
        // avanza de una en una hasta la ciega de jefe (usa el flujo real)
        let guard = 0;
        while (run.blindIdx !== 2 && guard++ < 4) { if (!C.skipBlind(run)) break; }
        if (run.blindIdx !== 2) C.nextStage(run);
        ovOpen('blind');
        return run.boss && run.boss.nombre;
      },
    };
  }

  const CFG_ = C.CFG;
  void CFG_;
  if (document.getElementById('ovSheet')) boot();
  else if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();
