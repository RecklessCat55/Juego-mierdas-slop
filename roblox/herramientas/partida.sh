#!/usr/bin/env bash
# La prueba de diversión (docs/PRUEBA.md).
#   herramientas/partida.sh <proyecto> <persona|todas> [minutos | a-b,c-d | -] [desde]
# Sin minutos, los tramos propios de cada persona. Sale en $SALIDA: <persona>.json, <persona>.jpg
# y la tabla de medidas. Las fotos necesitan $MUNDO_NPM (node_modules con three y @fontsource).
set -euo pipefail
cd "$(dirname "$0")/.."
proyecto="$1" persona="$2" minutos="${3:--}" desde="${4:-0}"
export SALIDA="${SALIDA:-${TMPDIR:-/tmp}/partida}"
mkdir -p "$SALIDA"
python3 herramientas/sync-kit.py >/dev/null
gente="$persona"
[ "$persona" = todas ] && gente="nueva metida fondo vuelve"
pids=()
for q in $gente; do
  lune run herramientas/partida.luau "$proyecto" "$q" "$minutos" "$desde" "$SALIDA" &
  pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done
for q in $gente; do python3 herramientas/partida.py fotos "$SALIDA" "$q"; done
python3 herramientas/partida.py tabla "$SALIDA" $gente
