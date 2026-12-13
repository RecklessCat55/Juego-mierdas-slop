# Informe de exploración · v32 «modos de juego»

> Qué se ha jugado, qué se ha tocado, qué ha salido. Fecha: 5 de noviembre de 2026.
> Build explorada: `TheLoopler.html` **576,4 KB** (v32). Semillas y comandos en el anexo.

---

## 1 · Cómo se ha explorado

Tres pasadas, porque una sola no basta para separar «el motor está mal» de «la UI no deja».

| Pasada | Herramienta | Qué mide | Volumen |
|---|---|---|---|
| **A · motor** | `test/balance.js` + bot propio por modo, sin navegador | economía, curvas de meta, por qué muere una run, efecto de cada perilla | 3-6 semillas por modo + 24 runs de laboratorio |
| **B · UI de los 6 modos** | Playwright sobre el HTML real | que cada modo se pueda **empezar, jugar, comprar, pausar y terminar** desde los botones | 6 run completas + 55 acciones dirigidas |
| **C · funcionalidades sueltas** | Playwright + hooks `__L` | menús, ajustes, semilla, diario, progreso, jefe, revancha, contratos, logros, CRT, teclado | 30 comprobaciones |

Lo que **no** se ha podido explorar en vivo y se apoya en los tests automáticos: **Bucle maldito** (`test/v28.js`, sólo se entra ganando una run), **modo sin fin** (`test/ui-smoke.js`), **música procedural** (`test/v31.js`, requiere audio real). Todo lo demás se ha tocado con clic.

---

## 2 · Cobertura funcional (lo que se ha tocado y lo que ha dicho)

| Funcionalidad | Cómo se probó | Resultado |
|---|---|---|
| Selector de 6 modos | clic en cada chip | ✅ 6/6 arrancan y pintan su cartel |
| Cartel de modo por pantalla | lectura del `#ovSheet` | ✅ rush/temporada/duelo/arquetipo/laboratorio; clásica no lleva (correcto) |
| Chapa de modo en el HUD | `#modeHud` durante la carrera | ✅ reloj, barra de Nyx, circuitos, arquetipo y puzle |
| Panel de 5 pestañas | clic puertas/ranuras/cartas/reliquias/combos | ✅ todas pintan |
| Auto (colocar todas) | botón y tecla `A` | ✅ |
| Intercambiar ranuras | dos clics en ranuras | ✅ |
| Vender puerta | `✕` en el panel | ✅ (y ver punto 4.2, es un problema en modo puzle) |
| Tienda: carta gratis | `[data-card]` | ✅ |
| Tienda: reliquia | `[data-charm]` | ✅ |
| Tienda: comprar puerta | `[data-gate]` | ✅ |
| Tienda: subir carta / compactar / vueltas extra | `[data-cup]`, `[data-compact]`, `[data-boxes]` | ✅ |
| Tienda: reroll y saltar draft | `#btnReroll`, `#btnSkip` | ✅ |
| Tienda: recompensa de jefe | `[data-br]` | ✅ |
| **Contrato opcional** | pantalla de ciega, `[data-c]` | ✅ 3 ofertas, se selecciona, se aplica al correr y paga (+90 % verificado: cierre 67 ◈) |
| Ciega de jefe | `__L.boss()` | ✅ *El Contador*, con regla y cara de Nyx |
| Contramedida de Nyx | `nyxread` en tienda/ciega | ✅ vista en partida |
| Revancha de 1 ciega | morir y `#btnRetry` | ✅ restaura ciega y build |
| Espectro | `__L.ghost()` | ⚠️ sólo se guarda si **mejoras**; una muerte mala no genera fantasma (por diseño, pero sorprende) |
| Semilla compartible | `#btnSeedTab` → campo, al azar | ✅ 5 dígitos al azar, se aplica y se ve en el menú |
| Historial de runs | `#btnProg` | ✅ lista con modo/circuito/puntos/semilla |
| Desafío diario | `#btnDaily` | ✅ semilla del día, circuito y coche sorteados |
| Progreso y desbloqueos | `#btnProg` | ✅ 22 tarjetas con barra |
| Logros | pestaña kit → `details` | ✅ 15 entradas |
| Ajustes | `#btnSetFromMenu` | ✅ 8 grupos (sonido, calidad, música, volumen, píxel, CRT, suavizado, movimiento) |
| CRT en caliente | `__L.setCrtFx('canvas')` | ✅ cambia sin recargar |
| Sonido on/off | `#btnSound` | ✅ |
| **Teclado** | Espacio / 1·2·4 / A / H / Esc | ⚠️ **`H` no hace nada** (ver 4.1) |
| Modo sin fin | `test/ui-smoke.js` | ✅ (no explorado en vivo) |
| Bucle maldito | `test/v28.js` | ✅ (sólo accesible ganando) |

---

## 3 · Una run por modo (datos reales)

### 3.1 · ▦ Clásica — «la vara de medir»

- **Bot, 3 semillas**: muere en **etapa 4-5 (ante 2)** a los 94-199 s de simulación, 3-4 tiendas, 5.7k-14.9k puntos, 28-46 vueltas. **Las tres mueren por depósito**, ninguna por desgaste: el límite real es el combustible (coherente con la v22).
- **Curva de cierre** (semilla 777): E1 110 % de la meta · E2 113 % · E3 105 % → y en E4 se queda al 53 %. Es decir: **la dificultad está bien calibrada hasta que se rompe de golpe**, no por un pico de meta sino por falta de potencia en la build.
- **UI**: se jugó hasta la ciéga grande del ante 1 con tienda completa (carta, reliquia, puerta, subir carta, compactar, boxes, vender, reroll, saltar draft). Cero fricción.
- **Veredicto**: sólida. Lo que falla no es el modo, es la **metaprogresión del bot**: sin comprar bien, no hay run.

### 3.2 · ◈ A la fuerza — «el modo con más carácter y el más desequilibrado»

Seis arquetipos forzados, misma semilla y circuito:

| Arquetipo | Cómo acaba | Etapa | Puntos | % de vueltas manteniéndolo |
|---|---|---|---|---|
| **Encadenado** (1+ combo/vuelta) | **victoria** | 24 | 2.342.488 | **98 %** |
| Banquero (≥40 oro) | muerte | 6 | 26.684 | 72 % |
| Lleno de puertas (75 % ranuras) | muerte | 6 | 26.586 | 72 % |
| Biblioteca (4+ cartas) | muerte | 6 | 27.045 | 48 % |
| A fondo (≥1,2× velocidad) | muerte | 5 | 19.359 | **4 %** |
| **Con coro** (2+ fantasmas) | muerte | 6 | 26.071 | **0 %** |

- **Con coro es, hoy, imposible de mantener**: el kit de serie no trae puerta de fantasma y sin comprarla el bonus es ×1 para siempre. **A fondo** exige 432 de velocidad con un coche que sale a **360** (baseSpeed): sólo se mantiene comprando alerón/turbo.
- **Encadenado** se mantiene casi gratis con cualquier build que encadene: 98 % de las vueltas → y con eso el bot **gana la run entera** (2,3 M de puntos, 23 etapas, 279 s).
- **Veredicto**: la idea funciona (fuerza a jugar fuera de tu zona y la chapa del HUD enciende/apaga el bonus en directo), pero **los 6 arquetipos no están en la misma liga**. Un modo donde 2 de 6 arquetipos son una condena y 1 es un regalo no es un modo: es una lotería.

### 3.3 · ◷ Vuelta rápida — «el sprint no se gana»

- **Bot, 6 circuitos (semilla 777)**: **0/6 victorias**. Todas acaban por **reloj** (nunca por meta), con 523-1.184 puntos frente a metas de 750-1.760 y 12-20 vueltas.
- **UI**: la run se jugó en tiempo real: reloj bajando en el HUD, chapa con `◷ 86 s · meta 970 · 0`, sin tienda, y a los 3 s de terminar el reloj pantalla de fin con el motivo («Se acabó el tiempo»).
- **Problema**: es el único modo con **oro que no sirve para nada** (acabó con 78 y 125 ◈ en el marcador) y con **puertas vendibles que dan oro inservible**. La «decisión» del modo (colocar y reordenar) queda, pero el oro en pantalla es ruido.
- **Veredicto**: divertido como chute de 90 s, pero **la meta está calibrada para un jugador mejor que el bot y el modo no perdona**: sin tienda no hay forma de corregir una build mala. Recomendación: o bajar la meta un 10 %, o permitir **una** compra exprés al empezar (una carta gratis de 3).

### 3.4 · ⇉ Temporada — «la campaña que casi nadie termina… o casi todos»

- **Metas por circuito**: **578 → 1.225 → 2.598 → 5.507 → 11.675** (×2,12 compuesto). El circuito 5 pide **20 veces** lo del primero y sólo ha habido **4 tiendas**.
- **Bot, 3 semillas**: 2 mueren en el **circuito 5** (score 5.133 y 7.741 sobre 11.675) y 1 en el 4. **0/3 victorias** con esta semilla; con 36 runs, **13/36 (36 %)**.
- **Barrido de la perilla** (36 runs por valor): `seasonStep` **2,12 → 36 %** · 1,95 → 58 % · 1,85 → 72 % · 1,75 → 89 %. La clásica, con el mismo bot, gana **1/36 (3 %)**.
- **Conclusión**: la Temporada es, con diferencia, **el modo más ganable** (12× la clásica para el mismo bot) y a la vez **el que se rompe en el último circuito**. Es decir: la curva no es «difícil», es **plana hasta el final y luego vertical**.
- **UI**: HUD `⇉ Circuito 1/5 · ÓVALO SOLAR`, chips de los 5 circuitos, tienda titulada «Circuito superado» y avance de pista al continuar (repinta el canvas). Todo funcionó.

### 3.5 · ⚔ Duelo — «Nyx casi nunca llega a tiempo (o llega justo)»

- **Bot, 3 semillas**: **1 derrota por Nyx** (etapa 4, Nyx cruzó con 5.485 sobre meta 5.290) y **2 muertes por depósito** con Nyx todavía por detrás (7.251/7.820 en la etapa 5).
- **Barrido de `duelK`** (36 runs): 0,95 → etapa media **6,92** · 0,90 → 6,53 · 0,85 → 5,92. Clásica: 8,81.
- **UI**: la barra doble (verde tú / roja ella) y el «±X tuya» funcionan; en la run explorada iba 207 vs 198 en la ciega grande del ante 1 — **presión visible y justa**.
- **Conclusión**: está bien afinado para «perder un 10-15 % antes que en clásica», pero el modo se queda corto en su fantasía: **Nyx pasa más tiempo persiguiendo que amenazando**. Con `duelK` 0,90 la ves cruzar mucho más. Recomendación: `0,90` + aviso sonoro/visual cuando está a menos de 15 % de la meta.

### 3.6 · ⊞ Laboratorio — «el mejor modo de la hornada»

- **24 runs** (3 semillas × 8 puzles): **21 victorias (87 %)**, con 1-3 fallos por puzle.

| Puzle | Meta | Victorias | Mejor |
|---|---|---|---|
| lab1 Dos puertas, una meta | 410 | 3/3 | 456 |
| lab2 El orden importa | 630 | 3/3 | 708 |
| lab3 El puente | 850 | 2/3 | 892 |
| lab4 Sin frenos | 1.170 | 1/3 | 1.245 |
| lab5 Cadena de tres | 1.630 | 2/3 | 1.839 |
| lab6 Un fantasma ayuda | 2.530 | 3/3 | 2.686 |
| lab7 La vuelta perfecta | 4.150 | 2/3 | 4.662 |
| lab8 Coro completo | 5.000 | 2/3 | 5.572 |

- **UI**: rejilla de 8 tarjetas con meta, récord y puertas; se jugó el puzle 3 y **se ganó 950/850** con pantalla propia «¡Puzle superado!» y botón «Siguiente puzle». `lab4 (Sin frenos)` es el más exigente (1/3) y **el único con 25 % de fallo en el puzle más «fácil» de los tardíos**.
- **Problema**: se puede **vender una puerta del puzle** (lo hice sin querer: 4 → 3 puertas, +33 ◈ que no se pueden gastar). La premisa «build fija» se rompe con un clic.
- **Veredicto**: el modo con mejor relación diversión/coste. Es la puerta de entrada perfecta para alguien que no quiere una run de 25 minutos.

---

## 4 · Conclusiones punto a punto

### Defectos reales encontrados (con severidad)

1. **[P1] La tecla `H` no abre la ayuda.** El menú dice «**H** ayuda» y la propia pantalla de ayuda lo repite. En el código sólo hay un `keydown` (`src/ui.js:5856`) que atiende `Espacio`, `1/2/4`, `A` y `Esc`: **`h` no está**. Peor: la barra inferior del juego (la que se ve en `docs/capturas/v32-rush.png`) anuncia «**· ? ayuda**» y **`?` tampoco está bindeado**. Arreglo: 2 líneas (`else if (e.key === 'h' || e.key === 'H' || e.key === '?') { … openHelp() }`); conviene además que `Esc` cierre cualquier overlay, no sólo `settings` (`if (S.overlay === 'settings')` en la misma función).
2. **[P1] Oro inútil en Vuelta rápida y Laboratorio.** No hay tienda y el HUD sigue contando oro (78 y 125 ◈ en mis runs). Peor: **vender puertas da oro** que no se puede gastar. Arreglo: en esos modos, (a) ocultar la columna de oro del HUD o marcarla como inerte, y (b) o convertir el oro sobrante en puntos al final (como el depósito sobrante de la v22), que además es una decisión: *¿vendo una puerta para rascar puntos?*
3. **[P1] En el Laboratorio se puede desmontar la build del puzle.** Vendí una puerta del puzle 3 (4 → 3) y con ella el puzle cambia de dificultad sin avisar. Arreglo: en `mode === 'lab'`, bloquear `data-gsell` (o pedir confirmación y no dar oro).
4. **[P2] `Espacio` pausa el reloj pero no abre la pantalla de Pausa.** El texto dice «Espacio pausa», así que es coherente, pero el jugador ve que «no pasa nada» hasta que se fija en el contador. Arreglo: un velo tenue con «PAUSA» mientras `S.paused`.
5. **[P2] El espectro no se guarda si no mejoras.** Tras una muerte mala, `S.ghost` sigue vacío y el menú no lo explica. Arreglo: texto en la pantalla de fin («aún no has hecho un ritmo que merezca guardarse»).
6. **[P2] `lab4 Sin frenos` es el puzle más fallado (1/3)** aunque su meta sea la 4.ª más baja: el turbo desgasta y el bot no gestiona el desgaste. Arreglo: +8 % de margen (1.170 → 1.080) o una vuelta extra.

### Diseño (lo que el modo dice de sí mismo)

7. **[P1] Los 6 arquetipos no están equilibrados**: `Con coro` 0 % mantenible, `A fondo` 4 %, `Encadenado` 98 %. Consecuencia: en 2 de 6 sorteos el modo es «juega con una mano atada y sin premio» y en 1 de 6 es «juega gratis con ×1,3».
   - Arreglo A (barato): **al sortear el arquetipo, regalar la pieza que lo hace posible** (Con coro → una puerta de fantasma; A fondo → una de turbo; Biblioteca → una carta común).
   - Arreglo B: filtrar los arquetipos por kit elegido.
   - Arreglo C: bajar el umbral de `A fondo` a 1,1× y subir el de `Encadenado` (que sea 1 combo **de 3+ piezas**).
8. **[P1] La Temporada tiene la curva mal repartida**: 4 circuitos asequibles y el 5.º pide 2,1× lo del 4.º. Con `seasonStep` 1,85-1,95 (72 %/58 % del bot) la temporada se siente campaña y no muro. Recomendación: **1,90** y, si se quiere drama, marcar el **circuito 5 como «final» con cara de Nyx** (sin cambiar la meta) para que la dificultad se lea como clímax y no como pared.
9. **[P2] El Duelo necesita un aviso de proximidad.** `duelK` 0,90 y un destello + frase de Nyx cuando le quede <15 % de meta. Hoy puedes morir por depósito sin haber sentido la carrera.
10. **[P2] La Vuelta rápida no perdona una build mala.** Sin tienda, el jugador no puede corregir. Recomendación: una **carta gratis a elegir entre 3** al arrancar (30 s de decisión, 90 s de carrera) o meta −10 % en los circuitos más largos (gema/hora/nudo).
11. **[P3] El Laboratorio pide una escalera más clara**: hoy el orden es por meta, pero `lab4` (Sin frenos) rompe la progresión de dificultad percibida. O se sube su meta, o se reordena por «fallos medidos» (1/3) en vez de por meta.
12. **[P3] Los arquetipos no se explican en la pantalla de ciega cuando están «PERDIDOS»**: falta la pista de **qué pieza** te devuelve al bonus. Un texto del tipo «te falta 1 puerta de fantasma» convertiría un castigo en un objetivo.

### Lo que está muy bien (y no hay que tocar)

13. **El modo es una restricción, no una rama de código**: 5 modos nuevos, ~150 líneas, una sola función de ciega. El motor no se ha duplicado y los tests de v28-v31 siguen verdes.
14. **Las metas del sprint por circuito** (medidas con piloto pasivo) hacen que 15 circuitos distintos sean comparables: 970 en el óvalo y 1.760 en La Gema no es capricho, es «vueltas por minuto».
15. **El Laboratorio es el mejor embudo**: 1-3 minutos, récord por puzle y cero configuración. Es lo que le enseñarías a alguien que nunca ha jugado.
16. **La chapa del HUD cambia el juego sin ocupar pista**: reloj, barra doble de Nyx, puntos de temporada y arquetipo caben en 46 px y se leen de un vistazo.
17. **Los contratos funcionan y se entienden**: 3 ofertas antes de correr, se cobran en oro al cerrar (+90 % verificado → 67 ◈), y no aparecen en el sprint ni en el puzle (correcto: no hay cierre que cobrar).
18. **Nada de esto ha costado rendimiento**: `perf.js` sigue igual y la hoja del menú no pide scroll con una pestaña más (zoom 1 a 1366×768).

---

## 5 · Prioridades propuestas

| # | Acción | Coste | Impacto |
|---|---|---|---|
| **P1.1** | Bindeo de `H` y `?` (ayuda) + `Esc` que cierre todo overlay | 3 líneas | arregla dos promesas incumplidas en pantalla |
| **P1.2** | En rush/lab: oro inerte + conversión en puntos al final | ~30 líneas | quita ruido y añade una decisión |
| **P1.3** | En lab: no se venden puertas del puzle | ~5 líneas | protege la premisa del modo |
| **P1.4** | Arquetipo → pieza de arranque que lo haga posible | ~20 líneas | mata la lotería de A la fuerza |
| **P1.5** | `seasonStep` 2,12 → 1,90 y marcar el circuito 5 como final | 1 constante + un cartel | la temporada se siente campaña |
| **P2.1** | `duelK` 0,95 → 0,90 + aviso de proximidad de Nyx | 1 constante + ~15 líneas | la fantasía del duelo se nota |
| **P2.2** | Velo de «PAUSA» con Espacio | ~10 líneas | feedback |
| **P2.3** | Rush: carta gratis entre 3 al arrancar | ~20 líneas | corrige builds malas |
| **P2.4** | Lab: reordenar por dificultad medida | datos | escalera clara |
| **P3** | Texto «te falta X» cuando el arquetipo está perdido | ~10 líneas | convierte castigo en objetivo |

**Nada de esto es urgente para que el juego funcione**: los seis modos se pueden jugar de principio a fin y los 54 checks de `test/v32.js` + la batería completa siguen verdes. Son mejoras de equilibrio y de honestidad de la interfaz.

---

## 6 · Anexo · cómo reproducirlo

```bash
sh test/_deps.sh
export PLAYWRIGHT_BROWSERS_PATH=/tmp/pw-browsers
node test/v32.js                     # 54 comprobaciones de los 6 modos
node test/balance.js                 # bot de runs clásicas (etapa media ~9,7)
# los guiones de esta exploración (no forman parte del entregable):
#   /tmp/explora-core.js     → motor: 3-6 semillas por modo
#   /tmp/explora-curvas.js   → curvas meta a meta
#   /tmp/sweep-season.js     → barrido de seasonStep y duelK
#   /tmp/explora-ui.js       → 6 runs desde la UI + tour de menús
#   /tmp/explora-ui2.js      → ajustes, audio, teclado, contratos, logros
```

Semillas usadas: 11, 777, 4242, 900+i·17 (barridos), 1000+37·i (laboratorio).
Constantes de la build explorada: `baseSpeed 360`, `archMult 1,3`, `duelK 0,95`, `duelStart 5 %`, `rushTime 90`, `rushLaps 26`, `seasonStep 2,12`, `seasonGoldK 1,8`, metas de temporada **578 / 1.225 / 2.598 / 5.507 / 11.675**.
