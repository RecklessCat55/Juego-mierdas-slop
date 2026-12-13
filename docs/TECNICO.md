# The Loopler · HTML — recreación jugable (fan game)

**Archivo único para jugar: [`../TheLoopler.html`](../TheLoopler.html)** — ábrelo con doble clic en cualquier navegador. No necesita internet, ni instalación, ni dependencias: todo (CSS, JS, gráficos) va dentro del archivo.

> Recreación **no oficial** hecha desde cero, inspirada en *The Loopler* (Mheep / Zero Percent). No usa código, arte, sonido ni textos del juego original: solo reproduce el **concepto de mecánicas** (coche en bucle + cartas + puertas + mejoras), que no es objeto de copyright.

> Documentación de uso: [`MANUAL.md`](MANUAL.md). Inspiración y honestidad intelectual: [`INSPIRACION.md`](INSPIRACION.md). Resultados de la exploración jugada de la v32: [`INFORME-EXPLORACION-v32.md`](INFORME-EXPLORACION-v32.md).

---

## 1. Qué he "reconstruido" (ingeniería inversa de sistemas)

A partir de la información pública del juego (página de Steam, notas de prensa y guías) se deducen cinco capas. Las he reimplementado todas:

| Sistema del original | Cómo está implementado aquí |
|---|---|
| **Bucle infinito**: un slot car da vueltas y cada vuelta puntúa | Simulación por eventos sobre la longitud del circuito (`advance()` recorre la pista y dispara ranuras/vueltas; soporta varias vueltas por frame sin perder eventos) |
| **Cartas** (draft, sinergias, se "disparan") | **60 cartas** (46 cartas + 14 reliquias) con `stats(lvl)` (modificadores pasivos) + hooks `onLap` / `onGate` / `onStageStart` |
| **Puertas** en ranuras del circuito, el **orden importa** | **34 puertas**; se disparan en el orden físico de la pista. El multiplicador se aplica al instante ⇒ una multiplicadora al principio del circuito vale mucho más que al final |
| **Charms / reliquias** | Capa propia: **14 reliquias** con efectos únicos (máx. 3 a la vez), se compran en la tienda y se muestran en su pestaña |
| **Meta creciente por ronda** | Estructura **tipo Balatro**: cada *ante* tiene 3 ciegas (pequeña ×0.8, grande ×1.0, **jefe** ×1.4) sobre una base `170 · 2.8^(ante-1)`; cada ciega superada abre la tienda + carta gratis. La run **se gana** al superar el jefe del **ante 8** (y luego hay modo sin fin) |
| **Coches y circuitos con identidad** | 9 coches con passivas propias y 15 circuitos con rasgos (velocidad, puntuación, oro, combustible, desgaste, potencia de puertas) |

### Dos recursos que crean la tensión (mi versión)
- **Combustible = vueltas**: desde la v6 el depósito es un número pequeño y se lee como «vueltas que te quedan»: **10 en la ciega pequeña, 12 en la grande y 14 en el jefe** (+ las que compres). Es el reloj de cada ciega: si se vacía antes de llegar a la meta, la run termina.
- **Desgaste**: sube por vuelta, **×1.09 por cada ante**, y crece con la velocidad (`(v/v0)^0.8`). La puntuación escala con la velocidad (`(v/v0)^0.5`, con tope de 2400): correr más da más puntos por vuelta —que es lo que necesitas para no gastar vueltas— pero te acerca al desgaste.
- Si el combustible llega a 0 **o** el desgaste a 100 → fin de la run.

## 2. Contenido

- **15 circuitos**: Óvalo Solar, Autódromo Largo, Ocho Cruzado, Infinito, Trébol Dorado, Corazón de Metal, Estrella Rota, Lazo, Gema Pentagonal, Ciclón, Cacahuete, Doble Círculo, **Reloj de Arena, Flor de Seis y Nudo** (6–8 ranuras cada uno, con rasgos distintos). Se eligen en un menú con miniatura vectorial de cada trazado.
- **9 coches**: Escarabajo, Cometa, Camión Cisterna, Espectro, Rayo, Dado Cargado, **Tractor, Cohete y Alquimista**.
- **34 puertas**: puntos, multiplicadora, dorada, turbo, repostaje, taller, fantasma, suerte, cadena, eco, derrape, riesgo, interés, hito, ciclón, conversora, freno, vacío, rebote, tormenta, ladrona, banco + **comodín, reflejo, ancla, imán, hiper, tributo, prisma, anillo, sifón, dado, onda, faro y espejo**.
- **60 cartas**: 46 cartas normales (4 tipos, 3 rarezas, hasta nivel 5) + **14 reliquias** únicas.
- **18 combinaciones de pista** con colección persistente y pistas visibles aunque no las hayas descubierto.
- **3 tipos de ciega** por ante y **14 jefes** con reglas propias (Óxido, Recaudador, Apagón, Sequía Total, El Contador, El Muro, El Gemelo, El Sifón, Caos, Coro Vacío, Canícula, Letargo, El Avaro y **El Arquitecto**).
- **12 modificadores de ambiente** que pueden caer en las *ciegas grandes* **desde el ante 1** (Viento, Ola de calor, Sequía, Fiebre, Avaricia, Meta exigente, Niebla, Lluvia, Gravedad, Premio, Etapa limpia y **Asfalto suelto**).
- **15 logros** persistentes con aviso en partida (incluye cazajefes y **Leyenda de la pista** por ganar la run).
- **Taller de boxes**: +1 vuelta de combustible en todas las ciegas, para siempre (hasta 8), la compra que convierte oro en margen. Los niveles de puerta llegan hasta **10**.
- **3 kits iniciales** a elegir antes de salir: *clásico* (2×Puntos + Multiplicadora), *turbo* (Puntos + Turbo + Multiplicadora) y *comercio* (2×Puntos + Dorada).
- **Colección limitada a 12 cartas** con **venta** (recuperas el 35 % del precio × nivel) para que la build sea una decisión y no un sumatorio infinito.
- **Tienda** entre etapas: *draft* de 3 cartas gratis, reliquia en venta, 3 puertas, mejoras de cartas y de puertas, re-roll y "saltar carta".
- **Legado** persistente con 16 desbloqueos (4 circuitos, 4 coches, 6 perks…), récord, colección de combos y logros guardados en `localStorage`.
- Sonido sintetizado con WebAudio (se puede apagar), pausa y velocidades **x1 / x2 / x4**.

## 3. Cómo se juega

1. El coche acelera solo: cada vuelta suma **puntos** y **oro**.
2. Haz clic en una **puerta** del panel y luego en una **ranura** (del panel o directamente sobre el circuito). Se dispara cada vez que el coche pasa por ella, en orden de pista.
3. Vigila combustible y desgaste. Al superar la **meta de la etapa** se abre la tienda.
4. La meta crece ×1.58 por etapa: necesitas multiplicar tu puntuación (cartas), tu velocidad y el orden de tus puertas para seguir.

Atajos: `Espacio` pausa · `1` `2` `4` velocidad · `A` coloca todas las puertas · `Esc` cierra el diálogo. Clic en una ranura ocupada la retira. En móvil el panel se abre con el botón ☰ y la pista se gira 90° para aprovechar la pantalla vertical.

## 4. Estructura del proyecto

```
TheLoopler.html          ← juego completo en un solo archivo (generado)
LEEME.md                 ← puerta de entrada a la documentación
docs/
  MANUAL.md              ← manual del jugador (modos, contenido, controles)
  TECNICO.md             ← este documento (38 capítulos)
  INSPIRACION.md         ← qué es ingeniería inversa y qué es homenaje
  INFORME-EXPLORACION-v32.md ← qué salió al jugar los 6 modos
  capturas/              ← capturas vigentes (comprimidas)
  desarrollo/            ← análisis, betas y arte (histórico, con índice)
loopler-html/
  src/core.js            ← motor de simulación puro (sin DOM, testeable en Node)
  src/ui.js              ← render en canvas, HUD, tienda, entrada
  src/style.css          ← tema visual
  src/template.html      ← plantilla con huecos /*__CSS__*/ …
  build.py               ← incrusta todo y genera ../TheLoopler.html
  test/balance.js        ← simulador de balance con "jugador" automático
  test/ui-smoke.js       ← smoke test del HTML real con jsdom
  test/v32.js            ← suite de la v32 (modos, clima, guardado, Nyx…)
  test/shot32.js         ← regenera las capturas de docs/capturas/
  test/shot*.js          ← capturas con Chromium headless
jugar-local/             ← paquete repartible (HTML + MANUAL.md + lanzadores + servir.py)
```

Recompilar tras editar `src/`:

```bash
python3 loopler-html/build.py
node loopler-html/test/balance.js     # balance: etapa media alcanzada, duración
node loopler-html/test/ui-smoke.js    # errores de runtime del HTML completo
```

## 5. Balance (medido, no a ojo)

Con un jugador automático simple (draft aleatorio + compra de puertas) y 84 runs simuladas:

- ciega media alcanzada: **~27** = **ante ~9** (mejor run: ante ~14)
- duración media de run a x1: **6–15 min**
- 0 errores de runtime en el smoke test (jsdom) y en Chromium real

Todos los números viven en `CFG` (`src/core.js`): `goalBase`, `goalGrowth`, `baseSpeed`, `fuelPerLap`, `wearPerLap`, exponentes de velocidad… Cambiar uno y volver a lanzar `test/balance.js` da la nueva curva en segundos.

## 6. Nota legal

Proyecto fan, sin ánimo de lucro y sin afiliación con Mheep ni Zero Percent. *The Loopler* es una marca de sus autores; este archivo es una obra independiente que solo comparte la idea de juego. Si eres el autor y quieres que se retire, se retira.

---

## 7. v2 — Capa de adicción (investigación aplicada)

Se investigó qué hace adictivos a *Balatro*, *Ultrapool*, *Megabonk* y al género, y se tradujo a mecánicas concretas. El análisis completo está en [`desarrollo/DESIGN-adiccion.md`](desarrollo/DESIGN-adiccion.md); el resumen de lo implementado:

| Factor del género | Implementación |
|---|---|
| **Patrones tipo póker** | **10 combinaciones de pista** evaluadas sobre la secuencia de puertas de cada vuelta (Doblete, Trío, Sándwich, Escalera, Escalera Real, Doble Filo, Cosecha, Cadena Rota, Eco Perfecto, Turbina). Se acumulan entre sí y se **descubren** (panel de colección 10/10) |
| **Vista previa de la mano** | Chip `MANO` siempre visible + pestaña *Ranuras*: ves qué combos activa tu colocación **antes** de que pase el coche |
| **Juice** | Screen shake proporcional, partículas en puertas/vueltas/jackpot, **escala de pitch** por puerta, marcador que rueda, banners de combo, flash de pantalla, barras que pulsan en estado crítico |
| **Recompensa variable** | **Súper Vuelta** (1,8%·suerte por vuelta): ×5 puntos y ×3 oro con fanfarria |
| **Troceado "uno más"** | **Hito de mitad de etapa**: banner + oro + combustible a mitad de meta |
| **Economía con tensión** | **Intereses** (+1 oro por cada 10 ahorrados, máx 8), **re-roll** de la tienda con coste creciente y **saltar carta** por +45 oro |
| **Metaprogresión** | **Legado** persistente → desbloquea 8 cosas (2 coches, 2 circuitos, 4 perks) con barra de progreso en menú y fin de run |
| **Near-miss y revancha** | Fin de run: "te faltaron N puntos", récord, legado ganado y botón **Revancha** con el mismo setup |
| **Momentos de récord** | Banner `¡NUEVO RÉCORD!` en el instante en que superas tu mejor puntuación |

Balance medido tras la v2 (84 runs automáticas): **etapa media ~20**, runs de **9–17 min**. La IA de prueba no optimiza el orden de las puertas, así que un jugador que componga combos llegará bastante más lejos —que es exactamente el objetivo.

---

## 8. v3 — Interfaz, rendimiento, partículas y responsive

La tanda pedida («mejor interfaz, sin lag, mucho más contenido, más partículas y que sea más responsive»).

**Interfaz**
- Menú nuevo: elección de circuito con **miniatura SVG** de cada trazado, coches con su pasiva, progreso de legado y rejilla de logros.
- Panel lateral con **5 pestañas** (Puertas · Ranuras · Cartas · Reliquias · Combos) y contador en cada una.
- Chip del **modificador de etapa** sobre la pista (clic para leer qué hace) y banner al empezar la etapa.
- Tienda rediseñada: draft, reliquia, puertas, mejoras y barra inferior fija con oro, re-roll y "siguiente etapa".
- Menú de **pausa** (continuar / ajustes / abandonar) y pantalla de **ajustes** (sonido, calidad gráfica, reducir movimiento).
- Fin de run con 10 métricas, logros desbloqueados, legado ganado, récord y **Revancha**.

**Rendimiento (medido: 60 FPS estables a 1440×900)**
- Fondo del canvas **pre-renderizado** en un canvas fuera de pantalla y reutilizado (solo se regenera al redimensionar).
- Pista cacheada como `Path2D` (con *fallback* si el navegador no lo soporta) en lugar de reconstruir la polilínea cada frame.
- **Pool de partículas** de tamaño fijo (320, reutilizadas en anillo, sin asignaciones por frame) y anillos de onda en un array acotado.
- `devicePixelRatio` **limitado** (2 / 1.5 / 1 según calidad) → menos píxeles que pintar en pantallas retina.
- HUD con **throttle a ~18 Hz** y escritura DOM solo si el valor cambió (`setTxt` con caché); las barras se mueven con `width` y la mano se repinta solo si cambia la clave.
- Panel: solo se repinta la pestaña activa y bajo demanda (no cada frame).
- Bucle con **pasos fijos de 1/60 s** y tope de iteraciones (a x4 no se pierden eventos ni se satura), y pausa automática si la pestaña no está visible.
- **Calidad automática**: si detecta menos de 44 FPS baja el pool de partículas.

**Partículas y juice**
- Chispas al disparar cada puerta (color de la puerta), anillo de onda, shake proporcional y nota del arpegio pentatónico.
- Monedas al ganar oro, confeti + *hit-stop* + flash en **Súper Vuelta**, aura dorada alrededor del coche mientras haya combos activos.
- Líneas de velocidad y halo cuando el coche pasa de 1,35× su velocidad base; estela de 18 puntos.
- Banner con el nombre de los combos de la vuelta y float con los puntos de esa vuelta.
- Banners de LOGRO y de RELIQUIA, toasts, barras que pulsan en estado crítico y `prefers-reduced-motion` respetado.

**Responsive**
- ≥980 px: panel lateral fijo. ≤980 px: panel convertido en **cajón** deslizante con botón ☰.
- ≤720 px: HUD en dos filas, tipografías con `clamp()`, barras que se reparten, tarjetas de tienda y draft en una columna, botones de 40 px de alto.
- Canvas con `ResizeObserver`, y **la pista gira 90° cuando la pantalla es vertical**, así en el móvil se ve grande y las ranuras se tocan con el dedo.
- `touch-action`, `env(safe-area-inset-*)` para el notch, sin zoom por doble toque y objetivos táctiles grandes. Verificado a 390×844 sin scroll horizontal.

---

## 9. v4 — Estructura Balatro: antes, ciegas y jefes

Petición: «hazlo más Balatro, que tengas una build, ciegas y tal, con bosses».

**Antes y ciegas**
- La run deja de ser una lista de etapas: cada **ante** tiene **3 ciegas** — *pequeña* (meta ×0.8), *grande* (×1.0) y **jefe** (×1.4) — con una base por ante de `170 · 4.6^(ante-1)`.
- **Pantalla de elección de ciega** antes de cada una (como Balatro): las 3 ciegas del ante a la vista con su meta, la actual marcada con `AHORA`, las ya superadas atenuadas y **el jefe revelado desde el principio** con su regla.
- Botón **Saltar ciega** (+oro inmediato) para las ciegas normales; los jefes no se pueden saltar.
- HUD nuevo: `ANTE n` + chip de ciega que se pone rojo y pulsa cuando hay jefe.

**13 jefes con reglas que rompen la build**
Óxido (no puedes reparar el desgaste) · El Recaudador (las puertas no dan oro) · Apagón (los combos no multiplican) · Sequía Total (nada repone combustible) · El Contador (potencia de puertas ×0.5) · El Muro (meta +40%, oro de cierre ×2) · El Gemelo (solo se disparan 4 ranuras) · El Sifón (−2 combustible por vuelta) · Caos (las puertas se barajan cada vuelta) · Coro Vacío (los fantasmas no puntúan) · Canícula (+70% desgaste) · Letargo (−30% velocidad) · El Avaro (sin intereses, meta +20%).
Todos se aplican en el núcleo (`fireSlot` / `doLap` / `computeStats`), no en la interfaz, así que la simulación y los tests los cubren.

**Build legible**
- Panel **«Tu build»** en la pantalla de ciega y en la tienda: multiplicador de combos, de puntuación, de oro, potencia de puertas, velocidad y desgaste/vuelta, más fichas de tus reliquias, tus mejores cartas y las puertas de nivel 3+.
- **Recompensa de jefe** al ganar uno: elige entre reliquia aleatoria, +2 niveles a una carta o una puerta nueva a nivel 2.
- La tienda enseña **la siguiente ciega** (y su regla si es jefe) para que compres con información.
- Ambiente de jefe en el canvas: viñeta roja pulsante + banner con la regla al empezar.

**Ajustes de rendimiento/UX de esta tanda**
- Los textos flotantes se dibujan en **espacio de pantalla** (antes escalaban con el zoom de la pista): tamaño estable y nunca se salen del canvas.
- Balance re-medido con las ciegas: 84 runs automáticas → **ante ~9 de media** (mejor ante ~14), 6–15 min por run, 12/12 muertes simuladas.

**Cómo jugar ahora**
1. Menú → eliges circuito y coche → **pantalla de ciega** → *Jugar ciega*.
2. Superas la meta → tienda (draft gratis + compras + build) → *Siguiente ciega*.
3. Cada 3 ciegas llega un **jefe**: lee su regla y adapta la build antes de entrar.

---

## 10. v5 — Balance, anti-rotura y early game más complejo

Petición: «toca números, balancea el juego para que sea más justo con baja probabilidad de romperlo, está muy roto que puedas chetarte de forma injusta, y haz el early game más complejo».

### 10.1 Primero, medir la rotura

El problema no era una opinión: hacía falta un jugador que **juegue bien**. Se añadió `test/exploit.js`, un bot «listo» que:

1. **Coloca** las puertas con *hill-climbing* sobre las ranuras de la pista (90 iteraciones por compra) para maximizar el valor de las combinaciones.
2. **Compra** lo que más puntúa en la tienda (draft, reliquia, puertas, subidas de nivel) y descarta el resto.
3. Juega la run entera y **cuenta victorias**.

Resultado con la v4: **una sola vuelta llegó a 54.000 millones de puntos** y el ante p90 era 15. Ahí no había juego, había una calculadora.

Las tres causas, por orden de gravedad:

| Capa | Qué pasaba | Arreglo |
|---|---|---|
| **Multiplicadores de etapa** | 11 sitios distintos hacían `run.stageMult += x` sin techo: el multiplicador de etapa crecía lineal y luego se multiplicaba por combos y velocidad | `addStageMult(run, d)` con **rendimiento decreciente**: `stageMult += d / (1 + max(0, stageMult-1)/4)` |
| **Combos multiplicativos** | 7 combos a la vez = **×87** (cada combo multiplicaba el anterior) | Los combos ya **no se multiplican entre sí**: se ordenan de mayor a menor y se **suman** con peso `0.6^i` → `1 + Σ (m_i − 1)·0.6^i` |
| **Colección sin tope** | La tienda dejaba acumular cartas para siempre (runs con 95–200 cartas): la potencia crecía sin límite | `CFG.cardMax = 12` + **venta de cartas** (`sellCard`: 35 % del precio × nivel) |

Ajustes de apoyo: **súper vuelta** de ×5 a **×3** (probabilidad 1,5 %, tope 6 % en vez de 3 %), `speedMax` 14 000 → **2400** y `speedExp` 0,6 → **0,5** (correr sigue pagando, pero con retorno decreciente).

### 10.2 Techo de run: victoria en el ante 8

Con las capas acotadas, lo único que limitaba era el muro exponencial infinito (las metas crecían para siempre). Se decidió darle **final**:

- `CFG.anteMax = 8`: superar el **jefe del ante 8** pone la run en fase `win`.
  - Pantalla de **«¡Run completada!»** con puntuación, antes, ciegas, jefes, vueltas, mejor combo, cartas, reliquias y legado.
  - Recompensa: **+40 ◈ de legado** y el logro **Leyenda de la pista** (ya son **15 logros**).
  - Botones **Menú**, **Nueva run** y **Seguir en modo sin fin**.
- **Modo sin fin** (`continueEndless`): la run continúa por el ante 9, 10, 11… sin techo de meta. El HUD pasa a `ANTE 9 ∞` (morado), la pantalla de ciega muestra un aviso morado *«Modo sin fin — ya no hay techo»* y todo sigue contando para el récord y el legado. Es el «juego de puntuación» para quien quiera exprimir la build, separado del objetivo principal.

`goalGrowth` se barrió de 2,2 a 3,8 y se quedó en **3,4** (ver la tabla de 10.4).

### 10.3 Early game más complejo (y más justo)

El early game era «elige carta, mira cómo corre». Ahora hay tres decisiones antes de la primera vuelta y presión constante:

- **Kits iniciales** (selector «Kit inicial» en el menú de setup):
  - *Clásico*: 2 puertas de Puntos + Multiplicadora (combo seguro desde la vuelta 1).
  - *Turbo*: Puntos + Turbo + Multiplicadora (arranca rápido, gasta más combustible).
  - *Comercio*: 2×Puntos + Dorada (más oro, menos pico: economía para comprar antes).
- **Presión de supervivencia creciente con el ante**: combustible por vuelta `×(1 + 0,11·(ante−1))`, desgaste por vuelta `×(1 + 0,09·(ante−1))`. Las primeras ciegas se juegan con margen; a partir del ante 5–6 el margen desaparece y hay que **comprar combustible y refrigeración** en vez de solo puntos.
- **Ambiente en la ciega grande desde el ante 1** (antes empezaba en el 2): desde la primera tienda ya hay que leer una regla que cambia la build.
- **Panel de presión** en la pantalla de ciega y en la tienda (`Presión del ante 3: combustible ×1.22 · desgaste ×1.18 — cada ante suma +11 % / +9 %`), para que el jugador **vea** por qué se le muere el motor y no se sienta castigado por sorpresa.
- **Colección limitada (12)** con contador `10/12`, botones **✕ para vender** en la tienda y las cartas del draft bloqueadas con la etiqueta *«colección llena»*: ahora hay que **elegir qué tirar**, que es la decisión que hace interesante el mid game.

### 10.4 Números finales

Barrido de `goalGrowth` con el jugador listo (54 runs por valor: 9 pares pista/coche × 6) y el jugador torpe:

| `goalGrowth` | Victorias (jugador listo) | Ante p50 / p90 | Peor vuelta |
|---|---|---|---|
| 3,0 | 87 % | 8 / 8 | 312 k |
| 3,2 | 72 % | 8 / 8 | 518 k |
| **3,4 (elegido)** | **57 %** | **8 / 8** | **369 k** |
| 3,6 | 50 % | 8 / 8 | 706 k |

- **Jugador listo**: **57–61 %** de victorias y p50 en el ante 8 (medido dos veces: 33/54 y 31/54) → se puede ganar, pero hay que jugar bien; el fallo se paga.
- **Jugador torpe** (`test/balance.js`, 108 runs): **21,9–22,4 etapas** de media (≈ ante 7,4), 8–11 muertes por cada 12 runs, 11–12 min por run.
- **Peor vuelta** de todo el barrido: **~0,7 M** de puntos, con un ratio pico/meta de **0,20** frente al jefe final (~1,25 M): ya **no existe la vuelta que revienta el juego** (en la v4 había vueltas de 54 000 M, ×43 000 la meta).
- Muertes típicas: combustible y desgaste en los antes **6–8**; quien llega al 8 con la build bien montada gana.

### 10.5 Qué se ve nuevo en pantalla

> **Nota de repositorio (v32):** los capítulos 7-38 citan capturas `test/vNN-*.png`. Esas imágenes **no se guardan** en el repositorio (155 archivos, 45 MB) porque se regeneran en segundos con los scripts `test/shot*.js`. Se conserva una **galería curada** en [`capturas/`](capturas/LEEME.md): las 10 capturas de la v32 más 10 hitos de versiones anteriores, comprimidas. Esta tabla se mantiene como guion de lo que hay que volver a capturar.

| Captura | Qué enseña |
|---|---|
| `test/v10-setup.png` | Menú con los 15 circuitos, coches y logros (0/15) |
| `test/v10-kit.png` | Selector de **kit inicial**: Clásico / Turbo / Comercio |
| `test/v10-blind.png` | HUD `ANTE 1/8`, jefe revelado y **panel de presión** del ante |
| `test/v10-win.png` | Pantalla **¡Run completada!** con resumen y los tres botones |
| `test/v10-shop.png` | Tienda con **Cartas 10/12**, botones **✕ (vender)** y presión del ante |
| `test/v10-endless.png` | Modo sin fin: HUD `ANTE 9 ∞` y aviso morado |

### 10.6 Tests de esta tanda

- `node test/exploit.js` (o `N=6 node test/exploit.js`): jugador listo, % de victorias, ante p50/p90/p99, peor vuelta y **ratio pico/meta**.
- `node test/balance.js`: jugador torpe, etapas medias y muertes.
- `node test/ui-smoke.js` (jsdom): además del recorrido completo, ahora prueba **colección llena** (`addCard` rechaza la 13.ª), **venta**, **victoria forzada en el ante 8**, pantalla `win`, botón *Seguir sin fin* y el aviso de modo sin fin. **0 errores.**
- `node test/shot13.js` (Chromium): las cinco capturas de la tabla anterior.

**Cómo se juega ahora (resumen de la v5)**
1. Menú → circuito, coche y **kit inicial** → pantalla de ciega (mira la presión del ante y el jefe) → *Jugar ciega*.
2. Supera la meta → tienda: draft, reliquia, puertas y **vende cartas si estás en 12/12** → *Siguiente ciega*.
3. Los antes 1–4 son de construir; del 5 en adelante hay que **repartir oro entre puntos y supervivencia**.
4. Jefe del **ante 8** → **victoria** (+40 ◈ legado y logro) → *Seguir sin fin* si quieres récord.

---

## 11. v6 — Lo que salió de jugar una run entera

Petición: «haz una run entera tú y analiza cosas a mejorar». El análisis completo está en [`desarrollo/ANALISIS-run-v5.md`](desarrollo/ANALISIS-run-v5.md) (con la tabla de las 24 ciegas, las 23 tiendas y los seis problemas encontrados). Esta sección es lo que se ha implementado después.

### 11.1 El diagnóstico en tres frases

1. **El muro era aritmético**: la meta crecía ×3,4 por ante y la build solo crecía ×2,2 → ×1,4, así que a partir del ante 6–7 la partida estaba perdida por matemáticas, no por jugar peor.
2. **El late game era mirar**: 9 de 24 ciegas pasaban de 30 s y sumaban el **85 % del tiempo** de la run; las 4 más largas, **601 s (56 %)**.
3. **La tienda y el combustible no existían**: 4 tiendas seguidas sin poder comprar nada, **46 % del oro sin gastar**, y el depósito nunca bajó de **78/100** en seis antes (con lo que media colección —Repostaje, Depósito, Cisterna, Tractor— era decorativa).

### 11.2 Cambios

**P1 · Ritmo**
- `goalGrowth` 3,4 → **2,8** (barrido de 2,4 a 3,4 medido).
- **Tope de vueltas por ciega**: 10 / 12 / 14 (pequeña / grande / jefe). Ya no hay ciegas de 38 vueltas.

**P2 · El combustible son las vueltas** (el cambio de fondo)
- El depósito base pasa de 100 a **10/12/14 vueltas por tipo de ciega** y cada vuelta gasta 1. El combustible es ahora el **reloj de la ciega** y se lee de un vistazo: `VUELTAS 7/12` en el HUD.
- **Reescalado todo el contenido de combustible** para que signifique algo: *Puerta de Repostaje* +1 vuelta por nivel (con usos limitados por nivel, para que no sea infinita), *Puerta Vacío* 0,5 vuelta/nivel, *Conversora* 0,4, *Postcombustión* 0,2 por vuelta, *Prima de Seguro* y *Tanque Sellado* +8 % / +6 % de vueltas por nivel, *Camión Cisterna* +30 %, *Tractor* +22 %, *Motor Eterno* −5 %.
- **Desgaste** por vuelta 0,85 → **3,0**: ahora es el segundo reloj (sube con la velocidad), el que te castiga por acelerar para gastar menos vueltas.
- **Hito de mitad de ciega**: +8 de combustible → **+1 vuelta**.

**P3 · Sumideros de oro**
- **Taller de boxes** (nuevo, en la tienda): **+1 vuelta** en todas las ciegas, para siempre; 8 compras como máximo y precio creciente (◈ 75, 140, 205…). Es oro convertido en margen: la decisión que faltaba en el late game.
- **Niveles de puerta 5 → 10** con coste cuadrático (`14 + 8·lvl + 5·(lvl−3)²`): 22, 30, 38, 51, 74, 107, 150, 203… El oro del final ya tiene dónde ir y el crecimiento no se agota.

**P4 · Build que cambia**
- Modificador nuevo **Asfalto suelto**: tus puertas se barajan de sitio al empezar la ciega (la secuencia perfecta de 7 combos deja de ser eterna).
- Jefe nuevo **El Arquitecto**: una puerta repetida justo después de sí misma rinde la mitad → obliga a alternar tipos.

**P5 · La interfaz explica la pared**
- **Panel «la pared»** en la pantalla de ciega: *Haces por vuelta · Necesitas por vuelta · Vueltas disponibles*, en verde si llegas y en rojo con el porcentaje que te falta si no. En la primera vuelta de la run muestra una estimación (no un falso «no llegas»).
- **HUD**: la barra de combustible pasa a ser `VUELTAS x/12`, y el panel de build añade la celda **Vueltas/ciega** y un texto de presión que ya habla de vueltas y desgaste, no de un depósito de 100.

### 11.3 Números de la v6 (medidos)

| Métrica | v5 | **v6** |
|---|---|---|
| Duración de la run (telemetría) | 17,7 min · 230 vueltas | **8,2 min · 103 vueltas** |
| Ciega media / máxima | 18,5 s / **192 s** | **20,4 s / 50 s** (25 s a x2, 12 s a x4) |
| Vueltas por ciega (media / máx.) | 6,0 / **38** | **4,3 / 11** |
| Oro ganado sin gastar | 46 % | **2 %** |
| Tiendas sin ninguna compra | 4 de 23 | **0 de 23** |
| Victorias del jugador listo (`N=6`) | 57–61 % | **52–57 %** (dos mediciones de 54 runs) |
| Jugador torpe | 22,4 etapas | **21,5 etapas**, 11/12 muertes |
| Peor vuelta / meta del jefe final | 0,20 | **0,57** (sin rotura) |
| Variedad de build | 7 combos congelados del ante 2 al 8 | El Arquitecto salió en **6 de 36 ciegas** y Asfalto suelto en **9** (medido en 12 runs): la secuencia fija ya no dura siempre |

La run de prueba terminó **ganando** (jefe del ante 8 con 7 vueltas y sobrepaso ×1,04), con el último tramo peleando contra el reloj de vueltas en lugar de mirando el coche.

### 11.4 Lo que queda pendiente (siguiente ronda, si apetece)

- **La velocidad como tercer recurso**: ahora mismo un jugador que nunca acelera no muere de desgaste. Subir `wearExp` o dar bonus de puntuación por velocidad más agresivos haría que acelerar fuera una decisión de verdad.
- **Reroll garantizado**: pagar el doble para asegurar una carta rara/legendaria (el tercer sumidero que quedó fuera).
- **Jefes que miren la build**: hoy cambian números; El Arquitecto es el primero que mira *qué puertas* tienes.

---

## 12. Jugar en local

El juego **ya es local**: un único archivo HTML, sin internet ni instalación.

- **La vía rápida:** descarga [`TheLoopler.html`](../TheLoopler.html) y haz **doble clic**. Se abre en tu navegador y se juega.
- **El paquete completo:** [`TheLoopler-local.zip`](../TheLoopler-local.zip) → descomprimir y doble clic:

| Archivo | Para qué |
|---|---|
| `TheLoopler.html` | El juego (un solo archivo, offline) |
| `index.html` | Copia con nombre de servidor, para publicarlo en cualquier hosting estático |
| `Jugar-Windows.bat` | Windows: abre el juego en el navegador por defecto |
| `jugar-mac.command` | macOS: lo mismo (doble clic) |
| `jugar-linux.sh` | Linux: lo mismo con `xdg-open` |
| `servir.py` | Servidor local en `http://localhost:8000` (por si tu navegador bloquea `file://`); `PORT=8080 python3 servir.py` para cambiar el puerto |
| `LEEME.md` | Controles, reglas en 20 segundos y cómo borrar el progreso |

- **Comprobado que funciona desde `file://` y desde `http://localhost`**: cero referencias externas (ni CDN, ni fuentes, ni imágenes), así que también funciona sin conexión y desde un pendrive.
- El **progreso** (récord, legado ◈, logros y combos) se guarda en el `localStorage` del navegador, por origen: si abres el archivo desde otra carpeta o navegador, verás otro progreso. Menú → **Borrar progreso** para empezar de cero.
- **Consejo de rendimiento:** pon la velocidad en **x2** o **x4**; a x1 las ciegas se hacen largas (el juego está pensado para x2 en adelante).

---

## 13. v7 — Aspecto «Balatro»

Petición: «currate más la apariencia, que sea más estilo Balatro».

No es un cambio de mecánicas: es una **capa de tema CSS** (`src/style.css`, bloque v7) más el redibujado del fondo del lienzo. La idea es copiar el lenguaje visual de Balatro sin usar ni un recurso externo (todo sigue siendo un archivo único offline):

**Paleta y mesa**
- Azul noche con focos de color (rojo, violeta, cian) en lugar del gris-azul plano; el lienzo del juego pasa a ser un **fieltro** con grano dibujado (900 puntos deterministas), rejilla fina, un foco cálido central y **viñeta**, para que la pista parezca una mesa de cartas.
- Tipografía **monoespaciada, mayúsculas y con tracking** para etiquetas, números y botones; titulares con sombra dura y un `html` como etiqueta girada en el logo.

**Objetos con volumen**
- Todo lo que se puede pulsar es una **carta pegatina**: borde negro de 2–3 px, sombra dura sin difuminar (`0 5px 0 #000`), esquinas redondeadas y un brillo diagonal encima.
- Al pasar el ratón, las cartas **se levantan y giran un grado**; los botones **se hunden** 4 px al pulsarlos (bisel de tragaperras).
- La carta elegida se marca con **doble anillo dorado** y halo, no con un borde fino.

**HUD y pantallas**
- HUD convertido en **plaquetas** con borde negro, filo de color por tipo (puntos en cian, oro en dorado, ciega en violeta) y sombra; el botón de velocidad activo es rojo Balatro.
- Barras: carril negro con sombra interior y relleno degradado brillante; la de meta en naranja→oro, la de vueltas en verde, la de desgaste en rojo.
- Los paneles de las pantallas (ciega, tienda, victoria) llevan **marco de 3 px, cinta de color arriba y pie dorado**, y la barra de la tienda pasa a ser un **pie de mesa opaco** que ya no tapa «Tu build».
- Ciegas como **etiquetas roseta**: la actual con anillo dorado, la superada apagada y la del jefe en granate.

**Detalles de acabado**
- Superposición de **scanlines + viñeta** sobre todo el juego (`body::after`, `mix-blend-mode:multiply`).
- Respeta `prefers-reduced-motion`: sin animaciones ni transiciones si el sistema lo pide.

**Verificado**: `test/ui-smoke.js` → **0 errores**; capturas nuevas `test/v12-setup.png`, `v12-blind.png`, `v12-run.png`, `v12-shop.png`, `v12-mobile.png`, `v12-mobile-blind.png`; móvil a 390×844 sin scroll horizontal.

---

## §14 · v8 — Dirección de arte: pixel retro + CRT + psicodelia sutil

Implementado a partir de la investigación sobre Balatro, Ultrapool y CloverPit (documento
completo en [`desarrollo/ART-DIRECTION-v8.md`](desarrollo/ART-DIRECTION-v8.md)).

**Cambios de juego/apariencia**
- **Píxel real**: el canvas se dibuja a 1/2 o 1/3 de resolución y se escala con
  `image-rendering: pixelated`. Ajuste → *Píxeles*: Nítido / Retro ×2 (por defecto) / Retro ×3.
  El texto interno del canvas sube de tamaño y pasa a monoespaciada para seguir legible.
- **Partículas**: cuadradas en modo retro, con estela de motion-blur según velocidad.
- **Filtro CRT** en CSS puro (overlay `#crtfx`, 5 capas): remolino psicodélico muy lento y
  difuso, aberración cromática en los bordes, scanlines de 2 px, banda de refresco y
  viñeta/curvatura de tubo. Ajuste → *Filtro CRT*: Sin / Suave / Fuerte.
- **Pulso psicodélico** al encadenar 3+ combinaciones o cerrar una súper vuelta.
- **Fieltro de casino verde** (antes azul noche) con neón magenta, cian y ámbar, grano
  de 1.500 puntos y viñeta.
- **Juice retro**: los contadores al puntuar separan canales R/B en el pico, glow de
  fósforo en los números del HUD, bisel de píxel en plaquetas/cartas/botones y un
  parpadeo de tubo imperceptible (<4 %).
- **Arreglos de encaje**: la columna derecha ya no recorta etiquetas (`≥322 px` de ancho,
  `min-width:0`), y en móvil el pie de la tienda va a sangre completa en rejilla de 2
  columnas.
- Respeta `prefers-reduced-motion` (congela remolino y banda).

**Verificación**: `ui-smoke.js` 0 errores · `telemetry.js` termina en victoria (ante 8) ·
capturas `test/v8-track.png`, `test/v8-track-x3.png`, `test/v8-mobile.png`,
`test/px-run-hard.png` · móvil 390×844 sin scroll horizontal.

**Tamaño**: `TheLoopler.html` → 232.371 bytes.

---

## §15 · v9 — «Slot-Racing Oculto»: Nyx y motor ritual

Dirección de arte completa en [`desarrollo/ART-DIRECTION-v9-Nyx.md`](desarrollo/ART-DIRECTION-v9-Nyx.md). Decisiones: paleta **híbrida**
(fondo abisal + circuito verde fósforo + oro, rojo/morado reservados), Nyx **sólo** en
jefe/derrota/victoria, «batirla» = ciega de jefe con reglas (sin coche rival), audio
**completo** de 5 capas, circuito en píxel + Nyx vectorial.

**Nyx, la Piloto del Abismo** (`NYX` / `nyxMount` / `nyxDraw` / `nyxCard` en `ui.js`)
- Dibujada 100 % con Canvas 2D (290×205, DPR-aware): casco angular, cuernos asimétricos,
  visor-ranura, ojos triangulares con `shadowBlur`, sonrisa de píxeles, dorsal «13», aura
  morada con dithering y líneas de velocidad rojas.
- Estados: `neutral`, `taunt` (tarjeta de desafío), `punish` (derrota), `win` (victoria),
  `defeat` (reservado). Tarjeta con borde negro de 4 px, sombra sólida y `rotate(-1.2deg)`;
  nunca supera 660 px de ancho ni el ~35 % de la pantalla.
- `prefers-reduced-motion` → un único fotograma estático.

**Motor ritual** (`MUS` en `ui.js`)
- 5 capas procedurales sobre el `AudioContext` existente, con bus propio + compresor:
  motor (3 sierras 55/55,4/41,2 Hz con paso bajo barrido por LFO), bajo de 16 pasos,
  arpegio de cuadradas con delay, kick + hi-hat de ruido, drone de Nyx en jefes.
- 124 BPM (132 en jefe), frigia dominante en La, planificador con *lookahead*.
- Intensidad 0–1 = combos + exceso de velocidad + combustible bajo (mínimo 0,64 en jefe);
  `musicUpdate()` a 10 Hz. Sólo arranca tras un gesto del usuario.
- Ajustes nuevos: **Música** sí/no y **Volumen** bajo/medio/alto (persistidos).

**Paleta y circuito**
- Fieltro → abismo azul-negro `#08120f→#070b14→#0c0918` con brotes verde/violeta.
- Circuito con doble filo de fósforo (`rgba(57,255,136,.30)` y junta interior al 34 %),
  asfalto `#0a1013`, contorno negro 41 px y sombra 50 px. Cada circuito conserva su acento.
- CSS: vars v9 (oro `#ffc400`, fósforo `#39ff88`, rojo `#ff003c`, morado `#8a00ff`).

**Hook de pruebas**: `window.__L.boss()` salta a la ciega de jefe usando el flujo real del
juego (útil para capturas y QA).

**Verificación**: `ui-smoke.js` 0 errores · capturas `test/v9-nyx.png`,
`test/v9-nyx-mobile.png`, `test/v9-track.png` (0 errores de página) · `telemetry.js` es
estocástico: en la muestra de esta fase, 2 victorias (1,41 M y 1,33 M) y muertes en ante
7–8, misma distribución que antes de la v9.

**Tamaño**: `TheLoopler.html` → 255.959 bytes.

---

## §16 · v10 — Nyx protagonista

Nyx deja de ser una tarjeta secundaria y pasa a estar presente en toda la estructura del
jefe. Todo sigue siendo Canvas 2D puro, sin assets.

**Sistema de lienzos**
- `NYX.list`: registro de lienzos con **un único `requestAnimationFrame`** que repinta todos
  (se apaga solo cuando no queda ninguno). Variantes: `hero` (360×250, tarjeta e intro),
  `full` (290×205), `mini` (112×112, tienda) y `eyes` (76×76, vigía).
- Fundido de bordes con `mask-image` radial: la figura flota, no hay rectángulo de canvas.
- Estados: `taunt`, `punish`, `hurt`, `win`, `neutral`, `defeat` + glitch horizontal en
  castigo y sonrisa de píxeles intermitente en provocación.

**Dónde aparece ahora**
1. **Tarjeta heroica** en la ciega de jefe: etiqueta de ante, título «DESAFÍO DE NYX»,
   insignia de estado, **burbuja de diálogo** con frase aleatoria, nombre con aberración
   cromática, regla del jefe, meta en placa dorada y veredicto.
2. **Entrada cinematográfica** al pulsar «Jugar ciega» en un jefe: panel a pantalla completa,
   deslizamiento lateral, riser de audio y *skip* al tocar; 2,1 s, instantánea con
   `prefers-reduced-motion`.
3. **Vigía en carrera**: durante la ciega de jefe, abajo a la izquierda, sus ojos rojos
   (canvas `eyes`) con una frase que cambia según lo que pasa (combos, combustible bajo,
   desgaste alto, vueltas). Una frase cada ~7 s como máximo.
4. **Tienda**: si la siguiente ciega es un jefe, tira de cameo con retrato `mini` y provocación.
5. **Derrota / victoria**: veredicto a placa — «TE QUEDAS EN EL GARAJE» / «PASA. POR AHORA.»
6. **Borde rojo latiendo** en los bordes de la pantalla mientras corre una ciega de jefe.

**Bancos de frases**: `NYX_LINES` (18 frases en 5 registros: provocación, combo, daño,
castigo, victoria).

**Verificación**: `ui-smoke.js` 0 errores · capturas `test/v10-hero.png`,
`test/v10-hero-mobile.png`, `test/v10-intro.png`, `test/v10-watcher.png`,
`test/v10-dead.png`, `test/v10-shop-cameo.png` (0 errores de página en todas) · aviso de
pausa y HUD intactos en móvil 390×844.

**Tamaño**: `TheLoopler.html` → ver §17.

**Tamaño**: `TheLoopler.html` → 276.484 bytes.

---

## §17 · v11 — «Motor ácido de Nyx» (audio, reescritura)

El motor de la v9 se sustituye por un **secuenciador ácido de 16 pasos** siguiendo la spec de
Dark Psy-Trance / Acid Techno. Sigue sin haber ni un solo archivo de audio.

**Los tres pilares**
1. **Motor** (`playKick`): kick 4×4 con el truco del punch — seno de 150 Hz (165 en jefe)
   que cae a 0,01 Hz en 100 ms — más un click de 900 Hz para que se oiga en altavoz de móvil.
2. **Ácido** (`playBass`): bajo TB-303. Patrón de 16 pasos en MIDI (`[33,33,45,33,null,33,36,
   …]`, 33 = A1), sierra rasgada → paso bajo con **Q 10→20** y **envolvente de filtro**
   (3.000 Hz en acentos / 1.000 Hz normal → base 400/100) que produce el *squelch*.
   Detune por acento (−4/+6 cents).
3. **Abismo** (`drone`): trío desafinado en E1 (41,2 Hz ±7 cents + 58,27 Hz) en onda cuadrada,
   paso bajo barrido por un LFO de 0,2 Hz (0,34 en jefe): respira siempre, muy bajo.

**Dinámica en tiempo real** (`musicUpdate`, 10 Hz)
| Fuente | Efecto |
|---|---|
| Combos + multiplicador + exceso de velocidad | `acid` 0→1: abre el filtro y el Q sube de 10 a 16 |
| `acid > 0,62` (≈ combo x11) | **la sierra del bajo pasa a cuadrada** |
| Combustible < 34 % | **+6 BPM** y sube la densidad |
| Desgaste > 70 | +2 BPM |
| Ciega de Nyx | **155 BPM**, Q 20, +25 % de corte, drone a 0,34 Hz y *riser* de entrada |
| Base | 135 BPM, Q 10, sierra |

**Extras**: compresor en el bus, lectura en vivo en Ajustes («135 BPM · sierra · Q 10 · NYX»),
hook `__L.audio()` para QA. La arpegio (cuadradas con delay) y el hi-hat de ruido entran por
intensidad, como en v9.

**Verificación medida en Chromium** (`test/v11-audio.png`): base `135 BPM · sierra · Q 10 ·
acid 0` → combo x11 `136 BPM · cuadrada · Q 14 · acid 0,63` → ciega de Nyx `~155 BPM · Q 20 ·
boss true`. `ui-smoke.js` 0 errores; 0 errores de página.

---

## §18 · v12 — Las puertas son comodines (rediseño de comprensión)

Problema detectado por el jugador: *«tienes un límite para poner y puedes comprar infinitas»*.
Antes existían **dos listas** (puertas compradas e inventario aparte de ranuras), así que
comprar de más no servía para nada y no se entendía qué hacía cada cosa. Ahora hay **una sola
regla**: cada puerta es un comodín y ocupa una ranura del circuito.

**Reglas nuevas (core.js)**
- `gateCapacity(run)` = número de ranuras del circuito (6–8 según pista).
- Comprar una puerta exige **ranura libre**: `canBuyGate()` devuelve `{ok, why}` con
  `'ranuras'` u `'oro'` para poder explicarlo en la interfaz. `buyGate()` ya no compra de más.
- **Vender** (`sellGate`): devuelve `60 %` del precio base +25 % por nivel y libera la ranura.
- Las puertas compradas **se colocan solas** en la primera ranura libre: no hay inventario
  fantasma. Se pueden **intercambiar de ranura** (el orden decide las cadenas de combos).
- Si una recompensa te da una puerta sin ranura libre, se convierte en **+1 nivel** a tu
  puerta más floja en lugar de perderse.
- La mejora de nivel (▲) sigue igual, con su curva de precio.

**Interfaz**
- Pestaña Puertas → tarjeta **RANURAS DE PUERTA n/max** con las ranuras numeradas: las vacías
  en rayado con la etiqueta «libre», las llenas con icono, nombre y nivel. Pulsar una y luego
  otra las intercambia; también desde el propio circuito (clic en dos ranuras).
- Lista **Mejorar o vender** con ▲ y ✕ (con el oro que recuperas en el tooltip).
- Tienda: «PUERTAS EN VENTA · RANURAS 6/6 — lleno: vende una para hacer hueco» y las ofertas
  se marcan **«sin ranura»** y no se pueden comprar (te llevan a la pestaña Puertas).
- Aviso inferior actualizado y contador de ranuras en la pantalla de ciega.

**Onboarding**
- Pantalla de inicio: tarjeta de **3 pasos** («el coche corre solo» / «tus puertas son
  comodines: 1 puerta = 1 ranura» / «llega a la meta antes de romperte») con botón a la ayuda.
- Nueva pantalla **«Cómo se juega · en 30 segundos»** (botón `?` del HUD): cuatro pasos con
  las ranuras que tienes ahora mismo y los atajos explicados en línea.

**Balance**: sin cambios medibles. `balance.js` → etapa media **21,45** (antes 21,51) y
`exploit.js` → 39 % de victorias. Tiene sentido: el jugador ya estaba limitado por ranuras; lo
que sobraba era la ilusión de poder acumular.

**Capturas**: `test/v12-puertas.png`, `test/v12-tienda.png`, `test/v12-help.png`,
`test/v12-mobile.png` (390×844, `scrollWidth 390`, 0 errores).

## §19 · v13 — Nyx «waifu» creepy: sprites, emociones e historia

Pedido del jugador: *«haz que Nyx sea más "waifu" estilo Demon Shot con animaciones rápidas y
detalladas… atractiva y creepy, estilo Evelynn de LoL… personalidad más desarrollada y una
historia, con varios sprites de ella al decirte lo que sea reflejando sus emociones»*.

Se reescribió por completo el **pintor** de Nyx (`src/ui.js`, bloque `NYX`). Sigue siendo
**Canvas 2D puro** (cero imágenes, cero red) y **sigue siendo la antagonista**: aparece en la
tarjeta de jefe, en la cinemática de entrada, en un vigía discreto durante la ciega y en las
pantallas de muerte/victoria. **Nunca tapa el circuito ni las barras.**

**El personaje (de armadura a cara)**
- Cara pálida con mentón afilado, orejas puntiagudas, pómulos sombreados y venas violetas.
- **Ojos de depredadora**: cuenca oscura, iris rojo con degradado radial, **pupila vertical**
  de demonio, brillo húmedo, línea de pestañas gruesa y pestañas exteriores.
- Melena de cable con **volumen real** (masa trasera + flequillo barrido + dos mechones que
  enmarcan la cara) y dos **cuernos asimétricos** con filo rojo/violeta.
- Traje de piloto: escote en V, cordones, **gargantilla** con gema, núcleo rojo en el pecho y
  placa «13» en el hombro.
- Dos **látigos (lashers)** con física de resorte detrás del cuerpo, aura pulsante, partículas
  y líneas de velocidad rojas.
- Todo animado: respiración, balanceo de melena, giro de cabeza con muelle, **parpadeo de
  90 ms**, boca sincronizada al hablar y glitch horizontal cuando está furiosa.

**Nueve expresiones (`NYX_EXPR`)** — cada frase lleva la suya (`{t, e}`):

| expresión | qué hace |
|---|---|
| `neutral` | ojos abiertos, boca mínima, rubor bajo |
| `taunt` | medio ojo cerrado, sonrisa torcida con colmillo |
| `laugh` | ojos en arco, boca abierta, rubor alto |
| `angry` | ojos estrechos, dientes apretados, glitch rojo |
| `hurt` | ojos muy abiertos, boca abierta, cabeza ladeada |
| `shock` | ojos redondos, cejas arriba, boca abierta |
| `wink` | un ojo cerrado en arco, guiño con rubor máximo |
| `smug` | sonrisa de superioridad, mirada entornada |
| `dead` | gris, ojos en X, grieta en la cara, visor apagado |

**Frases por contexto** (`NYX_LINES`, 27 en total, todas con emoción asignada): `taunt` (8),
`combo` (5), `hurt` (4), `punish` (4), `win` (4), `hello` (2). `nyxSay(texto, emoción)` cambia
el lienzo en el acto y sincroniza la boca; `nyxReact(kind, run)` decide cuándo hablar (freno de
7 s, se ceba si llevas poco combustible o mucho desgaste).

**Historia y ficha (`NYX_LORE`)** — botón **«¿quién es?»** en la tarjeta de jefe y **«Ficha de
Nyx ▸»** en la pantalla de ayuda: retrato grande, lema *«Corres en mi circuito. Yo cobro el
peaje.»*, cuatro párrafos (garaje 13, la apuesta perdida, la colección de motores, sus reglas) y
ficha de seis filas (apodo, dorsal 13, circuito, motor «se lo cambia a los rivales», debilidad
«que la miren a los ojos», lo que quiere). El botón **«Que hable ▸»** suelta frases al azar para
ver las expresiones en vivo.

**Dónde aparece ahora**
- **Tarjeta de jefe**: `nyxCard(state, boss, goal, ante)` con retrato de 360×270 y bocadillo.
- **Cinemática de entrada** al jefe (`nyxIntro`, 2,4 s, saltable con clic, se desactiva con
  movimiento reducido).
- **Vigía de pista** (`nyxWatcherMount`): ojos en una visera de 104×62 en la esquina, con
  borde rojo latiendo en el HUD (`bossrun`).
- **Cameo en la tienda** cuando lo siguiente es un jefe.
- **Castigo y victoria**: `nyxCard('punish')` con «TE QUEDAS EN EL GARAJE» y `nyxCard('win')`
  con «PASA. POR AHORA.» y la cara rota. Cada una con su propio texto de cierre.

**Accesibilidad y rendimiento**
- `prefers-reduced-motion` → sin rAF, un solo fotograma estático, sin cinemática y sin glitch.
- Un único `requestAnimationFrame` para todos los lienzos montados; se apaga al desmontar.
- Lienzos: `full` 290×205, `hero` 360×270, `big` 420×320, `mini` 112, `eyes` 104×62.

**Verificación**: build **313.253 B**; `ui-smoke` **0 errores**; `balance.js` etapa media
**21,38**; `exploit.js` 8 de ante (mismo techo); móvil 390×844 con `scrollWidth 390`.
Capturas: `test/v13-boss.png`, `v13-boss-mobile.png`, `v13-intro.png`, `v13-watch.png`,
`v13-who.png`, `v13-who-mobile.png`, `v13-who-talk.png`, `v13-dead.png`, `v13-win.png`,
`v13-shop.png`, `v13-emociones.png` (las nueve caras).

## §20 · v14 — Nyx TRON: casco de pulso, visor y cara del demonio

Pedido del jugador con dos conceptos de arte: *«hazlo más estilo TRON, como estos conceptos»*.
Los conceptos marcaban dos estados del mismo personaje: **casco cerrado** (visor de malla con
un electrocardiograma ámbar haciendo de ojos y una sonrisa de matriz de puntos) y **casco
echado atrás** (cara de waifu con pelo rosa, heterocromía y colmillos). Se reescribió el pintor
entero (`nyxPaint` + `visorMouth` en `src/ui.js`) alrededor de esa dualidad.

**Regla de lectura (biblia de arte)**
- **Visor CERRADO = máquina.** Furiosa (`angry`/castigo), caída (`dead`) y el vigía de pista.
  El pulso se vuelve **rojo y dentado** cuando se cabrea; **plano y gris con grietas** cuando
  la bates.
- **Visor LEVANTADO = demonio.** El resto de expresiones enseña la cara: pelo rosa, orejas
  puntiagudas, **ojo izquierdo en espiral hipnótica** (gira; gira rápido si está en shock) y
  **ojo derecho rosa con pupila de estrella**, colmillos siempre asomando.
- **Cinemática de jefe**: entra con el visor cerrado y el pulso latiendo; a los ~1,1 s el casco
  se levanta solo y aparece la cara sonriendo. Con movimiento reducido se queda en fotograma
  fijo con la cara visible.

**Piezas nuevas del pintor**
- `visorMouth(expr, talking, k)`: boca de **matriz de 4×7 puntos** con patrón por expresión
  (sonrisa, mueca, O de shock, dientes apretados, plano si está muerta) y altura que oscila
  mientras habla. El parpadeo de 90 ms aquí es un **corte del pulso**, no un párpado.
- Casco con **orejas de gata** con filo rojo, trim de circuito y mentonera; en modo «arriba» se
  convierte en gorra ladeada (rotación −0,22 rad) apoyada en el flequillo.
- **Cuernos de carnero segmentados** (trazo cónico con anillos) por fuera de la melena.
- Melena rosa en tres tonos con puntas, flequillo en zigzag y mechones laterales.
- Traje negro con **líneas de circuito rojas** con glow, anillos violeta en las hombreras,
  cuello alto con cremallera y núcleo rojo en el pecho.
- Dos **cintas de luz TRON** ondulando detrás de los hombros (sustituyen a los látigos de v13).
- Paleta muerta: todo se desatura a gris-malva y el visor queda en ámbar apagado.

**Lore y ficha actualizados**: el segundo párrafo ahora cuenta el casco («el visor dibuja su
pulso en ámbar y su risa en puntos de luz… sólo se lo levanta cuando quiere que veas lo que hay
debajo») y la ficha gana la fila **CASCO · visor de pulso: ámbar si se aburre, rojo si se
cabrea**. Frases nuevas: «El visor no me tapa a mí. Te protege a ti de verme.» y «Casco arriba,
dientes fuera. Empieza la función.»

**Verificación**: build **318.569 B**; `ui-smoke` 0 errores; `balance.js` etapa media
**21,70** (rango normal); móvil 390 px sin desbordamiento; 0 errores de consola en todas las
capturas: `test/v14-emociones.png` (las 9 caras), `v14-variantes.png` (mini / visor / hero),
`v14-boss.png`, `v14-intro.png` (revelado del casco), `v14-watch.png` (vigía de visor),
`v14-who.png`, `v14-who-talk.png`, `v14-dead.png` (castigo con pulso rojo), `v14-win.png`
(plano + grietas), `v14-shop.png`, `v14-boss-mobile.png`, `v14-who-mobile.png`.

## §21 · v15 — La cara es el visor (cuerpo del concepto 1 + cara del concepto 2)

Veredicto del jugador sobre los dos conceptos: *«el cuerpo del modelo 1 me gusta más que el del
modelo 2, pero la cara del modelo 2 me gusta más que la del modelo 1»*. Así que el aspecto
**por defecto** de Nyx pasa a ser el **visor cerrado** (electrocardiograma + matriz de puntos)
sobre el **cuerpo del concepto 1**, y la cara anime queda reservada a un único sitio.

**Cambios**
- `faceMode` nuevo en `nyxPaint`: la cara sin visor **sólo se monta en la ficha de personaje**
  (`nyxMount(..., { face: true })`). En el resto de contextos (tarjeta de jefe, cinemática,
  vigía, tienda, castigo, victoria) la cara es el visor. La ficha gana la fila
  **SIN VISOR · sólo en esta ficha: nadie aguanta esa mirada dos veces**.
- **Pulso con carácter por expresión** (`WV` en el pintor): neutral pulso doble tranquilo,
  taunt pulso alto, laugh ondas rapidas, angry rojo dentado, hurt temblor con ruido, shock
  picos enormes, wink = **un ojo plano y el otro con pico** (guiño en electro), smug sine lenta,
  dead plano gris. El parpadeo sigue siendo un corte de 90 ms del pulso.
- **Cuerpo del concepto 1**: trama de **fibra de carbono** en el peto, **piping violeta** en los
  costados y **mano enguantada saludando** (antebrazo, palma, cinco dedos con nudillos violeta)
  que se mueve al hablar; aparece en todas las variantes salvo mini y vigía.
- **Cinemática de arranque**: el visor entra **apagado (plano)**, chisporrotea 0,6 s y entonces
  enciende el pulso y la sonrisa de puntos. Ya no se levanta el casco: eso ahora es el secreto
  de la ficha.
- Sin piel ni orejas asomando bajo el casco cerrado y cuello de traje en modo visor.
- Bug cazado de paso: `nyxMount` metía `opts` como **segundo elemento** del `push`, así que
  `face`/`intro` nunca llegaban al pintor (la ficha salía con visor y la cinemática sin
  arranque). Ahora los opts se fusionan en la entrada del lienzo.

**Verificación**: build 322214 B; `ui-smoke` 0 errores; `balance.js` etapa media 21,61;
móvil 390 px sin desbordamiento; 0 errores de consola. Capturas: `test/v14-emociones.png`
(las 9 caras de visor), `test/v15-cara.png` (la cara sin visor, sólo ficha),
`test/v14-boss.png`, `test/v14-intro.png` (arranque del visor), `test/v14-watch.png`,
`test/v14-who.png` (ficha con cara), `test/v14-dead.png`, `test/v14-win.png`,
`test/v14-shop.png` y las móviles.

## §20 · v15 — Música j-pop y limpieza de memoria

### 1. Música: de «motor ácido» a **j-pop de circuito**

El motor anterior era acid techno (bajo TB-303 frigio, arpegio frigio, drone). Sonaba
oscuro y repetitivo. Ahora el secuenciador es **j-pop**, con la misma tecnología
(16 pasos, Web Audio, cero ficheros):

- **Armonía**: «royal road» japonesa **IV–V–iii–vi** en Do (F–G–Em–Am), dos acordes por
  compás. En jefe cambia a **La menor (Am–F–G–E)**, sube a 162 BPM y oscurece el timbre.
- **Batería**: bombo 1 y 3 con síncopas (pasos 0, 6, 8, 14), **caja en 2 y 4** con un
  golpe fantasma al final del compás, charles de 8avos con acento abierto.
- **Bajo**: pulso de 8avos sobre la fundamental del acorde, con salto de octava como
  respiración (no el 303 con squelch).
- **Pad**: acorde de tres voces con **sidechain** (se agacha en cada bombo), filtro que
  se abre con la intensidad de la partida.
- **Campanillas** de 16avos sobre las notas del acorde (una octava arriba) y **hook
  pentatónico** con vibrato ligero que entra cuando la partida se calienta.
- **Capas por intensidad**: base (pad+bajo+batería) → +campanillas → +hook + charles
  abiertos. El jefe fuerza intensidad mínima 0,64.

`Ajustes → Ahora suena` muestra ahora `140 BPM · j-pop · brillo X%` (o `j-pop oscuro`
en jefe) mediante una única función `musicLabel()`.

**Prueba de audio real** (Playwright + ScriptProcessor capturando la salida maestra):
8,9 s de música → pico 0,167, RMS 0,019, tempo medido **139,7 BPM**, centroide
espectral **1.146 Hz**, reparto graves 21 % / medios 60 % / altos 9 %.
La muestra está en **`test/v15-jpop-preview.wav`**.

### 2. Memoria residual

| Fuga | Antes | Ahora |
|---|---|---|
| Eco del arpegio | cada nota creaba un `DelayNode` + realimentación que **nunca se desconectaba** (~9 bucles/s) | un solo envío compartido creado una vez |
| Drone | los osciladores parados se quedaban en `MUS.drone` | `droneStop()` los para, desconecta y vacía el array |
| Grafo de audio | `musicInit()` podía reconstruir el grafo entero | `musicBuild()` se ejecuta **una vez** (`MUS.built`) |
| Secuenciador | seguía agendando con la pestaña oculta | `document.hidden` / `ctx.state` → no agenda y reanuda limpio |
| Lienzos de Nyx | un canvas de un overlay cerrado seguía pintándose en cada frame | `nyxFrame()` suelta los que ya no están en el documento |
| Código muerto | `R.hexa`, `R.glowCache`, `R.qi`, `MUS.cutoff` | eliminados |

Medición: 12 ciclos de abrir/cerrar la tarjeta de jefe y la ficha + 12 s de música →
heap **2,3 MB → 2,8 MB** (antes crecía de forma continua con cada nota del arpegio).

### 3. Verificación

build **327.519 B** · `ui-smoke` **0 errores** · `balance.js` etapa media **21,20** ·
`exploit.js` sin cambios · 0 errores de consola en la captura de audio.
Capturas: `test/v15-audio-jpop.png`.

## §21 · v16 — El j-pop ahora tiene forma de canción

El motor de §20 sonaba a bucle infinito: los mismos 16 pasos repitiéndose. Ahora hay
**arreglo**: una canción de 8 compases que respira y que el jugador puede *oír* cambiar.

**Estructura (8 compases, ~14 s a 140 BPM)**

| compases | sección | qué suena |
|---|---|---|
| 0–1 | **intro** | pad + bajo + charles. Sin bombo ni caja: entrada limpia |
| 2–3 | **verso** | entra la batería completa y las campanillas |
| 4–7 | **estribillo** | + hook de la melodía, charles abiertos, shaker y stab de acordes |
| 4 (paso 0) | **choque** de plato al entrar el estribillo |
| 7 (2ª mitad) | **relleno** de caja en 8avos con velocidad creciente antes de volver al intro |

- **Melodía en dos frases**: `HOOK_A` (pregunta) y `HOOK_B` (respuesta que resuelve en la
  tónica) en los compases 6–7. Pentatónica de Do, así que encaja sobre F–G–Em–Am.
- **Conducción de voces** (`voicing()`): el pad elige la inversión más cercana al acorde
  anterior; antes todos los acordes sonaban en posición fundamental y saltaban.
- **Bajo** con quinta en los contratiempos (pasos 4 y 12) en vez de repetir la fundamental.
- **Stab** de acordes en contratiempo (pasos 3 y 11) con sierra, firma clásica de j-pop.
- **Jefe**: la progresión pasa a La menor y el último acorde es **Em** en vez de E mayor
  (el sol sostenido chocaba con el sol natural del hook).
- `Ajustes → Ahora suena` muestra también la **sección actual**: `141 BPM · j-pop ·
  estribillo · brillo 0%`.

**Medición del audio real** (20 s capturados del juego y alineados por compás):

| compás | sección | RMS | ataques |
|---|---|---|---|
| 0 | intro | 0,0135 | 9 |
| 2–6 | verso/estribillo | 0,0242–0,0247 | 5–7 |
| 7 | estribillo + relleno | 0,0182 | 8 |

Centroide espectral **1.146 → 1.931 Hz**, banda alta **9,1 % → 11,7 %** (más brillo, más
j-pop), tempo medido 139,7 BPM, pico 0,177.

**Escúchalo**: `test/v15-jpop-preview.wav` (12 s reales) y `test/v16-jpop-forma.png`
(forma de onda con las secciones marcadas). Sin errores de consola. `ui-smoke` 0 errores.

## §22 · v17 — Fuera el j-pop: **loop hipnótico estilo Balatro**

El jugador rechazó el j-pop: *«no me gusta la música, analiza la de Demon Shot para saber lo
que quiero, hazlo loop hipnótico al estilo Balatro»*.

### Análisis de las dos referencias

**Balatro (main theme)** — datos de Hooktheory y de los agregadores de BPM:
**Mi menor, 105 BPM**, género «dance/electronic, ambient/downtempo», acordes con **séptimas,
extensiones e inversiones**, **98 % diatónico**, **71 % notas del acorde**, síncopa suelta,
y una estructura que **no cambia de sección**: la hipnosis viene de la repetición y del
color, no de eventos nuevos.

**DEMON'S SHOT** (Aiobahn +81 feat. DEMONDICE, tema de *PUKEY GODDESS SHOT TRICK* — el
«Demon Shot» del encargo): electro con **pulso saltarín**, actitud canalla, descrito por
Avex como «melodía electro con un beat ligero y botando»; el propio productor viene del
electro-swing. Lo aprovechable aquí: **swing en los 16avos** y bajo con vaivén.

### Qué se ha implementado

Un **bucle de 4 compases (16 s a 105 BPM)** en Mi menor, `Em7 – Cmaj7 – Am7 – B7`, con:

- **Bajo de contrabajo** sincopado (pasos 0, 3, 6, 8, 11, 14) con quinta y octava.
- **Rhodes** con las cuatro voces del acorde en los contratiempos (pasos 4, 10, 14) y
  **conducción de voces** (inversión más cercana al acorde anterior).
- **Célula melódica de 4 notas** (`E–G–B`) que se repite en cada compás; el compás 4 cambia
  a una respuesta (`G–A–B`) y vuelve. Nunca hay un «hook nuevo».
- **Escobilla** en 2 y 4, bombo redondo (0, 6, 10), shaker a 8avos.
- **Cinta**: wow/flutter lento (detune de ±5 cents en todas las voces), **vinilo de fondo**
  y chasquidos aleatorios, más un paso bajo compartido que oscurece el bucle con la partida.
- **Swing de 16avos** (16 %) — el rebote de Demon's Shot sobre la calma de Balatro.
- **Capas** por intensidad en vez de secciones: 1) base · 2) + 4ª voz del acorde ·
  3) + célula una octava arriba y acorde sostenido. El **tempo casi no se mueve** (105 → 112
  en jefe): un bucle hipnótico no debe acelerarse.
- Jefe: misma rueda pero `Em7 – Cmaj7 – B7 – Em7`, el drone sube y la célula se dobla una
  octava abajo.

### Medición del audio real (22 s capturados)

| métrica | j-pop (§21) | loop hipnótico |
|---|---|---|
| tempo | 140 | **105** |
| autocorrelación a 1 compás | — | **0,70** (bucle muy marcado) |
| variación de RMS entre compases | — | **3,5 %** (nivel constante) |
| centroide espectral | 1.931 Hz | **978 Hz** (cálido, sin chispa) |
| graves / medios / altos | 18 / 60 / 12 | **41 / 37 / 16** |

**Escúchalo antes de jugar**: `test/v17-loop-hipnotico.wav` (14 s reales) y
`test/v17-loop-forma.png` (la onda: compases marcados, patrón idéntico una y otra vez).
`Ajustes → Ahora suena` muestra `105 BPM · loop hipnótico · capa N`.

Verificación: `ui-smoke` 0 errores · `balance.js` 21,29 · heap plano (9,5 MB → 9,5 MB en
15 s de música) · 0 errores de consola.

## §23 · v18 — La música sigue al momento (105 / 120 / 140) y Nyx vuelve al frente

### 1. Tres estados de música, un solo bucle

Mismo material (§22: Mi menor, `Em7–Cmaj7–Am7–B7`, célula de 4 notas) pero **tres relojes y
tres densidades**. La transición es un **glide de tempo**, no un corte: la música nunca se
reinicia.

| estado | cuándo | tempo | qué cambia |
|---|---|---|---|
| **garaje** | menú, tienda, pausa, fin de run | **105 BPM** | el bucle de §22 tal cual: bajo, escobilla y Rhodes |
| **carrera** | ciega pequeña y ciega grande | **120 BPM** | bombo sincopado (0·3·6·8·11·14), caja con más acentos, bajo de 8avos, Rhodes a 4 golpes, célula doblada una octava |
| **jefe · Nyx** | ciega de jefe | **140 BPM** | bombo a 8avos, caja en contratiempos, charles a 16avos, célula doblada arriba **y** abajo, subida de tensión al cerrar el bucle |

Cada estado cambia también el **color**: el paso bajo de cinta abre de 4.400 → 5.800 →
6.800 Hz. La etiqueta de Ajustes lo dice: `120 BPM · carrera · capa 1`.

**Medición del audio real** (9 s por estado, capturados del juego):

| estado | tempo del motor | RMS | ataques/s | centroide |
|---|---|---|---|---|
| garaje | 105 | 0,0165 | 3,7 | 1.001 Hz |
| carrera | 120 | 0,0240 | 4,2 | 1.044 Hz |
| jefe | 140 | 0,0329 | 5,4 | 1.039 Hz |

La energía crece en el orden pedido (más volumen y más ataques por segundo) manteniendo el
mismo timbre cálido. **Escúchalo**: `test/v18-tres-estados.wav` (garaje → carrera → jefe,
19 s) y `test/v18-tres-estados.png`.

### 2. Nyx protagonista otra vez

- **Menú de inicio**: tarjeta con su retrato (variante `set`, 150 px), una frase de bienvenida
  y el botón **«¿quién es?»** que abre su ficha. Ya no hay que llegar a un jefe para verla.
- **Vigía en todas las ciegas** (antes sólo en jefe): ojos en la esquina con su frase y el
  **BPM actual**; en jefe el borde se vuelve rojo (`body.bossrun` + `.nyxwatch.onboss`).
- **Narra el cambio de música**: al entrar en carrera o en jefe suelta una frase del estado
  («Esto ya no es el garaje. Ahora corremos a 120», «140. Este ritmo es mi latido, no el
  tuyo»). Esa frase es también la primera línea del vigía.
- **Tienda**: cameo **siempre** (antes sólo si venía un jefe), con línea según lo que espera y
  el tempo del garaje.
- **Reacciones más frecuentes**: 8 s en garaje → 5,6 s en carrera → 4,2 s en jefe.

**Prueba rápida**: abre el juego (verás su tarjeta en el menú) → *Empezar run* → *Jugar ciega*:
el vigía aparece con «Ahora corremos a 120» y `120 BPM`; al llegar al jefe el borde se pone
rojo y la frase es «140. Este ritmo es mi latido, no el tuyo».

Capturas: `test/v18-menu-nyx.png`, `v18-carrera-120.png`, `v18-jefe-140.png`,
`v18-tienda-nyx.png`. `ui-smoke` 0 errores · `balance.js` 21,40 · build **336.080 B**.

---

## 24. v19 · progreso visible: el sentido de hacer runs

**Pedido:** «haz que se vea realmente el progreso y el sentido de hacer runs, como en Balatro vas desbloqueando nuevas manos y comodines».

### 24.1 Qué había y qué faltaba
Hasta la v18 el meta-progreso era **sólo un número invisible**: ganabas `◈ legado` al morir y, al cruzar ciertos umbrales, aparecían circuitos/coches nuevos — pero nunca se te anunciaba, no había pantalla donde verlo y perder una run no dejaba nada que ver. En Balatro la gracia es justo la contraria: **cada run enseña algo**, aunque sea un «casi».

### 24.2 Lo que se añadió (todo aditivo)
1. **Hitos** (`CONTENT_UNLOCKS` en `src/core.js`): 6 metas que no dependen del legado, se cumplen jugando y abren contenido nuevo.
2. **Contenido nuevo bloqueado por hito** (no aparece en tienda hasta cumplirlo):

| Hito | Condición | Abre | Efecto |
|---|---|---|---|
| Estela de Nyx | Gana 1 run | carta rara (60) | +18 % puntuación, +9 % velocidad por nivel |
| Último Aliento | Llega al ante 4 | carta rara (55) | +22 % combustible máximo, −7 % puntuación |
| Pacto de Nyx | 6 jefes derrotados | reliquia épica (140) | +55 % puntuación, +18 % velocidad, +25 % desgaste |
| Amortiguador | Juega 5 runs | puerta (35) | −8 de desgaste al pasar (×nivel) |
| Inyección | Descubre 10 combos | puerta (40) | +0,4 de combustible al pasar (×nivel) |
| Sinfonía de Puertas | Ciega 20 en una run | carta épica (85) | +32 % potencia de puertas |

3. **Guardado nuevo `loopler_meta`** (aditivo, no toca las claves existentes): `{runs, wins, bosses, combos, bestAnte, bestStage}`. Se actualiza al empezar/terminar run, al morir, al ganar y **en caliente** al descubrir un combo. «Borrar progreso» en Ajustes también lo limpia.
4. **Pantalla de Progreso** (nueva, `openProgress()`): contadores (runs, victorias, jefes, mejor ante, mejor ciega, combos, legado, récord), tarjeta del **siguiente desbloqueo con barra**, y rejilla completa de los 22 desbloqueos (legado + hitos) con estado abierto/cerrado, barra y pista.
5. **Franja de progreso en el menú** (`✦ Progreso · N/22 desbloqueado`, siguiente hito y barra) que abre esa pantalla; y botón **Progreso** en la pausa.
6. **Anuncio del desbloqueo**: banner + toast «DESBLOQUEADO · <nombre>» en el momento de cumplirlo (al empezar la run si el hito es «runs», al descubrir combo, y siempre en las pantallas de fin de run) + bloque **«Desbloqueado en esta run»** en muerte/victoria.
7. **Tienda**: el contenido nacido de un hito lleva el sello **`✦ nueva`** en el draft, en la reliquia y en las puertas, para que veas que eso está ahí *gracias a tu progreso*.

### 24.3 Cómo se comprueba
```
cd /home/user/loopler-html
node --check src/core.js src/ui.js
node test/ui-smoke.js      # 0 errores
node test/balance.js       # media global de etapa 22,01 (baseline 21,40; el contenido nuevo está bloqueado sin meta)
python3 build.py           # OK -> /home/user/TheLoopler.html (341.4 KB)
cd /tmp && node shots19.js # capturas + consola
```
Capturas: `test/v19-menu-progreso.png`, `test/v19-progreso.png`, `test/v19-desbloqueo.png`, `test/v19-tienda-desbloqueado.png`.
Verificado en navegador con `localStorage` sembrado: menú «4/22», pantalla con 22 tarjetas (4 abiertas), fin de run con 3 desbloqueos anunciados (`Estela de Nyx`, `Último Aliento`, `Pacto de Nyx`), tienda con 5 sellos `✦ nueva`, **0 errores de consola**.

### 24.4 Archivos tocados
- `src/core.js`: `CONTENT_UNLOCKS`, `UNLOCK_ID`, `reqMet`, `unlockSet`, `unlockProgress`, `isOpen`, `nextContentUnlock`; 3 cartas + 1 reliquia + 2 puertas nuevas con `req`; `makeOffers` filtra por `isOpen`.
- `src/ui.js`: `KEY.meta`, `S.meta`, `unlockset()` ahora = `C.unlockSet(S.legacy, S.meta)`, `syncMeta`, `checkContentUnlocks`, `openProgress`, franja del menú, botón en pausa, revelados de fin de run, sellos `✦ nueva`, reset de ajustes.
- `src/style.css`: apéndice v19 (`.progstrip`, `.nextup`, `.unlockgrid/.unlockcard`, `.newtag`, `.legacybar.big`).
- `TheLoopler.html` **350.798 B**; `jugar-local/` y `TheLoopler-local.zip` **186.646 B** regenerados; servidor local relanzado.

### 24.5 Por qué engancha
- **Nunca una run es en vano**: legado + hitos + combos + récords se mueven siempre.
- **Objetivo corto siempre visible**: la franja del menú te dice el hito *más cercano* (se elige por porcentaje, no por orden de lista) → sensación de «casi lo tengo».
- **Recompensa con nombre propio**: el contenido desbloqueado entra marcado como `✦ nueva`, así que se toca y se agradece.

## 25. v20 · se aplica la auditoría: bugs fuera, 40 % de winrate y el oro como arquetipo

Fuente de verdad del plan: [`desarrollo/BETA-TEST-v19.md`](desarrollo/BETA-TEST-v19.md) (auditoría con 3 perfiles). Esta versión **no añade contenido**: arregla lo que estaba roto, rebalancea la curva y hace legible lo que ya había.

### 25.1 Los cuatro bugs que rompían runs
| # | Bug | Qué pasaba en v19 | Arreglo |
|---|-----|-------------------|---------|
| 1 | `doLap` reseteaba `goldGainPending` | Todo el oro de las puertas (`oro`, `banco`, `ladron`, `interes`, `imanoro`) se tiraba a la basura cada vuelta: **las puertas de oro no daban dinero** | el acumulador se conserva hasta el cierre de la ciega |
| 2 | `applyBlind` no limpiaba `bossRewardTaken` | La recompensa de jefe (reliquia / +2 niveles / puerta L2) **solo se podía coger una vez por run** | se resetea en cada ciega de jefe |
| 3 | Sinergia Prisma + Eco ×4 | `pot` multiplicaba sin techo: la misma build hacía **19.197** por vuelta frente a 2.332 del resto (8,2×) | nuevo `multPot()` con techo `CFG.potMultCap = 2,0` (máx ×2 por vuelta, verificado: 1.153) |
| 4 | `vacío` con `cadena`/`reflejo` | El coste en vueltas no escalaba con la potencia: coste 0 → premio infinito | coste y premio escalan juntos (`24 · l · p`), propiedad `valor` corregida |

### 25.2 Contenido muerto, resucitado
- **Puertas defensivas** (`imanoro`, `ladron`, `banco`, `interes`, `riesgo`, `derrape`, `freno`, `vacio`, `pista`, `hito`, `comodin`, `suerte`): todas tienen potencia `p` y escalan con el nivel. `suerte` quedó como outlier (48 puntos por oro) y se bajó a `65 · l`. Tabla de puntos-por-oro reequilibrada: de 0,2 (fantasma, tributo) a 33 (`puntos`).
- **Cartas planas**: ×2,5 de base (`api.score` 16→40, 45→110, 60→150, 90→220…). Un draft ya no es «coge la rara».
- **Multiplicador de etapa**: es el motor del ritmo (×1,00 → ×3,50 dentro de una ciega) y ahora entra en `lapPot` también para fantasmas (`ghosts · 14 · ghostMult`), que antes valían 2,2 puntos y eran decorativos.
- **Oro = arquetipo real** (medido en ciega de 6 vueltas, nivel 5): build neutra **23 ◈**; `oro ×3 + interes` **280 ◈**; `ladron + banco + oro + interes + oro` **593 ◈**. Economía: `clearGold` 26 + 9·etapa (242 en la ciega 24), interés tope 12 (24 con ×2), `gateUpPrice` 20 + 14·lv + 8·(lv−3)² (nivel 1→10 = **1.538 ◈**), `cardUpPrice` 32 + 28·lv (L1→L5 = 280 ◈).

### 25.3 Curva nueva y objetivo de dificultad
- `GOAL_TABLE = [700, 9.800, 29.000, 58.000, 104.000, 156.000, 220.000, 380.000]`, ×1,55 después (sin fin).
- Vueltas de combustible por ciega: **14 / 16 / 18**. Escalado por ante: combustible +13 %, desgaste +5,8 % por ante.
- Medición con `node test/v20-metrics.js 6 <offset>` (324 runs acumuladas, 9 parejas circuito×coche, bot de `test/exploit.js`):

| Métrica | v19 | v20 | Objetivo |
|---|---|---|---|
| Victorias | 48–78 % | **39 % (127/324)** | 40 % |
| Vueltas por ciega | 2,6 | **6,3–7,2** | 6–8 |
| Muertes por causa | 13/13 desgaste→combustible | 100 % desgaste, repartidas ante 2-8 | ninguna dominante |
| Sobreventa de meta | — | 1,09–1,17 | < 1,25 |
| Oro por tienda | — | 486–527 (gastado 427) | el jugador no nada en oro |
| Pilotaje por run | 206 s | 460–490 s + ~19 tiendas | 20-30 min con la lectura de tienda |

`test/balance.js` (bot tonto, sin comprar): etapa media **7,85** (v19: 22,01) → el bot que no construye ya no llega lejos; el que construye llega al jefe final en el 40 % de los casos.

### 25.4 Claridad (perfil nuevo)
- **Onboarding**: la primera vez que se pulsa «Empezar», la ayuda («Cómo se juega · en 30 segundos») se abre sola, una única vez (`loopler_intro`), y al cerrarla vuelve a la pantalla de ciega.
- **Tooltips con nivel real**: en el draft, si ya tienes la carta, la tarjeta muestra `L3: …` (lo que ganarías) y debajo `ahora L2: …` (lo que tienes), con sello `+1 nivel`. En las puertas en venta se avisa `ya tienes 2: L1 + L3 → la nueva ocupa otra ranura`.
- Ya estaban en v19 y se mantienen: barra de desgaste con estado crítico, previsión *haces/necesitas/vueltas disponibles*, ficha de jefe con la regla, aviso de ranuras llenas.

### 25.5 Archivos tocados
- `src/core.js`: bugs 1-4, `multPot`, `CFG.potMultMax/potMultCap`, potencia `p` en 12 puertas, `GOAL_TABLE`, `laps`, escalado por ante, precios, fantasmas en `lapPot`, `suerte` 65·l.
- `src/ui.js`: `KEY.intro`, ayuda automática con retorno a la ciega, nivel real en draft y puertas.
- `src/style.css`: apéndice v20 (`.lvlbadge`, `.lvlnow`, `.lvlnxt`).
- `src/template.html`: marca de versión.
- `test/v20-metrics.js`: nuevo (ritmo, sobreventa, muertes por causa y por ante, oro de tienda, duración) con offset de muestra.
- `TheLoopler.html` **354.321 B**; `jugar-local/` y `TheLoopler-local.zip` **188.990 B** regenerados.

### 25.6 Cómo probarlo
```bash
cd /home/user/loopler-html
node --check src/core.js src/ui.js
node test/v20-metrics.js 6        # victorias ~40 %, 6-7 vueltas/ciega
node test/balance.js              # 7,85 de etapa media
node test/exploit.js              # 0 exploits nuevos, p50 ante 7
node test/ui-smoke.js             # 0 errores
python3 build.py                  # OK -> /home/user/TheLoopler.html
```
En el juego: primera partida → sale la ayuda sola; tienda → compra una carta que ya tengas y verás `L3` / `ahora L2`; compra una puerta repetida y verás el aviso de ranura; en una ciega comprueba que **el oro de las puertas sí sube** (esquina `◈`).

### 25.7 Lo que queda pendiente (y por qué)
- **Guardado de run**: no se ha tocado. Serializar `run` exige rehidratar `track`, `blind`, `boss` y `stageMod` (referencias a objetos del módulo); hacerlo a medias puede corromper runs guardadas. Propuesta: guardar solo en la tienda, con `schema: 1` y descarte si no valida.
- **Muertes por combustible = 0 %**: el desgaste es la restricción real. El combustible sigue siendo blando porque las ciegas piden 6-7 vueltas con 14-18 de depósito. Se puede endurecer subiendo el escalado por ante del combustible (0,13 → 0,20) cuando haya más datos de jugadores.
- **Duración**: el bot conduce 8 min por run; con ~19 tiendas de lectura humana la run cae en 15-25 min. Para asegurar 30 min sin cambiar la estructura: antes 9 y 10 (el motor sin fin ya existe).
- **CRT**: no se autodegrada; sí existe el ajuste manual y la calidad gráfica «Auto» que baja partículas si detecta menos de 44 fps.

## 26. v21 · la música del jefe: rebote a 126 BPM en La menor (estética «DEMON'S SHOT»)

Objetivo: que la fase de jefe **no** suene a la carrera con más capas, sino a fiesta peligrosa con anfitriona. La referencia de diseño (Aiobahn +81 & DEMONDICE) define tempo, familia rítmica, contraste y papel de la voz; **no** se copia ninguna melodía, progresión ni patrón transcrito.

### 26.1 Qué se ha implementado
| Elemento de la referencia | Decisión en el juego |
|---|---|
| 125-126 BPM, hip house / Melbourne bounce | **Jefe = 126 BPM** (antes 140). A 126 el compás dura 1,905 s y la frase de 4 compases 7,619 s. La carrera sigue a 120 y el garaje a 105. |
| Contraste entre secciones | **Capas, no secciones** (la v16 con intro/verso/estribillo se rechazó y sigue rechazada): 4 compases de bucle armónico, y la densidad crece con la intensidad de la partida (capa 1-3) + un fill de clap y medio compás de subida al cerrar cada frase. |
| Bombo bailable, clap en 2 y 4, hats en contratiempos | Bombo a negras (4x4), **clap de 3 ráfagas** en los tiempos 2 y 4 (+ fantasma en el compás 4), hats en contratiempos y 16avos sólo en capa 3. |
| Bajo que «empuja» en los huecos | Bajo **plucky** (saw + subgrave, filtro con envolvente de 100 ms) siempre en contratiempos (pasos 2, 6, 10, 14), con sidechain contra el bombo. |
| Stabs fuera de tiempo | Acordes cortos (cuadrado + sierra) en los pasos 2 y 10, ruteados al bus con sidechain. |
| Voz con actitud, sin letra | **Chops vocales**: sierra con tres formantes (a / e / o) y caída de tono. Ritmo de rap en una frase de 4 compases (3 + 5 + 2 + 3 chops). La voz sólo existe en el jefe: cuanto más repetible es el momento, más abstracta es la voz. |
| Motivo de 3-6 notas | Cuatro células de 3-4 notas por frase: subida, respuesta ascendente, arco y descendente. Duplicadas a la octava en capa 2+. |
| Percusión de personalidad | Acento metálico (ficha/cadena) al empezar la frase y en compases impares. |
| Armonía teatral | **\| Am9 \| Fmaj7 \| Dm9 \| E7(b9) \|** (La menor). El garaje y la carrera mantienen Em7-Cmaj7-Am7-B7: no se toca lo aprobado en v17/v18. |
| El jefe final se siente distinto | Ante 8 (o sin fin) pasa a **140 BPM** con la misma armonía y Nyx suelta sus frases de «última puerta». Así conviven los 126 nuevos y los 140 que pedía la v18. |

### 26.2 Cómo se ha verificado (sin poder escucharlo)
- `node test/audio-boss.js` — WebAudio simulado que **apunta cada nodo creado** y en qué paso. 15 comprobaciones: 16 bombos en los tiempos 1-2-3-4, 27 ráfagas de clap en 2, 4 y el fantasma, 16 notas de bajo **sólo** en 2-6-10-14, 32 voces de stab en 2 y 10, 39 formantes (13 chops), 30 notas de motivo, progresión Am9-Fmaj7-Dm9-E7(b9) y garaje intacto. **✓ 0 fallos.**
- `node test/music-mood.js` — flujo real: ciega normal → `race`; ciega de jefe → `boss` con los acordes nuevos; ante 8 → `final` a 140. **✓ 0 fallos.**
- `node test/render-boss.js boss 126 8 test/v21-jefe-126.wav` — render **del código real** del juego con `OfflineAudioContext` (node-web-audio-api). 8 compases: 4 en capa 2 y 4 en capa 3, para oír cómo sube la densidad.
- `python3 test/analyze-audio.py test/v21-jefe-126.wav --bpm 126` — análisis objetivo del render:

| | antes del reequilibrio | después |
|---|---|---|
| 30-100 Hz (bombo) | 81,8 % | **56,9 %** |
| 100-300 Hz (bajo) | 12,3 % | **23,6 %** |
| 300-1200 Hz (voz + stabs) | 3,2 % | **12,9 %** |
| 1200-4000 Hz (clap/hats) | 1,0 % | **4,7 %** |
| > 4000 Hz (aire) | 0,0 % | **0,4 %** |

El primer render sonaba a bombo embotado con la voz enterrada: se bajó el bombo (0,72 → 0,42 y de 38 a 55 Hz), se subieron clap (0,15 → 0,42), hats (×2,6 **sólo en el jefe**), stabs (0,05 → 0,085) y chops (0,26 → 0,55), y se abrieron los formantes (Q 9/12 → 6/8). Nada de eso toca la mezcla de garaje/carrera.
Pulso medido en el render: **64 golpes graves, separación mediana 251 ms** — media negra a 126 BPM (238 ms): bombo en los tiempos y bajo en los contratiempos, que es exactamente el rebote programado. Desviación media respecto a la rejilla: 3,6 %.

### 26.3 Archivos tocados
- `src/ui.js`: `CHORDS_BOSS`, `MOODS.boss` (126) + `MOODS.final` (140), `BOSS_KICK/CLAP/HAT/BASS/STAB/VOX/MOTIF`, `bossStep`, instrumentos nuevos (`playClap`, `playPluckBass`, `playStab`, `playVocalChop`, `playClank`, `FORMANTS`), `playKick` y `playShaker` con parámetros para no tocar el resto de estados, `musicUpdate` (mapeo `final`), réplicas de Nyx `moodBoss`/`moodFinal`, hooks `__L.mus` / `__L.music`.
- `test/audio-boss.js`, `test/music-mood.js`, `test/render-boss.js`, `test/analyze-audio.py` (nuevos), renders `test/v21-jefe-126.wav` y `test/v21-jefe-final-140.wav`.
- `TheLoopler.html` **364.111 B**; `jugar-local/` y `TheLoopler-local.zip` **194.490 B** regenerados.

### 26.4 Cómo probarlo
```bash
cd /home/user/loopler-html
node test/audio-boss.js                 # 15 comprobaciones del arreglo
node test/music-mood.js                 # estado → música
NODE_PATH=/tmp/node_modules node test/render-boss.js boss 126 8 /tmp/jefe.wav
python3 test/analyze-audio.py /tmp/jefe.wav --bpm 126
```
En el juego: entra a una ciega de jefe (ante 1, tercera ciega) y mira el HUD de Nyx: debe marcar **126 BPM · jefe · rebote 126**. En el ante 8, **140 BPM · jefe final · 140**.

### 26.5 Pendiente / decisiones
- **No hay voz cantada real**: los chops son formantes sintetizados. `speechSynthesis` existe en el navegador, pero la voz depende del sistema operativo, no se puede mezclar ni afinar y rompería la promesa de «música procedural»; si se quiere, se hace como interruptor aparte.
- **El render no incluye la cama de vinilo ni el drone** (arrancan en `musicInit`, con la sesión de audio real): el WAV es el esqueleto rítmico-armónico, no la mezcla final.
- **Falta oírlo con oído humano**: el análisis mide pulsos y bandas, no gusto. Si el chop vocal cansa a la tercera ciega de jefe, el número a mover es `BOSS_VOX` (quitar el compás 3) o bajar `playVocalChop` de 0,55 a 0,4.

## 27. v22 · dificultad exponencial, cero scroll, clima y el combustible como única meta

Los cuatro cambios de fondo que pediste, aplicados sobre el diseño de [`desarrollo/DISENO-diversion-v22.md`](desarrollo/DISENO-diversion-v22.md):

1. **La dificultad de la run es exponencial** (respuesta 1: «SÍ»).
2. **Cero scroll para interactuar** («no tengas que hacer scroll para interactuar con lo que sea»).
3. **Eventos meteorológicos aleatorios** («quiero que hayan»).
4. **El límite de la ciega es el combustible, no las vueltas**: lo que sobre se paga en oro, como en Balatro.

La fantasía no cambia: **el coche conduce solo, tú construyes**.

### 27.1 Qué se ha implementado

| Petición | Cómo está hecho | Constantes que se pueden mover |
|---|---|---|
| Exponencial | `GOAL_TABLE = [340, 4600, 13600, 27300, 48800, 71000, 103000, 165000]` (×13,5 · ×3,0 · ×2,0 · ×1,8 · ×1,45 · ×1,45 · ×1,60). La meta crece mucho más rápido que tu build, así que cada ante exige una compra que se note. 8 ante, 3 ciegas cada uno. | `CFG.goalScale` (1 = la tabla de arriba), `CFG.anteMax` |
| Combustible = límite | La ciega se pierde **cuando se vacía el depósito**, no cuando se acaban las vueltas. Vueltas base **16 / 18 / 20** según ciega, `CFG.laps`. Al cerrar: `oro = litros_sobrantes × (2 + 0,75 × ante)`, más intereses (1 ◈ por cada 10, tope 12/24). | `CFG.laps`, `CFG.leftFuel`, `CFG.interest`, `BLINDS[].goldPerLitre` |
| Clima | 9 estados (`despejado, calor, lluvia, niebla, nieve, ventisca, tormenta, viento, granizo`) tirados con `rollWeather` al empezar cada ciega. Modifican desgaste, combustible, velocidad, oro, meta o probabilidad de fallo. El HUD lleva un indicador con nombre y color, y la pantalla de ciega una tarjeta con lo que hace. | `WEATHERS[]` (`peso`, `wear`, `fuel`, `speed`, `gold`, `score`, `miss`) |
| Cero scroll | La tienda va en **dos columnas** y el resumen de build a todo el ancho; si aun así no cabe, `fitSheet()` escala la hoja completa (nunca por debajo de 0,6) en vez de pedir scroll. Medido a 1024×640, 1280×720, 1366×768 y 1920×1080, con build inicial y con build llena (12 cartas, 6 puertas, 3 reliquias, recompensa de jefe): **0 px de scroll y 0 botones fuera de pantalla en las 8 combinaciones**. | `.shop2col`, `#shopBuild`, `fitSheet` (factores de escala) |
| Extras del diseño | `compactGates` (dos puertas iguales se funden en una de +1 nivel y liberas ranura, ◈ 60), `hotSwap` (reordenar puertas en caliente: una vez por vuelta y +1 de desgaste), **previsión en rango** (`lo-hi` con la desviación real de tus últimas 12 vueltas en `run.lapScores` y un % de riesgo), **revancha** una vez por run a la ciega que te mató, y **post-mortem numérico** (cuánto faltó y si el fallo fue de potencia o de depósito). | `CFG.compactPrice`, `CFG.hotSwapWear`, `CFG.wearPerLap` (2,0) |

Las puertas también cambiaron de economía: `priceK 2.2` y **24 de las 36 puertas en el pool** por run (`GATE_RETIRED`), para que dos runs seguidas no compren lo mismo.

### 27.2 Verificación con los bots

```
node test/v20-metrics.js 4      → 36 runs · victorias 16 (44 %) · ante p50 8 · pilotaje medio 464 s
                                  muertes 20: 20 por desgaste (bot agresivo, va al límite de velocidad)
node test/fun-audit.js 3        → 24 runs · victorias 12 (50 %) · 454 ciegas · muertes 12, TODAS por combustible
node test/exploit.js            → 36 runs · victorias 14 (39 %)
```

Margen por vuelta (lo que haces / lo que pide la ciega) en `fun-audit`: p10 1,00 · **p50 2,75** · p90 6,52; ciegas «al filo» 6 %. Por ante, la mediana del margen baja de 3,74 (ante 1) a 2,02 (ante 8) mientras el p10 se queda en 0,67-1,16: la curva aprieta de verdad en la cola, no en la media.

Por clima (n · % superadas · muertes · margen p50), 454 ciegas:

| clima | n | superadas | muertes | margen p50 |
|---|---|---|---|---|
| viento | 40 | 100 % | 0 | 2,76 |
| niebla | 36 | 94 % | 2 | 2,50 |
| despejado | 242 | 95 % | 12 | 2,88 |
| ventisca | 19 | 100 % | 0 | 3,42 |
| tormenta | 23 | 100 % | 0 | 3,94 |
| calor | 31 | 100 % | 0 | 3,28 |
| lluvia | 39 | 100 % | 0 | 2,82 |
| granizo | 18 | 94 % | 1 | 1,70 |
| nieve | 19 | 100 % | 0 | 2,43 |

El clima se nota sobre todo en **nieve/granizo** (los que suben desgaste y bajan combustible); los que sólo mueven la meta quedan suaves porque el margen mediano es alto. Si se quiere que el clima asuste, el número a mover es el `peso` de `nieve` y `granizo` en `WEATHERS` (hoy 8 y 6 sobre 100) o sus `wear`.

Y el sistema de combustible se comprobó al revés: con la build ciega del bot (`ovalo/escarabajo/clasico`) la run llega al ante 5 con **107.537 puntos sobre 108.375** y muere **sin vueltas de sobra, con el depósito vacío**. El techo es el litro, no el cronómetro.

### 27.3 Pruebas de interfaz

- `node test/ui-smoke.js` — jsdom sobre el HTML construido: **0 errores**. Cubre setup → ciega → tienda → boxes → colección → win → sin fin.
- `node test/noscroll.js` (nuevo, requiere Chromium): **8/8 combinaciones sin scroll**. Salida real:

```
1280x720 build inicial · zoom 0.85 · scroll 0px · botones 12 · fuera 0 OK
1280x720 build llena   · zoom 0.74 · scroll 0px · botones 35 · fuera 0 OK
1366x768 build inicial · zoom 0.93 · scroll 0px · botones 12 · fuera 0 OK
1366x768 build llena   · zoom 0.79 · scroll 0px · botones 35 · fuera 0 OK
1920x1080 (ambas)      · zoom 1.00 · scroll 0px · fuera 0 OK
1024x640  (ambas)      · zoom 0.68 / 0.64 · scroll 0px · fuera 0 OK
```

- Revancha y muerte, probadas en navegador real: `fuel = 0` → pantalla de fin con post-mortem y botón **«Repetir la ciega que me mató»** → vuelve a la ciega con el mismo build y el mismo depósito. Segunda muerte en la misma run: el botón ya no aparece (`S.snapUsed`).

### 27.4 Archivos tocados

- `src/core.js`: `WEATHERS` + `rollWeather`, `CFG.laps/leftFuel/priceK/compactPrice/hotSwapWear/wearPerLap`, `GOAL_TABLE`, `BLINDS[].mult` (1,15 / 1,7 / 2,0) y `goldPerLitre`, `GATE_RETIRED`, `compactGates`, `hotSwap`, `run.lapScores`.
- `src/ui.js`: HUD de clima (`#hWeather`) y barra «Combustible» con `≈N vueltas`; tarjeta `.wxcard` y previsión en rango en la ciega; hot-swap desde el panel de puertas; tienda en dos columnas con «Compactar» y el oro del sobrante; `snapRun`/`restoreSnap` + revancha; post-mortem; `fitSheet()`.
- `src/style.css`: apéndices **v22** y **v22.1** (hoja a `96dvh`, dos columnas, recortes finos para que el peor caso quepa a 1280×720, `.wxcard`, textos de `.howto` en prosa).
- `src/template.html`: `#hWeather` y la etiqueta «Combustible».
- `test/noscroll.js` (nuevo).
- `TheLoopler.html`, `jugar-local/` y `TheLoopler-local.zip` regenerados.

### 27.5 Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py             # recompila el HTML único
node test/noscroll.js        # cero scroll en 8 combinaciones (necesita playwright en /tmp)
node test/fun-audit.js 3     # diversión: márgenes, muertes por combustible, clima
node test/v20-metrics.js 4   # winrate, duración, muertes por ante
```

En el juego: empieza una run y mira el HUD arriba (`☼ Despejado`, `Combustible 16/16 ≈16 vueltas`). En la pantalla de ciega verás la tarjeta del clima y dos cifras de previsión: el rango que vas a hacer y el riesgo. Al cerrar la ciega, la tienda enseña `+N por depósito sobrante`; si te matan, el post-mortem dice si falló la potencia o el depósito.

### 27.6 Pendiente / decisiones

- **Escala de la tienda en pantallas bajas**: a 1024×640 el factor baja a 0,64-0,68 (texto pequeño). Es la contrapartida de «cero scroll» sin recortar contenido. Si molesta, el arreglista es partir el draft a una pestaña, no volver al scroll.
- **El bot audita, no juega**: los bots compran sin vender, así que el 84 % de tiendas con ranuras de puertas llenas es un artefacto suyo. La herramienta para el jugador ya existe (vender y «Compactar»); si aun así las puertas se quedan fuera de la partida, el número a subir es la capacidad de ranuras del circuito (`slotList`).
- **El clima aún no es un jefe**: hoy es una variación de la ciega, no un enemigo con reglas propias. La siguiente vuelta sería un «clima jefe» que anuncie el ante entero (por ejemplo, ventisca durante tres ciegas).
- **Winrate**: 44 % con `v20-metrics`, 50 % con `fun-audit` (24 runs, ruido alto), 39 % con `exploit`. La media ronda el objetivo del 40-45 % fijado en la v20; la palanca sigue siendo `CFG.goalScale`.

## 28. v23 · Nyx y el clima: nueve modelos para nueve cielos

Pedido: «haz diferentes modelos sensibles de Nyx para el clima». Resultado: Nyx **no cambia de frase, cambia de cuerpo**. Cada estado del cielo le pone su propia versión, dibujada con el mismo pintor vectorial de siempre (nada de imágenes ni de sprites externos), y la meteorología entra dentro del lienzo.

### 28.1 Los nueve modelos

| Clima | Qué lleva | Qué le pasa en el lienzo | Paleta |
|---|---|---|---|
| **Despejado** | nada (cielo limpio) | destellos sueltos; es el único clima en el que **se levanta el visor** y enseña la cara | ámbar suave |
| **Ola de calor** | **gafas de sol** con cristal y montura ámbar | sol duro con brillo real (modo `lighter`) y 7 columnas de ondulación de calor | tinte naranja |
| **Lluvia** | **paraguas** inclinado con varillas, mango en la mano y gotas resbalando | 30 líneas de lluvia inclinadas | tinte azul frío |
| **Niebla** | — | 5 bandas de niebla que pasan **por delante** de la figura | gris azulado |
| **Nieve** | **bufanda** rosa con rayas y cola al viento + nieve posada en las orejas del casco | 30 copos lentos con deriva | azul hielo |
| **Ventisca** | **escafandra** de esquí con dos lentes azules y escarcha | 46 copos rápidos en diagonal + rachas | azul duro |
| **Tormenta** | **pararrayos** en el casco con bola luminosa y arcos | lluvia + **rayos** que aparecen a golpes (a veces dobles) y flash de pantalla | violeta |
| **Viento a favor** | **melena al viento**: cuatro mechones que salen hacia fuera | 11 rachas horizontales | verde menta |
| **Granizo** | **costra de hielo** sobre el casco con 5 carámbanos | 16 piedras que caen y **rebotan con destello** al chocar | azul cian |

Además, el clima tiñe **su aura** (cada modelo trae su color) y un tinte `source-atop` le cambia la piel y el traje sin tocar nada más: el mismo personaje con nueve pieles.

### 28.2 Dónde se ve cada modelo

- **Pantalla de ciega** (lo principal): tira `NYX · ☂ LLUVIA` con su retrato animado, su frase del tiempo y el efecto numérico del clima. Las frases son suyas y explican la regla sin números: *«Granizo. Una de cada cuatro puertas te va a traicionar. Adivina cuál.»*
- **Tienda**: Nyx viste **el clima de la ciega que viene** (no el de la anterior), así que el retrato es un aviso. Para que eso sea honesto, el clima se sortea ahora **al planificar el ante** (`blindInfoFor`), no al entrar: lo que ves en la tienda es lo que te toca.
- **Muerte / victoria / vigía del HUD**: con el cielo de la ciega que lo decidió.
- **Jefe**: sin clima (los jefes traen su propia regla), Nyx aparece con su modelo base.

### 28.3 Cómo se ha verificado

- `test/v23-nyx-clima.png` — **hoja de contactos** de los nueve modelos, renderizados por el código real del juego en Chromium (360×270, escala 2). Es la prueba visual: en cada celda se ve el objeto, la intemperie y el tinte.
- `test/v23-ciega-clima.png` — la pantalla de ciega con la ventisca: tira de Nyx con retrato, frase y efecto.
- `node test/noscroll.js` — ahora comprueba también la ciega con clima (ventisca, granizo, despejado) a 1280×720 y 1366×768: **cero scroll y retrato presente en las 6 combinaciones** (zoom 0,95 a 720p, 1,00 a 768p). Y las 8 de tienda siguen en verde.
- `node test/ui-smoke.js` — **0 errores** sobre el HTML construido.
- `node test/v20-metrics.js 4` — 36 runs · **39 % de victorias** · ante p50 8 · 456 s de pilotaje: el equilibrio no se ha movido al cambiar *cuándo* se sortea el clima.
- `node test/fun-audit.js 3` — 424 ciegas, muerte mediana por depósito; tabla por clima regenerada (la niebla es ahora la más dura: 91 % superadas, margen p50 1,90).

Un error encontrado y corregido en el proceso: la primera versión llamaba al pintor con el nombre del **objeto** en vez del nombre del **clima**, así que los objetos no aparecían (solo se veía el cielo). Se detectó comparando la hoja de contactos con la tabla de diseño.

### 28.4 Archivos tocados

- `src/ui.js`: `NYX_WX` (los nueve modelos: tinte, aura, objeto, intemperie y frases), `wxRnd`, `nyxWeatherAir` (lluvia, nieve, ventisca, granizo, niebla, calor, viento, rayos, destellos), `nyxWeatherProp` (gafas, paraguas, bufanda, escafandra, pararrayos, melena, hielo), gancho `weather` en `nyxMount` y `nyxPaint`, tira `.wxstrip` en la ciega, y el montaje con clima en tienda, ciega, muerte, victoria y vigía.
- `src/core.js`: el clima se sortea en `blindInfoFor` (plan del ante) y `applyBlind` respeta ese sorteo.
- `src/style.css`: apéndice v23 (`.wxstrip`).
- `test/noscroll.js` ampliado; `test/v23-nyx-clima.png` y `test/v23-ciega-clima.png` nuevos.
- `TheLoopler.html`, `jugar-local/` y `TheLoopler-local.zip` regenerados.

### 28.5 Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
node test/noscroll.js          # incluye la ciega con clima
node test/fun-audit.js 3       # tabla por clima
```
En el juego: empieza una run y mira la pantalla de ciega — debajo de «Meta de la ciega» está Nyx con el cielo de turno. Si el clima es ventisca lleva escafandra; si es granizo, corona de hielo y piedras rebotando; si es calor, gafas de sol y sol duro. En la tienda, su retrato ya lleva el clima de la **próxima** ciega: si la ves con paraguas, prepara desgaste.

### 28.6 Pendiente / decisiones

- **El objeto siempre se dibuja encima de la figura**: es una decisión de lectura (se ve a 56 px), a cambio de tapar orejas o flequillo en algunos modelos. El paraguas es el caso más agresivo; si molesta, el número a mover es su `hx`/`hy` en `nyxWeatherProp`.
- **No hay clima en los jefes** (regla heredada de la v22): por eso el modelo de jefe es siempre el base. Si se quiere un «jefe con cielo», hay que tocar `rollWeather`, no el pintor.
- **La niebla es casi cosmética**: no tiene objeto y su tinte es suave; es la que menos se nota en un vistazo. Si se quiere más presencia, el arreglo es subir el alfa de las bandas o añadirle un objeto (una máscara de gas, por ejemplo).
- **Coste**: nueve modelos son ~330 líneas de pintor y unos 90 trazados por lienzo en el peor caso (ventisca). Medido en Chromium, no baja de 60 fps en ninguno; con `SET.reduce` activo, la intemperie se dibuja igual pero sin sombras.

## 29. v24 · Climas extremos de jefe y una regla propia por cielo

Pedido: «climas aún más extremos para las boss fights; cada clima diferente actúa de forma única sobre el coche y la carrera». Antes de esta versión, el clima era **un multiplicador** (más desgaste, menos velocidad). Ahora cada cielo tiene **una regla** que cambia cómo se conduce, y los jefes pelean con **cuatro cielos extremos** que no salen en ninguna otra ciega.

### 29.1 Una regla por clima (las nueve de siempre)

| Clima | Regla (mecánica) | Qué hace en la carrera |
|---|---|---|
| Despejado | — | nada: la línea base |
| **Lluvia** | **Derrape** | 1 de cada 4 vueltas, la **última** puerta resbala y no dispara |
| **Viento cruzado** | **Racha** | cada vuelta la puntuación es ×1,6 o ×0,7 (50/50); se anuncia al empezar la vuelta |
| **Niebla** | **Punto ciego** | la **primera** puerta de cada vuelta no dispara: no la ves llegar |
| **Ola de calor** | **Recalentamiento** | si vienes rápido, esa vuelta pagas ×2 de desgaste y haces +15 % |
| **Tormenta** | **Rayo** | cada 3.ª vuelta un rayo funde una puerta al azar, pero esa vuelta puntúa ×2 |
| **Granizo** | **Abolladura** | 1 de cada 4 puertas no dispara y cada fallo abolla +1,5 de desgaste |
| **Nieve** | **Hielo** | 3 de cada 10 vueltas derrapas **sin perder la cadena** de multiplicadores |
| **Ventisca** | **Ceguera** | desaparece la previsión de la pantalla de ciega: sabes lo que necesitas, no lo que vas a hacer |

Las mecánicas se juegan en `src/core.js` con tres piezas: `wxLapPrep` (arma la vuelta), `fireSlot` (consulta la vuelta: puerta apagada, punto ciego, hielo) y `wxLapEnd` (cobra desgaste/combustible y suelta el aviso en pista).

### 29.2 Los cuatro cielos extremos (solo jefe)

| Cielo | Regla | Números |
|---|---|---|
| **◑ Eclipse de Nyx** | **Apagón**: una puerta al azar no dispara cada vuelta | +45 % de puntuación para compensar; +10 % de desgaste, +20 % de oro |
| **⌁ Vendaval** | **Vaivén**: las vueltas alternan ×0,55 y ×1,9 | ni una sola vuelta neutra; +30 % de desgaste, −10 % de velocidad |
| **✹ Asfalto fundido** | **Fundido**: desgaste ×2,2 y cada vuelta **sin pisar ninguna puerta** se bebe 1 de combustible | +35 % de puntuación |
| **⁂ Ceniza** | **Filtro**: +50 % de consumo, pero el depósito sobrante se paga **×2,5** | −15 % de desgaste |

El sorteo los reserva a las ciegas de jefe (`rollWeather` filtra por `boss: true`), evita repetir los dos últimos y deja las ciegas normales con los nueve de siempre. La pantalla de ciega los marca con **CIELO EXTREMO** en rojo, la tarjeta de Nyx añade su regla y el HUD pinta el indicador en rojo.

### 29.3 Un bug de la v22 que ha salido a la luz

El test nuevo destapó que **el desgaste y el combustible del clima nunca se aplicaban**: `computeStats` los multiplicaba *antes* de recalcular `wearPerLap`/`fuelPerLap`, así que el recálculo final los borraba. Llevaban aplicándose solo puntuación, oro, velocidad y fallos. Corregido: la lluvia ahora sí desgasta +25 %, la nieve −30 %, el asfalto fundido ×2,2 y la ceniza +0,5 l/vuelta. Cambia el equilibrio, y por eso se volvió a medir todo.

### 29.4 Los trece modelos de Nyx

`test/v24-nyx-clima.png` — hoja de contactos con los nueve climas y los cuatro extremos, renderizada por el código real:

- **Eclipse**: halo de corona sobre la cabeza y un disco negro con borde de luz en la esquina; oscuridad en los bordes.
- **Vendaval**: melena barrida, rachas curvadas y escombros girando.
- **Asfalto fundido**: gafas de sol, brasas subiendo y un resplandor rojo desde el suelo.
- **Ceniza**: **mascarilla de filtro** con cartuchos, ceniza gris cayendo y tinte apagado.

### 29.5 Verificación

- `node test/wx-mech.js` (nuevo) — **16 comprobaciones** con azar determinista: cada clima hace lo que dice y en la proporción que dice (derrape 25 %, rayo 1 de cada 3 y nunca dos seguidos, hielo 30 %, granizo 21 % de puertas, eclipse 40/40 vueltas, vaivén alternando, asfalto 4,40 de desgaste/vuelta vs 2,00, ceniza 1,35 l/vuelta vs 0,88) y **el sorteo nunca mezcla extremos con ciegas normales**. **✓ 0 fallos.**
- `node test/noscroll.js` — **14/14** sin scroll, incluida la ciega de jefe con cielo extremo (zoom 0,72 a 1366×768; se quitó la tira duplicada de «regla del jefe» que ya está en la tarjeta de Nyx).
- `node test/ui-smoke.js` — **0 errores**.
- Equilibrio tras el arreglo: `v20-metrics 4` 56 %, `fun-audit 3` 29 %, `exploit` 25 % (media ≈ 37 %, objetivo 40 %). Los tres bots usan azar sin semilla, así que ±10 puntos entre pasadas es ruido; aun así, los jefes con cielo extremo se notan.

### 29.6 Archivos tocados

- `src/core.js`: `WEATHERS` con `mec`/`mecDesc`, los cuatro extremos, `rollWeather` por tipo de ciega, `wxHistory`, `wxLapPrep` / `wxLapEnd` / `wxFloat`, consultas en `fireSlot`, `run.wxLap` y `run.wxNow`, y el arreglo de `computeStats`.
- `src/ui.js`: tira de la ciega con **REGLA** y badge **CIELO EXTREMO**, previsión apagada con ceguera, tooltip del HUD con la regla, tarjeta de Nyx con el cielo del jefe, y los cuatro modelos nuevos (props `corona` y `mascarilla`; aires `eclipse`, `vendaval`, `brasas`, `ceniza`).
- `src/style.css`: apéndice v24 (marco extremo, badge, `.wall.blind`, HUD en rojo).
- `test/wx-mech.js` (nuevo), `test/v24-nyx-clima.png`, `test/v24-ciega-jefe-clima.png`.
- **Bug arreglado** en `computeStats` (desgaste/combustible del clima).
- `TheLoopler.html`, `jugar-local/` y `TheLoopler-local.zip` regenerados.

### 29.7 Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
node test/wx-mech.js        # 16 comprobaciones de mecánicas
node test/noscroll.js       # cero scroll (incluye ciega de jefe)
```
En el juego: juega hasta una **ciega de jefe** (tercera de cada ante) y verás el cielo extremo en rojo con su regla. En una ciega normal, si sale **niebla**, fíjate en la primera puerta de cada vuelta: no dispara y sale el aviso «PUNTO CIEGO». Con **viento**, cada vuelta empieza con «RACHA A FAVOR ×1,6» o «RACHA EN CONTRA ×0,7» flotando sobre el coche.

### 29.8 Pendiente / decisiones

- **Los extremos pueden apilarse con jefes duros** (Canícula + asfalto fundido es desgaste ×2,2 y +70 %). Si el winrate se desvía, la palanca es `WEATHERS[].mod` de cada extremo, no el jefe.
- **Solo cuatro extremos**: añadir un quinto es una entrada en `WEATHERS` con `boss: true` más su modelo en `NYX_WX` (unas 40 líneas entre los dos).
- **La ceguera (ventisca) es la única mecánica de información**; las demás son de motor. Si se quiere más variedad de información, el siguiente sería un clima que oculte las puertas en el panel lateral, no solo la previsión.

---

## 30 · v25 — más variedad de climas (20 cielos)

**Petición:** «crea más variedad de climas». Se **duplica** el catálogo: de 9 climas normales + 4 extremos a **14 normales + 6 extremos = 20 cielos**, y cada uno sigue teniendo **una regla mecánica propia** que actúa a la vez sobre el coche y sobre la carrera (no son números pintados).

### 30.1 Los cinco climas normales nuevos

| Clima | Icono | Regla (lo que hace de verdad) | Números |
|---|---|---|---|
| **Tornado** | ◍ | *Giro*: al armar **cada vuelta**, tus puertas se barajan de ranura. Si tenías un orden memorizado, el viento lo rompe. | puntuación ×1,15 · oro ×1,15 |
| **Calma chicha** | ☍ | *Calma*: cero azar, ninguna puerta falla, la cadena nunca se rompe… pero se paga con puntuación. | puntuación ×0,97 · desgaste ×0,8 |
| **Lluvia ácida** | ☣ | *Corrosión*: cada vuelta corroe **+0,3 más** que la anterior (1.ª vuelta normal, 8.ª vuelta +2,1). Es una cuenta atrás. | desgaste base ×0,9 · oro ×1,25 · puntuación ×1,12 |
| **Aurora** | ⌇ | *Cosecha*: **+2 ◈ por cada puerta que disparas**. Las puertas se convierten en monedas. | puntuación ×0,96 · oro ×1,1 |
| **Marea** | ≈ | *Creciente*: la **meta sube un 2,5 % cada vuelta** que pasa. Cuanto antes cierres la ciega, más barata sale. | puntuación ×1,2 · combustible +0,1 |

### 30.2 Los dos climas extremos nuevos (tercera ciega de cada ante)

| Clima | Icono | Regla | Números |
|---|---|---|---|
| **Supercélula** | ⛈ | *Dos rayos*: **cada 2.ª vuelta se apagan DOS puertas**, y esa vuelta paga **×2,4**. | puntuación ×1,15 · combustible +0,3 · desgaste ×1,1 |
| **Marea negra** | ≣ | *Creciente negra*: la meta sube **+6 % por vuelta** y cada litro sobrante se paga **×3**. | puntuación ×1,3 · velocidad ×0,95 · combustible +0,2 · `fuelPay` 3 |

### 30.3 Arte de Nyx: siete cielos más

`NYX_WX` pasa de **13 a 20 modelos**. Capas nuevas dibujadas en canvas, sin imágenes externas:

- `giro` (tornado): escombros girando en espiral alrededor de la figura.
- `calma`: motas casi quietas; el único cielo que no se mueve.
- `acida`: gotas corrosivas verdes + velo ácido subiendo desde el suelo.
- `aurora`: cuatro cintas de luz ondulando en la parte alta del retrato.
- `marea` / `mareaNegra`: **línea de agua que sube y baja** con espuma; la negra añade brillos de crudo. En la negra Nyx lleva `mascarilla`; en la supercélula, `pararrayos`.
- `supercelula`: dos frentes de lluvia cruzados y **dos rayos simultáneos** con destello índigo.

### 30.4 Equilibrio

El catálogo nuevo entra **compensado** para no hundir el winrate (primera pasada 26 %, demasiado dura): los mods de `WEATHERS[].mod` se ajustaron hasta volver a la banda.

- Tras el ajuste: `v20-metrics 4` **42 %**, `exploit` **39 %**, `fun-audit 3` **33 %** → **media ≈ 38 %** (objetivo 40 %, ±10 puntos de ruido entre pasadas).
- `wx-mech.js`: **21 comprobaciones**, todas verdes — incluido que tornado cambia las puertas en 31/40 vueltas, que ácida pasa de 1,80 a 3,90 de desgaste en 8 vueltas, que aurora paga exactamente 2 ◈ por puerta (42 ◈ = 2 × 21) y que la marea negra sube la meta ×3,1 más rápido que la marea normal.
- El **sorteo** sigue siendo estanco: el jefe siempre ve un extremo, las ciegas normales nunca lo ven.

### 30.5 Archivos tocados

- `src/core.js`: 7 entradas nuevas en `WEATHERS` (`tornado`, `calma`, `acida`, `aurora`, `marea`, `supercelula`, `mareanegra`), `shuffleSlots()`, `randFilledSlot(run, except)`, `o.deadSlot2`, ramas nuevas en `wxLapPrep` (`giro`, `calma`, `corrosion`, `cosecha`, `marea`, `dosRayos`) y en `wxLapEnd` (corrosión acumulativa, cosecha con `run.wxCosecha`, creciente de meta), y `fireSlot` consultando la segunda puerta apagada.
- `src/ui.js`: 7 modelos en `NYX_WX` + 6 capas de aire nuevas (`giro`, `calma`, `acida`, `aurora`, `marea`, `mareaNegra`, `supercelula`).
- `test/wx-mech.js`: +7 comprobaciones (21 en total) y el helper `driveOne()` para mecánicas acumulativas.
- `test/nyx-clima-shot.js` (**nuevo**, persistente): collage de los 20 climas.
- `test/cielo-blind-shot.js` (**nuevo**): captura de la pantalla de ciega con clima.
- Capturas nuevas: `test/v25-nyx-clima.png` (20 retratos, 2910×1904), `test/v25-ciega-marea.png`, `test/v25-ciega-supercelula.png`.
- `servir.py`: ahora acepta `NO_OPEN=1` (no abre navegador) y manda `Cache-Control: no-store`, para usarlo como servidor de preview.
- `TheLoopler.html`, `jugar-local/` y `TheLoopler-local.zip` regenerados.

### 30.6 Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
node test/wx-mech.js            # 21 comprobaciones de clima
node test/nyx-clima-shot.js     # collage de los 20 cielos -> test/v25-nyx-clima.png
node test/cielo-blind-shot.js   # ciega con marea y con supercélula
```
En el juego: con **tornado**, mira las ranuras al empezar cada vuelta — se recolocan solas. Con **ácida**, aguanta cinco vueltas y verás el desgaste de cada vuelta subir. Con **aurora**, dispara todas las puertas y cuenta el oro. Con **marea**, mira la meta de la ciega subir vuelta a vuelta.

### 30.7 Ajustes rápidos

- Más o menos climas: `WEATHERS` + `NYX_WX` (una entrada y ~20 líneas de dibujo cada uno). El peso se controla con `peso`.
- Dureza de la marea: `WEATHERS.find(w=>w.id==='marea').mec.goalPorVuelta` (0,025) y `mareanegra` (0,06).
- Corrosión: `porVuelta` (0,3). Cosecha: `goldPerGate` (2). Dos rayos: `cada` (2) y `scoreX` (2,4).

### 30.8 Pendiente / decisiones

- **Con 14 normales, cada clima sale menos**: un cielo concreto aparece ~7 % de las vueltas. Si se quiere que los climas "raros" (marea, aurora) se sientan especiales, la palanca es `peso`, no añadir más climas.
- **`marea` es la única mecánica que toca la meta**; si se sube `goalPorVuelta` por encima de 0,05 las ciegas largas se vuelven imposibles (la meta compone). Mantener ahí.
- **Tornado sigue siendo el más "molesto"** para los bots (pierden el orden): para un humano es el más divertido de los nuevos. Si se quiere castigar menos, subir su `score`.

---

## 31 · v25.1 — HOTFIX: «no me deja empezar una run» (botón fuera de pantalla)

**Síntoma:** al abrir el juego no se podía empezar a jugar. Nada de errores de JavaScript: la partida nunca arrancaba.

### 31.1 Causa

La hoja del menú (`#ovSheet`) había crecido hasta **1901 px de alto** (legado, progreso, Nyx, ayudas, 15 circuitos, 9 coches, kits, logros y un bloque largo de «cómo jugar»). El auto-ajuste `fitSheet()` la encogía con `zoom`, pero tenía **un suelo hardcodeado de 0,6**:

```js
const k = Math.max(0.6, (maxV / full) * 0.998);   // ← suelo asesino
```

Con 1901 px y una ventana de 768 px hacía falta 0,386; el suelo forzaba 0,6 ⇒ la hoja seguía midiendo **1142 px** dentro de una ventana de 768. Y como `fitSheet` ponía `maxHeight:'none'`, no había scroll interno: **el botón «Empezar run» quedaba en y≈922, fuera de la ventana y sin forma de alcanzarlo**. Medido en 1024×640, 1280×720, 1366×768 y 1600×900.

### 31.2 Arreglo

1. **Menú en dos columnas**: circuitos a la izquierda, coche + kit a la derecha; logros plegados en un `<details>` y el texto largo de «cómo jugar» se queda en su botón (una línea de atajos en su lugar). Legado y progreso pasan a una fila de dos. El contenido bajó de **1901 px a ~1119 px**.
2. **`fitSheet()` con criterio**: si cabe, no toca nada; si hay que encoger poco (<20 %), encoge y sigue siendo legible; el **menú** (pantalla de navegación) se queda a tamaño normal con scroll interno y **la barra de acción pegada abajo**; el **juego** (build, ciega, tienda, muerte) se encoge hasta **0,55** antes de permitir scroll, para no romper la regla de «cero scroll para interactuar». Suelo anterior 0,6 → ahora el zoom se calcula también en horizontal.
3. **La barra de acción nunca se queda dentro de una columna invisible**: en las hojas con scroll, el último `.btnrow` se sube al final de la hoja y se reserva su hueco con `padding-bottom`, así que siempre está a la vista y clicable.
4. CSS `v25.1b/c/d`: tarjetas de circuito con miniatura de 46 px, ayudas en una fila, tira de Nyx compacta y barra pegada en cualquier hoja.

### 31.3 Prueba de regresión nueva

`test/clickable.js` — **50 comprobaciones en 5 tamaños** (1024×640, 1280×720, 1366×768, 1600×900, 1920×1080). En cada tamaño exige:

- que «Empezar run» esté **dentro de la ventana** y que `elementFromPoint` devuelva ese mismo botón (clicable de verdad);
- que el camino normal con clics reales (**Empezar run → ayuda → Jugar ciega**) deje al coche dando vueltas;
- que la barra de acción de **tienda, ciega, muerte, pausa, ajustes y menú** esté a la vista con todos sus botones alcanzables;
- que no haya **ningún error de JavaScript**.

Resultado: **TODO OK** en los 5 tamaños. Además se mantienen `noscroll.js` **14/14**, `ui-smoke.js` **0 errores** y `wx-mech.js` **21/21**.

### 31.4 Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/clickable.js   # 50 comprobaciones
node test/noscroll.js
```
A mano: abre `TheLoopler.html`, y en el menú el botón **EMPEZAR RUN** está siempre abajo a la derecha, a la vista, en cualquier resolución.

### 31.5 Archivos tocados

- `src/ui.js`: `openSetup()` (dos columnas, logros plegados, cabecera en una fila) y `fitSheet()` (criterio menú/juego, zoom horizontal, barra de acción reubicada).
- `src/style.css`: apéndices `v25.1`, `v25.1b`, `v25.1c`, `v25.1d`.
- `test/clickable.js` (**nuevo y persistente**).
- `TheLoopler.html`, `jugar-local/` y `TheLoopler-local.zip` regenerados.

### 31.6 Nota para el jugador

Si jugabas con la copia local, **descarga/copia el HTML nuevo**: el archivo antiguo tiene el fallo. El progreso guardado (legado, récord, logros) se conserva, está en `localStorage`.

### 31.7 Corrección del 31 (v25.2): la barra tapaba las tarjetas

El arreglo anterior hacía que el menú **sí** dejara ver «Empezar run», pero dejaba la barra de acción **pegada con `position:sticky` en mitad del contenido**, flotando encima de las tarjetas de circuito y coche (visible en el preview y en cualquier resolución). El `padding-bottom` reservado no bastaba: la barra se anclaba al *padding edge* de la hoja y el contenido asomaba por debajo.

Solución definitiva, con layout en vez de parches:

```css
#ovSheet.menu{display:flex;flex-direction:column;overflow:hidden;max-height:94dvh}
#ovSheet.menu>.mscroll{flex:1 1 auto;min-height:0;overflow-y:auto}
#ovSheet.menu>.btnrow{flex:0 0 auto;position:static;border-top:1px solid #1b2740}
```

- El contenido del menú va en `.mscroll` (caja que se desplaza) y la **barra vive fuera de esa caja**: separación física, cero solapes.
- `fitSheet()` marca la hoja con `.menu` y no aplica zoom ni `maxHeight` inline al menú.
- En pantallas bajas (`max-height:730px`) se ocultan el subtítulo, la chapa de ayuda y la coletilla de Nyx, y las miniaturas bajan a 34 px: se ven **dos filas de tarjetas** en 1024×640.
- Comprobado en sandbox de iframe (el preview) y en `file://`: **0 errores de JS**, `clickable.js` **50/50**, `noscroll.js` **14/14**, `ui-smoke` **0 errores**, `wx-mech` **21/21**.
- Capturas: `test/v25-menu-arreglado.png` (1366×768) y `test/v25-menu-1024.png` (1024×640).

---

## 32 · v26 — menú en pestañas + inmersión del clima

Dos encargos del jugador: **(A)** convertir el menú en pestañas para que no haya *ni scroll interno*, y **(B)** que el clima sea inmersivo: que afecte al fondo y tenga efectos de sonido y visuales propios.

### 32.1 A · Menú en pestañas (Circuito / Coche / Kit)

`openSetup()` ya no apila todo: hay una barra de pestañas con contadores y **solo se renderiza la pestaña activa** (`S.setupTab`, por defecto `circuito`).

- **Circuito** — los **15 circuitos de una vez**, a ancho completo, en tarjetas compactas (miniatura + nombre). La descripción del circuito elegido aparece en una línea bajo la rejilla (`setup-desc`).
- **Coche** — los 9 coches, con su descripción y su candado si toca.
- **Kit** — los 3 kits con sus etiquetas y, plegados, los **logros** (`<details>`, cerrados por defecto).
- A la derecha de las pestañas, un resumen vivo: `Óvalo Solar · Escarabajo · Clásico`.
- La barra `BORRAR PROGRESO / AJUSTES / EMPEZAR RUN` sigue **fuera** de la zona de scroll (`.mscroll`), así que nunca tapa ni se tapa.

Medido con Playwright en 1024×640, 1280×720, 1366×768, 1600×900 y 1920×1080: **overflow 0 px en las tres pestañas** (antes el menú medía 1901 px y no cabía en ninguna). En pantallas de ≤700 px de alto se recorta el adorno (banner de Nyx, chuleta de 3 pasos) para que la rejilla quepa igual.

### 32.2 B · Inmersión del clima: tres capas nuevas

Todo procedural, sin imágenes ni samples. Tres tablas en `src/ui.js`:

| Tabla | Qué controla |
|---|---|
| `WX_SKY` | Paleta del fondo: 3 paradas de degradado, 2 resplandores y color de rejilla. `buildBg()` repinta el abanico de fondo al cambiar de clima (`R.bgWx`). |
| `WX_FX` | Partículas y efectos de pantalla: tipo (`rain`, `snow`, `hail`, `ash`, `ember`, `streak`, `spin`, `spray`, `star`), cantidad, niebla, tinte, agua, rayo, espejismo… |
| `WX_AUD` | Capa de audio ambiental: ruido filtrado (rosa) con LFO, dron grave, chasquidos, campanas, truenos. Entra con *fade* de 1,2 s y se para al pausar o cerrar overlays. |

**Cielo (detrás de la pista)** — tinte del clima, cintas de **aurora**, bandas de **niebla**, espejismo de **calor**, agua que sube en **marea / marea negra**, oscurecimiento de **eclipse**, reflejo mojado con **lluvia**.

**Partículas (delante de todo)** — 150 líneas de lluvia con viento, 170 copos en ventisca, granizo con rebote, ceniza flotante, chispas de calor y asfalto, escombros girando en **tornado**, rocío de mar en **marea** y **rayos** en tormenta y supercélula (destello + dos columnas de luz cada 1,6–4 s, con su **trueno**).

**Audio (procedural)** —

| Clima | Receta |
|---|---|
| lluvia / supercélula | ruido en paso-banda 2,2–2,4 kHz (supercélula con truenos cada 3,4 s) |
| viento / vendaval / tornado | ruido paso-bajo con LFO de rachas (0,13–0,42 Hz) |
| niebla / nieve / ceniza | siseo suave 0,9–1,4 kHz (ceniza con chasquidos) |
| ácida / granizo | siseo 2,4–3,4 kHz + *ticks* aleatorios |
| marea / marea negra | paso-bajo con LFO lento de olas (0,09–0,11 Hz) |
| aurora | campanas pentatónicas lejanas cada 2,6 s |
| eclipse / asfalto | dron grave (90 Hz / 70 Hz + quinta) |
| calor | aire grave con LFO de 0,07 Hz |

Responde a **Ajustes → sonido** (A.on) y se apaga sola al pausar, al abrir un overlay o al morir.

### 32.3 Prueba nueva: `test/wx-immersive.js`

**10 comprobaciones** sobre los 20 climas en el juego real:

- las tres tablas cubren los 20 climas;
- los 20 tienen partículas **o** efecto de pantalla (la niebla no lleva partículas: lleva bandas);
- el audio ambiental **coincide** con el clima en los 20;
- al menos **12 fondos claramente distintos** (medido leyendo el píxel de la esquina del canvas): salieron **19 de 20**;
- **9 tipos** de partícula distintos;
- la supercélula lanza **2 rayos en 5 s**;
- con el sonido apagado no queda capa ambiental;
- el clima más cargado pierde **menos del 25 %** de fps respecto a despejado (medido: **97 %**);
- cero errores de JavaScript.

Resultado: **TODO OK**.

### 32.4 Archivos y capturas

- `src/ui.js`: `WX_SKY` / `WX_FX` / `WX_AUD`, `wxSeedParticles`, `wxSkyLayer`, `wxFrontLayer`, motor de audio `WXA` (`wxAudioStart/Stop/Sync`, `wxRumble`, `wxTick`), ganchos en `draw()`, `buildBg()`, `syncFxState()` y `frame()`; `openSetup()` reescrito con pestañas.
- `src/style.css`: apéndices **v26** (pestañas) y **v26.1** (compactado por altura).
- `test/wx-immersive.js` (**nuevo**), capturas `test/v26-clima-inmersion.png` (12 cielos en juego) y `test/v26-menu-pestanas.png`.
- `TheLoopler.html` (**462 KB**), `jugar-local/` y `TheLoopler-local.zip` regenerados.

### 32.5 Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/wx-immersive.js
node test/wx-mech.js && node test/clickable.js
```
En el juego: en el menú, cambia de pestaña y verás que **no hay scroll** en ninguna. Dentro de una run, espera a que cambie el cielo (cada vuelta puede cambiar) y fíjate en el fondo, la lluvia y el sonido; una ciega de **jefe** con `supercelula` o `eclipse` es la forma más rápida de verlo todo a la vez.

### 32.6 Ajustes rápidos y pendientes

- Dureza visual: `WX_FX[id].n` (número de partículas) y `tint` (intensidad del tinte).
- Volumen por clima: `WX_AUD[id].gain` (0,04–0,22); el trueno tiene su propio `wxRumble(vol)`.
- Un clima nuevo necesita **tres** entradas: `WX_SKY`, `WX_FX` y `WX_AUD` (el test falla si falta alguna).
- Pendiente posible: que el clima module también la música (tempo/filtro) y no solo el ambiente; y un interruptor «clima intenso / sobrio» en Ajustes por si las partículas molestan.

---

## 33 · v27 — rendimiento sin perder calidad (de 8 a 60 fps)

**Petición:** «optimiza el rendimiento, va a muy pocos fps pero que no pierda calidad».

### 33.1 Diagnóstico medido, no adivinado

Primero se instrumentó el juego para medir por separado el coste del **canvas** y el del **compositor CSS** (1366×768, renderizado por software):

| Prueba | fps |
|---|---|
| Con todo por defecto | **8,2** |
| Ocultando la capa CRT (`.crtfx`) | **54,3** |
| CRT visible pero sin `filter:blur` en la psicodelia | **39,4** |
| CRT visible sin la animación de la psicodelia | 16,1 |
| Dibujo del canvas por frame | **0,56 ms** (¡no era el canvas!) |

**Culpable único:** `.crt-psy`. Un `conic-gradient` a pantalla completa (**144 % del tamaño de la ventana**) con `filter: blur(64px) saturate(1.25)` y dos animaciones infinitas, una de ellas animando `filter` — es decir, **reaplicando un desenfoque de 64 px sobre toda la pantalla 60 veces por segundo**, más `mix-blend-mode: screen` en 5 capas apiladas encima de un lienzo que se repinta constantemente. En GPU integrada eso se come el frame; en software lo destroza.

### 33.2 Arreglo en dos frentes (mismo aspecto)

**A · Capas CSS saneadas** (`src/style.css`, apéndice v27):

- La psicodelia ya **no usa blur**: el mismo lavado de color hecho con **radial-gradients** (que ya son suaves por naturaleza) y animando solo **`transform: rotate`** y `opacity` → trabajo del compositor, sin repintar.
- La segunda capa de color cruza opacidades (`psyCycle`) en vez de animar `hue-rotate`.
- La banda rodante se mueve con **`transform: translateY`** en lugar de animar `top`.
- El pulso de combos ahora es solo un cambio de opacidad.

**B · «CRT en canvas»** (modo nuevo, `SET.crtfx`):

El look del tubo se hornea dentro del propio lienzo: **scanlines** alineadas al píxel, **aberración cromática** a los lados, **viñeta**, **lavado de color girando** (con `globalCompositeOperation:'screen'`) y **banda rodante**, todo con **3 `drawImage` + 1 rotación** por frame a partir de imágenes precalculadas. Cuesta **~0,2 ms** en lugar de apilar cinco capas a pantalla completa.

- Ajustes → **«CRT rápido»: Auto / Máxima / Rápido**.
- En **Auto**, si el juego mide **menos de 42 fps en dos muestras seguidas**, se pasa solo al modo canvas y avisa con un aviso. Se guarda en `localStorage`, así que no vuelve a medir en cada arranque.
- **Máxima** deja el CRT en CSS con las capas ya optimizadas; **Rápido** fuerza el CRT del canvas.

Comparativa lado a lado (arriba CSS, abajo canvas): `test/v27-crt-comparativa.png`. La única diferencia perceptible son unas scanlines un pelín más marcadas, coherentes con el look pixelado del juego.

### 33.3 Resultados (medidos en el mismo equipo, renderizado por software)

| Resolución | Antes | Después | Ganancia |
|---|---|---|---|
| 1366×768 | 8,2 fps | **60,4 fps** | ×7,4 (tope de vsync) |
| 1920×1080 | 8,5 fps | **36,3 fps** | ×4,3 |
| 2560×1440 | 4,5 fps | **14,4 fps** | ×3,2 |

- El dibujo del canvas sigue en **0,56–1,24 ms/frame** en las tres resoluciones.
- El clima más cargado (supercélula, 190 partículas + rayos) mantiene el **99 %** de los fps.
- Con GPU real (lo normal en un navegador de escritorio) el modo canvas va sobrado a 60 fps y el modo CSS también.

### 33.4 Optimizaciones extra (regalo, también sin pérdida)

- **La pista se pre-renderiza**: las 8 pasadas de trazo con `lineWidth` 50→29 y la línea de meta se dibujan una vez a un canvas aparte (`buildTrackLayer`) y cada frame es **un solo `drawImage`**. Solo queda animada la línea central discontinua.
- Se cachean los degradados del cielo del clima y de la niebla (antes se creaban en cada frame).
- `applyViewShift()` permite aplicar la sacudida de cámara sin recalcular la vista dos veces.

### 33.5 Prueba nueva: `test/perf.js`

**7 comprobaciones**: el modo rápido es ≥2× el modo CSS (medido ×2,9), llega a 50+ fps a 1366×768 (**60**), el canvas se dibuja en <4 ms (**0,56 ms**), el look sigue entero (cristal presente, capas CSS `off` en modo rápido y disponibles en «Máxima»), la supercélula mantiene el 85 % de los fps (**99 %**) y no hay errores de JavaScript. **TODO OK.**

### 33.6 Archivos tocados

`src/style.css` (apéndice v27) · `src/template.html` (segunda capa de psicodelia) · `src/ui.js` (`CRTC`/`drawCRT`, `crtBuild`, `crtCanvasMode`, `buildTrackLayer`, `applyViewShift`, ajuste `crtfx`, auto-detección, hooks `perf`/`crtInfo`) · `test/perf.js` (**nuevo**) · captura `test/v27-crt-comparativa.png` · `TheLoopler.html` (**471,7 KB**), `jugar-local/` y zip regenerados.

### 33.7 Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/perf.js
```
A mano: Ajustes → **CRT rápido**. En «Máxima» y «Rápido» el juego debe verse igual; el contador de fps (Ajustes) dice cuánto gana tu equipo.

### 33.8 Pendientes

- Si aún va justo en un equipo muy flojo, la siguiente palanca es `Ajustes → calidad` (baja el tamaño interno del lienzo) y `píxel` (2→3), que sí cambian el aspecto.
- El modo canvas podría también hornear el *bloom* del coche y de las puertas (ahora son `shadowBlur` en canvas): quedan pocos, pero sería el siguiente paso si hiciera falta.

---

## 34 · v28 — tres sistemas nuevos: contratos, espectro y el Bucle maldito

Elegiste el pack **«una run más»**: tres piezas que alargan la vida del juego sin tocar el motor de vueltas ni el rendimiento (0 ms de coste por frame, 0 recursos externos).

### 34.1 · CONTRATOS — riesgo opcional antes de cada ciega

En la pantalla de ciega aparecen **3 contratos al azar**. Puedes aceptar uno (o ninguno) y correr con él: aprieta la ciega a cambio de **más oro al cerrarla**. Es la decisión de «¿voy sobrado o aprieto?» que faltaba entre la tienda y la carrera.

| Contrato | Efecto | Prima |
|---|---|---|
| ◍ A ciegas | Sin previsión: no ves rango ni riesgo | ◈ +40 % |
| ◐ Depósito seco | Sales con 2 vueltas menos | ◈ +50 % |
| ⊗ Sin frenos | Empiezas con el motor al 25 % de desgaste | ◈ +35 % |
| ▲ Meta alta | Meta +30 %, pero todo puntúa ×1.25 | ◈ +20 % |
| ◇ Sin propina | El combustible sobrante no se paga | ◈ +90 % |
| ✦ Carrera limpia | Sin trucos ni prima (para jugar tranquilo) | — |

Se aplica una sola vez por ciega (también al usar la revancha) y se borra al pasar a la siguiente. El pago entra en el bono de cierre (`CFG.clearGold`) y en el del combustible sobrante.

### 34.2 · EL ESPECTRO — compites contra tu mejor run

Al acabar una run se guarda su **ritmo por ciega** (puntos y vueltas) en ese circuito. En la siguiente run:

- una **chapa en el HUD** te dice la diferencia en vivo con tu mejor yo en la misma ciega: `ESPECTRO +1 340` / `−900`; si tu mejor run murió antes, pone **ESPECTRO SUPERADO**;
- un **coche espectral** recorre la pista a ese ritmo: si vas por delante se queda atrás, si vas por detrás se te escapa (etiqueta sólo cuando está a menos de 0,7 vueltas, para no ensuciar la pista);
- al morir o ganar, si has hecho más puntos, se guarda el **nuevo espectro** y se te avisa.

Es un sistema de rivalidad con cero contenido nuevo: el rival eres tú, y siempre está a tu altura.

### 34.3 · EL BUCLE MALDITO — el prestigio

Al ganar la run puedes **entrar en el Bucle**: vuelves al primer circuito **con una carta de tu build** y aceptando **una maldición más**, y todo puntúa **+30 % por cada vuelta del Bucle** (×1,30 · ×1,60 · ×1,90…).

| Maldición | Precio |
|---|---|
| ▼ Peso muerto | Meta +12 % en cada ciega |
| ◐ Sed | Una vuelta menos de combustible por ciega |
| ◈ Tasa | Todo el oro que ganas −18 % |
| ✖ Óxido | Empiezas cada ciega con 12 de desgaste |
| ≋ Eco | Meta +8 %, pero todo puntúa ×1.15 |

Las maldiciones **se acumulan para siempre** y se ven en el menú (`BUCLE n en curso`) con un botón para abandonar. Si mueres, el Bucle se rompe y vuelves al modo normal; el récord de Bucle se guarda. Se elige siempre entre las maldiciones que aún no cargas, así que la décima vuelta es una barbaridad… a propósito.

### 34.4 · Cómo queda el ritmo de juego

- El contrato añade **una decisión de 2 segundos** por ciega (apretar o asegurar) sin alargar la run.
- El espectro convierte cada run en una **carrera contra tu marca**, que es lo que hace que apetezca la siguiente.
- El Bucle es el objetivo a largo plazo: la primera victoria deja de ser el final.

### 34.5 · Archivos tocados

`src/core.js` (`CONTRACTS`, `CURSES`, `contractOffers`, `applyContract`, `curseOffers`, `loopMods`, `loopScore`; multiplicadores en `doLap`; curva del espectro; `createRun` con `loop`/`curses`/`carry`) · `src/ui.js` (`spectreInfo`, `drawSpectre`, `saveGhost`, chapa del HUD, elección de contratos, `openLoop`, aviso de Bucle en el menú) · `src/template.html` (`#spectre`) · `src/style.css` (bloque v28) · `test/v28.js` (**nuevo**, 21 comprobaciones) · capturas `test/v28-contratos.png`, `v28-espectro.png`, `v28-victoria.png`, `v28-bucle.png` · `TheLoopler.html` (**498,3 KB**), `jugar-local/` y zip regenerados.

### 34.6 · Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v28.js
```
A mano: **Menú → Empezar run** (verás los 3 contratos en la pantalla de la primera ciega) · juega una run y déjate morir para generar tu espectro · vuelve a empezar y mira la chapa de arriba a la izquierda · en la pantalla de victoria pulsa **Entrar en el Bucle**.

### 34.7 · Pruebas

- `test/v28.js`: **21/21** — 3 contratos sin repetir, marca al pulsar, efecto real (meta 391→508 con «Meta alta»), prima armada; espectro guardado al morir y diferencia correcta al volver; Bucle con carta heredada + maldición + ×1,30 puntos; maldiciones que aprietan (meta 391→438, desgaste 0→12); hoja sin desbordes y cero errores de JavaScript.
- Batería completa en verde: `clickable` (5 tamaños), `noscroll` (cero scroll), `ui-smoke` (0 errores), `wx-mech` (14 climas + 6 extremos), `wx-immersive` (20 climas), `perf` (7/7).
- `balance.js` no cambia: el bot no acepta contratos, así que el juego sigue igual de duro (etapa media 8,94).

### 34.8 · Pendientes / siguientes ideas

Del menú de ideas quedan libres: **desafío diario con semilla** (raya), **Nyx adaptativa** (castiga tu arquetipo dominante), **desguace del legado** (gastar legado en mejoras elegidas) y **más contenido** (3 circuitos con reglas raras, 12 cartas, 6 puertas).

---

## 35 · v29 — desafío diario con semilla (una run igual para todos, sin internet)

Segunda pieza del menú de ideas. Es el sistema que más engancha a largo plazo y el único que exigía tocar el azar del núcleo, así que se ha hecho con cuidado.

### 35.1 · Azar sembrable (la base técnica)

Todo el azar del `core` (climas, jefes, ambientes, tienda, combos, súper vueltas) pasa ahora por un **PRNG propio** (`mulberry32`) que puede arrancar con una semilla:

```js
C.setSeed(962852598)   // run reproducible
C.setSeed(null)        // vuelve al azar del navegador (juego normal)
```

- **21 llamadas** a `Math.random()` sustituidas dentro de `core.js`; `ui.js` mantiene el azar para lo visual (partículas, chispas, temblores), que no afecta al juego.
- Con la misma semilla y las mismas entradas, la run es **idéntica**: mismo clima, mismos jefes, misma tienda, mismos puntos.

### 35.2 · La semilla sale de la fecha

`C.dailyInfo('2026-11-08')` → hash FNV-1a de `loopler-daily:2026-11-08` → **semilla 962852598**, y de ella salen también el **circuito, el coche y el kit**:

| Día | Semilla | Circuito | Coche | Kit |
|---|---|---|---|---|
| 2026-11-08 | 962852598 | Infinito | Rayo | Turbo |
| 2026-11-09 | 979630217 | Ocho Cruzado | Rayo | Clásico |
| 2027-03-14 | 2338875225 | Óvalo Solar | — | — |

Sin servidores, sin conexión: dos personas con el mismo día juegan exactamente lo mismo.

### 35.3 · Un intento al día, con racha

- Botón **◈ Diario** en el menú (junto a «Empezar run»), con la racha a la vista.
- Hoja del desafío: circuito, coche, kit y **semilla** del día, racha, tu mejor diario, el día de hoy y el premio; debajo, tus **últimos días**.
- Un solo intento: al empezar, el juego **desactiva la revancha** (`run.noRetry`) y la revancha tampoco se hereda de una run anterior (se limpia el snapshot al arrancar).
- Termines como termines, al morir o ganar: puntos del día, **racha** (sube si jugaste ayer, vuelve a 1 si rompiste la cadena) y **legado +◈ (5 + racha, tope 15)** por presentarte.
- Jugado el día: el botón pasa a **✓ Diario** y la hoja ya no deja jugarlo (sí enseña tu resultado y la tabla).

### 35.4 · Qué aporta

- Al jugar todos lo mismo, **tu puntuación es comparable**: aparece la conversación («¿cuánto has hecho hoy?»).
- La **racha** es el motivo de abrir el juego cada día aunque tengas 10 minutos.
- El legado del diario **acelera los desbloqueos** sin regalar la run: se cobra por jugar, no por ganar.
- Detalle bonito con el resto de la v28: como la semilla fija climas y jefes, el **espectro** y los **contratos** del diario también son idénticos para todos.

### 35.5 · Archivos tocados

`src/core.js` (PRNG `rnd01`/`setSeed`/`getSeed`/`seedOf`, `dailyInfo`, 21 sustituciones de `Math.random`) · `src/ui.js` (`KEY.daily`, `S.daily`, `todayKey`, `dayLabel`, `finishDaily`, `openDaily`, botón en el menú, aviso en la hoja de ciega, `run.daily`/`run.noRetry`, limpieza de snapshot al arrancar) · `src/style.css` (bloque v29) · `test/v29.js` (**nuevo**, 19 comprobaciones) · `test/_deps.sh` (**nuevo**: reinstala Playwright/Chromium en `/tmp`) · capturas `test/v29-diario.png`, `v29-diario-ciega.png`, `v29-diario-fin.png` · `TheLoopler.html` (**509,6 KB**), `jugar-local/` y zip regenerados.

### 35.6 · Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
sh test/_deps.sh
PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v29.js
```
A mano: **Menú → ◈ Diario → Jugar el desafío**. Verás la semilla del día en la hoja de la primera ciega. Termina la run (o déjate morir) y vuelve al menú: el botón ya pone **✓ Diario** y la hoja muestra tu puntuación, la racha y el historial.

### 35.7 · Pruebas

- `test/v29.js`: **19/19** — la semilla se repite y cambia con la fecha; **determinismo real** (dos runs con la misma semilla dan el mismo clima, puntos, vueltas y tienda; con otra semilla no); un intento al día; sin botón de revancha; legado pagado; menú marcado como ✓; racha 3 → 4 al día siguiente; historial y mejor diario; cero errores de JavaScript.
- Batería completa en verde: `clickable` (5 tamaños), `noscroll` (cero scroll), `ui-smoke`, `wx-mech`, `wx-immersive`, `perf`, `v28`, `v29`.
- **Tests endurecidos** (el sandbox de este turno tiene 2 vCPU y GPU emulada, y los fps oscilaban un 40 % entre medidas seguidas): las dos comprobaciones de fluidez del clima ya no usan fps absolutos sino **trabajo por frame** medido por el propio juego (`__L.perf`): *supercélula ×2,0–2,2 de trabajo y 1,4–2,5 ms/frame*. La prueba de «fondos distintos» ahora muestrea **tres esquinas** en vez de una (19 de 20 cielos distintos, antes daba falsos negativos por fase de animación).
- `balance.js`: etapa media **9,77** (antes 8,94) — el bot no juega diarios ni contratos; el rango sigue dentro del objetivo.

---

## 36 · v30 — Nyx adaptativa: te lee y te quita la muleta

Tercera idea del menú. **No es una IA**: son **seis contadores**. Al cerrar cada ciega, Nyx mira *en qué te has apoyado* y, si tienes una muleta clara, te la quita en la ciega siguiente con una regla propia y una frase suya.

### 36.1 · Qué vigila (una vuelta a la vez)

| Hábito | Se cuenta cuando… | Contramedida | Efecto real |
|---|---|---|---|
| ✥ Coches fantasma | llevas 4+ fantasmas | **Coro vacío** | los fantasmas puntúan la mitad |
| ⊘ Combinaciones | 2+ combos en la vuelta | **Pista en silencio** | las combinaciones dan la mitad de multiplicador |
| ◈ Oro guardado | 60+ de oro | **Peaje** | sin intereses al cerrar y meta +5 % |
| ⚠ Velocidad | 1,35× la velocidad base | **Zona roja** | +50 % de desgaste por vuelta |
| ▤ Cartas | 6+ cartas en el build | **Revisión técnica** | −10 % de puntuación y meta +5 % |
| ▮ Puertas mejoradas | nivel medio ≥ 2 | **Aduana** | la meta sube un 15 % |

### 36.2 · Las reglas de la casa (para que sea justa)

- **No te lee antes de la tercera ciega** ni con menos de 4 vueltas: primero te deja jugar.
- Sólo actúa si la muleta aparece en **≥65 % de tus vueltas**; si juegas variado, no hay castigo.
- **Nunca repite** el mismo golpe dos veces seguidas: si insistes en lo mismo, alterna.
- En **ciegas de jefe** no toca la regla del jefe (sería el caos): sólo **aprieta la meta un 8 %**.
- Todo se anuncia **antes** de correr: en la tienda (*«te ha leído»*) y en la hoja de la ciega, con la regla y el porcentaje de vueltas que delataron tu muleta.

### 36.3 · Cómo se nota jugando

- La build deja de ser una respuesta única: si te apoyas en fantasmas al 80 %, la siguiente ciega te los recorta y tienes que **cambiar de plan** (o saltarte la ciega, o meterle un contrato).
- Da una **narrativa gratis**: Nyx deja de ser decorado y comenta lo que has hecho de verdad («Muy bonitas tus cadenas. Esta vuelta las he borrado»).
- Y abre una decisión nueva en la tienda: ¿refuerzo mi arquetipo (y como otra contramedida) o diversifico para que no me lea?

### 36.4 · Ajuste de dificultad (medido)

La primera versión castigaba a cero (fantasmas sin puntuar, combos a ×1) y bajó la etapa media del bot de **9,77 → 7,38** (−24 %): demasiado, con el objetivo de run de 20-30 min. Se suavizó a *«la mitad»* y el umbral subió a 65 % de vueltas: **9,01** de media (−8 %), con más variedad entre circuitos (4,6 – 13,6). Está en `NYX_THRESHOLD`, `NYX_MIN_LAPS`, `NYX_BOSS_GOAL` y en la tabla `NYX_COUNTERS` para retocar.

### 36.5 · Archivos tocados

`src/core.js` (`NYX_COUNTERS`, `NYX_BY_HABIT`, `nyxRead`, `run.hab` por vuelta, `run.nyxNext`/`run.nyxNow`/`run.nyxGoal`, aplicación en `applyBlind` y `startStage`, `ghostHalf`/`comboHalf` en `doLap`) · `src/ui.js` (aviso en la tienda, bloque «NYX TE HA LEÍDO» en la hoja de ciega, banner al empezar, hooks `nyxCounters`/`nyxNow`/`nyxNext`/`nyxForce`) · `src/style.css` (bloque `.nyxread`) · `test/v30.js` (**nuevo**, 14 comprobaciones) · capturas `test/v30-nyx-tienda.png`, `v30-nyx-ciega.png` · `TheLoopler.html` (**517,5 KB**), `jugar-local/` y zip regenerados.

### 36.6 · Cómo probarlo

```bash
cd /home/user/loopler-html
python3 build.py
sh test/_deps.sh
PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers node test/v30.js
```
A mano: juega apoyándote en algo (por ejemplo, sube fantasmas con *Coro Espectral* o encadena combos) y mira la tienda tras la tercera ciega: Nyx te dice **qué** te va a quitar. Desde consola, `__L.nyxForce('fantasma')` + `__L.C.nextStage(__L.S.run)` lo fuerza para verlo en un segundo.

### 36.7 · Pruebas

- `test/v30.js`: **14/14** — no lee antes de la ciega 3 ni sin muleta clara; detecta fantasmas y combos; no repite golpe; las cuatro contramedidas measurables funcionan (fantasmas 661 → 410 pts, combo ×1,15 → ×1,07, desgaste 5 → 6, meta 391 → 450); entra como ambiente de la ciega siguiente; en jefe sólo sube la meta; se ve en tienda y en la hoja; cero errores. Se ejecutó 3 veces seguidas con resultado idéntico (semilla fija).
- Batería completa verde: `clickable`, `noscroll`, `ui-smoke`, `wx-mech`, `wx-immersive`, `perf`, `v28`, `v29`, `v30`.

### 36.8 · Pendientes

Quedan del menú: **desguace del legado** (gastarlo en mejoras elegidas, no por umbral) y **más contenido con reglas raras** (bucle infinito, pista que se estrecha, sin boxes). Con Nyx dentro, el siguiente movimiento natural es el desguace: da una razón meta para seguir jugando cuando ya has visto todas las contramedidas.

---

## 37 · v31 — el resentimiento de Nyx (idea 12) y su boca sucia

### 37.1 · RESENTIMIENTO 0-100 (se guarda entre runs)

Idea 12 del plan, ya dentro. Una barra que **no se resetea** al morir: cuanto más la humillas, más se pica — y más paga cuando le aguantas la jugada. Riesgo y premio en la misma cifra.

| Nivel | Nombre | Te lee a partir de | Paga | Meta de jefe |
|---|---|---|---|---|
| 0 (0-19) | Ni te conoce | 75 % de vueltas con la muleta | +0 % | +4 % |
| 1 (20-44) | Le caes mal | 68 % | +4 % | +7 % |
| 2 (45-69) | Te tiene fichado | 60 % | +9 % | +10 % |
| 3 (70-89) | Está picada | 50 % | +15 % | +14 % |
| 4 (90-100) | Le has tocado el motor | 42 % | +22 % | +20 % |

**Sube:** +7 por cerrar una ciega en la que te había puesto una contramedida, +10 por tumbar un jefe, +15 por ganar la run. **Se ve** en el menú (chapa `☠ 86 · Está picada`) y en la pantalla de fin, con lo que cambia a partir de ahora.

Esto arregla el techo que tenía la v30: antes, una vez vistas las seis contramedidas, Nyx dejaba de sorprender. Ahora **la misma build se enfrenta a una Nyx distinta** según lo que la hayas tocado.

### 37.2 · Su boca, arreglada

Todas sus frases se reescribieron en **jerga de barrio**, sin poesía de folleto:

| Antes | Ahora |
|---|---|
| «Te veo, motora. Ese chasis suena a chatarra.» | «Menudo cacharro traes, chaval. Eso suena a chatarra con ruedas.» |
| «¿Ese es tu motor? Qué tierno.» | «¿Eso es un coche o un carrito de la compra con pegatinas?» |
| «La niebla es mi cortina: se levanta cuando yo quiero.» | «Aquí la niebla la pongo yo, y la quito cuando me ronca.» |
| «…Imposible. Repite la carrera.» | «¿Pero qué cojones…? Repite eso. Ahora.» |
| «Un combo no gana una carrera.» | «Un combo de mierda no te salva del desguace.» |

Y dos pools nuevas que **sólo salen si está picada** (resentimiento ≥45 y ≥90): *«Te tengo fichado, tronco. Sé hasta cuándo aguantas»*, *«Me has tocado el motor, cabrón. Ahora corre con el mío»*, *«No vas a salir del garaje con las ruedas puestas»*. Registro: piloto chulesca de barrio, grosera pero sin insultos de identidad ni violencia explícita.

### 37.3 · Archivos tocados

`src/core.js` (`NYX_TIERS`, `nyxTier`, `NYX_HEAT`, `run.nyxHeat`/`nyxUmbral`/`nyxPay`/`nyxHeatGain`, pagos y metas por nivel) · `src/ui.js` (60 frases reescritas + pools `picada`/`picadaMax`, `nyxPick` sensible al resentimiento, `applyNyxHeat`, `nyxHeatHTML`, chapa en el menú, hooks `nyxHeat`/`nyxSayTest`) · `src/style.css` (`.heat`, `.nyxread.heats`) · `test/v31.js` (**nuevo**, 17 comprobaciones) · `IDEAS-20.md` (ficha 12 actualizada + sección nueva **«Modos de juego: exploración y razonamiento»**) · capturas `v31-menu.png`, `v31-fin.png` · `TheLoopler.html` (**524,6 KB**), `jugar-local/` y zip regenerados.

### 37.4 · Pruebas

`test/v31.js` **17/17**: los cinco cortes (20/45/70/90) y sus tres efectos monótonos; el umbral cambia de verdad (50 % de muleta no te lee con la barra fría, sí con la barra alta; 80 % siempre); +7 al aguantar una contramedida y +0 al cerrar una ciega normal; se guarda entre partidas (62 → 86 al morir, y la run nueva hereda el nivel); la pantalla de fin lo cuenta; el menú lleva la chapa; **jerga en 36 de 60 frases y cero frases de folleto**; la bilis extra aparece con la barra alta; cero errores y cero desbordes.

Batería completa verde: `v28`, `v29`, `v30`, `v31`, `clickable`, `noscroll`, `ui-smoke`, `wx-mech`, `wx-immersive`, `perf`. `balance.js`: etapa media **9,95** (objetivo 9 ±1).

### 37.5 · Modos de juego (documento)

En `IDEAS-20.md` hay ahora una sección entera: los **8 candidatos** (temporada, contrarreloj, laboratorio de puzles, arquetipo forzado, duelo 1v1, hot-seat…) con la decisión nueva que aporta cada uno, duración, sinergias con el diario/Bucle/Nyx, coste, riesgo y veredicto. Resumen del razonamiento:

1. **Arquetipo forzado** primero (coste casi cero, cambia todo y hace más interesante a Nyx).
2. **Contrarreloj** después (3 minutos, mismo motor, encaja con el diario).
3. **Temporada** al final (necesita 20 circuitos para no repetir).
4. **Laboratorio de puzles** si aceptas una segunda puerta de entrada.
5. **Duelo 1v1**: pospuesto; la revancha de Nyx da la misma fantasía por 1/10 del coste. **Hot-seat: descartado.**

---

## 38 · v32 — Modos de juego (5 de noviembre de 2026)

Primera versión que **no añade objetos, sino formas de jugar**. Cinco modos que cambian la *restricción* —qué se pierde si fallas— y no el motor: la misma ciega, el mismo `doLap`, la misma tienda.

| Modo | Icono | Duración | Qué cambia | Qué se pierde |
|---|---|---|---|---|
| **Clásica** | ▦ | 20-30 min | nada, es la run de siempre | lo de siempre |
| **A la fuerza** | ◈ | 20-30 min | te sortean un arquetipo; si lo mantienes, todo puntúa **×1,3** | el bonus, hasta la vuelta siguiente |
| **Vuelta rápida** | ◷ | 2 min | una sola ciega de **90 s** y depósito de 26 vueltas, sin tienda | el reloj no perdona |
| **Temporada** | ⇉ | 15-20 min | **5 circuitos** encadenados, 1 ciega por circuito y tienda entre medias | un circuito perdido termina la temporada |
| **Duelo** | ⚔ | 20-30 min | **Nyx corre a la vez** con su propia máquina | si cruza la meta antes que tú, se acabó |
| **Laboratorio** | ⊞ | 1-3 min | 8 puzles de una ciega con build fija | nada: se reintenta |

### 38.1 · Qué se ha añadido, modo por modo

**A la fuerza (H).** Al empezar se sortea uno de **6 arquetipos**: *Con coro* (2+ coches fantasma), *Encadenado* (1+ combinación por vuelta), *Banquero* (no bajar de 40 de oro), *A fondo* (velocidad ≥1,2× la base), *Lleno de puertas* (75 % de ranuras ocupadas) y *Biblioteca* (4+ cartas). Se comprueba **en cada vuelta**, así que el bonus va y viene: la chapa del HUD se pone verde o roja en directo. Es el modo que obliga a jugar fuera de tu zona y el que hace más interesante a Nyx, porque tu muleta cambia de run a run.

**Vuelta rápida (F).** Sprint: `CFG.rushTime = 90` segundos, `CFG.rushLaps = 26` de depósito, **sin tienda** y una sola ciega. La meta **no es la del ante**: es una tabla por circuito, `CFG.rushGoalByTrack`, medida con un piloto pasivo (mediana de 9 semillas con el kit de serie, redondeada). Así el mismo sprint es justo en el óvalo (970) y en La Gema (1760), que da muchas más vueltas por minuto. Si el reloj llega a cero, `run.rushOut` y a la pantalla de fin con la cuenta de lo que faltó.

**Temporada (E).** Cinco circuitos distintos (el primero es el que eliges en el menú), una ciega grande por circuito y una tienda entre medias. Tiene **curva propia**: `CFG.seasonStep = 2,12` sobre la meta base — no la del ante, porque cinco tiendas no dan para el salto de ante — y los cierres pagan `CFG.seasonGoldK = 1,8`. Avanzar conserva build y oro, cambia `run.track` y repinta la pista (`run.trackChanged`). Ganar el quinto circuito es la victoria de la temporada.

**Laboratorio (G).** Ocho puzles, cada uno con circuito, coche, puertas, cartas y reliquias fijas y una meta. **La meta está calibrada al 75-80 % de lo que da esa build en simulación pasiva**, así que se gana jugando bien, no esperando. Se abre desde el menú (*Laboratorio ▸*), guarda **récord e intentos por puzle** en `meta.lab` y el orden del catálogo es por dificultad: *Dos puertas, una meta* → *El orden importa* → *El puente* → *Sin frenos* → *Cadena de tres* → *Un fantasma ayuda* → *La vuelta perfecta* → *Coro completo*.

**Duelo (I).** Nyx compite con una máquina equivalente: arranca con el **5 %** de la meta (`CFG.duelStart`) y suma un tramo por cada vuelta que cierras, calibrada para llegar en `CFG.duelK = 0,95` × tus vueltas previstas. El HUD lleva una **barra doble** (tú en verde, ella en rojo) y la diferencia en puntos. Si cruza la meta antes, `run.duelLost` y frase suya en la pantalla de fin.

### 38.2 · Constantes ajustables (todas en `CORE.CFG`)

| Constante | Valor | Para qué |
|---|---|---|
| `rushTime` | 90 | segundos de la Vuelta rápida |
| `rushLaps` | 26 | depósito del sprint (vueltas) |
| `rushGoal` / `rushGoalByTrack` | 900 / tabla 15 | meta del sprint (por circuito) |
| `seasonLegs` | 5 | circuitos de una Temporada |
| `seasonStep` | 2,12 | crecimiento de la meta por circuito |
| `seasonGoldK` | 1,8 | multiplicador de oro en los cierres de temporada |
| `archMult` | 1,3 | bonus por mantener el arquetipo |
| `duelK` | 0,95 | ritmo de Nyx (menos = llega antes) |
| `duelStart` | 0,05 | ventaja de salida de Nyx (% de la meta) |

### 38.3 · Equilibrio medido (bot de `test/balance.js`, 60 runs por modo, semillas fijas)

| Modo | Victorias | Etapa/circuito medio |
|---|---|---|
| Clásica | 4/60 | 9,93 |
| A la fuerza | 12/60 | 12,82 |
| Temporada | 20/60 | 4,83 (de 5) |
| Duelo | 4/60 | 9,20 (26 derrotas por Nyx) |
| Vuelta rápida | ~60 % de sprints ganados sin tocar nada | — |
| Laboratorio | 4-6 de 8 puzles por run pasiva | — |

A la fuerza es el modo «expresivo» (más profundo) y el duelo el «duro» (misma profundidad, otra forma de perder). La temporada es la run corta y ganable; el sprint y los puzles son de 2 minutos.

### 38.4 · Un bug de verdad encontrado por el camino

El test de integridad de datos de v32 destapó que **el kit Comercio pedía una puerta que no existe** (`dorada`): al elegirlo, `fireSlot` reventaba con `Cannot read properties of undefined`. Estaba así desde que se añadieron los kits. Ahora el kit es `puntos / oro / interes`, y `test/v32.js` comprueba que **todos** los ids de kits, puzles, cartas y reliquias existen.

### 38.5 · De la tabla maestra: semilla compartible e historial (filas 15 y 17)

Ya que el motor de modos estaba abierto, entraron dos filas baratas de `IDEAS-20.md`:

- **Semilla compartible (#15).** Botón **⚄ Semilla** en el menú → campo numérico, «Al azar» y «Aleatoria». La semilla entra en `createRun` por `C.setSeed()` y se guarda en `run.seed` (se ve en el aviso al empezar y en el historial). Con la misma semilla salen el mismo circuito, el mismo clima, los mismos jefes y la misma tienda: dos personas juegan la misma run **sin red**. Se persiste en `loopler_seed`.
- **Historial de runs (#17).** Las últimas **20** runs (modo, circuito, coche, puntos, semilla, fecha, ganada o no) en `meta.history`, con una lista en la pantalla de **Progreso** y el récord por modo debajo.

### 38.6 · Archivos tocados

`src/core.js` (`MODES`/`MODE_BY_ID`, `ARCHS`/`ARCH_BY_ID`, `LABS`/`labById`, `createLabRun`, `seasonInfo`, `advanceSeason`, ramas de modo en `createRun`/`startStage`/`doLap`/`step`, `CFG` de modo, kit Comercio arreglado) · `src/ui.js` (selector de 6 modos, `modeStripHTML`, chapa `modeHudHTML`, carteles `modeKickerHTML`, pantalla del Laboratorio con rejilla y récords, pantallas propias de ciega para puzle y sprint, remates de fin y victoria por modo, tienda de temporada, hooks `modes`/`modeInfo`/`setMode`/`openLab`/`labList`/`startLab`/`archPick`/`seed`/`history`, persistencia `loopler_seed` y `meta.history`) · `src/style.css` (`modestrip`, `modechip`, `modeinfo`, `modehud`/`mh-*`, `modekick`, `labgrid`/`labcard`) · `src/template.html` (`#modeHud`, cabecera v32) · `test/v32.js` (**nuevo**, 26 comprobaciones) · `test/balance.js` (acepta `mode`) · capturas `v32-menu.png`, `v32-lab.png`, `v32-lab-run.png`, `v32-rush.png`, `v32-duel-blind.png`, `v32-duel-run.png`, `v32-season-blind.png`, `v32-progreso.png`, `v32-semilla.png` · `IDEAS-20.md` (tabla maestra con estado) · `INSPIRACION.md` (**nuevo**) · `TheLoopler.html` (**576,4 KB**), `jugar-local/` y zip regenerados.

### 38.7 · Pruebas

`test/v32.js` **54/54**: los 6 modos y sus duraciones; cifras sanas en los 6 (ni un NaN — esto pilló un `rushLaps` perdido); integridad de ids (kits, puzles, cartas, reliquias); los 6 arquetipos se cumplen y se dejan de cumplir; el reloj baja, la meta gana y el tiempo agota; 15 metas de sprint; la temporada son 5 circuitos distintos, empieza por el elegido, la pista cambia y la build se conserva; Nyx suma, tiene ventaja de salida y te elimina si llega; los 8 puzles colocan su build entera y sus metas son alcanzables; el menú pinta 6 chips **sin scroll**; la rejilla del Laboratorio; empezar un puzle deja la chapa en el HUD; reloj y barra de Nyx en carrera; temporada en la tienda y en el HUD; la semilla se guarda, se ve en el menú y **dos runs con la misma semilla salen iguales** (circuito y clima) mientras otra semilla cambia la run; el historial apunta la run al morir con su modo, circuito y semilla y se ve en Progreso; cero errores de página.

Batería completa verde: `v28`, `v29`, `v30`, `v31`, `v32`, `clickable`, `noscroll`, `ui-smoke`, `wx-mech`, `wx-immersive`, `perf`. `balance.js`: etapa media **9,69**.
