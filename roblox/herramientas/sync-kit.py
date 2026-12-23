#!/usr/bin/env python3
"""Copia roblox/kit (fuente única) dentro de cada proyecto, en src/*/Kit.

Cada juego queda autocontenido: se puede abrir, compilar o mover a otro repositorio
sin el resto. Con --check no copia: falla si alguna copia se ha quedado atrás.
"""
import filecmp
import pathlib
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
KIT = ROOT / "kit"
PROJECTS = ["spin-tops-for-animals", "toy-car-loop"]
SIDES = ["shared", "server", "client"]


def same(a: pathlib.Path, b: pathlib.Path) -> bool:
    if not b.is_dir():
        return False
    left = {p.relative_to(a) for p in a.rglob("*") if p.is_file()}
    right = {p.relative_to(b) for p in b.rglob("*") if p.is_file()}
    return left == right and all(filecmp.cmp(a / p, b / p, shallow=False) for p in left)


def main() -> int:
    check = "--check" in sys.argv
    stale = 0
    for project in PROJECTS:
        if not (ROOT / project / "default.project.json").exists():
            continue
        # ficheros sueltos (pruebas, tipos): van a la raíz del proyecto, junto a los suyos
        for source in sorted((KIT / "root").rglob("*")):
            target = ROOT / project / source.relative_to(KIT / "root")
            if source.is_dir() or (target.exists() and filecmp.cmp(source, target, shallow=False)):
                continue
            stale += 1
            if check:
                print(f"DESACTUALIZADO  {target.relative_to(ROOT)}")
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
            print(f"copiado  {target.relative_to(ROOT)}")
        for side in SIDES:
            source, target = KIT / side, ROOT / project / "src" / side / "Kit"
            if same(source, target):
                continue
            stale += 1
            if check:
                print(f"DESACTUALIZADO  {target.relative_to(ROOT)}")
                continue
            shutil.rmtree(target, ignore_errors=True)
            shutil.copytree(source, target)
            print(f"copiado  {target.relative_to(ROOT)}")
    if not stale:
        print("kit al día en todos los proyectos")
    return 1 if check and stale else 0


if __name__ == "__main__":
    sys.exit(main())
