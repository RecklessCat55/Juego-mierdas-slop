#!/usr/bin/env python3
"""Tira de 12 viñetas y tabla de medidas de partida.sh.
  partida.py fotos <salida> <persona>    |    partida.py tabla <salida> <persona>…"""
import json, os, shutil, subprocess, sys
from PIL import Image, ImageDraw, ImageFont

AQUI = os.path.dirname(os.path.abspath(__file__))


def carga(salida, quien):
    with open(f"{salida}/{quien}.json") as f:
        return json.load(f)


def reloj(t):
    return f"{int(t) // 60}:{int(t) % 60:02d}"


def fotos(salida, quien):
    datos = carga(salida, quien)
    marcos = datos["marcos"]
    args = ["node", f"{AQUI}/foto.js"]
    for m in marcos:
        args += [m["archivo"], m["archivo"][:-5] + ".png"]
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    ancho, pie, cols = 466, 34, 3
    imgs = [Image.open(m["archivo"][:-5] + ".png").convert("RGB") for m in marcos]
    alto = round(ancho * imgs[0].height / imgs[0].width)
    filas = (len(imgs) + cols - 1) // cols
    tira = Image.new("RGB", (ancho * cols, filas * (alto + pie)), (18, 18, 24))
    dib = ImageDraw.Draw(tira)
    try:
        letra = ImageFont.truetype("DejaVuSans.ttf", 12)
    except OSError:
        letra = ImageFont.load_default()
    for i, (m, img) in enumerate(zip(marcos, imgs)):
        x, y = (i % cols) * ancho, (i // cols) * (alto + pie)
        tira.paste(img.resize((ancho - 4, alto), Image.LANCZOS), (x + 2, y))
        dib.text((x + 6, y + alto + 2), f"{reloj(m['t'])}  {m['pie']}", font=letra, fill=(255, 255, 255))
        dib.text((x + 6, y + alto + 17), m["linea"], font=letra, fill=(170, 170, 190))
    tira.save(f"{salida}/{quien}.jpg", quality=85)
    shutil.rmtree(f"{salida}/{quien}_marcos")
    print(f"{salida}/{quien}.jpg")


def tabla(salida, gente):
    todos = {q: carga(salida, q) for q in gente}
    auto = todos.get("fondo")
    if auto is None and os.path.exists(f"{salida}/fondo.json"):
        auto = carga(salida, "fondo")
    columnas = []
    for q, d in todos.items():
        for m in d["medidas"]:
            a, b = m["de"], m["a"]
            nombre = f"{q} {a:g}-{b:g}"
            filas = dict(m["filas"])
            valor = "no medible (falta la partida de fondo a esa hora)"
            if q == "fondo":
                valor = "es la referencia"
            elif q == "vuelve":
                valor = "no medible (no hay automático con ese estado)"
            elif auto:
                pm = auto["porMinuto"]
                ult = str(int(b) - 1)
                if ult in pm:
                    base = pm[ult] - pm.get(str(int(a) - 1), 0)
                    base /= b - a
                    if base > 0:
                        valor = f"x{m['dineroMin'] / base:.2f}"
            filas["$/min jugando vs automático"] = valor
            columnas.append((nombre, filas))
    claves = list(dict.fromkeys(k for _, f in columnas for k in f))
    print("| medida | " + " | ".join(n for n, _ in columnas) + " |")
    print("|---" * (len(columnas) + 1) + "|")
    for k in claves:
        print(f"| {k} | " + " | ".join(str(f.get(k, "-")) for _, f in columnas) + " |")
    for q, d in todos.items():
        for p in (d["problemas"] or [])[:3]:
            print(f"ERROR {q}: {p}")


if sys.argv[1] == "fotos":
    fotos(sys.argv[2], sys.argv[3])
else:
    tabla(sys.argv[2], sys.argv[3:])
