/* v21 · RENDER DEL BUCLE DEL JEFE A WAV (para poder escucharlo sin abrir el juego)
   Usa el MISMO código de audio del juego (TheLoopler.html) sobre un
   OfflineAudioContext real (node-web-audio-api), disparando el secuenciador
   paso a paso con __L.mus(mood, bar, step, tAbs, intensidad).

   Uso:  node test/render-boss.js [mood] [bpm] [compases] [salida.wav]
         node test/render-boss.js boss 126 8  test/v21-jefe-126.wav
*/
const fs = require('fs');
const path = require('path');
const { JSDOM, VirtualConsole } = require('/tmp/node_modules/jsdom');
const { OfflineAudioContext } = require('/tmp/node_modules/node-web-audio-api/index.cjs');

const mood = process.argv[2] || 'boss';
const BPM = +(process.argv[3] || (mood === 'final' ? 140 : mood === 'race' ? 120 : mood === 'calm' ? 105 : 126));
const BARS = +(process.argv[4] || 8);
const out = process.argv[5] || path.join(__dirname, 'v21-jefe-126.wav');
const SR = 44100;
const SPB = 60 / BPM / 4;
const T0 = 0.06;
const DUR = T0 + BARS * 16 * SPB + 2.6;

const oac = new OfflineAudioContext(2, Math.ceil(SR * DUR), SR);
const html = fs.readFileSync(path.join(__dirname, '..', '..', 'TheLoopler.html'), 'utf8');
const errors = [];
const vc = new VirtualConsole();
vc.on('jsdomError', (e) => errors.push(e.message));
vc.on('error', (...a) => errors.push(a.join(' ')));

let rafQ = [];
const dom = new JSDOM(html, {
  runScripts: 'dangerously', pretendToBeVisual: true, virtualConsole: vc, url: 'https://loopler.test/',
  beforeParse(window) {
    window.AudioContext = function () { return oac; };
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
    window.requestAnimationFrame = (cb) => { rafQ.push(cb); return rafQ.length; };
    window.cancelAnimationFrame = () => {};
  },
});
let vclock = 1000;
for (let i = 0; i < 2; i++) {
  vclock += 16.7;
  const q = rafQ; rafQ = [];
  for (const cb of q) { try { cb(vclock); } catch (e) { errors.push(String(e.message)); } }
}
const L = dom.window.__L;
if (!L) { console.error('sin hook __L'); process.exit(1); }

/* ---- programa: 4 compases en capa 2 y 4 en capa 3 (así se oye la densidad crecer) ---- */
for (let i = 0; i < BARS * 16; i++) {
  const bar = Math.floor(i / 16), st = i % 16;
  const inten = bar < BARS / 2 ? 0.45 : 0.85;
  const r = L.mus(mood, bar % 4, st, T0 + i * SPB, inten);
  if (r && r.error) { console.error(r.error); process.exit(1); }
}

function toWav(buf, file) {
  const ch = buf.numberOfChannels, n = buf.length, sr = buf.sampleRate;
  const data = [];
  let peak = 0, sum = 0;
  for (let c = 0; c < ch; c++) data.push(buf.getChannelData(c));
  for (let i = 0; i < n; i++) for (let c = 0; c < ch; c++) { const v = data[c][i]; peak = Math.max(peak, Math.abs(v)); sum += v * v; }
  const rms = Math.sqrt(sum / (n * ch));
  const gain = peak > 0 ? Math.min(16, 0.891 / peak) : 1;   // -1 dBFS
  const bytes = Buffer.alloc(44 + n * ch * 2);
  bytes.write('RIFF', 0); bytes.writeUInt32LE(36 + n * ch * 2, 4); bytes.write('WAVE', 8);
  bytes.write('fmt ', 12); bytes.writeUInt32LE(16, 16); bytes.writeUInt16LE(1, 20); bytes.writeUInt16LE(ch, 22);
  bytes.writeUInt32LE(sr, 24); bytes.writeUInt32LE(sr * ch * 2, 28); bytes.writeUInt16LE(ch * 2, 32); bytes.writeUInt16LE(16, 34);
  bytes.write('data', 36); bytes.writeUInt32LE(n * ch * 2, 40);
  let o = 44;
  for (let i = 0; i < n; i++) for (let c = 0; c < ch; c++) {
    let v = Math.max(-1, Math.min(1, data[c][i] * gain));
    bytes.writeInt16LE((v * 32767) | 0, o); o += 2;
  }
  fs.writeFileSync(file, bytes);
  return { peak, rms, gain, ch, n, sr };
}

(async () => {
  const buf = await oac.startRendering();
  const st = toWav(buf, out);
  console.log(`${mood} · ${BPM} BPM · ${BARS} compases (${(BARS * 16 * SPB).toFixed(2)} s)`);
  console.log(`pico ${st.peak.toFixed(3)} · rms ${st.rms.toFixed(3)} (${(20 * Math.log10(st.rms)).toFixed(1)} dBFS) · ganancia aplicada x${st.gain.toFixed(2)}`);
  console.log(`escrito ${out} (${(fs.statSync(out).size / 1024).toFixed(0)} KB)`);
  if (errors.length) console.log('errores: ' + errors.length + ' · ' + errors.slice(0, 2).join(' | '));
  process.exit(0);
})();
