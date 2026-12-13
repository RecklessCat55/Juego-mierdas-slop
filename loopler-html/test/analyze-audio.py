#!/usr/bin/env python3
"""v21 · ANÁLISIS OBJETIVO DE UN RENDER (no sustituye al oído, lo documenta)

Mide un WAV del juego: nivel, offset de continua, reparto de energía por bandas
y —lo más útil— DÓNDE caen los golpes de bombo, para comprobar que el pulso es
el que hemos programado.

Uso:  python3 test/analyze-audio.py test/v21-jefe-126.wav --bpm 126
"""
import sys, wave, struct, math
import numpy as np

path = sys.argv[1] if len(sys.argv) > 1 else "test/v21-jefe-126.wav"
bpm = 126.0
for i, a in enumerate(sys.argv):
    if a == "--bpm":
        bpm = float(sys.argv[i + 1])

with wave.open(path, "rb") as w:
    sr, ch, n = w.getframerate(), w.getnchannels(), w.getnframes()
    raw = w.readframes(n)
    x = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
if ch > 1:
    x = x.reshape(-1, ch).mean(axis=1)

peak = float(np.max(np.abs(x)))
rms = float(np.sqrt(np.mean(x ** 2)))
dc = float(np.mean(x))
print(f"{path}")
print(f"  {sr} Hz · {ch} canales · {n/sr:.2f} s")
print(f"  pico {peak:.3f} ({20*math.log10(max(peak,1e-9)):.1f} dBFS) · rms {rms:.4f} ({20*math.log10(max(rms,1e-9)):.1f} dBFS) · DC {dc:+.5f}")

# ---- reparto de energía por bandas (FFT de todo el archivo) ----
spec = np.abs(np.fft.rfft(x)) ** 2
freqs = np.fft.rfftfreq(len(x), 1 / sr)
total = spec.sum() + 1e-12
bands = [(30, 100, "sub / bombo"), (100, 300, "bajo"), (300, 1200, "voz + stabs"),
         (1200, 4000, "clap / hats"), (4000, 16000, "aire")]
print("  energía por banda:")
for lo, hi, name in bands:
    m = (freqs >= lo) & (freqs < hi)
    print(f"    {lo:>5}-{hi:<5} Hz  {100*spec[m].sum()/total:5.1f} %  {name}")

# ---- onsets del bombo: envolvente del canal grave ----
low = np.fft.irfft(np.fft.rfft(x) * ((freqs >= 30) & (freqs < 110)), n=len(x))
env = np.convolve(np.abs(low), np.ones(256) / 256, mode="same")
thr = env.max() * 0.35
onsets, last = [], -1
for i in range(1, len(env) - 1):
    if env[i] > thr and env[i] >= env[i - 1] and env[i] > env[i + 1]:
        if last < 0 or (i - last) / sr > 0.12:
            onsets.append(i / sr)
            last = i
if len(onsets) > 2:
    gaps = np.diff(onsets)
    beat = 60.0 / bpm
    print(f"  golpes graves detectados: {len(onsets)} · separación mediana {np.median(gaps)*1000:.0f} ms "
          f"(negra a {bpm:.0f} BPM = {beat*1000:.0f} ms)")
    closeness = np.mean([min(abs(g - beat), abs(g - beat / 2), abs(g - beat * 2)) for g in gaps]) / beat
    print(f"  desviación media respecto a la rejilla: {100*closeness:.1f} %" + ("  → el pulso es el programado" if closeness < 0.12 else "  → revisar"))
    print(f"  primeros golpes: " + ", ".join(f"{t:.2f}s" for t in onsets[:6]))
else:
    print("  no hay suficientes golpes graves para medir el pulso")
