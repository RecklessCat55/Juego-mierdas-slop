#!/usr/bin/env python3
"""Compone la música de los dos juegos con ElevenLabs Music y la deja lista para el bucle.

    python3 herramientas/musica.py [campo|pista|nyx|todas] [--tomas 2] [--ensayo] [--elige N]

Cada petición gasta créditos, así que antes de pedir se dice cuántas van a ser y una toma ya
pagada no se vuelve a pedir: el original queda en <proyecto>/audio/tomas/ nada más llegar y
repetir la orden sólo lo vuelve a procesar. `--tomas 3` pide únicamente las que falten.

De cada toma se recortan los silencios, se busca un bucle de compases enteros (48 s o más),
se iguala a -16 LUFS con pico real de -1 dBFS como mucho y se escribe en OGG de menos de 3 MB.
Se instala la que mejor mide (`--elige N` pone otra, sin pedir nada) y se apunta todo en
<proyecto>/audio/musica.json. Si ninguna pasa, el audio que hubiera no se toca.

--ensayo enseña las peticiones y no manda ni escribe nada.

La clave la añade el entorno a la petición o, si existe, se lee de ELEVENLABS_API_KEY. No se
enseña ni se guarda. Hacen falta numpy y ffmpeg (o `pip install imageio-ffmpeg`).
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import http.client
import json
import math
import os
import pathlib
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

try:
    import numpy as np

    import sonido
except ImportError as e:
    sys.exit(f"Falta {e.name}: pip install numpy")

# ------------------------------------------------------------------ los encargos

#: lo que comparten los tres: es lo que hace que la toma se pueda poner en bucle en un juego
COMUN = (
    "Starts straight away with the full groove on the first beat, with no intro. Constant energy and the same "
    "instrumentation from the first bar to the last: no breakdown, no build-up, no drop, no ending, no final chord, "
    "no fade-out, no ritardando, strictly steady tempo, so that it can loop seamlessly. One short, simple hook that "
    "is memorable on first listen and keeps coming back in regular 8-bar phrases. Clean, bright, uncluttered mix "
    "that reads clearly on a phone speaker, with present mids, restrained sub-bass and room left for game sound "
    "effects. Instrumental only: no vocals, no spoken words, no sound effects."
)

#: destinos = (proyecto, fichero sin .ogg). Las tomas se guardan en el primero.
PIEZAS = {
    "campo": {
        "bpm": 112,
        "segundos": 100,
        "destinos": (("spin-tops-for-animals", "musica"),),
        "encargo": (
            "Cheerful, silly background music for a children's farm game. 112 BPM, C major, 4/4. Bouncy strummed "
            "ukulele, a catchy whistled lead melody doubled by glockenspiel, handclaps on the backbeat and a hopping "
            "upright double bass. A sunny farmyard full of dizzy, wobbly animals: playful, goofy and warm."
        ),
    },
    "pista": {
        "bpm": 120,
        "segundos": 100,
        "destinos": (("toy-car-loop", "musica"),),
        "encargo": (
            "Playful playroom funk-pop for a toy car racing game. 120 BPM, G major, 4/4. A toy piano plays a catchy "
            "lead hook, with funky clavinet stabs, springy slap bass, wooden temple blocks clicking like little "
            "wheels and a round, soft synth answering the melody over a tight, light drum groove. Little toy cars "
            "zooming round and round their track: bouncy, forward-moving and fun."
        ),
    },
    "nyx": {
        "bpm": 132,
        "segundos": 80,
        "destinos": (("spin-tops-for-animals", "nyx"), ("toy-car-loop", "nyx")),
        "encargo": (
            "Mischievous chase music for a family game: a cheeky thief cat is on the run. 132 BPM, D minor, 4/4. "
            "Sneaky plucked pizzicato strings, a swaggering baritone saxophone riff, muted trumpet stabs, fast cymbals "
            "and rolling timpani. Playful cartoon suspense: urgent and exciting but always funny and light-hearted, "
            "never dark, scary or sinister."
        ),
    },
}

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ELEVEN = "https://api.elevenlabs.io"
CLAVE = os.environ.get("ELEVENLABS_API_KEY", "").strip()
MODELO = "music_v2_5"
#: 192 kbps pide plan Creator o superior; si la API no lo admite se baja una sola vez
FORMATOS = ("mp3_44100_192", "mp3_44100_128")
INTENTOS = 3
MAX_TOMAS = 10

SR = sonido.SR
OBJETIVO = sonido.OBJETIVO
TECHO_PICO = -1.0
TOPE_OGG = 3 * 1024 * 1024
MINIMO_BUCLE = 48.0
#: fundido de la unión y cuánto antes del golpe se corta, para no partir su ataque
FUNDIDO = round(0.05 * SR)
ANTES = round(0.012 * SR)
#: límites de una toma buena
LIMITES = {"parecido": 0.55, "salto": 2.0, "clic_db": 6.0, "nivel_db": 4.0, "hueco_db": -10.0}


class Fallo(Exception):
    """Algo que la persona tiene que saber: se enseña tal cual."""


class Parar(Fallo):
    """No se manda ninguna petición más: la siguiente fallaría igual o gastaría a ciegas."""


class SinBucle(Fallo):
    pass


def tapa(texto: str) -> str:
    """Por si la API devuelve la clave en un error: ni se enseña ni se guarda."""
    return texto.replace(CLAVE, "***") if CLAVE else texto


def di(texto: str = "") -> None:
    print(tapa(texto), flush=True)


def relativa(ruta: pathlib.Path) -> str:
    return ruta.relative_to(RAIZ).as_posix()


def escribe(ruta: pathlib.Path, datos: bytes) -> None:
    """De una vez: si se corta queda el fichero viejo o el nuevo, nunca medio."""
    ruta.parent.mkdir(parents=True, exist_ok=True)
    copia = ruta.with_name(f".{ruta.name}.{os.getpid()}.tmp")
    copia.write_bytes(datos)
    os.replace(copia, ruta)


def resumen(datos: bytes) -> str:
    return hashlib.sha256(datos).hexdigest()[:16]


def peticion_de(pieza: str) -> dict:
    p = PIEZAS[pieza]
    return {
        "prompt": f"{p['encargo']} {COMUN}",
        "music_length_ms": p["segundos"] * 1000,
        "model_id": MODELO,
        "force_instrumental": True,
    }


def huella_de(pieza: str) -> str:
    """Si cambia el encargo, la duración o el modelo, las tomas anteriores ya no cuentan."""
    return resumen(json.dumps(peticion_de(pieza), sort_keys=True).encode())[:8]


# ------------------------------------------------------------------ hablar con ElevenLabs


class SinRedirecciones(urllib.request.HTTPRedirectHandler):
    """La cabecera con la clave no puede acabar en otra dirección."""

    def redirect_request(self, *_):
        return None


def motivo(cuerpo: bytes) -> str:
    """El mensaje de error de la API, venga en la forma que venga."""
    # se tapa antes de recortar: un trozo de clave ya no se reconocería
    texto = tapa(cuerpo.decode("utf-8", "replace").strip())
    try:
        datos = json.loads(texto)
        detalle = datos.get("detail", datos)
        if isinstance(detalle, list):
            return "; ".join(
                f"{'.'.join(map(str, e.get('loc', [])))}: {e.get('msg', '')}" if isinstance(e, dict) else str(e)
                for e in detalle
            )[:600]
        if isinstance(detalle, dict):
            sugerido = (detalle.get("data") or {}).get("prompt_suggestion")
            frase = ": ".join(str(detalle[c]) for c in ("status", "message") if detalle.get(c))
            if sugerido:
                frase += f" · encargo que propone la API: «{sugerido}»"
            return (frase or texto)[:600]
        return str(detalle)[:600]
    except (ValueError, AttributeError):
        return re.sub(r"<[^>]*>|\s+", " ", texto).strip()[:300]


class Api:
    def __init__(self):
        self.base = os.environ.get("ELEVENLABS_API_BASE", ELEVEN).rstrip("/")
        pruebas = self.base != ELEVEN
        if pruebas:
            partes = urllib.parse.urlsplit(self.base)
            if partes.scheme != "http" or partes.hostname != "127.0.0.1":
                raise Fallo("ELEVENLABS_API_BASE es sólo para las pruebas y tiene que ser http://127.0.0.1:puerto.")
        if not re.fullmatch(r"[!-~]*", CLAVE):
            raise Fallo("ELEVENLABS_API_KEY lleva espacios o letras que no son de una clave: cópiala otra vez.")
        #: en las pruebas las esperas se encogen
        self.prisa = float(os.environ.get("MUSICA_PRISA", "1")) if pruebas else 1.0
        self.abre = urllib.request.build_opener(
            SinRedirecciones(), *([urllib.request.ProxyHandler({})] if pruebas else [])
        ).open
        self.formato = 0

    def compone(self, cuerpo: dict, destino: pathlib.Path) -> str:
        """Pide una toma y la escribe en `destino` según llega. Devuelve el formato usado."""
        datos = json.dumps(cuerpo).encode()
        cabeceras = {"Content-Type": "application/json", "Accept": "audio/mpeg", "User-Agent": "musica/1.0"}
        if CLAVE:
            cabeceras["xi-api-key"] = CLAVE
        intento = 1
        while True:
            formato = FORMATOS[self.formato]
            url = f"{self.base}/v1/music?output_format={formato}"
            pide = urllib.request.Request(url, data=datos, headers=cabeceras, method="POST")
            espera = None
            try:
                with self.abre(pide, timeout=600) as r:
                    self.recibe(r, destino)
                return formato
            except urllib.error.HTTPError as e:
                codigo, espera = e.code, e.headers.get("retry-after")
                try:
                    detalle = motivo(e.read())
                except (http.client.HTTPException, OSError):
                    detalle = ""
            except urllib.error.URLError as e:
                # urllib sólo envuelve así lo que falla antes de que la petición salga entera
                codigo, detalle = 0, tapa(str(e.reason))
                if "Tunnel connection failed" in detalle or "request blocked" in detalle:
                    raise Parar(f"La red de este entorno no deja llegar a api.elevenlabs.io ({detalle}).") from None
                if "CERTIFICATE_VERIFY_FAILED" in detalle:
                    raise Parar("Python no puede comprobar el certificado de api.elevenlabs.io.") from None
            except (http.client.HTTPException, OSError) as e:
                raise Parar(
                    f"La petición salió pero no ha llegado respuesta ({type(e).__name__}). No se repite sola: "
                    "ElevenLabs puede haberla cobrado. Mira el historial de la cuenta antes de volver a lanzarlo."
                ) from None

            dice = f" ElevenLabs dice: «{detalle}»." if detalle else ""
            if codigo in (400, 422) or (codigo == 403 and re.search(r"output.?format|mp3_44100", detalle, re.I)):
                del_formato = re.search(r"output.?format|mp3_44100|model", detalle, re.I)
                if del_formato and self.formato == 0:
                    self.formato = 1
                    di(f"    ! No admite la petición ({codigo}).{dice} Se prueba una vez con {FORMATOS[1]}.")
                    continue
                if del_formato:
                    raise Parar(f"Tampoco la admite así ({codigo}).{dice}")
                raise Fallo(f"ElevenLabs no admite el encargo ({codigo}).{dice}")
            if codigo in (401, 402, 403):
                raise Parar(
                    f"ElevenLabs no deja componer ({codigo}): falta la clave, la clave no tiene el permiso «Music "
                    "Generation», o la cuenta no tiene un plan de pago (o créditos) para la API de música. Si la clave "
                    f"la pone el entorno, mira que esté guardada para api.elevenlabs.io; si no, ELEVENLABS_API_KEY.{dice}"
                )
            if codigo not in (0, 408, 429) and codigo < 500:
                raise Parar(f"Respuesta inesperada de ElevenLabs ({codigo}).{dice}")
            segundos = float(espera) if espera and re.fullmatch(r"\d+(\.\d+)?", espera) else 5.0 * 3 ** (intento - 1)
            if intento >= INTENTOS or segundos > 300:
                que = "no hay conexión" if codigo == 0 else f"sigue fallando ({codigo})"
                raise Parar(f"ElevenLabs {que} tras {intento} intentos: repite la orden más tarde.{dice}")
            di(f"    … {'pide calma' if codigo == 429 else 'algo ha fallado'} ({codigo or detalle}): otra vez en {segundos:.0f} s")
            time.sleep(segundos * self.prisa)
            intento += 1

    def recibe(self, r, destino: pathlib.Path) -> None:
        """A partir de aquí la toma está pagada: lo que llegue se queda en disco pase lo que pase."""
        esperado = r.headers.get("content-length")
        parte = destino.with_suffix(".parte")
        recibidos, cortada, primero = 0, False, b""
        try:
            with open(parte, "wb") as f:
                try:
                    while trozo := r.read(65536):
                        primero = primero or trozo[:300]
                        recibidos += f.write(trozo)
                except http.client.IncompleteRead as e:
                    f.write(e.partial)
                    cortada = True
                except (http.client.HTTPException, OSError):
                    cortada = True
        except KeyboardInterrupt:
            os.replace(parte, destino.with_suffix(".cortada.mp3"))
            raise
        cortada = cortada or bool(esperado and recibidos < int(esperado))
        if cortada:
            os.replace(parte, destino.with_suffix(".cortada.mp3"))
            raise Parar(
                f"La descarga se ha cortado a los {recibidos / 1024:.0f} KB. La toma está cobrada y no se vuelve a "
                f"pedir: lo recibido queda en {relativa(destino.with_suffix('.cortada.mp3'))} y se aprovecha si da "
                "para un bucle. Para pedir otra, sube --tomas."
            )
        if not recibidos or primero.lstrip().startswith((b"{", b"<")):
            parte.unlink()
            raise Parar(f"ElevenLabs contesta sin audio: «{motivo(primero)}».")
        os.replace(parte, destino)


# ------------------------------------------------------------------ las tomas en disco


def carpeta_tomas(pieza: str) -> pathlib.Path:
    return RAIZ / PIEZAS[pieza]["destinos"][0][0] / "audio" / "tomas"


def tomas_en_disco(pieza: str) -> dict[int, pathlib.Path]:
    """Número de toma → original. Las cortadas cuentan: se pagaron igual."""
    forma = re.compile(rf"{pieza}-{huella_de(pieza)}-(\d+)\.(mp3|cortada\.mp3|parte)")
    halladas = {}
    carpeta = carpeta_tomas(pieza)
    for ruta in sorted(carpeta.iterdir()) if carpeta.is_dir() else []:
        if m := forma.fullmatch(ruta.name):
            halladas[int(m[1])] = ruta
    return halladas


def lee_ficha(proyecto: str) -> dict:
    ruta = RAIZ / proyecto / "audio" / "musica.json"
    if not ruta.exists():
        return {"origen": "elevenlabs", "pistas": {}}
    try:
        ficha = json.loads(ruta.read_text(encoding="utf-8"))
        assert isinstance(ficha["pistas"], dict)
    except (OSError, ValueError, KeyError, TypeError, AssertionError):
        raise Fallo(f"{relativa(ruta)} está estropeado: arréglalo o bórralo antes de seguir.") from None
    return ficha


def apuntado(pieza: str) -> dict:
    """Lo que musica.json dice de esta pieza, si es del mismo encargo."""
    hallado = {}
    for proyecto, nombre in PIEZAS[pieza]["destinos"]:
        entrada = lee_ficha(proyecto)["pistas"].get(nombre, {})
        if entrada.get("huella_encargo") == huella_de(pieza) and entrada.get("pedidas", 0) > hallado.get("pedidas", 0):
            hallado = entrada
    return hallado


def pagadas(pieza: str) -> set[int]:
    """Las apuntadas cuentan aunque falte el original: tomas/ no viaja con el repositorio."""
    return set(tomas_en_disco(pieza)) | set(range(1, apuntado(pieza).get("pedidas", 0) + 1))


def faltan(pieza: str, tomas: int) -> list[int]:
    hay = pagadas(pieza)
    siguiente = max(hay, default=0) + 1
    return list(range(siguiente, siguiente + max(0, tomas - len(hay))))


def pide(api: Api, pieza: str, numero: int) -> None:
    carpeta = carpeta_tomas(pieza)
    carpeta.mkdir(parents=True, exist_ok=True)
    destino = carpeta / f"{pieza}-{huella_de(pieza)}-{numero}.mp3"
    cuerpo = peticion_de(pieza)
    di(f"  toma {numero}: pidiendo {cuerpo['music_length_ms'] / 1000:.0f} s (puede tardar unos minutos)…")

    def anota(formato: str) -> None:
        ficha = {"fecha": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"), "formato": formato}
        escribe(destino.with_suffix(".json"), json.dumps(ficha).encode())

    try:
        anota(api.compone(cuerpo, destino))
    except (Parar, KeyboardInterrupt):
        if numero in tomas_en_disco(pieza):
            anota(FORMATOS[api.formato])
        raise
    di(f"    guardada en {relativa(destino)} ({destino.stat().st_size / 1024:.0f} KB)")


# ------------------------------------------------------------------ escuchar la toma

PASO = SR // 100  # 10 ms


def prepara_ffmpeg() -> str:
    """Se comprueba antes de pedir nada: sin ffmpeg se gastarían créditos para nada."""
    try:
        ruta = sonido.ffmpeg()
    except ImportError:
        raise Fallo("Falta ffmpeg. Instálalo o usa el de PyPI: pip install imageio-ffmpeg") from None
    lista = subprocess.run([ruta, "-hide_banner", "-encoders"], capture_output=True, text=True).stdout
    if "libvorbis" not in lista:
        raise Fallo("Este ffmpeg no sabe escribir OGG Vorbis (libvorbis): pip install imageio-ffmpeg")
    if not shutil.which("ffmpeg"):
        di("No hay ffmpeg en el sistema: se usa el que trae imageio-ffmpeg (PyPI).")
    return ruta


def lee_audio(ruta: pathlib.Path) -> np.ndarray:
    orden = [sonido.ffmpeg(), "-v", "quiet", "-i", str(ruta), "-f", "f32le", "-ar", str(SR), "-ac", "2", "-"]
    crudo = subprocess.run(orden, stdout=subprocess.PIPE, check=False).stdout
    x = np.frombuffer(crudo[: len(crudo) // 8 * 8], "<f4").reshape(-1, 2).astype(float)
    if len(x) < SR or not np.isfinite(x).all():
        raise SinBucle("no se puede decodificar o no tiene ni un segundo")
    return x


def recorta(x: np.ndarray) -> np.ndarray:
    """Quita el silencio de las puntas, medido respecto a lo que suena la pista."""
    n = len(x) // PASO
    nivel = 10 * np.log10((x[: n * PASO] ** 2).reshape(n, -1).mean(axis=1) + 1e-12)
    suena = np.flatnonzero(nivel > max(-60.0, np.percentile(nivel, 90) - 40))
    if not len(suena):
        raise SinBucle("está en silencio")
    return x[suena[0] * PASO : (suena[-1] + 1) * PASO]


def espectros(mono: np.ndarray, ancho: int, paso: int):
    """Módulo del espectro por tandas; la ventana k queda centrada en la muestra k·paso."""
    vistas = np.lib.stride_tricks.sliding_window_view(np.pad(mono, ancho // 2), ancho)[::paso]
    ventana = np.hanning(ancho)
    for i in range(0, len(vistas), 1_000):
        yield np.abs(np.fft.rfft(vistas[i : i + 1_000] * ventana, axis=1))


def rasgos(mono: np.ndarray) -> dict[str, np.ndarray]:
    """Cada 10 ms: golpes (todos y graves), energía por bandas y por notas, y volumen."""
    f = np.fft.rfftfreq(2_048, 1 / SR)
    bordes = np.geomspace(60, 12_000, 25)
    reparto = np.array([(f >= a) & (f < max(b, a + SR / 2_048)) for a, b in zip(bordes, bordes[1:])], float)
    reparto /= np.maximum(reparto.sum(axis=1, keepdims=True), 1)
    bandas = np.concatenate([m @ reparto.T for m in espectros(mono, 2_048, PASO)])
    sube = np.maximum(0, np.diff(np.log1p(100 * bandas), axis=0, prepend=0))
    golpes, graves = sube.sum(axis=1), sube[:, bordes[1:] <= 200].sum(axis=1)

    f = np.fft.rfftfreq(8_192, 1 / SR)
    util = (f >= 130) & (f < 2_100)
    clase = np.round(12 * np.log2(f[util] / 440) + 69).astype(int) % 12
    reparto = np.array([clase == c for c in range(12)], float)
    notas = np.concatenate([m[:, util] @ reparto.T for m in espectros(mono, 8_192, PASO)])

    n = len(golpes)
    trozos = np.pad(mono, (0, max(0, n * PASO - len(mono))))[: n * PASO].reshape(n, PASO)
    return {
        "golpes": np.maximum(0, golpes - np.convolve(golpes, np.ones(100) / 100, "same")),
        "graves": graves,
        "bandas": 20 * np.log10(bandas + 1e-4),
        "notas": notas[:n],
        "potencia": (trozos**2).mean(axis=1),
    }


def subidas(mono: np.ndarray) -> np.ndarray:
    """Ataques al milisegundo, para afinar dónde se corta."""
    paso = SR // 1_000
    n = len(mono) // paso
    energia = np.convolve((mono[: n * paso] ** 2).reshape(n, paso).mean(axis=1), np.ones(5) / 5, "same")
    return np.maximum(0, np.diff(np.log(energia + 1e-7), prepend=math.log(1e-7)))


def pulso(golpes: np.ndarray, finos: np.ndarray, bpm: int) -> tuple[float, float]:
    """Duración del pulso y momento del primero, en segundos.

    Se busca la frecuencia que mejor explica los golpes de toda la pieza, cerca del tempo
    pedido: con medio minuto o más, el error no llega a descuadrar un compás.
    """
    t = np.arange(len(golpes)) * PASO / SR
    senal = golpes - golpes.mean()

    def fuerza(tempos: np.ndarray) -> np.ndarray:
        total = np.zeros(len(tempos))
        for armonico, peso in ((1, 1.0), (2, 0.5)):
            for i in range(0, len(tempos), 200):
                giro = np.exp(-2j * np.pi * np.outer(tempos[i : i + 200] / 60 * armonico, t))
                total[i : i + 200] += peso * np.abs(giro @ senal)
        return total * np.exp(-0.5 * (np.log2(tempos / bpm) / 0.15) ** 2)

    gruesos = np.arange(60, 200, 0.2)
    mejor = gruesos[np.argmax(fuerza(gruesos))]
    afinados = np.arange(mejor - 0.3, mejor + 0.3, 0.005)
    periodo = 60 / float(afinados[np.argmax(fuerza(afinados))])

    def a_pulso(senal: np.ndarray, por_segundo: float, fases: np.ndarray) -> float:
        k = np.arange(int(len(senal) / por_segundo / periodo))
        donde = (fases[:, None] + k * periodo) * por_segundo
        return float(fases[np.argmax(np.interp(donde, np.arange(len(senal)), senal).mean(axis=1))])

    fase = a_pulso(golpes, SR / PASO, np.arange(0, periodo, 0.005))
    fase = a_pulso(finos, 1_000, fase + np.arange(-0.05, 0.05, 0.001))
    return periodo, fase % periodo


def por_pulsos(r: dict, tiempos: np.ndarray, periodo: float) -> dict[str, np.ndarray]:
    cortes = [(round(t * 100), max(round(t * 100) + 1, round((t + periodo) * 100))) for t in tiempos]
    medias = {k: np.array([r[k][a:b].mean(axis=0) for a, b in cortes]) for k in ("bandas", "notas", "potencia", "graves")}
    medias["nivel"] = 10 * np.log10(medias.pop("potencia") + 1e-10)
    # sólo la forma del espectro: una entrada floja o un final fundido no cambian de qué pasaje se trata
    medias["bandas"] -= medias["bandas"].mean(axis=1, keepdims=True)
    # sin la media, dos acordes distintos dejan de parecerse aunque compartan el ruido de fondo
    notas = medias["notas"] - medias["notas"].mean(axis=1, keepdims=True)
    medias["notas"] = notas / np.maximum(np.linalg.norm(notas, axis=1, keepdims=True), 1e-9)
    return medias


def primer_tiempo(p: dict) -> int:
    """Cuál de cada cuatro pulsos abre compás: donde más pegan los graves y cambia el acorde."""
    cambio = np.concatenate(([0.0], 1 - (p["notas"][1:] * p["notas"][:-1]).sum(axis=1)))
    graves = p["graves"] / max(p["graves"].mean(), 1e-9)
    cambio = cambio / max(cambio.mean(), 1e-9)
    return int(np.argmax([(graves[k::4] + cambio[k::4]).mean() for k in range(4)]))


def parecido(p: dict, i: int, j: int) -> float:
    """De 0 a 1: cuánto se parece lo que rodea al pulso i a lo que rodea al pulso j.

    Al saltar de j a i, lo que sonaba antes de j tiene que valer como antesala de i.
    """
    total = pesos = 0.0
    n = len(p["nivel"])
    mudo = float(np.median(p["nivel"])) - 20
    for d in range(-4, 8):
        if 0 <= i + d < n and 0 <= j + d < n and p["nivel"][i + d] > mudo and p["nivel"][j + d] > mudo:
            peso = 1 / (1 + abs(d + 0.5) / 4)
            notas = max(0.0, float(p["notas"][i + d] @ p["notas"][j + d]))
            timbre = max(0.0, 1 - float(np.abs(p["bandas"][i + d] - p["bandas"][j + d]).mean()) / 12)
            total += peso * (0.6 * notas + 0.4 * timbre)
            pesos += peso
    return total / pesos if pesos else 0.0


def candidatos(p: dict, tiempos: np.ndarray, periodo: float, largo: int) -> list[tuple[float, int, int]]:
    """(nota, pulso de inicio, pulso de fin), de mejor a peor, siempre a compases enteros."""
    n = len(tiempos)
    mediana = float(np.median(p["nivel"]))
    # la entrada suave y el fundido final quedan fuera: el bucle empieza y acaba a toda energía
    llenos = p["nivel"] > mediana - 6
    compases = np.array([10 * math.log10(np.mean(10 ** (p["nivel"][k : k + 4] / 10))) for k in range(max(1, n - 3))])
    # con holgura: a 120 BPM, 24 compases son 48 s justos y el redondeo no debe dejarlos fuera
    minimo = math.ceil(MINIMO_BUCLE / (4 * periodo) - 0.02) * 4
    primero = primer_tiempo(p)
    halladas = []
    for i in range(primero, n, 4):
        if round(tiempos[i] * SR) - ANTES < FUNDIDO or not llenos[i : i + 4].all():
            continue
        for j in range(i + minimo, n + 1, 4):
            if round(tiempos[0] * SR + j * periodo * SR) > largo or not llenos[j - 4 : j].all():
                continue
            hueco = float(compases[i : j - 3 : 4].min()) - float(np.median(compases))
            # las frases suelen ir de cuatro y de ocho compases
            frase = 0.02 * ((j - i) % 16 == 0) + 0.01 * ((j - i) % 32 == 0)
            nota = parecido(p, i, j) - 0.01 * max(0.0, -hueco - 4) + 0.08 * (j - i) / n + frase
            halladas.append((nota, i, j))
    return sorted(halladas, reverse=True)


def coseno(a: np.ndarray, b: np.ndarray) -> float:
    # sin np.dot: con vectores así, los hilos de BLAS tardan más en repartirse que en sumar
    return float((a * b).sum()) / max(math.sqrt(float((a * a).sum() * (b * b).sum())), 1e-9)


def desfase(finos: np.ndarray, mono: np.ndarray, a: int, b: int) -> tuple[int, float]:
    """Cuántas muestras hay que mover `b` para que sus ataques caigan como los de `a`."""
    ma, mb = a * 1_000 // SR, b * 1_000 // SR
    desde, hasta, margen = -min(800, ma, mb), 800, 40

    def trozo(centro: int) -> np.ndarray:
        t = np.zeros(hasta - desde)
        x = finos[max(0, centro + desde) : max(0, centro + hasta)]
        t[: len(x)] = x
        return t - t.mean()

    va = trozo(ma)
    notas = [coseno(va, trozo(mb + d)) for d in range(-margen, margen + 1)]
    mejor = int(np.argmax(notas))
    movido = (mejor - margen) * SR // 1_000
    # si de verdad es el mismo pasaje, la onda entera permite afinar por debajo del milisegundo
    w, fino = SR // 5, SR // 1_000
    if a >= w and b + movido >= w + fino and b + movido + w + fino <= len(mono) and a + w <= len(mono):
        ref = mono[a - w : a + w]
        ondas = [coseno(ref, mono[b + movido + d - w : b + movido + d + w]) for d in range(-fino, fino + 1, 4)]
        if max(ondas) > 0.6:
            movido += int(np.argmax(ondas)) * 4 - fino
    return movido, max(notas)


def bucle(x: np.ndarray, bpm: int) -> dict:
    """Elige el tramo y lo devuelve ya cosido."""
    mono = x.mean(axis=1)
    if len(x) / SR < MINIMO_BUCLE + 1:
        raise SinBucle(f"sólo tiene {len(x) / SR:.0f} s de música y hacen falta {MINIMO_BUCLE:.0f}")
    r, finos = rasgos(mono), subidas(mono)
    periodo, fase = pulso(r["golpes"], finos, bpm)
    tiempos = np.arange(fase, len(x) / SR - 0.5 * periodo, periodo)
    p = por_pulsos(r, tiempos, periodo)
    lista = candidatos(p, tiempos, periodo, len(x))
    if not lista:
        raise SinBucle(f"no hay {MINIMO_BUCLE:.0f} s seguidos a toda energía en compases enteros")
    mejores = []
    for nota, i, j in lista[:12]:
        s = round(tiempos[i] * SR) - ANTES
        e = s + round((j - i) * periodo * SR)
        movido, ajuste = desfase(finos, mono, s + ANTES, e + ANTES)
        e = min(len(x), e + movido)
        mejores.append((nota + 0.1 * ajuste, s, e, i, j))
    _, s, e, i, j = max(mejores)

    y = x[s:e].copy()
    # la cola se funde con lo que precede al inicio: al dar la vuelta, la onda sigue sola
    sale, entra = x[e - FUNDIDO : e], x[s - FUNDIDO : s]
    igual = coseno(sale, entra)
    t = ((np.arange(FUNDIDO) + 0.5) / FUNDIDO)[:, None]
    if igual > 0.5:
        y[-FUNDIDO:] = sale * (1 - t) + entra * t
    else:
        y[-FUNDIDO:] = sale * np.cos(t * np.pi / 2) + entra * np.sin(t * np.pi / 2)

    compases = [10 * math.log10(np.mean(10 ** (p["nivel"][k : k + 4] / 10))) for k in range(i, j - 3, 4)]
    return {
        "audio": y,
        "origen": x,
        "inicio": s,
        "fin": e,
        "compases": (j - i) // 4,
        "bpm": 60 / periodo,
        "parecido": parecido(p, i, j),
        "hueco_db": min(compases) - float(np.median(compases)),
    }


# ------------------------------------------------------------------ masterizar y medir


def pico_real(x: np.ndarray) -> float:
    """dBFS entre muestras (sobremuestreo por 4, BS.1770), contando la vuelta del bucle."""
    ancho = np.pad(x, ((32, 32), (0, 0)), mode="wrap")
    pico = float(np.abs(x).max())
    n = np.arange(-24, 24)
    for fase in (0.25, 0.5, 0.75):
        h = np.sinc(n + fase) * np.cos(np.pi * (n + fase) / 49) ** 2
        for canal in range(2):
            pico = max(pico, float(np.abs(np.convolve(ancho[:, canal], h, "same")[32:-32]).max()))
    return sonido.db(pico)


def codifica(x: np.ndarray) -> bytes:
    """Como sonido.codifica, pero bajando la calidad lo justo para no pasar de 3 MB."""
    for calidad in (6, 5, 4, 3, 2, 1):
        orden = [sonido.ffmpeg(), "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1"]
        orden += ["-c:a", "libvorbis", "-q:a", str(calidad), "-fflags", "+bitexact", "-flags:a", "+bitexact", "-f", "ogg", "-"]
        ogg = subprocess.run(orden, input=x.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True).stdout
        if len(ogg) < TOPE_OGG:
            break
    return ogg


def masteriza(y: np.ndarray) -> tuple[bytes, np.ndarray, float, float]:
    """A -16 LUFS sin pasar de -1 dBFS de pico real, medido ya descomprimido."""
    y = y - y.mean(axis=0)
    techo = 10 ** (-1.8 / 20)
    ganancia = 10 ** ((OBJETIVO - sonido.lufs(y)) / 20)
    for _ in range(4):
        for _ in range(3):
            # lo que quita el limitador se devuelve
            z = sonido.limita(y * ganancia, techo)
            error = OBJETIVO - sonido.lufs(z)
            if abs(error) < 0.2:
                break
            ganancia *= 10 ** (error / 20)
        ogg = codifica(z)
        oido = sonido.descodifica(ogg)
        pico = pico_real(oido)
        if pico <= TECHO_PICO:
            break
        techo *= 10 ** (-(pico - TECHO_PICO + 0.2) / 20)
    return ogg, oido, ganancia, pico


def mide_union(oido: np.ndarray, toma: dict, ganancia: float) -> dict[str, float]:
    """Lo que se oye al dar la vuelta, comparado con ese mismo momento en el original."""
    medio = SR // 2
    junta = np.vstack((oido[-medio:], oido[:medio]))
    saltos = np.abs(np.diff(junta, axis=0)).max(axis=1)
    salto = saltos[medio - 1] / max(float(np.percentile(saltos[medio - 2_400 : medio + 2_400], 99)), 1e-9)

    def agudos(trozo: np.ndarray) -> np.ndarray:
        """Energía aguda cada 5 ms: un clic es casi todo agudos."""
        corte = sonido.biquad("alto", 7_000)
        e = (sonido.filtra(trozo, corte, corte) ** 2).sum(axis=1)
        return e[: len(e) // 240 * 240].reshape(-1, 240).sum(axis=1)

    ahora = agudos(junta)
    centro = slice(medio // 240 - 1, medio // 240 + 1)
    antes = float(np.percentile(ahora, 95)) * 0.1
    for corte in (toma["inicio"], toma["fin"]):
        x = toma["origen"][max(0, corte - medio) : corte + medio] * ganancia
        x = np.pad(x, ((max(0, medio - corte), max(0, 2 * medio - len(x) - max(0, medio - corte))), (0, 0)))
        antes = max(antes, float(agudos(x)[centro].max()))
    clic = 10 * math.log10((float(ahora[centro].max()) + 1e-9) / (antes + 1e-9))

    compas = len(oido) // toma["compases"]
    rms = lambda t: sonido.db(math.sqrt(float((t**2).mean())))
    return {"salto": float(salto), "clic_db": clic, "nivel_db": abs(rms(oido[-compas:]) - rms(oido[:compas]))}


def procesa(ruta: pathlib.Path, bpm: int) -> tuple[bytes, dict]:
    """De un original a un OGG en bucle con sus medidas y lo que no cumple."""
    toma = bucle(recorta(lee_audio(ruta)), bpm)
    ogg, oido, ganancia, pico = masteriza(toma["audio"])
    m = {
        "segundos": len(oido) / SR,
        "compases": toma["compases"],
        "bpm": toma["bpm"],
        "parecido": toma["parecido"],
        "hueco_db": toma["hueco_db"],
        **mide_union(oido, toma, ganancia),
        "lufs": sonido.lufs(oido),
        "pico_real_db": pico,
        "kb": len(ogg) / 1024,
    }
    males = [
        que
        for mal, que in (
            (m["parecido"] < LIMITES["parecido"], "el final y el principio no casan"),
            (m["salto"] > LIMITES["salto"], "la unión da un salto"),
            (m["clic_db"] > LIMITES["clic_db"], "la unión hace clic"),
            (m["nivel_db"] > LIMITES["nivel_db"], "el volumen cambia en la unión"),
            (m["hueco_db"] < LIMITES["hueco_db"], "tiene un parón dentro"),
            (abs(m["lufs"] - OBJETIVO) > 0.7, "no llega a -16 LUFS"),
            (m["pico_real_db"] > TECHO_PICO, "el pico real pasa de -1 dBFS"),
            (len(ogg) >= TOPE_OGG, "pesa 3 MB o más"),
            (len(oido) != len(toma["audio"]), "cambia de longitud al codificar"),
        )
        if mal
    ]
    m["nota"] = (
        100 * m["parecido"]
        - 3 * m["nivel_db"]
        - max(0.0, m["clic_db"])
        - 5 * max(0.0, m["salto"] - 1)
        - max(0.0, -m["hueco_db"] - 4)
        - 100 * abs(m["bpm"] - bpm) / bpm
        + 10 * min(1.0, m["segundos"] / 80)
    )
    m = {k: round(float(v), 3) if isinstance(v, float) else v for k, v in m.items()}
    m["pegas"] = males
    return ogg, m


def cuenta_medidas(numero: int, m: dict) -> str:
    return (
        f"  toma {numero}: {m['segundos']:.1f} s ({m['compases']} compases a {m['bpm']:.1f} BPM) · casa {m['parecido']:.2f}"
        f" · salto {m['salto']:.2f}× · clic {m['clic_db']:+.1f} dB · {m['lufs']:.1f} LUFS · pico {m['pico_real_db']:.1f}"
        f" · {m['kb']:.0f} KB · nota {m['nota']:.0f}" + ("\n    ✗ " + "; ".join(m["pegas"]) if m["pegas"] else "")
    )


# ------------------------------------------------------------------ elegir e instalar


def al_dia(pieza: str) -> bool:
    """Lo instalado es lo que dicen las fichas y no falta ninguna toma por medir."""
    antes = apuntado(pieza)
    if not antes or not set(map(str, tomas_en_disco(pieza))) <= set(antes.get("tomas", {})):
        return False
    for proyecto, nombre in PIEZAS[pieza]["destinos"]:
        entrada = lee_ficha(proyecto)["pistas"].get(nombre, {})
        destino = RAIZ / proyecto / "audio" / f"{nombre}.ogg"
        if entrada.get("huella_ogg") != antes["huella_ogg"] or not destino.exists():
            return False
        if resumen(destino.read_bytes()) != antes["huella_ogg"]:
            return False
    return True


def instala(pieza: str, elige: int | None) -> bool:
    """Procesa las tomas y pone la mejor. Falso si no se ha podido dejar ninguna."""
    disco, antes = tomas_en_disco(pieza), apuntado(pieza)
    if elige is not None and elige not in disco:
        raise Fallo(f"No hay toma {elige} de {pieza}: están {', '.join(map(str, sorted(disco))) or 'ninguna'}.")
    if elige is None and disco and al_dia(pieza):
        di(f"  nada nuevo que medir: sigue puesta la toma {antes['toma']}.")
        return True
    if not disco:
        if antes:
            di(f"  ya está hecha (toma {antes['toma']}); los originales no están aquí. Para otra, sube --tomas.")
            return True
        di("  no hay ninguna toma: no se toca nada.")
        return False

    hechas, medidas = {}, dict(antes.get("tomas", {}))
    for numero, ruta in sorted(disco.items()):
        try:
            ogg, m = procesa(ruta, PIEZAS[pieza]["bpm"])
        except SinBucle as e:
            di(f"  toma {numero}: ✗ {e}")
            medidas[str(numero)] = {"pegas": [str(e)]}
            continue
        hechas[numero] = (ogg, m)
        medidas[str(numero)] = m
        di(cuenta_medidas(numero, m))

    a_mano = elige is not None
    if elige is None and antes and antes["toma"] not in disco:
        # la que está puesta no se puede volver a comparar aquí: sólo la desbanca una mejor
        mejora = [n for n, (_, m) in hechas.items() if not m["pegas"] and m["nota"] > antes["medidas"]["nota"]]
        if antes.get("elegida_a_mano") or not mejora:
            di(f"  se queda la toma {antes['toma']}, que ya está puesta.")
            return True
    if elige is None and antes.get("elegida_a_mano") and antes["toma"] in hechas:
        elige, a_mano = antes["toma"], True
    if elige is None:
        buenas = [n for n, (_, m) in hechas.items() if not m["pegas"]]
        if not buenas:
            di("  ✗ ninguna toma pasa: lo que hubiera no se toca. Escúchalas en tomas/ y usa --elige N, o sube --tomas.")
            return False
        elige = max(buenas, key=lambda n: hechas[n][1]["nota"])
    elif elige not in hechas:
        raise Fallo(f"De la toma {elige} no sale un bucle: no se instala.")
    elif hechas[elige][1]["pegas"]:
        di(f"  ! la toma {elige} se pone porque la has elegido, aunque: {'; '.join(hechas[elige][1]['pegas'])}")

    ogg, m = hechas[elige]
    datos = disco[elige].with_name(f"{pieza}-{huella_de(pieza)}-{elige}.json")
    origen = json.loads(datos.read_text(encoding="utf-8")) if datos.exists() else {}
    fecha = datetime.datetime.fromtimestamp(disco[elige].stat().st_mtime, datetime.timezone.utc)
    entrada = {
        "pieza": pieza,
        "encargo": peticion_de(pieza)["prompt"],
        "modelo": MODELO,
        "formato": origen.get("formato", ""),
        "segundos_pedidos": PIEZAS[pieza]["segundos"],
        "fecha": origen.get("fecha") or fecha.isoformat(timespec="seconds"),
        "huella_encargo": huella_de(pieza),
        "huella_ogg": resumen(ogg),
        "toma": elige,
        "elegida_a_mano": a_mano,
        "pedidas": max(pagadas(pieza)),
        "medidas": m,
        "tomas": medidas,
    }
    for proyecto, nombre in PIEZAS[pieza]["destinos"]:
        ficha = lee_ficha(proyecto)
        ficha["pistas"][nombre] = entrada
        destino = RAIZ / proyecto / "audio" / f"{nombre}.ogg"
        if not destino.exists() or destino.read_bytes() != ogg:
            escribe(destino, ogg)
        texto = tapa(json.dumps(ficha, ensure_ascii=False, indent="\t")) + "\n"
        escribe(destino.parent / "musica.json", texto.encode())
        di(f"  ✓ toma {elige} → {relativa(destino)}")
    return True


# ------------------------------------------------------------------ orden


def ensayo(piezas: list[str], tomas: int) -> None:
    total = segundos = 0
    for pieza in piezas:
        nuevas = faltan(pieza, tomas)
        cuerpo = peticion_de(pieza)
        total += len(nuevas)
        segundos += len(nuevas) * PIEZAS[pieza]["segundos"]
        di(f"\n== {pieza}: {len(pagadas(pieza))} ya pagadas, {len(nuevas)} peticiones")
        di(f"  POST {ELEVEN}/v1/music?output_format={FORMATOS[0]}")
        di(f"  xi-api-key: {'la de ELEVENLABS_API_KEY' if CLAVE else 'la añade el entorno'}")
        di("  " + json.dumps(cuerpo, ensure_ascii=False))
    di(f"\nEnsayo: serían {total} peticiones, {segundos} s de música. No se ha mandado ni escrito nada.")


def main() -> int:
    for salida in (sys.stdout, sys.stderr):
        salida.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("pieza", nargs="?", default="todas", choices=[*PIEZAS, "todas"])
    ap.add_argument("--tomas", type=int, default=2, help=f"tomas pagadas que debe haber de cada pieza (1-{MAX_TOMAS})")
    ap.add_argument("--ensayo", action="store_true", help="enseña lo que pediría, sin mandar ni escribir nada")
    ap.add_argument("--elige", type=int, metavar="N", help="instala la toma N de una pieza, sin pedir nada")
    args = ap.parse_args()
    if not 1 <= args.tomas <= MAX_TOMAS:
        ap.error(f"--tomas va de 1 a {MAX_TOMAS}")
    if args.elige is not None and args.pieza == "todas":
        ap.error("--elige necesita una pieza: campo, pista o nyx")
    piezas = list(PIEZAS) if args.pieza == "todas" else [args.pieza]
    mal = False
    try:
        if args.ensayo:
            ensayo(piezas, args.tomas)
            return 0
        api = Api()
        prepara_ffmpeg()
        plan = {p: [] if args.elige is not None else faltan(p, args.tomas) for p in piezas}
        total = sum(map(len, plan.values()))
        segundos = sum(len(n) * PIEZAS[p]["segundos"] for p, n in plan.items())
        di(f"Peticiones a ElevenLabs Music: {total} ({segundos} s de música; cada una gasta créditos).")
        if total and not CLAVE:
            di("ELEVENLABS_API_KEY no está: se cuenta con que el entorno añada la clave.")
        parado = False
        for pieza, numeros in plan.items():
            di(f"\n== {pieza}")
            try:
                for numero in numeros:
                    if parado:
                        break
                    try:
                        pide(api, pieza, numero)
                    except Parar as e:
                        parado = mal = True
                        di(f"  ✗ {e}")
                    except Fallo as e:
                        mal = True
                        di(f"  ✗ {e}")
                        break
                mal = not instala(pieza, args.elige) or mal
            except Fallo as e:
                mal = True
                di(f"  ✗ {e}")
            except Exception as e:  # sin la traza de Python: podría llevar las cabeceras
                mal = True
                linea = e.__traceback__
                while linea.tb_next:
                    linea = linea.tb_next
                di(f"  ✗ Error inesperado ({type(e).__name__}: {e}, línea {linea.tb_lineno}). Los originales siguen en tomas/.")
    except Fallo as e:
        mal = True
        di(f"✗ {e}")
    except KeyboardInterrupt:
        di("\nInterrumpido. Lo ya recibido está en tomas/ y no se vuelve a pedir.")
        return 130
    if not mal and args.pieza == "todas":
        di("\nPara subirlas a Roblox: paso `audio` de herramientas/publicar.py.")
    return 1 if mal else 0


if __name__ == "__main__":
    sys.exit(main())
