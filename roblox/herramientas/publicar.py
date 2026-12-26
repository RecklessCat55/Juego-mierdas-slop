#!/usr/bin/env python3
"""Publica los juegos en Roblox con la API Open Cloud, sin abrir Studio.

    python3 herramientas/publicar.py <proyecto|todos> [--ensayo] [--solo paso,paso]

Los pasos van en este orden y cada uno mira lo que ya está hecho para no repetirlo:

    universo    crea la experiencia (nace privada) y apunta sus números
    audio       sube efectos y músicas y pone sus números en SoundIds.luau
    texturas    sube los dibujos de los efectos y escribe TextureIds.luau
    imagenes    sube el icono y las miniaturas
    tienda      crea o actualiza pases y productos y escribe ProductIds.luau
    lugar       compila con rojo, revisa el paquete y sube el .rbxl
    ficha       traducciones, textos, jugadores, dispositivos, icono y miniaturas
    comprobar   lee lo publicado y lo compara con lo de aquí

--ensayo no manda nada: enseña cada petición (método, ruta, ámbito y tamaño) y revisa
los ficheros, las medidas, los textos y los precios.

Todo sale de <proyecto>/publicacion.json. En su bloque `ids` se apunta cada cosa nada más
crearla: tras un corte basta con repetir la misma orden y sigue por donde iba.

La clave no se pide, no se enseña y no se guarda. La añade el entorno a las peticiones o,
si no, se lee de la variable ROBLOX_API_KEY. Qué permisos necesita: docs/PUBLICAR.md.
"""
from __future__ import annotations

import argparse
import datetime
import email.utils
import hashlib
import http.client
import json
import os
import pathlib
import random
import re
import secrets
import shutil
import socket
import ssl
import struct
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

RAIZ = pathlib.Path(__file__).resolve().parent.parent
ROBLOX = "https://apis.roblox.com"
PANEL = "https://create.roblox.com/dashboard"
CLAVE = os.environ.get("ROBLOX_API_KEY", "").strip()
#: «Baseplate», una de las plantillas oficiales: el lugar vacío del que parte la experiencia
PLANTILLA = 95206881
MB = 1024 * 1024
INTENTOS = 6

#: Ámbitos que necesita la clave y para qué sirve cada uno
AMBITOS = {
    "universe:write": "crear la experiencia y elegir dispositivos y servidores privados",
    "universe:publish": "publicar el lugar",
    "universe.place:write": "nombre, descripción y jugadores por servidor",
    "asset:read": "ver el icono y las miniaturas puestas y si los sonidos están aprobados",
    "asset:write": "subir sonidos e imágenes y poner el icono y las miniaturas",
    "game-pass:read": "ver los pases que ya existen",
    "game-pass:write": "crear y actualizar los pases",
    "developer-product:read": "ver los productos que ya existen",
    "developer-product:write": "crear y actualizar los productos",
    "legacy-universe:manage": "nombre y descripción en español y portugués",
}

TIPOS = {
    ".ogg": "audio/ogg",
    ".mp3": "audio/mpeg",
    ".wav": "audio/wav",
    ".flac": "audio/flac",
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
}
#: del fichero → del idioma que entiende Roblox. Para el nombre y la descripción no admite
#: es-es ni pt-br: hay que ponerlos en el idioma general (production/localization).
IDIOMAS = {"es-es": "es", "pt-br": "pt"}
DISPOSITIVOS = {
    "ordenador": "desktopEnabled",
    "movil": "mobileEnabled",
    "tableta": "tabletEnabled",
    "consola": "consoleEnabled",
    "realidad_virtual": "vrEnabled",
}


class Fallo(Exception):
    """Algo que la persona tiene que saber o arreglar: el mensaje se enseña tal cual."""


class FalloApi(Fallo):
    def __init__(self, codigo: int, mensaje: str):
        super().__init__(mensaje)
        self.codigo = codigo


class Duda(FalloApi):
    """Se cortó a medias: no se sabe si Roblox llegó a crear lo que se le pedía."""


#: lo que asoma si Roblox contesta con una forma distinta de la documentada
INESPERADO = (KeyError, IndexError, TypeError, ValueError, AttributeError)


def tapa(texto: str) -> str:
    """Por si Roblox devuelve la clave en un error: ni se enseña ni se guarda."""
    return texto.replace(CLAVE, "***") if CLAVE else texto


def di(texto: str = "") -> None:
    print(tapa(texto), flush=True)


def largo(texto: str) -> int:
    """Caracteres como los cuenta Roblox (un emoji son dos o más)."""
    return len(texto.encode("utf-16-le")) // 2


def pesa(n: int) -> str:
    return f"{n} B" if n < 1024 else f"{n / 1024:.0f} KB" if n < MB else f"{n / MB:.1f} MB"


def cuenta(n: int, uno: str, varios: str) -> str:
    return f"{n} {uno if n == 1 else varios}"


def tipo_de(ruta: pathlib.Path) -> str:
    return TIPOS.get(ruta.suffix.lower(), "")


def huella(datos: bytes) -> str:
    return hashlib.sha256(datos).hexdigest()[:16]


def llano(texto: str | None) -> str:
    """Para comparar textos sin tropezar con los saltos de línea de cada servidor."""
    return "\n".join(linea.rstrip() for linea in (texto or "").replace("\r\n", "\n").strip().split("\n"))


def escribe(ruta: pathlib.Path, texto: str) -> None:
    """De una vez: si se corta la luz queda el fichero viejo o el nuevo, nunca medio."""
    copia = ruta.with_name(f".{ruta.name}.{os.getpid()}.tmp")
    with open(copia, "w", encoding="utf-8", newline="\n") as f:
        f.write(tapa(texto))
        f.flush()
        os.fsync(f.fileno())
    os.replace(copia, ruta)


# ------------------------------------------------------------------ hablar con Roblox


class SinRedirecciones(urllib.request.HTTPRedirectHandler):
    """La cabecera con la clave no puede acabar en otra dirección."""

    def redirect_request(self, *_):
        return None


def multiparte(partes: list[tuple]) -> tuple[bytes, str]:
    """Cuerpo multipart/form-data. Cada parte: (campo, contenido[, tipo[, nombre del fichero]])."""
    raya = "publicar" + secrets.token_hex(16)
    trozos = []
    for campo, contenido, *resto in partes:
        cabecera = f'--{raya}\r\nContent-Disposition: form-data; name="{campo}"'
        if len(resto) > 1:
            cabecera += f'; filename="{resto[1]}"'
        if resto:
            cabecera += f"\r\nContent-Type: {resto[0]}"
        if not isinstance(contenido, bytes):
            contenido = str(contenido).encode()
        trozos += [cabecera.encode(), b"\r\n\r\n", contenido, b"\r\n"]
    return b"".join(trozos) + f"--{raya}--\r\n".encode(), f"multipart/form-data; boundary={raya}"


def motivo(cuerpo: bytes) -> str:
    """El mensaje de error, que cada servicio de Roblox manda en un formato distinto."""
    # se tapa antes de recortar: un trozo de clave ya no se reconocería
    texto = tapa(cuerpo.decode("utf-8", "replace").strip())
    try:
        datos = json.loads(texto)
    except ValueError:
        return re.sub(r"<[^>]*>|\s+", " ", texto).strip()[:200]
    if not isinstance(datos, dict):
        return str(datos)[:300]
    errores = datos.get("errors")
    if isinstance(errores, dict):
        return "; ".join(f"{campo}: {' '.join(map(str, v if isinstance(v, list) else [v]))}" for campo, v in errores.items())
    if isinstance(errores, list) and errores:
        return "; ".join(str(e.get("message") or e) if isinstance(e, dict) else str(e) for e in errores)
    for campo in ("message", "errorMessage", "detail", "title", "error", "code"):
        if isinstance(datos.get(campo), str) and datos[campo]:
            return datos[campo]
    return texto[:200]


def explica(codigo: int, ambito: str, detalle: str) -> str:
    dice = f" Roblox dice: «{detalle}»." if detalle else ""
    permiso = f"«{ambito}» ({AMBITOS.get(ambito, 'esta petición')})" if ambito else "de esta petición"
    if codigo == 0:
        return f"No hay manera de hablar con Roblox ({detalle}). Repite la orden cuando vuelva la conexión."
    if codigo == 401:
        return (
            "Roblox no acepta la clave (401): no ha llegado, ha caducado o se copió mal. Si la pone el entorno, mira "
            f"que esté guardada para apis.roblox.com; si no, ponla en ROBLOX_API_KEY. Hace falta el ámbito {permiso}.{dice}"
        )
    if codigo == 403 and "unauthorized to create" in detalle.lower():
        return f"La clave es de una cuenta que no puede subir nada a nombre del dueño de la experiencia (403).{dice}"
    if codigo == 403:
        return (
            f"La clave no tiene permiso (403): le falta el ámbito {permiso}. Añádeselo en {PANEL}/credentials, guarda "
            f"y repite la orden.{dice}"
        )
    if codigo == 404:
        return (
            "Roblox no lo encuentra (404). Si lo acaba de crear, espera un minuto y repite la orden; si no, mira que los "
            f"números de `ids` de publicacion.json sean de esta cuenta.{dice}"
        )
    if codigo == 409:
        return f"Algo lo tiene ocupado (409): si el lugar está abierto en Roblox Studio, ciérralo y repite la orden.{dice}"
    if codigo == 413:
        return "El fichero pesa demasiado para Roblox (413)."
    if codigo == 429:
        return f"Demasiadas peticiones seguidas (429): espera unos minutos y repite la orden.{dice}"
    if codigo >= 500:
        return f"Roblox está fallando ({codigo}): repite la orden dentro de un rato y seguirá por donde iba.{dice}"
    return f"Roblox no acepta la petición ({codigo}).{dice}"


def pausa(codigo: int, cabeceras, intento: int) -> float:
    """Segundos de espera: los que pida Roblox o, si no dice nada, cada vez el doble."""
    pide = (cabeceras.get("retry-after") or (codigo == 429 and cabeceras.get("x-ratelimit-reset")) or "").strip()
    if re.fullmatch(r"\d+(\.\d+)?", pide):
        return float(pide)
    if pide:
        try:
            cuando = email.utils.parsedate_to_datetime(pide)
            return max(0.0, (cuando - datetime.datetime.now(datetime.timezone.utc)).total_seconds())
        except (TypeError, ValueError):
            pass
    return min(30.0, 2.0 ** (intento - 1)) + random.random()


class Api:
    #: segundos entre dos peticiones a la tienda: 5 pases y 3 productos por segundo como mucho
    RITMO = {"/game-passes/": 0.22, "/developer-products/": 0.36}

    def __init__(self, ensayo: bool):
        self.ensayo = ensayo
        self.base = os.environ.get("ROBLOX_API_BASE", ROBLOX).rstrip("/")
        pruebas = self.base != ROBLOX
        if pruebas and urllib.parse.urlsplit(self.base).hostname not in ("127.0.0.1", "localhost", "::1"):
            raise Fallo("ROBLOX_API_BASE es sólo para las pruebas y tiene que apuntar a 127.0.0.1.")
        if not re.fullmatch(r"[!-~]*", CLAVE):
            raise Fallo("ROBLOX_API_KEY lleva espacios o letras que no son de una clave: cópiala otra vez.")
        #: en las pruebas las esperas se encogen
        self.prisa = float(os.environ.get("PUBLICAR_PRISA", "1")) if pruebas else 1.0
        self.abre = urllib.request.build_opener(
            SinRedirecciones(), *([urllib.request.ProxyHandler({})] if pruebas else [])
        ).open
        self.ultima: dict[str, float] = {}
        self.peticiones = 0
        self.usados: set[str] = set()

    def duerme(self, segundos: float) -> None:
        time.sleep(segundos * self.prisa)

    def respira(self, ruta: str) -> None:
        for familia, hueco in self.RITMO.items():
            if ruta.startswith(familia):
                falta = self.ultima.get(familia, 0) + hueco * self.prisa - time.monotonic()
                if falta > 0:
                    time.sleep(falta)
                self.ultima[familia] = time.monotonic()

    def pedir(
        self,
        metodo: str,
        ruta: str,
        ambito: str = "",
        *,
        consulta: dict | None = None,
        cuerpo=None,
        partes: list[tuple] | None = None,
        simula=None,
        repetible: bool = True,
        nota: str = "",
    ):
        """Hace una petición y devuelve el JSON de la respuesta.

        `simula` es la respuesta que se da por buena en un ensayo. Con `repetible=False` (lo que
        crearía algo dos veces) un corte no se reintenta: sale como `Duda` y decide quien llama.
        """
        if consulta:
            ruta += "?" + urllib.parse.urlencode(consulta, safe=",")
        datos, tipo = None, None
        if partes is not None:
            datos, tipo = multiparte(partes)
        elif cuerpo is not None:
            datos, tipo = json.dumps(cuerpo, ensure_ascii=False).encode(), "application/json"
        self.peticiones += 1
        self.usados.add(ambito)
        if self.ensayo:
            medida = f" · {pesa(len(datos))}" if datos else ""
            di(f"      {metodo:5} {ruta}  [{ambito or 'sin ámbito'}]{medida}{' · ' + nota if nota else ''}")
            return {} if simula is None else simula

        cabeceras = {"Accept": "application/json", "User-Agent": "publicar/1.0"}
        if tipo:
            cabeceras["Content-Type"] = tipo
        if CLAVE:
            cabeceras["x-api-key"] = CLAVE
        for intento in range(1, INTENTOS + 1):
            self.respira(ruta)
            peticion = urllib.request.Request(self.base + ruta, data=datos, headers=cabeceras, method=metodo)
            llego = True
            try:
                with self.abre(peticion, timeout=300 if datos and len(datos) > MB else 60) as r:
                    texto = r.read().decode("utf-8", "replace").strip()
                try:
                    return json.loads(texto) if texto else {}
                except ValueError:
                    raro = "Roblox contesta algo que no se entiende: repite la orden."
                    raise (FalloApi if repetible else Duda)(0, raro) from None
            except urllib.error.HTTPError as e:
                codigo, respuesta = e.code, e.headers
                try:
                    detalle = motivo(e.read())
                except (http.client.HTTPException, OSError):
                    detalle = ""
            except (http.client.HTTPException, OSError) as e:
                razon = getattr(e, "reason", e)
                codigo, respuesta, detalle = 0, {}, str(razon) or type(razon).__name__
                llego = not isinstance(razon, (ConnectionRefusedError, socket.gaierror))
                if isinstance(razon, ssl.SSLCertVerificationError):
                    raise FalloApi(
                        0,
                        "Python no puede comprobar el certificado de Roblox. En un Mac se arregla abriendo «Install "
                        "Certificates.command», en la carpeta de Python de Aplicaciones.",
                    ) from None
            if "Tunnel connection failed" in detalle or "request blocked" in detalle:
                raise FalloApi(0, "La red de este entorno no deja llegar a apis.roblox.com: hay que permitir ese dominio.")
            if codigo not in (0, 408, 429) and codigo < 500:
                raise FalloApi(codigo, explica(codigo, ambito, detalle))
            if codigo != 429 and llego and not repetible:
                raise Duda(codigo, explica(codigo, ambito, detalle))
            segundos = pausa(codigo, respuesta, intento)
            if intento == INTENTOS or segundos > 300:
                if segundos > 300:
                    detalle = f"vuelve en {segundos / 60:.0f} minutos"
                raise FalloApi(codigo, explica(codigo, ambito, detalle))
            di(f"      … {'Roblox pide calma' if codigo == 429 else 'algo ha fallado'} ({codigo or detalle}): otra vez en {segundos:.0f} s")
            self.duerme(segundos)
        raise AssertionError

    def espera(self, ruta: str, ambito: str, lista, *, simula, tope: int = 300):
        """Pregunta cada poco hasta que `lista(respuesta)` sea verdad."""
        total, hueco = 0.0, 1.0
        while True:
            r = self.pedir("GET", ruta, ambito, simula=simula, nota="cada pocos segundos, hasta que acabe")
            if lista(r) or self.ensayo:
                return r
            if total > tope:
                raise FalloApi(0, "Roblox sigue procesándolo: repite la orden en unos minutos, no se sube otra vez.")
            self.duerme(hueco)
            total += hueco
            hueco = min(8.0, hueco * 1.5)


# ------------------------------------------------------------------ leer el catálogo
# Basta con expresiones regulares porque stylua deja siempre estos ficheros con la misma forma.

COMENTARIO = re.compile(r"(?m)^\s*--.*\n")
TEXTO = r'"((?:\\.|[^"\\\n])*)"'
#: add("clave", "inglés", …)
ADD = re.compile(rf"\badd\(\s*{TEXTO},\s*{TEXTO}")


def literal(trozo: str) -> str:
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m[1], m[1]), trozo)


def lee_textos(rutas: list[pathlib.Path]) -> dict[str, str]:
    """Los textos en inglés."""
    sale: dict[str, str] = {}
    for ruta in rutas:
        texto = COMENTARIO.sub("", ruta.read_text(encoding="utf-8"))
        sale |= {literal(clave): literal(ingles) for clave, ingles in ADD.findall(texto)}
    return sale


def lee_tabla(codigo: str, grupo: str) -> list[tuple[str, int | None, int]]:
    """(clave, precio, orden) de cada artículo de `local passes` o `local products`."""
    tabla = re.search(rf"(?ms)^local {grupo}\b[^\n]*= \{{\n(.*?)^\}}", COMENTARIO.sub("", codigo))
    if not tabla:
        raise Fallo(f"No encuentro la tabla `{grupo}` en src/shared/Products.luau.")
    entradas = re.split(r"(?m)^\t(\w+) = \{", tabla[1])
    sale = []
    for clave, cuerpo in zip(entradas[1::2], entradas[2::2]):
        precio, orden = (re.search(rf"\b{campo} = ([\d_]+)\b", cuerpo) for campo in ("price", "order"))
        sale.append((clave, int(precio[1]) if precio else None, int(orden[1]) if orden else 0))
    if len(sale) != len(re.findall(r"\bprice =", tabla[1])):
        raise Fallo(f"No entiendo la tabla `{grupo}` de Products.luau: pásale stylua.")
    return sale


# ------------------------------------------------------------------ mirar ficheros


def medidas(datos: bytes) -> tuple[int, int] | None:
    """Ancho y alto de un PNG o un JPEG."""
    if datos[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack(">II", datos[16:24])
    if datos[:2] != b"\xff\xd8":
        return None
    i = 2
    while i + 9 < len(datos):
        marca = datos[i + 1]
        if datos[i] != 0xFF or marca == 0xFF:
            i += 1
        elif 0xC0 <= marca <= 0xCF and marca not in (0xC4, 0xC8, 0xCC):
            alto, ancho = struct.unpack(">HH", datos[i + 5 : i + 9])
            return ancho, alto
        else:
            i += 2 + struct.unpack(">H", datos[i + 2 : i + 4])[0]
    return None


# ------------------------------------------------------------------ un juego


class Juego:
    def __init__(self, proyecto: str, api: Api):
        self.proyecto, self.api = proyecto, api
        self.carpeta = RAIZ / proyecto
        self.ruta = self.carpeta / "publicacion.json"
        try:
            self.ficha = json.loads(self.ruta.read_text(encoding="utf-8"))
        except FileNotFoundError:
            raise Fallo(f"No existe {proyecto}/publicacion.json. Proyectos: {', '.join(proyectos())}.") from None
        except ValueError as e:
            raise Fallo(f"{proyecto}/publicacion.json está mal escrito: {e}") from None
        self.ids: dict = self.ficha.setdefault("ids", {})
        self.a_mano: list[str] = []
        self.sin_subir: list[str] = []
        self.diferencias = 0
        self._experiencia: dict | None = None
        self._articulos: list[dict] | None = None

    # -- utilidades

    def avisa(self, texto: str) -> None:
        di(f"    ! {texto}")

    def guarda(self) -> None:
        """Apunta los `ids` en el fichero, respetando lo demás por si alguien lo está editando."""
        if self.api.ensayo:
            return
        try:
            ahora = json.loads(self.ruta.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            ahora = self.ficha
        ids = {k: v for k, v in self.ids.items() if v != {}}
        if ahora is self.ficha or ahora.get("ids") != ids:
            escribe(self.ruta, json.dumps(ahora | {"ids": ids}, ensure_ascii=False, indent="\t") + "\n")

    def texto(self, idioma: str) -> str:
        """Una descripción; en el fichero puede ser un texto o una lista de líneas."""
        t = self.ficha["descripcion"].get(idioma, "")
        return "\n".join(t) if isinstance(t, list) else t

    @property
    def u(self):
        return self.numero("universo", "universo")

    @property
    def p(self):
        return self.numero("lugar", "lugar")

    def numero(self, clave: str, hueco: str):
        if self.ids.get(clave):
            return self.ids[clave]
        if self.api.ensayo:
            return f"{{{hueco}}}"
        raise Fallo("Todavía no hay experiencia: el primer paso es `universo` (quita --solo).")

    def experiencia(self, otra_vez: bool = False) -> dict:
        if self._experiencia is None or otra_vez:
            self._experiencia = self.api.pedir(
                "GET",
                f"/cloud/v2/universes/{self.u}",
                simula={"user": "users/{dueño}", "visibility": "PRIVATE"},
            )
        return self._experiencia

    def publica(self) -> bool:
        return self.experiencia().get("visibility") == "PUBLIC"

    def creador(self) -> dict:
        for clase, campo in (("user", "userId"), ("group", "groupId")):
            camino = self.experiencia().get(clase)
            if camino:
                return {campo: camino.split("/")[-1]}
        raise Fallo("Roblox no dice de quién es la experiencia: ¿es de esta cuenta?")

    def articulos(self) -> list[dict]:
        """Pases y productos del catálogo del juego, con sus textos en inglés."""
        if self._articulos is not None:
            return self._articulos
        compartido = self.carpeta / "src/shared"
        if not (compartido / "Products.luau").is_file():
            raise Fallo(f"No existe {self.proyecto}/src/shared/Products.luau (el catálogo de la tienda).")
        codigo = (compartido / "Products.luau").read_text(encoding="utf-8")
        textos = lee_textos(sorted(compartido.glob("Strings*.luau")))
        textos |= self.ficha.get("tienda", {}).get("textos", {})
        sale = []
        for grupo, prefijo in (("passes", "pass_"), ("products", "prod_")):
            for clave, precio, orden in lee_tabla(codigo, grupo):
                sale.append(
                    {
                        "grupo": grupo,
                        "clave": clave,
                        "precio": precio,
                        "orden": orden,
                        "nombre": textos.get(prefijo + clave, ""),
                        "descripcion": textos.get(f"{prefijo}{clave}_d", ""),
                    }
                )
        self._articulos = sorted(sale, key=lambda a: (a["grupo"], a["orden"]))
        return self._articulos

    # -- subir ficheros

    def una_vez(self, hueco: str, marca: str, manda, apunta, que: str, mirar: str) -> None:
        """Crea lo que no se puede repetir ni buscar después: la experiencia, sonidos e imágenes.

        Antes de pedirlo deja una señal en `ids.creando`, que sólo se borra cuando está apuntado o
        Roblox dice que no lo ha creado. Si la señal sigue ahí, decide la persona: `mirar` dice cómo.
        """
        creando = self.ids.setdefault("creando", {})
        duda = f"Se cortó al crear {que} y no se sabe si Roblox llegó a hacerlo, así que no lo repito. {mirar}"
        if creando.get(hueco) == marca:
            raise Fallo(duda)
        creando[hueco] = marca
        self.guarda()
        try:
            apunta(manda())
        except (Duda, *INESPERADO):
            raise Fallo(duda) from None
        except Fallo:
            del creando[hueco]
            self.guarda()
            raise
        del creando[hueco]
        self.guarda()

    def resultado(self, operacion: str, ambito: str, simula: dict) -> dict:
        """Espera a que Roblox termine de procesar una subida."""
        return self.api.espera(
            f"/assets/v1/operations/{operacion}",
            ambito,
            lambda r: r.get("done"),
            simula={"done": True, "response": simula},
        )

    @staticmethod
    def operacion_de(r: dict) -> str:
        return (r.get("operationId") or r["path"]).split("/")[-1]

    def sube(self, grupo: str, clave: str, relativa: str, titulo: str, descripcion: str) -> bool:
        """Sube un sonido o una imagen una sola vez. Falso si Roblox no lo quiere."""
        ruta = self.carpeta / relativa
        datos, tipo = ruta.read_bytes(), tipo_de(ruta)
        marca, hechos = huella(datos), self.ids.setdefault(grupo, {})
        pendientes = self.ids.setdefault("pendientes", {})
        hueco = f"{grupo}/{clave}"
        hecho = hechos.get(clave, {})
        if hecho.get("id") and "huella" not in hecho:  # el número lo ha apuntado la persona a mano
            hecho = hechos[clave] = {"id": int(hecho["id"]), "huella": marca, "estado": ""}
            pendientes.pop(hueco, None)
            self.ids.get("creando", {}).pop(hueco, None)
            self.guarda()
        if hecho.get("huella") == marca:
            if "motivo" in hecho:
                self.avisa(f"Roblox rechazó {relativa} ({hecho['motivo']}): cambia el fichero para volver a probar.")
            return "motivo" not in hecho

        def manda() -> dict:
            # expectedPrice: si algún día cobraran por subirlo, que falle en vez de gastar Robux
            contexto = {"creator": creador, "expectedPrice": 0}
            if tipo.startswith("image"):
                contexto["assetPrivacy"] = "OpenUse"  # sin esto no vale de icono ni de miniatura
            peticion = {
                "assetType": "Image" if tipo.startswith("image") else "Audio",
                "displayName": titulo,
                "description": descripcion,
                "creationContext": contexto,
            }
            return self.api.pedir(
                "POST",
                "/assets/v1/assets",
                "asset:write",
                partes=[
                    ("request", json.dumps(peticion, ensure_ascii=False), "application/json"),
                    ("fileContent", datos, tipo, ruta.name),
                ],
                simula={"operationId": "{operación}"},
                repetible=False,
                nota=relativa,
            )

        donde = f"{PANEL}/creations → Development Items → {'Images' if tipo.startswith('image') else 'Audio'}"
        mirar = (
            f"Mira en {donde}: si está «{titulo}», pon en publicacion.json `ids` → `{grupo}` → "
            f'`"{clave}": {{"id": su Asset ID}}`; si no está, borra `ids` → `creando` → `{hueco}`. Y repite la orden.'
        )
        if pendientes.get(hueco, {}).get("huella") != marca:

            def apunta(r: dict) -> None:
                pendientes[hueco] = {"operacion": self.operacion_de(r), "huella": marca}

            creador = self.creador()  # antes de la señal: cortarse aquí no deja ninguna duda
            self.una_vez(hueco, marca, manda, apunta, relativa, mirar)
        try:
            r = self.resultado(pendientes[hueco]["operacion"], "asset:write", {"assetId": "{recurso}"})
        except FalloApi as e:
            if e.codigo != 404:
                raise
            raise FalloApi(
                404,
                f"Roblox no encuentra la subida de {relativa}. Repite la orden dentro de unos minutos; si sigue "
                f"igual, borra `ids` → `pendientes` → `{hueco}`, pero antes mira en {donde} que no esté ya.",
            ) from None
        error, recurso = r.get("error") or {}, r.get("response") or {}
        estado = (recurso.get("moderationResult") or {}).get("moderationState", "")
        if error or estado == "Rejected":
            porque = motivo(json.dumps(error).encode()) if error else "moderación"
            # lo rechazado se recuerda: insistir con lo mismo puede costarle un aviso a la cuenta
            if str(error.get("code")).upper() not in ("INTERNAL", "UNAVAILABLE", "UNKNOWN", "DEADLINE_EXCEEDED"):
                hechos[clave] = {"id": 0, "huella": marca, "motivo": porque}
            del pendientes[hueco]
            self.guarda()
            self.avisa(f"Roblox no ha querido {relativa}: {porque}.")
            return False
        numero = recurso["assetId"]
        hechos[clave] = {"id": numero if self.api.ensayo else int(numero), "huella": marca, "estado": estado}
        del pendientes[hueco]
        self.guarda()
        return True

    def sube_todo(self, grupo: str, cosas: list[tuple[str, str, str, str]]) -> tuple[int, list[str]]:
        """Sube (clave, fichero, título, descripción). Devuelve cuántos hay en Roblox y qué ficheros faltan."""
        self.revisa_moderacion(grupo)
        faltan = [fichero for _, fichero, *_ in cosas if not (self.carpeta / fichero).is_file()]
        puestos = 0
        for clave, fichero, titulo, descripcion in cosas:
            if fichero in faltan:
                continue
            try:
                if self.sube(grupo, clave, fichero, titulo, descripcion):
                    puestos += 1
                else:
                    self.sin_subir.append(fichero)
            except Fallo as e:
                if isinstance(e, FalloApi) and e.codigo in (401, 403):
                    raise
                self.avisa(f"{fichero}: {e}")
                self.sin_subir.append(fichero)
        return puestos, faltan

    def revisa_moderacion(self, grupo: str) -> None:
        """Pregunta por lo que seguía en revisión; lo rechazado se queda sin número."""
        for clave, hecho in self.ids.get(grupo, {}).items():
            if self.api.ensayo or not hecho.get("id") or hecho.get("estado") in (None, "Approved"):
                continue
            try:
                r = self.api.pedir("GET", f"/assets/v1/assets/{hecho['id']}", "asset:read")
            except FalloApi as e:
                if e.codigo in (401, 403):
                    raise
                self.avisa(f"No se ha podido mirar la moderación de {clave}: {e}")
                continue
            hecho["estado"] = (r.get("moderationResult") or {}).get("moderationState", "")
            if hecho["estado"] == "Rejected":
                hecho |= {"id": 0, "motivo": "moderación"}
                self.avisa(f"La moderación de Roblox ha rechazado {clave}: pon otro fichero y repite la orden entera.")
            self.guarda()

    def con_calma(self, que: str, accion) -> bool:
        """Hace algo experimental u opcional: si falla se avisa, pero no para lo demás."""
        try:
            return accion()
        except FalloApi as e:
            if e.codigo == 401:
                raise
            self.avisa(f"No se ha podido {que}: {e}")
        except INESPERADO as e:
            self.avisa(f"No se ha podido {que}: Roblox contesta algo que no esperaba ({type(e).__name__}: {e}).")
        self.a_mano.append(f"{que}: repite la orden o hazlo a mano (docs/PUBLICAR.md)")
        return False

    @property
    def limpio(self) -> str:
        """El nombre sin emojis, para los títulos de lo que se sube."""
        return re.sub(r"[^\w\s'-]", "", self.ficha["nombre"]).strip()

    # -- pasos

    def paso_universo(self) -> str:
        if self.ids.get("universo"):
            self.ids.get("creando", {}).pop("universo", None)
            e = self.experiencia()
            raiz = (e.get("rootPlace") or "").split("/")[-1]
            if not self.ids.get("lugar") and raiz.isdigit():
                self.ids["lugar"] = int(raiz)
                self.guarda()
            return f"ya existe: {self.u}, lugar {self.p} ({'PÚBLICA' if self.publica() else 'privada'})"

        def manda() -> dict:
            return self.api.pedir(
                "POST",
                "/universes/v1/universes/create",
                "universe:write",
                cuerpo={"templatePlaceId": PLANTILLA, "isPublish": True},
                simula={"universeId": "{universo}", "rootPlaceId": "{lugar}"},
                repetible=False,
            )

        def apunta(r: dict) -> None:
            universo, lugar = r["universeId"], r["rootPlaceId"]
            if not self.api.ensayo:
                universo, lugar = int(universo), int(lugar)
            self.ids["universo"], self.ids["lugar"] = universo, lugar

        self.una_vez(
            "universo",
            "universo",
            manda,
            apunta,
            "la experiencia",
            f"Mira en {PANEL}/creations: si hay una experiencia nueva, copia su «Universe ID» en `ids` → `universo` "
            "de publicacion.json; si no la hay, borra `ids` → `creando` → `universo`. Y repite la orden.",
        )
        return f"experiencia {self.u} creada, lugar {self.p}"

    def paso_audio(self) -> str:
        audios = self.ficha.get("audio", {})
        puestos, faltan = self.sube_todo(
            "audio", [(k, a["fichero"], a["titulo"], f"Audio for {self.limpio}") for k, a in audios.items()]
        )
        if faltan:
            self.avisa(f"Sin subir porque no están: {', '.join(faltan)}. Hasta entonces suena lo de serie de Roblox.")
        self.escribe_sonidos()
        return f"{cuenta(puestos, 'sonido', 'sonidos')} en Roblox"

    def escribe_sonidos(self) -> None:
        """Cambia sólo los números de `sfx`, `music` y `nyx`; el resto es de herramientas/sonido.py."""
        numeros = {k: h["id"] for k, h in self.ids.get("audio", {}).items() if k in ("sfx", "music", "nyx")}
        ruta = self.carpeta / "src/shared/SoundIds.luau"
        if not numeros or self.api.ensayo:
            return
        if not ruta.is_file():
            self.avisa("No está src/shared/SoundIds.luau: genera el sonido y repite el paso `audio`.")
            return
        texto = nuevo = ruta.read_text(encoding="utf-8")
        for clave, numero in sorted(numeros.items()):
            # una sola tabulación: la `nyx` de `regions` está más adentro
            nuevo, veces = re.subn(rf"(?m)^(\t{clave} = )\d+,", rf"\g<1>{numero},", nuevo)
            if not veces:
                self.avisa(f"SoundIds.luau no tiene `{clave}`: genera el sonido y repite el paso `audio`.")
        if nuevo != texto:
            escribe(ruta, nuevo)

    def paso_texturas(self) -> str:
        """Dibujos de los efectos. El juego funciona igual si falta alguno (0 = sin dibujo)."""
        dibujos = self.ficha.get("texturas", {})
        if not dibujos:
            return "este juego no tiene"
        puestos, faltan = self.sube_todo(
            "texturas", [(k, f, f"{self.limpio} {k}", f"Particle texture for {self.limpio}") for k, f in dibujos.items()]
        )
        if faltan:
            self.avisa(f"Sin subir porque no están: {', '.join(faltan)}.")
        if not self.api.ensayo:
            hechos = self.ids.get("texturas", {})
            filas = "".join(f"\t{k} = {hechos.get(k, {}).get('id', 0)},\n" for k in dibujos)
            escribe(
                self.carpeta / "src/shared/TextureIds.luau",
                "--!strict\n-- GENERADO por roblox/herramientas/publicar.py: no editar a mano.\n"
                f"-- Dibujos de texturas/. 0 = sin subir: el efecto sale sin él.\nreturn {{\n{filas}}}\n",
            )
        return f"{cuenta(puestos, 'dibujo', 'dibujos')} en Roblox"

    def paso_imagenes(self) -> str:
        cosas = [(self.ficha["icono"], self.ficha["icono"], f"{self.limpio} icon", "Icon")] if self.ficha.get("icono") else []
        for n, m in enumerate(self.ficha.get("miniaturas", []), 1):
            cosas.append((m["fichero"], m["fichero"], f"{self.limpio} thumbnail {n}", m.get("texto") or "Thumbnail"))
        puestas, faltan = self.sube_todo("imagenes", cosas)
        if faltan:
            usadas = {self.carpeta / fichero for _, fichero, *_ in cosas}
            hay = sorted(f.name for f in (self.carpeta / "marketing").glob("*.[pj][np]g") if f not in usadas)
            self.avisa(
                f"Sin subir porque no están: {', '.join(faltan)}."
                + (f" En marketing/ hay además {', '.join(hay)}: ¿son esas con otro nombre?" if hay else "")
            )
        return f"{cuenta(puestas, 'imagen', 'imágenes')} en Roblox"

    # -- tienda

    TIENDA = {
        "passes": {
            "ids": "pases",
            "ruta": "/game-passes/v1/universes/{u}/game-passes",
            "ambito": "game-pass",
            "lista": "gamePasses",
            "numero": "gamePassId",
            "icono_al_cambiar": "file",  # al crear se llama imageFile
        },
        "products": {
            "ids": "productos",
            "ruta": "/developer-products/v2/universes/{u}/developer-products",
            "ambito": "developer-product",
            "lista": "developerProducts",
            "numero": "productId",
            "icono_al_cambiar": "imageFile",
        },
    }

    def en_venta(self, grupo: str) -> dict[int, dict]:
        """Lo que hay ahora mismo en la tienda de Roblox: número → datos."""
        t, sale, pagina = self.TIENDA[grupo], {}, ""
        while True:
            r = self.api.pedir(
                "GET",
                t["ruta"].format(u=self.u) + "/creator",
                t["ambito"] + ":read",
                consulta={"pageSize": 50} | ({"pageToken": pagina} if pagina else {}),
                simula={},
            )
            sale |= {int(x[t["numero"]]): x for x in r.get(t["lista"], [])}
            pagina = r.get("nextPageToken")
            if not pagina:
                return sale

    @staticmethod
    def difiere(hay: dict, a: dict) -> bool:
        precio = (hay.get("priceInformation") or {}).get("defaultPriceInRobux")
        return (hay["name"], llano(hay.get("description")), precio, hay.get("isForSale")) != (
            a["nombre"],
            llano(a["descripcion"]),
            a["precio"],
            True,
        )

    def icono_de(self, clave: str) -> pathlib.Path | None:
        """Icono opcional de un pase o producto: <carpeta de iconos>/<clave>.png"""
        ruta = self.carpeta / self.ficha.get("tienda", {}).get("iconos", "marketing/tienda") / f"{clave}.png"
        return ruta if ruta.is_file() else None

    def paso_tienda(self) -> str:
        nuevos = cambiados = 0
        for grupo, t in self.TIENDA.items():
            apuntados: dict = self.ids.setdefault(t["ids"], {})
            hay = self.en_venta(grupo)
            for a in (a for a in self.articulos() if a["grupo"] == grupo):
                clave = a["clave"]
                numero = self.reconoce(grupo, a, hay, apuntados)
                icono = self.icono_de(clave)
                imagen = icono.read_bytes() if icono else b""
                marca, puestos = huella(imagen) if icono else "", self.ids.setdefault("iconos_tienda", {})
                partes = [
                    ("name", a["nombre"]),
                    ("description", a["descripcion"]),
                    ("isForSale", "true"),
                    ("price", a["precio"]),
                ]
                if icono and puestos.get(clave) != marca:
                    partes.append(("imageFile", imagen, "image/png", icono.name))
                nota = f"{a['nombre']} · {int(a['precio'])} R$"
                if numero is None:
                    numero = self.crea(grupo, a, partes, apuntados, nota)
                    nuevos += 1
                elif self.api.ensayo:
                    self.modifica(grupo, numero, partes, nota + " (sólo si algo ha cambiado)")
                elif len(partes) > 4 or self.difiere(hay[numero], a):
                    self.modifica(grupo, numero, partes, nota)
                    cambiados += 1
                apuntados[clave] = numero
                self.ids.get("creando", {}).pop(f"{t['ids']}/{clave}", None)
                if marca:
                    puestos[clave] = marca
                self.guarda()
        self.escribe_tienda()
        total = len(self.articulos())
        return f"{total} artículos: {cuenta(nuevos, 'nuevo', 'nuevos')}, {cuenta(cambiados, 'cambiado', 'cambiados')}"

    def reconoce(self, grupo: str, a: dict, hay: dict[int, dict], apuntados: dict) -> int | None:
        """El número de un artículo que ya existe: el apuntado o, si no lo hay, uno con su nombre."""
        t, numero = self.TIENDA[grupo], apuntados.get(a["clave"])
        if self.api.ensayo:
            return numero
        if numero and numero not in hay:
            # la lista puede ir con retraso: se pregunta por él antes de darlo por perdido
            try:
                ruta = f"{t['ruta'].format(u=self.u)}/{numero}/creator"
                hay[numero] = self.api.pedir("GET", ruta, t["ambito"] + ":read")
            except FalloApi as e:
                if e.codigo != 404:
                    raise
                numero = None
        if numero:
            return numero
        ocupados = set(apuntados.values())
        return next((n for n, x in hay.items() if x["name"] == a["nombre"] and n not in ocupados), None)

    def busca(self, grupo: str, a: dict, apuntados: dict) -> int | None:
        """Tras un corte: la lista de Roblox puede tardar unos segundos en enseñar lo recién creado."""
        for espera in (3, 6, 12):
            self.api.duerme(espera)
            numero = self.reconoce(grupo, a, self.en_venta(grupo), apuntados)
            if numero:
                return numero
        return None

    def crea(self, grupo: str, a: dict, partes: list[tuple], apuntados: dict, nota: str):
        """Crea un artículo. La tienda se puede consultar, así que ante la duda primero se mira."""
        t = self.TIENDA[grupo]
        creando = self.ids.setdefault("creando", {})
        hueco = f"{t['ids']}/{a['clave']}"
        if hueco in creando and not self.api.ensayo:
            numero = self.busca(grupo, a, apuntados)
            if numero:
                return numero
        creando[hueco] = a["nombre"]
        self.guarda()
        try:
            r = self.api.pedir(
                "POST",
                t["ruta"].format(u=self.u),
                t["ambito"] + ":write",
                partes=partes,
                simula={t["numero"]: "{nuevo}"},
                repetible=False,
                nota=nota,
            )
            return r[t["numero"]]
        except (Duda, *INESPERADO):
            di(f"      … no está claro si se creó «{a['nombre']}»: lo miro")
            numero = self.busca(grupo, a, apuntados)
            if numero:
                return numero
            raise Fallo(
                f"No está claro si se ha creado «{a['nombre']}». Repite la orden dentro de unos minutos: si ya "
                "existe se reconoce por su nombre y no se crea otra vez."
            ) from None
        except Fallo:
            del creando[hueco]
            self.guarda()
            raise

    def modifica(self, grupo: str, numero, partes: list[tuple], nota: str) -> None:
        t = self.TIENDA[grupo]
        partes = [(t["icono_al_cambiar"], *p[1:]) if p[0] == "imageFile" else p for p in partes]
        self.api.pedir("PATCH", f"{t['ruta'].format(u=self.u)}/{numero}", t["ambito"] + ":write", partes=partes, nota=nota)

    def numeros(self, grupo: str) -> dict[str, int]:
        """Los números que tiene que llevar el juego: 0 en lo que aún no existe."""
        apuntados = self.ids.get(self.TIENDA[grupo]["ids"], {})
        return {a["clave"]: apuntados.get(a["clave"], 0) for a in self.articulos() if a["grupo"] == grupo}

    def texto_ids(self) -> str:
        bloques = ""
        for grupo in self.TIENDA:
            lineas = "".join(f"\t\t{clave} = {n},\n" for clave, n in self.numeros(grupo).items())
            bloques += f"\t{grupo} = {{\n{lineas}\t}} :: {{ [string]: number }},\n"
        return f"{CABECERA_IDS}return {{\n{bloques}}}\n"

    def escribe_tienda(self) -> None:
        """ProductIds.luau entero, con los números de verdad."""
        ruta = self.carpeta / "src/shared/ProductIds.luau"
        if not self.api.ensayo and (not ruta.is_file() or ruta.read_text(encoding="utf-8") != self.texto_ids()):
            escribe(ruta, self.texto_ids())

    # -- lugar

    def compila(self, destino: pathlib.Path) -> bytes:
        for programa in ("rojo", "lune"):
            if not shutil.which(programa):
                raise Fallo(f"Falta el programa `{programa}` para compilar el lugar (ver docs/PUBLICAR.md).")
        destino.parent.mkdir(parents=True, exist_ok=True)
        entorno = {k: v for k, v in os.environ.items() if k != "ROBLOX_API_KEY"}
        for orden in (
            ["rojo", "build", f"{self.proyecto}/default.project.json", "-o", str(destino)],
            ["lune", "run", "herramientas/paquete.luau", self.proyecto, str(destino)],
        ):
            r = subprocess.run(orden, cwd=RAIZ, env=entorno, capture_output=True, text=True, encoding="utf-8")
            if r.returncode:
                raise Fallo(f"No pasa `{' '.join(orden[:3])}`:\n{(r.stdout + r.stderr).strip()[-1500:]}")
        return destino.read_bytes()

    def compila_aparte(self) -> bytes:
        with tempfile.TemporaryDirectory() as aparte:
            return self.compila(pathlib.Path(aparte) / f"{self.proyecto}.rbxl")

    def paso_lugar(self) -> str:
        if self.api.ensayo:
            datos = self.compila_aparte()
        else:
            datos = self.compila(self.carpeta / "build" / f"{self.proyecto}.rbxl")
        marca = huella(datos)
        subido = self.ids.get("subido", {})
        if subido.get("huella") == marca:
            return f"sin cambios: sigue la versión {subido['version']}"
        ambito = "universe:publish"
        pendientes = self.ids.setdefault("pendientes", {})
        seguida = pendientes.get("lugar", {}).get("huella") == marca
        if not seguida:
            peticion = {"assetId": str(self.p), "assetType": "Place", "published": True}
            r = self.api.pedir(
                "PATCH",
                f"/assets/v1/assets/{self.p}",
                ambito,
                partes=[
                    ("request", json.dumps(peticion), "application/json"),
                    ("fileContent", datos, "application/octet-stream", f"{self.proyecto}.rbxl"),
                ],
                simula={"path": "operations/{operación}"},
            )
            pendientes["lugar"] = {"operacion": self.operacion_de(r), "huella": marca}
            self.guarda()
        try:
            r = self.resultado(pendientes["lugar"]["operacion"], ambito, {"revisionId": "{versión}"})
        except FalloApi as e:
            if e.codigo == 404:  # Roblox ya se ha olvidado de ella: volver a subir es inofensivo
                del pendientes["lugar"]
                self.guarda()
                if seguida:
                    return self.paso_lugar()
            raise
        if r.get("error"):
            del pendientes["lugar"]
            self.guarda()
            raise Fallo(f"Roblox no ha aceptado el lugar: {motivo(json.dumps(r['error']).encode())}.")
        version = r["response"]["revisionId"]
        self.ids["subido"] = {"version": version, "huella": marca}
        del pendientes["lugar"]
        self.guarda()
        return f"versión {version} publicada ({pesa(len(datos))})"

    # -- ficha

    def paso_ficha(self) -> str:
        hecho = []
        traducida = self.con_calma("traducir el nombre y la descripción", self.traduce)
        descripcion = self.texto("en-us")
        if not traducida and self.ficha.get("parrafo_es"):
            descripcion += "\n\n" + self.ficha["parrafo_es"]
        lugar = {
            "displayName": self.ficha["nombre"],
            "description": descripcion,
            "serverSize": self.ficha["jugadores_maximos"],
        }
        camino = f"/cloud/v2/universes/{self.u}/places/{self.p}"
        hay = self.api.pedir("GET", camino, simula={})
        cambia = {k: v for k, v in lugar.items() if (llano(hay.get(k)) != llano(v) if isinstance(v, str) else hay.get(k) != v)}
        if cambia:
            self.api.pedir(
                "PATCH", camino, "universe.place:write", consulta={"updateMask": ",".join(cambia)}, cuerpo=cambia
            )
            hecho.append("textos y jugadores")
        if self.ajustes():
            hecho.append("dispositivos y servidores privados")
        if self.con_calma("poner el icono y las miniaturas", self.escaparate):
            hecho.append("el icono y las miniaturas")
        genero = self.ficha.get("genero")
        if genero and not self.publica():
            self.a_mano.append(
                f"el género, «{genero['genero']} → {genero['subgenero']}», en Publish settings → Game details "
                "(con la clave no se puede)"
            )
        return ("puesto: " + ", ".join(hecho)) if hecho else "ya estaba todo puesto"

    def traduce(self) -> bool:
        """Nombre y descripción en otros idiomas."""
        idiomas = [i for i in IDIOMAS if self.texto(i)]
        datos = [
            {
                "name": self.ficha["nombre"],
                "description": self.texto(i),
                "languageCode": IDIOMAS[i],
            }
            for i in idiomas
        ]
        if not datos:
            return False
        marca = huella(json.dumps(datos).encode())
        if self.ids.get("traducido") == marca:
            return True
        base, ambito = "/legacy-game-internationalization/v1", "legacy-universe:manage"
        # por defecto el idioma de origen es el de la cuenta: hay que decir que el texto base es inglés
        self.api.pedir("PATCH", f"{base}/source-language/games/{self.u}", ambito, consulta={"languageCode": "en"})
        self.api.pedir(
            "PATCH",
            f"{base}/supported-languages/games/{self.u}",
            ambito,
            cuerpo=[{"languageCodeType": "Language", "languageCode": d["languageCode"], "delete": False} for d in datos],
        )
        r = self.api.pedir("PATCH", f"{base}/name-description/games/{self.u}", ambito, cuerpo={"data": datos})
        mal = r.get("failedOperations") or []
        if mal:
            detalle = ", ".join(f"{m.get('languageCode')} (error {m.get('errorCode')})" for m in mal)
            raise FalloApi(400, f"Roblox no ha guardado {detalle}.")
        self.ids["traducido"] = marca
        self.guarda()
        return True

    def ajustes(self) -> bool:
        """Dispositivos y servidores privados."""
        hay = self.experiencia(otra_vez=True)
        quiere = {campo: self.ficha["dispositivos"][k] for k, campo in DISPOSITIVOS.items() if k in self.ficha["dispositivos"]}
        precio = self.ficha.get("servidor_privado_robux")
        if precio is not None:
            if self.publica() or self.api.ensayo:
                quiere["privateServerPriceRobux"] = precio
            else:
                self.a_mano.append("cuando el juego sea público, repite `--solo ficha` para abrir los servidores privados")
        # un «no» puede llegar como campo ausente
        cambia = {k: v for k, v in quiere.items() if (bool(hay.get(k)) if isinstance(v, bool) else hay.get(k)) != v}
        if cambia:
            self.api.pedir(
                "PATCH",
                f"/cloud/v2/universes/{self.u}",
                "universe:write",
                consulta={"updateMask": ",".join(cambia)},
                cuerpo=cambia,
                nota="los servidores privados, sólo si ya es pública" if "privateServerPriceRobux" in cambia else "",
            )
            self._experiencia = None
        return bool(cambia)

    def imagen(self, fichero: str | None):
        """El número de una imagen ya subida."""
        numero = self.ids.get("imagenes", {}).get(fichero, {}).get("id")
        if not numero and self.api.ensayo and fichero and (self.carpeta / fichero).is_file():
            return "{imagen}"
        return numero

    def escaparate_pendiente(self) -> dict:
        """Qué falta por poner del icono y las miniaturas de la página del juego."""
        quiere = {}
        if self.imagen(self.ficha.get("icono")):
            quiere["icon"] = f"assets/{self.imagen(self.ficha['icono'])}"
        previas = [
            {"asset": f"assets/{self.imagen(m['fichero'])}", "altText": m.get("texto", "")}
            for m in self.ficha.get("miniaturas", [])
            if self.imagen(m["fichero"])
        ]
        if previas:
            quiere["previews"] = previas
        if not quiere:
            return {}
        consulta = {"readMask": "icon,previews"}
        hay = self.api.pedir("GET", f"/assets/v1/assets/{self.p}", "asset:read", consulta=consulta, simula={})
        hay = {
            "icon": hay.get("icon"),
            "previews": [{"asset": p.get("asset"), "altText": p.get("altText") or ""} for p in hay.get("previews") or []],
        }
        return {k: v for k, v in quiere.items() if hay[k] != v}

    def escaparate(self) -> bool:
        pendiente = self.escaparate_pendiente()
        for campo, valor in pendiente.items():
            peticion = {"assetId": str(self.p), campo: valor}
            self.api.pedir(
                "PATCH",
                f"/assets/v1/assets/{self.p}",
                "asset:write",
                consulta={"updateMask": campo},
                partes=[("request", json.dumps(peticion, ensure_ascii=False), "application/json")],
                nota="icono" if campo == "icon" else cuenta(len(valor), "miniatura", "miniaturas"),
            )
        return bool(pendiente)

    # -- comprobar

    def paso_comprobar(self) -> str:
        for grupo in ("audio", "imagenes"):
            self.revisa_moderacion(grupo)
            for clave, hecho in self.ids.get(grupo, {}).items():
                if hecho.get("id") and hecho.get("estado") == "Reviewing":
                    self.a_mano.append(f"que la moderación de Roblox revise {clave}: se mira al repetir la orden")
        for intento in range(1, 4):
            malas = self.compara()
            if not malas or self.api.ensayo:
                break
            if intento < 3:
                self.api.duerme(5)  # lo recién cambiado puede tardar unos segundos en verse
        for mala in malas:
            self.avisa(mala)
        self.diferencias = len(malas)
        return f"hay {cuenta(len(malas), 'diferencia', 'diferencias')}" if malas else "lo publicado es lo de aquí"

    def compara(self) -> list[str]:
        """En qué se diferencia lo que hay en Roblox de lo que hay aquí."""
        malas, ficha, subido = [], self.ficha, self.ids.get("subido", {})
        e = self.experiencia(otra_vez=True)
        lugar = self.api.pedir("GET", f"/cloud/v2/universes/{self.u}/places/{self.p}", simula={})
        for que, hay, quiere in (
            ("El nombre", lugar.get("displayName"), ficha["nombre"]),
            ("Los jugadores por servidor", lugar.get("serverSize"), ficha["jugadores_maximos"]),
            *((f"El dispositivo {k}", bool(e.get(DISPOSITIVOS[k])), v) for k, v in ficha["dispositivos"].items()),
        ):
            if hay != quiere:
                malas.append(f"{que}: en Roblox pone {hay!r} y aquí {quiere!r}. Repite el paso `ficha`.")
        if not llano(lugar.get("description")).startswith(llano(self.texto("en-us"))):
            malas.append("La descripción publicada no es la de aquí: o falta el paso `ficha` o la ha cambiado el filtro.")
        if self.escaparate_pendiente():
            malas.append("El icono o las miniaturas no son los de aquí: repite el paso `ficha`.")

        consulta = {"maxPageSize": 50}
        r = self.api.pedir("GET", f"/assets/v1/assets/{self.p}/versions", "asset:read", consulta=consulta, simula={})
        versiones = {v["path"].split("/")[-1]: v.get("published", False) for v in r.get("assetVersions") or []}
        if not subido:
            malas.append("El juego no está subido: falta el paso `lugar`.")
        elif versiones.get(subido["version"]) is False:
            malas.append(f"La versión {subido['version']} está guardada pero sin publicar: repite el paso `lugar`.")
        if subido and not self.api.ensayo and huella(self.compila_aparte()) != subido["huella"]:
            malas.append("El código ha cambiado desde la última subida: repite el paso `lugar`.")

        for grupo, t in self.TIENDA.items():
            hay, apuntados = self.en_venta(grupo), self.ids.get(t["ids"], {})
            if self.api.ensayo:
                continue
            for a in (a for a in self.articulos() if a["grupo"] == grupo):
                numero = apuntados.get(a["clave"])
                if not numero or self.reconoce(grupo, a, hay, apuntados) != numero:
                    malas.append(f"«{a['nombre']}» no está en la tienda de Roblox: repite el paso `tienda`.")
                elif self.difiere(hay[numero], a):
                    malas.append(f"«{a['nombre']}» no tiene el nombre, el texto o el precio de aquí: repite `tienda`.")
        ruta = self.carpeta / "src/shared/ProductIds.luau"
        if not self.api.ensayo and (not ruta.is_file() or ruta.read_text(encoding="utf-8") != self.texto_ids()):
            malas.append("ProductIds.luau no lleva los números de la tienda: repite los pasos `tienda` y `lugar`.")
        return [] if self.api.ensayo else malas

    # -- revisar antes de mandar

    def revisa(self, pasos: list[str]) -> list[str]:
        """Todo lo que está mal en local; con algo aquí no se manda nada."""
        mal, ficha = [], self.ficha
        for campo in ("nombre", "descripcion", "jugadores_maximos", "dispositivos"):
            if not ficha.get(campo):
                mal.append(f"falta «{campo}» en publicacion.json")
        if mal:
            return mal
        if "ficha" in pasos:
            if largo(ficha["nombre"]) > 50:
                self.avisa(f"El nombre mide {largo(ficha['nombre'])} caracteres y Roblox suele admitir 50.")
            textos = {i: self.texto(i) for i in ("en-us", *IDIOMAS)}
            textos["en-us con el párrafo en español"] = f"{textos['en-us']}\n\n{ficha.get('parrafo_es', '')}"
            for idioma, texto in textos.items():
                if not texto.strip():
                    mal.append(f"falta la descripción {idioma}")
                elif largo(texto) > 1000:
                    mal.append(f"la descripción {idioma} mide {largo(texto)} caracteres (máximo 1000)")
            if not 1 <= ficha["jugadores_maximos"] <= 100:
                mal.append("jugadores_maximos tiene que estar entre 1 y 100")
            for clave in ficha["dispositivos"]:
                if clave not in DISPOSITIVOS:
                    mal.append(f"dispositivo desconocido: {clave}")
            precio = ficha.get("servidor_privado_robux")
            if precio is not None and (not isinstance(precio, int) or precio < 0):
                mal.append("servidor_privado_robux tiene que ser un número (0 = gratis) o null (sin servidores privados)")
        if "tienda" in pasos or "comprobar" in pasos:
            for a in self.articulos():
                quien = f"{a['grupo']}.{a['clave']}"
                if not a["nombre"] or not a["descripcion"]:
                    mal.append(f"{quien} no tiene nombre o descripción en Strings.luau ni en publicacion.json")
                if not a["precio"] or a["precio"] > 1_000_000_000:
                    mal.append(f"{quien} tiene un precio que no vale: {a['precio']}")
                icono = self.icono_de(a["clave"])
                if icono and (icono.stat().st_size > 5 * MB or max(medidas(icono.read_bytes()) or (9999,)) > 512):
                    mal.append(f"el icono {icono.name} pasa de 512×512 o de 5 MB")
            nombres = [(a["grupo"], a["nombre"]) for a in self.articulos()]
            for grupo, nombre in sorted({n for n in nombres if nombres.count(n) > 1}):
                mal.append(f"hay dos artículos de {grupo} que se llaman «{nombre}»")
        if "audio" in pasos:
            for dato in ficha.get("audio", {}).values():
                mal += self.revisa_audio(dato["fichero"])
        if "texturas" in pasos:
            for fichero in ficha.get("texturas", {}).values():
                ruta = self.carpeta / fichero
                if ruta.is_file() and max(medidas(ruta.read_bytes()) or (9999,)) > 1024:
                    mal.append(f"{fichero} no es un PNG de 1024 o menos")
        if "imagenes" in pasos:
            mal += self.revisa_imagen(ficha.get("icono"), True)
            for m in ficha.get("miniaturas", []):
                mal += self.revisa_imagen(m["fichero"], False)
            if len(ficha.get("miniaturas", [])) > 10:
                mal.append("caben 10 miniaturas como mucho")
        return mal

    def revisa_audio(self, relativa: str) -> list[str]:
        ruta = self.carpeta / relativa
        if not tipo_de(ruta).startswith("audio"):
            return [f"{relativa}: el sonido tiene que ser .ogg, .mp3, .wav o .flac"]
        if not ruta.is_file():
            return []
        datos, mal = ruta.read_bytes(), []
        if len(datos) > 20 * MB:
            mal.append(f"{relativa} pesa {pesa(len(datos))} (máximo 20 MB)")
        return mal

    def revisa_imagen(self, relativa: str | None, icono: bool) -> list[str]:
        ruta = self.carpeta / (relativa or "")
        if not relativa or not ruta.is_file():
            return []
        datos = ruta.read_bytes()
        ancho, alto = (medidas(datos) if tipo_de(ruta).startswith("image") else None) or (0, 0)
        if not ancho:
            return [f"{relativa} no es un PNG o un JPEG que se pueda leer"]
        mal = []
        if len(datos) > 20 * MB or max(ancho, alto) >= 8000:
            mal.append(f"{relativa} es demasiado grande: {ancho}×{alto}, {pesa(len(datos))} (menos de 8000 y 20 MB)")
        if icono and (ancho != alto or ancho < 512):
            mal.append(f"el icono {relativa} mide {ancho}×{alto}: tiene que ser cuadrado y de 512 o más")
        if not icono:
            if abs(ancho / alto - 16 / 9) > 0.01:
                self.avisa(f"{relativa} mide {ancho}×{alto}: Roblox la estirará a 16:9 (lo ideal es 1920×1080).")
        return mal


CABECERA_IDS = """--!strict
-- GENERADO por roblox/herramientas/publicar.py: no editar a mano.
-- 0 = aún sin crear en Roblox (en Studio la compra se simula; publicado, no se ofrece).
"""

PASOS = [n.removeprefix("paso_") for n in vars(Juego) if n.startswith("paso_")]


def proyectos() -> list[str]:
    return sorted(f.parent.name for f in RAIZ.glob("*/publicacion.json"))


def enlace_clave() -> str:
    """Abre la página de crear la clave con todos los permisos ya marcados."""
    por_tipo: dict[str, list[str]] = {}
    for ambito in AMBITOS:
        tipo, operacion = ambito.rsplit(":", 1)
        por_tipo.setdefault(tipo, []).append(operacion)
    pide = [("prefill", "1")] + [("scope", f"{t}:*:{','.join(o)}") for t, o in por_tipo.items()]
    return f"{PANEL}/credentials?{urllib.parse.urlencode(pide, safe='*')}"


def publica(proyecto: str, api: Api, pasos: list[str]) -> None:
    j = Juego(proyecto, api)
    di(f"\n{j.ficha.get('nombre', proyecto)}{'  (ensayo: no se manda nada)' if api.ensayo else ''}")
    mal = j.revisa(pasos)
    for problema in mal:
        di(f"    ✗ {problema}")
    if mal and not api.ensayo:
        raise Fallo("Hay que arreglar eso antes de mandar nada.")
    for paso in pasos:
        di(f"  {paso}")
        antes = api.peticiones
        resultado = getattr(j, f"paso_{paso}")()
        if not api.ensayo:
            di(f"    {'✗' if paso == 'comprobar' and j.diferencias else '✓'} {resultado}")
        elif api.peticiones == antes:
            di("      nada que mandar")
    if mal:
        raise Fallo("El ensayo ha encontrado cosas que arreglar (✗).")
    if api.ensayo:
        return
    di(f"  Jugar: https://www.roblox.com/games/{j.p}")
    di(f"  Panel: {PANEL}/creations/experiences/{j.u}/overview")
    if not j.publica():
        j.a_mano.insert(0, "hacerla pública (docs/PUBLICAR.md): ahora mismo sólo entras tú")
    for cosa in j.a_mano:
        di(f"  Falta: {cosa}")
    if j.sin_subir:
        raise Fallo(f"Ha quedado sin subir: {', '.join(j.sin_subir)}. Mira los avisos de arriba.")
    if j.diferencias:
        raise Fallo("Lo publicado no es igual que lo de aquí: mira los avisos y repite la orden.")


def main() -> int:
    for salida in (sys.stdout, sys.stderr):
        salida.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("proyecto", help="la carpeta del juego, o «todos»")
    ap.add_argument("--ensayo", action="store_true", help="enseña lo que haría, sin mandar nada")
    ap.add_argument("--solo", metavar="paso,paso", help="hace sólo esos pasos: " + ", ".join(PASOS))
    args = ap.parse_args()
    pedidos = [p.strip() for p in args.solo.split(",") if p.strip()] if args.solo else PASOS
    raros = [p for p in pedidos if p not in PASOS]
    if raros:
        ap.error(f"no hay ningún paso {', '.join(raros)}: son {', '.join(PASOS)}")
    pasos = [p for p in PASOS if p in pedidos]
    if not pasos:
        ap.error("--solo se ha quedado sin pasos")
    mal = False
    try:
        api = Api(args.ensayo)
        if not CLAVE and not args.ensayo:
            di("Aviso: ROBLOX_API_KEY está vacía. Sólo funcionará si el entorno añade la clave por su cuenta.")
        for proyecto in proyectos() if args.proyecto == "todos" else [pathlib.PurePath(args.proyecto).name]:
            try:
                publica(proyecto, api, pasos)
            except Fallo as e:
                mal = True
                di(f"  ✗ {e}")
                if isinstance(e, FalloApi) and e.codigo == 401:
                    break
            except Exception as e:  # sin la traza de Python: podría llevar las cabeceras
                mal = True
                linea = e.__traceback__
                while linea.tb_next:
                    linea = linea.tb_next
                di(
                    f"  ✗ Error inesperado ({type(e).__name__}: {e}, línea {linea.tb_lineno}). "
                    "Repite la orden: seguirá por donde iba."
                )
    except Fallo as e:
        mal = True
        di(f"✗ {e}")
    except KeyboardInterrupt:
        di("\nInterrumpido: repite la misma orden y seguirá por donde iba.")
        return 130
    if args.ensayo:
        di("\nÁmbitos que necesita la clave:")
        for ambito in AMBITOS:
            if ambito in api.usados:
                di(f"  {ambito:45} {AMBITOS[ambito]}")
        di(f"\nPara crearla con todo ya marcado:\n{enlace_clave()}")
    return 1 if mal else 0


if __name__ == "__main__":
    sys.exit(main())
