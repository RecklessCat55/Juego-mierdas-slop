#!/usr/bin/env python3
"""Checks estáticos del wrapper Steam/Electron; no arrancan Steam ni Electron."""
import json
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
STEAM = ROOT / "steam"

def check(condition, message):
    if not condition:
        print(f"FALLO: {message}")
        sys.exit(1)
    print(f"  ok  {message}")


def main():
    manifest_path = STEAM / "package.json"
    check(manifest_path.is_file(), "existe el manifiesto Electron")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    main_path = manifest.get("main", "")
    check(bool(main_path) and (STEAM / main_path).is_file(), "el punto de entrada del manifiesto existe")

    packaged = manifest.get("build", {}).get("files", [])
    check(all(item in packaged for item in (main_path, "preload.js", "app/**")), "el paquete incluye main, preload y app")
    preload_path = STEAM / "preload.js"
    html_path = STEAM / "app" / "index.html"
    check(preload_path.is_file() and html_path.is_file(), "existen preload y HTML de Steam")

    source = (STEAM / main_path).read_text(encoding="utf-8")
    preload = preload_path.read_text(encoding="utf-8")
    check("contextIsolation: true" in source and "nodeIntegration: false" in source, "aislamiento de contexto y Node renderer desactivado")
    check("will-navigate" in source and "preventDefault()" in source and "setWindowOpenHandler" in source, "navegación y ventanas externas bloqueadas")
    check("contextBridge.exposeInMainWorld('PLATFORM'" in preload, "preload expone sólo el puente PLATFORM previsto")

    node = shutil.which("node")
    check(node is not None, "Node.js disponible para comprobar sintaxis")
    for path in (STEAM / main_path, preload_path):
        result = subprocess.run([node, "--check", str(path)], text=True, capture_output=True)
        check(result.returncode == 0, f"{path.relative_to(ROOT)} sintácticamente válido")
        if result.returncode:
            sys.stderr.write(result.stderr)
            return 1
    print("\nWRAPPER STEAM: CHECKS ESTÁTICOS OK (runtime no ejecutado)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
