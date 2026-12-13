# The Loopler · Dirección de arte v8
### Pixel retro + CRT + psicodelia sutil

Este documento fija la dirección de arte que ya está **implementada y jugable** en
`TheLoopler.html` (v8). Cada punto del *prompt* original tiene su traducción técnica y su
sitio en el CSS/JS, no es sólo una lámina de estilo.

---

## 1. La idea en una frase

> Un arcade de casino de los 90 que alguien ha dejado encendido: fieltro verde, neón,
> píxel gordo, tubo de rayos catódicos con scanlines y —de vez en cuando— el color se
> va un poco de las manos.

La regla que gobierna todo: **el CRT no es un filtro que se activa, es el mundo donde
ocurre el juego**. Las scanlines están también en los menús, en la tienda y en la pausa;
el juego nunca «se limpia» al abrir un panel.

---

## 2. Paleta retro coherente (16 colores)

| Rol | Hex | Uso |
|---|---|---|
| Fieltro base | `#11322b` | mesa de casino, esquina superior izquierda |
| Fieltro profundo | `#0b1f24` | centro de la mesa |
| Noche violeta | `#120f26` | esquina inferior derecha (cierra el degradado) |
| Asfalto | `#1d2a44` | pista |
| Asfalto borde | `#243352` | filo de la pista |
| Negro puro | `#05080f` | contorno/sombra dura de la pista y de todo objeto |
| Oro | `#ffc857` | puntuación, dinero, CTA principal |
| Rosa neón | `#f2559b` | multiplicadores, puertas raras |
| Cian | `#43d9e0` | información, velocidad, enlaces |
| Rojo | `#ff5a4d` | peligro, jefes, desgaste |
| Verde señal | `#5ef2a0` | combustible y estados positivos |
| Hueso | `#f4f1e8` | texto principal |
| Azul HUD | `#0c1727` | paneles |
| Azul panel | `#101f33` | pie de tienda, plaquetas |
| Violeta psicodelia | `rgba(120,90,255,.42)` | remolino de fondo |
| Ámbar psicodelia | `rgba(255,220,90,.34)` | remolino de fondo |

**Regla de contraste:** ningún objeto del juego se apoya en el fondo sin un contorno
negro de 2–3 px y una sombra dura desplazada 4–5 px hacia abajo (`0 5px 0 #000`), que es
lo que da el aire de cartón recortado de Balatro.

---

## 3. Píxel gordo sin reescribir el motor

El circuito no se ha repintado a mano: se **dibuja a menos resolución y se escala**.

- Ajuste → **Píxeles**: `Nítido` / `Retro ×2` / `Retro ×3` (por defecto ×2).
- Mecánica: `fitCanvas()` calcula `dpr = min(devicePixelRatio, 2) / factor`, así que el
  búfer del canvas pasa a medir la mitad (o un tercio) y el navegador lo estira con
  `image-rendering: pixelated`. El pixelado es real, no un CSS filter: cada píxel del
  búfer es un bloque.
- Para que el texto del canvas no se vuelva ilegible, las tipografías internas se
  multiplican por `1 + (factor-1)·0.55` y pasan a `ui-monospace` (look de terminal).
- Las partículas redondas se sustituyen por **cuadrados alineados a la rejilla** con
  **estela de motion-blur** (2–3 fantasmas según la velocidad): más retro y más barato.

## 4. Capas del CRT (todas en CSS, cero shaders)

Un único overlay `#crtfx` con cinco capas `pointer-events:none`, `z-index:55` (por encima
del juego y de los paneles, por debajo de toasts y tooltips):

1. **`.crt-psy` — psicodelia sutil.** `conic-gradient` de 6 paradas, `blur(70px)`,
   `mix-blend-mode:screen`, opacidad 13 %, girando en 64 s y con deriva de tono. Se
   enmascara en radial para que el centro quede limpio y el color sólo «respire» en los
   bordes. No distorsiona la lectura.
2. **`.crt-rgb` — aberración cromática.** Franjas roja (izquierda) y cian (derecha) en
   `screen`, más un verde tenue arriba: simula la lente del tubo sin mover el texto.
3. **`.crt-scan` — scanlines.** `repeating-linear-gradient` de 2 px, negro al 16 %
   (30 % en modo fuerte). Alineadas a 1 px para no generar muaré.
4. **`.crt-sweep` — banda de refresco.** Franja luminosa que recorre la pantalla cada
   9,5 s.
5. **`.crt-vig` — curvatura + viñeta.** `radial-gradient` transparente hasta el 56 % y
   negro al 62 % en el borde, más `box-shadow: inset` de 90 px: lectura de tubo convexo
   sin deformar el centro.

Ajuste → **Filtro CRT**: `Sin` / `Suave` (72 % de opacidad) / `Fuerte`. Con
`prefers-reduced-motion` se congelan el remolino y la banda.

**Pulso psicodélico:** al encadenar **3 o más combinaciones** (o al cerrar una súper
vuelta) el remolino salta 0,9 s a opacidad 42 % con `hue-rotate(70deg)` y saturación 2,1,
y vuelve. Es el «subidón» visual de Balatro, pero en su versión mínima: no marea, no
parpadea en blanco.

## 5. Feedback «juicy» con sabor a fósforo

- Contadores: `.punch` ahora añade **separación de canales** en el pico de la animación
  (`-2px` rojo / `+2px` cian) y un glow de fósforo; los números del HUD llevan
  `text-shadow` en dos capas (nítido 2 px + halo 9 px).
- Bisel de píxel en plaquetas, cartas, reliquias y botones: dos luces arriba, dos
  sombras abajo, y una sombra dura de 4 px que «levanta» la pieza.
- El botón primario tiene su propio bisel dorado con sombra `0 5px 0 #7a4a06`.
- Estela de partículas y `flicker` de brillo del tubo cada 6,5 s (variación < 4 %, sin
  flashes).

## 6. Vertical / móvil

- El lienzo se rota 90° cuando la pantalla es vertical (`computeView`), así que el
  circuito se ve «de pie» sin girar el teléfono.
- En ≤720 px el pie de la tienda pasa a **sangrado completo** y a rejilla de 2 columnas:
  los botones secundarios en pareja y el CTA a lo ancho, siempre alcanzable con el pulgar.
- Probado a 390×844 (sin scroll horizontal, 0 errores) y a 1280×800 / 1440×900 escritorio.

## 7. Qué NO se hace (para no romper la lectura)

- Nada de curvatura real por mapeo de píxeles: en un circuito que se lee de un vistazo,
  deformar la geometría cuesta partidas.
- Nada de *bloom* a pantalla completa ni flashes blancos.
- Nada de fuentes externas: todo el look se sostiene con monospace del sistema, bordes
  duros y color. El archivo sigue siendo autocontenido y funciona sin internet.

---

## 8. Dónde está cada cosa

| Pieza | Archivo |
|---|---|
| Overlay `#crtfx` (5 capas) | `loopler-html/src/template.html` |
| Reglas CRT, pulso, bisel, pie móvil | `loopler-html/src/style.css` (bloques `v8`, `v8b`, `v8c`) |
| `pixelScale()`, `fitCanvas()`, `pxText()`, `applyCrt()`, `psyPulse()` | `loopler-html/src/ui.js` |
| Fieltro verde + neón + grano | `loopler-html/src/ui.js` → `buildBg()` |
| Capturas | `loopler-html/test/v8-track.png`, `v8-track-x3.png`, `v8-mobile.png`, `px-run-hard.png` |
