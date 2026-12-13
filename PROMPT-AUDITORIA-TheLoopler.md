# ENCARGO DE AUDITORÍA — *The Loopler · HTML* (v32)

> **Qué es este documento.** La adaptación al proyecto del encargo genérico «audita mi roguelike como lo haría un sénior». No es un formulario: es el briefing que debe poder ejecutar alguien que abra este repositorio por primera vez y no haya jugado nunca. Todo lo que aquí aparece está verificado contra el proyecto tal y como está hoy (build v32, 5 de noviembre de 2026); lo que es hipótesis está marcado como tal.
>
> **Entregable que produce este encargo:** `INFORME_ANALISIS.md` en la raíz del proyecto, en español, con la estructura de la sección 9.
>
> **Fase:** análisis **solo**. No se modifica el juego. Las mejoras se implementan después, y solo las que el autor elija.

---

## 1 · El proyecto en una página

**Qué es.** `TheLoopler.html` es un **fan game jugable en un solo archivo HTML** inspirado en *The Loopler* (Mheep / Zero Percent, Steam appid 4150860). Roguelite de *slot-cars*: **no conduces**. El coche da vueltas solo por un circuito e, **en el orden en que están colocadas**, dispara las puertas que tú has puesto. Encadenar puertas forma **combinaciones**; las combinaciones, las cartas y las reliquias multiplican lo que puntúa cada vuelta. Cada ciega tiene dos límites: **combustible** (vueltas) y **desgaste** (se acumula con la velocidad y con puertas que castigan). Llegas a la meta o pierdes.

**Qué quiere ser.** Un roguelite de construcción de *build* de 20-30 minutos, de decisiones cortas y muy legibles, con la misma fantasía que *Balatro* (multiplicadores que estallan), pero con **tiempo real por vueltas** en vez de manos de póker. El público objetivo es el de Balatro, *Luck be a Landlord*, *Peglin*, *Ultrapool* y *CloverPit*: gente que juega en navegador, runs cortas, «una más». Objetivo declarado por el autor: **que sea divertido y adictivo**, winrate objetivo **~40 %** para un jugador que ya sabe jugar.

**Referentes con los que medirlo (no con otros).**

| Referente | Qué se le debe comparar aquí |
|---|---|
| **Balatro** | Legibilidad de los multiplicadores, ritmo ciega→tienda, poder del *reroll*, satisfacción de la sinergia, tutorial invisible |
| **Luck be a Landlord** | Máquina que puntúa sola; el jugador solo elige piezas; cómo se evita la pasividad |
| **Peglin / CloverPit** | Física/azar como fuente de momentos citables |
| **Slay the Spire** | Mapa/economía de decisiones, jefes que cambian reglas, profundidad de metaprogresión |
| **Ultrapool / Megabonk** | Saciedad visual, juice, «game feel» de navegador |
| **Juegos de carreras arcade** | Lectura de la pista, sensación de velocidad, feedback de vuelta |

**Tecnología.** JavaScript puro sobre `<canvas>` 2D + DOM para la interfaz. **Cero dependencias en tiempo de ejecución, cero red, cero instalación.** Música y sonido son **procedurales** (WebAudio, sin MP3). `build.py` concatena `core.js` + `ui.js` + `style.css` dentro de `template.html` y escupe un HTML de **578 KB (592.471 bytes)**.

**Cómo se arranca** (todo está ya instalado en el espacio de trabajo):

```bash
cd /home/user/loopler-html
python3 build.py                 # regenera ../TheLoopler.html (no hace falta si no tocas src/)
cd /home/user/jugar-local && python3 servir.py    # http://localhost:8080  (servidor estático)
# o directamente: file:///home/user/TheLoopler.html
```

**Mapa del repositorio.**

```
TheLoopler.html                 build de un solo archivo (578 KB) — el entregable
LEEME.md                        índice de documentación
docs/MANUAL.md                  manual del jugador (modos, contenido, controles)  ← leerlo ANTES de jugar
docs/TECNICO.md                 38 capítulos técnicos de cómo está hecho
docs/INSPIRACION.md             qué es ingeniería inversa y qué es homenaje
docs/INFORME-EXPLORACION-v32.md auditoría de jugabilidad previa: 18 hallazgos con severidad y números
docs/capturas/                  22 capturas (12 de la v32) comprimidas
docs/desarrollo/                análisis, betas y dirección de arte históricos
loopler-html/src/core.js        motor puro: reglas, contenido, balance (sin DOM, testeable en Node)  ~2.800 líneas
loopler-html/src/ui.js          canvas, HUD, overlays, tienda, audio, entrada  ~6.000 líneas
loopler-html/src/style.css      tema visual
loopler-html/src/template.html  plantilla con huecos /*__CSS__*/
loopler-html/build.py           empaquetador
loopler-html/test/              38 scripts: balance, smoke, suite v32, capturas, perf, audio, sin-scroll…
jugar-local/                    paquete repartible (HTML + MANUAL.md + lanzadores + servir.py)
uploads/                        arte de referencia de Nyx (3 PNG)
auditoria/                      ← CARPETA QUE DEBES CREAR TÚ para tus scripts (ver §3)
```

**Qué hay dentro (cifras reales, no marketing).** 15 circuitos (6-8 ranuras), 9 coches, 3 kits de salida, 60 cartas, 14 reliquias, 34 puertas definidas (22 en el pool, 12 retiradas), 18 combinaciones, 14 jefes, 20 climas (los extremos solo en ciegas de jefe), 6 contratos opcionales, 5 maldiciones del Bucle, 15 logros, 22 desbloqueos, **8 antes × 3 ciegas**, 6 modos de juego y 8 puzles de laboratorio.

**Los seis modos** (esto es el corazón del contenido de la v32 y hay que jugarlos todos):

| Modo | Icono | Qué cambia |
|---|---|---|
| Clásica | ▦ | la run canónica: 8 antes, tienda entre ciegas |
| A la fuerza (arch) | ◈ | te sortean un arquetipo; mantenerlo da ×1,3 a todo |
| Vuelta rápida (rush) | ◷ | una sola ciega, 90 s de reloj, 26 de depósito, sin tienda |
| Temporada (season) | ⇉ | 5 circuitos, 1 ciega + 1 tienda por circuito, meta ×2,12 por circuito |
| Duelo (duel) | ⚔ | Nyx corre en paralelo; si cruza la meta antes, pierdes |
| Laboratorio (lab) | ⊞ | 8 puzles de una ciega con build fija y meta |

**Nyx.** La rival. No es IA generativa: son **seis contadores** (`NYX_COUNTERS` en `core.js`) que miran cómo ganas (fantasmas, combos, oro, velocidad, cartas, puertas) y, si detectan una muleta, **te la quitan** en la ciega siguiente con regla + frase propia. Tiene **resentimiento persistente** (0-100, cinco niveles) que la hace leerte antes y pagar más, a cambio de endurecer a los jefes.

**Restricciones del proyecto que una propuesta NO puede violar** (decididas por el autor en fases anteriores, vinculantes):

1. **Un solo archivo, sin dependencias, sin red** para jugar. Nada de CDN, nada de fuentes externas, nada de assets remotos.
2. **Nada de IA generativa** en el juego. Si una propuesta necesita «inteligencia», tiene que ser determinista y explicable.
3. **Música procedural, nunca MP3** y **nunca una canción cantada completa** (una versión así se rechazó expresamente); el jefe sí admite «secciones».
4. **Sin scroll para interactuar**: menú en 3 pestañas sin scroll interno; la interfaz debe caber y ser clicable sin desplazarse (esta es una promesa que hay que *verificar*, no asumir).
5. **Run de 20-30 minutos** y **winrate objetivo 40 %**; dificultad **exponencial**, y **el límite es el combustible**.
6. **No romper guardados**: `loopler_seed`, `meta.history` y compañía se cargan con tolerancia a la ausencia.
7. **Aditivo y verificable**: cada cambio debe ser pequeño, medible y cubierto por un test automático.
8. **Climas extremos solo en ciegas de jefe**, y cada clima debe actuar de forma **única**.
9. **Rendimiento sin pérdida de calidad**: nada de arreglar los fps bajando la calidad.

**Qué está bien y no hay que estropear** (el informe debe confirmarlo o matizarlo jugando, no darlo por bueno porque lo diga este documento):

- El arranque es instantáneo y el juego cabe en un archivo. Es una ventaja competitiva real frente a cualquier roguelite web con build.
- La semilla es **reproducible de verdad** (`⚄ Semilla`): misma run sin servidores. Eso resuelve el reto diario sin infraestructura.
- El guardado es tolerante: sobrevive a campos ausentes.
- El audio procedural por estado (105/120/140 BPM + jefe a 126) y el CRT conmutable en caliente sin recargar.
- La dirección de arte (cartas gruesas, contorno negro, sombra dura, tipografía chunky) es coherente y no es un placeholder.
- Nyx como sistema determinista con memoria entre runs es una idea original y barata de mantener.

---

## 2 · Los tres perfiles, aplicados a este juego

Vas a trabajar como tres personas a la vez. Cada hallazgo del informe debe declarar de cuál viene.

**A · QA / beta tester.** Juega, intenta romperlo y documenta. En este proyecto eso significa además: jugar los **6 modos** (no solo clásica), agotar los 8 puzles del laboratorio, forzar climas y jefes, provocar las 5 maldiciones del Bucle, cerrar contratos, usar semilla fija para reproducir, y atacar el estado: recargar a mitad de run, cambiar de pestaña, redimensionar, aporrear teclas, abrir dos pestañas a la vez sobre el mismo `localStorage`, llenar el almacenamiento, romper el guardado a mano.

**B · Desarrollador de juegos web.** Lee `core.js` y `ui.js` y explica *por qué* pasa lo que pasa: función y línea. Aquí «backend» es (a) el **motor puro** de `core.js`, (b) la **persistencia** en `localStorage` y (c) el **build/empaquetado**. **No hay servidor**: eso hay que decirlo así en el informe y, después, argumentar si merecería la pena uno (ver §7.4).

**C · Diseñador de pulido (pre-lanzamiento).** Detecta lo que falta para que se sienta bien en las manos: impacto de la vuelta, feedback de la combinación, tensión de la última vuelta, claridad de la cifra que estalla, ritmo de la tienda, si la muerte se entiende y si apetece repetir.

**Regla de honestidad.** Cada afirmación del informe lleva etiqueta de confianza:

- **[JUGADO]** lo vi en una partida real, con pasos para reproducirlo.
- **[MEDIDO]** lo medí con un script o instrumentación; se adjunta el número y cómo se obtuvo.
- **[CÓDIGO]** lo deduzco leyendo el código, sin haberlo provocado.
- **[NO PROBADO]** no pude comprobarlo y digo por qué.

Si algo está en **[CÓDIGO]** y podría comprobarse jugando, ve a comprobarlo antes de escribir el informe.

---

## 3 · Reglas del encargo

1. **No modifiques el juego.** Ni `src/`, ni `TheLoopler.html`, ni `style.css`. Puedes leerlo y ejecutarlo todo lo que quieras.
2. **Tus scripts van en `auditoria/`** (créala en la raíz del proyecto). Nada de dejar pruebas sueltas en `test/`, que es la carpeta de pruebas del propio juego.
3. **Instrumentación temporal permitida y reversible.** Si necesitas exponer estado, añadirlo a `window.__L`, tocar una constante o forzar una ciega, hazlo en una **copia** (`auditoria/TheLoopler-instrumentado.html` generada desde el original, o inyectando JS con Playwright `addInitScript`). Si algún cambio acaba en el juego real, deshazlo **y dilo en el informe**, con el `diff` de lo que tocaste y la confirmación de que quedó revertido. Antes de terminar: `python3 loopler-html/build.py` debe volver a producir **exactamente** el `TheLoopler.html` actual (mismos 592.471 bytes) y `node loopler-html/test/v32.js` debe seguir en verde.
4. **Mide en vez de suponer.** Si dices «el escalado se rompe en el ante 6», trae la curva. Si dices «va a 60 fps», trae `__L.perfGet()`. Si dices «la tienda tarda en abrir», trae los milisegundos.
5. **Juega de verdad, no simules que juegas.** Nada de analizar solo por lectura: el autor ya tiene un informe de lectura (`docs/INFORME-EXPLORACION-v32.md`); lo que falta es sesión de juego.
6. **No propongas otro juego.** Todas las propuestas deben acercar *este* roguelite de puertas y multiplicadores a su mejor versión, respetando las restricciones de §1.

---

## 4 · Cómo jugar con herramientas (lo que ya se sabe y ahorra horas)

Hay **Playwright con Chromium** disponible. No persiste entre sesiones del espacio de trabajo:

```bash
cd /home/user/loopler-html && sh test/_deps.sh          # instala deps en /tmp
export PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers
node -e "require('/tmp/node_modules/playwright')"       # debe resolver desde /tmp, no desde el proyecto
```

**El juego expone una API de depuración completa en `window.__L`.** Es la vía legítima para llegar a contenido avanzado sin jugar 25 minutos a mano:

| Necesitas | Usa |
|---|---|
| Arrancar una run concreta | `__L.start('gema','rayo')` (trackId, carId) |
| Elegir modo | `__L.setMode('rush'\|'season'\|'duel'\|'arch'\|'lab'\|'classic')` |
| Forzar arquetipo | `__L.archPick('fantasma'\|'combo'\|'oro'\|'vel'\|'puertas'\|'cartas')` |
| Jugar un puzle | `__L.startLab('lab5')` · `__L.labList()` |
| Reto diario | `__L.startDaily()` · `__L.dailyState()` |
| Semilla fija | `__L.seed(424242)` (sin argumento devuelve la actual) |
| Saltar a estado avanzado | `__L.S.run.scoreStage = __L.S.run.goal * 20; __L.S.run.fuel = 999` o `__L.S.run.stage = 12` |
| Forzar que Nyx ataque | `__L.nyxForce('combo')` · `__L.nyxNow()` · `__L.nyxHeat()` |
| Abrir cada overlay | `__L.shop() blind() dead() win() nyxwho() openLab() openDaily() openSeed()` |
| Estado de modo | `__L.modeInfo()` (rush left/goal, duel nyx, season leg/tracks, hud) |
| Rendimiento | `__L.perf(true)` … `__L.perfGet()` → ms medios por frame y por bloque; `__L.perf(false)` |
| Clima | `__L.wxDebug()` · `__L.wxForceBolt()` · `__L.wxTables(id)` · `__L.wxPixel(x,y)` |
| CRT / calidad | `__L.setCrtFx('canvas'\|'max'\|'fast'\|'off')` · `__L.crtInfo()` |
| Historial y guardado | `__L.history()` · `__L.ghost()` · `__L.loop()` · `__L.contractOffers()` |
| Estado interno crudo | `__L.S` (estado UI), `__L.R` (render), `__L.C` (motor y contenido) |

**Trampas del entorno ya documentadas** (si te topas con ellas, no las redescubras):

- La ayuda «Cómo se juega» **aparece ~600 ms después** de arrancar la run y tapa la pantalla: espera y cierra `#btnHelpClose` en bucle, o tus capturas saldrán con el overlay encima.
- En **rush / duelo / laboratorio** el botón para arrancar de verdad es **`#btnModeGo`** (no `#btnPlayBlind`, que no existe en esos modos).
- El selector de la **tienda** es `[data-curse]` (maldición del día); los **contratos** son `[data-c]` en el overlay de ciega. Confundirlos da falsos positivos.
- `run.contract` y `run.cMod` **no existen hasta que arranca la ciega**.
- Hay overlays que se re-renderizan enteros: guarda referencias frescas al DOM en cada paso.
- No uses `node script.js | tail` si te importa el código de salida (SIGPIPE).
- Los glifos decorativos que el juego usa son de esta lista: `◷ ⚔ ⇉ ⊞ ▦ ◈ ✥ ⊘ ➤ ▮ ▤ ⚄`. Otros (⏱ ⌸ ⍟ ⧉) salen como tofu en Windows.

**Tests que ya existen** (úsalos como red de seguridad, no como sustituto de jugar): `node test/v32.js` (17 bloques, debe quedar en verde), `test/ui-smoke.js` (0 errores de runtime), `test/balance.js` y `test/exploit.js` (bots que juegan solos, miles de runs), `test/perf.js`, `test/noscroll.js`, `test/v20-metrics.js`, `test/audio-boss.js`, `test/music-mood.js`, `test/wx-immersive.js`, `test/clickable.js`, `test/fun-audit.js`, `test/shot32.js`.

**Cómo jugar «de verdad» con un bot.** Escala la velocidad con `1/2/4` (o `setSpeed`), deja correr, y usa `scoreStage`/`fuel` solo para **llegar** a la zona que quieres examinar, no para examinarla. Para el momento a momento (juice, legibilidad, tensión) necesitas verlo a x1 y a x2 con capturas y, si puedes, grabación de vídeo (`page.video`).

---

## 5 · Lo que ya está escrito: confírmalo o refútalo

`docs/INFORME-EXPLORACION-v32.md` documenta 18 hallazgos de una pasada anterior (motor, UI de los 6 modos, funcionalidades sueltas). **No repitas ese trabajo**: verifica cada uno con tus propios ojos y tu propio método, di si se confirma o no, y **sigue por donde ese informe se quedó corto** (juice, audio, sensación, primera experiencia, accesibilidad, rendimiento real, memoria, y todo lo que solo se ve jugando partidas completas).

Puntos que ese informe deja abiertos y que este encargo debe cerrar:

1. **`H` y `?` no están bindeados** aunque el menú y la barra inferior los anuncian (`keydown` único en `ui.js:5856`); `Esc` solo cierra ajustes. ¿Se confirma? ¿Cuántas otras promesas de pantalla incumple el juego?
2. **Oro inerte en rush y laboratorio** (no hay tienda): 78 ◈ de media en rush, 125 ◈ en lab; y **se pueden vender puertas en el laboratorio**, lo que desmonta la premisa de «build fija».
3. **Arquetipos desequilibrados**: `combo` mantenido el 98 % de las vueltas y ganando la run; `fantasma` 0 %; `vel` 4 % (pide 432 px/s con base 360 → imposible sin comprar). ¿Es un problema de los umbrales o del modo?
4. **Temporada con curva vertical al final**: metas 578 / 1.225 / 2.598 / 5.507 / 11.675 con `seasonStep` 2,12; barrido de 36 runs: 2,12 → 36 % de victorias, 1,95 → 58 %, 1,85 → 72 %, 1,75 → 89 %. La clásica con el mismo bot: 1/36 (3 %).
5. **Duelo**: `duelK` 0,95 → el bot muere en la etapa 6,92; 0,90 → 6,53; 0,85 → 5,92 (clásica: 8,81). Y no hay aviso cuando Nyx está a punto de cruzar.
6. **Laboratorio**: 21/24 victorias (87 %); el puzle 4 («Sin frenos», gema + rayo) es el que más cuesta (1/3).
7. **`Espacio` no abre ningún velo de «PAUSA»**: solo pone `speed=0`. ¿Se lee como pausa?
8. **Espectro y Bucle**: el espectro no se guarda si no mejoras; comprobar cómo se percibe la progresión entre runs.

Y lo que ese informe **no** cubrió (agujero que este encargo debe llenar): primera hora de un jugador nuevo, juice y audio por evento, comportamiento táctil y a resoluciones raras, memoria y rendimiento en runs largas, accesibilidad, y la calidad del código como *facilitador de contenido*.

---

## 6 · Qué analizar, área por área (adaptado a este juego)

No es un formulario. Si un área no aplica, dilo en una línea y sigue.

### 6.1 Diseño de juego

- **Bucle principal:** ¿la secuencia colocar → ver correr → cobrar → comprar → recolocar produce una decisión interesante cada 30-60 s, o hay tramos de mirar?
- **Variedad real entre partidas:** con 15 circuitos × 9 coches × 3 kits × 6 modos × 20 climas, ¿cuánta de esa variedad **cambia una decisión** y cuánta solo cambia el decorado? Cuantifícalo con semillas fijas (misma semilla = misma run; úsalo para comparar).
- **Generación y azar:** qué se sortea, con qué pesos y qué se garantiza (draft, tienda, jefes, climas, contratos, arquetipos). ¿Hay rachas injustas? ¿Hay *rubber-banding* oculto? ¿Se puede quedar una run sin salida por mala suerte? Aquí entra el «information horizon»: ¿el jugador puede saber si su build sirve **antes** de gastar el oro?
- **Equilibrio y curva:** metas por ante y por ciega (`GOAL_TABLE`, `goalBase 170`, `goalGrowth 2,8`, multiplicadores de ciega 0,8/1,0/1,4), consumo de combustible (+13 % por ante), desgaste (`wearPerLap 2`, exponente de velocidad). Mide con bots: puntos por vuelta vs meta por vuelta a lo largo de 30 etapas, en los 6 modos. Señala **puntos de ruptura**, no solo medias.
- **Profundidad de builds:** con 60 cartas y 18 combinaciones, ¿cuántas builds **distintas** ganan? ¿Hay una dominante? ¿Hay cartas que nunca comprarías? Haz un barrido (una build forzada por arquetipo y por familia) y di cuáles son trampa.
- **Progresión dentro de la run** (oro, mejoras, compactar puertas, vueltas extra, contratos, maldiciones) y **entre runs** (legado, desbloqueos, Bucle, diario, historial, resentimiento de Nyx). ¿La metaprogresión da poder o solo contenido? ¿El Bucle hace «una run más» o es un número?
- **Ritmo y duración:** ¿de verdad son 20-30 min? Cronometra runs completas por modo. ¿Dónde se hacen largas?
- **Muertes justas:** para cada muerte que sufras, ¿sabías por qué? ¿El juego te lo dice con números (`te falta X por vuelta`) y con honestidad, o te enteras tarde?
- **«Una más»:** qué hace que apetezca repetir y qué lo impide (tiempos muertos, arranque lento, derrota sin explicación, recompensa entre runs que llega tarde).

### 6.2 Frontend (lo que el jugador ve y toca)

- **Respuesta de controles:** clic en ranura, intercambio, `Auto`, `1/2/4`, `Espacio`, `A`, `Esc`. Mide latencia percibida y comprueba si hay clics perdidos (ranura que no responde, chip que no arrastra, botón que se come el primer clic).
- **Game feel por evento** (esto es lo que más pesa): cada vuelta, cada combinación, cada cobro de ciega, cada golpe de Nyx, cada jefe, cada muerte. ¿Hay escalada calma→flash→pico? ¿Sacudida de cámara, partículas, número que estalla, sonido, cambio de pitch, pausa de un fotograma? Anota los eventos que **no** tienen feedback y los que lo tienen duplicado.
- **Legibilidad:** en una vuelta normal, ¿se entiende de un vistazo cuánto puntúa, qué combinación se formó y cuánto falta para la meta? ¿La cifra que importa es la más grande de la pantalla?
- **HUD y menús:** las 3 pestañas, sin scroll, a 1024×768 / 1366×768 / 1920×1080 / 2560×1440 y a 390×844. ¿Cabe todo? ¿Se puede pulsar todo sin desplazarse? ¿Hay texto cortado o solapado?
- **Tutorial y primeros minutos:** juega como alguien que no sabe nada y **no leas el manual**. Anota cada momento de «¿qué hago ahora?». ¿La primera ciega enseña algo? ¿La ayuda se puede reabrir?
- **Coherencia visual:** tipografía chunky, cartas, contornos, CRT. ¿Hay elementos que desentonen? ¿El clima inmersivo tapa información?
- **Audio:** música procedural por estado, efectos por evento, ambiente por clima, jefe a 126 BPM. ¿Se distinguen los eventos con los ojos cerrados? ¿Hay saturación, clics, silencios inesperados, bucles cortos?
- **Rendimiento:** FPS y **trabajo por frame** con `__L.perf` (nunca fps absolutos como criterio único), en x1/x2/x4, con clima inmersivo, en jefe, con el panel lleno. Memoria a lo largo de una run larga (¿crece sin parar?). Tiempo hasta poder jugar y peso de lo que se descarga.
- **Resoluciones, navegadores y dispositivos:** táctil real (390×844), puntero, teclado, y **mando** (¿existe soporte? ¿debería?). Prueba Chromium y, si puedes, Firefox/WebKit vía Playwright.
- **Accesibilidad y opciones:** contraste, tamaños de toque, daltonismo (el juego usa color para estados), movimiento reducido, CRT, volumen, calidad. ¿Qué falta que un roguelite comercial tendría en 2026?

### 6.3 Backend / lógica (lo que no se ve)

- **Arquitectura:** separación `core.js` (simulación pura) / `ui.js` (presentación) / datos. ¿Se sostiene? ¿Dónde se filtra DOM dentro del motor o reglas dentro de la UI?
- **Estado:** un único `S`/`run` mutable. ¿Inicialización, reinicio, revancha y cambio de modo dejan estado sucio? Busca fugas entre runs (reliquias, flags de jefe, contadores de Nyx, clima).
- **Bucle de juego:** acumulador de tiempo, pausa, `visibilitychange`, `requestAnimationFrame` tras pestaña oculta, determinismo del paso de simulación. ¿La simulación depende de los fps?
- **Aleatoriedad y semillas:** PRNG, derivación por modo/circuito, reproducibilidad (`__L.seed`). ¿Se puede romper el determinismo? ¿La misma semilla da la misma tienda? ¿El diario es igual para todos (y no depende de la zona horaria)?
- **Guardado:** claves `loopler_*`, tolerancia a campos ausentes, versionado, tamaño, qué pasa al corromperlo, qué pasa con dos pestañas abiertas, qué se pierde al borrar progreso. ¿Hay riesgo de perder una run por un guardado grande?
- **Contenido como datos:** ¿cuánto contenido vive en tablas editables (`CARDS`, `GATE_DEFS`, `BOSSES`, `WEATHERS`, `CONTRACTS`, `LABS`) y cuánto está escrito a mano dentro de la lógica? Este número decide lo barato que es añadir contenido en el futuro: cuantifícalo.
- **Errores y pruebas:** ¿hay `try/catch` útiles? ¿los 38 tests cubren lo que dicen cubrir? ¿qué camino del código no toca ningún test? ¿el build es reproducible y detecta errores (tamaño, sintaxis, huecos de la plantilla)?
- **Servidor:** **no existe**. Responde a: ¿merece la pena añadirlo y **para qué**? Y sé concreto con este juego: el reto diario ya funciona sin red gracias a la semilla; un servidor solo aportaría clasificación global, guardado en la nube y anti-trampas (que aquí es trivial de burlar desde la consola). Di qué coste tendría en complejidad y qué se rompería de la promesa «un archivo, sin red».

### 6.4 Contenido y funciones nuevas

Qué le daría profundidad **de verdad**, con este motor y estas restricciones: nuevas capas de decisión, nuevos ejes de build, nuevas formas de que Nyx importe, más «una run más» sin inflar números. Ejemplos de dirección (no una lista cerrada): puertas que interactúan entre sí por posición, eventos de pista, un modo que cambie el objetivo (no la meta), ascensiones a lo Slay the Spire, retos semanales con modificador, un «modo carrera» con rivales visibles. Cada propuesta, con qué sustituye o complementa y qué se rompería si se añade.

---

## 7 · Mediciones obligatorias (con su número)

Sin esto, el informe no está terminado:

| Medición | Cómo |
|---|---|
| Peso y tiempo de carga | `wc -c TheLoopler.html`; `performance.timing`/`PerformanceObserver` en Playwright; primera interacción útil |
| Trabajo por frame | `__L.perf(true)` → jugar 60 s a x1, x2, x4, con clima inmersivo y en jefe → `__L.perfGet()`; guarda los ms por bloque |
| Memoria | `performance.memory` o CDP `HeapProfiler`/`Runtime.getHeapUsage` al inicio, a los 5 min, a los 20 min de run larga y después de 10 runs seguidas |
| Estabilidad | 20-50 runs de bot por modo: % de victorias, etapa media, mediana, p90, muertes por causa, peor racha |
| Curvas | puntos/vuelta vs meta/vuelta por etapa, en los 6 modos y con varios arquetipos forzados |
| Uso de contenido | qué % de cartas, puertas, reliquias, combinaciones, jefes y climas aparecen y se compran en 50 runs |
| Tamaño del guardado | bytes de `localStorage` tras 20 runs, con Bucle y diario |
| Interfaz | capturas a 1024/1366/1920/2560 y 390×844, con `scrollWidth` vs `clientWidth` y detección de solapes |
| Entradas | clics perdidos (contar `pointerdown` vs acción efectiva), teclas que no hacen nada de las que se anuncian |

Los números van al informe. Los scripts, a `auditoria/`, con un `auditoria/LEEME.md` que diga qué hace cada uno y cómo repetirlo.

---

## 8 · Priorizar y no pasarse

- **Pesa primero lo que se nota al jugar.** Un defecto visual en la pantalla de victoria pesa más que un refactor elegante.
- **Cada propuesta debe ser implementable por sí sola**, con impacto observable en una sesión de 5 minutos.
- **Nada de propuestas que rompan §1.** Si una idea grande choca con «un archivo, sin red», dilo y ofrece la variante compatible.
- **Riesgos explícitos:** rendimiento, guardados, controles y estados ya existen y funcionan; tocar cualquiera de los cuatro puede romper runs guardadas de jugadores reales.
- **Lo que no propones también informa:** si un área está bien, dilo con la misma claridad y di qué no hay que tocar.

**Escala de gravedad para bugs:** `S1` rompe la partida o pierde progreso · `S2` rompe una función importante o confunde de forma grave · `S3` molesta pero se puede jugar · `S4` cosmético o de texto.

---

## 9 · El entregable: `INFORME_ANALISIS.md` (raíz del proyecto, en español)

Estructura exacta:

1. **Resumen ejecutivo.** Qué juego cree el auditor que quiere ser (subgénero, referentes, público) y a qué versión óptima deben acercarlo las propuestas. Estado general. **Nota 1-10 por área** (diseño, frontend, backend/lógica, audio, arte/legibilidad, rendimiento, accesibilidad, calidad de código, contenido, metaprogresión) con **una frase** que la justifique. **Las diez mejoras que más cambiarían el juego**, ordenadas.
2. **Cómo lo has probado.** Qué ejecutaste, cuántas partidas y de qué tipo (por modo), qué ayudas e instrumentación usaste, qué código tocaste temporalmente y cómo quedó revertido, y **qué quedó sin probar y por qué**.
3. **Bugs.** Tabla + ficha por bug: `ID` (`BUG-01`…), gravedad (`S1`-`S4`), confianza (`[JUGADO]/[MEDIDO]/[CÓDIGO]/[NO PROBADO]`), pasos para reproducir, qué ocurre, qué debería ocurrir, causa probable (archivo:línea, función) y arreglo propuesto.
4. **Diseño de juego.** Propuestas `GD-01`, `GD-02`… Cada una: problema hoy → por qué importa → solución concreta (qué cambiar, dónde, con qué números) → qué notaría el jugador.
5. **Frontend.** Propuestas `FE-01`… mismo formato, con capturas antes/después cuando el problema sea visual.
6. **Backend / lógica.** Propuestas `BE-01`… mismo formato, incluyendo la respuesta sobre el servidor.
7. **Contenido y funciones nuevas.** Propuestas `CT-01`… con coste, qué aporta al bucle y qué riesgo tiene para el equilibrio.
8. **Hoja de ruta.** Tabla única con **todas** las propuestas: `ID` · propuesta (una línea) · impacto en el jugador · esfuerzo (bajo/medio/alto) · riesgo · dependencias · prioridad. Agrupada en **mejoras rápidas** (bajo esfuerzo, alto impacto), **medio plazo** y **largo plazo**.

Además: al final del informe, un apartado **«Lo que está bien y no hay que tocar»** y otro **«Preguntas para el autor»** con las decisiones que no puede tomar el auditor solo.

---

## 10 · Cierre: qué pasa después

1. Entregas `INFORME_ANALISIS.md` y escribes en el chat un **resumen** con lo más importante y la **lista de propuestas con sus IDs ordenada por prioridad**.
2. **Esperas.** No implementes nada por iniciativa propia.
3. Cuando el autor elija, implementas **solo esas** propuestas: cambios pequeños, en una versión nueva (`v33`), con su test automático, actualizando la documentación que corresponda (`docs/MANUAL.md`, `docs/TECNICO.md`, el historial del capítulo de versión).
4. Vuelves a jugar y a medir para comprobar que funcionan y que **no has roto nada**: `build.py` reproducible, `test/v32.js` (o su sucesor) en verde, smoke test en 0 errores, capturas nuevas si hay cambios visuales.
5. Cuentas qué has cambiado, qué se nota y qué se ha quedado fuera y por qué.

---

## Anexo A · Constantes que citarás en el informe

`CFG` en `src/core.js:41` (todas las perillas viven ahí, no hay números sueltos):

| Constante | Valor | Qué gobierna |
|---|---|---|
| `baseScorePerLap` / `baseGoldPerLap` | 12 / 3 | puntuación y oro base por vuelta |
| `baseSpeed` | 360 px/s | referencia de velocidad (todo lo compara con esto) |
| `speedMin` / `speedMax` | 80 / 2400 | rango de velocidad |
| `laps` | small 16 · big 18 · boss 20 | depósito de combustible por ciega |
| `fuelPerLap` | 1,0 (+13 % por ante) | consumo |
| `wearPerLap` | 2,0 (+4 % por ante) | desgaste, con exponente por velocidad |
| `goalBase` / `goalGrowth` | 170 / 2,8 | forma de la curva de meta |
| `anteMax` | 8 | antes para ganar |
| `goalScale` | 1 | perilla global de dificultad |
| `priceK` | 2,2 | multiplicador global de precios |
| `leftFuel(stage)` | 2 + 0,75·stage | oro por combustible sobrante |
| `rushTime` / `rushLaps` | 90 s / 26 | Vuelta rápida |
| `rushGoalByTrack` | 750-1.760 | meta medida por circuito en rush |
| `seasonLegs` / `seasonStep` | 5 / 2,12 | Temporada |
| `archMult` | 1,3 | bonus por mantener arquetipo |
| `duelK` / `duelStart` | 0,95 / 0,05 | ritmo y salida de Nyx en Duelo |
| `compactPrice` / `hotSwapWear` | 60 / 1,0 | fundir puertas / cambiar en caliente |

## Anexo B · Preguntas que el autor ya tiene abiertas (no las repitas, respóndelas)

- ¿Se puede llegar a un 40 % de victorias con un jugador competente en los 6 modos, sin que la clásica sea trivial?
- ¿El oro sigue siendo una decisión o se acumula sin gastar según el modo?
- ¿La temporada es una run o cinco runs pegadas?
- ¿El duelo se lee como duelo (ves a Nyx, la ves llegar) o solo como una meta con cronómetro?
- ¿El laboratorio enseña a jugar o solo es contenido para el que ya sabe?
- ¿Nyx importa de verdad o es un cartel con frases?
- ¿Añadir servidor mejora algo que no se pueda resolver con semilla + `localStorage`?

## Anexo C · Glosario mínimo

**Puerta:** pieza colocada en una ranura del circuito; el coche la dispara al pasar. **Ranura:** hueco de la pista. **Combinación:** patrón de puertas consecutivas que da bonus. **Carta:** mejora permanente de la run (60 en total). **Reliquia:** objeto pasivo (14). **Ciega:** ronda con meta y depósito; pequeña, grande y jefe. **Ante:** conjunto de 3 ciegas; 8 en total. **Kit:** build de salida (Clásico / Turbo / Comercio). **Arquetipo:** estilo de juego sorteado en «A la fuerza». **Contrato:** apuesta opcional que se cobra en oro al cerrar la ciega (6). **Maldición:** penalización acumulable del Bucle (5). **Bucle:** prestigio post-victoria con maldiciones. **Espectro:** fantasma de tu mejor run que reaparece. **Clima:** 20 condiciones con efecto propio (los extremos, solo en jefes). **Legado (◈):** moneda entre runs que desbloquea contenido. **Nyx:** la rival.
