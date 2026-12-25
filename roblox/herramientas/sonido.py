#!/usr/bin/env python3
"""Sintetiza todo el sonido de los dos juegos y su ficha para Roblox.

    python3 herramientas/sonido.py [proyecto…] [--efectos] [--hojas carpeta]

Escribe en <proyecto>/audio/ efectos.ogg (todos los efectos en un solo archivo),
efectos.json (dónde empieza y acaba cada uno), musica.ogg y nyx.ogg, y genera
<proyecto>/src/shared/SoundIds.luau. Después mide lo escrito, ya descomprimido, y sale
con código 1 si algo satura, chilla, no empalma, suena apagado, se queda sin ataque o la
melodía choca con la armonía. Las músicas que haya puesto musica.py (ElevenLabs) no se pisan.

Hacen falta numpy y ffmpeg (o `pip install imageio-ffmpeg`); Pillow sólo para --hojas,
que dibuja onda y espectrograma de todo. No hay muestras de nadie: osciladores, sumas de
parciales y ruido filtrado con semillas fijas, así que repetirlo da los mismos archivos.
"""
import argparse
import functools
import json
import math
import os
import pathlib
import re
import shutil
import subprocess
import sys
import zlib

from typing import NamedTuple

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent
SR = 48_000
PI2 = 2 * np.pi

# ------------------------------------------------------------------ herramientas de síntesis


def eje(dur: float) -> np.ndarray:
    return np.arange(round(dur * SR)) / SR


def midi(n: float) -> float:
    return 440.0 * 2 ** ((n - 69) / 12)


def semi(n: float) -> float:
    return 2 ** (n / 12)


def azar(nombre: str) -> np.random.Generator:
    return np.random.default_rng(zlib.crc32(nombre.encode()))


def curva(t: np.ndarray, *puntos: tuple[float, float]) -> np.ndarray:
    """Pasa por los puntos (segundo, valor) en línea recta."""
    return np.interp(t, [p[0] for p in puntos], [p[1] for p in puntos])


def glis(t: np.ndarray, *puntos: tuple[float, float]) -> np.ndarray:
    """Como curva(), pero recta para el oído: interpola en octavas (para frecuencias)."""
    return np.exp(np.interp(t, [p[0] for p in puntos], [math.log(p[1]) for p in puntos]))


def perc(t: np.ndarray, ataque: float, t60: float) -> np.ndarray:
    """Envolvente de golpe: sube en `ataque` y cae 60 dB en `t60` segundos."""
    sube = 0.5 - 0.5 * np.cos(np.pi * np.minimum(1, t / ataque))
    return sube * np.exp(-6.908 * np.maximum(0, t - ataque) / t60)


def arco(t: np.ndarray, sube: float, baja: float) -> np.ndarray:
    """Envolvente de soplo: entra y sale con suavidad y llega a cero al final."""
    fin = t[-1] + 1 / SR
    return np.sin(np.pi / 2 * np.clip(t / sube, 0, 1)) ** 2 * np.sin(np.pi / 2 * np.clip((fin - t) / baja, 0, 1)) ** 2


def osc(f: np.ndarray | float, n: int, armonicos: list[float], fase: float = 0.0) -> np.ndarray:
    """Suma de armónicos sobre una frecuencia fija o variable, sin pasarse de agudos."""
    f = np.broadcast_to(np.asarray(f, float), (n,))
    giro = PI2 * np.cumsum(f) / SR + fase
    y = np.zeros(n)
    for k, a in enumerate(armonicos, 1):
        if a:
            y += a * np.sin(k * giro) * np.clip((17_000 - k * f) / 2_000, 0, 1)
    return y


SIERRA = [1 / k for k in range(1, 40)]
CAÑA = [1, 0.06, 0.36, 0.05, 0.17, 0.03, 0.07, 0, 0.03]
SUAVE = [1, 0.22, 0.09, 0.03]


def modos(f: float, dur: float, lista: list[tuple[float, float, float]], ataque: float = 0.002) -> np.ndarray:
    """Objeto que resuena: parciales (razón, amplitud, t60) que se apagan cada uno a su ritmo."""
    t = eje(dur)
    y = np.zeros(len(t))
    for razon, amp, t60 in lista:
        if f * razon < 17_000:
            y += amp * np.sin(PI2 * f * razon * t) * np.exp(-6.908 * t / t60)
    return y * (0.5 - 0.5 * np.cos(np.pi * np.minimum(1, t / ataque)))


def biquad(tipo: str, f: float, q: float = 0.707, db: float = 0.0) -> tuple[float, ...]:
    """Coeficientes de un filtro de segundo orden (recetario RBJ)."""
    w = PI2 * f / SR
    c, al, a = math.cos(w), math.sin(w) / (2 * q), 10 ** (db / 40)
    r = 2 * math.sqrt(a) * al
    return {
        "bajo": ((1 - c) / 2, 1 - c, (1 - c) / 2, 1 + al, -2 * c, 1 - al),
        "alto": ((1 + c) / 2, -1 - c, (1 + c) / 2, 1 + al, -2 * c, 1 - al),
        "banda": (al, 0, -al, 1 + al, -2 * c, 1 - al),
        "campana": (1 + al * a, -2 * c, 1 - al * a, 1 + al / a, -2 * c, 1 - al / a),
        "graves": (
            a * ((a + 1) - (a - 1) * c + r),
            2 * a * ((a - 1) - (a + 1) * c),
            a * ((a + 1) - (a - 1) * c - r),
            (a + 1) + (a - 1) * c + r,
            -2 * ((a - 1) + (a + 1) * c),
            (a + 1) + (a - 1) * c - r,
        ),
        "agudos": (
            a * ((a + 1) + (a - 1) * c + r),
            -2 * a * ((a - 1) + (a + 1) * c),
            a * ((a + 1) + (a - 1) * c - r),
            (a + 1) - (a - 1) * c + r,
            2 * ((a - 1) - (a + 1) * c),
            (a + 1) - (a - 1) * c - r,
        ),
    }[tipo]


def comodo(n: int) -> int:
    """El primer tamaño desde `n` sin más factores que 2, 3 y 5: con otros, la FFT se arrastra."""
    while True:
        resto = n
        for primo in (2, 3, 5):
            while resto % primo == 0:
                resto //= primo
        if resto == 1:
            return n
        n += 1


@functools.lru_cache(4)
def respuesta(n: int, etapas: tuple) -> np.ndarray:
    z = np.exp(-1j * PI2 * np.fft.rfftfreq(n))
    h = np.ones(len(z), complex)
    for b0, b1, b2, a0, a1, a2 in etapas:
        h *= (b0 + b1 * z + b2 * z * z) / (a0 + a1 * z + a2 * z * z)
    return h


def filtra(x: np.ndarray, *etapas: tuple, vuelta: bool = False) -> np.ndarray:
    """Aplica biquads. Con `vuelta`, como si la señal ya llevara rato dando vueltas en bucle."""
    n = len(x) if vuelta else comodo(len(x) + SR // 4)
    h = respuesta(n, etapas)
    return np.fft.irfft(np.fft.rfft(x, n, axis=0) * (h if x.ndim == 1 else h[:, None]), n, axis=0)[: len(x)]


def movil(x: np.ndarray, corte: np.ndarray, q: float, salida: str = "banda") -> np.ndarray:
    """Filtro de estado variable con el corte en movimiento (barridos, «boing», derrapes)."""
    g = np.tan(np.pi * np.minimum(corte, 0.42 * SR) / SR)
    k = 1 / q
    a1 = 1 / (1 + g * (g + k))
    a2 = g * a1
    s1 = s2 = 0.0
    y = []
    for v0, p, r, w in zip(x.tolist(), a1.tolist(), a2.tolist(), (g * a2).tolist()):
        v3 = v0 - s2
        v1 = p * s1 + r * v3
        v2 = s2 + r * s1 + w * v3
        s1, s2 = 2 * v1 - s1, 2 * v2 - s2
        y.append(k * v1 if salida == "banda" else v2)
    return np.array(y)


def soplo(r: np.random.Generator, dur: float, corte: list[tuple[float, float]], q: float, sube: float, baja: float) -> np.ndarray:
    """Ruido de aire con el color en movimiento."""
    t = eje(dur)
    return movil(r.standard_normal(len(t)), glis(t, *corte), q) * arco(t, sube, baja)


def mezcla(dur: float, *capas: tuple) -> np.ndarray:
    """Suma capas (inicio, señal, ganancia[, lado −1…1]) en estéreo."""
    y = np.zeros((round(dur * SR), 2))
    for capa in capas:
        inicio, x, ganancia = capa[:3]
        lado = capa[3] if len(capa) > 3 else 0.0
        if x.ndim == 1:
            angulo = (lado + 1) * np.pi / 4
            x = x[:, None] * np.array([math.cos(angulo), math.sin(angulo)]) * math.sqrt(2)
        desde = round(inicio * SR)
        n = min(len(x), len(y) - desde)
        y[desde : desde + n] += ganancia * x[:n]
    return y


@functools.lru_cache(None)
def eco_de_sala(t60: float, semilla: int = 5) -> np.ndarray:
    """Respuesta de una sala inventada: ruido estéreo cuyos agudos se apagan antes."""
    n = round(t60 * 1.1 * SR)
    t = np.arange(n) / SR
    crudo = np.fft.rfft(np.random.default_rng(semilla).standard_normal((n, 2)), axis=0)
    f = np.fft.rfftfreq(n, 1 / SR)
    y = np.zeros((n, 2))
    bordes = [180, 500, 1_200, 2_800, 6_000, 11_000]
    for i, (a, b) in enumerate(zip(bordes, bordes[1:])):
        mascara = np.clip((f - a * 0.8) / (a * 0.4), 0, 1) * np.clip((b * 1.2 - f) / (b * 0.4), 0, 1)
        cae = t60 * (1, 0.95, 0.8, 0.55, 0.32)[i]
        y += np.fft.irfft(crudo * mascara[:, None], n, axis=0) * np.exp(-6.908 * t / cae)[:, None] * (1, 1, 0.8, 0.55, 0.3)[i]
    y *= np.clip(t / 0.012, 0, 1)[:, None]
    return y / math.sqrt(np.sum(y**2) / 2)


def sala(x: np.ndarray, cantidad: float, t60: float = 0.8) -> np.ndarray:
    """Añade aire: alarga la señal con la cola de la sala."""
    x = mezcla(len(x) / SR, (0, x, 1))
    ir = eco_de_sala(t60)
    n = comodo(len(x) + len(ir))
    cola = np.fft.irfft(np.fft.rfft(x, n, axis=0) * np.fft.rfft(ir, n, axis=0), n, axis=0)
    cola[: len(x)] += x / cantidad
    return cola[: len(x) + len(ir)] * cantidad


# ------------------------------------------------------------------ medidas

_K = (
    (1.53512485958697, -2.69169618940638, 1.19839281085285, 1, -1.69065929318241, 0.73248077421585),
    (1, -2, 1, 1, -1.99004745483398, 0.99007225036621),
)


def db(x: float) -> float:
    return 20 * math.log10(max(x, 1e-9))


def potencias(x: np.ndarray, ventana: float) -> np.ndarray:
    """Potencia con ponderación K (ITU-R BS.1770) en ventanas solapadas."""
    n = round(ventana * SR)
    y = filtra(np.vstack((x, np.zeros((n, 2)))), *_K) ** 2
    suma = np.concatenate(([0.0], np.cumsum(y.sum(axis=1))))
    pasos = np.arange(0, len(y) - n + 1, max(1, n // 8))
    return (suma[pasos + n] - suma[pasos]) / n


def fuerza(x: np.ndarray) -> float:
    """Sonoridad de un efecto: la de sus 200 ms más fuertes, en LUFS."""
    return -0.691 + 10 * math.log10(max(potencias(x, 0.2).max(), 1e-12))


def lufs(x: np.ndarray) -> float:
    """Sonoridad integrada de una pista, sin contar los silencios."""
    p = potencias(x, 0.4)
    p = p[p > 10 ** ((-70 + 0.691) / 10)]
    p = p[p > p.mean() * 0.1]
    return -0.691 + 10 * math.log10(p.mean())


def centroide(x: np.ndarray) -> float:
    """Centro del espectro de energía, en Hz: por encima de unos 5 000 suena chillón."""
    e = (np.abs(np.fft.rfft(x, axis=0)) ** 2).sum(axis=1)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return float((e * f).sum() / max(e.sum(), 1e-12))


# ------------------------------------------------------------------ instrumentos sueltos


def campanilla(f: float, dur: float, brillo: float = 1.0) -> np.ndarray:
    return modos(
        f,
        dur * 1.1,
        [
            (1, 1, dur),
            (2, 0.34 * brillo, dur * 0.65),
            (3.01, 0.16 * brillo, dur * 0.42),
            (4.17, 0.11 * brillo, dur * 0.27),
            (6.31, 0.05 * brillo, dur * 0.14),
        ],
        0.0015,
    )


def marimba(f: float, dur: float = 0.5, golpe: float = 1.0) -> np.ndarray:
    return modos(f, dur * 1.1, [(1, 1, dur), (3.95, 0.24 * golpe, dur * 0.26), (9.7, 0.07 * golpe, dur * 0.08)], 0.0015)


def metal(f: float, dur: float, sube: float = 0.025, brillo: float = 1.0) -> np.ndarray:
    """Viento metal de juguete: cuanto más fuerte, más armónicos."""
    t = eje(dur)
    env = arco(t, sube, min(0.16, dur * 0.5)) * (0.72 + 0.28 * np.exp(-t / 0.09))
    vibra = f * (1 + 0.006 * np.sin(PI2 * 5.3 * t) * np.clip((t - 0.18) / 0.2, 0, 1)) * semi(-0.35) ** np.exp(-t / 0.012)
    giro = PI2 * np.cumsum(vibra) / SR
    y = np.zeros(len(t))
    for k in range(1, 15):
        if k * f < 9_000:
            y += np.sin(k * giro) * k**-1.05 * env ** (1 + 0.42 * k / brillo)
    return y


def moneda(f: float, r: np.random.Generator, dur: float = 0.22) -> np.ndarray:
    t = eje(dur * 1.1)
    y = np.zeros(len(t))
    for razon, amp, corto in ((1, 1, 1), (1.52, 0.7, 0.75), (2.09, 0.42, 0.55), (2.74, 0.25, 0.4)):
        y += amp * np.sin(PI2 * f * razon * t + r.uniform(0, 6)) * np.exp(-6.908 * t / (dur * corto))
    return y * np.minimum(1, t / 0.0008)


def toque(r: np.random.Generator, f: float, q: float, t60: float) -> np.ndarray:
    """Golpecito seco: ruido muy corto con un color."""
    t = eje(t60 * 1.2 + 0.004)
    return filtra(r.standard_normal(len(t)) * perc(t, 0.0006, t60), biquad("banda", f, q)) * math.sqrt(q)


def bombo(f0: float, f1: float, t60: float, caida: float = 0.03) -> np.ndarray:
    t = eje(t60 * 1.1)
    return osc(f1 + (f0 - f1) * np.exp(-t / caida), len(t), [1, 0.18, 0.06]) * perc(t, 0.0015, t60)


def chispas(r: np.random.Generator, k: float, dur: float, n: int, sube: bool = True) -> np.ndarray:
    """Estrellitas: campanitas agudas repartidas por la escala pentatónica."""
    grados = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
    capas = []
    for i in range(n):
        lugar = (i + r.uniform(-0.25, 0.25)) / n
        g = grados[int(np.clip((lugar if sube else 1 - lugar) * len(grados) + r.integers(-1, 2), 0, len(grados) - 1))]
        capas.append((max(0, lugar) * dur, campanilla(k * semi(g), 0.3, 0.4), r.uniform(0.5, 1), r.uniform(-0.7, 0.7)))
    return mezcla(dur + 0.35, *capas)


VOCAL_I = ((360, 5, 1.0), (2_350, 9, 0.55), (3_050, 9, 0.28))
VOCAL_A = ((900, 5, 1.0), (1_500, 7, 0.7), (2_800, 9, 0.22))

# ------------------------------------------------------------------ efectos
# Cada uno recibe la tónica de la música de su juego (así lo que suena encima va afinado con
# ella) y su propio azar. El nivel es la sonoridad de destino en LUFS.

EFECTOS: dict[str, tuple] = {}


def efecto(nivel: float, nombre: str | None = None):
    def apunta(fn):
        EFECTOS[nombre or fn.__name__] = (fn, nivel)
        return fn

    return apunta


# --- comunes


@efecto(-17)
def reward(k, r):
    capas = [(i * 0.075, campanilla(k * semi(g), 0.45 if i < 3 else 0.95), 0.8 + 0.07 * i, -0.3 + 0.2 * i) for i, g in enumerate((0, 4, 7, 12))]
    capas += [(i * 0.075, marimba(k * semi(g) / 2, 0.4), 0.5) for i, g in enumerate((0, 4, 7, 12))]
    return sala(mezcla(1.25, *capas, (0.24, chispas(r, k * 4, 0.35, 5), 0.10)), 0.16, 0.9)


@efecto(-17)
def reveal(k, r):
    capas = [(i * 0.036, marimba(k * semi(g), 0.3), 0.75, -0.5 + 0.2 * i) for i, g in enumerate((0, 2, 4, 7, 9))]
    capas += [(0.2, campanilla(k * semi(g), 1.0, 0.8), a, p) for g, a, p in ((0, 0.6, -0.3), (4, 0.55, 0.3), (7, 0.6, -0.1), (12, 0.8, 0.1))]
    return sala(mezcla(1.4, *capas, (0, soplo(r, 0.26, [(0, 700), (0.24, 4_500)], 1.2, 0.2, 0.05), 0.22), (0.24, chispas(r, k * 4, 0.5, 7), 0.10)), 0.18, 1.0)


@efecto(-16.5)
def perfect(k, r):
    return sala(
        mezcla(
            0.95,
            (0, campanilla(k * semi(7), 0.35), 0.8, -0.2),
            (0.085, campanilla(k * 2, 0.8), 1, 0.15),
            (0.085, campanilla(k * 2 * semi(4), 0.7, 0.6), 0.45, -0.3),
            (0.085, marimba(k, 0.35), 0.6),
            (0.12, chispas(r, k * 4, 0.3, 6), 0.12),
        ),
        0.16,
        0.8,
    )


@efecto(-21)
def weather(k, r):
    viento = soplo(r, 1.9, [(0, 350), (0.7, 1_300), (1.3, 700), (1.9, 420)], 1.6, 0.55, 0.9)
    otro = soplo(r, 1.9, [(0, 500), (0.9, 900), (1.9, 1_500)], 1.6, 0.5, 1.0)
    t = eje(1.9)
    colchon = sum(osc(k / 2 * semi(g) * (1 + 0.003 * np.sin(PI2 * (4 + g / 9) * t)), len(t), SUAVE) for g in (0, 7, 12, 16)) * arco(t, 0.5, 1.1)
    return sala(mezcla(2.0, (0, viento, 0.8, -0.5), (0.05, otro, 0.7, 0.5), (0, colchon, 0.09), (0.1, chispas(r, k * 2, 1.2, 12), 0.13)), 0.2, 1.2)


# --- Spin Tops For Animals


@efecto(-23)
def charge(k, r):
    t = eje(1.0)
    tono = glis(t, (0, k * 0.5), (0.9, k), (1.0, k))
    pulso = 0.72 + 0.28 * np.sin(PI2 * np.cumsum(curva(t, (0, 9), (1, 17))) / SR)
    carga = osc(tono, len(t), [1, 0.35, 0.2, 0.08, 0.04]) * pulso * curva(t, (0, 0.5), (0.7, 1), (1, 1)) * arco(t, 0.012, 0.2)
    return mezcla(1.02, (0, carga, 1), (0, osc(tono * 1.5, len(t), [1, 0.2]) * pulso * arco(t, 0.3, 0.2), 0.3), (0, marimba(k * 0.5, 0.15), 0.6))


@efecto(-17)
def revive(k, r):
    t = eje(0.7)
    giro = osc(glis(t, (0, 110), (0.32, 440), (0.7, 440)), len(t), [1, 0.5, 0.3, 0.15, 0.08]) * (1 + 0.45 * np.sin(PI2 * np.cumsum(curva(t, (0, 9), (0.35, 26))) / SR))
    giro *= arco(t, 0.03, 0.4)
    notas = [(0.1 + i * 0.085, campanilla(k * semi(g), 0.4 if i < 3 else 0.8), 0.6 + 0.08 * i, -0.3 + 0.2 * i) for i, g in enumerate((0, 7, 12, 16))]
    return sala(mezcla(1.15, (0, giro, 0.30), (0, soplo(r, 0.4, [(0, 400), (0.35, 2_600)], 1.3, 0.25, 0.14), 0.5), *notas), 0.14, 0.8)


@efecto(-22)
def target(k, r):
    def pi(f, dur):
        t = eje(dur)
        return osc(f, len(t), [1, 0.1, 0.06]) * arco(t, 0.003, dur * 0.7)

    return sala(mezcla(0.22, (0, pi(k * 1.5, 0.06), 0.8), (0.075, pi(k * 2, 0.12), 1)), 0.06, 0.4)


@efecto(-18)
def mutate(k, r):
    capas = []
    # escala de tonos enteros: la de los hechizos
    for i in range(11):
        capas.append((i * 0.055, campanilla(k * semi(2 * i - 4), 0.35, 0.7), 0.35 + 0.02 * i, 0.7 * math.sin(i * 1.3)))
    t = eje(1.25)
    remolino = sum(osc(k * semi(g) * (1 + 0.012 * np.sin(PI2 * (5.5 + g / 7) * t + g)), len(t), SUAVE) for g in (0, 4, 8, 12)) * arco(t, 0.45, 0.65)
    remolino *= 0.75 + 0.25 * np.sin(PI2 * np.cumsum(curva(t, (0, 6), (1.2, 14))) / SR)
    final = [(0.66, campanilla(k * semi(g), 0.8, 0.8), 0.5, p) for g, p in ((4, -0.3), (7, 0.3), (12, 0))]
    return sala(mezcla(1.6, *capas, *final, (0, remolino, 0.11), (0.05, soplo(r, 0.75, [(0, 600), (0.65, 4_200)], 1.5, 0.55, 0.12), 0.25)), 0.2, 1.0)


@efecto(-19)
def read(k, r):
    def punteo(f, dur):
        return modos(f, dur, [(h, 1 / h, dur * 0.9 / h**0.6) for h in range(1, 12)], 0.002)

    t = eje(0.5)
    sigilo = osc(glis(t, (0, 220), (0.12, 233), (0.5, 311)) * (1 + 0.02 * np.sin(PI2 * 7 * t)), len(t), CAÑA) * arco(t, 0.05, 0.3)
    return sala(mezcla(0.72, (0, punteo(110, 0.25), 0.8), (0.12, punteo(116.5, 0.4), 0.8), (0.12, sigilo, 0.5)), 0.12, 0.7)


# --- Spin Tops For Animals: golpes (cada uno con variantes: el juego nunca repite la anterior)


def seco(r: np.random.Generator, dur: float, bajo: float, alto: float, ataque: float = 0.001) -> np.ndarray:
    """Ráfaga de ruido entre dos frecuencias que se apaga sola."""
    t = eje(dur)
    return filtra(r.standard_normal(len(t)) * perc(t, ataque, dur * 0.85), biquad("alto", bajo), biquad("bajo", alto))


@efecto(-17)
def roll(k, r):
    """Un grandullón rodando: tumbos cada vez más seguidos y fin contra algo."""
    capas = []
    cuando, paso = 0.0, 0.17
    for i in range(9):
        capas.append((cuando, bombo(190 - 8 * i, 62, 0.16, 0.025), 0.6 + 0.05 * i, 0.3 * (-1) ** i))
        capas.append((cuando, toque(r, 800 + 90 * i, 0.9, 0.035), 0.45, 0.3 * (-1) ** i))
        cuando += paso
        paso *= 0.88
    t = eje(1.0)
    rumor = filtra(r.standard_normal(len(t)), biquad("banda", 260, 0.8)) * arco(t, 0.12, 0.25) * (1 + 0.6 * np.sin(PI2 * np.cumsum(curva(t, (0, 6), (1, 14))) / SR))
    return sala(mezcla(1.1, *capas, (0, rumor, 0.5), (cuando, modos(330, 0.2, [(1, 1, 0.14), (2.4, 0.5, 0.08)]), 0.5)), 0.08, 0.5)


@efecto(-20)
def combo_up(k, r):
    notas = [(i * 0.045, marimba(k * semi(g), 0.2, 1.5), 0.65 + 0.12 * i, -0.3 + 0.3 * i) for i, g in enumerate((0, 4, 7))]
    return sala(mezcla(0.4, *notas, (0.09, campanilla(k * 2, 0.3, 0.7), 0.45), (0, toque(r, 3_000, 1.5, 0.006), 0.25)), 0.09, 0.5)


@efecto(-17)
def combo_end(k, r):
    notas = [(i * 0.055, campanilla(k * semi(g), 0.3, 0.7), 0.55, -0.6 + 0.3 * i) for i, g in enumerate((19, 16, 12, 7, 4))]
    final = [(0.31, metal(k * semi(g), 0.4), 0.28, p) for g, p in ((0, -0.3), (4, 0.3), (7, 0))]
    monedas = [(0.4 + 0.05 * i, moneda(r.uniform(2_000, 2_800), r, 0.16), 0.3 - 0.04 * i, r.uniform(-0.7, 0.7)) for i in range(5)]
    return sala(mezcla(0.95, *notas, *final, *monedas, (0.31, bombo(180, 90, 0.2), 0.6)), 0.12, 0.7)


# --- rondas (cartas y jefe) y momentos de zona


@efecto(-17)
def round_start(k, r):
    capas = [(c, bombo(200, 80, 0.2), 0.8) for c in (0, 0.13, 0.3)]
    capas += [(c, toque(r, 1_800, 0.8, 0.03), 0.5) for c in (0, 0.13, 0.3)]
    capas += [(c, metal(k * semi(g) / 2, d), 0.42, p) for c, d, g, p in ((0, 0.11, 0, -0.2), (0.13, 0.13, 4, 0.2), (0.3, 0.5, 7, -0.1), (0.3, 0.5, 12, 0.1))]
    return sala(mezcla(0.95, *capas), 0.12, 0.7)


@efecto(-14.5)
def boss_weak(k, r):
    capas = [(0, bombo(320, 55, 0.35, 0.04), 1.0), (0, seco(r, 0.14, 900, 5_500), 0.4)]
    capas += [(0, campanilla(k * 2, 0.6), 0.55, -0.2), (0.04, campanilla(k * 2 * semi(6), 0.5), 0.45, 0.2), (0.09, campanilla(k * 4, 0.45, 0.5), 0.3)]
    capas.append((0.09, chispas(r, k * 4, 0.3, 6), 0.14))
    return sala(mezcla(0.75, *capas), 0.13, 0.7)


# --- voces de los animales: `voice_<familia>` al recibir y `faint_<familia>` al caer, dos de cada


CUADRADA = [1, 0, 0.33, 0, 0.2, 0, 0.14, 0, 0.11]


# --- Toy Car Loop


@efecto(-22)
def gate(k, r):
    return sala(
        mezcla(0.55, (0, campanilla(k, 0.5, 1.2), 0.7), (0, campanilla(k * 2, 0.35, 0.6), 0.38), (0, marimba(k, 0.2, 1.3), 0.4)),
        0.09,
        0.5,
    )


@efecto(-20)
def lap(k, r):
    return sala(
        mezcla(
            0.6,
            (0, soplo(r, 0.16, [(0, 900), (0.05, 2_600), (0.16, 1_000)], 1.2, 0.03, 0.12), 0.45),
            (0.02, campanilla(k * 1.5, 0.25), 0.6, -0.2),
            (0.09, campanilla(k * 2, 0.45), 0.8, 0.2),
            (0.09, moneda(2_250, r, 0.2), 0.32, 0.3),
            (0.15, moneda(2_700, r, 0.16), 0.24, -0.3),
        ),
        0.08,
        0.5,
    )


def motor(t: np.ndarray, vueltas: np.ndarray, r: np.random.Generator) -> np.ndarray:
    """Motorcito de juguete: explosiones regulares con un poco de cojera."""
    cojea = 1 + 0.25 * np.sin(np.cumsum(PI2 * vueltas / 4) / SR)
    y = osc(vueltas, len(t), [1, 0.9, 0.7, 0.55, 0.4, 0.3, 0.22, 0.16, 0.11, 0.07]) * cojea
    return np.tanh(1.3 * y) + 0.10 * filtra(r.standard_normal(len(t)), biquad("banda", 1_400, 0.8)) * cojea


@efecto(-18)
def burn(k, r):
    t = eje(0.62)
    chirria = 0
    for f, a in ((830, 1), (1_065, 0.7), (1_330, 0.35)):
        tiembla = 1 + 0.045 * np.sin(PI2 * 13 * t + f) + 0.02 * filtra(r.standard_normal(len(t)), biquad("bajo", 60)) * 12
        chirria = chirria + a * osc(f * glis(t, (0, 1.12), (0.62, 0.8)) * tiembla, len(t), [1, 0.35, 0.12])
    chirria = chirria * arco(t, 0.015, 0.35) * (0.8 + 0.2 * np.sin(PI2 * 31 * t))
    vapor = filtra(r.standard_normal(round(0.7 * SR)), biquad("alto", 1_800), biquad("bajo", 6_000)) * arco(eje(0.7), 0.05, 0.6)
    return sala(mezcla(1.1, (0, chirria, 0.4), (0, toque(r, 800, 0.8, 0.05), 0.5), (0.36, vapor, 0.16), (0.42, bombo(260, 110, 0.2, 0.06), 0.5)), 0.08, 0.6)


@efecto(-18)
def horn(k, r):
    def pita(dur):
        t = eje(dur)
        sube = 1 - 0.05 * np.exp(-t / 0.012)
        y = osc(440 * sube, len(t), SIERRA[:14]) + 0.8 * osc(554.4 * sube, len(t), SIERRA[:12])
        return filtra(np.tanh(0.8 * y), biquad("campana", 1_250, 1.2, 8), biquad("bajo", 3_200), biquad("alto", 280)) * arco(t, 0.008, 0.04)

    return sala(mezcla(0.42, (0, pita(0.1), 1), (0.15, pita(0.19), 1)), 0.05, 0.4)


def pitido(f: float, dur: float) -> np.ndarray:
    t = eje(dur)
    return osc(f, len(t), [1, 0.28, 0.16, 0.05, 0.03]) * arco(t, 0.004, min(0.12, dur * 0.6))


@efecto(-19)
def count(k, r):
    return sala(mezcla(0.26, (0, pitido(k, 0.17), 0.9), (0, marimba(k, 0.2), 0.6), (0, toque(r, 1_500, 1.2, 0.01), 0.25)), 0.08, 0.5)


@efecto(-16.5)
def go(k, r):
    acorde = [(0, pitido(k * semi(g), 0.55), a, p) for g, a, p in ((12, 0.8, 0), (7, 0.35, -0.4), (16, 0.3, 0.4))]
    return sala(
        mezcla(0.85, *acorde, (0, campanilla(k * 2, 0.7), 0.5), (0, bombo(200, 80, 0.25), 0.6), (0, soplo(r, 0.6, [(0, 900), (0.12, 3_200), (0.6, 1_000)], 1, 0.03, 0.5), 0.45)),
        0.12,
        0.7,
    )


@efecto(-18)
def ride(k, r):
    t = eje(0.42)
    arranca = motor(t, glis(t, (0, 70), (0.12, 165), (0.42, 100)), r)
    arranca = filtra(arranca, biquad("bajo", 1_500)) * arco(t, 0.02, 0.25)
    return sala(
        mezcla(
            0.75,
            (0, bombo(210, 95, 0.12, 0.02), 1),
            (0, toque(r, 900, 0.9, 0.03), 0.8),
            (0.11, toque(r, 2_500, 2.2, 0.014), 0.6),
            (0.2, arranca, 0.5),
            (0.2, marimba(k, 0.25), 0.3),
            (0.28, marimba(k * 1.5, 0.35), 0.4),
        ),
        0.07,
        0.5,
    )


# ------------------------------------------------------------------ grabaciones CC0
# Los efectos se montan con grabaciones de dominio público (docs/SONIDO.md §3). Los originales no
# entran en el repositorio: se leen de CC0 y sólo sale el atlas, con audio/CREDITOS.md. Lo que no
# tiene receta (campanas, melodías) se sigue sintetizando y se prepara igual.

CC0 = pathlib.Path(os.environ.get("CC0", "/home/user/roblox/cc0/CC0-Public-Domain-Sounds"))


class C(NamedTuple):
    """Una capa: de qué archivos sale y cómo se coloca en la mezcla."""

    patron: str  # uno o varios globos separados por «|»
    gana: float = 0.0  # dB respecto a la capa principal
    t: float = 0.0
    tono: float = 0.0  # semitonos (cambia también la duración, como en el motor)
    corta: float = 1.6
    alto: float = 0.0  # pasaaltos en Hz
    dura: tuple = (0.02, 3.5)  # duración admisible del original ya recortado
    primera: bool = False  # de un archivo con varias tomas, sólo la primera (si no, se descarta)
    juntas: bool = False  # varias tomas seguidas son parte del sonido (monedas, melodías)
    salto: int = 0


@functools.cache
def lee(ruta: pathlib.Path) -> np.ndarray:
    orden = [ffmpeg(), "-v", "error", "-i", str(ruta), "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"]
    return np.frombuffer(subprocess.run(orden, stdout=subprocess.PIPE, check=True).stdout, "<f4").astype(float)


def envolvente(x: np.ndarray, ventana: float = 0.003) -> np.ndarray:
    n = max(1, round(ventana * SR))
    return np.sqrt(np.maximum(np.convolve(x**2, np.ones(n) / n, "same"), 0))


def tomas(x: np.ndarray) -> list[tuple[int, int]]:
    """Trozos con sonido separados por 150 ms de silencio (sólo los que se oyen de verdad)."""
    env = envolvente(x, 0.01)
    donde = np.flatnonzero(env > env.max() * 10 ** (-30 / 20))
    cortes = np.flatnonzero(np.diff(donde) > 0.15 * SR)
    trozos = zip(np.r_[donde[0], donde[cortes + 1]], np.r_[donde[cortes], donde[-1]])
    return [(int(a), int(b)) for a, b in trozos if env[a : b + 1].max() > env.max() * 10 ** (-18 / 20)]


@functools.cache
def candidatos(patron: str, dura: tuple, primera: bool, juntas: bool) -> list[tuple[pathlib.Path, np.ndarray]]:
    salen = []
    for ruta in sorted({r for p in patron.split("|") for r in CC0.glob(p)}):
        x = lee(ruta)
        if len(x) < 64 or np.abs(x).max() < 0.01:
            continue
        hay = tomas(x)
        if len(hay) > 1 and not (primera or juntas):
            continue
        a, b = (hay[0][0], hay[-1][1]) if juntas else hay[0]
        x = x[max(0, a - 96) : b + round(0.12 * SR)]
        if dura[0] <= len(x) / SR <= dura[1]:
            salen.append((ruta, x))
    if not salen:
        raise SystemExit(f"ninguna grabación vale para «{patron}» en {CC0}")
    return salen


def funde(x: np.ndarray, segundos: float) -> np.ndarray:
    n = min(round(segundos * SR), len(x) // 3)
    x = x.copy()
    if n:
        x[-n:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n))
    return x


def afina(x: np.ndarray, semitonos: float) -> np.ndarray:
    if not semitonos:
        return x
    razon = 2 ** (semitonos / 12)
    if razon > 1:  # lo que pasaría de Nyquist volvería como ruido
        x = filtra(x, biquad("bajo", min(20_000, SR / 2 / razon * 0.9)), vuelta=False)
    return np.interp(np.arange(0, len(x) - 1, razon), np.arange(len(x)), x)


def agudos(x: np.ndarray) -> float:
    """Parte de la energía por encima de 300 Hz: lo que se oye en el altavoz de un móvil."""
    p = np.abs(np.fft.rfft(x, max(len(x), 4096))) ** 2
    f = np.fft.rfftfreq(max(len(x), 4096), 1 / SR)
    return float(p[f > 300].sum() / max(p.sum(), 1e-20))


def pico_real(x: np.ndarray) -> float:
    """Pico entre muestras (dBTP), sobremuestreando por cuatro."""
    n = len(x)
    e = np.zeros(n * 2 + 1, complex)
    s = np.fft.rfft(x, n)
    e[: len(s)] = s
    return db(max(np.abs(np.fft.irfft(e, n * 4)).max() * 4, np.abs(x).max()))


def prepara(x: np.ndarray, golpea: bool) -> np.ndarray:
    """Sin silencio delante, cola hasta −40 dB con fundido corto, pico a −4 dBTP o −18 LUFS."""
    x = filtra(np.r_[x, np.zeros(SR // 20)], biquad("alto", 60), vuelta=False)
    if agudos(x) < 0.25:  # casi todo grave: armónicos hasta que se oiga en un móvil
        tope = np.abs(x).max()
        brillo = filtra(np.tanh(4 * x / tope), biquad("alto", 500), biquad("alto", 500), biquad("bajo", 6_000)) * tope
        for cuanto in (0.25, 0.5, 1, 2, 4, 8):
            y = x + brillo * cuanto
            if agudos(y) >= 0.25:
                break
        x = y
    env = envolvente(x)
    a = int(np.argmax(env > env.max() * 10 ** ((-14 if golpea else -26) / 20)))
    b = int(np.flatnonzero(env > env.max() * 10 ** (-40 / 20))[-1])
    x = funde(x[max(0, a - 96) : b + 1], 0.03)
    x[:48] *= np.linspace(0, 1, min(48, len(x)))
    if len(x) < 0.4 * SR:  # corto: se iguala por pico
        ganancia = 10 ** ((-4 - pico_real(x)) / 20)
    else:
        ganancia = min(10 ** ((-18 - fuerza(np.column_stack((x, x)))) / 20), 10 ** ((-4 - pico_real(x)) / 20))
    return x * ganancia


def graba(capas: list[C], v: int) -> tuple[np.ndarray, list[pathlib.Path]]:
    partes, usados = [], []
    for c in capas:
        hay = candidatos(c.patron, c.dura, c.primera, c.juntas)
        ruta, x = hay[(c.salto + v) % len(hay)]
        tono = c.tono + (0, -1, 1, -2, 2, 0.5)[v % 6] * (0.6 if len(hay) > 1 else 1.5)
        x = funde(afina(x, tono)[: round(c.corta * SR)], 0.04)
        if c.alto:
            x = filtra(x, biquad("alto", c.alto), vuelta=False)
        partes.append((round(c.t * SR), x / max(np.abs(x).max(), 1e-9) * 10 ** (c.gana / 20)))
        usados.append(ruta)
    y = np.zeros(max(i + len(x) for i, x in partes))
    for i, x in partes:
        y[i : i + len(x)] += x
    if agudos(y) < 0.2:  # casi todo grave: un chasquido para que se oiga en el móvil
        hay = candidatos("75-cc0-breaking-falling-hit-sfx/**/bfh1_hit*", (0.02, 2), True, False)
        ruta, x = hay[v % len(hay)]
        x = funde(filtra(x[: round(0.08 * SR)], biquad("alto", 1_500), vuelta=False), 0.03)
        y[: len(x)] += x / np.abs(x).max() * np.abs(y).max() * 0.5
        usados.append(ruta)
    return y, usados


I, B = "kenney_impactsounds/**/", "75-cc0-breaking-falling-hit-sfx/**/bfh1_"
S1, S2 = "80-CC0-creature-SFX/**/", "80-CC0-creature-sfx-2/**/"
UI, CAS = "kenney_interfacesounds/**/", "kenney_casinoaudio/**/"
DIG, UNO = "kenney_digitalaudio/**/", "100-CC0-SFX/**/"
DOS, AIRE = "100-cc0-sfx-2/**/sfx100v2_", "Micro Pack - Organic Wooshes/**/"
SILB, BANG = "bb - Slide Whistle (Aug 2021)/**/*", "25-CC0-bang-sfx/**/"
JIN, ROL = "kenney_musicjingles/**/jingles_", "kenney_rpgaudio/**/"
AGUA, BARRO = "40-cc0-water-splash-slime-sfx/**/", "25-CC0-mud-sfx/**/mud*"
PRES, VOZ = "kenney_voiceoverfighter/**/", "kenney_voiceoverpack/Male/"

#: cuántas variantes y de qué capas sale cada efecto
GRABACIONES: dict[str, tuple[int, list[C]]] = {
    "hit": (6, [C(I + "impactPunch_medium*"), C(I + "impactSoft_medium*", -7), C(B + "hit*", -9, alto=1_500, corta=0.09)]),
    "hit_shell": (3, [C(I + "impactPlate_light*"), C(I + "impactPlate_medium*", -6), C(B + "hit*", -12, alto=2_000, corta=0.07, salto=4)]),
    "hit_jelly": (3, [C(AGUA + "slime*", corta=0.3, primera=True), C(UNO + "plop*", -5, primera=True)]),
    "hit_metal": (3, [C(I + "impactMetal_medium*"), C(I + "impactMetal_light*", -8)]),
    "crit": (3, [C(I + "impactPunch_heavy*"), C(I + "impactBell_heavy*", -9, corta=0.5), C(B + "hit*", -7, alto=1_500, corta=0.1, salto=7)]),
    "knock": (3, [C(I + "impactPunch_heavy*", salto=2), C(I + "impactSoft_heavy*", -3), C(I + "impactWood_medium*", -10)]),
    "wall": (3, [C(I + "impactPlank_medium*"), C(I + "impactMining*", -6)]),
    "smash": (3, [C(B + "rock_breaking*", corta=0.8, primera=True), C(B + "wood_breaking*", -5, corta=0.6, primera=True)]),
    "break": (1, [C(B + "wood_breaking*", corta=0.9, primera=True, salto=2), C(I + "impactPlank_medium*", -4)]),
    "crack": (1, [C(B + "wood_hit*", primera=True), C(B + "rock_hit*", -5, primera=True)]),
    "miss": (3, [C(AIRE + "*Swish*", corta=0.3, primera=True)]),
    "bumper": (3, [C(UNO + "spring*", corta=0.45, primera=True), C(I + "impactSoft_medium*", -8, salto=3)]),
    "dash": (3, [C(DOS + "air*", corta=0.45, primera=True), C(AIRE + "*Twirl *", -4, corta=0.4, primera=True), C(UNO + "spring*", -9, corta=0.25, primera=True, salto=4)]),
    "boom": (3, [C(BANG + "bang*", corta=1.3, primera=True), C(UNO + "explosion*", -4, corta=1.4, juntas=True), C(BANG + "cannon*", -7, corta=1.0, primera=True)]),
    "boss_hit": (3, [C(I + "impactPunch_heavy*", salto=1), C(S1 + "grunt*", -5, tono=-4, corta=0.35, primera=True), C(I + "impactMetal_heavy*", -10)]),
    "boss_in": (1, [C(S1 + "roar*", tono=-5, corta=1.6, primera=True), C(I + "impactBell_heavy*", -6)]),
    "boss_down": (1, [C(UNO + "explosion*", corta=1.6, juntas=True), C(S2 + "die*", -4, tono=-4, primera=True, t=0.1)]),
    "boss_escape": (1, [C(AIRE + "*Whistle*", primera=True), C(SILB + "Fast Rise*", -8, t=0.1, primera=True)]),
    "nyx": (1, [C(S2 + "monster*", tono=-6, corta=1.5, primera=True), C(UNO + "gong*", -6, corta=1.5, primera=True)]),
    "rage": (1, [C(S2 + "roar*", tono=-3, corta=1.2, primera=True), C(BANG + "cannon*", -5, corta=0.9, primera=True)]),
    "runaway": (1, [C(SILB + "Fast Rise*", primera=True, salto=1)]),
    "fall": (1, [C(SILB + "Wobble Fall*", corta=1.1, primera=True)]),
    "thunder": (1, [C(DOS + "thunder*", corta=2.6, juntas=True, dura=(0.3, 30))]),
    "stampede": (1, [C(S2 + "stomp*", juntas=True, dura=(0.2, 6)), *(C(I + "impactSoft_heavy*", -3, t=0.13 * k, salto=k) for k in range(1, 7))]),
    "chest_open": (1, [C(UNO + "wooded_box_open*", primera=True), C(CAS + "chipsHandle*", -4, t=0.12, juntas=True)]),
    "card_show": (1, [C(CAS + "cardSlide*", juntas=True), C(CAS + "cardFan*", -4, t=0.08, juntas=True)]),
    "card_pick": (1, [C(CAS + "cardPlace*", juntas=True), C(UI + "confirmation*", -5, t=0.05, juntas=True)]),
    "click": (1, [C(UI + "click_*", dura=(0.02, 0.3))]),
    "deny": (1, [C(UI + "error_*", juntas=True, dura=(0.08, 0.6))]),
    "open": (1, [C(UI + "open_*", juntas=True, dura=(0.05, 0.6))]),
    "upgrade": (1, [C(DIG + "powerUp*", juntas=True, dura=(0.2, 1.0)), C("kenney_rpgaudio/**/handleCoins*", -6, juntas=True)]),
    "buy": (1, [C(UI + "confirmation*", juntas=True, salto=1), C(CAS + "chipLay*", -3)]),
    "cash": (3, [C(CAS + "chipLay*", juntas=True), C(CAS + "chipsCollide*", -6, juntas=True)]),
    "jackpot": (1, [C(JIN + "STEEL*", juntas=True, dura=(0.6, 2.2), salto=1), C(CAS + "chipsHandle*", -4, juntas=True), C(CAS + "chipsStack*", -6, t=0.35, juntas=True)]),
    "equip": (1, [C(ROL + "metalLatch*", juntas=True), C(ROL + "beltHandle*", -6, juntas=True, corta=0.3)]),
    "launch": (1, [C(AIRE + "*Swish*", corta=0.5, primera=True, salto=3), C(UNO + "spring*", -5, corta=0.5, primera=True, salto=2)]),
    "zap": (1, [C(DIG + "zap*", juntas=True, corta=0.6)]),
    "dash_ready": (1, [C(UI + "maximize_*", juntas=True), C(UI + "pluck_*", -4, juntas=True)]),
    "pickup_battery": (1, [C(DIG + "powerUp*", juntas=True, dura=(0.15, 0.8), salto=2)]),
    "pickup_giant": (1, [C(SILB + "Quick Rise*", primera=True), C(DIG + "powerUp*", -6, juntas=True, dura=(0.2, 1.0), salto=4)]),
    "pickup_bomb": (1, [C(DOS + "metal_hit*", primera=True), C(DIG + "lowThreeTone*", -5, juntas=True)]),
    "pickup_coins": (1, [C("kenney_rpgaudio/**/handleCoins*", juntas=True), C(CAS + "chipsStack*", -5, juntas=True)]),
    "pickup_clones": (1, [C("bb - Bottle Plops (Apr 2021)/**/*Airy*", primera=True), C("bb - Bottle Plops (Apr 2021)/**/*Airy*", -3, t=0.09, tono=4, primera=True, salto=1)]),
    # --- coches
    "place": (1, [C(I + "impactWood_light*"), C(I + "impactSoft_medium*", -4)]),
    "swap": (1, [C(UI + "switch_*", juntas=True, dura=(0.05, 0.5)), C(UI + "toggle_*", -4, juntas=True)]),
    "boost": (1, [C(DIG + "phaserUp*", juntas=True, dura=(0.2, 1.0)), C(DOS + "air*", -4, corta=0.6, primera=True)]),
    "turbo": (1, [C(DOS + "air*", corta=0.9, primera=True, salto=1), C(AIRE + "*Twirl*", -3, corta=0.8, primera=True)]),
    "oil": (1, [C(BARRO, corta=0.7, primera=True), C(AGUA + "splash*", -6, corta=0.5, primera=True)]),
    "finish": (1, [C(JIN + "NES*", juntas=True, dura=(0.6, 1.8)), C(CAS + "chipsStack*", -10, juntas=True)]),
    # --- presentador (sólo en los momentos grandes)
    "announce_combo": (1, [C(PRES + "combo.ogg", juntas=True)]),
    "announce_multikill": (1, [C(PRES + "multi_kill.ogg", juntas=True)]),
    "announce_flawless": (1, [C(PRES + "flawless_victory.ogg", juntas=True)]),
    "announce_highscore": (1, [C(VOZ + "new_highscore.ogg", juntas=True)]),
    "announce_levelup": (1, [C(VOZ + "level_up.ogg", juntas=True)]),
    "announce_powerup": (1, [C(VOZ + "power_up.ogg", juntas=True)]),
}

#: la voz de cada familia de bichos: de dónde sale, afinación y largo
VOCES = {
    "pio": (S1 + "cute*", 5, 0.35),
    "graznido": (S1 + "misc*", 2, 0.45),
    "chillido": (S1 + "scream*|" + S1 + "hurt*", 6, 0.45),
    "maullido": ("Micro Pack - Cat Meows/**/*Food Time*", 0, 0.6),
    "ladrido": (S1 + "barking*|" + S2 + "attack*", 0, 0.4),
    "mugido": (S2 + "monster*", -6, 0.8),
    "oink": (S1 + "grunt*", 2, 0.35),
    "relincho": (S1 + "hurt*", 3, 0.6),
    "rugido": (S1 + "roar*|" + S2 + "roar*", -2, 0.9),
    "croar": (S1 + "burp*|" + S2 + "grunt*", -3, 0.45),
    "trompeta": (S1 + "howl*|" + S1 + "roar*|" + S1 + "troll*", 6, 0.8),
    "robot": ("warfork-cc0/**/players/bobot/pain*", 0, 0.5),
    "burbuja": (S1 + "burble*|" + AGUA + "bubble*", 0, 0.5),
    "espectro": (S2 + "alien*|" + S1 + "weird*", -3, 0.9),
}
for _f, (_de, _tono, _largo) in VOCES.items():
    GRABACIONES[f"voice_{_f}"] = (3, [C(_de, tono=_tono, corta=_largo, primera=True)])
    # la caída: otra toma de la misma voz y un silbato de émbolo que baja
    GRABACIONES[f"faint_{_f}"] = (3, [C(_de, tono=_tono - 2, corta=_largo, primera=True, salto=3), C(SILB + "Fast Drop*", -9, t=0.08, corta=0.45, primera=True)])

#: lo que entra de golpe: el recorte del arranque es más severo
GOLPES = {"hit", "hit_shell", "hit_jelly", "hit_metal", "crit", "knock", "wall", "smash", "break", "crack", "bumper", "boss_hit", "boom", "click", "place"}
#: avisos del presentador en cada juego
PRESENTADOR = [f"announce_{n}" for n in "combo multikill flawless highscore levelup powerup".split()]

COMUNES = "click deny open reward upgrade cash reveal jackpot equip perfect weather nyx rage"
#: las de shared/Voices: cada una con su `voice_` y su `faint_`
FAMILIAS = list(VOCES)

PROYECTOS = {
    "spin-tops-for-animals": {
        "tonica": midi(72),
        "musica": "musica_campo",
        "efectos": (
            f"{COMUNES} launch charge zap revive fall target mutate thunder read break crack".split()
            + "hit hit_shell hit_jelly hit_metal crit knock wall smash miss bumper dash boom".split()
            + "pickup_battery pickup_giant pickup_bomb pickup_coins pickup_clones dash_ready roll combo_up combo_end".split()
            + "card_show card_pick round_start boss_in boss_hit boss_weak boss_down boss_escape chest_open stampede runaway".split()
            + [f"{clase}_{familia}" for familia in FAMILIAS for clase in ("voice", "faint")]
            + PRESENTADOR
        ),
    },
    "toy-car-loop": {
        "tonica": midi(67),
        "musica": "musica_pista",
        "efectos": f"{COMUNES} gate lap turbo burn buy horn place swap boost oil count go finish ride".split() + PRESENTADOR,
    },
}


HUECO = 0.15
#: arranque un pelo antes del ataque: el motor puede entrar una mezcla tarde
MARGEN = 0.004


#: sintetizados que también se repiten mucho: la puerta suena a cada paso (misma nota)
VARIADOS = {"gate": 3}


def variantes_de(nombre: str) -> list[tuple[str, int]]:
    n = GRABACIONES[nombre][0] if nombre in GRABACIONES else VARIADOS.get(nombre, 1)
    return [(nombre, 0)] if n == 1 else [(f"{nombre}_{v + 1}", v) for v in range(n)]


#: de qué archivos ha salido cada efecto del último atlas de cada juego (para CREDITOS.md)
ORIGEN: dict[str, dict[str, list[pathlib.Path]]] = {}


def atlas(proyecto: str) -> tuple[np.ndarray, dict[str, list[float]]]:
    """Todos los efectos seguidos (en mono), separados por un silencio, y el tramo de cada uno."""
    datos = PROYECTOS[proyecto]
    regiones, trozos, pos = {}, [], 0.1
    origen = ORIGEN.setdefault(proyecto, {})
    origen.clear()
    for base in datos["efectos"]:
        for nombre, v in variantes_de(base):
            if base in GRABACIONES:
                crudo, origen[nombre] = graba(GRABACIONES[base][1], v)
            else:
                k = datos["tonica"]
                crudo = EFECTOS[base][0](k, azar(nombre)).mean(axis=1)
                if v:  # una octava de campanilla o un golpecito encima, sin cambiar la nota
                    extra = campanilla(k * 2, 0.2) * 0.12 if v == 1 else toque(azar(nombre), 2_600, 2, 0.012) * 0.5
                    crudo[: len(extra)] += extra if extra.ndim == 1 else extra.mean(axis=1)
                origen[nombre] = []
            x = prepara(crudo, base in GOLPES)
            trozos.append((pos, x))
            fin = pos + len(x) / SR
            regiones[nombre] = [round(pos - MARGEN, 3), round(fin + MARGEN, 3)]
            # el siguiente empieza en un múltiplo de 0,05 s: se lee mejor
            pos = math.ceil((fin + HUECO + 2 * MARGEN) * 20) / 20
    y = np.zeros(round((pos + 0.35) * SR))  # cola: hay motores que se comen el final del archivo
    for donde, x in trozos:
        y[round(donde * SR) : round(donde * SR) + len(x)] += x
    return y, regiones


def autor(carpeta: str) -> str:
    if carpeta.startswith("kenney"):
        return "Kenney (kenney.nl)"
    if carpeta.startswith(("bb - ", "Micro Pack")):
        return "Ben Burnes (abstraction)"
    return "Team Forbidden (Warfork)" if carpeta.startswith("warfork") else "rubberduck"


def creditos(carpeta: pathlib.Path, origen: dict) -> None:
    filas = []
    for nombre, rutas in origen.items():
        if not rutas:
            filas.append(f"| {nombre} | sintetizado (herramientas/sonido.py) | propio | — |")
        for ruta in rutas:
            rel = ruta.relative_to(CC0).as_posix()
            filas.append(f"| {nombre} | {rel} | {autor(rel)} | CC0 1.0 |")
    cabeza = "# Créditos de efectos.ogg\n\nGrabaciones de dominio público (CC0 1.0), recortadas e igualadas. Los originales no se copian aquí.\n\n"
    cabeza += (
        "## Subirlo a mano (un minuto)\n\n"
        "1. En Studio, con el juego publicado: View, Asset Manager, importar `audio/efectos.ogg` (con la cuenta o el grupo dueño del juego).\n"
        "2. Cuando pase la moderación, clic derecho en el audio y Copy ID to clipboard.\n"
        "3. En Explorer, ReplicatedStorage, Properties, Attributes, añadir `EfectosId` (number) y pegar el número. Guardar y publicar.\n"
        "4. Probar: `/gm sonidos` debe decir «atlas propio» en cada efecto. Si regeneras el atlas, hay que subirlo otra vez.\n\n"
    )
    (carpeta / "CREDITOS.md").write_text(cabeza + "| efecto | archivo de origen | autor | licencia |\n|---|---|---|---|\n" + "\n".join(filas) + "\n", encoding="utf-8")


# ------------------------------------------------------------------ música: herramientas
# Cada pista se monta sobre un búfer que da la vuelta: lo que suena más allá del final (la
# cola de una nota, la sala, el eco) cae en el principio. Así el bucle empalma solo.


def altura(nombre: str) -> int:
    """«f#5» → 78"""
    n = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}[nombre[0]]
    n += nombre.count("#") - nombre[1:].count("b")
    return 12 * (int(nombre[-1]) + 1) + n


def notas(texto: str) -> list[tuple[float, float, int]]:
    """Melodía en corcheas, un compás entre barras: «c5 e5:2 . g5:4» → (pulso, duración, nota)."""
    salida, corchea = [], 0
    for compas in texto.split("|"):
        ocupa = 0
        for ficha in compas.split():
            nombre, _, largo = ficha.partition(":")
            if nombre != ".":
                salida.append(((corchea + ocupa) / 2, int(largo or 1) / 2, altura(nombre)))
            ocupa += int(largo or 1)
        assert ocupa == 8, f"compás de {ocupa} corcheas: {compas}"
        corchea += 8
    return salida


def clases(acorde) -> set[int]:
    """Las notas (sin octava) de un acorde, venga como venga en su tabla."""
    return {n % 12 for parte in acorde for n in (parte if isinstance(parte, tuple) else (parte,))}


class Tema:
    def __init__(self, nombre: str, bpm: float, armonia: str, tabla: dict, swing: float = 0.5, rejilla: float = 1.0):
        # la negra, en un número cómodo de muestras: el compás cae exacto y el bucle no cojea
        negra = comodo(round(60 / bpm * SR))
        self.negra = negra / SR
        # un acorde por medio compás
        self.medios = [tabla[c] for compas in armonia.split() for c in (compas.split("+") * 2)[:2]]
        self.compases = len(self.medios) // 2
        self.largo = self.compases * 4 * negra
        self.swing, self.rejilla = swing, rejilla
        self.azar = azar(nombre)
        self.buses: dict[str, np.ndarray] = {}
        #: todo lo que hace de melodía, para revisarlo contra la armonía
        self.voces: list[tuple[float, float, int]] = []

    def canta(self, texto: str, desde: float = 0) -> list:
        """Lee un trozo de partitura que empieza en el pulso `desde` y lo apunta para revisarlo."""
        melodia = [(desde + p, d, n) for p, d, n in notas(texto)]
        self.voces += melodia
        return melodia

    def choques(self) -> list[str]:
        """Semitonos en tiempos fuertes (1.º y 3.º, y el arranque de las notas largas)."""
        def nombra(n):
            return f"{'c c# d eb e f f# g ab a bb b'.split()[n % 12]}{n // 12 - 1}"

        momentos = {float(t) for t in range(0, self.compases * 4, 2)}
        momentos |= {p for p, d, _ in self.voces if d >= 1}
        malos = []
        for t in sorted(momentos):
            suenan = [n for p, d, n in self.voces if p <= t < p + d]
            acorde = clases(self.medios[int(t // 2)])
            donde = f"compás {int(t // 4) + 1}, pulso {t % 4 + 1:g}"
            for n in suenan:
                if n % 12 not in acorde and {(n + 1) % 12, (n - 1) % 12} & acorde:
                    malos.append(f"{nombra(n)} contra el acorde ({donde})")
            for i, a in enumerate(suenan):
                malos += [f"{nombra(a)} contra {nombra(b)} ({donde})" for b in suenan[i + 1 :] if (a - b) % 12 in (1, 11)]
        return malos

    def segundo(self, pulso: float) -> float:
        """Pulso de partitura → segundo, con el contratiempo un poco tarde (swing)."""
        base, resto = divmod(pulso, self.rejilla)
        resto /= self.rejilla
        resto = resto * 2 * self.swing if resto < 0.5 else self.swing + (resto - 0.5) * 2 * (1 - self.swing)
        return (base + resto) * self.rejilla * self.negra

    def dura(self, pulso: float, pulsos: float) -> float:
        return round(self.segundo(pulso + pulsos) - self.segundo(pulso), 3)

    def pon(self, bus: str, pulso: float, x: np.ndarray, fuerza: float = 1.0, lado: float = 0.0, tarde: float = 0.0):
        """Coloca un sonido, con la imprecisión justa para que no parezca una máquina."""
        destino = self.buses.setdefault(bus, np.zeros((self.largo, 2)))
        if x.ndim == 1:
            angulo = (lado + 1) * np.pi / 4
            x = x[:, None] * (np.array([math.cos(angulo), math.sin(angulo)]) * math.sqrt(2))
        fuerza *= 1 + 0.06 * self.azar.standard_normal()
        i = round((self.segundo(pulso) + tarde + 0.003 * self.azar.standard_normal()) * SR) % self.largo
        while len(x):
            n = min(len(x), self.largo - i)
            destino[i : i + n] += fuerza * x[:n]
            x, i = x[n:], 0

    def linea(self, bus: str, melodia: list, armonicos: list[float], aire: float = 0.05, vibra: float = 0.006, lado: float = 0.0):
        """Voz que canta de un tirón (silbido, flauta): liga las notas, vibra y respira."""
        n = self.largo
        tono, nivel, desde, entra = np.zeros(n), np.zeros(n), np.ones(n), np.zeros(n)
        for i, (pulso, dur, nota) in enumerate(melodia):
            a = round(self.segundo(pulso) * SR)
            b = round(self.segundo(pulso + dur) * SR)
            previo = melodia[i - 1]
            ligada = i > 0 and abs(previo[0] + previo[1] - pulso) < 1e-6
            siguiente = melodia[i + 1] if i + 1 < len(melodia) else None
            sigue = siguiente is not None and abs(pulso + dur - siguiente[0]) < 1e-6
            t = np.arange(b - a) / SR
            env = 1 - (0.35 if ligada else 1.0) * np.exp(-t / (0.014 if ligada else 0.022))
            env *= 1 - 0.18 * np.clip(t / 0.9, 0, 1)
            if not sigue:
                env *= np.clip((b - a - np.arange(b - a)) / (0.07 * SR), 0, 1) ** 1.5
            nivel[a:b] = env * (1 + 0.05 * self.azar.standard_normal())
            desde[a:b] = t
            if not ligada:
                entra[a:b] = -0.7 * np.exp(-t / 0.028)
            # en los silencios la voz ya se coloca en la nota que viene
            tono[a - round(0.03 * SR) if a and not ligada else a : b + round(0.05 * SR)] = nota
        vacio = tono == 0
        tono[vacio] = np.interp(np.flatnonzero(vacio), np.flatnonzero(~vacio), tono[~vacio])
        # pasar de una nota a otra lleva un momento
        m = round(0.022 * SR)
        tono = np.convolve(np.pad(tono, m, mode="edge"), np.hanning(m) / np.hanning(m).sum(), "same")[m:-m]
        nivel = np.convolve(nivel, np.ones(96) / 96, "same")
        t = np.arange(n) / SR
        f = midi(0) * 2 ** ((tono + entra) / 12) * (1 + vibra * np.clip((desde - 0.16) / 0.25, 0, 1) * np.sin(PI2 * 5.3 * t))
        giro = PI2 * np.cumsum(f) / SR
        y = sum(a * np.sin(k * giro) for k, a in enumerate(armonicos, 1) if a)
        # el aire: ruido estrecho alrededor de la nota
        y += aire * np.sin(giro + 0.5) * filtra(self.azar.standard_normal(n), biquad("bajo", 420), vuelta=True) * 9
        angulo = (lado + 1) * np.pi / 4
        self.buses[bus] = (y * nivel)[:, None] * np.array([math.cos(angulo), math.sin(angulo)]) * math.sqrt(2)

    def mezcla(self, mandos: dict[str, tuple], objetivo: float, t60: float) -> tuple[np.ndarray, list[str]]:
        """mandos: bus → (LUFS, envío a la sala, envío al eco, filtros). Suma y masteriza."""
        seco, humedo = np.zeros((self.largo, 2)), np.zeros((self.largo, 2))
        for bus, (nivel, envio, eco, *filtros) in mandos.items():
            x = self.buses[bus]
            if filtros:
                x = filtra(x, *filtros, vuelta=True)
            x = x * 10 ** ((nivel - lufs(x)) / 20)
            if eco:
                paso = round(0.75 * self.negra * SR)
                for vez, cruza in ((1, True), (2, False)):
                    copia = np.roll(x, paso * vez, axis=0) * eco**vez
                    x = x + (copia[:, ::-1] * (0.6, 1.0) if cruza else copia)
            seco += x
            humedo += envio * x
        ir = eco_de_sala(t60, 11)
        cola = np.fft.irfft(np.fft.rfft(humedo, axis=0) * np.fft.rfft(ir, self.largo, axis=0), self.largo, axis=0)
        x = equilibra(filtra(seco + cola, biquad("alto", 34), vuelta=True))
        x = comprime(x)
        ganancia = 10 ** ((objetivo - lufs(x)) / 20)
        for _ in range(3):
            # lo que quita el limitador se devuelve: las tres acaban en la misma sonoridad
            y = limita(x * ganancia, TECHO_MUSICA)
            ganancia *= 10 ** ((objetivo - lufs(y)) / 20)
        return limita(x * ganancia, TECHO_MUSICA), self.choques()


#: el reparto por octavas al que se acercan las tres (dB respecto al total). Carga los medios
#: y agudos porque casi todos lo oirán en el altavoz de un móvil, que apenas da graves.
VARA = {63: -9.0, 125: -7.0, 250: -7.5, 500: -7.0, 1_000: -8.0, 2_000: -10.0, 4_000: -13.5, 8_000: -18.5}
OBJETIVO = -16.0
#: deja margen para lo que el códec sube los picos
TECHO_MUSICA = 10 ** (-2.3 / 20)


def bandas(x: np.ndarray) -> list[float]:
    """Energía de cada octava de VARA respecto a la total, en dB."""
    e = (np.abs(np.fft.rfft(x, axis=0)) ** 2).sum(axis=1)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return [10 * math.log10(e[(f >= c / 2**0.5) & (f < c * 2**0.5)].sum() / e.sum() + 1e-12) for c in VARA]


def equilibra(x: np.ndarray, maximo: float = 7.0) -> np.ndarray:
    """Ecualiza hacia VARA con una curva suave y sin fase, que en un bucle da la vuelta sola."""
    octava = np.log2(np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 20))
    crudo = np.fft.rfft(x, axis=0)
    ganancia = np.zeros(len(VARA))
    y = x
    for _ in range(3):
        ganancia = np.clip(ganancia + np.subtract(list(VARA.values()), bandas(y)), -maximo, maximo)
        curva_db = np.interp(octava, np.log2(list(VARA)), ganancia)
        y = np.fft.irfft(crudo * 10 ** (curva_db / 20)[:, None], len(x), axis=0)
    return y


def comprime(x: np.ndarray, razon: float = 2.2, ataque: float = 0.02, suelta: float = 0.22) -> np.ndarray:
    """Compresor suave de bus. Da dos vueltas al bucle para que la ganancia también empalme."""
    paso = 240
    m = len(x) // paso
    bordes = np.linspace(0, len(x), m + 1).astype(int)
    potencia = np.add.reduceat((filtra(x, biquad("alto", 110), vuelta=True) ** 2).sum(axis=1), bordes[:-1]) / np.diff(bordes)
    nivel = 10 * np.log10(potencia + 1e-9)
    umbral = 10 * math.log10(potencia.mean()) + 1.0
    quiere = np.maximum(0, nivel - umbral) * (1 - 1 / razon)
    sube, baja = math.exp(-paso / SR / ataque), math.exp(-paso / SR / suelta)
    baja_db, actual = np.zeros(m), 0.0
    for _ in range(2):
        for i, q in enumerate(quiere):
            c = sube if q > actual else baja
            actual = q + (actual - q) * c
            baja_db[i] = actual
    centros = (bordes[:-1] + bordes[1:]) / 2
    g = np.interp(np.arange(len(x)), centros, -baja_db, period=len(x))
    return x * 10 ** (g / 20)[:, None]


def limita(x: np.ndarray, techo: float) -> np.ndarray:
    """Limitador con anticipación: baja unos milisegundos antes de cada pico, sin recortar."""
    paso = 48
    m = math.ceil(len(x) / paso)
    pico = np.abs(np.pad(x, ((0, m * paso - len(x)), (0, 0)))).max(axis=1).reshape(m, paso).max(axis=1)
    g = np.minimum(1, techo / np.maximum(pico, 1e-9))
    # mínimo de los vecinos y luego media: la bajada llega entera antes que el pico
    ancho = 5
    minimo = np.min([np.roll(g, d) for d in range(-ancho, ancho + 1)], axis=0)
    suave = np.mean([np.roll(minimo, d) for d in range(-ancho + 1, ancho)], axis=0)
    curva_g = np.interp(np.arange(len(x)), (np.arange(m) + 0.5) * paso, suave, period=m * paso)
    return x * curva_g[:, None]


# ------------------------------------------------------------------ música: instrumentos


@functools.lru_cache(None)
def nailon(n: int, dur: float, brillo: float = 1.0) -> np.ndarray:
    """Cuerda de ukelele: los armónicos agudos mueren antes, y la caja redondea."""
    f = midi(n)
    t = eje(dur + 0.05)
    largo = 1.9 * (262 / f) ** 0.5
    y = np.zeros(len(t))
    for k in range(1, 24):
        fk = k * f * math.sqrt(1 + 0.00012 * k * k)
        if fk > 8_500:
            break
        a = math.sin(math.pi * k * 0.24) / k**0.8 * math.exp(-0.07 * k / brillo)
        y += a * np.sin(PI2 * fk * t) * np.exp(-6.908 * t * (1 + 0.11 * k**1.25) / largo)
    uña = toque(np.random.default_rng(n), 2_600, 0.9, 0.007)
    y[: len(uña)] += 0.08 * brillo * uña[: len(y)]
    y = filtra(y, biquad("campana", 420, 1.0, 2), biquad("campana", 2_300, 0.7, 4), biquad("alto", 170))
    return y * np.minimum(1, t / 0.0012) * np.clip((t[-1] - t) / 0.05, 0, 1)


@functools.lru_cache(None)
def bajo(n: int, dur: float, brillo: float = 1.0) -> np.ndarray:
    """Contrabajo pulsado. Lleva armónicos de sobra para que se siga en el altavoz de un móvil."""
    f = midi(n)
    t = eje(dur + 0.06)
    y = np.zeros(len(t))
    for k in range(1, 15):
        a = math.sin(math.pi * k * 0.31) / k**0.75 * math.exp(-0.10 * k / brillo)
        y += a * np.sin(PI2 * k * f * t * (1 + 0.004 * np.exp(-t / 0.03))) * np.exp(-6.908 * t * (1 + 0.20 * k) / 2.1)
    dedo = toque(np.random.default_rng(n), 900, 0.8, 0.012)
    y[: len(dedo)] += 0.10 * dedo[: len(y)]
    return np.tanh(1.2 * y) * np.minimum(1, t / 0.004) * np.clip((t[-1] - t) / 0.06, 0, 1)


@functools.lru_cache(None)
def lamina(n: int, dur: float, golpe: float = 1.0) -> np.ndarray:
    return marimba(midi(n), dur * (440 / midi(n)) ** 0.35, golpe)


@functools.lru_cache(None)
def pianito(n: int, dur: float = 0.9) -> np.ndarray:
    """Piano de juguete: varillas de metal, con más golpe que cola."""
    f = midi(n)
    y = modos(f, dur, [(1, 1, dur), (2.01, 0.45, dur * 0.6), (3.02, 0.34, dur * 0.4), (5.7, 0.2, dur * 0.16), (8.3, 0.09, dur * 0.08)], 0.0012)
    tecla = toque(np.random.default_rng(n), 1_700, 1.2, 0.012)
    y[: len(tecla)] += 0.10 * tecla
    return y


@functools.lru_cache(None)
def campana_musica(n: int, dur: float = 1.1) -> np.ndarray:
    return campanilla(midi(n), dur, 0.7)


@functools.lru_cache(None)
def colchon(acorde: tuple[int, ...], dur: float, sube: float = 0.35) -> np.ndarray:
    """Acorde tenido, cálido, con cada lado desafinado un pelo para que respire."""
    t = eje(dur + 0.5)
    env = np.sin(np.pi / 2 * np.clip(t / sube, 0, 1)) ** 2 * np.sin(np.pi / 2 * np.clip((t[-1] - t) / 0.6, 0, 1)) ** 2
    lados = []
    for lado in (-1, 1):
        y = np.zeros(len(t))
        for i, n in enumerate(acorde):
            f = midi(n) * (1 + lado * 0.0018 + 0.0012 * np.sin(PI2 * (0.31 + 0.07 * i) * t + i * 2 + lado))
            y += osc(f, len(t), [1, 0.42, 0.26, 0.13, 0.08, 0.05, 0.03], fase=i * 1.7 + lado)
        lados.append(y * env)
    return np.column_stack(lados)


@functools.lru_cache(None)
def clavecin(n: int, dur: float) -> np.ndarray:
    """Clavecín: cuerda pinzada junto al puente, brillante y con el «clac» de soltar la tecla."""
    f = midi(n)
    t = eje(dur + 0.05)
    y = np.zeros(len(t))
    for k in range(1, 34):
        fk = k * f * math.sqrt(1 + 0.00006 * k * k)
        if fk > 8_000:
            break
        y += math.sin(math.pi * k * 0.13) / k**0.55 * np.sin(PI2 * fk * t) * np.exp(-6.908 * t * (1 + 0.05 * k) / (2.0 * (262 / f) ** 0.4))
    y = filtra(y, biquad("alto", 180), biquad("agudos", 3_500, 0.7, -5))
    return y * np.minimum(1, t / 0.0008) * np.clip((t[-1] - t) / 0.05, 0, 1)


@functools.lru_cache(None)
def pizzicato(n: int, dur: float = 0.3) -> np.ndarray:
    f = midi(n)
    lista = [(k, math.sin(math.pi * k * 0.2) / k**0.8 * math.exp(-0.1 * k), dur / (1 + 0.18 * k)) for k in range(1, 16)]
    y = modos(f, dur, lista, 0.0015)
    return filtra(y, biquad("campana", 300, 1.1, 5), biquad("campana", 750, 1.2, 3))


@functools.lru_cache(None)
def fanfarria(acorde: tuple[int, ...], dur: float) -> np.ndarray:
    return sum(metal(midi(n), dur, 0.014, 0.9) for n in acorde)


@functools.lru_cache(None)
def percusion(cual: str, variante: int) -> np.ndarray:
    """Percusión de casa. Cuatro variantes de cada una, para que no se repita el mismo golpe."""
    r = azar(f"{cual}{variante}")
    if cual == "bombo":
        return mezcla(0.28, (0, bombo(150, 58, 0.24, 0.02), 1), (0, toque(r, 1_100, 0.8, 0.008), 0.18))
    if cual == "bombo_fuerte":
        return mezcla(0.24, (0, bombo(220, 62, 0.2, 0.018), 1), (0, toque(r, 2_400, 0.8, 0.007), 0.4))
    if cual == "dedos":
        f = r.uniform(1_750, 1_950)
        chasca = modos(f, 0.1, [(1, 1, 0.05), (1.6, 0.6, 0.03), (2.4, 0.3, 0.02)], 0.0006)
        return mezcla(0.12, (0, toque(r, 1_300, 1.2, 0.01), 0.35), (0.008, chasca, 0.7), (0.008, toque(r, 2_300, 1.0, 0.035), 0.8))
    if cual == "palmas":
        capas = [(d + r.uniform(0, 0.002), toque(r, r.uniform(1_000, 1_500), 0.9, 0.016), a) for d, a in ((0, 0.6), (0.010, 0.7), (0.021, 0.8))]
        return mezcla(0.2, *capas, (0.03, toque(r, 1_250, 0.8, 0.11), 1))
    if cual == "maraca":
        t = eje(0.075)
        return filtra(r.standard_normal(len(t)), biquad("banda", 5_600, 0.9), biquad("alto", 3_500)) * np.sin(np.pi * np.clip(t / 0.075, 0, 1)) ** 1.6
    if cual == "charles":
        t = eje(0.06)
        return filtra(r.standard_normal(len(t)) * perc(t, 0.0008, 0.05), biquad("alto", 6_500), biquad("bajo", 11_000))
    if cual == "escobilla":
        t = eje(0.2)
        aire = filtra(r.standard_normal(len(t)) * perc(t, 0.004, 0.17), biquad("banda", 2_600, 0.5), biquad("alto", 500))
        return mezcla(0.2, (0, aire, 0.8), (0, modos(185, 0.12, [(1, 1, 0.09), (1.6, 0.5, 0.06)]), 0.5))
    if cual == "caja":
        t = eje(0.2)
        bordon = filtra(r.standard_normal(len(t)) * perc(t, 0.001, 0.16), biquad("banda", 2_300, 0.45), biquad("bajo", 6_500))
        return mezcla(0.2, (0, bordon, 1.1), (0, modos(196, 0.14, [(1, 1, 0.11), (1.65, 0.6, 0.07)], 0.001), 0.8))
    if cual == "pandero":
        t = eje(0.2)
        y = sum(np.sin(PI2 * r.uniform(5_000, 9_000) * t + r.uniform(0, 6)) for _ in range(14))
        return y * perc(t, 0.002, 0.13) * (0.7 + 0.3 * np.sin(PI2 * 27 * t))
    if cual == "madera":
        return modos(r.uniform(870, 890), 0.09, [(1, 1, 0.06), (1.51, 0.5, 0.035), (2.7, 0.3, 0.015)], 0.0006)
    if cual == "madera_aguda":
        return modos(r.uniform(1_165, 1_185), 0.08, [(1, 1, 0.05), (1.51, 0.5, 0.03), (2.7, 0.3, 0.015)], 0.0006)
    if cual == "timbal":
        return mezcla(0.32, (0, bombo(190, 118, 0.28, 0.04), 1), (0, toque(r, 900, 0.7, 0.02), 0.3))
    if cual == "timbal_grave":
        return mezcla(0.36, (0, bombo(140, 82, 0.32, 0.04), 1), (0, toque(r, 700, 0.7, 0.02), 0.3))
    if cual == "plato":
        t = eje(1.1)
        aire = filtra(r.standard_normal((len(t), 2)), biquad("alto", 3_800), biquad("bajo", 8_500))
        return aire * perc(t, 0.003, 1.0)[:, None]
    raise KeyError(cual)


def toca(tema: Tema, cual: str, pulso: float, fuerza: float = 1.0, lado: float = 0.0, bus: str | None = None):
    tema.pon(bus or cual, pulso, percusion(cual, int(tema.azar.integers(4))), fuerza, lado)


def segunda_voz(melodia: list, acordes: list) -> list:
    """Debajo de cada nota, la del acorde que quede más cerca a partir de una tercera."""
    salida = []
    for pulso, dur, n in melodia:
        clases = {x % 12 for x in acordes[int(pulso // 2) % len(acordes)]}
        salida.append((pulso, dur, next(m for m in range(n - 3, n - 13, -1) if m % 12 in clases)))
    return salida


# ------------------------------------------------------------------ música: Spin Tops

#: acorde → (bajo, quinta, cuatro cuerdas del ukelele, colchón)
CAMPO = {
    "C": (36, 43, (67, 60, 64, 72), (55, 60, 64, 67)),
    "C/E": (40, 43, (67, 60, 64, 72), (55, 60, 64, 67)),
    "C/G": (43, 36, (67, 60, 64, 72), (55, 60, 64, 67)),
    "G/B": (35, 43, (67, 62, 67, 71), (55, 59, 62, 67)),
    "Am7": (33, 40, (67, 60, 64, 69), (55, 60, 64, 69)),
    "Em7": (40, 35, (67, 62, 64, 71), (55, 59, 62, 64)),
    "F": (41, 36, (69, 60, 65, 69), (57, 60, 65, 69)),
    "Fm6": (41, 36, (68, 62, 65, 72), (56, 60, 62, 65)),
    "Dm7": (38, 45, (69, 62, 65, 72), (57, 60, 62, 65)),
    "D7": (38, 45, (69, 62, 66, 72), (57, 60, 62, 66)),
    "Gsus": (43, 38, (67, 62, 67, 72), (55, 60, 62, 67)),
    "G7": (43, 38, (67, 62, 65, 71), (55, 59, 62, 65)),
}


#: realce de los medios-agudos en las voces que llevan la música: el que las hace oírse en un móvil
PRESENCIA = biquad("agudos", 1_900, 0.7, 7)


def musica_campo() -> tuple[np.ndarray, list[str]]:
    """Ukelele, silbido y palmas al sol. Do mayor, 36 compases: entrada, A, A', puente, A''."""
    armonia = "C F C G7 " + "C G/B Am7 Em7 F C/E Dm7 G7 " + "C G/B Am7 Em7 F Fm6 C/G+G7 C "
    armonia += "Am7 Em7 F C Am7 D7 Gsus G7 " + "C G/B Am7 Em7 F Fm6 C/G+G7 C+G7"
    tema = Tema("campo", 104, armonia, CAMPO, swing=0.58)
    medios = tema.medios
    A = """g4 c5 d5 e5:2 g5:2 . | d5:2 . b4 d5:3 . | c5 e5 g5 a5:2 g5:2 . | e5:2 . d5 e5:3 .
         | f5 a5 . a5 g5 f5 a5:2 | g5:2 . e5 c5:3 . | d5 f5 . f5 a5 f5 d5:2 | f5 d5 b4 d5:2 g4:2 ."""
    B = """g4 c5 d5 e5:2 g5:2 . | d5:2 . b4 d5:3 . | c5 e5 g5 a5:2 g5:2 . | e5:2 . g5 b5:3 .
         | c6 a5 . a5 g5 f5 a5:2 | ab5:2 . f5 d5:3 . | g5 e5 . e5 d5 c5 d5:2 | c5:4 . . . ."""
    calla = ".:8 | .:8 | .:8 | .:8"
    silbido = tema.canta(f"{calla} | {A} | {B} | {calla} | e5:3 c5 e5:3 . | f#5:3 d5 f#5:3 . | g5:3 c5 d5:3 . | f5 e5 d5 b4:2 g4:2 . | {B}")
    tema.linea("silbido", silbido, [1, 0.16, 0.09, 0.03], aire=0.05)
    # un metalófono bajito dobla el silbido una octava arriba: lo dibuja en un altavoz pequeño
    for p, dur, n in silbido:
        tema.pon("brillo", p, campana_musica(n + 12, 0.5), 1 if p % 1 == 0 else 0.7, 0.3)
    final = [x for x in silbido if x[0] >= 112]
    voces = [m[3] for m in medios]
    coro = segunda_voz(final, voces)
    tema.voces += coro
    tema.linea("coro", coro, [1, 0.18, 0.07, 0.02], aire=0.03, lado=-0.3)

    for medio, (raiz, quinta, cuerdas, acorde) in enumerate(medios):
        p = medio * 2
        compas = medio // 2
        puente = 20 <= compas < 24
        # ukelele: rasgueo isleño (abajo, abajo-arriba, ‑arriba, abajo-arriba) o punteado en el puente
        if puente:
            for i, cual in enumerate((0, 2, 3, 1) if medio % 2 == 0 else (2, 3, 2, 1)):
                tema.pon("ukelele", p + i / 2, nailon(cuerdas[cual], tema.dura(p + i / 2, 1), 1.2), 0.9 - 0.1 * (i % 2), -0.25)
        else:
            golpes = ((0, 1, 1.0, "abajo"), (1, 0.5, 0.72, "abajo"), (1.5, 1, 0.5, "arriba")) if medio % 2 == 0 else ((0.5, 0.5, 0.6, "arriba"), (1, 0.5, 0.9, "abajo"), (1.5, 0.5, 0.5, "arriba"))
            for cuando, dur, fuerza, mano in golpes:
                orden = cuerdas if mano == "abajo" else cuerdas[:0:-1]
                for i, n in enumerate(orden):
                    tema.pon("ukelele", p + cuando, nailon(n, tema.dura(p + cuando, dur), 0.85 + 0.3 * fuerza), fuerza * (1 - 0.07 * i), -0.25, i * 0.011)
        # contrabajo: raíz y quinta, con un paso hacia el acorde que viene
        cambia = medios[(medio + 1) % len(medios)][0]
        if puente:
            if medio % 2 == 0:
                tema.pon("bajo", p, bajo(raiz, tema.dura(p, 3.6)), 0.95)
        elif medio % 2 == 0 or medios[medio - 1][0] != raiz:
            tema.pon("bajo", p, bajo(raiz, tema.dura(p, 1.4)), 1)
            tema.pon("bajo", p + 1.5, bajo(quinta, tema.dura(p + 1.5, 0.45)), 0.65)
        else:
            tema.pon("bajo", p, bajo(quinta if quinta < raiz else raiz, tema.dura(p, 0.95)), 0.9)
            paso = cambia + (1 if cambia < raiz else -1) * (2 if compas % 2 else 1) if cambia != raiz else quinta
            tema.pon("bajo", p + 1.5, bajo(paso if compas % 2 else quinta, tema.dura(p + 1.5, 0.45)), 0.6)
        if compas >= 20:
            tema.pon("colchon", p, colchon(acorde, tema.dura(p, 2)), 1.0 if puente or compas >= 28 else 0.8)

    # campanitas: saludan en la entrada y contestan al silbido en los huecos
    campanas = "g5:2 c6 . e6:2 . . | .:2 a5 c6 . f6:2 . | g5:2 c6 . e6:2 . . | .:2 b5 d6 f6 d6 b5:2"
    contesta = ".:8 | .:5 g6 . d6 | .:8 | .:6 b5 e6 | .:8 | .:6 d6 f6 | .:8 | .:8"
    remata = ".:8 | .:5 g6 . d6 | .:8 | .:8 | .:8 | .:6 d6 f6 | .:8 | .:2 g5 c6 d6 g6:3"
    vacio = " | ".join([".:8"] * 8)
    for p, dur, n in tema.canta(f"{campanas} | {vacio} | {contesta} | {vacio} | {remata}"):
        tema.pon("campanas", p, campana_musica(n), 0.8, 0.35)
    # el puente lo canta la marimba
    canto = """a4 c5 e5 g5 e5 c5 e5:2 | g4 b4 d5 g5 d5 b4 d5:2 | f4 a4 c5 f5 c5 a4 c5:2 | e4 g4 c5 e5 d5 c5 g4:2
             | .:4 a4 c5 e5 a5 | .:4 a4 c5 f#5 a5 | .:4 g4 c5 d5 g5 | .:8"""
    for p, dur, n in tema.canta(canto, 80):
        tema.pon("marimba", p, lamina(n, 0.8), 1 if p % 1 == 0 else 0.8, 0.2)
        tema.pon("marimba", p, lamina(n - 12, 0.8, 0.6), 0.45, 0.1)

    for compas in range(36):
        p = compas * 4
        puente, lleno = 20 <= compas < 24, compas >= 28 or 12 <= compas < 20
        for i in range(8):
            toca(tema, "maraca", p + i / 2, (0.55, 1.0)[i % 2] * (0.8 if puente else 1), 0.4)
        if not puente and compas != 3:
            toca(tema, "bombo", p, 1)
            toca(tema, "bombo", p + 2, 0.8)
            if compas % 2:
                toca(tema, "bombo", p + 2.5, 0.5)
        if compas >= 2 and not puente:
            for tiempo in (1, 3):
                toca(tema, "dedos", p + tiempo, 1, -0.35)
                if lleno:
                    toca(tema, "palmas", p + tiempo, 1 if compas >= 28 else 0.6, 0.15)
        if compas >= 28:
            for i in (0.5, 1.5, 2.5, 3.5):
                toca(tema, "pandero", p + i, 0.8, 0.5)
        if compas % 8 == 3 or compas == 35:
            # «toc, toc-toc» para avisar de que empieza otra parte
            for cuando, cual in ((2.5, "madera"), (3, "madera_aguda"), (3.5, "madera")):
                toca(tema, cual, p + cuando, 0.9, -0.2, "madera")
        elif puente or compas < 4:
            toca(tema, "madera", p + 1.5, 0.6, -0.2, "madera")
            toca(tema, "madera_aguda", p + 3, 0.6, -0.2, "madera")
    return tema.mezcla(
        {
            "silbido": (-19.5, 0.20, 0.13, PRESENCIA),
            "brillo": (-28, 0.22, 0),
            "coro": (-27, 0.25, 0),
            "ukelele": (-22, 0.10, 0, PRESENCIA, biquad("campana", 3_200, 0.8, 4)),
            "bajo": (-22, 0.02, 0),
            "marimba": (-21.5, 0.16, 0.12, PRESENCIA),
            "campanas": (-27.5, 0.30, 0.16),
            "colchon": (-31, 0.25, 0, biquad("bajo", 2_200)),
            "bombo": (-25, 0.02, 0),
            "dedos": (-27.5, 0.16, 0),
            "palmas": (-29, 0.18, 0),
            "maraca": (-36, 0.06, 0),
            "pandero": (-37, 0.12, 0),
            "madera": (-31, 0.15, 0),
        },
        OBJETIVO,
        1.3,
    )


# ------------------------------------------------------------------ música: Toy Car Loop

#: acorde → (bajo, quinta, láminas, colchón)
PISTA = {
    "G6": (43, 38, (62, 67, 71, 76), (55, 59, 62, 64)),
    "G/D": (38, 43, (62, 67, 71, 74), (55, 59, 62, 67)),
    "Em7": (40, 35, (64, 67, 71, 74), (55, 59, 62, 64)),
    "C7M": (36, 43, (64, 67, 71, 76), (55, 59, 64, 67)),
    "D7": (38, 33, (62, 66, 69, 72), (54, 57, 60, 62)),
    "E7": (40, 35, (64, 68, 71, 74), (56, 59, 62, 64)),
    "Am7": (45, 40, (64, 67, 69, 72), (55, 57, 60, 64)),
    "A7": (45, 40, (64, 67, 69, 73), (55, 57, 61, 64)),
    "Bm7": (35, 42, (62, 66, 69, 74), (54, 57, 59, 62)),
    "G7": (43, 38, (62, 65, 71, 74), (53, 55, 59, 62)),
    "C#o": (37, 43, (64, 67, 70, 73), (55, 58, 61, 64)),
}


def musica_pista() -> tuple[np.ndarray, list[str]]:
    """Piano de juguete y marimba sobre ruedas. Sol mayor, 40 compases: entrada, A, A', B, puente, A''."""
    armonia = "G6 G6 C7M D7 " + "G6 Em7 C7M D7 G6 E7 Am7 D7 " + "G6 Em7 C7M D7 G6 E7 A7+D7 G6 "
    armonia += "C7M D7 Bm7 Em7 Am7 D7 G6 G7 " + "C7M C#o G/D D7 " + "G6 Em7 C7M D7 G6 E7 A7+D7 G6"
    tema = Tema("pista", 120, armonia, PISTA, swing=0.55, rejilla=0.5)
    medios = tema.medios
    A = """d5 g5 . g5 b5 a5 g5:2 | e5 g5 . g5 a5 g5 e5:2 | e5 g5 . c6 b5 g5 e5 g5 | a5:3 f#5 a5:2 . .
         | b5 b5 . a5 g5 a5 b5:2 | g#5:2 . e5 g#5:2 b5:2 | c6 b5 a5 . e5 a5 c6:2 | c6 a5 f#5 d5:2 . . ."""
    B = """d5 g5 . g5 b5 a5 g5:2 | e5 g5 . g5 a5 g5 e5:2 | e5 g5 . c6 b5 g5 e5 g5 | a5:2 f#5 a5 d6:2 . .
         | b5 b5 . a5 g5 a5 b5:2 | d6:2 . b5 g#5:3 . | c#6 b5 a5 c#6 c6 b5 a5 f#5 | g5:3 d5 g5:2 . ."""
    calla = " | ".join([".:8"] * 4)
    pianito_dice = tema.canta(
        f".:8 | .:4 g5 b5 d6:2 | .:8 | .:4 d5 e5 f#5 a5 | {A} | {B}"
        f" | .:4 g5 b5 e6:2 | .:4 a5 c6 f#6:2 | .:4 f#5 a5 d6:2 | .:4 e5 g5 b5:2 | .:8 | .:4 a5 c6 d6:2 | .:8 | .:4 g5 b5 d6 f6"
        f" | {calla} | {B}"
    )
    for p, _, n in pianito_dice:
        lead = 16 <= p < 80 or p >= 128
        tema.pon("pianito", p, pianito(n), 1.0 if lead else 0.6, 0.1)
        if lead:
            tema.pon("doble", p, lamina(n - 12, 0.7, 0.8), 1, -0.1)
    canta = """e5:3 g5 b5:3 . | a5:3 f#5 a5:3 . | d5:3 f#5 a5:3 . | g5:3 e5 g5:3 .
             | c5 e5 g5 a5:3 g5:2 | f#5:3 a5 c6:3 . | b5:2 a5 g5:3 d5:2 | f5:5 . . ."""
    flauta = tema.canta(canta, 80)
    tema.linea("flauta", flauta, [1, 0.32, 0.2, 0.11, 0.06], aire=0.06, vibra=0.005, lado=-0.1)
    final = [x for x in pianito_dice if x[0] >= 128]
    coro = segunda_voz(final, [m[3] for m in medios])
    tema.voces += coro
    tema.linea("coro", coro, [1, 0.25, 0.1, 0.03], aire=0.04, lado=-0.3)

    for medio, (raiz, quinta, laminas, acorde) in enumerate(medios):
        p, compas = medio * 2, medio // 2
        canto, puente = 20 <= compas < 28, 28 <= compas < 32
        # marimba: tres-tres-dos, el traqueteo de las ruedas
        if not puente:
            for i, (cuando, cual) in enumerate(((0, 0), (0.75, 2), (1.5, 1)) if medio % 2 == 0 else ((0, 3), (0.75, 1), (1.5, 2))):
                tema.pon("marimba", p + cuando, lamina(laminas[cual], 0.55, 1.2), 1 - 0.12 * i, 0.3)
            # y un pellizco a contratiempo
            for cuando in (0.5, 1.5):
                for n in laminas[1:3]:
                    tema.pon("pizzicato", p + cuando, pizzicato(n, 0.24), 0.9 if cuando < 1 else 0.7, -0.35)
        siguiente = medios[(medio + 1) % len(medios)][0]
        if puente:
            tema.pon("bajo", p, bajo(raiz if medio % 2 == 0 else quinta, tema.dura(p, 1.7)), 0.9)
        elif medio % 2 == 0:
            tema.pon("bajo", p, bajo(raiz, tema.dura(p, 0.8), 1.2), 1)
            tema.pon("bajo", p + 1.5, bajo(raiz, tema.dura(p + 1.5, 0.35), 1.2), 0.7)
        else:
            tema.pon("bajo", p, bajo(quinta if medios[medio - 1][0] == raiz else raiz, tema.dura(p, 0.8), 1.2), 0.9)
            llega = siguiente + (2 if siguiente < raiz else -1) if siguiente != raiz else quinta
            tema.pon("bajo", p + 1.5, bajo(llega, tema.dura(p + 1.5, 0.35), 1.2), 0.65)
        if compas >= 20:
            tema.pon("colchon", p, colchon(acorde, tema.dura(p, 2)), 1.0 if canto or puente else 0.7)

    corre = "c5 e5 g5 b5 c6 b5 g5 e5 | c#5 e5 g5 bb5 c#6 bb5 g5 e5 | d5 g5 b5 d6 b5 g5 d5 b4 | d5 f#5 a5 c6 a5 f#5 d5 ."
    for p, _, n in tema.canta(corre, 112):
        tema.pon("doble", p, lamina(n, 0.7), 0.9 if p % 1 else 1.1, 0.1)
        tema.pon("doble", p, lamina(n - 12, 0.7), 0.5, -0.1)

    for compas in range(40):
        p = compas * 4
        canto, puente = 20 <= compas < 28, 28 <= compas < 32
        for i in range(16):
            fuerza = (1.0, 0.35, 0.7, 0.45)[i % 4] * (0.7 if puente else 1)
            toca(tema, "maraca", p + i / 4, fuerza, 0.45)
        if not puente:
            for cuando, fuerza in ((0, 1), (1.75, 0.45), (2, 0.85)) if compas % 2 == 0 else ((0, 1), (2, 0.85), (2.75, 0.6)):
                toca(tema, "bombo", p + cuando, fuerza)
            if compas >= 2:
                for tiempo in (1, 3):
                    toca(tema, "dedos", p + tiempo, 1, -0.3)
                    if compas >= 32 or 12 <= compas < 20:
                        toca(tema, "palmas", p + tiempo, 1 if compas >= 32 else 0.6, 0.15)
            for i in (0.5, 1.5, 2.5, 3.5):
                if compas >= 4:
                    toca(tema, "charles", p + i, 0.8 if canto else 1, 0.25)
        # tic-tac de madera, como un reloj de juguete
        if compas < 4 or canto or puente:
            for cuando, cual, fuerza in ((0.75, "madera", 0.7), (1.5, "madera_aguda", 1), (2.75, "madera", 0.7), (3.5, "madera_aguda", 0.8)):
                toca(tema, cual, p + cuando, fuerza, -0.25, "madera")
        if compas == 31:
            for i in range(8):
                toca(tema, "escobilla", p + 2 + i / 4, 0.25 + 0.1 * i, 0.0)
        elif compas % 8 == 3 or compas == 39:
            for cuando in (3, 3.25, 3.5):
                toca(tema, "escobilla", p + cuando, 0.7 + cuando / 10, 0.0)
    return tema.mezcla(
        {
            "pianito": (-20, 0.16, 0.10, PRESENCIA),
            "doble": (-23.5, 0.12, 0, PRESENCIA),
            "flauta": (-20, 0.22, 0.12, PRESENCIA),
            "coro": (-28.5, 0.25, 0),
            "marimba": (-24.5, 0.12, 0, PRESENCIA),
            "pizzicato": (-27, 0.12, 0, PRESENCIA),
            "bajo": (-21.5, 0.02, 0),
            "colchon": (-31, 0.25, 0, biquad("bajo", 2_200)),
            "bombo": (-24, 0.02, 0),
            "dedos": (-27, 0.14, 0),
            "palmas": (-29, 0.16, 0),
            "maraca": (-35, 0.05, 0),
            "charles": (-33, 0.05, 0),
            "madera": (-32, 0.15, 0),
            "escobilla": (-30, 0.12, 0),
        },
        OBJETIVO,
        1.0,
    )


# ------------------------------------------------------------------ música: Nyx (los dos juegos)

#: acorde → (bajo, notas del golpe de metal)
NYX = {
    "Am": (33, (57, 60, 64)),
    "F": (41, (57, 60, 65)),
    "E7": (40, (56, 59, 62, 64)),
    "Dm": (38, (57, 62, 65)),
    "F7": (41, (57, 60, 63, 65)),
    "G": (43, (59, 62, 67)),
    "G#o": (44, (59, 62, 65, 68)),
    "C": (36, (55, 60, 64)),
}


@functools.lru_cache(None)
def bajo_sierra(n: int, dur: float) -> np.ndarray:
    t = eje(dur + 0.03)
    y = osc(midi(n), len(t), SIERRA[:22]) + 0.5 * osc(midi(n) * 1.004, len(t), SIERRA[:22])
    y = filtra(y, biquad("bajo", 900, 0.9)) * (0.35 + 0.65 * np.exp(-t / 0.09))
    return np.tanh(0.9 * y) * np.minimum(1, t / 0.003) * np.clip((t[-1] - t) / 0.03, 0, 1)


@functools.lru_cache(None)
def musica_nyx() -> tuple[np.ndarray, list[str]]:
    """Clavecín travieso y tambores. La menor, 44 compases: A, B, el ratón, sigilo, A' y subida."""
    armonia = "Am Am F E7 Am Am F7+E7 Am " + "Dm Am E7 Am Dm Am F7 E7 " + "C G Am E7 C G F E7 "
    armonia += "Am Am Am Am Dm Dm E7 E7 " + "Am Am F E7 Am Am F7+E7 Am " + "F G G#o E7"
    tema = Tema("nyx", 150, armonia, NYX)
    A = """a4 . a4 c5 e5 . d#5 e5 | e5 f5 e5 d#5 c5 . a4 . | f4 . f4 a4 c5 . b4 c5 | d5 c5 b4 c5 g#4 . e4 .
         | a4 . a4 c5 e5 . d#5 e5 | a5 g#5 g5 f#5 e5 . f5 e5 | f5 d#5 a4 d#5 e5 d5 b4 g#4 | a4 . e4 . a4 . . ."""
    arpegio = """d4 f4 a4 d5 a4 f4 a4 f4 | c4 e4 a4 c5 a4 e4 a4 e4 | b3 e4 g#4 d5 b4 g#4 e4 g#4 | c4 e4 a4 c5 a4 e4 c4 e4
               | d4 f4 a4 d5 a4 f4 a4 f4 | c4 e4 a4 c5 a4 e4 a4 e4 | c4 eb4 f4 a4 c5 a4 f4 eb4 | b3 d4 e4 g#4 b4 g#4 e4 d4"""
    # el juego del ratón: a saltitos y en mayor, para soltar un momento la tensión
    raton = """e5 . g5 . c6 . g5 . | d5 . g5 . b5 . g5 . | c5 e5 a5 . e5 . c6 . | b5 . g#5 . e5:2 . .
             | e5 . g5 . c6 . e6 . | d6 . b5 . g5 . d5 . | f5 a5 c6 . a5 f5 e5 f5 | e5 . g#5 b5 e6 . . ."""
    sigilo = """.:6 e6 d#6 | e6 . . . .:4 | .:6 d#6 e6 | c6 . a5 . .:4
              | .:6 a5 g#5 | a5 . . . .:4 | .:6 g#5 a5 | b5 . d6 . .:4"""
    sube = "a4 c5 f5 a5 f5 a5 c6 a5 | b4 d5 g5 b5 g5 b5 d6 b5 | b4 d5 f5 g#5 b5 g#5 d6 b5 | e5 g#5 b5 d6 e6 d6 b5 g#5"
    for p, dur, n in tema.canta(f"{A} | {arpegio} | {raton} | {sigilo} | {A} | {sube}"):
        compas = int(p // 4)
        fuerza = 0.65 if 8 <= compas < 16 else 0.8 if 24 <= compas < 32 else 1
        tema.pon("clavecin", p, clavecin(n, tema.dura(p, dur) * 0.92), fuerza, 0.2)
        if compas < 8 or compas >= 32:
            tema.pon("pizzicato", p, pizzicato(n - 12, 0.26), 1, -0.3)
    canto = """d5:2 f5 a5:3 g#5 a5 | e5:2 a5 c6:3 b5 a5 | g#5:2 b5 d6:2 c6 b5 g#5 | a5:2 e5 c5:2 . . .
             | d5:2 f5 a5:3 a#5 a5 | e5:2 a5 c6:3 d6 c6 | a5 c6 . d6 d#6 c6 a5 f5 | e5 g#5 b5 d6 e6:2 . ."""
    contesta = "e5:4 g5:4 | d5:4 g5:4 | f5:4 a5:4 | g#5:4 b5:4"
    # en la vuelta del tema, una segunda melodía larga por encima
    encima = "e5:4 c5:4 | e5:8 | f5:4 a5:4 | g#5:4 b4:4 | e5:4 a5:4 | c6:4 a5:4 | d#5:4 g#5:4 | a5:6 . ."
    linea = tema.canta(canto, 32) + tema.canta(contesta, 80) + tema.canta(encima, 128)
    tema.linea("canto", linea, [1, 0.16, 0.46, 0.10, 0.24, 0.06, 0.12, 0.03, 0.06], aire=0.05, vibra=0.008)
    # el paso de puntillas del sigilo
    paso = """a3 . bb3 . a3 . g#3 . | a3 . b3 . c4 . bb3 . | a3 . bb3 . a3 . g#3 . | a3 . b3 . c4 . bb3 .
            | d3 . eb3 . d3 . c#3 . | d3 . f3 . a3 . f3 . | e3 . f3 . e3 . d3 . | e3 . g#3 . b3 . d4 ."""
    for p, dur, n in tema.canta(paso, 96):
        for octava in (0, 12):
            tema.pon("pizzicato", p, pizzicato(n + octava, 0.34), 1.5 - octava / 30, -0.2 + octava / 40)

    for medio, (raiz, golpe) in enumerate(tema.medios):
        p, compas = medio * 2, medio // 2
        if 24 <= compas < 32:
            continue
        for i in range(0, 4, 2 if 16 <= compas < 24 else 1):
            n = raiz + (12 if i == 3 and medio % 2 else 0)
            tema.pon("bajo", p + i / 2, bajo_sierra(n, tema.dura(p + i / 2, 0.36)), 1 if i % 2 == 0 else 0.75)
        if compas >= 40:
            for cuando in (0, 1.5) if medio % 2 == 0 else (1,):
                tema.pon("metal", p + cuando, fanfarria(golpe, 0.2), 1, 0.1)
        elif compas % 4 == 3 and medio % 2:
            for cuando in (0, 0.5):
                tema.pon("metal", p + cuando, fanfarria(golpe, 0.16), 1, 0.1)
        elif (8 <= compas < 16 or 32 <= compas < 40) and medio % 2 == 0:
            tema.pon("metal", p, fanfarria(golpe, 0.24), 0.7, 0.1)

    for compas in range(tema.compases):
        p = compas * 4
        if 24 <= compas < 32:
            # sigilo: un reloj, y el corazón debajo
            for i in range(8):
                toca(tema, "madera_aguda" if i % 2 == 0 else "madera", p + i / 2, 0.9 if i % 2 == 0 else 0.6, -0.3 if i % 2 else 0.3, "madera")
            for cuando in (0, 0.5):
                toca(tema, "timbal_grave", p + cuando, 0.8, 0, "timbales")
            if compas >= 28:
                for tiempo in (1, 3):
                    toca(tema, "dedos", p + tiempo, 1, -0.3)
            if compas == 31:
                for i in range(8):
                    toca(tema, "caja", p + 2 + i / 4, 0.2 + 0.1 * i, 0)
            continue
        raton_dentro = 16 <= compas < 24
        for tiempo in (0, 2) if raton_dentro else range(4):
            toca(tema, "bombo_fuerte", p + tiempo, 1 if tiempo % 2 == 0 else 0.8, 0, "bombo")
        for i in range(16):
            toca(tema, "maraca", p + i / 4, (1, 0.4, 0.7, 0.4)[i % 4], 0.4)
        redobla = compas % 8 == 7 and compas < 40 or compas == tema.compases - 1
        for cuando in (1,) if redobla else (1, 3):
            toca(tema, "dedos" if raton_dentro else "caja", p + cuando, 1, 0)
        if redobla:
            for i, cual in enumerate(("caja", "caja", "timbal", "timbal", "timbal_grave", "timbal_grave", "timbal_grave", "caja")):
                toca(tema, cual, p + 2 + i / 4, 0.75 + 0.04 * i, 0.4 - 0.1 * i, "caja" if cual == "caja" else "timbales")
        elif compas % 2:
            toca(tema, "caja", p + 3.75, 0.4, 0)
        if compas in (0, 8, 16, 32, 40):
            toca(tema, "plato", p, 1, 0)
    return tema.mezcla(
        {
            "clavecin": (-20.5, 0.12, 0.06),
            "pizzicato": (-25, 0.12, 0),
            "canto": (-20, 0.16, 0.10),
            "bajo": (-21, 0.02, 0),
            "metal": (-24, 0.16, 0),
            "bombo": (-21.5, 0.02, 0),
            "caja": (-23.5, 0.10, 0),
            "timbales": (-25, 0.10, 0),
            "dedos": (-27, 0.14, 0),
            "maraca": (-34, 0.05, 0),
            "madera": (-28, 0.15, 0),
            "plato": (-31, 0.10, 0),
        },
        OBJETIVO,
        0.9,
    )


# ------------------------------------------------------------------ archivos


def ffmpeg() -> str:
    ruta = shutil.which("ffmpeg")
    if not ruta:
        import imageio_ffmpeg

        ruta = imageio_ffmpeg.get_ffmpeg_exe()
    return ruta


def codifica(x: np.ndarray) -> bytes:
    """OGG Vorbis: conserva la longitud exacta (un MP3 mete silencio y el bucle da un tirón)."""
    orden = [ffmpeg(), "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.ndim), "-i", "-", "-map_metadata", "-1"]
    orden += ["-c:a", "libvorbis", "-q:a", "7", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-f", "ogg", "-"]
    return subprocess.run(orden, input=x.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True).stdout


def descodifica(ogg: bytes, canales: int = 2) -> np.ndarray:
    orden = [ffmpeg(), "-v", "error", "-i", "-", "-f", "f32le", "-ar", str(SR), "-ac", str(canales), "-"]
    crudo = subprocess.run(orden, input=ogg, stdout=subprocess.PIPE, check=True).stdout
    x = np.frombuffer(crudo, "<f4").astype(float)
    return x.reshape(-1, 2) if canales == 2 else x


FICHA = """--!strict
--[[
	Generado por herramientas/sonido.py: no se edita a mano. Los identificadores los pone
	quien publica, al subir audio/*.ogg; mientras valgan 0 suena la reserva de Roblox que
	definen los sonidos del cliente. `regions` es el tramo de cada efecto dentro de efectos.ogg.
]]
return {
	sfx = %d,
	music = %d,
	nyx = %d,
	regions = {
%s
	} :: { [string]: NumberRange },
}
"""


def ficha(proyecto: str, regiones: dict, cambiados: set[str]) -> None:
    """Escribe SoundIds.luau. Un id ya publicado sólo se conserva si su audio no ha cambiado."""
    ruta = ROOT / proyecto / "src" / "shared" / "SoundIds.luau"
    antes = ruta.read_text(encoding="utf-8") if ruta.exists() else ""
    ids = []
    for clave, archivo in (("sfx", "efectos"), ("music", "musica"), ("nyx", "nyx")):
        hay = re.search(rf"^\t{clave} = (\d+)", antes, re.M) if "regions" in antes else None
        ids.append(int(hay[1]) if hay and archivo not in cambiados else 0)
    lineas = []
    for nombre, (a, b) in regiones.items():
        clave = '["break"]' if nombre == "break" else nombre
        lineas.append(f"\t\t{clave} = NumberRange.new({a:g}, {b:g}),")
    ruta.write_text(FICHA % (*ids, "\n".join(lineas)), encoding="utf-8")


# ------------------------------------------------------------------ comprobación


def revisa_efectos(x: np.ndarray, regiones: dict) -> tuple[list[str], list[str]]:
    """Medidas de cada efecto (docs/SONIDO.md §5). `x` es el atlas ya descodificado, en mono."""
    lineas = [f"{'efecto':20}{'inicio':>8}{'dura':>8}{'entra':>7}{'ataque':>8}{'dBTP':>7}{'LUFS':>7}{'>300Hz':>8}{'centro':>8}{'cola':>6}"]
    males = []
    silencio = np.ones(len(x), bool)
    for nombre, (a, b) in regiones.items():
        i, j = round(a * SR), round(b * SR)
        silencio[i:j] = False
        y = x[i:j]
        env = envolvente(y)
        entra = max(0.0, np.argmax(env > env.max() * 10 ** (-30 / 20)) / SR - MARGEN) * 1000
        ataque = max(0.0, np.argmax(env > env.max() * 0.25) / SR - MARGEN) * 1000
        pico, alto = pico_real(y), agudos(y) * 100
        cola = db(np.abs(y[-round((MARGEN + 0.003) * SR) :]).max()) - pico
        lineas.append(
            f"{nombre:20}{a:8.3f}{(b - a - 2 * MARGEN) * 1000:6.0f}ms{entra:5.0f}ms{ataque:6.0f}ms{pico:7.1f}"
            f"{fuerza(np.column_stack((y, y))):7.1f}{alto:7.0f}%{centroide(np.column_stack((y, y))):6.0f}Hz{cola:6.0f}"
        )
        base = re.sub(r"_\d$", "", nombre)
        for mal, que in (
            (not np.isfinite(y).all(), "tiene valores no numéricos"),
            (pico > -2.9, f"pasa de −3 dBTP ({pico:.1f})"),
            (base in GOLPES and entra > 10, f"entra tarde ({entra:.0f} ms)"),
            (alto < 20, f"casi todo por debajo de 300 Hz ({alto:.0f} % por encima)"),
            (cola > -20, f"acaba cortado ({cola:.0f} dB)"),
        ):
            if mal:
                males.append(f"{nombre} {que}")
    fondo = db(np.abs(x[silencio]).max())
    lineas.append(f"{len(regiones)} efectos en {len(x) / SR:.2f} s; en los silencios, {fondo:.0f} dBFS como mucho")
    if fondo > -50:
        males.append(f"los silencios no lo son ({fondo:.0f} dBFS)")
    return lineas, males


def revisa_pista(nombre: str, x: np.ndarray, muestras: int) -> tuple[list[str], list[str]]:
    pico, continua, centro, fuerte = db(np.abs(x).max()), float(np.abs(x.mean(axis=0)).max()), centroide(x), lufs(x)
    # el empalme: el salto entre la última muestra y la primera, contra los de alrededor, y
    # la energía aguda (un clic es todo agudos) en 5 ms, contra la del resto de la pista
    saltos = np.abs(np.diff(np.vstack((x[-2_400:], x[:2_400])), axis=0)).max(axis=1)
    salto = saltos[2_399] / max(np.percentile(saltos, 99), 1e-9)
    agudo = (filtra(np.vstack((x[-SR:], x[:SR])), biquad("alto", 7_000), biquad("alto", 7_000)) ** 2).sum(axis=1)
    trozos = agudo[: len(agudo) // 240 * 240].reshape(-1, 240).sum(axis=1)
    clic = 10 * math.log10(trozos[SR // 240 - 1 : SR // 240 + 1].max() / np.percentile(trozos, 95) + 1e-9)
    tramos = [lufs(t) for t in np.array_split(x, 8)]
    octavas = bandas(x)
    lineas = [
        f"{nombre}: {len(x) / SR:.3f} s · pico {pico:.1f} dBFS · RMS {db(math.sqrt(float((x**2).mean()))):.1f} · {fuerte:.1f} LUFS"
        f" · continua {continua:.4f} · centro {centro:.0f} Hz",
        f"    empalme: salto {salto:.2f}× el habitual, agudos {clic:+.1f} dB · por octavos: "
        + " ".join(f"{t:.0f}" for t in tramos),
        "    octavas 63 Hz-8 kHz: " + " ".join(f"{v:.1f}" for v in octavas),
    ]
    lejos = max(abs(v - meta) for v, meta in zip(octavas[2:], list(VARA.values())[2:]))
    males = []
    for mal, que in (
        (not np.isfinite(x).all(), "tiene valores no numéricos"),
        (len(x) != muestras, f"cambia de longitud al codificar ({len(x)} muestras en vez de {muestras})"),
        (not 60 <= len(x) / SR < 420, f"dura {len(x) / SR:.0f} s"),
        (pico > -1, f"satura ({pico:.1f} dBFS)"),
        (abs(fuerte - OBJETIVO) > 0.7, f"no está a su volumen ({fuerte:.1f} LUFS)"),
        (continua > 0.003, f"lleva continua ({continua:.4f})"),
        (lejos > 2.5, f"se aparta {lejos:.1f} dB del reparto por octavas"),
        (salto > 1.5 or clic > 6, "se oye el empalme del bucle"),
    ):
        if mal:
            males.append(f"{nombre} {que}")
    return lineas, males


# ------------------------------------------------------------------ hojas (onda y espectrograma)


def espectro(x: np.ndarray, ancho: int, alto: int) -> np.ndarray:
    """Espectrograma de 50 Hz a 16 kHz en octavas, como imagen de 0 a 255 (abajo, los graves)."""
    n = 2_048
    mono = np.concatenate((np.zeros(n // 2), x.mean(axis=1), np.zeros(n)))
    centros = np.linspace(0, len(x), ancho, endpoint=False).astype(int)
    trozos = mono[centros[:, None] + np.arange(n)] * np.hanning(n)
    niveles = 20 * np.log10(np.abs(np.fft.rfft(trozos, axis=1)) + 1e-6)
    f = np.geomspace(50, 16_000, alto) / (SR / n)
    bajo = np.floor(f).astype(int)
    imagen = niveles[:, bajo] * (1 - f + bajo) + niveles[:, bajo + 1] * (f - bajo)
    return np.clip((imagen.T[::-1] - imagen.max() + 75) / 75, 0, 1) * 255


def dibuja(x: np.ndarray, ancho: int, alto: int):
    from PIL import Image, ImageDraw

    hoja = Image.new("RGB", (ancho, alto), (14, 16, 24))
    onda = alto // 3
    pinta = ImageDraw.Draw(hoja)
    bordes = np.linspace(0, len(x), ancho + 1).astype(int)
    mono = x.mean(axis=1)
    for i in range(ancho):
        tramo = mono[bordes[i] : max(bordes[i + 1], bordes[i] + 1)]
        pinta.line([(i, onda / 2 * (1 - tramo.max())), (i, onda / 2 * (1 - tramo.min()) + 1)], fill=(110, 200, 255))
    v = espectro(x, ancho, alto - onda) / 255
    color = np.stack((np.clip(v * 2 - 0.4, 0, 1), np.clip(v * 1.6 - 0.6, 0, 1), np.clip(0.15 + v * 1.2 - v**3, 0, 1) * (v > 0)), axis=-1)
    hoja.paste(Image.fromarray((color * 255).astype("uint8")), (0, onda))
    return hoja


def hoja_efectos(x: np.ndarray, regiones: dict, ruta: pathlib.Path) -> None:
    from PIL import Image, ImageDraw

    columnas, w, h = 6 if len(regiones) < 60 else 10, 300, 190
    filas = math.ceil(len(regiones) / columnas)
    hoja = Image.new("RGB", (columnas * w, filas * h), (40, 44, 60))
    pinta = ImageDraw.Draw(hoja)
    for i, (nombre, (a, b)) in enumerate(regiones.items()):
        px, py = i % columnas * w, i // columnas * h
        y = x[round(a * SR) : round(b * SR)]
        y = np.column_stack((y, y)) / np.abs(y).max()
        hoja.paste(dibuja(y, w - 6, h - 20), (px + 3, py + 17))
        pinta.text((px + 5, py + 3), f"{nombre}  {(b - a) * 1000:.0f} ms", fill=(255, 235, 150))
    hoja.save(ruta)


def de_elevenlabs(carpeta: pathlib.Path) -> set[str]:
    """Las músicas que ha puesto musica.py. Ante un musica.json ilegible, las dos."""
    ruta = carpeta / "musica.json"
    if not ruta.exists():
        return set()
    try:
        return set(json.loads(ruta.read_text(encoding="utf-8"))["pistas"])
    except (OSError, ValueError, KeyError, TypeError):
        return {"musica", "nyx"}


def main() -> int:
    ap = argparse.ArgumentParser(description="Sintetiza los efectos y la música de los juegos")
    ap.add_argument("proyectos", nargs="*", help="por defecto, todos")
    ap.add_argument("--efectos", action="store_true", help="sólo los efectos: la música no se toca")
    ap.add_argument("--hojas", type=pathlib.Path, help="carpeta donde dibujar onda y espectrograma")
    args = ap.parse_args()
    males = []
    for proyecto in args.proyectos or PROYECTOS:
        carpeta = ROOT / proyecto / "audio"
        carpeta.mkdir(exist_ok=True)
        audios = {}
        if CC0.is_dir():
            audios["efectos"], regiones = atlas(proyecto)
        else:  # sin las grabaciones no se pisa el atlas bueno
            print(f"no está {CC0}: efectos.ogg se queda como está (variable CC0)")
        if not args.efectos:
            musica, choques = globals()[PROYECTOS[proyecto]["musica"]]()
            nyx, choques_nyx = musica_nyx()
            males += [f"{proyecto}: {c}" for c in choques + choques_nyx]
            audios |= {"musica": musica, "nyx": nyx}
        cambiados = set()
        print(f"\n== {proyecto}")
        for nombre, señal in audios.items():
            ruta = carpeta / f"{nombre}.ogg"
            if nombre in de_elevenlabs(carpeta) and ruta.exists():
                print(f"{nombre}: es de ElevenLabs (audio/musica.json) y se queda como está")
                continue
            ogg = codifica(señal)
            if not ruta.exists() or ruta.read_bytes() != ogg:
                cambiados.add(nombre)
                ruta.write_bytes(ogg)
            oido = descodifica(ogg, señal.ndim)
            if nombre == "efectos":
                lineas, mal = revisa_efectos(oido, regiones)
            else:
                lineas, mal = revisa_pista(nombre, oido, len(señal))
                if len(ogg) >= 3 * 1024 * 1024:
                    mal.append(f"{nombre} pesa {len(ogg) / 1024 / 1024:.1f} MB")
            print("\n".join(lineas) + f"\n    {ruta.relative_to(ROOT)}: {len(ogg) / 1024:.0f} KB")
            males += [f"{proyecto}: {m}" for m in mal]
            if args.hojas:
                args.hojas.mkdir(parents=True, exist_ok=True)
                if nombre == "efectos":
                    hoja_efectos(oido, regiones, args.hojas / f"{proyecto}-efectos.png")
                else:
                    dibuja(oido, 1_800, 560).save(args.hojas / f"{proyecto}-{nombre}.png")
        if "efectos" not in audios:
            continue
        creditos(carpeta, ORIGEN.get(proyecto, {}))
        texto = ",\n".join(f'  "{nombre}": [{a:g}, {b:g}]' for nombre, (a, b) in regiones.items())
        (carpeta / "efectos.json").write_text("{\n" + texto + "\n}\n", encoding="utf-8")
        ficha(proyecto, regiones, cambiados)
    print("\n" + ("\n".join("✗ " + m for m in males) or "✓ todo en su sitio"))
    return 1 if males else 0


if __name__ == "__main__":
    sys.exit(main())
