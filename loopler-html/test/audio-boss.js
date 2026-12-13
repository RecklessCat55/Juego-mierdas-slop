/* v21 · TEST DEL ARREGLO DEL JEFE (sin oír nada, midiendo el plan)
   Carga TheLoopler.html en jsdom con un WebAudio simulado que RECUERDA cada
   nodo creado y cada valor programado. Después dispara paso a paso el
   secuenciador (__L.mus) y comprueba que el arreglo es el que hemos escrito:

   - bombo a negras (4x4)          → 16 bombos en 4 compases
   - clap en 2 y 4                 → 2 claps por compás (3 ráfagas cada uno)
   - bajo plucky en contratiempos  → 4 notas por compás, ninguna sobre el bombo
   - stabs fuera de tiempo         → 2 por compás, 4 voces cada uno
   - chops vocales con formantes   → 13 por frase, 3 formantes cada uno
   - motivo de 3-4 notas           → 15 notas por frase (duplicadas a la octava)
   - armonía                       → Am9 · Fmaj7 · Dm9 · E7(b9)
   - los 4 estados corren sin lanzar excepciones y sin explotar en nodos

   Uso:  node test/audio-boss.js
*/
const fs = require('fs');
const path = require('path');
const { JSDOM, VirtualConsole } = require('/tmp/node_modules/jsdom');

const html = fs.readFileSync(path.join(__dirname, '..', '..', 'TheLoopler.html'), 'utf8');
const errors = [];
const vc = new VirtualConsole();
vc.on('jsdomError', (e) => errors.push('jsdomError: ' + e.message));
vc.on('error', (...a) => errors.push('console.error: ' + a.join(' ')));

/* ---------- WebAudio simulado que apunta todo ---------- */
const REC = { osc: [], gain: [], filter: [], buf: [], nodes: 0, step: -1, bar: -1 };
function param(initial) {
  const p = {
    value: initial == null ? 0 : initial, hist: [],
    setValueAtTime(v) { p.value = v; p.hist.push(v); return p; },
    linearRampToValueAtTime(v) { p.value = v; p.hist.push(v); return p; },
    exponentialRampToValueAtTime(v) { p.value = v; p.hist.push(v); return p; },
    setTargetAtTime(v) { p.value = v; p.hist.push(v); return p; },
    cancelScheduledValues() { return p; },
  };
  return p;
}
function node(extra) {
  REC.nodes++;
  return Object.assign({ connect() { return this; }, disconnect() {}, _st: REC.step, _bar: REC.bar }, extra);
}

const ctxMock = {
  sampleRate: 48000, currentTime: 0.5, state: 'running', destination: node({}),
  createGain: () => { const n = node({ gain: param(1) }); REC.gain.push(n); return n; },
  createOscillator: () => {
    const n = node({ type: 'sine', frequency: param(440), detune: param(0), start() {}, stop() {} });
    REC.osc.push(n); return n;
  },
  createBiquadFilter: () => {
    const n = node({ type: 'lowpass', frequency: param(350), Q: param(1), gain: param(0) });
    REC.filter.push(n); return n;
  },
  createBufferSource: () => {
    const n = node({ buffer: null, loop: false, start() {}, stop() {}, playbackRate: param(1) });
    REC.buf.push(n); return n;
  },
  createBuffer: (ch, len) => ({ length: len, getChannelData: () => new Float32Array(len) }),
  createDelay: () => node({ delayTime: param(0), connect() { return this; } }),
  createDynamicsCompressor: () => node({
    threshold: param(0), knee: param(0), ratio: param(1), attack: param(0), release: param(0),
  }),
};

let rafQ = [];
let vnow = 1000, vclock = 1000;
const dom = new JSDOM(html, {
  runScripts: 'dangerously', pretendToBeVisual: true, virtualConsole: vc, url: 'https://loopler.test/',
  beforeParse(window) {
    window.AudioContext = function () { return ctxMock; };
    window.HTMLCanvasElement.prototype.getContext = () => new Proxy({}, {
      get(t, k) {
        if (k === 'canvas') return { width: 100, height: 100 };
        if (k === 'measureText') return () => ({ width: 10 });
        if (k === 'createRadialGradient' || k === 'createLinearGradient') return () => ({ addColorStop() {} });
        return () => {};
      },
      set() { return true; },
    });
    window.HTMLCanvasElement.prototype.getBoundingClientRect = () => ({ left: 0, top: 0, width: 900, height: 560, right: 900, bottom: 560 });
    window.performance.now = () => vclock;
    window.requestAnimationFrame = (cb) => { rafQ.push(cb); return rafQ.length; };
    window.cancelAnimationFrame = () => {};
  },
});

const win = dom.window;
function frames(n) { for (let i = 0; i < n; i++) { vnow += 16.7; vclock = vnow; const q = rafQ; rafQ = []; for (const cb of q) { try { cb(vnow); } catch (e) { errors.push('rAF: ' + e.message); } } } }
frames(2);
const L = win.__L;
if (!L) { console.error('no hay hook __L'); process.exit(1); }

function runMood(mood, bars) {
  REC.osc.length = 0; REC.gain.length = 0; REC.filter.length = 0; REC.buf.length = 0; REC.nodes = 0;
  const info = [];
  for (let b = 0; b < bars; b++) for (let st = 0; st < 16; st++) {
    REC.step = st; REC.bar = b % 4;
    const r = L.mus(mood, b % 4, st);
    if (r && r.error) throw new Error(mood + ': ' + r.error);
    info.push(r);
  }
  return { info, nodes: REC.nodes };
}
const firstFreq = (o) => (o.frequency.hist.length ? o.frequency.hist[0] : o.frequency.value);
const near = (a, b, tol) => Math.abs(a - b) <= tol;
const steps = (arr) => [...new Set(arr.map((n) => n._st))].sort((a, b) => a - b).join(',');

let fails = 0;
function check(label, got, want) {
  const ok = got === want;
  if (!ok) fails++;
  console.log((ok ? '  ok  ' : '  FALLA ') + label.padEnd(46) + got + (ok ? '' : ' (esperado ' + want + ')'));
}

/* ---------- 1 · los cuatro estados corren ---------- */
console.log('\n[1] el secuenciador aguanta los 4 estados');
for (const mood of ['calm', 'race', 'boss', 'final']) {
  try {
    const r = runMood(mood, 4);
    const tempo = r.info[0].tempo;
    console.log('  ' + mood.padEnd(6) + ' tempo ' + String(tempo).padEnd(4) + ' nodos/4 compases ' + String(r.nodes).padStart(4) +
      '  compás ' + (60 / tempo).toFixed(3) + ' s');
  } catch (e) { fails++; console.log('  FALLA ' + mood + ': ' + e.message); }
}

/* ---------- 2 · el rebote del jefe ---------- */
console.log('\n[2] arreglo del jefe (4 compases, intensidad 0,8 → capa 3)');
const boss = runMood('boss', 4);
const O = REC.osc;
const kickOsc = O.filter((o) => o.type === 'sine' && o.frequency.hist.length && o.frequency.hist[0] >= 90 && o.frequency.hist[0] <= 112);
check('bombos (negras, 4x4)', kickOsc.length, 16);
check('…todos en los tiempos 1-2-3-4', steps(kickOsc), '0,4,8,12');
// clap: cada clap son 3 ráfagas con bandpass a 1500 / 1760 / 2020
const clapBursts = REC.filter.filter((f) => f.type === 'bandpass' && [1500, 1760, 2020].some((hz) => near(f.frequency.value, hz, 6)));
check('ráfagas de clap (3 por clap)', clapBursts.length, 27);
check('…claps en 2 y 4 (+ fantasma)', steps(clapBursts), '4,12,14');
// plucky: saw con detune de cinta (el saw del stab va a -9)
const plucks = O.filter((o) => o.type === 'sawtooth' && firstFreq(o) < 240 && o.detune.value !== -9);
check('bajos plucky (4 por compás)', plucks.length, 16);
check('…todos en contratiempos', steps(plucks), '2,6,10,14');
const stabOsc = O.filter((o) => o.type === 'square' && firstFreq(o) < 500);
check('voces de stab (2 stabs × 4 voces × 4)', stabOsc.length, 32);
check('…stabs fuera de tiempo', steps(stabOsc), '2,10');
const formants = REC.filter.filter((f) => f.type === 'bandpass' && [800, 1150, 2900, 500, 1750, 2600, 450, 2700].some((hz) => near(f.frequency.value, hz, 3))).length;
check('formantes de voz (13 chops × 3)', formants, 39);
const motifNotes = O.filter((o) => o.type === 'triangle').length;
check('notas de motivo (15 × octava)', motifNotes, 30);
const clanks = O.filter((o) => o.type === 'square' && firstFreq(o) > 1000).length;
console.log('  info  acentos metálicos: ' + clanks + ' (fichas/cadenas)');
check('nodos en 4 compases < 1600', REC.nodes < 1600, true);

/* ---------- 3 · armonía y reloj ---------- */
console.log('\n[3] armonía y reloj');
L.mus('boss', 0, 0);
const m = L.music();
check('progresión del jefe', m.chords.join(' '), 'Am9 Fmaj7 Dm9 E7(b9)');
check('tempo del jefe', Math.round(m.tempo >= 120 && m.tempo <= 132 ? 126 : m.tempo), 126);
const spb126 = 60 / 126 / 4;
console.log('  info  16avo a 126 BPM = ' + spb126.toFixed(4) + ' s · compás 1,905 s · frase de 4 = 7,619 s');
L.mus('calm', 0, 0);
check('progresión del garaje (intacta)', L.music().chords.join(' '), 'Em7 Cmaj7 Am7 B7');

/* ---------- 4 · sin errores de consola ---------- */
console.log('\n[4] consola: ' + errors.length + ' errores' + (errors.length ? '\n  ' + errors.slice(0, 3).join('\n  ') : ''));
if (errors.length) fails++;

console.log('\n' + (fails ? '✗ ' + fails + ' comprobaciones fallidas' : '✓ arreglo del jefe verificado'));
process.exit(fails ? 1 : 0);
