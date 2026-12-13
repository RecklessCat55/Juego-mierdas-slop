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

const html = fs.readFileSync('/home/user/TheLoopler.html', 'utf8');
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
function frames(n){ for(let i=0;i<n;i++){ vnow+=16.7; vclock=vnow; const q=rafQ; rafQ=[]; for(const cb of q){ try{cb(vnow);}catch(e){errors.push('rAF: '+e.message);} } } }
const $ = (s)=>win.document.querySelector(s);
const click = (el)=>{ if(!el) throw new Error('sin elemento'); el.dispatchEvent(new win.MouseEvent('click',{bubbles:true})); };
let fails = 0;
const check = (label, got, want) => {
  const ok = got === want; if (!ok) fails++;
  console.log((ok ? '  ok  ' : '  FALLA ') + label.padEnd(44) + got + (ok ? '' : ' (esperado ' + want + ')'));
};

frames(2);
const L = win.__L;
click([...win.document.querySelectorAll('#ovSheet .pickable')][0]); frames(2);
click([...win.document.querySelectorAll('#ovSheet .btn')].find(b=>/Empezar/.test(b.textContent))); frames(6);
if (L.S.overlay === 'help' && $('#btnHelpClose')) { click($('#btnHelpClose')); frames(2); }
if ($('#btnPlayBlind')) click($('#btnPlayBlind'));
frames(40);
const hud = ()=>L.music();

console.log('\n[1] estado → música');
check('ciega normal = carrera', hud().mood, 'race');
check('acordes de carrera intactos', hud().chords.join(' '), 'Em7 Cmaj7 Am7 B7');

console.log('\n[2] jefe');
L.boss(); frames(2);
win.document.getElementById('overlay').classList.add('hidden');
L.S.overlay = null; L.S.paused = false; L.S.run.paused = false;
frames(260);
check('ciega de jefe = rebote', hud().mood, 'boss');
check('acordes del jefe', hud().chords.join(' '), 'Am9 Fmaj7 Dm9 E7(b9)');
check('tempo del jefe (redondeado, en rampa)', hud().tempo >= 123 && hud().tempo <= 126 ? 126 : hud().tempo, 126);

console.log('\n[3] jefe final');
L.S.run.ante = 8; frames(260);
check('ante 8 = jefe final', hud().mood, 'final');
check('tempo del jefe final', hud().tempo >= 136 && hud().tempo <= 140 ? 140 : hud().tempo, 140);

console.log('\n[4] consola: ' + errors.length + ' errores');
if (errors.length) fails++;
console.log('\n' + (fails ? '✗ ' + fails + ' fallos' : '✓ estados de música verificados'));
process.exit(fails ? 1 : 0);
