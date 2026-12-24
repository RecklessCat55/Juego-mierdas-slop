#!/usr/bin/env python3
"""Sintetiza todo el sonido de los dos juegos y su ficha para Roblox.

    python3 herramientas/sonido.py [proyecto…] [--solo efectos|musica] [--hojas carpeta]

Escribe en <proyecto>/audio/ efectos.ogg (todos los efectos en un solo archivo),
efectos.json (dónde empieza y acaba cada uno), musica.ogg y nyx.ogg, y genera
<proyecto>/src/shared/SoundIds.luau. Después mide lo escrito, ya descomprimido, y sale
con código 1 si algo satura, chilla, no empalma o se queda sin ataque.

Hacen falta numpy y ffmpeg (o `pip install imageio-ffmpeg`); Pillow sólo para --hojas,
que dibuja onda y espectrograma de todo. No hay muestras de nadie: osciladores, sumas de
parciales y ruido filtrado con semillas fijas, así que repetirlo da los mismos archivos.
"""
import argparse
import functools
import math
import pathlib
import re
import shutil
import subprocess
import sys
import zlib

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


def respuesta(n: int, etapas: tuple) -> np.ndarray:
    z = np.exp(-1j * PI2 * np.fft.rfftfreq(n))
    h = np.ones(len(z), complex)
    for b0, b1, b2, a0, a1, a2 in etapas:
        h *= (b0 + b1 * z + b2 * z * z) / (a0 + a1 * z + a2 * z * z)
    return h


def filtra(x: np.ndarray, *etapas: tuple, vuelta: bool = False) -> np.ndarray:
    """Aplica biquads. Con `vuelta`, como si la señal ya llevara rato dando vueltas en bucle."""
    n = len(x) if vuelta else len(x) + SR // 4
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
    n = len(x) + len(ir)
    cola = np.fft.irfft(np.fft.rfft(x, n, axis=0) * np.fft.rfft(ir, n, axis=0), n, axis=0)
    cola[: len(x)] += x / cantidad
    return cola * cantidad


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


def ataque_ms(x: np.ndarray) -> float:
    """Lo que tarda en llegar a la mitad de su nivel máximo (envolvente de 3 ms)."""
    n = round(0.003 * SR)
    e = np.sqrt(np.convolve((x**2).sum(axis=1), np.ones(n) / n, "same"))
    return float(np.argmax(e >= 0.5 * e.max()) / SR * 1000)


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
    vibra = f * (1 + 0.006 * np.sin(PI2 * 5.3 * t) * np.clip((t - 0.18) / 0.2, 0, 1)) * semi(-0.35 * 1) ** np.exp(-t / 0.012)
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


def voz(altura: np.ndarray, env: np.ndarray, vocal: tuple, r: np.random.Generator, aire: float = 0.12) -> np.ndarray:
    """Voz de dibujos: una sierra por tres resonancias, con algo de aire."""
    n = len(altura)
    fuente = osc(altura * (1 + 0.006 * filtra(r.standard_normal(n), biquad("bajo", 30)) * 20), n, SIERRA)
    fuente = (fuente + aire * 6 * r.standard_normal(n)) * env
    return sum(g * filtra(fuente, biquad("banda", f, q)) for f, q, g in vocal)


VOCAL_I = ((360, 5, 1.0), (2_350, 9, 0.55), (3_050, 9, 0.28))
VOCAL_E = ((560, 5, 1.0), (2_050, 8, 0.55), (2_900, 9, 0.25))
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


@efecto(-24)
def click(k, r):
    t = eje(0.085)
    pop = osc(glis(t, (0, 430), (0.03, 800), (0.09, 860)), len(t), [1, 0.12]) * perc(t, 0.002, 0.065)
    return mezcla(0.09, (0, pop, 1), (0, toque(r, 2_600, 1.2, 0.012), 0.35))


@efecto(-21)
def deny(k, r):
    def nota(f, dur):
        t = eje(dur)
        return osc(f * glis(t, (0, 1.02), (dur, 0.94)), len(t), CAÑA) * arco(t, 0.008, 0.05)

    return sala(mezcla(0.3, (0, nota(k * 0.75, 0.1), 1), (0.13, nota(k * 0.63, 0.16), 1)), 0.05, 0.4)


@efecto(-23)
def open(k, r):
    aire = soplo(r, 0.2, [(0, 500), (0.16, 2_300)], 1.1, 0.06, 0.12)
    return sala(
        mezcla(0.34, (0, aire, 0.35), (0.0, marimba(k, 0.2, 0.6), 0.8, -0.2), (0.055, marimba(k * 1.5, 0.28, 0.6), 0.9, 0.2)),
        0.08,
        0.5,
    )


@efecto(-17)
def reward(k, r):
    capas = [(i * 0.075, campanilla(k * semi(g), 0.45 if i < 3 else 0.95), 0.8 + 0.07 * i, -0.3 + 0.2 * i) for i, g in enumerate((0, 4, 7, 12))]
    capas += [(i * 0.075, marimba(k * semi(g) / 2, 0.4), 0.5) for i, g in enumerate((0, 4, 7, 12))]
    return sala(mezcla(1.25, *capas, (0.24, chispas(r, k * 4, 0.35, 5), 0.10)), 0.16, 0.9)


@efecto(-20)
def upgrade(k, r):
    t = eje(0.1)
    pop = osc(glis(t, (0, k * 0.5), (0.05, k)), len(t), [1, 0.15]) * perc(t, 0.002, 0.08)
    return sala(
        mezcla(0.4, (0, pop, 0.7), (0, marimba(k, 0.18), 0.6), (0.05, campanilla(k * 1.5, 0.3, 0.8), 0.8), (0.05, marimba(k * 1.5, 0.25), 0.5)),
        0.06,
        0.4,
    )


@efecto(-21)
def cash(k, r):
    capas = []
    for i, (cuando, f) in enumerate(((0, 1_900), (0.055, 2_300), (0.105, 2_050), (0.17, 2_550))):
        capas.append((cuando, moneda(f, r, 0.2), (1, 0.85, 0.7, 0.6)[i], (-0.3, 0.3, -0.1, 0.2)[i]))
        capas.append((cuando, toque(r, 3_000, 1, 0.006), 0.2))
    return sala(mezcla(0.42, *capas), 0.06, 0.4)


@efecto(-17)
def reveal(k, r):
    capas = [(i * 0.036, marimba(k * semi(g), 0.3), 0.75, -0.5 + 0.2 * i) for i, g in enumerate((0, 2, 4, 7, 9))]
    capas += [(0.2, campanilla(k * semi(g), 1.0, 0.8), a, p) for g, a, p in ((0, 0.6, -0.3), (4, 0.55, 0.3), (7, 0.6, -0.1), (12, 0.8, 0.1))]
    return sala(mezcla(1.4, *capas, (0, soplo(r, 0.26, [(0, 700), (0.24, 4_500)], 1.2, 0.2, 0.05), 0.22), (0.24, chispas(r, k * 4, 0.5, 7), 0.10)), 0.18, 1.0)


@efecto(-14.5)
def jackpot(k, r):
    capas = []
    for cuando, dur, grados in ((0, 0.1, (-5, 0, 4)), (0.125, 0.1, (-5, 0, 4)), (0.25, 0.1, (-3, 2, 5)), (0.375, 1.15, (-5, 0, 4, 7, 12))):
        capas += [(cuando, metal(k * semi(g), dur + 0.05), 0.42, 0.15 * i - 0.3) for i, g in enumerate(grados)]
        capas.append((cuando, bombo(170, 75, 0.22), 0.7))
    for i, g in enumerate((0, 4, 7, 12, 16, 19, 24)):
        capas.append((0.375 + i * 0.055, campanilla(k * 2 * semi(g) / (2 if i > 3 else 1), 0.7, 0.7), 0.34, -0.6 + 0.2 * i))
    for i in range(16):
        capas.append((0.55 + i * 0.07 + r.uniform(-0.02, 0.02), moneda(r.uniform(1_800, 2_900), r, 0.2), 0.20 * (1 - i / 22), r.uniform(-0.8, 0.8)))
    platillo = filtra(r.standard_normal((round(1.2 * SR), 2)), biquad("alto", 4_500), biquad("bajo", 9_000)) * perc(eje(1.2), 0.004, 1.0)[:, None]
    return sala(mezcla(2.2, *capas, (0.375, platillo, 0.10)), 0.14, 1.1)


@efecto(-20)
def equip(k, r):
    return sala(
        mezcla(
            0.3,
            (0, toque(r, 1_300, 2, 0.02), 0.8),
            (0, bombo(260, 150, 0.09, 0.012), 0.7),
            (0.06, toque(r, 2_400, 2.5, 0.016), 0.8),
            (0.06, bombo(340, 210, 0.08, 0.01), 0.5),
            (0.062, marimba(k * 1.5, 0.2, 0.5), 0.35),
        ),
        0.06,
        0.4,
    )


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


@efecto(-16)
def nyx(k, r):
    capas = []
    # «ji, ji, ji, ji, jaaa»: cada sílaba empieza con aire y cae un poco
    for i, (cuando, dur, alto) in enumerate(((0, 0.1, 500), (0.15, 0.1, 470), (0.3, 0.1, 440), (0.45, 0.1, 415), (0.62, 0.5, 520))):
        t = eje(dur)
        final = i == 4
        tono = glis(t, (0, alto * 0.9), (dur * 0.25, alto), (dur, alto * (0.66 if final else 0.84)))
        if final:
            tono = tono * (1 + 0.035 * np.sin(PI2 * 8.5 * t) * np.clip((t - 0.1) / 0.1, 0, 1))
        habla = voz(tono, arco(t, 0.018, dur * 0.55), VOCAL_A if final else VOCAL_I, r)
        jota = filtra(r.standard_normal(round(0.05 * SR)) * arco(eje(0.05), 0.02, 0.03), biquad("banda", 1_900, 1.5))
        capas += [(cuando + 0.02, habla, 1, 0.12 * (-1) ** i), (cuando, jota, 0.5)]
    for cuando, f in ((0.62, 110), (0.62, 116.5)):
        t = eje(0.9)
        capas.append((cuando, osc(f, len(t), SIERRA[:8]) * arco(t, 0.03, 0.8), 0.10))
    return sala(mezcla(1.5, *capas), 0.13, 0.9)


@efecto(-16)
def rage(k, r):
    t = eje(0.95)
    tiembla = 1 + 0.7 * np.sin(PI2 * np.cumsum(curva(t, (0, 22), (0.95, 38))) / SR)
    tono = glis(t, (0, 95), (0.45, 190), (0.95, 120))
    gruñe = np.tanh(1.6 * osc(tono, len(t), SIERRA[:14]) * tiembla) * arco(t, 0.05, 0.4)
    gruñe = movil(gruñe, glis(t, (0, 420), (0.5, 1_500), (0.95, 600)), 1.3) + 0.35 * filtra(gruñe, biquad("bajo", 500))
    grito = voz(tono * 2.6, arco(t, 0.22, 0.4), VOCAL_A, r, 0.2)
    return sala(mezcla(1.05, (0, bombo(210, 62, 0.4), 0.9), (0, toque(r, 900, 0.8, 0.05), 0.5), (0.02, gruñe, 0.8), (0.02, grito, 0.28)), 0.10, 0.7)


# --- Spin Tops For Animals


@efecto(-18)
def launch(k, r):
    capas = []
    # la cremallera del lanzador: dientes cada vez más juntos
    cuando, paso = 0.0, 0.024
    while cuando < 0.11:
        capas.append((cuando, toque(r, 1_300 + 9_000 * cuando, 2.2, 0.014), 1.5 + 3 * cuando, r.uniform(-0.2, 0.2)))
        cuando += paso
        paso *= 0.86
    t = eje(0.6)
    giro = osc(glis(t, (0, 150), (0.14, 420), (0.6, 330)), len(t), [1, 0.5, 0.3, 0.15, 0.08]) * (1 + 0.4 * np.sin(PI2 * 27 * t)) * arco(t, 0.05, 0.45)
    capas += [(0.08, giro, 0.26), (0.05, soplo(r, 0.42, [(0, 700), (0.1, 2_700), (0.42, 800)], 1.3, 0.05, 0.32), 0.8), (0.1, bombo(230, 95, 0.18), 0.6)]
    return sala(mezcla(0.72, *capas), 0.06, 0.5)


@efecto(-23)
def charge(k, r):
    t = eje(1.0)
    tono = glis(t, (0, k * 0.5), (0.9, k), (1.0, k))
    pulso = 0.72 + 0.28 * np.sin(PI2 * np.cumsum(curva(t, (0, 9), (1, 17))) / SR)
    carga = osc(tono, len(t), [1, 0.35, 0.2, 0.08, 0.04]) * pulso * curva(t, (0, 0.5), (0.7, 1), (1, 1)) * arco(t, 0.012, 0.2)
    return mezcla(1.02, (0, carga, 1), (0, osc(tono * 1.5, len(t), [1, 0.2]) * pulso * arco(t, 0.3, 0.2), 0.3), (0, marimba(k * 0.5, 0.15), 0.6))


@efecto(-20)
def hit(k, r):
    t = eje(0.09)
    cuero = osc(glis(t, (0, 420), (0.05, 200)), len(t), [1, 0.2]) * perc(t, 0.0012, 0.085)
    return mezcla(0.2, (0, cuero, 0.8), (0, marimba(k, 0.17, 1.6), 0.75), (0, toque(r, 2_200, 1.2, 0.012), 0.45))


@efecto(-16.5)
def crit(k, r):
    chasquido = filtra(r.standard_normal(round(0.12 * SR)) * perc(eje(0.12), 0.0008, 0.09), biquad("alto", 700), biquad("bajo", 5_200))
    return sala(
        mezcla(
            0.5,
            (0, bombo(300, 62, 0.3, 0.035), 1.0),
            (0, chasquido, 0.28),
            (0, marimba(k, 0.25, 1.6), 0.55),
            (0.03, campanilla(k * 2, 0.4), 0.42, 0.2),
            (0.03, campanilla(k * 3, 0.3, 0.5), 0.24, -0.3),
        ),
        0.10,
        0.6,
    )


@efecto(-18)
def knock(k, r):
    t = eje(0.6)
    # muelle: la resonancia sube y baja cada vez menos
    vaiven = np.exp(-t / 0.16) * np.cos(PI2 * np.cumsum(curva(t, (0, 9), (0.6, 15))) / SR)
    muelle = osc(glis(t, (0, 150), (0.12, 205), (0.6, 170)) * (1 + 0.10 * vaiven), len(t), SIERRA[:24])
    muelle = movil(muelle, 820 * 2 ** (1.1 * vaiven), 3.5) * perc(t, 0.004, 0.62)
    estrellas = [(0.2 + i * 0.075, campanilla(k * 2 * semi(g), 0.22, 0.5), 0.23 - 0.02 * i, (-0.6, 0.6, -0.4, 0.4)[i]) for i, g in enumerate((9, 4, 7, 2))]
    return sala(mezcla(0.8, (0, muelle, 1.5), (0, bombo(260, 120, 0.08, 0.015), 0.5), *estrellas), 0.09, 0.6)


@efecto(-19)
def wall(k, r):
    piedra = modos(235, 0.24, [(1, 1, 0.16), (1.73, 0.7, 0.1), (2.9, 0.45, 0.06), (4.6, 0.25, 0.035)], 0.001)
    polvo = filtra(r.standard_normal(round(0.16 * SR)) * perc(eje(0.16), 0.001, 0.11), biquad("banda", 900, 0.6))
    return sala(mezcla(0.28, (0, piedra, 1), (0, polvo, 0.5), (0, toque(r, 1_900, 1, 0.01), 0.45)), 0.06, 0.4)


@efecto(-14.5, "break")
def romper(k, r):
    capas = [(0, bombo(190, 48, 0.6, 0.05), 1.0), (0, toque(r, 1_600, 0.6, 0.05), 0.9)]
    masa = filtra(r.standard_normal((round(1.1 * SR), 2)), biquad("alto", 120), biquad("bajo", 1_400)) * perc(eje(1.1), 0.004, 0.75)[:, None]
    capas.append((0, masa, 0.55))
    # cascotes: muchos golpes sueltos que se van espaciando
    for i in range(34):
        cuando = 0.05 + 1.05 * (i / 34) ** 1.35 + r.uniform(-0.01, 0.01)
        f = r.uniform(260, 950)
        cascote = modos(f, 0.1, [(1, 1, 0.07), (1.7, 0.6, 0.045), (2.8, 0.35, 0.03)], 0.0008)
        capas.append((max(0, cuando), cascote, r.uniform(0.15, 0.5) * (1 - i / 45), r.uniform(-0.8, 0.8)))
    return sala(mezcla(1.3, *capas), 0.12, 0.8)


@efecto(-20)
def zap(k, r):
    t = eje(0.34)
    salta = np.repeat(r.uniform(0.7, 1.45, 60), 280)[: len(t)]
    rayo = osc(glis(t, (0, 1_150), (0.06, 420), (0.34, 170)) * salta, len(t), SIERRA[:12])
    corta = np.repeat((r.uniform(0, 1, 90) > 0.3).astype(float), 190)[: len(t)]
    corta = filtra(corta, biquad("bajo", 900))
    chispa = filtra(rayo * corta, biquad("bajo", 3_600), biquad("alto", 220)) * perc(t, 0.0015, 0.36)
    return sala(mezcla(0.38, (0, chispa, 0.7), (0, toque(r, 3_200, 0.8, 0.02), 0.5), (0, bombo(700, 160, 0.09, 0.02), 0.5)), 0.08, 0.4)


@efecto(-17)
def revive(k, r):
    t = eje(0.7)
    giro = osc(glis(t, (0, 110), (0.32, 440), (0.7, 440)), len(t), [1, 0.5, 0.3, 0.15, 0.08]) * (1 + 0.45 * np.sin(PI2 * np.cumsum(curva(t, (0, 9), (0.35, 26))) / SR))
    giro *= arco(t, 0.03, 0.4)
    notas = [(0.1 + i * 0.085, campanilla(k * semi(g), 0.4 if i < 3 else 0.8), 0.6 + 0.08 * i, -0.3 + 0.2 * i) for i, g in enumerate((0, 7, 12, 16))]
    return sala(mezcla(1.15, (0, giro, 0.30), (0, soplo(r, 0.4, [(0, 400), (0.35, 2_600)], 1.3, 0.25, 0.14), 0.5), *notas), 0.14, 0.8)


@efecto(-19)
def fall(k, r):
    t = eje(0.42)
    silba = osc(glis(t, (0, k * 1.5), (0.42, k * 0.55)) * (1 + 0.02 * np.sin(PI2 * 7 * t)), len(t), [1, 0.12, 0.05]) * arco(t, 0.02, 0.18)
    capas = [(0, silba, 0.7)]
    # la peonza tumbada repiquetea cada vez más deprisa hasta pararse
    cuando, paso = 0.36, 0.1
    fuerte = 1.0
    while paso > 0.012 and cuando < 0.95:
        capas.append((cuando, modos(330, 0.1, [(1, 1, 0.07), (2.4, 0.6, 0.04), (4.3, 0.3, 0.02)], 0.001), 0.55 * fuerte, 0.15 * (-1) ** len(capas)))
        cuando += paso
        paso *= 0.84
        fuerte *= 0.88
    return sala(mezcla(1.0, *capas), 0.07, 0.5)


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


@efecto(-17)
def thunder(k, r):
    n = round(2.3 * SR)
    t = eje(2.3)
    trueno = np.zeros((n, 2))
    for lado in (0, 1):
        ruido = r.standard_normal(n)
        grave = filtra(ruido, biquad("bajo", 190), biquad("alto", 45)) * 3.2
        medio = filtra(ruido, biquad("banda", 420, 0.7)) * 0.9
        oleadas = np.zeros(n)
        for cuando, a, largo in ((0.0, 1, 0.5), (0.28, 0.75, 0.6), (0.62, 0.9, 0.7), (1.05, 0.5, 0.9)):
            u = t - cuando - 0.03 * lado
            oleadas += a * np.where(u > 0, np.clip(u / 0.05, 0, 1) * np.exp(-3.2 * np.maximum(u, 0) / largo), 0)
        trueno[:, lado] = (grave + medio * np.exp(-t / 0.7)) * oleadas
    estallido = toque(r, 700, 0.5, 0.12)
    return sala(mezcla(2.35, (0, trueno, 0.6), (0, estallido, 0.8)), 0.16, 1.4)


@efecto(-19)
def read(k, r):
    def punteo(f, dur):
        return modos(f, dur, [(h, 1 / h, dur * 0.9 / h**0.6) for h in range(1, 12)], 0.002)

    t = eje(0.5)
    sigilo = osc(glis(t, (0, 220), (0.12, 233), (0.5, 311)) * (1 + 0.02 * np.sin(PI2 * 7 * t)), len(t), CAÑA) * arco(t, 0.05, 0.3)
    return sala(mezcla(0.72, (0, punteo(110, 0.25), 0.8), (0.12, punteo(116.5, 0.4), 0.8), (0.12, sigilo, 0.5)), 0.12, 0.7)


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
def turbo(k, r):
    t = eje(1.0)
    vueltas = glis(t, (0, 85), (0.12, 130), (0.18, 110), (0.65, 290), (1.0, 300))
    coche = movil(motor(t, vueltas, r), glis(t, (0, 600), (0.7, 2_400), (1.0, 1_800)), 0.8, "bajo") * arco(t, 0.02, 0.35)
    silbido = osc(glis(t, (0, k), (0.7, k * 2.5), (1, k * 2.5)), len(t), [1, 0.1]) * arco(t, 0.5, 0.4)
    return sala(mezcla(1.05, (0, coche, 0.6), (0.05, silbido, 0.10), (0.05, soplo(r, 0.9, [(0, 500), (0.6, 2_800), (0.9, 1_200)], 1.2, 0.4, 0.4), 0.7)), 0.07, 0.6)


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


@efecto(-17)
def buy(k, r):
    return sala(
        mezcla(
            1.05,
            (0, toque(r, 1_100, 1.2, 0.03), 0.7),
            (0, bombo(220, 120, 0.12, 0.02), 0.6),
            (0.07, campanilla(k * 4, 0.7, 0.5), 0.42, 0.2),
            (0.07, campanilla(k * 2 * semi(4), 0.6, 0.6), 0.5, -0.2),
            (0.07, campanilla(k * 2, 0.7), 0.7),
            (0.12, moneda(2_000, r, 0.2), 0.35, -0.5),
            (0.18, moneda(2_500, r, 0.2), 0.3, 0.5),
            (0.25, moneda(2_250, r, 0.2), 0.22, 0.1),
            (0.07, marimba(k, 0.4), 0.7),
        ),
        0.13,
        0.7,
    )


@efecto(-18)
def horn(k, r):
    def pita(dur):
        t = eje(dur)
        sube = 1 - 0.05 * np.exp(-t / 0.012)
        y = osc(440 * sube, len(t), SIERRA[:14]) + 0.8 * osc(554.4 * sube, len(t), SIERRA[:12])
        return filtra(np.tanh(0.8 * y), biquad("campana", 1_250, 1.2, 8), biquad("bajo", 3_200), biquad("alto", 280)) * arco(t, 0.008, 0.04)

    return sala(mezcla(0.42, (0, pita(0.1), 1), (0.15, pita(0.19), 1)), 0.05, 0.4)


@efecto(-20)
def place(k, r):
    return sala(
        mezcla(
            0.34,
            (0, bombo(320, 130, 0.14, 0.02), 1),
            (0, toque(r, 1_500, 1.5, 0.018), 0.7),
            (0.045, toque(r, 2_600, 2, 0.012), 0.4),
            (0.04, marimba(k * 1.5, 0.28), 0.6),
        ),
        0.07,
        0.4,
    )


@efecto(-21)
def swap(k, r):
    return sala(
        mezcla(
            0.42,
            (0, soplo(r, 0.2, [(0, 600), (0.2, 2_200)], 1.6, 0.06, 0.1), 0.8, -0.6),
            (0.09, soplo(r, 0.2, [(0, 2_200), (0.2, 600)], 1.6, 0.06, 0.1), 0.8, 0.6),
            (0.02, marimba(k, 0.2), 0.7, -0.5),
            (0.11, marimba(k * 1.5, 0.28), 0.8, 0.5),
            (0.11, toque(r, 1_900, 1.6, 0.012), 0.3),
        ),
        0.07,
        0.4,
    )


@efecto(-17)
def boost(k, r):
    notas = [(0.02 + i * 0.045, campanilla(k * semi(g), 0.3, 0.8), 0.5 + 0.05 * i, -0.4 + 0.2 * i) for i, g in enumerate((0, 4, 7, 12, 16))]
    t = eje(0.6)
    empuje = osc(glis(t, (0, 130), (0.3, 520), (0.6, 400)), len(t), SIERRA[:10]) * arco(t, 0.02, 0.4)
    return sala(
        mezcla(0.8, *notas, (0, filtra(empuje, biquad("bajo", 1_600)), 0.28), (0, soplo(r, 0.65, [(0, 600), (0.2, 3_200), (0.65, 900)], 1.1, 0.08, 0.5), 0.9)),
        0.09,
        0.6,
    )


@efecto(-18)
def oil(k, r):
    t = eje(0.75)
    baile = 1 + 0.16 * np.sin(PI2 * np.cumsum(curva(t, (0, 8), (0.75, 5))) / SR) * np.clip(t / 0.08, 0, 1)
    resbala = osc(glis(t, (0, k * 1.6), (0.75, k * 0.6)) * baile, len(t), [1, 0.18, 0.08]) * arco(t, 0.015, 0.35)
    pringue = movil(r.standard_normal(len(t)), 700 * baile**3 * glis(t, (0, 1.3), (0.75, 0.6)), 4) * arco(t, 0.02, 0.4)
    return sala(mezcla(0.8, (0, resbala, 0.8), (0, pringue, 0.35), (0, bombo(300, 140, 0.08, 0.02), 0.5)), 0.07, 0.5)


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


@efecto(-15)
def finish(k, r):
    capas = []
    for cuando, dur, grados in ((0, 0.13, (0, 4, 7)), (0.2, 0.08, (0, 4, 7)), (0.3, 0.08, (0, 4, 7)), (0.4, 0.17, (5, 9, 12)), (0.6, 0.95, (4, 7, 12, 16))):
        capas += [(cuando, metal(k * semi(g), dur + 0.05), 0.42, 0.25 * i - 0.35) for i, g in enumerate(grados)]
    for i in range(12):
        capas.append((i * 0.05, filtra(r.standard_normal(round(0.09 * SR)) * perc(eje(0.09), 0.001, 0.08), biquad("banda", 1_800, 0.6)), 0.10 + 0.012 * i))
    platillo = filtra(r.standard_normal((round(1.1 * SR), 2)), biquad("alto", 4_500), biquad("bajo", 9_000)) * perc(eje(1.1), 0.004, 0.9)[:, None]
    capas += [(0.6, bombo(180, 65, 0.4), 0.9), (0.6, platillo, 0.10), (0.66, chispas(r, k * 4, 0.6, 9), 0.12)]
    return sala(mezcla(1.75, *capas), 0.13, 1.0)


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


COMUNES = "click deny open reward upgrade cash reveal jackpot equip perfect weather nyx rage"
PROYECTOS = {
    "spin-tops-for-animals": {
        "tonica": midi(72),
        "efectos": f"{COMUNES} launch charge hit crit knock wall break zap revive fall target mutate thunder read".split(),
    },
    "toy-car-loop": {
        "tonica": midi(67),
        "efectos": f"{COMUNES} gate lap turbo burn buy horn place swap boost oil count go finish ride".split(),
    },
}

#: los que entran como una ola, no de golpe
LENTOS = {"weather", "mutate"}
TECHO = 10 ** (-2 / 20)
HUECO = 0.15
#: arranque un pelo antes del ataque: el motor puede entrar una mezcla tarde
MARGEN = 0.004


def acaba(x: np.ndarray, nivel: float) -> np.ndarray:
    """Quita continua y colas inaudibles, funde el final y lo deja en su sonoridad."""
    x = filtra(np.vstack((x, np.zeros((SR // 10, 2)))), biquad("alto", 38))
    fuerte = np.flatnonzero(np.abs(x).max(axis=1) > np.abs(x).max() * 10 ** (-46 / 20))
    x = x[: fuerte[-1] + 1]
    n = min(round(0.045 * SR), len(x) // 3)
    x[-n:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n)))[:, None]
    x[:24] *= np.linspace(0, 1, 24)[:, None]
    ganancia = 10 ** ((nivel - fuerza(x)) / 20)
    return x * min(ganancia, TECHO / np.abs(x).max())


def atlas(proyecto: str) -> tuple[np.ndarray, dict[str, list[float]]]:
    """Todos los efectos seguidos, separados por un silencio, y el tramo de cada uno."""
    datos = PROYECTOS[proyecto]
    regiones, trozos, pos = {}, [], 0.1
    for nombre in datos["efectos"]:
        fn, nivel = EFECTOS[nombre]
        x = acaba(fn(datos["tonica"], azar(nombre)), nivel)
        trozos.append((pos, x))
        fin = pos + len(x) / SR
        regiones[nombre] = [round(pos - MARGEN, 3), round(fin + MARGEN, 3)]
        # el siguiente empieza en un múltiplo de 0,05 s: se lee mejor
        pos = math.ceil((fin + HUECO + 2 * MARGEN) * 20) / 20
    # medio segundo de cola: hay motores que se comen el final del archivo
    return mezcla(pos + 0.35, *((donde, x, 1) for donde, x in trozos)), regiones


# ------------------------------------------------------------------ archivos


def ffmpeg() -> str:
    ruta = shutil.which("ffmpeg")
    if not ruta:
        import imageio_ffmpeg

        ruta = imageio_ffmpeg.get_ffmpeg_exe()
    return ruta


def codifica(x: np.ndarray) -> bytes:
    """OGG Vorbis: conserva la longitud exacta (un MP3 mete silencio y el bucle da un tirón)."""
    orden = [ffmpeg(), "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1"]
    orden += ["-c:a", "libvorbis", "-q:a", "7", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-f", "ogg", "-"]
    return subprocess.run(orden, input=x.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True).stdout


def descodifica(ogg: bytes) -> np.ndarray:
    orden = [ffmpeg(), "-v", "error", "-i", "-", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-"]
    crudo = subprocess.run(orden, input=ogg, stdout=subprocess.PIPE, check=True).stdout
    return np.frombuffer(crudo, "<f4").reshape(-1, 2).astype(float)


FICHA = """--!strict
--[[
	Generado por herramientas/sonido.py: no se edita a mano. Los identificadores los pone
	quien publica, al subir audio/*.ogg; mientras valgan 0 suena la reserva de Roblox que
	indica init.client. `regions` es el tramo de cada efecto dentro de efectos.ogg.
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
    lineas = [f"{'efecto':9}{'inicio':>8}{'dura':>8}{'pico':>7}{'RMS':>7}{'LUFS':>7}{'cont.':>8}{'centro':>8}{'ataque':>8}{'cola':>6}"]
    males = []
    silencio = np.ones(len(x), bool)
    for nombre, (a, b) in regiones.items():
        i, j = round(a * SR), round(b * SR)
        silencio[i:j] = False
        y = x[i:j]
        n = round(0.003 * SR)
        env = np.sqrt(np.convolve((y**2).sum(axis=1), np.ones(n) / n, "same"))
        pico, continua, centro = db(np.abs(y).max()), float(np.abs(y.mean(axis=0)).max()), centroide(y)
        ataque = float(np.argmax(env > 0.25 * env.max())) / SR * 1000
        cola = db(np.abs(y[-n:]).max()) - pico
        lineas.append(
            f"{nombre:9}{a:8.3f}{(b - a) * 1000:6.0f}ms{pico:7.1f}{db(math.sqrt(float((y**2).mean()))):7.1f}{fuerza(y):7.1f}"
            f"{continua:8.4f}{centro:6.0f}Hz{ataque:6.0f}ms{cola:6.0f}"
        )
        for mal, que in (
            (not np.isfinite(y).all(), "tiene valores no numéricos"),
            (pico > -1, f"satura ({pico:.1f} dBFS)"),
            (continua > 0.003, f"lleva continua ({continua:.4f})"),
            (centro > 4_500, f"suena chillón ({centro:.0f} Hz)"),
            (ataque > (260 if nombre in LENTOS else 45), f"tarda en sonar ({ataque:.0f} ms)"),
            (cola > -30, f"acaba cortado ({cola:.0f} dB)"),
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
    lineas = [
        f"{nombre}: {len(x) / SR:.3f} s · pico {pico:.1f} dBFS · RMS {db(math.sqrt(float((x**2).mean()))):.1f} · {fuerte:.1f} LUFS"
        f" · continua {continua:.4f} · centro {centro:.0f} Hz",
        f"    empalme: salto {salto:.2f}× el habitual, agudos {clic:+.1f} dB · por octavos: "
        + " ".join(f"{t:.0f}" for t in tramos),
    ]
    males = []
    for mal, que in (
        (not np.isfinite(x).all(), "tiene valores no numéricos"),
        (len(x) != muestras, f"cambia de longitud al codificar ({len(x)} muestras en vez de {muestras})"),
        (pico > -1, f"satura ({pico:.1f} dBFS)"),
        (continua > 0.003, f"lleva continua ({continua:.4f})"),
        (centro > 3_500, f"suena chillona ({centro:.0f} Hz)"),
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

    columnas, w, h = 6, 300, 190
    filas = math.ceil(len(regiones) / columnas)
    hoja = Image.new("RGB", (columnas * w, filas * h), (40, 44, 60))
    pinta = ImageDraw.Draw(hoja)
    for i, (nombre, (a, b)) in enumerate(regiones.items()):
        px, py = i % columnas * w, i // columnas * h
        y = x[round(a * SR) : round(b * SR)]
        hoja.paste(dibuja(y / np.abs(y).max(), w - 6, h - 20), (px + 3, py + 17))
        pinta.text((px + 5, py + 3), f"{nombre}  {(b - a) * 1000:.0f} ms", fill=(255, 235, 150))
    hoja.save(ruta)


def main() -> int:
    ap = argparse.ArgumentParser(description="Sintetiza los efectos y la música de los juegos")
    ap.add_argument("proyectos", nargs="*", help="por defecto, todos")
    ap.add_argument("--hojas", type=pathlib.Path, help="carpeta donde dibujar onda y espectrograma")
    args = ap.parse_args()
    males = []
    for proyecto in args.proyectos or PROYECTOS:
        carpeta = ROOT / proyecto / "audio"
        carpeta.mkdir(exist_ok=True)
        x, regiones = atlas(proyecto)
        audios = {"efectos": x}
        cambiados = set()
        print(f"\n== {proyecto}")
        for nombre, señal in audios.items():
            ruta = carpeta / f"{nombre}.ogg"
            ogg = codifica(señal)
            if not ruta.exists() or ruta.read_bytes() != ogg:
                cambiados.add(nombre)
                ruta.write_bytes(ogg)
            oido = descodifica(ogg)
            if nombre == "efectos":
                lineas, mal = revisa_efectos(oido, regiones)
            else:
                lineas, mal = revisa_pista(nombre, oido, len(señal))
            print("\n".join(lineas) + f"\n    {ruta.relative_to(ROOT)}: {len(ogg) / 1024:.0f} KB")
            males += [f"{proyecto}: {m}" for m in mal]
            if args.hojas:
                args.hojas.mkdir(parents=True, exist_ok=True)
                if nombre == "efectos":
                    hoja_efectos(oido, regiones, args.hojas / f"{proyecto}-efectos.png")
                else:
                    dibuja(oido, 1_800, 560).save(args.hojas / f"{proyecto}-{nombre}.png")
        texto = ",\n".join(f'  "{nombre}": [{a:g}, {b:g}]' for nombre, (a, b) in regiones.items())
        (carpeta / "efectos.json").write_text("{\n" + texto + "\n}\n", encoding="utf-8")
        ficha(proyecto, regiones, cambiados)
    print("\n" + ("\n".join("✗ " + m for m in males) or "✓ todo en su sitio"))
    return 1 if males else 0


if __name__ == "__main__":
    sys.exit(main())
