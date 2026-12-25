/* =====================================================================
   ÚLTIMO GIRO — interfaz: canvas, paneles, overlays, audio, entrada
   ===================================================================== */
(function () {
  'use strict';
  const G = window.GIRO, CFG = G.CFG, TAU = Math.PI * 2, clamp = G.clamp;
  const $ = (s, r) => (r || document).querySelector(s);
  const $$ = (s, r) => Array.from((r || document).querySelectorAll(s));
  const cv = $('#cv'), ctx = cv.getContext('2d');
  const OV = $('#ov');

  // Puente con la plataforma (Electron + Steamworks lo rellena; en web no hay nada)
  const PF = Object.assign({ name: 'web', unlock() {}, quit: null, setFullscreen: null, storage: null }, window.PLATFORM || {});

  /* ============================ PERSISTENCIA ============================ */
  const KEY = 'ultimogiro.meta.v1', RKEY = 'ultimogiro.run.v1';
  const DEFAULT_CONTROLS = {
    kb: { left: 'ArrowLeft', right: 'ArrowRight', launch: 'Space', back: 'Escape', help: 'KeyH', speed: 'KeyF' },
    pad: { left: 14, right: 15, launch: 0, back: 1, pause: 9, help: 2, speed: 3 },
  };
  const ASCENSION_MODS = ['goal', 'force', 'spin', 'toll'];
  const emptyAscension = () => ({ level: 0, rules: { goal: 0, force: 0, spin: 0, toll: 0 }, pending: null, records: {}, last: null, available: false, heat: 0 });
  function cleanRuleCounts(rules, level) {
    if (!rules || typeof rules !== 'object' || Array.isArray(rules) || Object.keys(rules).some((k) => !ASCENSION_MODS.includes(k))) return null;
    const clean = Object.fromEntries(ASCENSION_MODS.map((k) => [k, rules[k] === undefined ? 0 : rules[k]]));
    if (ASCENSION_MODS.some((k) => !Number.isInteger(clean[k]) || clean[k] < 0 || clean[k] > level) || ASCENSION_MODS.reduce((sum, k) => sum + clean[k], 0) !== level) return null;
    return clean;
  }
  function normalizeAscension(saved) {
    const a = emptyAscension();
    if (!saved || !Number.isInteger(saved.level) || saved.level < 0 || saved.level > 999) return a;
    const rules = cleanRuleCounts(saved.rules, saved.level);
    if (!rules) return a;
    a.level = saved.level; a.rules = rules; a.available = saved.available === true;
    a.heat = Number.isFinite(saved.heat) && saved.heat >= 0 && saved.heat <= 100 ? saved.heat : 0;
    if (saved.records && typeof saved.records === 'object' && !Array.isArray(saved.records)) {
      for (const [key, value] of Object.entries(saved.records)) {
        const level = Number(key);
        if (!Number.isInteger(level) || level < 1 || level > 999 || !value || typeof value !== 'object') continue;
        a.records[level] = {
          attempts: Number.isInteger(value.attempts) && value.attempts >= 0 ? value.attempts : 0,
          wins: Number.isInteger(value.wins) && value.wins >= 0 ? value.wins : 0,
          bestStage: Number.isInteger(value.bestStage) && value.bestStage >= 0 ? Math.min(value.bestStage, G.TOTAL) : 0,
          bestHit: Number.isFinite(value.bestHit) && value.bestHit >= 0 ? value.bestHit : 0,
          seed: Number.isInteger(value.seed) && value.seed >= 0 && value.seed <= 0xFFFFFFFF ? value.seed : null,
          kit: G.KIT_BY_ID[value.kit] ? value.kit : null,
        };
      }
    }
    const last = saved.last;
    if (last && G.KIT_BY_ID[last.kit] && Number.isInteger(last.seed) && last.seed >= 0 && last.seed <= 0xFFFFFFFF && Number.isFinite(last.heat) && last.heat >= 0 && last.heat <= 100) a.last = { kit: last.kit, seed: last.seed, heat: last.heat };
    const p = saved.pending;
    if (p && p.level === a.level + 1 && ASCENSION_MODS.includes(p.mod) && G.KIT_BY_ID[p.kit] && Number.isInteger(p.seed) && p.seed >= 0 && p.seed <= 0xFFFFFFFF && Number.isFinite(p.heat) && p.heat >= 0 && p.heat <= 100) {
      const pendingRules = cleanRuleCounts(p.rules, p.level);
      if (pendingRules && pendingRules[p.mod] === a.rules[p.mod] + 1 && ASCENSION_MODS.every((k) => k === p.mod || pendingRules[k] === a.rules[k])) {
        a.pending = { level: p.level, mod: p.mod, rules: pendingRules, kit: p.kit, seed: p.seed, heat: p.heat };
      }
    }
    return a;
  }
  function sget(k) {
    try { const s = PF.storage ? PF.storage.get(k) : localStorage.getItem(k); return s ? JSON.parse(s) : null; } catch (e) { return null; }
  }
  function sset(k, v) {
    try { const s = v === null ? null : JSON.stringify(v); if (PF.storage) PF.storage.set(k, s); else if (s === null) localStorage.removeItem(k); else localStorage.setItem(k, s); return true; } catch (e) { return false; }
  }
  function defMeta() {
    return { v: 1, runs: 0, wins: 0, bestStage: 0, bosses: 0, heat: 0, perfects: 0, counterWins: 0, bestHit: 0,
      achv: {}, kitsWon: {}, daily: {}, history: [], tut: {},
      set: { music: 0.55, sfx: 0.8, shake: 1, flash: 1, crt: 1, lang: null, controls: { kb: Object.assign({}, DEFAULT_CONTROLS.kb), pad: Object.assign({}, DEFAULT_CONTROLS.pad) } },
      ascension: emptyAscension() };
  }
  const META = (function () {
    const m = Object.assign(defMeta(), sget(KEY) || {});
    m.set = Object.assign(defMeta().set, m.set || {});
    const savedControls = m.set.controls || {};
    m.set.controls = {};
    for (const device of ['kb', 'pad']) {
      const defs = DEFAULT_CONTROLS[device], saved = savedControls[device] || {};
      const candidate = Object.fromEntries(Object.keys(defs).map((k) => [k, saved[k] === undefined ? defs[k] : saved[k]]));
      const values = Object.values(candidate), unique = new Set(values).size === values.length;
      const valid = unique && values.every((v) => device === 'kb' ? (typeof v === 'string' && v.length > 0 && v.length <= 32) : (Number.isInteger(v) && v >= 0 && v <= 16));
      m.set.controls[device] = valid ? candidate : Object.assign({}, defs);
    }
    m.ascension = normalizeAscension(m.ascension);
    for (const k of ['achv', 'kitsWon', 'daily', 'tut']) if (!m[k] || typeof m[k] !== 'object') m[k] = {};
    if (!Array.isArray(m.history)) m.history = [];
    return m;
  })();
  const saveMeta = () => sset(KEY, META);
  let RUN = null, D = null;
  function saveRun(phase) { if (RUN && !RUN.over) sset(RKEY, { v: 1, run: RUN, rng: G.rngState(), phase }); }
  function clearRun() { sset(RKEY, null); }

  /* ============================ TEXTOS ============================ */
  let LANG = META.set.lang || ((navigator.language || 'es').toLowerCase().startsWith('es') ? 'es' : 'en');
  let LI = LANG === 'en' ? 1 : 0;
  const N = (def) => def.n[LI];
  const fmt = (n) => G.fmt(n, LANG);
  const dec = (n, k) => { const s = n.toFixed(k === undefined ? 1 : k); return LI ? s : s.replace('.', ','); };
  const TX = {
    es: {
      tag: 'MONTAS · LANZAS · Y NO TOCAS', cont: 'Continuar', newRun: 'Nueva run', daily: 'Reto diario', seed: 'Semilla',
      achv: 'Logros', settings: 'Ajustes', help: 'Cómo se juega', quit: 'Salir', back: 'Volver', choose: 'Elige tu peonza',
      locked: 'Bloqueada', district: 'Barrio', duel: 'Duelo', boss: 'JEFE', final: 'FINAL', you: 'TU GIRO', nyx: 'NYX',
      force: 'FUERZA', multi: 'MULTI', pieces: 'Piezas', stickers: 'Pegatinas', empty: 'hueco libre', boons: 'Botín',
      lvl: 'Nv', next: 'Próximo duelo', now: 'Este duelo', top: 'Su peonza', arena: 'Estadio', weather: 'Clima',
      counter: 'Viene preparada', readsYou: 'Ha visto que el {0} % de tu daño sale de {1}.', heat: 'Resentimiento de Nyx',
      goal: 'Giro de su peonza', contractTitle: 'CONTRATO OPCIONAL DE NYX', contractHint: 'Sin penalización: el premio se cobra al ganar.', contractSkip: 'Sin contrato', contractActive: 'CONTRATO ACTIVO', contractPaid: 'Contrato cumplido · +{0} ◈', contractMissed: 'Contrato no cumplido · sin penalización', previewLabel: 'FUERZA × MULTI', previewPower: 'PODER', previewSpin: 'GIRO', previewSpecial: 'Sin cambio directo de estadísticas · lee el efecto', toArena: '¡A la pista!', aimHint: 'Ratón o {0}/{1}: desde dónde lanzas · {2}: lanza en la zona dorada',
      aimPad: 'Stick: desde dónde lanzas · {0}: lanza en la zona dorada', perfect: '¡LANZAMIENTO PERFECTO!', sudden: 'MUERTE SÚBITA',
      pause: 'PAUSA', resume: 'Seguir', abandon: 'Abandonar run', abandonQ: '¿Abandonar? Cuenta como derrota.', yes: 'Sí, abandonar',
      stopped: '¡PARADA!', spun: 'SIN GIRO', out: '¡FUERA!', wall: '¡MURO!', crit: 'CRÍTICO', selfout: 'TE HAN SACADO', streak: 'RACHA',
      pay: { contract: 'Contrato de Nyx', duelo: 'Duelo ganado', sobrante: 'Giro sobrante', ahorro: 'Ahorro (1 por cada 5 ◈)', aguante: 'Aguantaste su contramedida', aurora: 'Luz cosechada (aurora)', hucha: 'Hucha', apuesta: 'Apuesta' },
      total: 'Total', go: 'Seguir', shop: 'Taller', reroll: 'Cambiar ({0} ◈)', slot: '+1 hueco ({0} ◈)', nextDuel: 'Siguiente duelo ➤',
      buy: 'Comprar', full: 'Sin hueco', replaces: 'Sustituye a: {0}', up: 'Mejorar', sell: 'Vender', loot: 'Botín de jefe', lootSub: 'Elige uno. Es para toda la run.',
      won: '¡EL BARRIO ES TUYO!', lost: 'FIN DE LA RUN', endless: 'Seguir sin fin', again: 'Otra run', menu: 'Menú',
      ascend: 'Ascender', ascendLevel: 'Ascender · nivel {0}', ascensionTitle: 'LA ESCALERA DE NYX', ascensionLead: 'La campaña vuelve al taller. Elige una regla que Nyx mantendrá activa en cada duelo; cada ascensión la acumula.',
      ascensionGoal: 'Vuelta de hierro', ascensionGoalD: '+4 % de giro para la peonza de Nyx por nivel.', ascensionForce: 'Golpe de Nyx', ascensionForceD: '+4 % de fuerza para Nyx por nivel.', ascensionSpin: 'Desgaste', ascensionSpinD: '−4 % de giro inicial para tu peonza por nivel (mínimo 40 %).', ascensionToll: 'Tributo', ascensionTollD: '−5 % del oro de duelos por nivel (máximo 50 %).',
      ascensionSeed: 'Semilla reproducible', ascensionStack: 'Reglas acumuladas', ascensionStart: 'Empezar Ascensión {0}', ascensionRetry: 'Reintentar Ascensión {0}', ascensionRecords: 'Récords por nivel', ascensionEmpty: 'Aún no hay registros.', ascensionChoose: 'Elige una regla para la nueva ascensión.', ascensionLevel: 'NIVEL', ascensionAttempts: 'INTENTOS', ascensionWins: 'VICTORIAS', ascensionStage: 'MEJOR TRAMO', ascensionSeedCol: 'SEMILLA', ascensionLocked: 'La regla elegida queda fija al reintentar este nivel.', ascensionRange: 'La semilla debe estar entre 0 y 4294967295.' ,
      reached: 'Has llegado al barrio {0}, duelo {1}.', causeGiro: 'Te quedaste sin giro con su peonza al {0} %. Le faltaron {1} de daño.',
      causeTime: 'Muerte súbita: el desgaste se triplica a partir de los {0} s. Le quedaban {1} de giro.',
      perSec: 'Necesitabas {0} de daño por segundo y hiciste {1}.', bestHit: 'Mejor golpe', bestStreak: 'Mejor racha', dmg: 'Daño total',
      srcs: 'De dónde salió tu daño', src: { base: 'choques', crit: 'críticos', racha: 'racha', roce: 'roce', muro: 'muro', espinas: 'espinas', clima: 'clima' },
      hitBreakdown: 'Ver fórmula del mejor choque', hitForce: 'FUERZA', hitMulti: 'MULTI TOTAL', hitImpact: 'IMPACTO', hitContact: 'CONTACTO', hitBody: 'PEONZA', hitWeather: 'CLIMA',
      hintTitle: 'Pista para la siguiente run', hintCounter: 'Nyx leyó {0}. Cambia parte de tu daño o monta para aguantar esa respuesta.', hintTime: 'La muerte súbita triplica tu desgaste desde los 50 s. Busca más daño por choque o menos desgaste.', hintDamage: 'Te faltó daño: prioriza fuerza y multi, o encadena golpes; sumar sólo giro no cierra la brecha.',
      bossPhase: { coraza: 'LA CORAZA SE ABRE', sedienta: 'LA SEDIENTA APRIETA', gemelas: 'QUEDA UNA GEMELA', ancla: 'EL ANCLA DESPIERTA', puas: 'LAS PÚAS MUERDEN MÁS', espejo: 'EL ESPEJO ACELERA' },
      ledger: { title: 'LIBRO DE CUENTAS', in: 'ENTRADAS', out: 'SALIDAS', recent: 'Últimos movimientos', kind: { start: 'Oro inicial', opening: 'Saldo al reanudar', duelo: 'Duelo ganado', sobrante: 'Giro sobrante', aurora: 'Aurora', ahorro: 'Ahorro', aguante: 'Contramedida', contrato: 'Contrato de Nyx', cartera: 'Botín: Cartera', reroll: 'Cambio de ofertas', sticker: 'Compra de pegatina', piece: 'Compra de pieza', venta: 'Venta de pegatina', upgrade: 'Mejora de pieza', slot: 'Hueco de pegatina', ascension: 'Tributo de Nyx' } },
      controls: { title: 'CONTROLES', keyboard: 'TECLADO', pad: 'MANDO', reset: 'Restaurar predeterminados', cancel: 'Volver', pressKey: 'Pulsa una tecla para asignarla · Esc cancela', pressPad: 'Pulsa un botón del mando para asignarlo', conflict: 'Conflicto: {0} ya usa esa entrada.', reserved: 'Esa tecla está reservada para navegación/ventana.', saved: 'Asignación guardada.', actions: { left: 'Apuntar a la izquierda', right: 'Apuntar a la derecha', launch: 'Lanzar / confirmar', back: 'Atrás / pausa', pause: 'Pausa (mando)', help: 'Ayuda', speed: 'Velocidad' }, axis: 'El stick izquierdo y cruceta arriba/abajo siguen disponibles para navegar.' },

      newAch: 'Logro desbloqueado', music: 'Música', sfx: 'Efectos', crt: 'Filtro CRT y aberración', who: '¿quién es?', talk: 'Que hable ▸', whoBtn: '¿Quién es Nyx?', nyxTitle: 'LA DUEÑA DEL ESTADIO', challenge: 'DESAFÍO DE NYX', herGoal: 'SU GIRO', loreGo: 'Gana y sigues girando. Pierde y tu peonza se queda en su estante.', loreLose: 'Cada peonza de su estante era de alguien que iba a ganar.', loreWin: 'La has dejado sin réplica. Por eso te mira así.', vLose: 'TE QUEDAS EN LA CALLE', vWin: 'PASA. POR AHORA.', punish: 'CASTIGO', fallen: 'CAÍDA', prepared: 'VIENE PREPARADA', whisper: 'ella ya sabe cómo juegas', shake: 'Sacudida de pantalla', flash: 'Destellos', lang: 'Idioma',
      fullscreen: 'Pantalla completa', on: 'Sí', off: 'No', reset: 'Borrar progreso', resetQ: '¿Seguro? Se borra todo.', seedQ: 'Escribe una semilla (número):',
      play: 'Jugar', dailyDone: 'Hoy ya lo jugaste: barrio {0}.', dailyKit: 'Hoy toca {0}. Misma semilla para todo el mundo.',
      record: 'Récord: barrio {0} · {1} runs · {2} victorias', unlock: 'Se desbloquea: {0}', kitWin: 'ganada',
      tipSpeed: 'Velocidad del duelo (F)', tipPause: 'Pausa (Esc)', tipHelp: 'Cómo se juega (H)', gold: 'Oro', endlessTag: 'SIN FIN',
      stuck: 'Nyx: {0}', heatUp: 'Resentimiento +{0}', heatDown: 'Resentimiento {0}', exit: 'Salir del juego',
    },
    en: {
      tag: 'BUILD IT · RIP IT · HANDS OFF', cont: 'Continue', newRun: 'New run', daily: 'Daily challenge', seed: 'Seed',
      achv: 'Achievements', settings: 'Settings', help: 'How to play', quit: 'Quit', back: 'Back', choose: 'Pick your top',
      locked: 'Locked', district: 'District', duel: 'Duel', boss: 'BOSS', final: 'FINAL', you: 'YOUR SPIN', nyx: 'NYX',
      force: 'FORCE', multi: 'MULTI', pieces: 'Pieces', stickers: 'Stickers', empty: 'empty slot', boons: 'Loot',
      lvl: 'Lv', next: 'Next duel', now: 'This duel', top: 'Her top', arena: 'Stadium', weather: 'Weather',
      counter: 'She came prepared', readsYou: 'She noticed {0}% of your damage comes from {1}.', heat: "Nyx's resentment",
      goal: "Her top's Spin", contractTitle: "NYX'S OPTIONAL CONTRACT", contractHint: 'No penalty for missing it. Reward pays on a win.', contractSkip: 'No contract', contractActive: 'ACTIVE CONTRACT', contractPaid: 'Contract cleared · +{0} ◈', contractMissed: 'Contract missed · no penalty', previewLabel: 'FORCE × MULTI', previewPower: 'POWER', previewSpin: 'SPIN', previewSpecial: 'No direct stat change · read the effect', toArena: 'Get in there!', aimHint: 'Mouse or {0}/{1}: where you launch from · {2}: launch in the gold zone',
      aimPad: 'Stick: where you launch from · {0}: launch in the gold zone', perfect: 'PERFECT LAUNCH!', sudden: 'SUDDEN DEATH',
      pause: 'PAUSED', resume: 'Resume', abandon: 'Abandon run', abandonQ: 'Abandon? It counts as a loss.', yes: 'Yes, abandon',
      stopped: 'DEAD STOP!', spun: 'SPUN DRY', out: 'YEETED!', wall: 'EAT WALL!', crit: 'CRIT', selfout: 'CHUCKED OUT', streak: 'STREAK',
      pay: { contract: "Nyx's contract", duelo: 'Duel won', sobrante: 'Spin left over', ahorro: 'Savings (1 per 5 ◈)', aguante: 'Survived her counter', aurora: 'Harvested light (aurora)', hucha: 'Piggy bank', apuesta: 'Wager' },
      total: 'Total', go: 'Continue', shop: 'Workshop', reroll: 'Reroll ({0} ◈)', slot: '+1 slot ({0} ◈)', nextDuel: 'Next duel ➤',
      buy: 'Buy', full: 'No slot', replaces: 'Replaces: {0}', up: 'Upgrade', sell: 'Sell', loot: 'Boss loot', lootSub: 'Pick one. It lasts the whole run.',
      won: 'THE BLOCK IS YOURS!', lost: 'YOU GOT BINNED', endless: 'Keep going (endless)', again: 'New run', menu: 'Menu',
      ascend: 'Ascend', ascendLevel: 'Ascend · level {0}', ascensionTitle: "NYX'S LADDER", ascensionLead: 'The campaign resets to the workshop. Choose one rule Nyx keeps active in every duel; each ascent stacks another.',
      ascensionGoal: 'Iron spin', ascensionGoalD: '+4% Spin for Nyx’s top per level.', ascensionForce: 'Nyx hits harder', ascensionForceD: '+4% force for Nyx per level.', ascensionSpin: 'Worn launch', ascensionSpinD: '−4% starting Spin for your top per level (40% floor).', ascensionToll: 'Nyx’s tithe', ascensionTollD: '−5% duel Gold per level (50% cap).',
      ascensionSeed: 'Replayable seed', ascensionStack: 'Accumulated rules', ascensionStart: 'Start Ascension {0}', ascensionRetry: 'Retry Ascension {0}', ascensionRecords: 'Records by level', ascensionEmpty: 'No records yet.', ascensionChoose: 'Choose one rule for the new ascent.', ascensionLevel: 'LEVEL', ascensionAttempts: 'ATTEMPTS', ascensionWins: 'WINS', ascensionStage: 'BEST STAGE', ascensionSeedCol: 'SEED', ascensionLocked: 'Your chosen rule stays locked when retrying this level.', ascensionRange: 'Seed must be between 0 and 4294967295.', 
      reached: 'You reached district {0}, duel {1}.', causeGiro: 'You ran out of spin with her top at {0}%. You were {1} damage short.',
      causeTime: 'Sudden death: wear triples after {0}s. She had {1} Spin left.',
      perSec: 'You needed {0} damage per second and dealt {1}.', bestHit: 'Best hit', bestStreak: 'Best streak', dmg: 'Total damage',
      srcs: 'Where your damage came from', src: { base: 'clashes', crit: 'crits', racha: 'streak', roce: 'grinding', muro: 'wall', espinas: 'thorns', clima: 'weather' },
      hitBreakdown: 'Show best-hit formula', hitForce: 'FORCE', hitMulti: 'TOTAL MULTI', hitImpact: 'IMPACT', hitContact: 'CONTACT', hitBody: 'TOP', hitWeather: 'WEATHER',
      hintTitle: 'A tip for your next run', hintCounter: 'Nyx read {0}. Shift some of your damage or build to withstand her answer.', hintTime: 'Sudden death triples your wear after 50s. Aim for more damage per clash or lower wear.', hintDamage: 'You came up short on damage: raise Force/Multi or chain hits; extra Spin alone will not close the gap.',
      bossPhase: { coraza: 'THE SHELL CRACKS', sedienta: 'THE THIRSTY TOP TIGHTENS', gemelas: 'ONLY ONE TWIN LEFT', ancla: 'THE ANCHOR WAKES', puas: 'THE SPIKES BITE HARDER', espejo: 'THE MIRROR SPEEDS UP' },
      ledger: { title: 'RUN LEDGER', in: 'INCOME', out: 'OUTGOING', recent: 'Recent transactions', kind: { start: 'Starting Gold', opening: 'Balance on resume', duelo: 'Duel won', sobrante: 'Spin left', aurora: 'Aurora', ahorro: 'Savings', aguante: 'Counter survived', contrato: "Nyx's contract", cartera: 'Loot: Wallet', reroll: 'Offer reroll', sticker: 'Sticker purchase', piece: 'Part purchase', venta: 'Sticker sale', upgrade: 'Part upgrade', slot: 'Sticker slot', ascension: "Nyx's tithe" } },
      controls: { title: 'CONTROLS', keyboard: 'KEYBOARD', pad: 'CONTROLLER', reset: 'Restore defaults', cancel: 'Back', pressKey: 'Press a key to bind · Esc cancels', pressPad: 'Press a controller button to bind', conflict: 'Conflict: {0} already uses that input.', reserved: 'That key is reserved for navigation/window controls.', saved: 'Binding saved.', actions: { left: 'Aim left', right: 'Aim right', launch: 'Launch / confirm', back: 'Back / pause', pause: 'Pause (pad)', help: 'Help', speed: 'Speed' }, axis: 'Left stick and D-pad up/down remain available for navigation.' },

      newAch: 'Achievement unlocked', music: 'Music', sfx: 'Sound effects', crt: 'CRT filter and aberration', who: 'who is she?', talk: 'Make her talk ▸', whoBtn: 'Who is Nyx?', nyxTitle: 'THE STADIUM IS HERS', challenge: "NYX'S DARE", herGoal: 'HER SPIN', loreGo: 'Win and you keep spinning. Lose and your top rots on her shelf.', loreLose: 'Every top on her shelf belonged to some mug who was sure he had it.', loreWin: "You shut her up. That's why she's staring at you like that.", vLose: 'KERB. NOW. GET OUT.', vWin: 'FINE. PISS OFF THROUGH.', punish: 'BINNED', fallen: 'DOWN', prepared: 'SHE CAME TOOLED UP', whisper: "she already knows how you'll choke", shake: 'Screen shake', flash: 'Flashes', lang: 'Language',
      fullscreen: 'Fullscreen', on: 'On', off: 'Off', reset: 'Erase progress', resetQ: 'Sure? Everything is erased.', seedQ: 'Type a seed (number):',
      play: 'Play', dailyDone: 'Already played today: district {0}.', dailyKit: "Today's top is {0}. Same seed for everyone.",
      record: 'Best: district {0} · {1} runs · {2} wins', unlock: 'Unlocks: {0}', kitWin: 'won',
      tipSpeed: 'Duel speed (F)', tipPause: 'Pause (Esc)', tipHelp: 'How to play (H)', gold: 'Gold', endlessTag: 'ENDLESS',
      stuck: 'Nyx: {0}', heatUp: 'Resentment +{0}', heatDown: 'Resentment {0}', exit: 'Quit game',
    },
  };
  function t(k) {
    let s = k.split('.').reduce((o, p) => (o ? o[p] : undefined), TX[LANG]);
    if (s === undefined) s = k;
    for (let i = 1; i < arguments.length; i++) s = s.split('{' + (i - 1) + '}').join(arguments[i]);
    return s;
  }
  const HELP = {
    es: [
      'Tú <b>no controlas la peonza</b>: la montas en el taller, eliges <b>desde dónde la lanzas</b> y con <b>cuánta fuerza</b>, y el duelo se resuelve solo.',
      'Cada duelo es contra <b>Nyx</b>. Su peonza tiene un <b>giro</b> (su barra): bájaselo a cero a golpes antes de que el tuyo se gaste.',
      'Cada choque hace <b>FUERZA × MULTI</b>, por lo fuerte que fue el golpe. Los <b>críticos</b>, la <b>racha</b> (golpes seguidos), el <b>muro</b> y <b>sacarla del estadio</b> multiplican.',
      'Lanza con la barra en la <b>zona dorada</b>: lanzamiento perfecto, +12 % de giro.',
      'A partir de los 50 s llega la <b>muerte súbita</b>: tu desgaste se triplica.',
      'Entre duelos, en el <b>taller</b>: compra <b>pegatinas</b> (pasivas), cambia <b>piezas</b> y <b>mejora</b> sus huecos. Al vencer a un jefe eliges <b>botín</b>.',
      '<b>Nyx te lee</b>: si gran parte de tu daño sale de una sola cosa, en el siguiente duelo viene preparada contra eso. Varía, o aguántalo y cobra más.',
      '7 barrios × 3 duelos. El tercero de cada barrio es un <b>jefe</b>. Al final espera <b>La Negra</b>.',
      'Controles de teclado y mando reasignables desde <b>Ajustes</b>. <b>Intro</b> también activa el botón principal. Mando compatible.',
    ],
    en: [
      "You <b>don't control the top</b>: you build it in the workshop, choose <b>where you launch from</b> and <b>how hard</b>, and the duel plays out on its own.",
      "Every duel is against <b>Nyx</b>. Her top has <b>Spin</b> (her bar): hit it down to zero before yours wears out.",
      'Each clash deals <b>FORCE × MULTI</b>, scaled by how hard the impact was. <b>Crits</b>, <b>streaks</b> (hits in a row), <b>wall slams</b> and <b>knocking her out</b> multiply it.',
      'Launch with the bar in the <b>gold zone</b> for a perfect launch: +12% Spin.',
      'After 50s comes <b>sudden death</b>: your wear triples.',
      'Between duels, in the <b>workshop</b>: buy <b>stickers</b> (passives), swap <b>pieces</b> and <b>upgrade</b> their slots. Beat a boss to pick <b>loot</b>.',
      '<b>Nyx reads you</b>: if most of your damage comes from one thing, she comes prepared against it next duel. Mix it up, or endure it and earn more.',
      '7 districts × 3 duels. The third of each is a <b>boss</b>. <b>The Black One</b> waits at the end.',
      'Keyboard and controller controls can be rebound in <b>Settings</b>. <b>Enter</b> also activates the main button. Controller supported.',
    ],
  };

  /* ============================ ESCALA ============================ */
  function fit() {
    const k = Math.min(innerWidth / 1280, innerHeight / 720);
    document.documentElement.style.setProperty('--k', String(k));
  }
  addEventListener('resize', fit); fit();

  /* ============================ AUDIO ============================ */
  const AU = { c: null, resumePending: false, resumeAt: 0 };
  function auInit() {
    if (AU.c) {
      const now = performance.now();
      if (AU.c.state === 'suspended' && !AU.resumePending && now >= AU.resumeAt) {
        AU.resumePending = true; AU.resumeAt = now + 1000;
        try { const p = AU.c.resume(); if (p && p.then) p.then(() => { AU.resumePending = false; }, () => { AU.resumePending = false; }); else AU.resumePending = false; }
        catch (e) { AU.resumePending = false; }
      }
      return;
    }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    const c = AU.c = new AC();
    AU.comp = c.createDynamicsCompressor(); AU.comp.threshold.value = -14; AU.comp.ratio.value = 4;
    AU.comp.connect(c.destination);
    AU.sfx = c.createGain(); AU.sfx.connect(AU.comp);
    AU.mus = c.createGain(); AU.mus.connect(AU.comp);
    const len = c.sampleRate;
    AU.nb = c.createBuffer(1, len, c.sampleRate);
    const ch = AU.nb.getChannelData(0);
    for (let i = 0; i < len; i++) ch[i] = Math.random() * 2 - 1;
    setVol();
  }
  function setVol() {
    if (!AU.c) return;
    AU.sfx.gain.value = META.set.sfx * 0.9;
    AU.mus.gain.value = META.set.music * 0.32;
  }
  const mf = (m) => 440 * Math.pow(2, (m - 69) / 12);
  function tone(f, t0, dur, type, vol, dest, f2) {
    const c = AU.c; if (!c) return;
    const o = c.createOscillator(), g = c.createGain();
    o.type = type || 'sine'; o.frequency.setValueAtTime(f, t0);
    if (f2) o.frequency.exponentialRampToValueAtTime(Math.max(20, f2), t0 + dur);
    g.gain.setValueAtTime(0.0001, t0); g.gain.exponentialRampToValueAtTime(vol, t0 + 0.006);
    g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
    o.connect(g); g.connect(dest || AU.sfx); o.start(t0); o.stop(t0 + dur + 0.02);
  }
  function noise(t0, dur, vol, fq, q, type, dest) {
    const c = AU.c; if (!c) return;
    const s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain();
    s.buffer = AU.nb; f.type = type || 'bandpass'; f.frequency.value = fq; f.Q.value = q || 1;
    g.gain.setValueAtTime(vol, t0); g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
    s.connect(f); f.connect(g); g.connect(dest || AU.sfx);
    s.start(t0, Math.random() * 0.5); s.stop(t0 + dur + 0.02);
  }
  const SCALE = [0, 3, 5, 7, 10];
  const SFX = {
    clash(impact, racha, crit) {
      if (!AU.c) return; const n = AU.c.currentTime;
      const v = clamp(0.18 + impact * 0.16, 0.15, 0.6);
      noise(n, 0.07 + impact * 0.04, v, 2200 + impact * 900, 0.8);
      tone(180 + impact * 60, n, 0.12, 'square', v * 0.35, null, 60);
      const i = Math.min(racha - 1, 14), m = 64 + 12 * Math.floor(i / 5) + SCALE[i % 5];
      tone(mf(m), n + 0.01, 0.22, 'triangle', 0.13 + Math.min(0.12, racha * 0.01));
      if (crit) { tone(mf(m + 12), n + 0.04, 0.3, 'square', 0.08); tone(mf(m + 19), n + 0.08, 0.32, 'sine', 0.1); }
    },
    big(rel) { if (!AU.c) return; const n = AU.c.currentTime; tone(90, n, 0.45, 'sine', 0.5 * clamp(rel * 3, 0.4, 1), null, 38); noise(n, 0.3, 0.25, 500, 0.6, 'lowpass'); },
    wall(v) { if (!AU.c) return; const n = AU.c.currentTime; noise(n, 0.09, clamp(v / 1500, 0.04, 0.22), 380, 1.2); },
    slam() { if (!AU.c) return; const n = AU.c.currentTime; tone(120, n, 0.3, 'sine', 0.5, null, 45); noise(n, 0.18, 0.35, 900, 0.7); },
    out() { if (!AU.c) return; const n = AU.c.currentTime; tone(70, n, 0.7, 'sine', 0.6, null, 30); noise(n, 0.5, 0.4, 1600, 0.5); for (let i = 0; i < 4; i++) tone(mf(76 + i * 5), n + 0.05 + i * 0.06, 0.25, 'square', 0.07); },
    hurt(rel) { if (!AU.c) return; const n = AU.c.currentTime; tone(150, n, 0.16, 'sawtooth', 0.12 + rel, null, 70); },
    launch(p) { if (!AU.c) return; const n = AU.c.currentTime; noise(n, 0.4, 0.3, 1200, 0.6, 'bandpass'); tone(200, n, 0.45, 'sawtooth', 0.1, null, 900); if (p) { tone(mf(76), n + 0.1, 0.3, 'square', 0.1); tone(mf(83), n + 0.18, 0.4, 'square', 0.1); } },
    stop() { if (!AU.c) return; const n = AU.c.currentTime; tone(700, n, 0.6, 'triangle', 0.18, null, 120); noise(n, 0.4, 0.12, 3000, 2); },
    bolt() { if (!AU.c) return; const n = AU.c.currentTime; noise(n, 0.6, 0.5, 300, 0.3, 'lowpass'); noise(n, 0.12, 0.4, 4000, 0.5, 'highpass'); },
    tick() { if (!AU.c) return; const n = AU.c.currentTime; tone(1300, n, 0.03, 'square', 0.03); },
    click() { if (!AU.c) return; const n = AU.c.currentTime; tone(900, n, 0.05, 'square', 0.05, null, 600); },
    coin() { if (!AU.c) return; const n = AU.c.currentTime; tone(mf(88), n, 0.08, 'square', 0.07); tone(mf(95), n + 0.06, 0.18, 'square', 0.07); },
    bad() { if (!AU.c) return; const n = AU.c.currentTime; tone(160, n, 0.14, 'square', 0.06, null, 120); },
    win() { if (!AU.c) return; const n = AU.c.currentTime; [64, 67, 71, 76, 79].forEach((m, i) => tone(mf(m), n + i * 0.08, 0.35, 'square', 0.08)); tone(mf(88), n + 0.42, 0.7, 'triangle', 0.12); },
    lose() { if (!AU.c) return; const n = AU.c.currentTime; [67, 63, 60, 55].forEach((m, i) => tone(mf(m), n + i * 0.17, 0.4, 'triangle', 0.12)); },
    angry() { if (!AU.c) return; const n = AU.c.currentTime; tone(55, n, 1.0, 'sawtooth', 0.25, null, 40); noise(n, 0.8, 0.3, 200, 0.5, 'lowpass'); },
    ach() { if (!AU.c) return; const n = AU.c.currentTime; [76, 80, 83, 88].forEach((m, i) => tone(mf(m), n + i * 0.07, 0.3, 'triangle', 0.09)); },
  };

  /* ---------- música procedural por estados (nunca archivos) ---------- */
  const MUS = { step: 0, next: 0, mood: 'menu' };
  const ROOTS = [40, 36, 38, 35];             // Mi, Do, Re, Si
  const QUAL = [[0, 7, 12, 15], [0, 7, 12, 16], [0, 7, 12, 16], [0, 7, 11, 16]];
  function musMood(m) { MUS.mood = m; }
  function musTick() {
    const c = AU.c; if (!c || META.set.music <= 0) return;
    const bpm = { menu: 92, shop: 100, duel: 116, boss: 126, sudden: 140, end: 84 }[MUS.mood] || 100;
    const sp = 60 / bpm / 4;
    if (MUS.next < c.currentTime) MUS.next = c.currentTime + 0.05;
    while (MUS.next < c.currentTime + 0.15) { playStep(MUS.step, MUS.next, sp); MUS.next += sp; MUS.step = (MUS.step + 1) % 64; }
  }
  function playStep(s, tt, sp) {
    const bar = s >> 4, st = s & 15, root = ROOTS[bar], q = QUAL[bar], M = MUS.mood, out = AU.mus;
    const fight = M === 'duel' || M === 'boss' || M === 'sudden';
    if (fight) {
      if (st % 4 === 0) tone(110, tt, 0.18, 'sine', 0.9, out, 42);
      if (st === 4 || st === 12) noise(tt, 0.14, 0.35, 1800, 0.7, 'bandpass', out);
      if (st % 2 === 1) noise(tt, 0.03, M === 'sudden' ? 0.22 : 0.14, 8000, 1, 'highpass', out);
      if (st % 2 === 0) tone(mf(root + (st % 8 === 6 ? 12 : 0)), tt, sp * 1.8, 'sawtooth', 0.22, out);
      const arp = q[(st + (M === 'boss' ? 2 : 0)) % 4];
      tone(mf(root + 36 + arp), tt, sp * 0.9, M === 'boss' ? 'square' : 'triangle', M === 'boss' ? 0.07 : 0.1, out);
      if (M === 'boss' && st % 8 === 0) tone(mf(root + 24), tt, sp * 6, 'sawtooth', 0.08, out, mf(root + 23));
    } else {
      // menú y final: zumbido grave desafinado + caja de música que se equivoca de nota
      if (M === 'menu' || M === 'end') {
        if (st === 0) { tone(mf(root), tt, sp * 16, 'sawtooth', 0.05, out); tone(mf(root) * 1.012, tt, sp * 16, 'sawtooth', 0.05, out); }
        if (st % 2 === 0 && Math.random() < 0.22) tone(mf(root + 60 + SCALE[(Math.random() * 5) | 0]) * (1 + (Math.random() - 0.5) * 0.012), tt, sp * 5, 'sine', 0.045, out);
      }
      if (st === 0) for (const k of q.slice(1)) tone(mf(root + 24 + k), tt, sp * 15, 'triangle', 0.07, out);
      if (st === 0 || st === 10) tone(mf(root + 12), tt, sp * 6, 'sine', 0.3, out);
      if (M !== 'end' && st % 4 === 2) noise(tt, 0.03, 0.06, 7000, 1, 'highpass', out);
      if (M === 'shop' && st % 3 === 0) tone(mf(root + 48 + q[(st / 3) % 4 | 0]), tt, sp, 'sine', 0.06, out);
    }
  }

  /* ============================== NYX ============================== */
  function nyxSvg(mood) {
    const eyes = {
      neutral: '<ellipse cx="39" cy="54" rx="4.5" ry="3.6" fill="#ff4fa3"/><ellipse cx="57" cy="54" rx="4.5" ry="3.6" fill="#ff4fa3"/><circle cx="39" cy="54" r="1.8"/><circle cx="57" cy="54" r="1.8"/>',
      smug: '<path d="M34 54 q5 -3 10 0" stroke="#000" stroke-width="2.5" fill="none"/><path d="M52 54 q5 -3 10 0" stroke="#000" stroke-width="2.5" fill="none"/><ellipse cx="39" cy="55.5" rx="4" ry="1.8" fill="#ff4fa3"/><ellipse cx="57" cy="55.5" rx="4" ry="1.8" fill="#ff4fa3"/>',
      angry: '<path d="M33 47 l11 4" stroke="#000" stroke-width="3"/><path d="M63 47 l-11 4" stroke="#000" stroke-width="3"/><ellipse cx="39" cy="55" rx="4" ry="3" fill="#ff2e63"/><ellipse cx="57" cy="55" rx="4" ry="3" fill="#ff2e63"/><circle cx="39" cy="55" r="1.4"/><circle cx="57" cy="55" r="1.4"/>',
      shock: '<circle cx="39" cy="54" r="5.5" fill="#fff" stroke="#000" stroke-width="1.5"/><circle cx="57" cy="54" r="5.5" fill="#fff" stroke="#000" stroke-width="1.5"/><circle cx="39" cy="54" r="2.2" fill="#ff4fa3"/><circle cx="57" cy="54" r="2.2" fill="#ff4fa3"/>',
      sad: '<path d="M34 50 l10 -2" stroke="#000" stroke-width="2.5"/><path d="M62 50 l-10 -2" stroke="#000" stroke-width="2.5"/><ellipse cx="39" cy="55" rx="4" ry="3" fill="#ff4fa3"/><ellipse cx="57" cy="55" rx="4" ry="3" fill="#ff4fa3"/>',
    };
    const mouth = {
      neutral: '<path d="M42 67 h12" stroke="#000" stroke-width="2.5"/>',
      smug: '<path d="M41 66 q8 5 15 -3" stroke="#000" stroke-width="2.5" fill="none"/>',
      angry: '<path d="M40 69 q8 -6 16 0" stroke="#000" stroke-width="2.5" fill="#7a0d2e"/>',
      shock: '<ellipse cx="48" cy="68" rx="4" ry="5" fill="#3a0718" stroke="#000" stroke-width="2"/>',
      sad: '<path d="M41 69 q7 -4 14 0" stroke="#000" stroke-width="2.5" fill="none"/>',
    };
    const m = eyes[mood] ? mood : 'neutral';
    return '<svg viewBox="0 0 96 96" aria-hidden="true"><rect width="96" height="96" fill="#1a0f2c"/>' +
      '<path d="M12 96 C12 40 24 12 48 12 C72 12 84 40 84 96 Z" fill="#2b0f3d" stroke="#000" stroke-width="2"/>' +
      '<path d="M22 96 q0 -16 26 -16 q26 0 26 16 z" fill="#ff4fa3" stroke="#000" stroke-width="2"/>' +
      '<rect x="42" y="70" width="12" height="12" fill="#e9d5ff"/>' +
      '<ellipse cx="48" cy="52" rx="21" ry="24" fill="#f3e8ff" stroke="#000" stroke-width="2"/>' +
      '<path d="M25 50 C22 24 40 17 50 19 C67 19 76 32 71 52 C66 39 57 33 45 35 C37 39 31 44 25 50 Z" fill="#3b0f57" stroke="#000" stroke-width="2"/>' +
      '<path d="M60 22 l10 -12 l2 14 z" fill="#ff4fa3" stroke="#000" stroke-width="2"/>' +
      eyes[m] + mouth[m] +
      '<path d="M25 60 l4 0 l-2 6 z" fill="#ffd166" stroke="#000" stroke-width="1"/></svg>';
  }
  const UI = {
    phase: 'title', mood: 'smug', say: '', speed: 1, paused: false, angle: -Math.PI / 2, pwT: 0, aimT: 0,
    afterT: 0, res: null, stopT: 0, pad: false, confirm: null, modal: null, modalBack: null,
  };
  const NYXEXPR = { smug: 'smug', angry: 'angry', shock: 'shock', sad: 'hurt', hurt: 'hurt', neutral: 'neutral', laugh: 'laugh', dead: 'dead', wink: 'wink', taunt: 'taunt' };
  const NYXL = window.NYXL;
  // elige una frase [es, en, expresión]; con resentimiento alto se cuelan las de «picada»
  function nyxPick(kind) {
    let pool = NYXL[kind] || NYXL.taunt;
    const heat = RUN ? RUN.heat : META.heat;
    if (kind === 'taunt' || kind === 'hello' || kind === 'boss' || kind === 'shop') {
      if (heat >= 90 && Math.random() < 0.45) pool = NYXL.picadaMax;
      else if (heat >= 45 && Math.random() < 0.35) pool = NYXL.picada;
    }
    return pool[(Math.random() * pool.length) | 0];
  }
  function nyxWxLine(id) { const l = NYXL.wx[id]; return l ? l[(Math.random() * l.length) | 0] : null; }
  let nyxLastSay = 0; const nyxSeen = {};
  // reacciones en vivo, con freno para que no sature: comenta lo que pasa en el tablero
  function nyxReact(kind, force) {
    const now = performance.now();
    const gap = MUS.mood === 'boss' || MUS.mood === 'sudden' ? 3800 : 5200;
    if (!force && now - nyxLastSay < gap) return;
    let pick = null;
    if (kind === 'combo') { if (!nyxSeen.combo || Math.random() < 0.5) { nyxSeen.combo = 1; pick = nyxPick('combo'); } }
    else if (kind === 'hurt') { if (Math.random() < 0.7) pick = nyxPick('hurt'); }
    else if (kind === 'idle') { if (Math.random() < 0.45) pick = nyxPick('taunt'); }
    else pick = nyxPick(kind);
    if (!pick) return;
    nyxLastSay = now;
    nyxSay(pick);
  }
  function nyxSay(line, mood) {
    if (Array.isArray(line) && line.length === 3) { mood = line[2]; }
    UI.say = Array.isArray(line) ? line[LI] : line;
    if (mood) UI.mood = mood;
    const ex = NYXEXPR[UI.mood] || 'taunt';
    for (const b of $$('.bub')) { b.textContent = UI.say; b.classList.remove('pop'); void b.offsetWidth; b.classList.add('pop'); }
    NYXART.setState(ex);
    if (ex !== 'dead') NYXART.talk(ex, Math.min(4200, 900 + UI.say.length * 45));
  }
  // monta un retrato en un <canvas> ya presente; `w` lo ajusta al hueco disponible
  function mountNyx(id, variant, w, opts) {
    const el = document.getElementById(id); if (!el) return;
    const wxId = D ? D.wx.id : (RUN && !RUN.over && (UI.phase === 'pre' || UI.phase === 'aim') ? RUN.next.wx : null);
    NYXART.mount(id, NYXEXPR[UI.mood] || 'taunt', variant, Object.assign({ weather: wxId }, opts || {}));
    if (w) { const r = el.height / el.width; el.style.width = w + 'px'; el.style.height = Math.round(w * r) + 'px'; }
  }

  /* ============================ EFECTOS ============================ */
  const FX = { glitch: 0, parts: [], floats: [], bolts: [], shake: 0, flash: 0, flashC: '#fff', trails: new Map(), wx: [], stop: 0, last: null };
  function part(x, y, n, col, sp, life, size) {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * TAU, v = sp * (0.3 + Math.random());
      FX.parts.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v, life: life * (0.6 + Math.random() * 0.6), max: life, c: col, s: size || 3 });
    }
    if (FX.parts.length > 700) FX.parts.splice(0, FX.parts.length - 700);
  }
  function floatTxt(x, y, txt, col, size, vy) {
    FX.floats.push({ x, y, txt, c: col, s: size, life: 1.1, max: 1.1, vy: vy === undefined ? -55 : vy });
    if (FX.floats.length > 40) FX.floats.shift();
  }
  function shake(a) { if (META.set.shake) FX.shake = Math.max(FX.shake, a); }
  function flash(a, c) { if (META.set.flash) { FX.flash = Math.max(FX.flash, a); FX.flashC = c || '#fff'; } }
  let bannerT = 0;
  function banner(txt, col) {
    const b = $('#banner');
    b.textContent = txt; b.style.color = col || '#fff';
    b.classList.remove('on'); void b.offsetWidth; b.classList.add('on');
    clearTimeout(bannerT); bannerT = setTimeout(() => b.classList.remove('on'), 1400);
  }
  function toast(title, sub) {
    const el = document.createElement('div');
    el.className = 'toast'; el.innerHTML = esc(title) + (sub ? '<small>' + esc(sub) + '</small>' : '');
    $('#toasts').appendChild(el);
    setTimeout(() => el.remove(), 3500);
  }
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  /* ======================= AURA · FONDO EN REMOLINO =======================
     Pintura líquida a baja resolución (160×90) que se escala con suavizado:
     barata y con ese aire de óleo en movimiento. La paleta sigue al momento del juego. */
  const BG = { cv: $('#bg'), w: 160, h: 90, t: 0, img: null, half: 0, pal: null, geom: null };
  BG.cv.width = BG.w; BG.cv.height = BG.h;
  BG.ctx = BG.cv.getContext('2d');
  BG.img = BG.ctx.createImageData(BG.w, BG.h);
  // Geometría invariable del shader: no recalcular sqrt/atan2 para cada píxel y frame.
  BG.geom = new Float64Array(BG.w * BG.h * 3);
  { let p = 0; for (let y = 0; y < BG.h; y++) for (let x = 0; x < BG.w; x++) {
    const v = (y - BG.h / 2) / BG.h, u = (x - BG.w / 2) / BG.h, r = Math.sqrt(u * u + v * v);
    BG.geom[p++] = Math.atan2(v, u); BG.geom[p++] = r; BG.geom[p++] = clamp(1.25 - r * 1.35, 0.15, 1);
  } }
  const PALS = {
    menu: [[16, 4, 30], [120, 14, 70], [58, 18, 120]],
    shop: [[8, 10, 26], [36, 22, 92], [10, 70, 90]],
    duel: [[10, 4, 18], [70, 10, 60], [26, 30, 90]],
    boss: [[18, 2, 6], [150, 8, 40], [60, 6, 70]],
    sudden: [[24, 0, 0], [200, 10, 30], [90, 0, 30]],
    end: [[6, 2, 10], [60, 6, 40], [20, 10, 40]],
  };
  BG.pal = PALS.menu.map((c) => c.slice());
  function drawBg(dt) {
    BG.t += dt * (MUS.mood === 'sudden' ? 1.8 : MUS.mood === 'boss' ? 1.3 : 1);
    const tg = PALS[MUS.mood] || PALS.menu, k = Math.min(1, dt * 1.5);
    for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) BG.pal[i][j] += (tg[i][j] - BG.pal[i][j]) * k;
    if ((BG.half = (BG.half + 1) % 2)) return;          // 30 fps de fondo sobran
    const d = BG.img.data, T = BG.t, P = BG.pal, geom = BG.geom;
    const sw = 2.6 + Math.sin(T * 0.13) * 0.8;
    let o = 0, g = 0;
    for (let i = 0, n = BG.w * BG.h; i < n; i++) {
      const base = geom[g++], r = geom[g++], vig = geom[g++];
      const a = base + r * sw - T * 0.22;
      const px = r * Math.cos(a), py = r * Math.sin(a);
      const f = (Math.sin(px * 7.5 + T * 0.35) + Math.sin(py * 6.2 - T * 0.27) + Math.sin((px + py) * 4 + T * 0.5)) / 3;
      const b = 0.5 + 0.5 * Math.sin(f * 4.2 + r * 3.0);   // bandas de pintura
      const c = clamp(f * 0.5 + 0.5, 0, 1);
      d[o] = (P[0][0] + (P[1][0] - P[0][0]) * b + (P[2][0] - P[0][0]) * c * 0.6) * vig;
      d[o + 1] = (P[0][1] + (P[1][1] - P[0][1]) * b + (P[2][1] - P[0][1]) * c * 0.6) * vig;
      d[o + 2] = (P[0][2] + (P[1][2] - P[0][2]) * b + (P[2][2] - P[0][2]) * c * 0.6) * vig;
      d[o + 3] = 255; o += 4;
    }
    BG.ctx.putImageData(BG.img, 0, 0);
  }

  /* ======================= CRT · ABERRACIÓN · GRANO =======================
     Una sola capa encima de todo: scanlines + franjas rojo/cian + viñeta (imagen fija),
     lavado de color que gira, banda rodante y grano. Pocas drawImage por frame. */
  const CRT = { cv: $('#crt'), glass: null, psy: null, grain: null, ab: 1.2, pat: null };
  CRT.ctx = CRT.cv.getContext('2d');
  (function buildCrt() {
    const W = 1280, H = 720;
    const g = CRT.glass = document.createElement('canvas'); g.width = W; g.height = H;
    const c = g.getContext('2d');
    for (let y = 0; y < H; y += 3) { c.fillStyle = 'rgba(0,0,0,.16)'; c.fillRect(0, y, W, 1); }
    const fringe = (x0, col) => { const rg = c.createRadialGradient(x0, H / 2, 0, x0, H / 2, W * 0.6); rg.addColorStop(0, col); rg.addColorStop(1, 'rgba(0,0,0,0)'); c.fillStyle = rg; c.fillRect(0, 0, W, H); };
    c.globalAlpha = 0.13; fringe(0, 'rgba(255,30,90,1)'); fringe(W, 'rgba(30,200,255,1)'); c.globalAlpha = 1;
    const vg = c.createRadialGradient(W / 2, H / 2, H * 0.32, W / 2, H / 2, W * 0.66);
    vg.addColorStop(0, 'rgba(0,0,0,0)'); vg.addColorStop(1, 'rgba(2,0,6,.78)');
    c.fillStyle = vg; c.fillRect(0, 0, W, H);
    const pz = CRT.psy = document.createElement('canvas'); pz.width = pz.height = 256;
    const p2 = pz.getContext('2d');
    const blob = (x, y, col, r) => { const rg = p2.createRadialGradient(x, y, 0, x, y, r); rg.addColorStop(0, col); rg.addColorStop(1, 'rgba(0,0,0,0)'); p2.fillStyle = rg; p2.fillRect(0, 0, 256, 256); };
    blob(70, 80, 'rgba(255,40,120,.9)', 150); blob(186, 96, 'rgba(120,60,255,.9)', 150); blob(120, 200, 'rgba(40,200,255,.7)', 150);
    const gr = CRT.grain = document.createElement('canvas'); gr.width = gr.height = 200;
    const g2 = gr.getContext('2d'), im = g2.createImageData(200, 200);
    for (let i = 0; i < im.data.length; i += 4) { const v = Math.random() * 255; im.data[i] = im.data[i + 1] = im.data[i + 2] = v; im.data[i + 3] = Math.random() < 0.5 ? 26 : 0; }
    g2.putImageData(im, 0, 0);
    CRT.pat = CRT.ctx.createPattern(gr, 'repeat');
  })();
  function drawCrt(now) {
    if (!META.set.crt) return; // .nofx oculta el canvas; no limpiar un lienzo HD cada frame
    const c = CRT.ctx;
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.clearRect(0, 0, 1280, 720);
    c.save(); c.globalCompositeOperation = 'screen';
    c.globalAlpha = 0.07 + Math.min(0.2, FX.flash * 0.5) + (MUS.mood === 'boss' || MUS.mood === 'sudden' ? 0.05 : 0);
    c.translate(640, 360); c.rotate(now * 0.0001); c.drawImage(CRT.psy, -800, -800, 1600, 1600);
    c.restore();
    const y = ((now * 0.00035) % 1.4 - 0.3) * 720;
    const sg = c.createLinearGradient(0, y, 0, y + 170);
    sg.addColorStop(0, 'rgba(200,170,255,0)'); sg.addColorStop(0.5, 'rgba(200,170,255,.05)'); sg.addColorStop(1, 'rgba(200,170,255,0)');
    c.fillStyle = sg; c.fillRect(0, y, 1280, 170);
    c.globalAlpha = 0.55;
    const gx = (Math.random() * 200) | 0, gy = (Math.random() * 200) | 0;
    c.translate(-gx, -gy); c.fillStyle = CRT.pat; c.fillRect(gx, gy, 1280, 720); c.setTransform(1, 0, 0, 1, 0, 0);
    c.globalAlpha = 1;
    c.drawImage(CRT.glass, 0, 0);
    if (Math.random() < 0.02) { c.fillStyle = 'rgba(255,255,255,.025)'; c.fillRect(0, 0, 1280, 720); }
  }
  // cortes de glitch: tiras del lienzo desplazadas (golpes enormes, Nyx enfadada, rayos)
  function glitch(amount) {
    if (!META.set.crt || !META.set.flash) return;
    const n = 2 + (amount * 4 | 0);
    for (let i = 0; i < n; i++) {
      const y = 40 + Math.random() * 640, h = 4 + Math.random() * 22, dx = (Math.random() - 0.5) * 40 * amount;
      ctx.drawImage(cv, 300, y, 680, h, 300 + dx, y, 680, h);
    }
    ctx.save(); ctx.globalCompositeOperation = 'screen'; ctx.globalAlpha = 0.35 * amount;
    ctx.drawImage(cv, 300, 0, 680, 720, 300 - 4 * amount, 0, 680, 720);
    ctx.restore();
  }
  // ojos en la oscuridad del menú: parpadean y siguen al ratón
  const EYES = { blink: 0, next: 3, mx: 640, my: 360 };
  function drawEyes(dt) {
    EYES.next -= dt;
    if (EYES.next <= 0) { EYES.blink = 0.16; EYES.next = 2.5 + Math.random() * 5; }
    if (EYES.blink > 0) EYES.blink -= dt;
    const open = EYES.blink > 0 ? Math.abs(EYES.blink - 0.08) / 0.08 : 1;
    const pulse = 0.55 + 0.25 * Math.sin(idleT * 1.7);
    for (const ex of EYE_X) {
      const cy = 118, rx = 70, ry = 26 * open;
      ctx.save();
      ctx.globalAlpha = 0.20 * pulse + 0.06;
      const g = ctx.createRadialGradient(ex, cy, 4, ex, cy, rx * 1.6);
      g.addColorStop(0, '#ff2e88'); g.addColorStop(1, 'rgba(255,46,136,0)');
      ctx.fillStyle = g; ctx.fillRect(ex - rx * 2, cy - 80, rx * 4, 160);
      ctx.globalAlpha = 0.55 * pulse;
      ctx.fillStyle = '#ff2e88';
      ctx.beginPath(); ctx.ellipse(ex, cy, rx, Math.max(0.5, ry), 0, 0, TAU); ctx.fill();
      if (open > 0.3) {
        const lx = clamp((EYES.mx - ex) / 30, -18, 18), ly = clamp((EYES.my - cy) / 60, -6, 6);
        ctx.globalAlpha = 0.9 * pulse; ctx.fillStyle = '#06030b';
        ctx.beginPath(); ctx.ellipse(ex + lx, cy + ly, 7, ry * 0.85, 0, 0, TAU); ctx.fill();
      }
      ctx.restore();
    }
  }

  /* ============================ VISTA ============================ */
  const VIEW = { cx: 640, cy: 398, sc: 1 };
  const sx = (x) => VIEW.cx + x * VIEW.sc, sy = (y) => VIEW.cy + y * VIEW.sc;
  function setView(arena) { VIEW.sc = Math.min(1.05, 296 / (arena.R + 18)); }

  // cómo se ve cada clima sobre el tablero: k = tipo de partícula, n = cuántas, c = color (r,g,b)
  const WXV = {
    lluvia: { k: 'rain', n: 140, c: '160,210,255' }, tormenta: { k: 'rain', n: 160, c: '170,160,255' },
    supercelula: { k: 'rain', n: 220, c: '140,150,255' }, acida: { k: 'rain', n: 130, c: '163,230,53' },
    viento: { k: 'wind', n: 60, c: '200,255,230' }, tornado: { k: 'wind', n: 110, c: '94,234,212' },
    vendaval: { k: 'wind', n: 170, c: '34,211,238' },
    nieve: { k: 'snow', n: 70, c: '240,250,255' }, ventisca: { k: 'snow', n: 230, c: '225,240,255', fast: 1 },
    granizo: { k: 'snow', n: 50, c: '230,240,255', big: 1 }, ceniza: { k: 'snow', n: 150, c: '150,150,160' },
    asfalto: { k: 'ember', n: 70, c: '255,120,60' }, calor: { k: 'ember', n: 16, c: '255,170,80' },
    niebla: { k: 'fog' }, eclipse: { k: 'dark' }, aurora: { k: 'aurora' },
    marea: { k: 'tide', c: '56,189,248' }, mareanegra: { k: 'tide', c: '14,60,90', n: 0 },
  };
  function initWeather(wx) {
    FX.wx = [];
    const v = WXV[wx.id], n = v && v.n ? v.n : 0;
    for (let i = 0; i < n; i++) FX.wx.push({ x: 300 + Math.random() * 680, y: Math.random() * 720, v: 0.5 + Math.random(), s: Math.random() });
  }

  /* ============================ RENDER ============================ */
  const EYE_X = [535, 745];
  const IDLE_TOPS = [[0, '#5ee7ff', '#0b3a52'], [Math.PI, '#ff2e88', '#1a0f2c']];
  const AURORA_STROKES = ['rgba(103,232,249,.22)', 'rgba(57,255,136,.18)', 'rgba(192,132,252,.18)'];
  const WX_TINT = {
    lluvia: '#0f1a33', nieve: '#12223a', ventisca: '#1a243a', granizo: '#16233a', calor: '#2c100f', asfalto: '#3a0c08',
    tormenta: '#140a26', supercelula: '#0e0a30', niebla: '#1b1a2a', tornado: '#0a2226', vendaval: '#08222a', acida: '#16240a',
    aurora: '#0a1f2a', marea: '#0a1c30', mareanegra: '#040c14', eclipse: '#0a0418', ceniza: '#1c1c20', calma: '#1a1a26',
  };
  const WALL_SEGMENTS = new WeakMap();
  function wallSegments(A) {
    let entry = WALL_SEGMENTS.get(A);
    if (entry) return entry;
    let pts = null, segs = [[0, TAU]];
    if (A.gaps.length) {
      pts = A.gaps.map((q) => { const s0 = (((q.a - q.w / 2) % TAU) + TAU) % TAU; return [s0, s0 + q.w]; }).sort((a, b) => a[0] - b[0]);
      segs = [];
      for (let i = 0; i < pts.length; i++) segs.push([pts[i][1], i + 1 < pts.length ? pts[i + 1][0] : pts[0][0] + TAU]);
    }
    entry = { pts, segs };
    WALL_SEGMENTS.set(A, entry);
    return entry;
  }
  function drawArena(A, W) {
    const R = A.R * VIEW.sc, cx = VIEW.cx, cy = VIEW.cy;
    // suelo
    const g = ctx.createRadialGradient(cx, cy - R * 0.2, R * 0.1, cx, cy, R);
    const tint = WX_TINT[W.id] || '#170c2a';
    g.addColorStop(0, 'rgba(46,30,80,.92)'); g.addColorStop(0.7, tint + 'e6'); g.addColorStop(1, 'rgba(4,2,10,.97)');
    ctx.fillStyle = g; ctx.beginPath(); ctx.arc(cx, cy, R, 0, TAU); ctx.fill();
    ctx.strokeStyle = 'rgba(255,255,255,.05)'; ctx.lineWidth = 2;
    for (let i = 1; i <= 4; i++) { ctx.beginPath(); ctx.arc(cx, cy, R * i / 5, 0, TAU); ctx.stroke(); }
    ctx.fillStyle = 'rgba(255,79,163,.18)'; ctx.beginPath(); ctx.arc(cx, cy, 10, 0, TAU); ctx.fill();
    // Los huecos no cambian durante el duelo: precalcular arcos y segmentos una vez por arena.
    ctx.lineWidth = 14 * VIEW.sc; ctx.lineCap = 'butt';
    const wall = wallSegments(A), segs = wall.segs;
    if (wall.pts) {
      ctx.strokeStyle = '#ff2e88'; ctx.setLineDash([6, 6]); ctx.lineWidth = 4;
      for (const p of wall.pts) { ctx.beginPath(); ctx.arc(cx, cy, R + 4, p[0], p[1]); ctx.stroke(); }
      ctx.setLineDash([]); ctx.lineWidth = 14 * VIEW.sc;
    }
    for (const s of segs) {
      ctx.strokeStyle = '#000'; ctx.lineWidth = 18 * VIEW.sc; ctx.beginPath(); ctx.arc(cx, cy, R + 7, s[0], s[1]); ctx.stroke();
      ctx.strokeStyle = '#3a1d5e'; ctx.lineWidth = 12 * VIEW.sc; ctx.beginPath(); ctx.arc(cx, cy, R + 7, s[0], s[1]); ctx.stroke();
      ctx.save(); ctx.shadowColor = '#ff2e88'; ctx.shadowBlur = 14;
      ctx.strokeStyle = '#c45cff'; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(cx, cy, R + 2, s[0], s[1]); ctx.stroke(); ctx.restore();
    }
  }
  function drawTop(d, b) {
    const x = sx(b.x), y = sy(b.y), r = b.R * VIEW.sc, sf = clamp(b.giro / b.giroMax, 0, 1);
    const c1 = b.team === 0 ? (b.main ? '#5ee7ff' : '#a5f3fc') : (b.color || '#c084fc');
    const c2 = b.team === 0 ? '#ffffff' : '#1a0f2c';
    const c3 = b.team === 0 ? '#0b3a52' : '#ffffff';
    // estela
    let tr = FX.trails.get(b);
    if (!tr) { tr = []; FX.trails.set(b, tr); }
    if (b.alive) { tr.push(x, y); if (tr.length > 24) tr.splice(0, 2); }
    if (tr.length > 4) {
      ctx.strokeStyle = c1; ctx.lineCap = 'round';
      for (let i = 2; i < tr.length; i += 2) {
        ctx.globalAlpha = (i / tr.length) * 0.35; ctx.lineWidth = r * 0.9 * (i / tr.length);
        ctx.beginPath(); ctx.moveTo(tr[i - 2], tr[i - 1]); ctx.lineTo(tr[i], tr[i + 1]); ctx.stroke();
      }
      ctx.globalAlpha = 1;
    }
    if (META.set.crt && b.alive) {
      const ag = ctx.createRadialGradient(x, y, r * 0.6, x, y, r * 2.6);
      ag.addColorStop(0, b.team ? 'rgba(255,46,136,.22)' : 'rgba(94,231,255,.18)'); ag.addColorStop(1, 'rgba(0,0,0,0)');
      ctx.fillStyle = ag; ctx.beginPath(); ctx.arc(x, y, r * 2.6, 0, TAU); ctx.fill();
      const o = CRT.ab * 1.6 + (d.t - b.hitT < 0.15 ? 5 : 0);
      ctx.save(); ctx.globalCompositeOperation = 'screen'; ctx.globalAlpha = 0.5; ctx.lineWidth = 3;
      ctx.strokeStyle = '#ff1e5a'; ctx.beginPath(); ctx.arc(x - o, y, r, 0, TAU); ctx.stroke();
      ctx.strokeStyle = '#1ee0ff'; ctx.beginPath(); ctx.arc(x + o, y, r, 0, TAU); ctx.stroke();
      ctx.restore();
    }
    const wob = b.alive ? (1 - sf) * (1 - sf) * 0.5 : 0.6;
    const tilt = Math.sin(d.t * 9 + (b.team ? 1 : 0)) * wob;
    ctx.save(); ctx.translate(x, y);
    ctx.fillStyle = 'rgba(0,0,0,.45)'; ctx.beginPath(); ctx.ellipse(4, 6, r * 1.05, r * 0.85, 0, 0, TAU); ctx.fill();
    ctx.scale(1 - Math.abs(tilt) * 0.35, 1);
    ctx.rotate(b.ang);
    ctx.fillStyle = b.alive ? c1 : '#555c78'; ctx.strokeStyle = '#000'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.arc(0, 0, r, 0, TAU); ctx.fill(); ctx.stroke();
    ctx.fillStyle = c3;
    for (let k = 0; k < 3; k++) { ctx.beginPath(); ctx.moveTo(0, 0); ctx.arc(0, 0, r - 2, k * TAU / 3, k * TAU / 3 + 0.55); ctx.closePath(); ctx.fill(); }
    if (b.alive && sf > 0.3) { ctx.strokeStyle = 'rgba(255,255,255,.35)'; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(0, 0, r * 0.68, 0, TAU * 0.8); ctx.stroke(); }
    ctx.fillStyle = c2; ctx.strokeStyle = '#000'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.arc(0, 0, r * 0.32, 0, TAU); ctx.fill(); ctx.stroke();
    if (d.t - b.hitT < 0.08) { ctx.fillStyle = 'rgba(255,255,255,.7)'; ctx.beginPath(); ctx.arc(0, 0, r, 0, TAU); ctx.fill(); }
    ctx.restore();
    // anillo de giro
    if (b.alive) {
      ctx.strokeStyle = sf < 0.25 ? '#ff5d5d' : (b.team === 0 ? '#5ee7ff' : c1); ctx.lineWidth = 3;
      ctx.beginPath(); ctx.arc(x, y, r + 6, -Math.PI / 2, -Math.PI / 2 + TAU * sf); ctx.stroke();
    }
  }
  function drawWeatherOver(W, dt) {
    const v = WXV[W.id]; if (!v) return;
    const p = FX.wx, T = D ? D.t : 0;
    ctx.save(); ctx.beginPath(); ctx.rect(300, 0, 680, 720); ctx.clip();
    if (v.k === 'rain') {
      ctx.strokeStyle = 'rgba(' + v.c + ',.38)'; ctx.lineWidth = 1.5; ctx.beginPath();
      for (const q of p) { q.y += 700 * q.v * dt; q.x -= 90 * dt; if (q.y > 720) { q.y = -10; q.x = 300 + Math.random() * 760; } ctx.moveTo(q.x, q.y); ctx.lineTo(q.x - 4, q.y + 14); }
      ctx.stroke();
    } else if (v.k === 'wind') {
      const a = D ? D.windA : 0, vx = Math.cos(a), vy = Math.sin(a), sp = W.id === 'vendaval' ? 520 : 280;
      ctx.strokeStyle = 'rgba(' + v.c + ',.28)'; ctx.lineWidth = 1.5; ctx.beginPath();
      for (const q of p) {
        q.x += vx * sp * q.v * dt; q.y += vy * sp * q.v * dt;
        if (q.x < 290) q.x += 700; if (q.x > 990) q.x -= 700; if (q.y < -10) q.y += 740; if (q.y > 730) q.y -= 740;
        ctx.moveTo(q.x, q.y); ctx.lineTo(q.x - vx * 22, q.y - vy * 22);
      }
      ctx.stroke();
    } else if (v.k === 'snow') {
      ctx.fillStyle = 'rgba(' + v.c + ',.75)';
      for (const q of p) {
        q.y += (v.fast ? 170 : v.big ? 420 : 60) * q.v * dt; q.x += (v.fast ? 130 : 10) * dt + Math.sin(q.y * 0.02) * 0.3;
        if (q.y > 720) { q.y = -5; q.x = 300 + Math.random() * 680; } if (q.x > 990) q.x = 300;
        const z = v.big ? 3 + q.s * 3 : 1 + q.s * 2.5; ctx.fillRect(q.x, q.y, z, z);
      }
    } else if (v.k === 'ember') {
      ctx.fillStyle = 'rgba(255,90,40,' + (W.id === 'asfalto' ? 0.10 + 0.04 * Math.sin(T * 3) : 0.05) + ')'; ctx.fillRect(300, 0, 680, 720);
      for (const q of p) {
        q.y -= 90 * q.v * dt; q.x += Math.sin(q.y * 0.03 + q.s * 6) * 0.6;
        if (q.y < -5) { q.y = 725; q.x = 300 + Math.random() * 680; }
        ctx.fillStyle = 'rgba(' + v.c + ',' + (0.4 + q.s * 0.5) + ')'; ctx.fillRect(q.x, q.y, 2 + q.s * 2, 2 + q.s * 2);
      }
    } else if (v.k === 'fog') {
      const g = ctx.createRadialGradient(640, 398, 60, 640, 398, 420);
      g.addColorStop(0, 'rgba(200,210,230,0)'); g.addColorStop(1, 'rgba(200,210,230,.38)');
      ctx.fillStyle = g; ctx.fillRect(300, 0, 680, 720);
      for (let i = 0; i < 4; i++) { const fx = 640 + Math.sin(T * 0.3 + i * 1.7) * 220, fy = 250 + i * 90; const fg = ctx.createRadialGradient(fx, fy, 10, fx, fy, 170); fg.addColorStop(0, 'rgba(210,220,235,.16)'); fg.addColorStop(1, 'rgba(210,220,235,0)'); ctx.fillStyle = fg; ctx.fillRect(300, 0, 680, 720); }
    } else if (v.k === 'dark') {
      // eclipse: todo a oscuras salvo alrededor de las peonzas, y el anillo arriba
      // la oscuridad se pinta en una capa aparte y se le recortan los focos; así no borra el tablero
      if (!FX.dark) { FX.dark = document.createElement('canvas'); FX.dark.width = 680; FX.dark.height = 720; }
      const dc = FX.dark.getContext('2d');
      dc.globalCompositeOperation = 'source-over'; dc.clearRect(0, 0, 680, 720);
      dc.fillStyle = 'rgba(6,0,16,.80)'; dc.fillRect(0, 0, 680, 720);
      dc.globalCompositeOperation = 'destination-out';
      if (D) for (const b of D.bodies) { if (!b.alive) continue; const lx = sx(b.x) - 300, ly = sy(b.y); const lg = dc.createRadialGradient(lx, ly, 14, lx, ly, 130); lg.addColorStop(0, 'rgba(0,0,0,1)'); lg.addColorStop(1, 'rgba(0,0,0,0)'); dc.fillStyle = lg; dc.beginPath(); dc.arc(lx, ly, 130, 0, TAU); dc.fill(); }
      ctx.drawImage(FX.dark, 300, 0);
      ctx.save(); ctx.shadowColor = '#a78bfa'; ctx.shadowBlur = 24; ctx.strokeStyle = 'rgba(210,190,255,.9)'; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(900, 118, 24, 0, TAU); ctx.stroke();
      ctx.fillStyle = '#04000a'; ctx.beginPath(); ctx.arc(900, 118, 22, 0, TAU); ctx.fill(); ctx.restore();
    } else if (v.k === 'aurora') {
      for (let i = 0; i < 3; i++) {
        ctx.strokeStyle = AURORA_STROKES[i]; ctx.lineWidth = 26; ctx.beginPath();
        for (let xx = 300; xx <= 980; xx += 20) { const yy = 110 + i * 34 + Math.sin(xx * 0.012 + T * 0.6 + i) * 26; if (xx === 300) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy); }
        ctx.stroke();
      }
    } else if (v.k === 'tide') {
      // el anillo de agua entra cuando el estadio aprieta y sale cuando suelta
      const k = W.tide ? 0.5 + 0.5 * Math.sin(T * 1.1) : 0.5 + 0.2 * Math.sin(T * 0.7);
      const R = D ? D.arena.R * VIEW.sc : 280;
      ctx.strokeStyle = 'rgba(' + v.c + ',' + (W.tide ? 0.30 : 0.55) + ')'; ctx.lineWidth = R * (0.10 + 0.34 * k);
      ctx.beginPath(); ctx.arc(VIEW.cx, VIEW.cy, R - ctx.lineWidth / 2, 0, TAU); ctx.stroke();
      if (!W.tide) { ctx.fillStyle = 'rgba(2,10,20,.30)'; ctx.fillRect(300, 0, 680, 720); }
    }
    ctx.restore();
  }
  function bar(x, y, w, h, f, col, back) {
    ctx.fillStyle = '#000'; ctx.fillRect(x - 3, y - 3, w + 6, h + 6);
    ctx.fillStyle = back || '#1d2443'; ctx.fillRect(x, y, w, h);
    ctx.fillStyle = col; ctx.fillRect(x, y, w * clamp(f, 0, 1), h);
  }
  function txt(s, x, y, size, col, align, stroke) {
    ctx.font = '900 ' + size + 'px "Trebuchet MS", "Segoe UI", sans-serif';
    ctx.textAlign = align || 'center'; ctx.textBaseline = 'middle';
    if (stroke !== false) { ctx.lineWidth = Math.max(3, size / 7); ctx.strokeStyle = '#000'; ctx.lineJoin = 'round'; ctx.strokeText(s, x, y); }
    if (META.set.crt && size >= 14) {
      const o = Math.max(1, CRT.ab * size / 26), a0 = ctx.globalAlpha;
      ctx.globalAlpha = a0 * 0.75;
      ctx.fillStyle = '#ff1e5a'; ctx.fillText(s, x - o, y);
      ctx.fillStyle = '#1ee0ff'; ctx.fillText(s, x + o, y);
      ctx.globalAlpha = a0;
    }
    ctx.fillStyle = col || '#fff'; ctx.fillText(s, x, y);
  }
  function drawHud(d) {
    const P = d.P;
    let nyxGiro = 0;
    for (const b of d.bodies) if (b.team === 1 && b.main) nyxGiro += Math.max(0, b.giro);
    const pf = clamp(P.giro / P.giroMax, 0, 1), nf = clamp(nyxGiro / d.goal, 0, 1);
    txt(t('you'), 318, 22, 14, '#5ee7ff', 'left');
    txt(fmt(Math.max(0, P.giro)), 318, 50, 26, '#fff', 'left');
    bar(318, 70, 250, 12, pf, pf < 0.25 ? '#ff5d5d' : '#5ee7ff');
    txt(t('nyx') + ' · ' + N(d.top), 962, 22, 14, d.top.c, 'right');
    txt(fmt(nyxGiro), 962, 50, 30, '#fff', 'right');
    bar(712, 70, 250, 12, nf, d.top.c);
    // reloj
    const sudden = d.t > CFG.sudden;
    txt(String(Math.floor(d.t)), 640, 34, 30, sudden ? '#ff5d5d' : '#fff');
    if (sudden) txt(t('sudden'), 640, 62, 14, '#ff5d5d');
    else { ctx.fillStyle = '#1d2443'; ctx.fillRect(600, 58, 80, 5); ctx.fillStyle = '#8d95ba'; ctx.fillRect(600, 58, 80 * d.t / CFG.sudden, 5); }
    // racha
    if (d.racha >= 2 && d.t - d.lastHit < CFG.comboWindow) {
      const k = 1 - (d.t - d.lastHit) / (CFG.comboWindow * (d.mods.comboHalf ? 0.5 : 1));
      const s = 18 + Math.min(20, d.racha * 1.5);
      txt(t('streak') + ' ×' + d.racha, 640, 104, s, d.racha >= 10 ? '#ffd166' : '#ff4fa3');
      ctx.fillStyle = '#ff4fa3'; ctx.fillRect(640 - 50 * clamp(k, 0, 1), 104 + s * 0.6, 100 * clamp(k, 0, 1), 4);
    }
  }
  function drawAim(d) {
    const A = d.arena, R = A.R * VIEW.sc, a = UI.angle;
    const x = VIEW.cx + Math.cos(a) * (R - 22), y = VIEW.cy + Math.sin(a) * (R - 22);
    // flecha hacia dentro con la deriva del lanzamiento
    ctx.strokeStyle = 'rgba(94,231,255,.8)'; ctx.lineWidth = 4; ctx.setLineDash([10, 8]);
    ctx.beginPath(); ctx.moveTo(x, y);
    const p = power01();
    const ix = -Math.cos(a) * (240 + 300 * p) - Math.sin(a) * 170, iy = -Math.sin(a) * (240 + 300 * p) + Math.cos(a) * 170;
    const L = 0.28 * VIEW.sc;
    ctx.quadraticCurveTo(x + ix * L, y + iy * L, VIEW.cx + Math.cos(a + 1.1) * R * 0.25, VIEW.cy + Math.sin(a + 1.1) * R * 0.25);
    ctx.stroke(); ctx.setLineDash([]);
    ctx.fillStyle = '#5ee7ff'; ctx.strokeStyle = '#000'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.arc(x, y, d.P.R * VIEW.sc, 0, TAU); ctx.fill(); ctx.stroke();
    // barra de potencia
    const bx = 470, by = 680, bw = 360, bh = 20;
    ctx.fillStyle = '#000'; ctx.fillRect(bx - 4, by - 4, bw + 8, bh + 8);
    ctx.fillStyle = '#1d2443'; ctx.fillRect(bx, by, bw, bh);
    ctx.fillStyle = '#ffd166'; ctx.fillRect(bx + bw * CFG.perfect[0], by, bw * (CFG.perfect[1] - CFG.perfect[0]), bh);
    ctx.fillStyle = '#fff'; ctx.fillRect(bx + bw * p - 3, by - 7, 6, bh + 14);
    ctx.strokeStyle = '#000'; ctx.lineWidth = 2; ctx.strokeRect(bx + bw * p - 3, by - 7, 6, bh + 14);
    const kb = META.set.controls.kb, pad = META.set.controls.pad;
    const hint = UI.pad ? t('aimPad', controlLabel('pad', pad.launch)) : t('aimHint', controlLabel('kb', kb.left), controlLabel('kb', kb.right), controlLabel('kb', kb.launch));
    txt(hint, 640, 650, 13, '#cfd4ee', 'center');
  }
  const power01 = () => 0.5 - 0.5 * Math.cos(UI.pwT * TAU / 1.5);

  function render(dt) {
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, 1280, 720);
    CRT.ab += (1.2 - CRT.ab) * Math.min(1, dt * 6);
    if (!D) { drawIdle(dt); return; }
    ctx.fillStyle = 'rgba(4,2,10,.35)'; ctx.fillRect(300, 0, 680, 720);
    const W = D.wx;
    let ox = 0, oy = 0;
    if (FX.shake > 0.2) { ox = (Math.random() - 0.5) * FX.shake; oy = (Math.random() - 0.5) * FX.shake; }
    ctx.save(); ctx.beginPath(); ctx.rect(300, 0, 680, 720); ctx.clip();
    ctx.translate(ox, oy);
    drawArena(D.arena, W);
    const aiming = UI.phase === 'aim';
    for (const b of D.bodies) if (!b.alive && !(aiming && b.team === 0)) drawTop(D, b);
    for (const b of D.bodies) if (b.alive && !(aiming && b.team === 0)) drawTop(D, b);
    // rayos
    for (let i = FX.bolts.length - 1; i >= 0; i--) {
      const q = FX.bolts[i]; q.life -= dt; if (q.life <= 0) { FX.bolts.splice(i, 1); continue; }
      ctx.strokeStyle = 'rgba(253,224,71,' + (q.life / 0.35) + ')'; ctx.lineWidth = 4; ctx.beginPath();
      let px = q.x + 60, py = 0; ctx.moveTo(px, py);
      for (let k = 1; k <= 8; k++) { px = q.x + (q.x + 60 - q.x) * (1 - k / 8) + (Math.random() - 0.5) * 40; py = q.y * k / 8; ctx.lineTo(px, py); }
      ctx.stroke();
    }
    // partículas
    for (let i = FX.parts.length - 1; i >= 0; i--) {
      const q = FX.parts[i]; q.life -= dt;
      if (q.life <= 0) { FX.parts.splice(i, 1); continue; }
      q.x += q.vx * dt; q.y += q.vy * dt; q.vx *= 0.92; q.vy *= 0.92;
      ctx.globalAlpha = clamp(q.life / q.max, 0, 1); ctx.fillStyle = q.c;
      ctx.fillRect(q.x - q.s / 2, q.y - q.s / 2, q.s, q.s);
    }
    ctx.globalAlpha = 1;
    drawWeatherOver(W, dt);
    ctx.restore();
    // números flotantes (sin sacudida, para leerlos)
    for (let i = FX.floats.length - 1; i >= 0; i--) {
      const f = FX.floats[i]; f.life -= dt;
      if (f.life <= 0) { FX.floats.splice(i, 1); continue; }
      f.y += f.vy * dt; f.vy *= 0.95;
      const age = f.max - f.life, pop = age < 0.1 ? 1 + (0.1 - age) * 5 : 1;
      ctx.globalAlpha = clamp(f.life / 0.35, 0, 1);
      txt(f.txt, clamp(f.x, 330, 950), f.y, Math.round(f.s * pop), f.c);
    }
    ctx.globalAlpha = 1;
    drawHud(D);
    if (UI.phase === 'aim') drawAim(D);
    if (FX.flash > 0.01) { ctx.globalAlpha = FX.flash; ctx.fillStyle = FX.flashC; ctx.fillRect(300, 0, 680, 720); ctx.globalAlpha = 1; }
    if (UI.paused && UI.phase === 'spin') { ctx.fillStyle = 'rgba(0,0,0,.4)'; ctx.fillRect(300, 0, 680, 720); }
    if (FX.glitch > 0) { glitch(Math.min(1, FX.glitch * 3)); FX.glitch -= dt; }
    // muerte súbita: el borde late en rojo
    if (D.t > CFG.sudden && D.phase === 'spin') { ctx.globalAlpha = 0.18 + 0.12 * Math.sin(D.t * 8); ctx.strokeStyle = '#ff1e3c'; ctx.lineWidth = 18; ctx.strokeRect(309, 9, 662, 702); ctx.globalAlpha = 1; }
    FX.shake *= Math.pow(0.0015, dt); FX.flash *= Math.pow(0.002, dt);
  }
  // fondo del título: dos peonzas dando vueltas
  let idleT = 0;
  function drawIdle(dt) {
    idleT += dt;
    if (UI.phase === 'title') drawEyes(dt);
    ctx.strokeStyle = 'rgba(255,255,255,.05)'; ctx.lineWidth = 2;
    for (let i = 1; i < 7; i++) { ctx.beginPath(); ctx.ellipse(640, 470, i * 90, i * 34, 0, 0, TAU); ctx.stroke(); }
    for (const [ph, c1, c3] of IDLE_TOPS) {
      const a = idleT * 0.8 + ph, x = 640 + Math.cos(a) * 300, y = 470 + Math.sin(a) * 110, r = 34 + Math.sin(a) * 8;
      ctx.save(); ctx.translate(x, y); ctx.fillStyle = 'rgba(0,0,0,.4)'; ctx.beginPath(); ctx.ellipse(4, 8, r, r * 0.4, 0, 0, TAU); ctx.fill();
      ctx.scale(1, 0.55); ctx.rotate(idleT * 12 * (ph ? -1 : 1));
      ctx.fillStyle = c1; ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(0, 0, r, 0, TAU); ctx.fill(); ctx.stroke();
      ctx.fillStyle = c3; for (let k = 0; k < 3; k++) { ctx.beginPath(); ctx.moveTo(0, 0); ctx.arc(0, 0, r - 2, k * TAU / 3, k * TAU / 3 + 0.55); ctx.closePath(); ctx.fill(); }
      ctx.restore();
    }
  }

  /* ============================ EVENTOS DEL DUELO ============================ */
  function handleEvents(d) {
    const goal = d.goal;
    for (const e of d.ev) {
      const x = sx(e.x || 0), y = sy(e.y || 0);
      switch (e.t) {
        case 'dmg': {
          const rel = e.dmg / goal;
          const size = 16 + 44 * clamp(Math.sqrt(rel * 5), 0, 1);
          if (e.hit) {
            const col = e.crit ? '#ffd166' : e.racha >= 5 ? '#ff4fa3' : '#ffffff';
            floatTxt(x, y - 16, fmt(e.dmg), col, size);
            if (e.crit) floatTxt(x, y - 16 - size, t('crit') + '!', '#ffd166', 15, -70);
            if (e.tag === 'x5' || e.tag === 'eco' || e.tag === 'mazo') floatTxt(x, y + 16, e.tag === 'x5' ? '×5' : e.tag === 'eco' ? 'ECO' : 'MAZO', '#b388ff', 16, -30);
            part(x, y, 8 + Math.round(e.impact * 8), e.crit ? '#ffd166' : '#fff', 220 + e.impact * 120, 0.4, 3);
            SFX.clash(e.impact, e.racha, e.crit);
            shake(3 + e.impact * 3 + rel * 40);
            CRT.ab = Math.max(CRT.ab, 1.5 + e.impact * 1.5 + rel * 30);
            if (rel > 0.12 || (e.crit && rel > 0.06)) { FX.stop = 0.07; flash(0.18, '#fff'); SFX.big(rel); FX.glitch = Math.max(FX.glitch, 0.12); }
            FX.last = e; punchPower(e);
            if (e.racha === 5 || e.racha === 10 || rel > 0.15) nyxReact('combo');
          } else if (e.out) {
            floatTxt(x, y, fmt(e.dmg), '#ffd166', 54); banner(t('out'), '#ffd166');
            part(x, y, 50, '#ff2e88', 520, 0.8, 4); shake(22); flash(0.35, '#ff2e88'); FX.stop = 0.15; SFX.out(); CRT.ab = 9; FX.glitch = 0.3; nyxReact('out', true);
          } else if (e.wall) {
            floatTxt(x, y, t('wall') + ' ' + fmt(e.dmg), '#b388ff', size); part(x, y, 18, '#b388ff', 300, 0.5, 3); shake(10); SFX.slam();
          } else if (e.grind) {
            floatTxt(x, y, fmt(e.dmg), '#fcd34d', 14, -30); part(x, y, 4, '#fcd34d', 160, 0.25, 2);
          } else if (e.kind === 'espinas') {
            floatTxt(x, y + 10, fmt(e.dmg), '#7ef0a0', 15, -40);
          } else if (e.acid) {
            floatTxt(x, y - 20, fmt(e.dmg), '#a3e635', 15, -40); part(x, y, 5, '#a3e635', 120, 0.4, 2);
          } else if (e.wx) {
            floatTxt(x, y, fmt(e.dmg), '#fde047', 20 + size * 0.4);
          }
          break;
        }
        case 'hurt': {
          const rel = e.dmg / d.P.giroMax;
          if (rel > 0.004) floatTxt(sx(d.P.x), sy(d.P.y) + 24, '-' + fmt(e.dmg), '#ff5d5d', 13 + rel * 120, 40);
          SFX.hurt(Math.min(0.2, rel * 2));
          break;
        }
        case 'miss': floatTxt(x, y, LI ? 'miss' : 'fallo', '#8d95ba', 13, -30); SFX.wall(300); break;
        case 'wall': part(x, y, 3, '#6f7bc4', 120, 0.3, 2); SFX.wall(e.v); break;
        case 'selfout': banner(t('selfout'), '#ff5d5d'); shake(14); SFX.out(); nyxReact('selfout', true); break;
        case 'stop': part(x, y, 40, e.team === 1 ? D.top.c : '#5ee7ff', 380, 0.9, 4); SFX.stop(); break;
        case 'bolt': FX.bolts.push({ x, y, life: 0.35 }); flash(0.45, '#fde047'); shake(12); SFX.bolt(); FX.glitch = Math.max(FX.glitch, 0.15); break;
        case 'hail': part(x, y, 3, '#e2e8f0', 90, 0.3, 2); break;
        case 'coin': floatTxt(x, y - 30, '+1 ◈', '#ffc400', 22, -80); part(x, y, 14, '#67e8f9', 260, 0.6, 3); SFX.coin(); break;
        case 'gust': shake(8); banner(LI ? 'THE WIND TURNS' : 'CAMBIA EL VIENTO', '#22d3ee'); SFX.wall(900); break;
        case 'angry': banner(LI ? 'SHE IS ANGRY' : 'SE HA ENFADADO', '#ff2e88'); nyxSay(NYXL.angry[0]); SFX.angry(); shake(18); flash(0.4, '#ff2e63'); CRT.ab = 12; FX.glitch = 0.6; break;
        case 'bossPhase': { const phase = G.BOSS_PHASES[e.id]; if (phase) { const cue = phase.label[LI], live = $('#phaseAnnounce'); banner(cue, '#ffd166'); if (live) { live.textContent = ''; setTimeout(() => { live.textContent = cue; }, 30); } shake(11); flash(0.22, '#ffd166'); } break; }
        case 'dash': part(x, y, 6, '#5ee7ff', 140, 0.3, 2); break;
        case 'end': break;
      }
    }
    d.ev.length = 0;
  }

  /* ============================ PANELES ============================ */
  const RCOL = { 1: '#9fb0d8', 2: '#5ee7ff', 3: '#ffd166' };
  const SLOT_IC = { punta: '▼', anillo: '◎', peso: '●', nucleo: '✦' };
  function liveStats() {
    if (D && (UI.phase === 'spin' || UI.phase === 'after')) {
      const S = D.S, combo = S.racha * Math.max(0, D.racha - 1) * (D.mods.comboHalf ? 0.5 : 1);
      return { f: S.fuerza, m: (S.multi + D.dMulti + (D.t - D.lastHit <= CFG.comboWindow ? combo : 0)) * S.xmulti };
    }
    const S = G.buildStats(RUN);
    return { f: S.fuerza, m: S.multi * S.xmulti };
  }
  function punchPower(e) {
    const pw = $('#pw'); if (!pw) return;
    $('#pwf').textContent = fmt(e.fuerza);
    $('#pwm').textContent = dec(e.multi, e.multi >= 100 ? 0 : 1);
    $('#eq').textContent = '× ' + dec(e.impact, 2) + (LI ? ' impact' : ' impacto') + ' = ' + fmt(e.dmg);
    pw.classList.remove('pop'); void pw.offsetWidth; pw.classList.add('pop');
  }
  function tipAttr(title, body) { return ' data-tt="' + esc(title) + '" data-td="' + esc(body) + '"'; }
  function renderLeft() {
    const L = $('#left');
    if (!RUN) { L.innerHTML = ''; L.style.visibility = 'hidden'; return; }
    L.style.visibility = 'visible';
    const shop = UI.phase === 'shop';
    const st = liveStats();
    let h = '<div class="row" style="justify-content:space-between;align-items:center"><h3>' + esc(N(G.KIT_BY_ID[RUN.kit])) + (RUN.endless ? ' · ' + t('endlessTag') : '') + '</h3>' +
      '<span class="gold num" style="font-size:20px"' + tipAttr(t('gold'), t('pay.ahorro')) + '>◈ ' + RUN.gold + '</span></div>';
    h += '<div class="pw" id="pw"><div class="lbl"><span>' + t('force') + '</span><span>' + t('multi') + '</span></div>' +
      '<div class="val"><span class="f num" id="pwf">' + fmt(st.f) + '</span><span class="x">×</span><span class="m num" id="pwm">' + dec(st.m, st.m >= 100 ? 0 : 1) + '</span></div><div class="eq num" id="eq"></div></div>';
    h += '<h3>' + t('pieces') + '</h3>';
    for (const slot of G.SLOTS) {
      const def = G.PIECE_BY_ID[RUN.pieces[slot]], lv = RUN.lv[slot];
      const cost = G.upgradeCost(RUN, slot);
      h += '<div class="chip r' + def.rar + '"' + tipAttr(N(def) + ' · ' + G.SLOT_NAME[slot][LI] + ' ' + t('lvl') + ' ' + lv, G.descOf(def, lv, LANG)) + '>' +
        '<span class="ic">' + SLOT_IC[slot] + '</span><span class="tx"><b>' + esc(N(def)) + ' <span class="cnt">' + t('lvl') + ' ' + lv + '</span></b><i>' + esc(G.descOf(def, lv, LANG)) + '</i></span>' +
        (shop && lv < CFG.lvlMax ? '<button class="sm buy" data-up="' + slot + '"' + (RUN.gold < cost ? ' disabled' : '') + '>+' + cost + '◈</button>' : '') + '</div>';
    }
    h += '<h3>' + t('stickers') + ' ' + RUN.stickers.length + '/' + RUN.slots + '</h3>';
    RUN.stickers.forEach((it, i) => {
      const def = G.STICKER_BY_ID[it.id];
      const cnt = def.cnt ? ' <span class="cnt">' + esc(def.cnt(it, RUN)) + '</span>' : '';
      h += '<div class="chip stk r' + def.rar + '"' + tipAttr(N(def), def.d[LI]) + '><span class="ic" style="width:20px;height:20px;font-size:10px">★</span><span class="tx"><b style="font-size:13px">' + esc(N(def)) + cnt + '</b></span>' +
        (shop ? '<button class="sm alt" data-sell="' + i + '">' + t('sell') + ' ' + G.sellValue(RUN, i) + '◈</button>' : '') + '</div>';
    });
    for (let i = RUN.stickers.length; i < RUN.slots; i++) h += '<div class="chip empty stk">' + t('empty') + '</div>';
    if (RUN.boons.length) {
      h += '<div class="boons"><b>' + t('boons') + ':</b> ' + RUN.boons.map((id) => {
        const b = G.BOON_BY_ID[id]; return '<span' + tipAttr(N(b), b.d[LI]) + '>' + esc(N(b)) + '</span>';
      }).join(' · ') + '</div>';
    }
    L.innerHTML = h;
  }
  function renderRight() {
    const R = $('#right');
    if (!RUN) { R.innerHTML = ''; R.style.visibility = 'hidden'; return; }
    R.style.visibility = 'visible';
    const info = RUN.over && D ? D.info : RUN.next;
    const top = G.BOSS_BY_ID[info.top] || G.NYXTOP_BY_ID[info.top];
    const ar = G.ARENA_BY_ID[info.arena], wx = G.WEATHER_BY_ID[info.wx];
    const tier = G.nyxTier(RUN.heat);
    let h = '<div class="nyx"><canvas id="nyxSide" class="nyxcv" aria-hidden="true"></canvas><div class="nyxcol"><div class="bub" id="bub">' + esc(UI.say) + '</div>' +
      '<div class="nyxname">NYX <span>· ' + t('nyxTitle') + '</span></div></div></div>';
    const tag = info.final ? t('final') : info.boss ? t('boss') : '';
    h += '<div class="stageline">' + t('district') + ' ' + info.barrio + ' · ' + t('duel') + ' ' + (info.idx + 1) + '/3' + (tag ? ' · <span style="color:#ff4fa3">' + tag + '</span>' : '') + '</div>';
    h += '<div class="dots">';
    const tot = RUN.endless ? Math.max(G.TOTAL, (Math.floor(RUN.stage / 3) + 1) * 3) : G.TOTAL;
    for (let i = Math.max(0, tot - 21); i < tot; i++) h += '<i class="' + (i < RUN.stage ? 'd ' : i === RUN.stage ? 'c ' : '') + (i % 3 === 2 ? 'b' : '') + '"></i>';
    h += '</div>';
    h += '<h3>' + (UI.phase === 'spin' || UI.phase === 'aim' ? t('now') : t('next')) + '</h3>';
    h += '<div class="box" style="border-color:' + top.c + '"><b style="color:' + top.c + '">' + t('top') + ': ' + esc(N(top)) + '</b><p>' + esc(top.d[LI]) + '</p></div>';
    h += '<div class="box"><b>' + t('arena') + ': ' + esc(N(ar)) + '</b><p>' + esc(ar.d[LI]) + '</p></div>';
    h += '<div class="box"><b style="color:' + wx.c + '">' + t('weather') + ': ' + esc(N(wx)) + '</b><p>' + esc(wx.d[LI]) + '</p></div>';
    if (info.counter) {
      const c = G.NYX_BY_HABIT[info.counter];
      h += '<div class="box counter"><b>⚠ ' + t('counter') + ': ' + esc(N(c)) + '</b><p>' + esc(t('readsYou', Math.round(info.share * 100), c.label[LI])) + ' ' + esc(c.d[LI]) + '</p></div>';
    }
    h += '<div class="box"><b>' + t('goal') + ': <span class="num">' + fmt(info.goal) + '</span></b></div>';
    if (RUN.contract && RUN.contract.stage === RUN.stage) {
      const offer = G.CONTRACTS.find((x) => x.id === RUN.contract.id);
      if (offer) h += '<div class="box contract-live"><b>◈ ' + t('contractActive') + '</b><p>' + esc(offer.title[LI]) + ' · ' + esc(offer.desc[LI]) + '</p><strong>+' + RUN.contract.reward + ' ◈</strong></div>';
    }
    h += '<h3>' + t('heat') + '</h3><div class="heat"><i style="width:' + RUN.heat + '%;background:' + tier.c + '"></i></div>' +
      '<div style="font-size:12px;color:' + tier.c + '">' + esc(tier.name[LI]) + ' · ' + Math.round(RUN.heat) + '/100</div>';
    R.innerHTML = h;
    mountNyx('nyxSide', 'set', 112);
  }
  function renderPanels() {
    renderLeft(); renderRight();
    $('#bar').style.visibility = RUN && (UI.phase === 'aim' || UI.phase === 'spin' || UI.phase === 'after') ? 'visible' : 'hidden';
  }

  /* ============================ OVERLAYS ============================ */
  function ov(html, cls) {
    OV.innerHTML = '<div class="veil ' + (cls || '') + '">' + html + '</div>';
    focusFirst();
  }
  function closeOv() { OV.innerHTML = ''; }
  function on(sel, fn) { for (const el of $$(sel, OV)) el.addEventListener('click', (ev) => { SFX.click(); fn(el, ev); }); }
  function focusFirst() {
    if (!UI.pad) return;
    const b = $('.go', OV) || $('button:not(:disabled)', OV);
    if (b) setFocus(b);
  }

  function showTitle() {
    UI.phase = 'title'; D = null; RUN = null; renderPanels(); musMood('menu');
    const savedCandidate = sget(RKEY);
    const saved = G.isResumableSave(savedCandidate) ? savedCandidate : null;
    const dI = G.dailyInfo();
    let h = '<h1><small>' + t('tag') + '</small>ÚLTIMO<br>GIRO</h1><div class="whisper">' + t('whisper') + '</div><div class="herotop" style="width:586px"><span class="tag">v' + CFG.version + '</span><span class="herohead">▚ ' + t('challenge') + '</span><span class="tag alt">' + esc(G.nyxTier(META.heat).name[LI]).toUpperCase() + '</span></div><div class="menu">';
    if (saved && saved.run && !saved.run.over) h += '<button class="go" id="mCont" style="grid-column:1/4">' + t('cont') + ' · ' + t('district') + ' ' + (Math.floor(saved.run.stage / 3) + 1) + '</button>';
    h += '<button class="' + (saved ? '' : 'go') + '" id="mNew">' + t('newRun') + '</button>' +
      '<button id="mDaily">' + t('daily') + '</button><button id="mSeed">' + t('seed') + '</button>' +
      '<button class="alt" id="mAch">' + t('achv') + ' ' + Object.keys(META.achv).length + '/' + G.ACHIEVEMENTS.length + '</button>' +
      '<button class="alt" id="mHelp">' + t('help') + '</button><button class="alt" id="mSet">' + t('settings') + '</button>';
    if (META.ascension.available || META.ascension.level > 0 || META.ascension.pending) h += '<button class="alt" id="mAsc" style="grid-column:1/4">' + (META.ascension.pending ? t('ascensionRetry', META.ascension.pending.level) : t('ascendLevel', META.ascension.level + 1)) + '</button>';
    h += '<button class="alt" id="mWho" style="grid-column:' + (PF.quit ? '1/2' : '2/3') + '">' + t('whoBtn') + '</button>';
    if (PF.quit) h += '<button class="alt" id="mQuit" style="grid-column:3/4">' + t('quit') + '</button>';
    h += '</div><div class="hist">' + t('record', Math.min(7, Math.floor(META.bestStage / 3) + 1), META.runs, META.wins) +
      '<br><span style="color:' + G.nyxTier(META.heat).c + '">' + t('heat') + ': ' + G.nyxTier(META.heat).name[LI] + '</span></div>' +
      '<div class="foot">v' + CFG.version + ' · ' + (LI ? 'Original game. No network, no accounts.' : 'Juego original. Sin red, sin cuentas.') + '</div>';
    ov(h);
    on('#mCont', () => continueRun(saved));
    on('#mNew', () => showKits({}));
    on('#mDaily', () => {
      const done = META.daily[dI.day];
      if (done !== undefined) { toast(t('dailyDone', Math.floor(done / 3) + 1)); return; }
      startRun(dI.kit, { seed: dI.seed, daily: dI.day });
    });
    on('#mSeed', () => showSeed());
    on('#mAch', () => showAch(showTitle));
    on('#mHelp', () => showHelp(showTitle));
    on('#mSet', () => showSettings(showTitle));
    on('#mAsc', () => { if (META.ascension.pending) retryAscension(); else showAscend(showTitle, META.ascension.last); });
    on('#mWho', () => showNyxWho(showTitle));
    on('#mQuit', () => PF.quit());
  }
  function showSeed() {
    ov('<h2>' + t('seed') + '</h2><div class="sub">' + t('seedQ') + '</div><input class="seed num" id="seedIn" inputmode="numeric" maxlength="10" value="' + (Math.random() * 1e6 | 0) + '">' +
      '<div class="row"><button class="alt" id="sBack">' + t('back') + '</button><button class="go" id="sGo">' + t('play') + '</button></div>');
    const inp = $('#seedIn'); inp.focus(); inp.select();
    on('#sBack', showTitle);
    on('#sGo', () => { const v = parseInt(inp.value.replace(/\D/g, ''), 10); if (!(v >= 0)) { SFX.bad(); return; } showKits({ seed: v }); });
  }
  function showKits(opts) {
    let h = '<h2>' + t('choose') + '</h2><div class="row">';
    for (const k of G.KITS) {
      const open = G.kitOpen(k, META);
      h += '<div class="card kit' + (open ? '' : ' lock') + '" data-kit="' + k.id + '" tabindex="-1"><span class="ty">' + (open ? (META.kitsWon[k.id] ? '★ ' + t('kitWin') : '') : t('locked')) + '</span><b>' + esc(N(k)) + '</b><p>' + esc(k.d[LI]) + '</p>' +
        '<div class="ps">' + G.SLOTS.map((s) => esc(N(G.PIECE_BY_ID[k.pieces[s]]))).join(' · ') + '</div>' +
        (open ? '<button class="go" data-pick="' + k.id + '" style="font-size:16px;padding:6px">' + t('play') + '</button>' : '<div class="ps" style="color:#ffd166">' + t('unlock', k.req.t[LI]) + '</div>') + '</div>';
    }
    h += '</div><button class="alt" id="kBack">' + t('back') + '</button>';
    ov(h);
    on('[data-pick]', (el) => startRun(el.dataset.pick, opts));
    on('#kBack', showTitle);
  }
  function startRun(kit, opts) {
    auInit();
    RUN = G.createRun({ kit, seed: opts.seed, heat: opts.heat === undefined ? META.heat : opts.heat, mode: opts.mode, ascension: opts.ascension });
    RUN.daily = opts.daily || null;
    if (RUN.mode !== 'ascension') META.runs++;
    saveMeta();
    UI.mood = 'smug';
    if (!META.tut.help) { META.tut.help = 1; saveMeta(); showHelp(() => showPre()); renderPanels(); return; }
    showPre();
  }
  function continueRun(saved) {
    auInit();
    RUN = saved.run; G.rngRestore(saved.rng);
    if (RUN.loot) showLoot(); else if (saved.phase === 'shop') showShop(); else showPre();
  }
  function showPre() {
    UI.phase = 'pre'; D = null; closeOv();
    const info = RUN.next;
    musMood(info.boss ? 'boss' : 'shop');
    const ascTooltip = RUN.mode === 'ascension' ? ascensionRuleText(RUN.ascension.rules) : '';
    const c = info.counter ? G.NYX_BY_HABIT[info.counter] : null;
    const wl = info.wx !== 'despejado' || Math.random() < 0.25 ? nyxWxLine(info.wx) : null;
    if (c) nyxSay(NYXL.counter[c.habit]);
    else if (info.final) nyxSay(nyxPick('final'));
    else if (info.stage === 0) nyxSay(nyxPick('hello'));
    else if (wl && Math.random() < (info.boss ? 0.5 : 0.7)) nyxSay(wl);
    else nyxSay(nyxPick(info.boss ? 'boss' : 'taunt'));
    nyxLastSay = performance.now();
    renderPanels();
    saveRun('pre');
    const top = G.BOSS_BY_ID[info.top] || G.NYXTOP_BY_ID[info.top];
    const tag = info.final ? t('final') : info.boss ? t('boss') : t('duel') + ' ' + (info.idx + 1) + '/3';
    if (RUN.contract && RUN.contract.stage !== RUN.stage) RUN.contract = null;
    const offers = G.contractOffers(RUN);
    const contractBoard = '<div class="contract-board"><div class="contract-heading"><b>' + t('contractTitle') + '</b><small>' + t('contractHint') + '</small></div><div class="contract-grid">' +
      offers.map((o) => '<button type="button" class="contract-option' + (RUN.contract && RUN.contract.id === o.id ? ' picked' : '') + '" data-contract="' + o.id + '" data-reward="' + o.reward + '"><b>' + esc(o.title[LI]) + '</b><small>' + esc(o.desc[LI]) + '</small><em>+' + o.reward + ' ◈</em></button>').join('') +
      '</div><button type="button" class="contract-skip' + (!RUN.contract ? ' picked' : '') + '" data-contract="none">' + t('contractSkip') + '</button></div>';
    ov('<div class="hero' + (info.boss ? ' punish' : '') + '"><div class="heroglow"></div>' +
      '<div class="herotop"><span class="tag"' + (ascTooltip ? ' data-tt="' + esc(t('ascensionStack')) + '" data-td="' + esc(ascTooltip) + '"' : '') + '>' + (RUN.mode === 'ascension' ? t('ascendLevel', RUN.ascension.level) + ' · ' : '') + t('district').toUpperCase() + ' ' + info.barrio + '</span><span class="herohead">▚ ' + t('challenge') + '</span><span class="tag alt">' + esc(c ? t('prepared') : tag) + '</span></div>' +
      '<div class="herobody"><canvas id="nyxHero" class="nyxcv" aria-hidden="true"></canvas><div class="heropanel">' +
      '<div class="bub big">' + esc(UI.say) + '</div>' +
      '<div class="nyxname big">NYX <span>· ' + t('nyxTitle') + '</span></div>' +
      '<div class="rule" style="border-color:' + top.c + '"><b style="color:' + top.c + '">' + esc(N(top)) + '</b> · ' + esc(N(G.ARENA_BY_ID[info.arena])) + ' · ' + esc(N(G.WEATHER_BY_ID[info.wx])) + '<br>' + esc(top.d[LI]) + '</div>' +
      (c ? '<div class="rule"><b>⚠ ' + esc(N(c)) + '</b><br>' + esc(c.d[LI]) + '</div>' : '') +
      '<div class="goalchip"><span>' + t('herGoal') + '</span><b class="num">' + fmt(info.goal) + '</b></div>' +
      '<button class="go" id="pGo">' + t('toArena') + '</button>' +
      '<div class="meta2">' + t('loreGo') + ' <button class="who" id="bWho">' + t('who') + '</button></div>' +
      '</div></div>' + contractBoard + '</div>', 'mid clear');
    mountNyx('nyxHero', 'hero', 300);
    on('[data-contract]', (el) => {
      if (el.dataset.contract === 'none') RUN.contract = null;
      else RUN.contract = { id: el.dataset.contract, reward: +el.dataset.reward, stage: RUN.stage };
      saveRun('pre');
      $$('.contract-option, .contract-skip', OV).forEach((b) => b.classList.toggle('picked', b === el));
      renderPanels();
    });
    on('#pGo', startAim);
    on('#bWho', () => showNyxWho(showPreAgain));
  }
  function startAim() {
    closeOv();
    D = G.startDuel(RUN);
    setView(D.arena); initWeather(D.wx);
    FX.parts.length = 0; FX.floats.length = 0; FX.trails.clear(); FX.bolts.length = 0;
    UI.phase = 'aim'; UI.aimT = 0; UI.pwT = 0; UI.paused = false;
    musMood(D.info.boss ? 'boss' : 'duel');
    renderPanels();
  }
  function doLaunch() {
    if (UI.phase !== 'aim' || UI.aimT < 0.25) return;
    const p = power01();
    G.launch(D, UI.angle, p);
    UI.phase = 'spin';
    SFX.launch(D.perfect);
    if (D.perfect) { banner(t('perfect'), '#ffd166'); META.perfects++; }
    handleEvents(D);
    renderPanels();
  }
  function recordAscensionRun(run) {
    const level = run.ascension.level, table = META.ascension.records;
    const rec = table[level] || (table[level] = { attempts: 0, wins: 0, bestStage: 0, bestHit: 0, seed: null, kit: null });
    rec.attempts++; rec.bestStage = Math.max(rec.bestStage, run.stage); rec.bestHit = Math.max(rec.bestHit, Math.round(run.bestHit));
    rec.seed = run.seed === null || run.seed === undefined ? run.contractSeed : run.seed; rec.kit = run.kit;
    if (run.won) {
      rec.wins++; META.ascension.level = level; META.ascension.rules = Object.assign({}, run.ascension.rules);
      META.ascension.pending = null; META.ascension.available = true; META.ascension.heat = run.heat; META.ascension.last = { kit: run.kit, seed: rec.seed, heat: run.heat };
    }
  }
  function endDuel() {
    UI.phase = 'after'; UI.afterT = 1.3;
    const d = D;
    const nyxPct = d.bodies.filter((b) => b.team === 1 && b.main).reduce((a, b) => a + Math.max(0, b.giro), 0) / d.goal;
    const res = G.finishDuel(RUN, d);
    res.nyxPct = nyxPct;
    const contractResult = G.resolveContract(RUN, d, res.win);
    if (contractResult) {
      res.contract = contractResult;
      if (contractResult.success) { res.gold += contractResult.reward; res.pay.push(['contract', contractResult.reward]); SFX.coin(); }
    }
    UI.res = res;
    // meta
    META.bestHit = Math.max(META.bestHit, d.bestHit);
    if (RUN.mode !== 'ascension') META.bestStage = Math.max(META.bestStage, RUN.stage);
    if (RUN.mode !== 'ascension') META.heat = RUN.heat;
    if (res.win) {
      if (d.info.boss) META.bosses++;
      if (res.counter) META.counterWins++;
      banner(t('stopped'), '#7ef0a0'); SFX.win(); nyxSay(nyxPick('win'));
      if (d.info.final) nyxSay(NYXL.beaten[0]);
    } else {
      banner(t('spun'), '#ff5d5d'); SFX.lose(); nyxSay(nyxPick('punish'));
    }
    if (RUN.over) {
      if (RUN.mode === 'ascension') {
        if (!RUN.endless) recordAscensionRun(RUN);
        clearRun();
      } else {
        if (RUN.won) {
          META.wins++; META.kitsWon[RUN.kit] = 1;
          if (RUN.stage >= G.TOTAL) { META.ascension.available = true; META.ascension.last = { kit: RUN.kit, seed: RUN.seed === null ? RUN.contractSeed : RUN.seed, heat: RUN.heat }; }
        }
        if (RUN.daily) META.daily[RUN.daily] = RUN.stage;
        META.history.unshift({ d: new Date().toISOString().slice(0, 10), kit: RUN.kit, stage: RUN.stage, won: RUN.won, seed: RUN.seed, daily: RUN.daily, hit: Math.round(RUN.bestHit) });
        META.history.length = Math.min(META.history.length, 30);
        if (!RUN.won) clearRun();
      }
    }
    syncAch();
    saveMeta();
    renderPanels();
  }
  function syncAch() {
    const ids = new Set(RUN ? RUN.achv : []);
    if (META.perfects >= 10) ids.add('ACH_PERFECT_10');
    if (META.counterWins >= 5) ids.add('ACH_COUNTER_5');
    if (G.KITS.every((k) => META.kitsWon[k.id])) ids.add('ACH_ALL_KITS');
    for (const id of ids) {
      if (META.achv[id]) continue;
      META.achv[id] = Date.now();
      const a = G.ACH_BY_ID[id];
      toast('🏆 ' + t('newAch') + ': ' + N(a), a.d[LI]); SFX.ach();
      try { PF.unlock(id); } catch (e) { /* sin plataforma */ }
    }
  }
  function srcLine(d) {
    const tot = Math.max(1, d.dealt);
    return Object.keys(d.src).filter((k) => d.src[k] / tot >= 0.03).sort((a, b) => d.src[b] - d.src[a])
      .map((k) => t('src.' + k) + ' ' + Math.round(100 * d.src[k] / tot) + ' %').join(' · ');
  }
  function hitBreakdownHTML(d) {
    const h = d && d.bestClashDetail;
    if (!h) return '';
    const factors = [
      [t('hitForce'), h.fuerza], [t('hitMulti'), h.multi], [t('hitImpact'), h.impact],
      [t('hitContact'), h.contact], [t('hitBody'), h.body], [t('hitWeather'), h.weather],
    ];
    return '<details class="hit-breakdown"><summary>' + t('hitBreakdown') + ' · ' + fmt(h.dmg) + '</summary><div class="hit-factors">' +
      factors.map(([label, value]) => '<span><i>' + label + '</i><b class="num">' + dec(value, 2) + '</b></span>').join('') +
      '</div><div class="hit-equation num">≈ ' + factors.map(([, value]) => dec(value, 2)).join(' × ') + ' = ' + dec(h.dmg, 1) + '</div></details>';
  }
  function contextualTip(d, res) {
    if (!d || !res || res.win) return '';
    let id, message;
    if (d.info && d.info.counter && G.NYX_BY_HABIT[d.info.counter]) {
      id = 'counter'; message = t('hintCounter', G.NYX_BY_HABIT[d.info.counter].label[LI]);
    } else if (res.cause === 'tiempo' || d.t >= CFG.sudden) {
      id = 'time'; message = t('hintTime');
    } else {
      id = 'damage'; message = t('hintDamage');
    }
    const flag = 'hint_' + id;
    if (META.tut[flag]) return '';
    META.tut[flag] = 1; saveMeta();
    return '<div class="learning-tip"><b>◈ ' + t('hintTitle') + '</b><span>' + esc(message) + '</span></div>';
  }
  function showResult() {
    const res = UI.res, d = D;
    if (!res.win || (RUN.over && RUN.won)) { showEnd(); return; }
    musMood('shop');
    let pay = '<div class="pay">';
    for (const [k, v] of res.pay) pay += '<div><span>' + esc(t('pay.' + k)) + '</span><span class="gold num">+' + v + ' ◈</span></div>';
    pay += '<div class="tot"><span>' + t('total') + '</span><span class="gold num">+' + res.gold + ' ◈</span></div></div>';
    const heat = res.heat ? '<div class="sub" style="color:#ff4fa3">' + t('heatUp', res.heat) + '</div>' : '';
    const contractNote = res.contract ? '<div class="contract-note ' + (res.contract.success ? 'cleared' : 'missed') + '">◈ ' + (res.contract.success ? t('contractPaid', res.contract.reward) : t('contractMissed')) + '</div>' : '';
    ov('<h2 class="win">' + t('stopped') + '</h2><div class="sub num">' + dec(res.time, 1) + ' s · ' + t('bestHit') + ' ' + fmt(d.bestHit) + ' · ' + t('bestStreak') + ' ×' + d.bestRacha + '</div>' +
      pay + contractNote + '<div class="srcs">' + t('srcs') + ':<br>' + esc(srcLine(d)) + '</div>' + hitBreakdownHTML(d) + heat +
      '<button class="go" id="rGo">' + t('go') + '</button>', 'mid');
    on('#rGo', () => { if (RUN.loot) showLoot(); else showShop(); });
  }
  function showLoot() {
    UI.phase = 'loot'; D = null; renderPanels(); saveRun('shop');
    let h = '<h2 style="color:#ffd166">' + t('loot') + '</h2><div class="sub">' + t('lootSub') + '</div><div class="row">';
    RUN.loot.forEach((id, i) => {
      const b = G.BOON_BY_ID[id];
      h += '<div class="card r3"><span class="ty">' + t('boons') + '</span><b>' + esc(N(b)) + '</b><p>' + esc(b.d[LI]) + '</p><button class="go" data-l="' + i + '" style="font-size:16px;padding:6px">' + (LI ? 'Take' : 'Coger') + '</button></div>';
    });
    ov(h + '</div>', 'mid');
    on('[data-l]', (el) => { G.takeLoot(RUN, +el.dataset.l); SFX.coin(); showShop(); });
  }
  function shopPreviewHTML(kind, index) {
    const q = G.shopPreview(RUN, kind, index);
    if (!q) return '';
    if (!q.changed) return '<div class="offer-preview special">' + t('previewSpecial') + '</div>';
    const pct = (before, after) => before ? (after / before - 1) * 100 : 0;
    const signed = (value) => (value >= 0 ? '+' : '−') + Math.round(Math.abs(value)) + '%';
    const powerDelta = pct(q.before.power, q.after.power), spinDelta = pct(q.before.spin, q.after.spin);
    let detail = '<span>' + t('previewLabel') + '</span><b>' + dec(q.before.force, 1) + ' × ' + dec(q.before.multi, 2) + ' → ' + dec(q.after.force, 1) + ' × ' + dec(q.after.multi, 2) + '</b>';
    detail += '<i class="' + (powerDelta >= 0 ? 'up' : 'down') + '">' + t('previewPower') + ' ' + signed(powerDelta) + '</i>';
    if (Math.abs(q.before.spin - q.after.spin) > 0.001) detail += '<i class="' + (spinDelta >= 0 ? 'up' : 'down') + '">' + t('previewSpin') + ' ' + signed(spinDelta) + ' · ' + fmt(q.before.spin) + ' → ' + fmt(q.after.spin) + '</i>';
    return '<div class="offer-preview">' + detail + '</div>';
  }

  function ledgerHTML(run) {
    const ledger = run.ledger || { in: run.gold, out: 0, entries: run.gold ? [[run.stage, 'opening', run.gold, run.gold]] : [] };
    const rows = ledger.entries.slice(-8).reverse().map((e) => {
      const amount = e[2], stage = Math.floor(e[0] / CFG.duelsPer) + 1, duel = e[0] % CFG.duelsPer + 1;
      return '<div class="ledger-entry ' + (amount >= 0 ? 'in' : 'out') + '"><span>' + esc(t('ledger.kind.' + e[1])) + ' <small>· ' + t('district') + ' ' + stage + ', ' + t('duel') + ' ' + duel + '</small></span><b>' + (amount > 0 ? '+' : '−') + fmt(Math.abs(amount)) + ' ◈</b></div>';
    }).join('');
    return '<details class="ledger-panel"><summary><span>' + t('ledger.title') + '</span><small>' + t('ledger.in') + ' +' + fmt(ledger.in) + ' · ' + t('ledger.out') + ' −' + fmt(ledger.out) + ' · ◈ ' + fmt(run.gold) + '</small></summary>' +
      '<div class="ledger-list"><small>' + t('ledger.recent') + '</small>' + rows + '</div></details>';
  }
  function showShop() {
    if (UI.phase !== 'shop') { UI.phase = 'shop'; nyxSay(nyxPick('shop')); }
    D = null; musMood('shop');
    renderPanels(); saveRun('shop');
    const S = RUN.shop;
    let h = '<div class="shophead"><h2>' + t('shop') + '</h2><span class="gold num">◈ ' + RUN.gold + '</span></div><div class="row">';
    S.stickers.forEach((o, i) => {
      const def = G.STICKER_BY_ID[o.id];
      const full = RUN.stickers.length >= RUN.slots;
      h += '<div class="card r' + def.rar + (o.sold ? ' sold' : '') + '"><span class="ty">' + t('stickers') + '</span><b>' + esc(N(def)) + '</b><p>' + esc(def.d[LI]) + '</p>' + shopPreviewHTML('sticker', i) +
        '<button class="buy" data-bs="' + i + '"' + (o.sold || RUN.gold < o.price || full ? ' disabled' : '') + '>' + (full && !o.sold ? t('full') : t('buy') + ' ' + o.price + ' ◈') + '</button></div>';
    });
    h += '</div><div class="row">';
    S.pieces.forEach((o, i) => {
      const def = G.PIECE_BY_ID[o.id], cur = G.PIECE_BY_ID[RUN.pieces[o.slot]];
      h += '<div class="card r' + def.rar + (o.sold ? ' sold' : '') + '"><span class="ty">' + esc(G.SLOT_NAME[o.slot][LI]) + '</span><b>' + esc(N(def)) + '</b><p>' + esc(G.descOf(def, RUN.lv[o.slot], LANG)) + '</p>' + shopPreviewHTML('piece', i) +
        '<span class="was">' + esc(t('replaces', N(cur))) + ' (' + t('lvl') + ' ' + RUN.lv[o.slot] + ')</span>' +
        '<button class="buy" data-bp="' + i + '"' + (o.sold || RUN.gold < o.price ? ' disabled' : '') + '>' + t('buy') + ' ' + o.price + ' ◈</button></div>';
    });
    h += '<div class="col" style="justify-content:center;width:196px">' +
      '<button class="alt" id="shR"' + (RUN.gold < G.rerollCost(RUN) ? ' disabled' : '') + '>' + t('reroll', G.rerollCost(RUN)) + '</button>' +
      (RUN.slots < CFG.slotMax ? '<button class="alt" id="shS"' + (RUN.gold < CFG.slotPrice ? ' disabled' : '') + '>' + t('slot', CFG.slotPrice) + '</button>' : '') +
      '</div></div>' + ledgerHTML(RUN) + '<button class="go" id="shGo">' + t('nextDuel') + '</button>';
    ov(h, 'mid');
    on('[data-bs]', (el) => { if (G.buySticker(RUN, +el.dataset.bs)) SFX.coin(); else SFX.bad(); showShop(); });
    on('[data-bp]', (el) => { if (G.buyPiece(RUN, +el.dataset.bp)) SFX.coin(); else SFX.bad(); showShop(); });
    on('#shR', () => { if (G.reroll(RUN)) SFX.coin(); showShop(); });
    on('#shS', () => { if (G.buySlot(RUN)) SFX.coin(); showShop(); });
    on('#shGo', showPre);
  }
  function ascensionRuleText(rules) {
    return ASCENSION_MODS.filter((id) => rules[id] > 0).map((id) => t('ascension' + ({ goal: 'Goal', force: 'Force', spin: 'Spin', toll: 'Toll' }[id])) + ' ×' + rules[id]).join(' · ');
  }
  function ascensionRulesHTML(rules) {
    const active = ASCENSION_MODS.filter((id) => rules[id] > 0);
    if (!active.length) return '<span class="meta2">' + t('ascensionEmpty') + '</span>';
    return active.map((id) => '<span class="tag alt">' + t('ascension' + ({ goal: 'Goal', force: 'Force', spin: 'Spin', toll: 'Toll' }[id])) + ' ×' + rules[id] + '</span>').join(' ');
  }
  function retryAscension() {
    const p = META.ascension.pending;
    if (!p) return;
    startRun(p.kit, { seed: p.seed, mode: 'ascension', ascension: { level: p.level, rules: p.rules }, heat: p.heat });
  }
  function showAscend(back, source) {
    UI.modal = 'ascend'; UI.modalBack = back;
    const a = META.ascension, level = a.level + 1, pending = a.pending;
    const kit = pending ? pending.kit : source && source.kit || a.last && a.last.kit || G.KITS[0].id;
    let rawSeed;
    if (pending) rawSeed = pending.seed;
    else if (source) rawSeed = source.seed === null || source.seed === undefined ? source.contractSeed : source.seed;
    else rawSeed = a.last ? a.last.seed : G.dailyInfo().seed;
    const seed = Number.isInteger(rawSeed) && rawSeed >= 0 && rawSeed <= 0xFFFFFFFF ? rawSeed : G.dailyInfo().seed;
    const heat = pending ? pending.heat : a.level > 0 ? (a.last ? a.last.heat : a.heat) : source && Number.isFinite(source.heat) ? source.heat : a.last ? a.last.heat : a.heat;
    let picked = pending ? pending.mod : null;
    const mods = ['goal', 'force', 'spin', 'toll'];
    const choices = mods.map((id) => '<button class="alt asc-option' + (picked === id ? ' selected' : '') + '" data-ascmod="' + id + '"' + (pending ? ' disabled' : '') + '><b>' + t('ascension' + ({ goal: 'Goal', force: 'Force', spin: 'Spin', toll: 'Toll' }[id])) + '</b><small>' + t('ascension' + ({ goal: 'GoalD', force: 'ForceD', spin: 'SpinD', toll: 'TollD' }[id])) + '</small></button>').join('');
    const history = Object.keys(a.records).map(Number).sort((x, y) => y - x).slice(0, 5);
    const rows = history.map((n) => { const r = a.records[n]; return '<tr><td>' + n + '</td><td>' + r.wins + ' / ' + r.attempts + '</td><td>' + (r.bestStage ? r.bestStage + ' / ' + G.TOTAL : '—') + '</td><td>' + (r.seed === null ? '—' : r.seed) + '</td></tr>'; }).join('');
    const label = pending ? t('ascensionRetry', level) : t('ascensionStart', level);
    ov('<h2>' + t('ascensionTitle') + '</h2><div class="sub">' + t('ascensionLead') + '</div>' +
      '<div class="asc-meta"><span class="tag alt">' + t('ascendLevel', level) + '</span><span>' + esc(N(G.KIT_BY_ID[kit])) + '</span></div>' +
      '<div class="asc-meta"><label for="asSeed">' + t('ascensionSeed') + '</label><input id="asSeed" class="seed num" type="number" min="0" max="4294967295" value="' + seed + '"' + (pending ? ' disabled' : '') + '></div>' +
      '<div class="asc-grid">' + choices + '</div><div class="asc-stack"><b>' + t('ascensionStack') + '</b><div id="asStack">' + ascensionRulesHTML(pending ? pending.rules : a.rules) + '</div></div>' +
      (pending ? '<div class="meta2">' + t('ascensionLocked') + '</div>' : '') +
      '<div class="asc-records"><b>' + t('ascensionRecords') + '</b><table><thead><tr><th>' + t('ascensionLevel') + '</th><th>' + t('ascensionWins') + ' / ' + t('ascensionAttempts') + '</th><th>' + t('district') + '</th><th>' + t('ascensionSeedCol') + '</th></tr></thead><tbody>' + (rows || '<tr><td colspan="4">' + t('ascensionEmpty') + '</td></tr>') + '</tbody></table></div>' +
      '<div id="asMsg" class="meta2" role="status" aria-live="polite"></div><div class="row"><button class="alt" id="asBack">' + t('back') + '</button><button class="go" id="asStart"' + (!pending ? ' disabled' : '') + '>' + label + '</button></div>');
    for (const el of $$('[data-ascmod]', OV)) el.addEventListener('click', () => {
      picked = el.dataset.ascmod;
      for (const x of $$('[data-ascmod]', OV)) x.classList.toggle('selected', x === el);
      const nextRules = Object.assign({}, a.rules); nextRules[picked]++;
      $('#asStack').innerHTML = ascensionRulesHTML(nextRules); $('#asStart').disabled = false;
    });
    on('#asBack', () => { UI.modal = null; back(); });
    on('#asStart', () => {
      if (pending) { retryAscension(); return; }
      if (!picked) { $('#asMsg').textContent = t('ascensionChoose'); return; }
      const value = Number($('#asSeed').value);
      if (!Number.isInteger(value) || value < 0 || value > 0xFFFFFFFF) { $('#asMsg').textContent = t('ascensionRange'); return; }
      const rules = Object.assign({}, a.rules); rules[picked]++;
      a.pending = { level, mod: picked, rules, kit, seed: value >>> 0, heat };
      saveMeta(); retryAscension();
    });
  }
  function showEnd() {
    UI.phase = 'end'; musMood('end');
    const d = D, res = UI.res, info = d.info;
    const won = RUN.won;
    const hint = contextualTip(d, res);
    const contractNote = res.contract ? '<div class="contract-note ' + (res.contract.success ? 'cleared' : 'missed') + '">◈ ' + (res.contract.success ? t('contractPaid', res.contract.reward) : t('contractMissed')) + '</div>' : '';
    let why = '';
    if (!won) {
      why = res.cause === 'tiempo' ? t('causeTime', CFG.sudden, fmt(res.nyxPct * d.goal)) : t('causeGiro', Math.round(res.nyxPct * 100), fmt(res.nyxPct * d.goal));
      why += ' ' + t('perSec', fmt(d.goal / Math.max(1, d.t)), fmt(d.dealt / Math.max(1, d.t)));
    }
    ov('<div class="hero wide ' + (won ? 'win' : 'punish') + '"><div class="heroglow"></div>' +
      '<div class="herotop"><span class="tag">' + t('district').toUpperCase() + ' ' + info.barrio + ' · ' + t('duel').toUpperCase() + ' ' + (info.idx + 1) + '</span><span class="herohead">▚ ' + t('challenge') + '</span><span class="tag alt">' + (won ? t('fallen') : t('punish')) + '</span></div>' +
      '<div class="herobody"><canvas id="nyxHero" class="nyxcv" aria-hidden="true"></canvas><div class="heropanel">' +
      '<div class="bub big">' + esc(UI.say) + '</div>' +
      '<div class="nyxname big">NYX <span>· ' + t('nyxTitle') + '</span></div>' +
      '<div class="verdict' + (won ? ' ok' : '') + '">' + (won ? t('vWin') : t('vLose')) + '</div>' +
      (why ? '<div class="rule">' + esc(why) + '</div>' : '<div class="rule" style="border-color:#39ff88">' + t('won') + '</div>') + hint +
      '<div class="statrow"><div class="goalchip"><span>' + t('dmg') + '</span><b class="num">' + fmt(RUN.dealt) + '</b></div>' +
      '<div class="goalchip"><span>' + t('bestHit') + '</span><b class="num">' + fmt(RUN.bestHit) + '</b></div>' +
      '<div class="goalchip"><span>' + t('bestStreak') + '</span><b class="num">×' + RUN.bestRacha + '</b></div></div>' +
      '<div class="srcs" style="text-align:left">' + t('srcs') + ': ' + esc(srcLine(d)) + '</div>' + hitBreakdownHTML(d) + contractNote +
      '<div class="row" style="justify-content:flex-start;margin-top:10px">' + (won ? '<button class="go" id="eEnd">' + t('endless') + '</button><button class="alt" id="eAscend">' + (META.ascension.pending ? t('ascensionRetry', META.ascension.pending.level) : t('ascendLevel', META.ascension.level + 1)) + '</button>' : '') +
      '<button class="' + (won ? 'alt' : 'go') + '" id="eAgain">' + (RUN.mode === 'ascension' && !won && META.ascension.pending ? t('ascensionRetry', RUN.ascension.level) : t('again')) + '</button><button class="alt" id="eMenu">' + t('menu') + '</button></div>' +
      '<div class="meta2">' + (won ? t('loreWin') : t('loreLose')) + ' <button class="who" id="bWho">' + t('who') + '</button></div>' +
      '</div></div></div>');
    mountNyx('nyxHero', 'big', 430);
    NYXART.setState(won ? 'dead' : 'laugh');
    on('#bWho', () => showNyxWho(showEnd));
    on('#eEnd', () => { G.continueEndless(RUN); showShop(); });
    on('#eAscend', () => showAscend(showEnd, RUN));
    on('#eAgain', () => { if (RUN.mode === 'ascension' && !RUN.won && META.ascension.pending) retryAscension(); else { clearRun(); showKits({}); } });
    on('#eMenu', () => { clearRun(); showTitle(); });
  }
  // la previa sin volver a sortear frase ni guardar
  function showPreAgain() { const say = UI.say, mood = UI.mood; showPre(); nyxSay(say, mood); }
  // ficha de personaje: la única pantalla donde se levanta el visor
  function showNyxWho(back) {
    UI.modal = 'who'; UI.modalBack = back;
    const L = NYXL.lore;
    ov('<div class="hero wide who"><div class="heroglow"></div>' +
      '<div class="herotop"><span class="tag">Nº 13</span><span class="herohead">▚ NYX · ' + L.title[LI].toUpperCase() + '</span><span class="tag alt">' + esc(G.nyxTier(RUN ? RUN.heat : META.heat).name[LI]).toUpperCase() + '</span></div>' +
      '<div class="herobody" style="align-items:flex-start"><div class="whoart"><canvas id="nyxWho" class="nyxcv" aria-hidden="true"></canvas>' +
      '<div class="bub big" id="whoq">' + L.lema[LI] + '</div><div class="meta2">' + L.lemaBy[LI] + '</div></div>' +
      '<div class="heropanel"><div class="wholore">' + L.parrafos.map((x) => '<p>' + esc(x[LI]) + '</p>').join('') + '</div>' +
      '<div class="whoficha">' + L.ficha.map((f) => '<div><span>' + esc(f[0][LI]) + '</span><b>' + esc(f[1][LI]) + '</b></div>').join('') + '</div>' +
      '<div class="row" style="justify-content:flex-start"><button class="alt" id="wTalk">' + t('talk') + '</button><button class="go" id="wOk" style="margin-top:0">' + t('back') + '</button></div>' +
      '</div></div></div>');
    UI.mood = 'taunt';
    mountNyx('nyxWho', 'big', 340, { face: true, weather: null });
    on('#wTalk', () => {
      const pk = nyxPick(['taunt', 'combo', 'hurt', 'hello', 'punish', 'shop'][(Math.random() * 6) | 0]);
      nyxSay(pk);
    });
    on('#wOk', () => { UI.modal = null; back(); });
  }
  function showHelp(back) {
    const prev = UI.modal;
    UI.modal = 'help'; UI.modalBack = back;
    ov('<h2>' + t('help') + '</h2><ul class="help">' + HELP[LANG].map((l) => '<li>' + l + '</li>').join('') + '</ul><button class="go" id="hOk">' + t('go') + '</button>');
    on('#hOk', () => { UI.modal = prev === 'help' ? null : prev; back(); });
  }
  function showAch(back) {
    UI.modal = 'achv'; UI.modalBack = back;
    let h = '<h2>' + t('achv') + '</h2><div class="list">';
    for (const a of G.ACHIEVEMENTS) h += '<div class="ach' + (META.achv[a.id] ? '' : ' off') + '"><span class="ic">' + (META.achv[a.id] ? '★' : '☆') + '</span><span><b>' + esc(N(a)) + '</b>' + esc(a.d[LI]) + '</span></div>';
    ov(h + '</div><button class="go" id="aOk">' + t('back') + '</button>');
    on('#aOk', () => { UI.modal = null; back(); });
  }
  let CONTROL_CAPTURE = null, CONTROL_MESSAGE = '';
  function assignControl(device, action, value, back) {
    const controls = META.set.controls[device];
    const conflict = Object.keys(controls).find((k) => k !== action && controls[k] === value);
    if (conflict) {
      CONTROL_MESSAGE = t('controls.conflict', t('controls.actions.' + conflict));
      if (CONTROL_CAPTURE) CONTROL_CAPTURE.waitRelease = true;
      showSettings(back);
      return false;
    }
    controls[action] = value; CONTROL_CAPTURE = null; CONTROL_MESSAGE = t('controls.saved');
    saveMeta(); showSettings(back); return true;
  }
  function controlLabel(device, value) {
    if (device === 'pad') return ['A', 'B', 'X', 'Y', 'LB', 'RB', 'LT', 'RT', 'Back', 'Start', 'L3', 'R3', '↑', '↓', '←', '→', 'Home'][value] || ('Button ' + (value + 1));
    return ({ ArrowLeft: '←', ArrowRight: '→', Space: 'Space', Escape: 'Esc', Enter: 'Enter', KeyH: 'H', KeyF: 'F' })[value] || value.replace(/^Key/, '').replace(/^Digit/, '');
  }
  function renderControlRows(device) {
    const actions = device === 'pad' ? ['left', 'right', 'launch', 'back', 'pause', 'help', 'speed'] : ['left', 'right', 'launch', 'back', 'help', 'speed'];
    return actions.map((action) => '<div style="display:flex;align-items:center;justify-content:space-between;gap:8px;margin:3px 0"><span>' + t('controls.actions.' + action) + '</span><button class="alt" data-bind="' + device + ':' + action + '" style="min-width:100px">' + (CONTROL_CAPTURE && CONTROL_CAPTURE.device === device && CONTROL_CAPTURE.action === action ? '…' : esc(controlLabel(device, META.set.controls[device][action]))) + '</button></div>').join('');
  }
  function showSettings(back) {
    UI.modal = 'set'; UI.modalBack = back;
    const s = META.set;
    const tog = (k) => '<button class="alt" data-tog="' + k + '">' + (s[k] ? t('on') : t('off')) + '</button>';
    let h = '<h2>' + t('settings') + '</h2><div class="set">' +
      '<span>' + t('music') + '</span><input type="range" min="0" max="1" step="0.05" value="' + s.music + '" data-vol="music">' +
      '<span>' + t('sfx') + '</span><input type="range" min="0" max="1" step="0.05" value="' + s.sfx + '" data-vol="sfx">' +
      '<span>' + t('shake') + '</span>' + tog('shake') + '<span>' + t('flash') + '</span>' + tog('flash') +
      '<span>' + t('crt') + '</span>' + tog('crt') +
      '<span>' + t('lang') + '</span><button class="alt" id="stLang">' + (LANG === 'es' ? 'Español' : 'English') + '</button>' +
      '<span>' + t('fullscreen') + '</span><button class="alt" id="stFs">F11</button>' +
      '<span>' + t('reset') + '</span><button class="alt" id="stReset" style="background:#5a1a1a">' + t('reset') + '</button></div>' +
      '<section style="text-align:left;margin:14px auto;max-width:680px;padding:12px;border:1px solid #594c37;border-radius:8px"><h3 style="margin:0 0 8px">' + t('controls.title') + '</h3><div style="display:grid;grid-template-columns:1fr 1fr;gap:14px"><div><b>' + t('controls.keyboard') + '</b>' + renderControlRows('kb') + '</div><div><b>' + t('controls.pad') + '</b>' + renderControlRows('pad') + '</div></div><small>' + t('controls.axis') + '</small><div id="controlMsg" role="status" aria-live="polite" style="min-height:1.4em;color:#ffd166"></div><button class="alt" id="controlReset">' + t('controls.reset') + '</button></section>' +
      '<button class="go" id="stOk">' + t('back') + '</button>';
    ov(h, 'settings');
    $('#controlMsg').textContent = CONTROL_MESSAGE;
    for (const el of $$('[data-bind]', OV)) el.addEventListener('click', () => {
      const [device, action] = el.dataset.bind.split(':');
      CONTROL_CAPTURE = { device, action, baseline: PAD.prev.slice(), back, waitRelease: device === 'pad' };
      CONTROL_MESSAGE = t(device === 'kb' ? 'controls.pressKey' : 'controls.pressPad');
      showSettings(back);
    });
    on('#controlReset', () => {
      META.set.controls = { kb: Object.assign({}, DEFAULT_CONTROLS.kb), pad: Object.assign({}, DEFAULT_CONTROLS.pad) };
      CONTROL_CAPTURE = null; CONTROL_MESSAGE = ''; saveMeta(); showSettings(back);
    });
    for (const el of $$('[data-vol]', OV)) el.addEventListener('input', () => { s[el.dataset.vol] = +el.value; auInit(); setVol(); saveMeta(); if (el.dataset.vol === 'sfx') SFX.click(); });
    on('[data-tog]', (el) => { s[el.dataset.tog] = s[el.dataset.tog] ? 0 : 1; saveMeta(); document.body.classList.toggle('nofx', !s.crt); showSettings(back); });
    on('#stLang', () => { LANG = LANG === 'es' ? 'en' : 'es'; LI = LANG === 'en' ? 1 : 0; s.lang = LANG; saveMeta(); applyLang(); renderPanels(); showSettings(back); });
    on('#stFs', toggleFs);
    on('#stReset', (el) => {
      if (el.dataset.sure) { try { localStorage.removeItem(KEY); localStorage.removeItem(RKEY); } catch (e) { /* nada */ } sset(KEY, null); sset(RKEY, null); location.reload(); return; }
      el.dataset.sure = 1; el.textContent = t('resetQ');
    });
    on('#stOk', () => { UI.modal = null; back(); });
  }
  function showPause() {
    UI.paused = true; UI.modal = 'pause';
    ov('<h2>' + t('pause') + '</h2><div class="col"><button class="go" id="paGo">' + t('resume') + '</button>' +
      '<button class="alt" id="paHelp">' + t('help') + '</button><button class="alt" id="paSet">' + t('settings') + '</button>' +
      '<button class="alt" id="paQuit" style="background:#5a1a1a">' + t('abandon') + '</button></div>', 'mid');
    on('#paGo', resume);
    on('#paHelp', () => showHelp(showPause));
    on('#paSet', () => showSettings(showPause));
    on('#paQuit', (el) => {
      if (!el.dataset.sure) { el.dataset.sure = 1; el.textContent = t('yes'); return; }
      UI.modal = null; UI.paused = false; closeOv();
      for (const b of D.bodies) if (b === D.P) b.giro = 0;
      D.P.giro = 0;
    });
  }
  function resume() { UI.paused = false; UI.modal = null; closeOv(); }
  function toggleFs() {
    if (PF.setFullscreen) { PF.setFullscreen(); return; }
    try { if (document.fullscreenElement) document.exitFullscreen(); else document.documentElement.requestFullscreen(); } catch (e) { /* nada */ }
  }
  function applyLang() {
    document.documentElement.lang = LANG;
    for (const el of $$('[data-tipk]')) { el.dataset.tt = t(el.dataset.tipk); el.dataset.td = ''; }
  }

  /* ============================ BUCLE ============================ */
  let last = performance.now();
  function frame(now) {
    const dt = Math.min(0.05, (now - last) / 1000); last = now;
    pollPad();
    update(dt);
    drawBg(dt);
    render(dt);
    drawCrt(now);
    musTick();
    requestAnimationFrame(frame);
  }
  let panelT = 0, reactT = 0;
  function update(dt) {
    if (UI.phase === 'aim') {
      UI.aimT += dt; UI.pwT += dt;
      if (keys.left) UI.angle -= 2.2 * dt;
      if (keys.right) UI.angle += 2.2 * dt;
      if (UI.aimT < 0.01) SFX.tick();
    } else if (UI.phase === 'spin' && !UI.paused) {
      if (FX.stop > 0) FX.stop -= dt;
      else {
        G.step(D, dt * UI.speed);
        handleEvents(D);
        if (D.t > CFG.sudden && MUS.mood !== 'sudden') { musMood('sudden'); banner(t('sudden'), '#ff5d5d'); }
        panelT -= dt;
        if (panelT <= 0) { panelT = 0.12; const st = liveStats(); const f = $('#pwf'), m = $('#pwm'); if (f && !$('#pw').classList.contains('pop')) { f.textContent = fmt(st.f); m.textContent = dec(st.m, st.m >= 100 ? 0 : 1); } }
        // Nyx mira el tablero: se ceba cuando te queda poco giro y pincha cuando no pasa nada
        reactT -= dt;
        if (reactT <= 0 && !D.over) {
          reactT = 1.2;
          const pf = D.P.giro / D.P.giroMax;
          if (pf < 0.3) nyxReact('hurt'); else if (D.t - D.lastHit > 3.5) nyxReact('idle');
        }
        if (D.over) endDuel();
      }
    } else if (UI.phase === 'after') {
      // la escena sigue un poco (partículas, la peonza que cae)
      UI.afterT -= dt;
      if (UI.afterT <= 0) { UI.phase = 'result'; showResult(); }
    }
  }

  /* ============================ ENTRADA ============================ */
  const keys = { left: false, right: false };
  function toCanvas(ev) {
    const r = cv.getBoundingClientRect();
    return { x: (ev.clientX - r.left) * 1280 / r.width, y: (ev.clientY - r.top) * 720 / r.height };
  }
  cv.addEventListener('pointermove', (ev) => {
    UI.pad = false;
    const p = toCanvas(ev); EYES.mx = p.x; EYES.my = p.y;
    if (UI.phase !== 'aim' || p.x < 300 || p.x > 980) return;
    UI.angle = Math.atan2(p.y - VIEW.cy, p.x - VIEW.cx);
  });
  cv.addEventListener('pointerup', (ev) => {
    auInit();
    if (UI.phase !== 'aim') return;
    const p = toCanvas(ev);
    if (p.x < 300 || p.x > 980) return;
    UI.angle = Math.atan2(p.y - VIEW.cy, p.x - VIEW.cx);
    doLaunch();
  });
  function primary() {
    const b = $('.foc', OV) || $('.go:not(:disabled)', OV);
    if (b) { b.click(); return true; }
    return false;
  }
  function back() {
    if (UI.modal === 'pause') { resume(); return; }
    if (UI.modal && UI.modalBack) { const f = UI.modalBack; UI.modal = null; f(); return; }
    if (UI.phase === 'spin') { showPause(); return; }
    if (UI.phase === 'aim') { showPause(); return; }
  }
  function cycleSpeed() { UI.speed = UI.speed === 1 ? 2 : UI.speed === 2 ? 3 : 1; $('#bSpeed').textContent = '×' + UI.speed; }
  addEventListener('keydown', (ev) => {
    auInit();
    if (CONTROL_CAPTURE && CONTROL_CAPTURE.device === 'kb') {
      ev.preventDefault(); ev.stopImmediatePropagation();
      if (ev.code === 'Escape') { const back = CONTROL_CAPTURE.back; CONTROL_CAPTURE = null; CONTROL_MESSAGE = t('controls.cancel'); showSettings(back); return; }
      if (ev.code === 'Tab' || ev.code === 'F1' || ev.code === 'F11' || ev.ctrlKey || ev.altKey || ev.metaKey) {
        CONTROL_MESSAGE = t('controls.reserved'); showSettings(CONTROL_CAPTURE.back); return;
      }
      assignControl('kb', CONTROL_CAPTURE.action, ev.code || ev.key, CONTROL_CAPTURE.back); return;
    }
    if (ev.target && ev.target.tagName === 'INPUT' && ev.key !== 'Enter' && ev.key !== 'Escape') return;
    const k = ev.key, code = ev.code, binds = META.set.controls.kb;
    if (code === binds.left) { if (UI.phase === 'aim') { keys.left = true; ev.preventDefault(); return; } }
    if (code === binds.right) { if (UI.phase === 'aim') { keys.right = true; ev.preventDefault(); return; } }
    if (code === binds.launch || k === 'Enter') {
      ev.preventDefault();
      if (UI.phase === 'aim' && !UI.modal) { doLaunch(); return; }
      if (UI.phase === 'spin') { if (UI.paused) resume(); else showPause(); return; }
      primary(); return;
    }
    if (k === 'Enter') { ev.preventDefault(); if (UI.phase === 'aim' && !UI.modal) { doLaunch(); return; } primary(); return; }
    if (code === binds.back) { ev.preventDefault(); back(); return; }
    if (code === binds.help || k === '?' || k === 'F1') {
      ev.preventDefault();
      if (UI.modal === 'help') { back(); return; }
      openHelpAnywhere(); return;
    }
    if (code === binds.speed) { cycleSpeed(); return; }
    if (k === 'F11') { ev.preventDefault(); toggleFs(); return; }
    if (k === 'ArrowUp' || k === 'ArrowDown' || k === 'ArrowLeft' || k === 'ArrowRight' || k === 'Tab') {
      if (k === 'Tab') return;
      ev.preventDefault(); UI.pad = true;
      moveFocus({ ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] }[k]);
    }
  });
  addEventListener('keyup', (ev) => {
    const binds = META.set.controls.kb;
    if (ev.code === binds.left) keys.left = false;
    if (ev.code === binds.right) keys.right = false;
  });
  function openHelpAnywhere() {
    if (UI.phase === 'spin' || UI.phase === 'aim') { UI.paused = true; showHelp(showPause); return; }
    if (UI.phase === 'title') { showHelp(showTitle); return; }
    const restore = { pre: showPre, shop: showShop, loot: showLoot, result: showResult, end: showEnd }[UI.phase];
    if (restore) showHelp(restore);
  }
  $('#bSpeed').addEventListener('click', () => { SFX.click(); cycleSpeed(); });
  $('#bPause').addEventListener('click', () => { SFX.click(); if (UI.phase === 'spin' || UI.phase === 'aim') { if (UI.paused) resume(); else showPause(); } });
  $('#bHelp').addEventListener('click', () => { SFX.click(); openHelpAnywhere(); });
  // botones de los paneles (taller)
  $('#left').addEventListener('click', (ev) => {
    const up = ev.target.closest('[data-up]'), sell = ev.target.closest('[data-sell]');
    if (UI.phase !== 'shop') return;
    if (up) { if (G.upgrade(RUN, up.dataset.up)) SFX.coin(); else SFX.bad(); showShop(); }
    if (sell) { G.sellSticker(RUN, +sell.dataset.sell); SFX.coin(); showShop(); }
  });
  // tooltips
  const TIP = $('#tip');
  document.addEventListener('pointerover', (ev) => {
    const el = ev.target.closest && ev.target.closest('[data-tt]');
    if (!el || !el.dataset.tt) { TIP.style.display = 'none'; return; }
    TIP.innerHTML = '<b>' + esc(el.dataset.tt) + '</b>' + esc(el.dataset.td || '');
    const st = $('#stage').getBoundingClientRect(), r = el.getBoundingClientRect(), k = st.width / 1280;
    let x = (r.right - st.left) / k + 8, y = (r.top - st.top) / k;
    if (x > 1020) x = (r.left - st.left) / k - 262;
    TIP.style.left = x + 'px'; TIP.style.top = Math.min(640, y) + 'px'; TIP.style.display = 'block';
  });

  /* ---------- mando ---------- */
  function visibleButtons() {
    const scope = OV.children.length ? [OV] : [];
    if (UI.phase === 'shop') scope.push($('#left'));
    if (!scope.length) scope.push($('#bar'));
    return scope.flatMap((s) => $$('button:not(:disabled)', s)).filter((b) => b.offsetParent !== null);
  }
  function setFocus(b) { for (const x of $$('.foc')) x.classList.remove('foc'); if (b) { b.classList.add('foc'); b.focus({ preventScroll: !b.closest('.veil.settings') }); } }
  function moveFocus(dir) {
    const list = visibleButtons(); if (!list.length) return;
    const cur = $('.foc');
    if (!cur || list.indexOf(cur) < 0) { setFocus($('.go:not(:disabled)', OV) || list[0]); return; }
    const c = cur.getBoundingClientRect(), cx = c.left + c.width / 2, cy = c.top + c.height / 2;
    let best = null, bs = 1e9;
    for (const b of list) {
      if (b === cur) continue;
      const r = b.getBoundingClientRect(), dx = r.left + r.width / 2 - cx, dy = r.top + r.height / 2 - cy;
      const along = dx * dir[0] + dy * dir[1]; if (along <= 4) continue;
      const perp = Math.abs(dx * dir[1] - dy * dir[0]);
      const s = along + perp * 2.5;
      if (s < bs) { bs = s; best = b; }
    }
    if (best) { setFocus(best); SFX.tick(); }
  }
  const PAD = { prev: [], curr: [], navT: 0 };
  function pollPad() {
    const pads = navigator.getGamepads ? navigator.getGamepads() : null;
    let gp = null;
    if (pads) for (let i = 0; i < pads.length; i++) { const p = pads[i]; if (p && p.connected) { gp = p; break; } }
    if (!gp) return;
    const buttons = gp.buttons, B = PAD.curr, was = PAD.prev;
    if (B.length !== buttons.length) B.length = buttons.length;
    for (let i = 0; i < buttons.length; i++) B[i] = buttons[i].pressed;
    const press = (i) => B[i] && !was[i];
    const anyPressed = () => { for (let i = 0; i < B.length; i++) if (B[i]) return true; return false; };
    const commit = () => { PAD.curr = was; PAD.prev = B; };
    if (CONTROL_CAPTURE && CONTROL_CAPTURE.device === 'pad') {
      if (CONTROL_CAPTURE.waitRelease) {
        if (!anyPressed()) CONTROL_CAPTURE.waitRelease = false;
      } else {
        let pressed = -1;
        for (let i = 0; i < B.length; i++) if (B[i] && !was[i]) { pressed = i; break; }
        if (pressed >= 0) assignControl('pad', CONTROL_CAPTURE.action, pressed, CONTROL_CAPTURE.back);
      }
      commit(); return;
    }
    const ax = gp.axes[0] || 0, ay = gp.axes[1] || 0, axisLen = Math.hypot(ax, ay);
    if (anyPressed() || axisLen > 0.5) { if (!UI.pad) { UI.pad = true; } auInit(); }
    const binds = META.set.controls.pad;
    if (UI.phase === 'aim' && !UI.modal) {
      if (axisLen > 0.45) UI.angle = Math.atan2(ay, ax);
      if (B[binds.left]) UI.angle -= 0.04; if (B[binds.right]) UI.angle += 0.04;
      if (press(binds.launch)) doLaunch();
    } else {
      PAD.navT -= 1 / 60;
      let dir = null;
      if (press(12)) dir = [0, -1]; else if (press(13)) dir = [0, 1]; else if (press(14)) dir = [-1, 0]; else if (press(15)) dir = [1, 0];
      else if (PAD.navT <= 0 && axisLen > 0.6) { dir = Math.abs(ax) > Math.abs(ay) ? [Math.sign(ax), 0] : [0, Math.sign(ay)]; PAD.navT = 0.22; }
      if (dir) moveFocus(dir);
      if (press(binds.launch)) { if (UI.phase === 'spin' && !OV.children.length) { /* nada */ } else primary(); }
    }
    if (press(binds.back)) back();
    if (press(binds.pause)) { if (UI.phase === 'spin' || UI.phase === 'aim') { if (UI.paused) resume(); else showPause(); } }
    if (press(binds.help)) openHelpAnywhere();
    if (press(binds.speed)) cycleSpeed();
    commit();
  }
  addEventListener('blur', () => { keys.left = keys.right = false; if ((UI.phase === 'spin' || UI.phase === 'aim') && !UI.paused) showPause(); });
  document.addEventListener('visibilitychange', () => { if (document.hidden && (UI.phase === 'spin' || UI.phase === 'aim') && !UI.paused) showPause(); });

  /* ============================ INIT ============================ */
  applyLang();
  document.body.classList.toggle('nofx', !META.set.crt);
  showTitle();
  requestAnimationFrame(frame);
  // API de depuración y pruebas automáticas
  window.__G = {
    G, UI, META, get RUN() { return RUN; }, get D() { return D; },
    start: (kit, seed) => startRun(kit || 'clasica', { seed }), aim: startAim, launch: (a, p) => { if (UI.phase === 'aim') { UI.angle = a === undefined ? UI.angle : a; UI.aimT = 1; if (p !== undefined) UI.pwT = Math.acos(1 - 2 * p) * 1.5 / TAU; doLaunch(); } },
    shop: showShop, title: showTitle, end: showEnd, finish: endDuel, speed: (s) => { UI.speed = s; }, win: () => { if (D) for (const b of D.bodies) if (b.team === 1) b.giro = 0; },
    lose: () => { if (D) D.P.giro = 0; }, gold: (n) => { RUN.gold += n; renderPanels(); },
  };
})();
