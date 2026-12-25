#!/usr/bin/env bash
# Todo lo que hay que pasar antes de publicar un proyecto, en paralelo:
#   herramientas/todo.sh spin-tops-for-animals
# tipos + lint + formato · pruebas unitarias · partidas simuladas · compilar y revisar el .rbxl
set -u
cd "$(dirname "$0")/.."
p="$1"; out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
python3 herramientas/sync-kit.py --check >"$out/kit" 2>&1 || { cat "$out/kit"; exit 1; }
N="${PARTES:-3}"
corre() { local n="$1"; shift; ("$@" >"$out/$n" 2>&1; echo $? >"$out/$n.c") & }
corre 1-estatico herramientas/comprobar.sh "$p"
corre 2-unitarias bash -c "cd '$p' && lune run tests/specs"
for i in $(seq 1 "$N"); do corre "3-partidas-$i" lune run herramientas/jugar.luau "$p" "$i/$N"; done
corre 4-paquete bash -c "rojo build '$p/default.project.json' -o '$p/build/$p.rbxl' >/dev/null && lune run herramientas/paquete.luau '$p' '$p/build/$p.rbxl'"
wait
mal=0
for f in "$out"/[1-9]*; do
  case "$f" in *.c) continue;; esac
  [ "$(cat "$f.c")" = 0 ] || mal=1
  if [ "${BREVE:-1}" = 1 ] && [ "$(cat "$f.c")" = 0 ]; then tail -1 "$f"; else cat "$f"; fi
done
exit $mal
