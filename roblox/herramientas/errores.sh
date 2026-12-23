#!/usr/bin/env bash
# Errores de tipos con los dos analizadores de Luau (clásico y nuevo) + lint, resumidos.
cd "$(dirname "$0")/.."
python3 herramientas/sync-kit.py >/dev/null
stylua --config-path "$1/stylua.toml" kit/shared kit/server/*.luau kit/client >/dev/null; python3 herramientas/sync-kit.py >/dev/null
for solver in false true; do
  echo "== solver nuevo: $solver"
  LIMITE=60000 SOLVER=$solver herramientas/comprobar.sh "$1" $([ $solver = false ] && echo --arregla) 2>&1 \
    | grep -vE '^\[|^$' | sed -E "s#$PWD/$1/src/##; s#\[game[^]]*\]##" | cut -c1-"${ANCHO:-260}" | head -"${LINEAS:-24}"
done
