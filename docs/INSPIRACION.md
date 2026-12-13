# THE LOOPLER · HTML — en qué se basa y en qué se ha inspirado

> Documento de honestidad intelectual: qué hay de ingeniería inversa, qué hay de homenaje, qué se ha copiado tal cual (nada, salvo ideas), qué se ha reinventado y qué se ha descartado a propósito.
> Acompaña a [`TECNICO.md`](TECNICO.md) (los 38 capítulos técnicos) y a [`desarrollo/IDEAS-20.md`](desarrollo/IDEAS-20.md) (el catálogo de ideas y modos, ya ejecutado). Documentación de uso: [`MANUAL.md`](MANUAL.md).

---

## 1 · Qué es este proyecto

`TheLoopler.html` es un **fan game jugable en un solo archivo HTML** que reproduce y amplía las mecánicas de **«The Loopler»** (Mheep, Steam appid **4150860**), un roguelite de *slot-cars* en el que tú no conduces: construyes la pista.

No se ha hecho *reverse engineering* binario ni se ha reutilizado un solo byte del juego original. Lo que se ha hecho es **ingeniería inversa de reglas** —leer cómo funciona, deducir la economía, reimplementar el bucle— y después **diseño propio** encima. No hay assets, sonidos, textos ni código del original: todo el arte se dibuja en canvas, la música es procedural y los textos están escritos desde cero.

Motor: JavaScript puro sobre `<canvas>`, sin dependencias, sin red, sin *build* en tiempo de ejecución. `build.py` concatena `core.js` + `ui.js` + `style.css` dentro de `template.html`.

---

## 2 · El original: «The Loopler»

Lo que se pudo establecer leyendo la ficha y la documentación pública:

| Pieza del original | Cómo se tradujo aquí |
|---|---|
| Pista de slot-car con ranuras donde colocar «puertas» | `TRACKS` con `slotList`, 15 circuitos, y `GATE_DEFS` con 36 puertas |
| Cada puerta dispara al pasar el coche, en el orden de la pista | `fireSlot()` + `advance()`; el **orden importa** (es la mecánica nuclear) |
| Combinaciones al encadenar ciertas puertas | `COMBOS` (18), `evalCombos()`, pestaña «Combos» del panel |
| Run por «antes» con ciegas (pequeña / grande / jefe) | `BLINDS`, `BLIND_BY_ID`, `BOSSES`, `CFG.anteMax = 8` |
| Economía de oro entre ciegas y tienda de cartas/mejoras | `CFG.clearGold`, `makeOffers()`, tienda en overlay |
| Combustible y desgaste como límites de la ciega | `run.fuel` / `run.wear`, `CFG.wearMax`, barras del HUD |

**Dónde se consultó:** ficha de Steam (appid 4150860), `the-loopler.wiki`, `thelooplergame.wiki/guides/mechanics/`, `pixelforgenetwork.com` y `game-atlas.de`, además de una captura del juego. La wiki fue la fuente que fijó el vocabulario (puertas, ranuras, combinaciones, ante) y el orden de disparo; el resto de la economía se reconstruyó jugando y midiendo con el bot de `test/balance.js`.

**Lo que NO se copió del original:** nombres de puertas/cartas/jefes, textos, cifras exactas de meta, arte, música, ni estructura interna del código. Las 15 pistas, los 20 climas, los 3 kits, Nyx y los modos de v32 **no existen en el original**.

---

## 3 · Referentes mecánicos

El juego vive en el cruce de tres familias. Esto es lo que se tomó de cada una.

### 3.1 · Roguelite de *build* (la estructura)

| Referente | Qué se tomó | Cómo se ve aquí |
|---|---|---|
| **Balatro** | El esqueleto: «antes» → ciegas → tienda → subida de escala; cartas como modificadores pasivos; **intereses** por oro guardado; **mano sobrante que paga** (eficiencia recompensada); jefes que cambian una regla | `CFG.anteMax = 8`, `BLINDS` con multiplicador 0,8/1,0/1,4, `run.interest`, `CFG.leftFuel` (oro por litro sobrante), 14 jefes con regla propia |
| **Slay the Spire** (y su linaje) | Mapa de decisiones cortas, reliquias permanentes de run, sinergia obligatoria entre piezas | `CHARMS` (15 reliquias), `comboHelp` por coche, arquetipos forzados (v32, modo *A la fuerza*) |
| **Loop Hero / roguelites de «una vuelta más»** | La derrota que no duele: metaprogresión aunque pierdas, y un «casi» que invita a repetir | `legacy`, `UNLOCKS` (16 objetos) + `CONTENT_UNLOCKS` (6), logros (15), `meta.bestStage`, récord de Bucle |

### 3.2 · Máquinas de puntuación (el momento a momento)

| Referente | Qué se tomó | Cómo se ve aquí |
|---|---|---|
| **Balatro** (otra vez, y a propósito) | El *chunky* de cifras: multiplicadores que se multiplican entre sí, «x» grandes que se festejan | `run.lapFlat × lapMult × comboMult × superMult × clima × bucle`; `fmt()` con k/M/MM |
| **Luck be a Landlord**, **CloverPit**, **Ultrapool** | Encadenar símbolos en una pista/slot y que la cadena premie; jackpot intermitente | `COMBOS`, `run.superLap` (probabilidad ~1,5 % por vuelta, ×3), `potMult` (Prisma/Rebote) |
| **Megabonk** y el linaje de *arcade roguelike* | Ritmo alto, feedback inmediato, poca ceremonia entre acción y decisión | velocidad ×1/×2/×4, ciega de 20-30 s, tienda de una pantalla |

### 3.3 · Carreras de slot (la fantasía)

| Referente | Qué se tomó |
|---|---|
| **Scalextric / slot-car físico** | La idea de que el coche corre solo y tú sólo tocas la pista; el desgaste como excusa para cambiar piezas |
| **Micro Machines / Super Sprint** | Curvas cerradas, atajos visuales, lectura de trazada a vista de pájaro |
| **Juegos de gestión de taller** | El «taller» como puerta/recurso (`taller`, `boxesPrice`) y la tensión entre reparar y potenciar |

---

## 4 · Referentes audiovisuales

### 4.1 · Arte y tipografía

La guía visual salió de estudiar cómo se lee **Balatro** de un vistazo (analizado en `blakecrosley.com/guides/design/balatro` y en las fichas de tienda de Balatro, Ultrapool y CloverPit): **cartas gruesas, contorno negro de 2 px, sombra dura sin difuminar, tipografía chunky, acentos saturados sobre fondo oscuro**. De ahí vienen las reglas que están en `style.css`:

- contorno `2px solid #000` + `box-shadow: 0 3px 0 #000` en todas las piezas interactivas;
- fondo azul-negro (`#06090f` / `--panel #0d1421`) en vez de negro puro;
- un acento saturado por sistema (oro `#ffd166`, cian `#7bdff2`, rosa `#f472b6`, violeta `#c084fc`) y **nunca** rojo-y-negro como paleta única;
- microtipografía monoespaciada para cifras.

El píxel de la pista (coche en *pixel art* sobre canvas con `imageSmoothingEnabled = false`) y el CRT se decidieron a partir de las guías de estética CRT/PSX (entre ellas `foro3d.com`, hilos sobre curvatura, *scanlines* y sangrado RGB). En v27 el CRT se movió de capas CSS a **canvas**, que es lo que permitió multiplicar los fps sin degradar el aspecto (`test/perf.js`).

Nyx es la excepción deliberada: **vectorial**, no pixelada, para que no parezca parte del mundo del jugador. Esa mezcla (tu coche pixelado, ella vectorial) salió de la fase 9 de decisiones, donde se fijó «píxel en pista + Nyx vectorial».

### 4.2 · Música

| Referente | Qué se tomó | Cómo se aplicó |
|---|---|---|
| **Balatro Main Theme** (Hooktheory: Mi menor, ~105 BPM, *swing*) | Tonalidad menor, tempo medio-bajo, swing en la caja, bajo caminante | `MUS.tempo` por estado: **105 BPM** en calma, **120** en tensión, **140** en riesgo alto |
| **Aiobahn + DEMONDICE, «DEMON'S SHOT»** (créditos del original; vídeo de 4:22, Shazam 6813022243 ~125 BPM, otra referencia a 126 BPM) | El pulso de garaje/acid de 120-126 BPM y el carácter «chulesco» del tema de jefe | Tema de jefe a **126 BPM**, 303 simulado con filtro y *slides*, capas que entran por secciones |
| **Synthwave/acid de barrio** (`songdata.io`, `tunebat.com`, `rygames.store` para BPM/tonalidad de referencia) | Progresiones menores con novena, arpegios de 16 pasos | `CHORDS_LOOP` / `CHORDS_BOSS`, `musicStepAt()` con scheduler de 8 pasos |

Regla dura del proyecto: **nunca MP3, siempre síntesis procedural** (Web Audio). En v16 se probó una canción completa cantada y se **rechazó**; la solución final son capas y secciones, sin voces grabadas. Todo el audio se genera con osciladores, ruido filtrado y un *reverb* de convolución sintética.

---

## 5 · Referentes de diseño de adicción

Documentados en [`desarrollo/DESIGN-adiccion.md`](desarrollo/DESIGN-adiccion.md), y aplicados aquí:

- **Horizonte de información** (`mechanicsofmagic.com`): el jugador siempre debe saber *qué viene* sin saber *cómo saldrá*. Aquí: previa de la siguiente ciega, barra de meta, previsión 9-15 por vuelta con rango, y Nyx enseñando la contramedida antes de correr.
- **Calma → flash → pico** (`halabaojia.com`): vueltas normales, vuelta con combo/súper vuelta, cierre de ciega. Los `banners`, `J.flash` y el `punch` de las cifras siguen ese patrón.
- **Jackpot intermitente**: `superLap` (~1,5 % por vuelta, ×3) para que ninguna vuelta sea del todo aburrida.
- **«Una run más»** (`bugnet.io`, `ejaw.net/balatro/`, `egmatic.com`): derrota con post-mortem numérico («te faltaron X puntos, necesitabas Y por vuelta»), revancha de una sola ciega, y récord visible siempre.
- **El «casi»**: el Bucle maldito (v28), el espectro (tu mejor run corriendo contra ti) y el diario con semilla (v29) son tres formas distintas de que perder deje algo.

---

## 6 · Nyx: el personaje

Nyx no viene del original: es **invención propia** para dar cara al sistema de dificultad adaptativa (v30) y al resentimiento persistente (v31).

- **Función mecánica:** no es una IA generativa ni un modelo. Son **seis contadores** (`NYX_COUNTERS`) que miran cómo ganas (fantasmas, combos, oro, velocidad, cartas, puertas) y te quitan esa muleta en la siguiente ciega. Determinista y auditable: se puede probar (`test/v30.js`, `test/v31.js`).
- **Función narrativa:** la piloto del abismo que administra el garaje. Aparece en momentos clave (pantalla de ciega, jefe, tienda, fin de run), no en todas partes.
- **Tono (v31):** jerga de barrio, chulería, grosería sin insultos de identidad. Se reescribieron 60 frases y se añadieron dos *pools* que sólo salen con la barra de resentimiento alta. Regla explícita del proyecto: **cero «frases de póster de IA»**.
- **Referentes de tono:** la villana de garaje del arcade noventero (chulesca, con humor) y el narrador-adversario de los roguelites de cartas; nunca la villana «oracular» o poética.

---

## 7 · Fuentes consultadas (y para qué)

| Fuente | Para qué se usó |
|---|---|
| Steam, appid **4150860** (`The Loopler`, Mheep) | Ficha, capturas, etiquetas, tono general del original |
| `the-loopler.wiki` | Vocabulario y conceptos (puertas, ranuras, combinaciones) |
| `thelooplergame.wiki/guides/mechanics/` | Orden de disparo, comportamiento de puertas y tipos de coche |
| `pixelforgenetwork.com`, `game-atlas.de` | Fichas y cobertura del original |
| `blakecrosley.com/guides/design/balatro` | Reglas de arte de carta, contornos, sombras, tipografía |
| `foro3d.com` (hilos de CRT) | Curvatura, *scanlines*, sangrado RGB para el efecto CRT |
| Fichas de Steam de **Balatro**, **Ultrapool**, **CloverPit** | Comparativas de presentación y de bucle de juego |
| Hooktheory, «Balatro Main Theme» | Tonalidad (Mi menor), tempo (~105 BPM) y swing |
| `songdata.io`, `tunebat.com` | BPM/tonalidad de referencia para el tema de jefe |
| Genius, «DEMON'S SHOT» | Créditos (Aiobahn + DEMONDICE) y letra/tono del tema del original |
| YouTube (`OWDcn7hl16A`, `1UZ_ugowc8s`), Shazam `6813022243`, `rateyourmusic.com`, `rygames.store` | BPM del tema original (125/126) para calibrar el tema de jefe |
| `mechanicsofmagic.com` | Horizonte de información aplicado a la previsión de ciega |
| `halabaojia.com` | Curva calma → flash → pico |
| `bugnet.io`, `ejaw.net/balatro/`, `egmatic.com` | Retención, «una run más», post-mortem |
| Megabonk (ficha y prensa) | Ritmo arcade, feedback inmediato |

Ninguna de estas fuentes se ha copiado literalmente: se usaron para decidir **cifras, curvas y estilo**, y todo lo implementado es código propio escrito desde cero.

---

## 8 · Qué se copió, qué se reinventó, qué se descartó

| Elemento | Estado | Nota |
|---|---|---|
| Bucle puertas → combinaciones → ciega → tienda | **Copiado (como mecánica)** | Es la identidad del original; sin esto no sería el mismo juego |
| Antes, ciegas pequeña/grande/jefe | **Copiado (como estructura)** | Con cifras propias y 14 jefes nuevos |
| Combustible y desgaste como límites | **Copiado (como idea)** | Calibrado a mano; `CFG.laps = {16, 18, 20}` |
| Nombres, textos, arte, audio del original | **No usado** | Todo el contenido es propio (63 cartas, 36 puertas, 15 reliquias…) |
| Intereses, oro por litro sobrante | **Reinventado desde Balatro** | `run.interest`, `CFG.leftFuel` |
| Jefes con regla propia | **Reinventado** | 14 jefes + 6 contramedidas de Nyx |
| Clima | **Añadido** | 20 climas, extremos sólo en jefes (v24) |
| Nyx | **Invención propia** | Contadores deterministas + tono de barrio |
| Bucle maldito, diario con semilla, espectro | **Invención propia** | v28, v29, v28 |
| **5 modos de juego (v32)** | **Invención propia** | Temporada, Vuelta rápida, Laboratorio, A la fuerza, Duelo |
| Multijugador en red | **Descartado** | Requiere servidores; el juego es 100 % offline |
| Hot-seat a dos jugadores | **Descartado** (razonado en `IDEAS-20.md`) | Coste alto, novedad baja |
| Canción cantada completa | **Descartado** (v16) | Se sustituyó por síntesis por capas |
| IA generativa dentro del juego | **Descartado por principio** | Nyx son contadores; nada de modelos en el binario |

---

## 9 · Diferencias deliberadas con el original

El objetivo nunca fue clonar, sino **«más y mejor»**:

1. **15 circuitos** (el original tiene menos) con geometría y *tags* propios.
2. **20 climas** con reglas mecánicas distintas; los extremos sólo aparecen en jefes.
3. **Metaprogresión visible**: legado, 22 desbloqueos en total (16 de objetos + 6 de contenido), 15 logros, récord de Bucle, resentimiento de Nyx.
4. **Rejugabilidad sin conexión**: Bucle maldito, desafío diario con semilla, **semilla compartible a mano** e historial de runs; el espectro corre contra ti.
5. **Cinco modos de juego nuevos** (v32): la misma run puede durar 2 minutos (Vuelta rápida, Laboratorio) o 20 (Temporada, Duelo, A la fuerza).
6. **Accesibilidad y rendimiento**: CRT en canvas, escalado de la hoja sin scroll, ×1/×2/×4, ajustes de calidad y `prefers-reduced-motion`.
7. **Cero dependencias**: un HTML, sin red, sin instalación; guardado en `localStorage`.

---

## 10 · Nota legal y ética

Este es un **trabajo de fan, educativo y no comercial**. No contiene material del juego original (ni código, ni arte, ni audio, ni textos) y no se distribuye con él. Las marcas y el juego original pertenecen a **Mheep**. Si el autor original pide su retirada, se retira: el valor del proyecto está en el estudio de mecánicas y en el código nuevo, no en la propiedad intelectual ajena.
