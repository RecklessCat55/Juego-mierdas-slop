# Galería de capturas

Imágenes del juego generadas con Chromium headless (`loopler-html/test/shot32.js` para la v32), **comprimidas** para que el repositorio no engorde. Cada una está reducida a 1200-1400 px de ancho y paleta de 128-256 colores: sirven para documentar, no como material gráfico.

Todo lo demás (155 capturas intermedias de las versiones v2-v31, 45 MB) **se retiró del repositorio**: se reproduce en segundos con los scripts de `test/`. Ver la nota en [`../TECNICO.md`](../TECNICO.md).

---

## Versión actual · v32 (5 de noviembre de 2026)

| Archivo | Qué enseña |
|---|---|
| [`v32-menu.png`](v32-menu.png) | Menú en 3 pestañas (Jugar · Modos · Progreso), sin scroll interno |
| [`v32-semilla.png`](v32-semilla.png) | Panel ⚄ Semilla: run reproducible sin servidores |
| [`v32-progreso.png`](v32-progreso.png) | Progreso: historial de 20 runs, logros y desbloqueos |
| [`v32-rush-blind.png`](v32-rush-blind.png) | Modo ◷ Vuelta rápida: meta del circuito y reloj de 90 s antes de arrancar |
| [`v32-rush.png`](v32-rush.png) | Modo ◷ Vuelta rápida en marcha (85 s en el reloj, clima granizo) |
| [`v32-season-blind.png`](v32-season-blind.png) | Modo ⇉ Temporada: pantalla de ciega de circuito |
| [`v32-season-run.png`](v32-season-run.png) | Modo ⇉ Temporada en marcha |
| [`v32-duel-blind.png`](v32-duel-blind.png) | Modo ⚔ Duelo: Nyx a la vista antes de arrancar |
| [`v32-duel-run.png`](v32-duel-run.png) | Modo ⚔ Duelo en carrera, con el marcador de Nyx |
| [`v32-lab.png`](v32-lab.png) | Laboratorio ⊞: los 8 puzles con récord e intentos |
| [`v32-lab-blind.png`](v32-lab-blind.png) | Un puzle a punto de empezar (build fija, sin tienda) |
| [`v32-lab-run.png`](v32-lab-run.png) | Un puzle en marcha con la meta a la vista |

## Hitos de versiones anteriores

| Archivo | Qué enseña |
|---|---|
| [`hito-v9-nyx.png`](hito-v9-nyx.png) | v9 · primer retrato vectorial de Nyx |
| [`hito-px-track.png`](hito-px-track.png) | Pista en píxel con el coche vectorial (la mezcla que se aprobó) |
| [`hito-v10-watcher.png`](hito-v10-watcher.png) | v10 · el vigía: Nyx mirando desde el menú |
| [`hito-v12-puertas.png`](hito-v12-puertas.png) | v12 · panel de puertas y combinaciones |
| [`hito-v13-emociones.png`](hito-v13-emociones.png) | v13 · las nueve caras de Nyx |
| [`hito-v22-tienda-llena.png`](hito-v22-tienda-llena.png) | v22 · la tienda con el oro apretado |
| [`hito-v26-clima-inmersion.png`](hito-v26-clima-inmersion.png) | v26 · clima inmersivo en pista |
| [`hito-v28-espectro.png`](hito-v28-espectro.png) | v28 · el coche fantasma dejando su estela |
| [`hito-v29-diario-ciega.png`](hito-v29-diario-ciega.png) | v29 · desafío diario por semilla |
| [`hito-v30-nyx-tienda.png`](hito-v30-nyx-tienda.png) | v30 · Nyx adaptativa señalando tu muleta |

## Cómo regenerarlas

```bash
sh loopler-html/test/_deps.sh
export PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers
node loopler-html/test/shot32.js          # escribe las 12 capturas de la v32 en loopler-html/test/
```

Para comprimir una captura nueva antes de guardarla en esta carpeta:

```bash
python3 - <<'PY'
from PIL import Image
im = Image.open('loopler-html/test/v33-menu.png').convert('RGB')
w, h = im.size
if w > 1400: im = im.resize((1400, round(h * 1400 / w)), Image.LANCZOS)
im.quantize(colors=256, method=Image.MEDIANCUT, dither=Image.FLOYDSTEINBERG).save('docs/capturas/v33-menu.png', optimize=True)
PY
```
