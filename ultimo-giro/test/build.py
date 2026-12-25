#!/usr/bin/env python3
"""Smoke test del HTML autocontenido: python3 test/build.py (después de build.py)."""
import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
DIST = ROOT / "dist" / "UltimoGiro.html"
STEAM = ROOT / "steam" / "app" / "index.html"

def check(condition, message):
    if not condition:
        print(f"FALLO: {message}")
        sys.exit(1)
    print(f"  ok  {message}")


def main():
    check(DIST.is_file(), "existe el HTML compilado")
    check(STEAM.is_file(), "existe el HTML empaquetado para Steam")
    html = DIST.read_text(encoding="utf-8")
    check(DIST.read_bytes() == STEAM.read_bytes(), "la copia de Steam coincide byte a byte")

    holes = ("/*__CSS__*/", "/*__CORE__*/", "/*__NYX__*/", "/*__UI__*/")
    check(not any(hole in html for hole in holes), "no quedan marcadores de la plantilla")
    viewport = re.search(r'<meta\s+name=[\"\']viewport[\"\']\s+content=[\"\']([^\"\']+)', html, re.I)
    check(viewport is not None and not re.search(r'user-scalable\s*=\s*no|maximum-scale\s*=\s*1(?:\D|$)', viewport.group(1), re.I), "el viewport no bloquea el zoom del usuario")
    check(re.search(r'<div\b[^>]*id=[\"\']phaseAnnounce[\"\'][^>]*aria-live=[\"\']assertive[\"\'][^>]*aria-atomic=[\"\']true[\"\']', html, re.I) is not None, "el cambio de fase tiene un anuncio accesible sin anunciar otros banners")
    remote = re.search(r"(?:src|href)\s*=\s*['\"]https?://|@import\s+url\(\s*https?://", html, re.I)
    check(remote is None, "no hay recursos remotos")

    scripts = re.findall(r"<script\b[^>]*>(.*?)</script\s*>", html, re.I | re.S)
    check(len(scripts) >= 3, f"se encontraron {len(scripts)} scripts inline del juego")
    node = shutil.which("node")
    check(node is not None, "Node.js disponible para validar JavaScript compilado")
    for index, script in enumerate(scripts, 1):
        result = subprocess.run([node, "--check"], input=script, text=True, capture_output=True)
        check(result.returncode == 0, f"script inline {index}/{len(scripts)} sintácticamente válido")
        if result.returncode:
            sys.stderr.write(result.stderr)
            return 1
    print("\nHTML COMPILADO OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
