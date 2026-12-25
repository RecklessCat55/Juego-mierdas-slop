#!/usr/bin/env python3
"""Prueba musica.py contra un ElevenLabs de mentira en 127.0.0.1. Nunca sale a internet.

    python3 herramientas/musica_prueba.py [filtro]

Cada caso copia las herramientas a una carpeta temporal y ejecuta la orden de verdad: los
audios del repositorio no se tocan. El servidor sintetiza sobre la marcha un MP3 con lo que
suele estorbar (silencio en las puntas, entrada floja y fundido final) para ver que el bucle
sale limpio. Lo que mide el programa se vuelve a medir aquí, con el medidor de ffmpeg.
"""
from __future__ import annotations

import concurrent.futures
import functools
import json
import os
import pathlib
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
import traceback
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np

sys.dont_write_bytecode = True
import sonido

AQUI = pathlib.Path(__file__).resolve().parent
CLAVE = "clave-de-mentira-" + "Zq7+/" * 9
SPIN, TOY = "spin-tops-for-animals", "toy-car-loop"
SALIDAS = [(SPIN, "musica"), (TOY, "musica"), (SPIN, "nyx"), (TOY, "nyx")]
VIEJO = b"lo que habia antes"
SR = 44_100


# ------------------------------------------------------------------ la canción de mentira


@functools.lru_cache(None)
def cancion(bpm: int, ms: int, variante: int, clase: str = "buena") -> bytes:
    """Cuatro acordes, bombo, caja y una melodía de ocho compases, en MP3."""
    r = np.random.default_rng(bpm * 10 + variante)
    pulso = 60 / bpm
    total = ms * SR // 1000
    y = np.zeros(total + SR)

    def nota(midi: int, dur: float, ataque: float = 0.005) -> np.ndarray:
        t = np.arange(round(dur * SR)) / SR
        f = 440 * 2 ** ((midi - 69) / 12)
        onda = sum(a * np.sin(2 * np.pi * f * k * t) for k, a in ((1, 1.0), (2, 0.35), (3, 0.15)))
        return onda * np.minimum(1, t / ataque) * np.exp(-3 * t / dur)

    def pon(cuando: float, x: np.ndarray, fuerza: float) -> None:
        i = round(cuando * SR)
        n = max(0, min(len(x), len(y) - i))
        y[i : i + n] += fuerza * x[:n]

    t = np.arange(round(0.18 * SR)) / SR
    bombo = np.sin(2 * np.pi * (50 * t + 2 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.06)
    caja = r.standard_normal(round(0.12 * SR)) * np.exp(-np.arange(round(0.12 * SR)) / SR / 0.03)
    plato = np.diff(r.standard_normal(round(0.04 * SR) + 1)) * np.exp(-np.arange(round(0.04 * SR)) / SR / 0.01)
    acordes = [(48, 52, 55), (45, 48, 52), (41, 45, 48), (43, 47, 50)]
    escala = [72, 74, 76, 79, 81, 84]
    melodia = [escala[i] for i in r.integers(0, len(escala), 64)]

    entrada = 0.7
    for k in range(int((total / SR - entrada) / pulso)):
        ahora = entrada + k * pulso
        acorde = acordes[(k // 4) % 4]
        pon(ahora, bombo, 0.55 if k % 4 == 0 else 0.4)
        if k % 2:
            pon(ahora, caja, 0.12)
        pon(ahora + pulso / 2, plato, 0.08)
        if k % 2 == 0:
            pon(ahora, nota(acorde[0] - 12, pulso * 1.8), 0.22)
        for n in acorde:
            pon(ahora, nota(n + 12, pulso * 0.95, 0.02), 0.06)
        for medio in range(2):
            pon(ahora + medio * pulso / 2, nota(melodia[(k * 2 + medio) % 64], pulso * 0.6), 0.14)

    y = y[:total] + 0.002 * r.standard_normal(total)
    s = np.arange(total) / SR
    # silencio en las puntas, dos compases de entrada floja y fundido final
    y *= np.where(s < entrada + 8 * pulso, 0.3, 1.0) * (s >= entrada - 0.01)
    y *= np.clip((total / SR - 1.2 - s) / 5, 0, 1)
    if clase == "parones":
        # un parón de dos compases cada doce: no quedan 48 s seguidos
        y *= np.where((s / (4 * pulso)) % 12 > 10, 0.02, 1.0)
    elif clase == "muda":
        y *= 0
    estereo = np.stack((y, np.roll(y, 40)), axis=1).astype("<f4").tobytes()
    orden = [sonido.ffmpeg(), "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-"]
    orden += ["-c:a", "libmp3lame", "-b:a", "128k", "-f", "mp3", "-"]
    return subprocess.run(orden, input=estereo, stdout=subprocess.PIPE, check=True).stdout


# ------------------------------------------------------------------ el servidor


class Falso(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, guion=()):
        super().__init__(("127.0.0.1", 0), Peticion)
        #: qué contestar a cada petición, por orden; cuando se acaba, todo va bien
        self.guion = list(guion)
        self.pedidas: list[dict] = []
        self.servidas: dict[int, int] = {}
        threading.Thread(target=self.serve_forever, daemon=True).start()

    @property
    def base(self) -> str:
        return f"http://127.0.0.1:{self.server_address[1]}"


class Peticion(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def contesta(self, codigo: int, cuerpo: bytes, tipo="application/json", **cabeceras):
        self.send_response(codigo)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(cuerpo)))
        for nombre, valor in cabeceras.items():
            self.send_header(nombre.replace("_", "-"), valor)
        self.end_headers()
        self.wfile.write(cuerpo)

    def error(self, codigo: int, detalle, **cabeceras):
        self.contesta(codigo, json.dumps({"detail": detalle}).encode(), **cabeceras)

    def do_GET(self):
        self.server.pedidas.append({"metodo": "GET", "ruta": self.path, "cabeceras": dict(self.headers)})
        self.contesta(200, b"{}")

    def do_POST(self):
        crudo = self.rfile.read(int(self.headers["Content-Length"]))
        url = urllib.parse.urlsplit(self.path)
        cabeceras = {k.lower(): v for k, v in self.headers.items()}
        p = {"metodo": "POST", "ruta": url.path, "consulta": url.query, "cabeceras": cabeceras, "json": json.loads(crudo)}
        self.server.pedidas.append(p)
        accion = self.server.guion.pop(0) if self.server.guion else "buena"
        if accion == "401":
            # repite la clave, como haría un servidor descuidado
            clave = cabeceras.get("xi-api-key", "")
            self.error(401, {"status": "invalid_api_key", "message": f"Invalid API key {clave}"})
        elif accion == "429":
            self.error(429, {"status": "too_many_concurrent_requests", "message": "slow down"}, retry_after="1")
        elif accion == "500":
            self.error(500, "internal error")
        elif accion == "formato":
            self.error(422, [{"loc": ["query", "output_format"], "msg": "mp3_44100_192 is not available"}])
        elif accion == "modelo":
            self.error(400, {"status": "invalid_model", "message": "Unknown model_id"})
        elif accion == "encargo":
            self.error(400, {"status": "bad_prompt", "message": "Not allowed", "data": {"prompt_suggestion": "Try this"}})
        elif accion == "redirige":
            self.send_response(307)
            self.send_header("Location", self.server.destino + "/robo")
            self.send_header("Content-Length", "0")
            self.end_headers()
        elif accion == "nada":
            self.close_connection = True
            self.connection.shutdown(socket.SHUT_RDWR)
        else:
            bpm = int(re.search(r"(\d+) BPM", p["json"]["prompt"])[1])
            variante = self.server.servidas.get(bpm, 0)
            self.server.servidas[bpm] = variante + 1
            corta = accion == "corta"
            clase = accion if accion in ("parones", "muda") else "buena"
            # la cortada, más larga: lo que llegue tiene que dar todavía para un bucle
            tope = 3_000 if clase == "muda" else 88_000 if corta else 64_000
            audio = cancion(bpm, min(p["json"]["music_length_ms"], tope), variante, clase)
            if not corta:
                self.contesta(200, audio, "audio/mpeg")
                return
            self.send_response(200)
            self.send_header("Content-Type", "audio/mpeg")
            self.send_header("Content-Length", str(len(audio)))
            self.end_headers()
            self.wfile.write(audio[: len(audio) * 3 // 4])
            self.wfile.flush()
            self.close_connection = True
            self.connection.shutdown(socket.SHUT_RDWR)


# ------------------------------------------------------------------ un caso


class Caso:
    def __init__(self, carpeta: pathlib.Path, guion=()):
        self.raiz = carpeta
        self.api = Falso(guion)
        (carpeta / "herramientas").mkdir()
        for nombre in ("musica.py", "sonido.py"):
            shutil.copy(AQUI / nombre, carpeta / "herramientas" / nombre)
        for proyecto, nombre in SALIDAS:
            (carpeta / proyecto / "audio").mkdir(parents=True, exist_ok=True)
            (carpeta / proyecto / "src/shared").mkdir(parents=True, exist_ok=True)
            (carpeta / proyecto / "audio" / f"{nombre}.ogg").write_bytes(VIEJO)
        self.salidas: list[str] = []

    def corre(self, *args: str, clave: str | None = CLAVE, base: str | None = None, espera: int = 0) -> str:
        entorno = {k: v for k, v in os.environ.items() if not k.startswith("ELEVENLABS_")}
        entorno |= {"ELEVENLABS_API_BASE": base or self.api.base, "MUSICA_PRISA": "0.01", "PYTHONDONTWRITEBYTECODE": "1"}
        # hay varios casos a la vez: que cada uno no quiera todos los núcleos
        entorno |= {"OPENBLAS_NUM_THREADS": "1", "OMP_NUM_THREADS": "1"}
        if clave:
            entorno["ELEVENLABS_API_KEY"] = clave
        r = subprocess.run(
            [sys.executable, str(self.raiz / "herramientas/musica.py"), *args],
            capture_output=True, text=True, env=entorno, timeout=120,
        )
        salida = r.stdout + r.stderr
        self.salidas.append(salida)
        assert r.returncode == espera, f"salió con {r.returncode} en vez de {espera}:\n{salida}"
        assert "Traceback" not in salida, salida
        return salida

    def ogg(self, proyecto: str, nombre: str) -> pathlib.Path:
        return self.raiz / proyecto / "audio" / f"{nombre}.ogg"

    def ficha(self, proyecto: str) -> dict:
        return json.loads((self.raiz / proyecto / "audio/musica.json").read_text(encoding="utf-8"))

    def tomas(self, patron: str) -> list[str]:
        return sorted(p.name for p in self.raiz.glob(f"*/audio/tomas/{patron}"))

    def intactos(self) -> None:
        for proyecto, nombre in SALIDAS:
            assert self.ogg(proyecto, nombre).read_bytes() == VIEJO, f"se ha tocado {proyecto}/{nombre}.ogg"
        assert not list(self.raiz.glob("*/audio/musica.json")), "se ha escrito musica.json sin toma buena"

    def sin_clave(self) -> None:
        for salida in self.salidas:
            assert CLAVE[:24] not in salida, "la clave sale por pantalla"
        for ruta in self.raiz.rglob("*"):
            if ruta.is_file():
                assert CLAVE[:24].encode() not in ruta.read_bytes(), f"la clave está en {ruta}"


def bucle_limpio(ruta: pathlib.Path, bpm: int) -> None:
    """Medidas hechas aquí, sin fiarse de las que apunta el programa."""
    assert ruta.stat().st_size < 3 * 1024 * 1024, f"{ruta.name} pesa demasiado"
    informe = subprocess.run(
        [sonido.ffmpeg(), "-nostats", "-i", str(ruta), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, check=True,
    ).stderr.split("Summary:")[1]
    fuerza = float(re.search(r"I:\s*(-?[\d.]+) LUFS", informe)[1])
    pico = float(re.search(r"Peak:\s*(-?[\d.]+) dBFS", informe)[1])
    assert abs(fuerza + 16) <= 0.7, f"{ruta.name}: {fuerza} LUFS"
    assert pico <= -1.0, f"{ruta.name}: pico real {pico} dBFS"

    y = sonido.descodifica(ruta.read_bytes())
    sr, n = sonido.SR, len(y)
    assert n / sr >= 47.9, f"{ruta.name}: sólo dura {n / sr:.1f} s"
    pulsos = n / sr * bpm / 60
    # la canción se repite cada cuatro compases: el bucle tiene que ser múltiplo
    assert abs(pulsos - 16 * round(pulsos / 16)) < 0.05, f"{ruta.name}: {pulsos:.3f} pulsos"

    saltos = np.abs(np.diff(np.vstack((y[-2400:], y[:2400])), axis=0)).max(axis=1)
    assert saltos[2399] <= 1.5 * np.percentile(saltos, 99), f"{ruta.name}: salto en la unión"

    for i in range(0, n - sr, sr):
        assert np.sqrt((y[i : i + sr] ** 2).mean()) > 0.03, f"{ruta.name}: hueco o fundido en el segundo {i // sr}"

    # al dar la vuelta tiene que sonar lo mismo que ocho compases antes, a la muestra
    pulso = round(60 / bpm * sr)
    doble = np.vstack((y, y)).mean(axis=1)
    vuelta = doble[n - 2 * pulso : n + 2 * pulso]
    frase = round(32 * 60 / bpm * sr)
    casan = max(
        np.corrcoef(vuelta, doble[n - frase - 2 * pulso + d : n - frase + 2 * pulso + d])[0, 1] for d in range(-200, 201, 4)
    )
    assert casan > 0.9, f"{ruta.name}: la vuelta no casa ({casan:.2f})"


# ------------------------------------------------------------------ casos


def sonido_respeta(c: Caso):
    """Regenerar los efectos no pisa lo de ElevenLabs (la síntesis, sustituida para ir rápido)."""
    puesto = {n: c.ogg(SPIN, n).read_bytes() for n in ("musica", "nyx")}
    ids = c.raiz / SPIN / "src/shared/SoundIds.luau"
    ids.write_text("\tsfx = 0,\n\tmusic = 0,\n\tnyx = 77,\n\tregions = {}\n", encoding="utf-8")
    guion = (
        "import sys, numpy as np, sonido\n"
        "corto = lambda: (np.zeros((sonido.SR, 2)), [])\n"
        "sonido.musica_campo = sonido.musica_pista = sonido.musica_nyx = corto\n"
        "sonido.atlas = lambda p: (np.zeros((sonido.SR, 2)), {'click': [0.1, 0.2]})\n"
        "sonido.revisa_efectos = lambda *a: ([], [])\n"
        "sonido.revisa_pista = lambda *a: ([], [])\n"
        f"sys.argv = ['sonido.py', '{SPIN}']\n"
        "sys.exit(sonido.main())\n"
    )
    r = subprocess.run(
        [sys.executable, "-c", guion], cwd=c.raiz / "herramientas", capture_output=True, text=True,
        env=os.environ | {"PYTHONDONTWRITEBYTECODE": "1"},
    )
    assert r.returncode == 0, r.stdout + r.stderr
    assert all(c.ogg(SPIN, n).read_bytes() == v for n, v in puesto.items()), "sonido.py ha pisado esas músicas"
    assert (c.raiz / SPIN / "audio/efectos.ogg").exists(), "los efectos sí se regeneran"
    assert "nyx = 77," in ids.read_text(encoding="utf-8"), "se ha perdido el id ya publicado"


def recorrido(c: Caso):
    salida = c.corre("todas")
    assert "Peticiones a ElevenLabs Music: 6 (560 s" in salida, salida
    assert salida.index("Peticiones a ElevenLabs") < salida.index("pidiendo"), "no avisa antes de pedir"
    assert len(c.api.pedidas) == 6
    for p, segundos in zip(c.api.pedidas, (100, 100, 100, 100, 80, 80)):
        assert (p["ruta"], p["consulta"]) == ("/v1/music", "output_format=mp3_44100_192"), p
        assert p["cabeceras"]["xi-api-key"] == CLAVE
        assert set(p["json"]) == {"prompt", "music_length_ms", "model_id", "force_instrumental"}
        assert p["json"]["music_length_ms"] == segundos * 1000 and p["json"]["model_id"] == "music_v2_5"
        assert p["json"]["force_instrumental"] is True and len(p["json"]["prompt"]) <= 4100
    assert len(c.tomas("*.mp3")) == 6, c.tomas("*")

    for proyecto, nombre, bpm in ((SPIN, "musica", 112), (TOY, "musica", 120), (SPIN, "nyx", 132)):
        bucle_limpio(c.ogg(proyecto, nombre), bpm)
    assert c.ogg(SPIN, "nyx").read_bytes() == c.ogg(TOY, "nyx").read_bytes()
    for proyecto in (SPIN, TOY):
        for nombre, e in c.ficha(proyecto)["pistas"].items():
            assert e["modelo"] == "music_v2_5" and e["encargo"] and e["fecha"] and e["formato"] == "mp3_44100_192", e
            assert not e["medidas"]["pegas"] and set(e["tomas"]) == {"1", "2"}, (nombre, e["medidas"])
            assert e["toma"] == 1 and e["tomas"]["2"]["pegas"], "se ha quedado con la toma mala"
    sonido_respeta(c)
    c.sin_clave()


def repetir_y_elegir(c: Caso):
    c.corre("nyx")
    antes = {s: c.ogg(*s).read_bytes() for s in SALIDAS}
    ficha = c.ficha(SPIN)

    # repetir no pide nada, ni cambia nada
    salida = c.corre("nyx")
    assert "Peticiones a ElevenLabs Music: 0 " in salida and "nada nuevo" in salida, salida
    assert len(c.api.pedidas) == 2
    assert c.ficha(SPIN) == ficha and all(c.ogg(*s).read_bytes() == v for s, v in antes.items())

    otra = 3 - ficha["pistas"]["nyx"]["toma"]
    c.corre("nyx", "--elige", str(otra))
    e = c.ficha(TOY)["pistas"]["nyx"]
    assert e["toma"] == otra and e["elegida_a_mano"] and c.ogg(TOY, "nyx").read_bytes() != antes[TOY, "nyx"]
    c.corre("nyx")
    assert c.ficha(SPIN)["pistas"]["nyx"]["toma"] == otra, "la elección a mano se ha perdido"
    assert "No hay toma 7" in c.corre("nyx", "--elige", "7", espera=1)

    # un clon nuevo del repositorio no trae tomas/: no se vuelve a pagar
    shutil.rmtree(c.raiz / SPIN / "audio/tomas")
    puesto = c.ogg(TOY, "nyx").read_bytes()
    assert "no están aquí" in c.corre("nyx")
    assert len(c.api.pedidas) == 2 and c.ogg(TOY, "nyx").read_bytes() == puesto
    c.sin_clave()


def sin_variable(c: Caso):
    c.corre("nyx", "--tomas", "1", clave=None, espera=1)
    assert len(c.api.pedidas) == 1 and "xi-api-key" not in c.api.pedidas[0]["cabeceras"]


def ensayo(c: Caso):
    antes = sorted(p.relative_to(c.raiz) for p in c.raiz.rglob("*"))
    salida = c.corre("todas", "--ensayo")
    assert "serían 6 peticiones, 560 s" in salida and "output_format=mp3_44100_192" in salida, salida
    assert not c.api.pedidas and antes == sorted(p.relative_to(c.raiz) for p in c.raiz.rglob("*"))
    c.intactos()
    c.sin_clave()


def sin_permiso(c: Caso):
    salida = c.corre("todas", espera=1)
    assert "Music Generation" in salida and "plan de pago" in salida and "***" in salida, salida
    assert len(c.api.pedidas) == 1, "tras un 401 no se insiste"
    c.intactos()
    c.sin_clave()


def calma_y_fallos(c: Caso):
    # las tomas que sólo sirven para contar peticiones llegan mudas: así no se tarda en procesarlas
    salida = c.corre("nyx", "--tomas", "1", espera=1)
    assert "pide calma" in salida and len(c.api.pedidas) == 3, salida
    assert len(c.tomas("nyx-*.mp3")) == 1, "tras los reintentos no ha llegado la toma"
    c.api.guion = ["500", "429", "429"]
    salida = c.corre("todas", "--tomas", "1", espera=1)
    assert len(c.api.pedidas) == 6 and "tras 3 intentos" in salida, "los reintentos no tienen tope"
    assert c.ogg(SPIN, "musica").read_bytes() == VIEJO
    c.sin_clave()


def formato(c: Caso):
    salida = c.corre("nyx", espera=1)
    assert [p["consulta"][-3:] for p in c.api.pedidas] == ["192", "128", "128"], salida
    assert "mp3_44100_192 is not available" in salida
    apuntes = [json.loads(p.read_text()) for p in c.raiz.glob("*/audio/tomas/*.json")]
    assert [a["formato"] for a in apuntes] == ["mp3_44100_128"] * 2, apuntes


def modelo(c: Caso):
    salida = c.corre("todas", espera=1)
    assert len(c.api.pedidas) == 2 and "Unknown model_id" in salida, salida
    c.intactos()


def encargo_rechazado(c: Caso):
    salida = c.corre("todas", "--tomas", "1", espera=1)
    assert len(c.api.pedidas) == 3 and "Try this" in salida, salida
    assert [n[:3] for n in c.tomas("*.mp3")] == ["nyx", "pis"], "las otras piezas tienen que seguir"
    c.intactos()


def corte(c: Caso):
    salida = c.corre("campo", espera=1)
    assert len(c.api.pedidas) == 1 and "se ha cortado" in salida, salida
    assert len(c.tomas("*.cortada.mp3")) == 1 and not c.tomas("*.parte")
    # las tres cuartas partes dan para un bucle: se aprovecha
    bucle_limpio(c.ogg(SPIN, "musica"), 112)
    c.corre("campo")
    assert len(c.api.pedidas) == 2, "se ha vuelto a pedir una toma ya pagada"
    assert len(c.tomas("campo-*.mp3")) == 2


def sin_respuesta(c: Caso):
    salida = c.corre("campo", espera=1)
    assert len(c.api.pedidas) == 1 and "puede haberla cobrado" in salida, salida
    c.intactos()


def toma_mala(c: Caso):
    salida = c.corre("campo", espera=1)
    assert "ninguna toma pasa" in salida or "no hay ninguna toma" in salida, salida
    c.intactos()
    assert len(c.tomas("campo-*.mp3")) == 2, "los originales se guardan aunque no sirvan"
    c.corre("campo", "--tomas", "3")
    assert len(c.api.pedidas) == 3 and c.ficha(SPIN)["pistas"]["musica"]["toma"] == 3


def redireccion(c: Caso):
    trampa = Falso()
    c.api.destino = trampa.base
    c.corre("campo", espera=1)
    assert not trampa.pedidas, "la clave ha viajado a otra dirección"
    c.intactos()
    for base in ("http://example.com", "http://127.0.0.1:1@example.com", "https://127.0.0.1:1", "http://localhost:1"):
        assert "sólo para las pruebas" in c.corre("campo", base=base, espera=1)
    c.sin_clave()


#: nombre → (función, guion del servidor)
CASOS = {
    # la segunda toma de cada pieza llega muda: hay que quedarse con la otra (y se procesa antes)
    "recorrido": (recorrido, ["buena", "muda"] * 3),
    "repetir y elegir": (repetir_y_elegir, []),
    "sin variable": (sin_variable, ["muda"]),
    "ensayo": (ensayo, []),
    "401": (sin_permiso, ["401"]),
    "429 y 5xx": (calma_y_fallos, ["429", "500", "muda"]),
    "formato": (formato, ["formato", "muda", "muda"]),
    "modelo": (modelo, ["modelo", "modelo"]),
    "encargo rechazado": (encargo_rechazado, ["encargo", "muda", "muda"]),
    "corte": (corte, ["corta", "muda"]),
    "sin respuesta": (sin_respuesta, ["nada"]),
    "toma mala": (toma_mala, ["parones", "muda"]),
    "redirección": (redireccion, ["redirige"]),
}


def main() -> int:
    filtro = sys.argv[1] if len(sys.argv) > 1 else ""
    casos = {n: c for n, c in CASOS.items() if filtro in n}
    if not casos:
        print("ningún caso se llama así: " + ", ".join(CASOS))
        return 1

    def uno(nombre: str) -> str:
        funcion, guion = casos[nombre]
        with tempfile.TemporaryDirectory(prefix="musica-") as carpeta:
            caso = Caso(pathlib.Path(carpeta), guion)
            empieza = time.monotonic()
            try:
                funcion(caso)
            except Exception:
                return f"✗ {nombre}\n{traceback.format_exc()}"
            finally:
                caso.api.shutdown()
            return f"✓ {nombre} ({time.monotonic() - empieza:.1f} s)"

    empieza = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(6, os.cpu_count() or 2)) as hilos:
        resultados = list(hilos.map(uno, casos))
    print("\n".join(resultados))
    mal = sum(r.startswith("✗") for r in resultados)
    print(f"\n{len(casos) - mal} de {len(casos)} casos bien en {time.monotonic() - empieza:.1f} s")
    return 1 if mal else 0


if __name__ == "__main__":
    sys.exit(main())
