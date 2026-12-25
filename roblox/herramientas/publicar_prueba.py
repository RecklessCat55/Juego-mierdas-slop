#!/usr/bin/env python3
"""Prueba publicar.py contra un Roblox de mentira en 127.0.0.1. Nunca sale a internet.

    python3 herramientas/publicar_prueba.py [filtro]

Cada caso copia un juego a una carpeta temporal, con sonidos, imágenes, `rojo` y `lune` de
mentira, y ejecuta la orden de verdad. El servidor imita las rutas, campos y respuestas de la
documentación de Open Cloud y rechaza lo que no esté en ella. Sólo para Linux y macOS.
"""
from __future__ import annotations

import concurrent.futures
import email.parser
import email.policy
import functools
import json
import os
import pathlib
import py_compile
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

AQUI = pathlib.Path(__file__).resolve().parent
JUEGO = "spin-tops-for-animals"
CLAVE = "clave-de-mentira-" + "Zq7+/" * 12
UNIVERSO, LUGAR = 7001, 7002
PUBLICAR = ("universe:publish",)
TIENDA = {
    "gamePasses": ("game-passes/v1", "game-passes", "gamePassId", "game-pass", "file"),
    "developerProducts": ("developer-products/v2", "developer-products", "productId", "developer-product", "imageFile"),
}
U = r"/cloud/v2/universes/(\d+)"
I = r"/legacy-game-internationalization/v1"


class Roblox:
    """El estado de la cuenta falsa y lo que contesta a cada petición."""

    def __init__(self):
        self.cerrojo = threading.RLock()
        self.universos: list[dict] = []
        self.recursos: dict[int, dict] = {}
        self.operaciones: dict[str, dict] = {}
        self.tienda: dict[str, dict[int, dict]] = {clase: {} for clase in TIENDA}
        self.lugar = {"displayName": "Baseplate", "description": "", "serverSize": 50, "icon": "", "previews": []}
        self.versiones: list[dict] = []
        self.idiomas: dict = {}
        self.peticiones: list[tuple[str, str]] = []
        self.ambitos: set[str] = set()
        self.quejas: list[str] = []
        self.numero = 9000
        # averías: (patrón sobre «MÉTODO ruta», acción, veces)
        self.averias: list[list] = []
        self.corte: tuple[int, str] | None = None  # (número de petición, «antes» o «después»)
        self.proceso: subprocess.Popen | None = None
        self.moderacion = "Approved"
        self.retraso = 0  # cuántas listas de la tienda tarda en aparecer lo recién creado

    def nuevo(self) -> int:
        self.numero += 1
        return self.numero

    def exige(self, va: bool, porque: str) -> None:
        if not va:
            self.quejas.append(porque)
            raise ValueError(porque)

    # -- cada ruta: (método, patrón, ámbito según la documentación, función)

    def rutas(self):
        r = [
            ("POST", r"/universes/v1/universes/create", "universe:write", self.crea_universo),
            ("GET", U, "", self.lee_universo),
            ("PATCH", U, "universe:write", self.cambia_universo),
            ("GET", U + r"/places/(\d+)", "", self.lee_lugar),
            ("PATCH", U + r"/places/(\d+)", "universe.place:write", self.cambia_lugar),
            ("POST", r"/assets/v1/assets", "asset:write", self.crea_recurso),
            ("PATCH", r"/assets/v1/assets/(\d+)", "asset:write", self.cambia_recurso),
            ("GET", r"/assets/v1/assets/(\d+)", "asset:read", self.lee_recurso),
            ("GET", r"/assets/v1/assets/(\d+)/versions", "asset:read", self.lee_versiones),
            ("GET", r"/assets/v1/operations/([\w-]+)", "", self.lee_operacion),
            ("PATCH", I + r"/source-language/games/(\d+)", "legacy-universe:manage", self.idioma_origen),
            ("PATCH", I + r"/supported-languages/games/(\d+)", "legacy-universe:manage", self.idiomas_admitidos),
            ("PATCH", I + r"/name-description/games/(\d+)", "legacy-universe:manage", self.traducciones),
        ]
        for clase, (base, coleccion, _, ambito, _) in TIENDA.items():
            raiz = rf"/{base}/universes/(\d+)/{coleccion}"
            r += [
                ("GET", raiz + "/creator", ambito + ":read", lambda p, *g, c=clase: self.lista(c, p)),
                ("GET", raiz + r"/(\d+)/creator", ambito + ":read", lambda p, u, n, c=clase: self.uno(c, n)),
                ("POST", raiz, ambito + ":write", lambda p, u, c=clase: self.crea_articulo(c, p)),
                ("PATCH", raiz + r"/(\d+)", ambito + ":write", lambda p, u, n, c=clase: self.cambia_articulo(c, n, p)),
            ]
        return r

    def crea_universo(self, p):
        cuerpo = p["json"]
        self.exige(set(cuerpo) == {"templatePlaceId", "isPublish"}, f"campos de universo {cuerpo}")
        u, lugar = UNIVERSO + 10 * len(self.universos), LUGAR + 10 * len(self.universos)
        self.universos.append({"id": u, "lugar": lugar, "ajustes": {"desktopEnabled": True}})
        return 200, {"universeId": u, "rootPlaceId": lugar}

    def universo(self, n) -> dict:
        return next(u for u in self.universos if u["id"] == int(n))

    def lee_universo(self, p, n):
        u = self.universo(n)
        # como en proto3, un «no» no viaja
        ajustes = {k: v for k, v in u["ajustes"].items() if v is not False}
        return 200, {
            "path": f"universes/{n}",
            "user": "users/1234",
            "visibility": "PRIVATE",
            "rootPlace": f"universes/{n}/places/{u['lugar']}",
            **ajustes,
        }

    def cambia_universo(self, p, n):
        campos = p["consulta"]["updateMask"].split(",")
        self.exige(set(campos) == set(p["json"]), "updateMask del universo no cuadra con el cuerpo")
        self.universo(n)["ajustes"].update(p["json"])
        return 200, {}

    def lee_lugar(self, p, u, lugar):
        return 200, {k: self.lugar[k] for k in ("displayName", "description", "serverSize")}

    def cambia_lugar(self, p, u, lugar):
        campos = p["consulta"]["updateMask"].split(",")
        self.exige(set(campos) == set(p["json"]) <= {"displayName", "description", "serverSize"}, "campos del lugar")
        self.lugar.update(p["json"])
        return 200, {}

    def crea_recurso(self, p):
        peticion = json.loads(p["partes"]["request"][0])
        datos, tipo = p["partes"]["fileContent"]
        contexto = peticion["creationContext"]
        self.exige(contexto["creator"] == {"userId": "1234"} and contexto["expectedPrice"] == 0, "creationContext")
        clase = {"audio/ogg": "Audio", "image/png": "Image"}.get(tipo)
        self.exige(peticion["assetType"] == clase, f"assetType {peticion['assetType']} con {tipo}")
        self.exige(clase != "Image" or contexto.get("assetPrivacy") == "OpenUse", "imagen sin OpenUse")
        self.exige(len(peticion["displayName"]) <= 50, "título de más de 50 letras")
        n = self.nuevo()
        self.recursos[n] = {"titulo": peticion["displayName"], "clase": clase, "datos": datos}
        operacion = f"op-{n}"
        self.operaciones[operacion] = {"recurso": n, "consultas": 0}
        return 200, {"path": f"operations/{operacion}"}

    def cambia_recurso(self, p, n):
        peticion = json.loads(p["partes"]["request"][0])
        self.exige(peticion["assetId"] == n, "assetId distinto del de la ruta")
        if "fileContent" in p["partes"]:
            self.exige(peticion.get("assetType") == "Place" and peticion.get("published") is True, "publicar lugar")
            self.versiones.append({"datos": p["partes"]["fileContent"][0]})
            operacion = f"op-{self.nuevo()}"
            self.operaciones[operacion] = {"version": str(len(self.versiones)), "consultas": 0}
            return 200, {"path": f"operations/{operacion}"}
        campo = p["consulta"]["updateMask"]
        self.exige(campo in ("icon", "previews") and campo in peticion, f"updateMask {campo}")
        self.lugar[campo] = peticion[campo]
        return 200, {"path": f"operations/op-{self.nuevo()}"}

    def lee_recurso(self, p, n):
        if int(n) in self.recursos:
            return 200, {"assetId": n, "moderationResult": {"moderationState": self.moderacion}}
        self.exige(p["consulta"].get("readMask") == "icon,previews", "lectura del lugar sin readMask")
        return 200, {"assetId": n, "icon": self.lugar["icon"], "previews": self.lugar["previews"]}

    def lee_versiones(self, p, n):
        return 200, {
            "assetVersions": [
                {"path": f"assets/{n}/versions/{i}", "published": True} for i in range(len(self.versiones), 0, -1)
            ]
        }

    def lee_operacion(self, p, operacion):
        o = self.operaciones.get(operacion)
        if not o:
            return 404, {"code": "NOT_FOUND", "message": "Operation not found"}
        o["consultas"] += 1
        base = {"path": f"operations/{operacion}", "operationId": operacion}
        if o["consultas"] < 2:
            return 200, base | {"done": False}
        if "version" in o:
            return 200, base | {"done": True, "response": {"revisionId": o["version"], "isPublished": True}}
        respuesta = {"assetId": str(o["recurso"]), "moderationResult": {"moderationState": self.moderacion}}
        return 200, base | {"done": True, "response": respuesta}

    def idioma_origen(self, p, u):
        self.idiomas["origen"] = p["consulta"]["languageCode"]
        return 200, {}

    def idiomas_admitidos(self, p, u):
        self.exige(all(d["languageCodeType"] == "Language" and d["delete"] is False for d in p["json"]), "idiomas")
        self.idiomas["admitidos"] = sorted(d["languageCode"] for d in p["json"])
        return 200, {}

    def traducciones(self, p, u):
        datos = p["json"]["data"]
        self.exige(all(len(d["description"]) <= 1000 and len(d["name"]) <= 50 for d in datos), "textos largos")
        self.idiomas["textos"] = {d["languageCode"]: d for d in datos}
        return 200, {"successOperations": datos, "failedOperations": []}

    # -- tienda

    def lista(self, clase, p):
        visibles = []
        for n, a in self.tienda[clase].items():
            if a["oculto"]:
                a["oculto"] -= 1
            else:
                visibles.append(self.ficha_articulo(clase, n))
        # páginas pequeñas para que haya que seguir el cursor
        desde = int(p["consulta"].get("pageToken") or 0)
        sigue = str(desde + 2) if desde + 2 < len(visibles) else ""
        return 200, {clase: visibles[desde : desde + 2], "nextPageToken": sigue}

    def ficha_articulo(self, clase, n):
        a = self.tienda[clase][int(n)]
        return {
            TIENDA[clase][2]: int(n),
            "name": a["name"],
            "description": a["description"],
            "isForSale": a["isForSale"],
            "priceInformation": {"defaultPriceInRobux": a["price"], "enabledFeatures": []},
        }

    def uno(self, clase, n):
        if int(n) not in self.tienda[clase]:
            return 404, {"message": "Not Found"}
        return 200, self.ficha_articulo(clase, n)

    def campos(self, p, imagen):
        permitidos = {"name", "description", "isForSale", "price", imagen}
        self.exige(set(p["partes"]) <= permitidos, f"campos de la tienda: {sorted(p['partes'])}")
        texto = {k: v[0].decode() for k, v in p["partes"].items() if k != imagen}
        return texto | {"price": int(texto["price"]), "isForSale": texto["isForSale"] == "true"}

    def crea_articulo(self, clase, p):
        datos = self.campos(p, "imageFile")
        n = self.nuevo()
        self.tienda[clase][n] = datos | {"oculto": self.retraso, "imagen": p["partes"].get("imageFile", (b"",))[0]}
        return 200, self.ficha_articulo(clase, n)

    def cambia_articulo(self, clase, n, p):
        imagen = TIENDA[clase][4]
        self.tienda[clase][int(n)].update(self.campos(p, imagen))
        if imagen in p["partes"]:
            self.tienda[clase][int(n)]["imagen"] = p["partes"][imagen][0]
        return 200, {}

    # -- comprobaciones

    def duplicados(self) -> list[str]:
        mal = []
        if len(self.universos) > 1:
            mal.append(f"{len(self.universos)} experiencias")
        for que, nombres in [("recursos", [r["titulo"] for r in self.recursos.values()])] + [
            (clase, [a["name"] for a in cosas.values()]) for clase, cosas in self.tienda.items()
        ]:
            repetidos = sorted({n for n in nombres if nombres.count(n) > 1})
            if repetidos:
                mal.append(f"{que} repetidos: {repetidos}")
        return mal


class Peticion(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def atiende(self):
        roblox: Roblox = self.server.roblox
        url = urllib.parse.urlsplit(self.path)
        cuerpo = self.rfile.read(int(self.headers.get("content-length") or 0))
        with roblox.cerrojo:
            roblox.peticiones.append((self.command, self.path))
            n = len(roblox.peticiones)
            if roblox.corte == (n, "antes"):
                return self.corta(roblox)
            averia = next(
                (a for a in roblox.averias if a[2] and re.search(a[0], f"{self.command} {url.path}")), None
            )
            accion = ""
            if averia:
                averia[2] -= 1
                accion = averia[1]
            eco = self.headers.get("x-api-key", "")
            if accion in ("401", "403"):
                # Roblox no debería devolver la clave, pero la herramienta no puede contar con ello
                if accion == "401":
                    return self.responde(401, {"errors": [{"code": 0, "message": f"Invalid API Key {eco}"}]})
                # forma no documentada y larga: el recorte del mensaje cae en medio de la clave
                return self.responde(403, {"raro": "x" * 150 + eco})
            if accion.startswith("429"):
                return self.responde(429, {"message": "Too many requests"}, {"retry-after": accion[4:] or "1"})
            if accion == "500":
                return self.responde(500, {"message": f"Internal error for {eco}"})
            if accion.startswith("302 "):
                return self.responde(302, {}, {"location": accion[4:]})
            try:
                estado, datos = self.procesa(roblox, url, cuerpo)
            except Exception as e:  # una petición que la documentación no admite
                roblox.quejas.append(f"{self.command} {url.path}: {type(e).__name__}: {e}")
                estado, datos = 400, {"message": str(e)}
            if roblox.corte == (n, "después"):
                return self.corta(roblox)
            if accion == "perdida":
                self.close_connection = True
                return None
            if accion == "500-tras":
                return self.responde(500, {"message": "Internal error"})
        return self.responde(estado, datos)

    do_GET = do_POST = do_PATCH = do_DELETE = atiende

    def procesa(self, roblox: Roblox, url, cuerpo):
        if self.headers.get("x-api-key") != CLAVE:
            return 401, {"errors": [{"code": 0, "message": "Invalid API Key"}]}
        p = {"consulta": dict(urllib.parse.parse_qsl(url.query)), "json": None, "partes": {}}
        tipo = self.headers.get("content-type", "")
        if tipo.startswith("application/json"):
            p["json"] = json.loads(cuerpo)
        elif tipo.startswith("multipart/form-data"):
            mensaje = email.parser.BytesParser(policy=email.policy.HTTP).parsebytes(
                f"Content-Type: {tipo}\r\n\r\n".encode() + cuerpo
            )
            for parte in mensaje.iter_parts():
                campo = parte.get_param("name", header="content-disposition")
                p["partes"][campo] = (parte.get_payload(decode=True), parte.get_content_type())
        for metodo, patron, ambito, accion in roblox.rutas():
            m = re.fullmatch(patron, url.path)
            if m and metodo == self.command:
                if ambito:
                    publica = "fileContent" in p["partes"] and patron == r"/assets/v1/assets/(\d+)"
                    roblox.ambitos.add("universe:publish" if publica else ambito)
                return accion(p, *m.groups())
        roblox.quejas.append(f"ruta que no existe: {self.command} {url.path}")
        return 404, {"message": "Not Found"}

    def responde(self, estado, datos, cabeceras=None):
        cuerpo = json.dumps(datos).encode()
        try:
            self.send_response(estado)
            for nombre, valor in (cabeceras or {}).items():
                self.send_header(nombre, valor)
            self.send_header("content-type", "application/json")
            self.send_header("content-length", str(len(cuerpo)))
            self.end_headers()
            self.wfile.write(cuerpo)
        except OSError:
            pass

    def corta(self, roblox: Roblox):
        """Como un apagón: el programa muere sin llegar a leer la respuesta."""
        roblox.proceso.kill()
        roblox.proceso.wait()
        self.close_connection = True


def png(ancho: int, alto: int, sello: str) -> bytes:
    return b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + struct.pack(">II", ancho, alto) + sello.encode()


@functools.lru_cache(maxsize=None)
def compilado() -> bytes:
    """publicar.py ya compilado: son cientos de órdenes y compilarlo en cada una se nota."""
    with tempfile.TemporaryDirectory() as carpeta:
        destino = pathlib.Path(carpeta, "publicar.pyc")
        py_compile.compile(str(AQUI / "publicar.py"), cfile=str(destino), doraise=True)
        return destino.read_bytes()


class Banco:
    """Una copia del juego, su servidor y la orden para publicarlo."""

    def __init__(self, sin: tuple = ()):
        # en memoria si se puede: la herramienta asegura cada escritura en disco y eso es lento
        memoria = "/dev/shm" if os.access("/dev/shm", os.W_OK) else None
        self.tmp = pathlib.Path(tempfile.mkdtemp(prefix="publicar-prueba-", dir=memoria))
        self.carpeta = self.tmp / JUEGO
        real = AQUI.parent / JUEGO
        (self.tmp / "herramientas").mkdir()
        (self.tmp / "herramientas/publicar.pyc").write_bytes(compilado())
        shutil.copytree(real / "src/shared", self.carpeta / "src/shared")
        shutil.copy(real / "default.project.json", self.carpeta)
        ficha = json.loads((real / "publicacion.json").read_text(encoding="utf-8"))
        ficha["ids"] = {}
        self.escribe_ficha(ficha)
        sonidos = self.carpeta / "src/shared/SoundIds.luau"
        sonidos.write_text(re.sub(r"(?m)^(\t\w+ = )\d+,", r"\g<1>0,", sonidos.read_text("utf-8")), "utf-8")
        ficheros = {a["fichero"]: b"OggS " + a["fichero"].encode() for a in ficha["audio"].values()}
        ficheros[ficha["icono"]] = png(512, 512, "icono")
        for i, m in enumerate(ficha["miniaturas"]):
            ficheros[m["fichero"]] = png(1920, 1080, f"miniatura {i}")
        ficheros[f"{ficha['tienda']['iconos']}/vip.png"] = png(512, 512, "vip")
        for nombre, datos in ficheros.items():
            if nombre not in sin:
                (self.carpeta / nombre).parent.mkdir(parents=True, exist_ok=True)
                (self.carpeta / nombre).write_bytes(datos)
        programas = self.tmp / "bin"
        programas.mkdir()
        # rojo: «build proyecto -o destino»; el paquete es una suma, así cambia si cambia el código
        (programas / "rojo").write_text(f'#!/bin/sh\nexec cksum {JUEGO}/src/shared/*.luau > "$4"\n')
        (programas / "lune").write_text("#!/bin/sh\nexit 0\n")
        for programa in programas.iterdir():
            programa.chmod(0o755)
        self.roblox = Roblox()
        self.servidor = ThreadingHTTPServer(("127.0.0.1", 0), Peticion)
        self.servidor.daemon_threads = True
        self.servidor.roblox = self.roblox
        threading.Thread(target=self.servidor.serve_forever, args=(0.02,), daemon=True).start()
        self.salida = ""

    def cierra(self) -> None:
        self.servidor.shutdown()
        self.servidor.server_close()
        shutil.rmtree(self.tmp, ignore_errors=True)

    def ficha(self) -> dict:
        return json.loads((self.carpeta / "publicacion.json").read_text(encoding="utf-8"))

    def escribe_ficha(self, ficha: dict) -> None:
        self.carpeta.mkdir(exist_ok=True)
        (self.carpeta / "publicacion.json").write_text(json.dumps(ficha, ensure_ascii=False, indent="\t"), "utf-8")

    def publica(self, *opciones: str, clave: str | None = CLAVE) -> int:
        entorno = {
            "PATH": f"{self.tmp / 'bin'}{os.pathsep}/usr/bin{os.pathsep}/bin",
            "ROBLOX_API_BASE": f"http://127.0.0.1:{self.servidor.server_port}",
            "PUBLICAR_PRISA": "0.001",
            "PYTHONDONTWRITEBYTECODE": "1",
        }
        if clave is not None:
            entorno["ROBLOX_API_KEY"] = clave
        orden = [sys.executable, "-S", str(self.tmp / "herramientas/publicar.pyc"), JUEGO, *opciones]
        with self.roblox.cerrojo:
            self.roblox.proceso = subprocess.Popen(
                orden, env=entorno, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8"
            )
        self.salida, _ = self.roblox.proceso.communicate(timeout=30)
        self.sin_clave()
        return self.roblox.proceso.returncode

    def sin_clave(self) -> None:
        """Ni entera ni en trozos, ni en pantalla ni en ningún fichero."""
        trozo = CLAVE[:20]
        assert trozo not in self.salida, f"la clave sale en pantalla:\n{self.salida}"
        for ruta in self.tmp.rglob("*"):
            assert not ruta.is_file() or trozo.encode() not in ruta.read_bytes(), f"la clave está en {ruta}"

    def ok(self, *opciones: str) -> None:
        codigo = self.publica(*opciones)
        assert codigo == 0, f"tenía que ir bien y salió {codigo}:\n{self.salida}"

    def falla(self, *dice: str, clave: str | None = CLAVE) -> None:
        codigo = self.publica(clave=clave)
        assert codigo == 1, f"tenía que fallar y salió {codigo}:\n{self.salida}"
        for texto in dice:
            assert texto in self.salida, f"no dice «{texto}»:\n{self.salida}"
        assert "Traceback" not in self.salida

    def recupera(self) -> None:
        """Lo que la herramienta le pide a la persona cuando no puede saber si algo se creó."""
        if "no lo repito" not in self.salida:
            return
        ficha, r = self.ficha(), self.roblox
        for hueco in list(ficha["ids"].get("creando", {})):
            if hueco == "universo":
                if r.universos:
                    ficha["ids"]["universo"] = r.universos[0]["id"]
                else:
                    del ficha["ids"]["creando"][hueco]
            elif hueco.startswith(("audio/", "imagenes/")):
                grupo, clave = hueco.split("/", 1)
                titulo = re.search(rf"si está «([^»]+)», pon en publicacion.json `ids` → `{grupo}`", self.salida)
                assert titulo, f"no explica cómo recuperar {hueco}:\n{self.salida}"
                hecho = [n for n, x in r.recursos.items() if x["titulo"] == titulo[1]]
                if hecho:
                    ficha["ids"].setdefault(grupo, {})[clave] = {"id": hecho[0]}
                else:
                    del ficha["ids"]["creando"][hueco]
        self.escribe_ficha(ficha)

    def completo(self) -> None:
        """Está todo publicado, apuntado y una sola vez."""
        r, ids, ficha = self.roblox, self.ficha()["ids"], self.ficha()
        assert not r.quejas, r.quejas
        assert not r.duplicados(), r.duplicados()
        assert len(r.universos) == 1 and ids["universo"] == r.universos[0]["id"]
        assert ids["lugar"] == r.universos[0]["lugar"]
        assert not ids.get("creando") and not ids.get("pendientes"), ids
        imagenes = 1 + len(ficha["miniaturas"])
        assert len(r.recursos) == len(ficha["audio"]) + imagenes, [x["titulo"] for x in r.recursos.values()]
        sonidos = (self.carpeta / "src/shared/SoundIds.luau").read_text("utf-8")
        for clave, hecho in ids["audio"].items():
            assert r.recursos[hecho["id"]]["datos"] == (self.carpeta / ficha["audio"][clave]["fichero"]).read_bytes()
            assert f"\t{clave} = {hecho['id']}," in sonidos
        assert "nyx = NumberRange.new(" in sonidos  # el tramo del efecto no se ha tocado
        productos = (self.carpeta / "src/shared/ProductIds.luau").read_text("utf-8")
        for clave_ids, clase in (("pases", "gamePasses"), ("productos", "developerProducts")):
            assert set(ids[clave_ids].values()) == set(r.tienda[clase]), (clave_ids, ids[clave_ids], r.tienda[clase])
            for clave, n in ids[clave_ids].items():
                assert f"\t\t{clave} = {n}," in productos
        assert r.tienda["gamePasses"][ids["pases"]["vip"]]["imagen"].startswith(b"\x89PNG")
        assert r.lugar["displayName"] == ficha["nombre"] and r.lugar["serverSize"] == ficha["jugadores_maximos"]
        assert r.lugar["description"] == "\n".join(ficha["descripcion"]["en-us"])
        assert r.lugar["icon"] == f"assets/{ids['imagenes'][ficha['icono']]['id']}"
        assert len(r.lugar["previews"]) == len(ficha["miniaturas"])
        assert r.idiomas["origen"] == "en" and r.idiomas["admitidos"] == ["es", "pt"]
        assert r.universos[0]["ajustes"]["mobileEnabled"] is True
        assert r.versiones and r.versiones[-1]["datos"], "no se ha publicado el lugar"


CASOS = []


def caso(funcion):
    CASOS.append(funcion)
    return funcion


@caso
def desde_cero_y_repetir(b: Banco):
    b.ok()
    b.completo()
    documento = (AQUI / "publicar.py").read_text("utf-8")
    declarados = set(re.findall(r'(?m)^    "([\w.-]+:\w+)": ', documento))
    assert b.roblox.ambitos == declarados, (b.roblox.ambitos ^ declarados)
    antes, ficha = len(b.roblox.peticiones), b.ficha()
    b.ok()
    b.completo()
    nuevas = b.roblox.peticiones[antes:]
    assert all(metodo == "GET" for metodo, ruta in nuevas if "internationalization" not in ruta), nuevas
    assert b.ficha() == ficha and len(b.roblox.versiones) == 1


@caso
def cambios_posteriores(b: Banco):
    b.ok()
    catalogo = b.carpeta / "src/shared/Products.luau"
    catalogo.write_text(catalogo.read_text("utf-8").replace("price = 199", "price = 210"), "utf-8")
    (b.carpeta / "marketing/tienda/vip.png").write_bytes(png(512, 512, "vip nuevo"))
    b.ok()
    b.completo()
    vip = b.roblox.tienda["gamePasses"][b.ficha()["ids"]["pases"]["vip"]]
    assert vip["price"] == 210 and vip["imagen"].endswith(b"vip nuevo")
    assert len(b.roblox.versiones) == 2


@caso
def ensayo_no_manda_nada(b: Banco):
    antes = {p: p.read_bytes() for p in b.carpeta.rglob("*") if p.is_file()}
    assert b.publica("--ensayo", clave=None) == 0, b.salida
    assert "POST  /universes/v1/universes/create" in b.salida and not b.roblox.peticiones
    assert antes == {p: p.read_bytes() for p in b.carpeta.rglob("*") if p.is_file()}


@caso
def clave_ausente(b: Banco):
    b.falla("ROBLOX_API_KEY está vacía", "(401)", clave=None)
    assert len(b.roblox.peticiones) == 1 and not b.roblox.universos
    assert not b.ficha()["ids"].get("creando")
    b.ok()
    b.completo()


@caso
def error_401(b: Banco):
    b.roblox.averias = [["game-passes", "401", 1]]
    b.falla("(401)", "game-pass:read")
    b.ok()
    b.completo()


@caso
def error_403_en_la_tienda(b: Banco):
    b.roblox.averias = [["POST /game-passes", "403", 1]]
    b.falla("le falta el ámbito «game-pass:write»")
    b.ok()
    b.completo()


@caso
def error_403_en_un_sonido(b: Banco):
    b.roblox.averias = [["POST /assets/v1/assets$", "403", 1]]
    b.falla("le falta el ámbito «asset:write»")
    b.ok()
    b.completo()


@caso
def error_429_con_espera(b: Banco):
    # la primera petición de cada familia se rechaza una vez, con Retry-After
    b.roblox.averias = [
        [patron, "429", 1]
        for patron in (
            "POST /universes",
            "POST /assets",
            "GET /assets/v1/operations",
            "POST /game-passes",
            "POST /developer-products",
            "PATCH /assets",
            "PATCH /cloud",
            "name-description",
        )
    ]
    b.ok()
    b.completo()
    assert b.salida.count("Roblox pide calma (429): otra vez en 1 s") == 8, b.salida


@caso
def error_429_demasiado_largo(b: Banco):
    b.roblox.averias = [["POST /universes", "429:3600", 1]]
    b.falla("vuelve en 60 minutos")
    assert not b.ficha()["ids"].get("creando")
    b.ok()
    b.completo()


@caso
def error_500_pasajero(b: Banco):
    b.roblox.averias = [["GET /cloud", "500", 2], ["PATCH /assets", "500", 1], ["name-description", "500", 1]]
    b.ok()
    b.completo()


@caso
def error_500_permanente(b: Banco):
    b.roblox.averias = [["GET /game-passes", "500", 99]]
    b.falla("Roblox está fallando (500)")
    b.roblox.averias = []
    b.ok()
    b.completo()


@caso
def error_500_al_crear(b: Banco):
    """No se sabe si lo creó: no se repite solo."""
    b.roblox.averias = [["POST /universes", "500", 1]]
    b.falla("no lo repito")
    assert sum(m == "POST" for m, _ in b.roblox.peticiones) == 1
    b.falla("no lo repito")
    assert not b.roblox.universos
    b.recupera()
    b.ok()
    b.completo()


def respuesta_perdida(patron: str, accion: str, sola: bool):
    def prueba(b: Banco):
        b.roblox.averias = [[patron, accion, 1]]
        codigo = b.publica()
        if not sola:
            assert codigo == 1, b.salida
            b.recupera()
            b.ok()
        else:
            assert codigo == 0, b.salida
        b.completo()

    prueba.__name__ = f"respuesta {'500 ' if accion == '500-tras' else ''}perdida en {patron}"
    CASOS.append(prueba)


for _accion in ("perdida", "500-tras"):
    respuesta_perdida("POST /universes", _accion, False)
    respuesta_perdida("POST /assets/v1/assets$", _accion, False)
    respuesta_perdida("POST /game-passes", _accion, True)
    respuesta_perdida("POST /developer-products", _accion, True)
    respuesta_perdida("PATCH /assets", _accion, True)


@caso
def lista_con_retraso(b: Banco):
    """Lo recién creado tarda en salir en la lista de la tienda."""
    b.roblox.retraso = 2
    b.roblox.averias = [["POST /game-passes", "perdida", 1]]
    b.ok()
    b.completo()


@caso
def redireccion(b: Banco):
    otro = Banco()
    try:
        b.roblox.averias = [["POST /universes", f"302 http://127.0.0.1:{otro.servidor.server_port}/robo", 1]]
        b.falla("(302)")
        assert not otro.roblox.peticiones, "ha seguido una redirección"
    finally:
        otro.cierra()


@caso
def base_de_pruebas_fuera_de_casa(b: Banco):
    entorno = {"ROBLOX_API_BASE": "http://127.0.0.1@example.invalid", "ROBLOX_API_KEY": CLAVE}
    r = subprocess.run(
        [sys.executable, str(b.tmp / "herramientas/publicar.pyc"), JUEGO],
        env=entorno,
        capture_output=True,
        text=True,
        timeout=30,
    )
    assert r.returncode == 1 and "tiene que apuntar a 127.0.0.1" in r.stdout, r.stdout + r.stderr


@caso
def audio_en_moderacion(b: Banco):
    b.roblox.moderacion = "Reviewing"
    b.ok()
    assert "que la moderación de Roblox revise" in b.salida
    b.completo()
    b.roblox.moderacion = "Approved"
    antes = len(b.roblox.recursos)
    b.ok()
    assert "que la moderación" not in b.salida and len(b.roblox.recursos) == antes
    b.completo()


@caso
def audio_rechazado(b: Banco):
    b.roblox.moderacion = "Rejected"
    b.falla("Roblox no ha querido audio/efectos.ogg", "Ha quedado sin subir")
    antes = len(b.roblox.recursos)
    b.roblox.moderacion = "Approved"
    b.falla("cambia el fichero para volver a probar")
    assert len(b.roblox.recursos) == antes, "ha vuelto a subir algo rechazado"


@caso
def rechazo_posterior(b: Banco):
    b.roblox.moderacion = "Reviewing"
    b.ok()
    b.roblox.moderacion = "Rejected"
    assert b.publica() == 1
    assert "La moderación de Roblox ha rechazado" in b.salida, b.salida
    assert "\tsfx = 0," in (b.carpeta / "src/shared/SoundIds.luau").read_text("utf-8")


def sin_miniaturas():
    ficha = json.loads((AQUI.parent / JUEGO / "publicacion.json").read_text("utf-8"))
    return tuple(m["fichero"] for m in ficha["miniaturas"]) + (ficha["audio"]["nyx"]["fichero"],)


def faltan_ficheros(b: Banco):
    b.ok()
    assert "Sin subir porque no están" in b.salida and "miniatura-1.png" in b.salida and "nyx.ogg" in b.salida
    assert not b.roblox.quejas and b.roblox.versiones and len(b.roblox.recursos) == 3
    assert b.roblox.lugar["icon"] and not b.roblox.lugar["previews"]


faltan_ficheros.sin = sin_miniaturas()
CASOS.append(faltan_ficheros)


def cortes(cuando: str, n: int, peticion: tuple[str, str]):
    """Se corta la luz en la petición n, antes o después de que Roblox la atienda."""
    # sólo si se pierde la respuesta a la subida del lugar puede quedar una versión de más
    subida = peticion == ("PATCH", f"/assets/v1/assets/{LUGAR}") and cuando == "después"

    def prueba(b: Banco):
        b.roblox.corte = (n, cuando)
        codigo = b.publica()
        assert codigo == -9, f"no llegó a cortarse (petición {n}): {codigo}\n{b.salida}"
        json.loads((b.carpeta / "publicacion.json").read_text("utf-8"))  # nunca queda a medias
        b.roblox.corte = None
        if b.publica() != 0:
            assert "no lo repito" in b.salida, b.salida
            b.recupera()
            b.ok()
        b.completo()
        subidas = [v["datos"] for v in b.roblox.versiones]
        assert len(subidas) - len(set(subidas)) == (1 if subida else 0), "el mismo lugar subido dos veces"

    prueba.__name__ = f"corte {cuando} de la petición {n}"
    return prueba


def ejecuta(funcion) -> tuple[str, str]:
    banco = Banco(getattr(funcion, "sin", ()))
    try:
        funcion(banco)
        return funcion.__name__, ""
    except Exception as e:
        return funcion.__name__, f"{type(e).__name__}: {e}"
    finally:
        banco.cierra()


def main() -> int:
    inicio = time.monotonic()
    filtro = sys.argv[1] if len(sys.argv) > 1 else ""
    # hay un corte en cada petición de un recorrido entero; una lectura no cambia nada, así que de
    # varias seguidas basta con cortar antes de la primera
    banco = Banco()
    try:
        banco.ok()
        recorrido = list(banco.roblox.peticiones)
    finally:
        banco.cierra()
    total = len(recorrido)
    casos = CASOS + [
        cortes(cuando, n, peticion)
        for n, peticion in enumerate(recorrido, 1)
        for cuando in (("antes", "después") if peticion[0] != "GET" else ("antes",) if n == 1 or recorrido[n - 2][0] != "GET" else ())
    ]
    casos = [c for c in casos if filtro in c.__name__]
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(12, 2 * (os.cpu_count() or 2))) as hilos:
        resultados = list(hilos.map(ejecuta, casos))
    mal = [(nombre, error) for nombre, error in resultados if error]
    for nombre, error in mal[:8]:
        print(f"✗ {nombre}\n{error[:2500]}\n")
    print(
        f"publicar_prueba: {len(casos) - len(mal)}/{len(casos)} casos bien ({total} peticiones por recorrido, "
        f"{time.monotonic() - inicio:.1f} s)"
    )
    return 1 if mal or not casos else 0


if __name__ == "__main__":
    sys.exit(main())
