#!/usr/bin/env bash
# Errores de tipos con los dos analizadores de Luau (clásico y nuevo) + lint, resumidos.
#   herramientas/errores.sh <proyecto> [filtro]
# Con filtro (expresión regular sobre la ruta) sólo formatea y enseña esos ficheros: así
# varias personas pueden trabajar a la vez en el mismo proyecto sin pisarse.
cd "$(dirname "$0")/.."
python3 herramientas/sync-kit.py >/dev/null
stylua --config-path "$1/stylua.toml" kit/shared kit/server/*.luau kit/client >/dev/null; python3 herramientas/sync-kit.py >/dev/null
filtro="${2:-.}"
if [ -n "${2:-}" ]; then
  mios="$(find "$1/src" -name '*.luau' | grep -v /Kit/ | grep -E "$2")"
  [ -n "$mios" ] && { stylua --config-path "$1/stylua.toml" $mios; stylua --config-path "$1/stylua.toml" $mios; }
fi
for solver in false true; do
  echo "== solver nuevo: $solver"
  LIMITE=200000 SOLVER=$solver herramientas/comprobar.sh "$1" $([ $solver = false ] && [ -z "${2:-}" ] && echo --arregla) 2>&1 \
    | grep -vE '^\[|^$' | sed -E "s#$PWD/$1/src/##; s#\[game[^]]*\]##" | grep -E "$filtro|^✓|^✗" | cut -c1-"${ANCHO:-260}" | head -"${LINEAS:-24}"
done
