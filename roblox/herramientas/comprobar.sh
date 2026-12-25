#!/usr/bin/env bash
# Comprobación estática de un proyecto: tipos estrictos, lint y formato (en paralelo).
#   herramientas/comprobar.sh spin-tops-for-animals [--arregla]
set -u
cd "$(dirname "$0")/../$1" || exit 2
types="${RBX_TYPES:-/opt/rbxtools/types2.d.luau}"
map="$(mktemp --suffix=.json)"; out="$(mktemp -d)"
# (roblox.yml está en .gitignore: se genera una vez y se queda)
[ -f roblox.yml ] || { python3 ../herramientas/selene-std.py "$out/std.yml" && mv "$out/std.yml" roblox.yml; }
# las pruebas (*.spec.luau) no van en el juego compilado, pero sí se analizan
todo=".todo.$$.project.json"; grep -v globIgnorePaths default.project.json > "$todo"
trap 'rm -rf "$map" "$out" "$todo"' EXIT
# dos pasadas: la primera puede dejar líneas que la segunda todavía junta
[ "${2:-}" = "--arregla" ] && { stylua src; stylua src; }
rojo sourcemap "$todo" -o "$map" >/dev/null || exit 1
(luau-lsp analyze --definitions=@roblox="$types" --definitions=@testez=testez.d.luau --sourcemap="$map" --ignore="**/Vendor/**" \
  --flag:LuauSolverV2=${SOLVER:-false} src >"$out/tipos" 2>&1; echo $? >"$out/tipos.c") &
(selene src >"$out/lint" 2>&1; echo $? >"$out/lint.c") &
(stylua --check src >"$out/formato" 2>&1; echo $? >"$out/formato.c") &
wait
bad=0
for part in tipos lint formato; do
  code="$(cat "$out/$part.c")"
  if [ "$code" != 0 ]; then bad=1; echo "✗ $part"; head -c "${LIMITE:-6000}" "$out/$part"; echo; else echo "✓ $part"; fi
done
exit $bad
