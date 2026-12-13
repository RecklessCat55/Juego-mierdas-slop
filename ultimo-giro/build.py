#!/usr/bin/env python3
"""Construye UN archivo HTML autocontenido a partir de src/ y lo copia a la app de Steam."""
import pathlib
import re
import shutil
import sys

root = pathlib.Path(__file__).parent
src = root / "src"
tpl = (src / "template.html").read_text(encoding="utf-8")
parts = {
    "/*__CSS__*/": (src / "style.css").read_text(encoding="utf-8"),
    "/*__CORE__*/": (src / "core.js").read_text(encoding="utf-8"),
    "/*__NYX__*/": (src / "nyx.js").read_text(encoding="utf-8"),
    "/*__UI__*/": (src / "nyxlines.js").read_text(encoding="utf-8") + "\n" + (src / "ui.js").read_text(encoding="utf-8"),
}
for hole in parts:
    if tpl.count(hole) != 1:
        sys.exit(f"ERROR: la plantilla debe tener exactamente un hueco {hole}")
out = tpl
for hole, body in parts.items():
    out = out.replace(hole, body)
# Regla del proyecto: nada remoto. Si aparece una URL de red cargada como recurso, se para el build.
if re.search(r'(src|href)\s*=\s*["\']https?://', out) or "@import url(http" in out:
    sys.exit("ERROR: el build no puede cargar recursos remotos")

dist = root / "dist"
dist.mkdir(exist_ok=True)
dest = dist / "UltimoGiro.html"
dest.write_text(out, encoding="utf-8", newline="\n")
app = root / "steam" / "app"
if app.parent.exists():
    app.mkdir(exist_ok=True)
    shutil.copyfile(dest, app / "index.html")
print(f"OK -> {dest}  ({len(out.encode('utf-8')) / 1024:.1f} KB)")
