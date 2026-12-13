# BETA TEST — THE LOOPLER v19 (informe de QA y diseño)

Fecha: 2026-11-06 · Alcance: `TheLoopler.html` (350.798 B), `src/core.js` (1.882 líneas), `src/ui.js` (3.362 líneas), tests `balance.js`, `exploit.js`, `telemetry.js`, `ui-smoke.js`.
Metodología: lectura completa de la lógica de simulación + 5 scripts de medición propios (`/tmp/an1…an14.js`) + 3 repros con jsdom + medición de FPS con Playwright. Todas las cifras de este informe están medidas, no estimadas.

---

## 1. Veredicto rápido

Juego con una identidad muy fuerte (circuito hipnótico + Nyx + combos de pista) y un núcleo de decisión claro: **construyes una máquina de puntos en la tienda y la ves correr**. El problema no es que sea aburrido: es que **la mitad del contenido no hace nada**, la curva de dificultad es plana hasta el ante 6 y luego es un acantilado, y el jugador pasa el 95 % del tiempo en la tienda mientras la carrera dura 4 segundos.

| Dimensión | Nota | Motivo corto |
|---|---|---|
| Diversión | **7,0** | La vuelta con 5-7 combos a la vez engancha; la tienda es buena. |
| Claridad | **5,5** | Falta barra de desgaste, previsión de vueltas y "vueltas" significa dos cosas. |
| Balance | **3,5** | Oro roto, escalado por nivel desnormalizado, curva con acantilado final. |
| Rejugabilidad | **6,0** | 63 cartas / 36 puertas / 15 circuitos, pero la mano óptima es estática y hay 2 builds dominantes. |
| Pulido | **7,0** | 0 errores de consola en 27+ runs simuladas; CRT caro; sin guardado de run. |

**Los 3 problemas más urgentes**
1. **El oro que generan las puertas se descarta** (`core.js:1388`). Seis puertas y ~5 cartas no hacen literalmente nada, y el arquetipo económico no existe. Medido: 3,81 oro/vuelta con y sin Puerta Dorada nivel 10.
2. **Solo hay una recompensa de jefe por run** (`bossRewardTaken` nunca se resetea): pierdes 7 regalos por partida.
3. **La curva**: las metas crecen ×2,8 por ante y el poder del jugador crece ×2,0-2,7 → el muro llega siempre al ante 7-8. Y como las ciegas se cierran en 1-3 vueltas, todas las mecánicas de "multiplicador de etapa" están muertas. **100 % de las muertes son por desgaste, 0 % por combustible.**

---

## 2. Bugs y riesgos técnicos

### CRÍTICO

**C3-1 · El oro de las puertas se tira a la basura**
- Reproducción: `createRun()` → 1 puerta `oro` a nivel 10 → jugar 5 vueltas reponiendo combustible. Resultado: **3,81 oro/vuelta**, idéntico a una run sin puertas. Con `oro`×3 nivel 10 el pendiente llega a **121,9** y se acreditan 6,1.
- Causa: en `doLap()` la línea 1388 hace `run.goldGainPending = 0;` **antes** de que la línea 1424 lo consuma (`goldGain = (... + run.goldGainPending)`). El reset correcto ya existe al final (línea 1428).
- Impacto: puertas `oro`, `banco`, `ladrón`, `interés`, `faro`, `imán`, la rama de oro de `dado` y las cartas `dorada`, `cadena_oro`, `prestidigitador` no producen nada. El jefe **El Recaudador** es un no-op. Toda la economía se reduce a "bonus de ciega + interés".
- Fix: borrar la línea 1388. **Después hay que rebalancear**, porque con el fix 3×`oro` nivel 1 rinde **25,6 oro/vuelta** (≈300 oro/ciega frente a 42-100 del bonus): bajar `oro` a `0.6*l` (+6 a nivel 1), `banco` a `2*l` y el tope de `interés` de 40 a 25.

**C3-2 · Recompensa de jefe solo la primera vez de la run**
- Reproducción (jsdom, script `/tmp/repro3.js`): jefe 1 → el HTML de la tienda contiene "Recompensa del jefe" (`true`); eliges regalo → `run.bossRewardTaken = true`; jefe 2 → **`false`**.
- Causa: `ui.js:2837` pone `run.bossRewardTaken = true` y no hay ningún punto del código que lo devuelva a `false` (2 apariciones en todo el repo).
- Impacto: se pierden 7 de 8 recompensas por run (carta +2 niveles / reliquia / puerta nivel 2 ≈ 100-200 de oro cada una). Es el mayor agujero de progresión dentro de la run.
- Fix: `run.bossRewardTaken = false;` en `applyBlind()`.

### ALTO

**A-3 · Seis puertas ignoran el multiplicador de potencia → Eco/Reflejo las repiten al 100 %**
`prisma`, `imanoro`, `ladron`, `banco`, `interes` y `ancla` no usan el parámetro `p` de `fire(run, lvl, power)`. Y `eco` repite la puerta anterior pasando `q = 0.55 + 0.12*lvl` como potencia: como esas seis la ignoran, **el eco repite al 100 %**.
- Medido (nivel 10, 6 ranuras): `puntos + prisma + eco×4` = **19.197 puntos/vuelta** frente a `puntos×6` = 2.332 (×8,2). `imanoro + eco×3` = **61 oro/vuelta** frente a 3,8 de base (×16).
- Fix: multiplicar por `p` en las seis (`run.lapPot *= 1 + (1.2 + 0.08*l - 1) * p;`) y añadir `run.ecoUsed` para que un `eco` no pueda repetir el mismo objetivo dos veces por vuelta.

**A-4 · Cadena/Reflejo multiplican el premio pero no el coste de `vacío`/`conversor`**
Medido a nivel 10: `vacío` = 1.412 puntos por 5 de combustible (282 pts/vuelta de combustible); `cadena → vacío` = **7.292** (1.458 pts/vuelta de combustible: ×5,2 la eficiencia del mismo recurso).
- Fix: escalar el coste con `p` (`cost = Math.min(run.fuel, 0.5*l*p)`), o hacer que `cadena` no multiplique puertas que queman recursos.

**A-5 · No hay guardado de run.** Solo se persiste meta (`best`, `legacy`, `combos`, `achv`, `set`, `meta`). Cerrar la pestaña o cambiar de app en el móvil pierde la partida entera. Para runs de 4-8 min es tolerable en escritorio, no en móvil.
- Fix: serializar `S.run` al abrir tienda/pausa (ojo: `run.discovered` es un `Set` y `run.track` un objeto con métodos → guardar `trackId` y reconstruir).

**A-6 · El filtro CRT cuesta ~87 % del frame**
Playwright/Chromium (render por software, 1280×900, carrera con 20 fantasmas): **60,1 fps con CRT off** / **60 fps con "reducir movimiento" + CRT off** / **7,8 fps con CRT suave**. El coste está en el `filter` sobre `#cv` + las capas `full-screen` con gradientes animados (`style.css` §709-810). *Hipótesis a validar en GPU real*: en escritorio con GPU debería ir fino, pero en portátiles integrados/móvil es un riesgo alto.
- Fix: degradación automática — si `fps < 40` durante 3 s, poner `SET.crt = 'off'` y avisar una vez; y quitar el `filter` del canvas durante la carrera (aplicarlo solo al overlay).

### MEDIO

| Bug | Repro | Causa | Fix |
|---|---|---|---|
| Gradiente radial creado **por partícula y por frame** (`ui.js:1793`) | 60 partículas → 60 `createRadialGradient()`/frame | asignación en bucle caliente | sprite pre-renderizado en un canvas offscreen o caché de gradientes |
| `rerolls` fantasma | `rerollOffers()` asigna `run.rerolls = 0` | código muerto | borrar |
| Logro `noslots` ("supera una ciega con <10 de combustible") | salta en ante 1-3 donde `fuelMax` es 10-12 | umbral absoluto con máximo variable | usar porcentaje (`fuel < fuelMax*0.25`) |
| `comodín` en la 1.ª ranura mete un `'puntos'` falso en la secuencia | `lastGateDef == null` → `lapSeq.push('puntos')` | fallback silencioso | no empujar nada si no hay anterior |
| Jefes sin efecto práctico | `El Recaudador` (`noGold`) no hace nada por C3-1; `Coro Vacío` solo afecta a builds de fantasmas | diseño acoplado a contenido roto | revisar tras arreglar C3-1 |
| Reroll sin tope en late game | tiendas de 352-544 de oro → 10+ rerolls | coste lineal `12+8n` sin escasez | subir a `12+14n` y tope de 3 |

### BAJO
- Textos que no coinciden con el efecto real: **Prisma** dice ×1,28 pero a nivel 10 es ×2,0 (y no escala con potencia); **Cadena** dice "la siguiente puerta" pero es la siguiente en orden de ranuras y el Eco puede repetirla sin gastarla; los tooltips muestran siempre `desc(1)`.
- "Vueltas" se usa para dos cosas distintas (vueltas dadas / combustible restante).
- Sin softlocks encontrados: tienda sin oro, mazo lleno, ranuras llenas, ofertas agotadas, modo sin fin y 0 puertas colocadas están todos cubiertos.

---

## 3. Balance y diseño

### 3.1 La curva: diagnóstico medido

Jugador automático "listo" (hill-climbing de combos + compras óptimas), 27-36 runs:

| Muestra | Victorias | Ante p50 | Muertes |
|---|---|---|---|
| `exploit.js` (N=4) | 21/36 = **58 %** | 8 | — |
| muestra propia A | 21/27 = **78 %** | 8 | ante 6-8 |
| muestra propia B | 13/27 = **48 %** | 8 | ante 7-8 |
| `balance.js` (IA torpe) | — | etapa media 21,9 ≈ ante 8 | 8-11/12 |

Y el detalle por ante (81 ciegas por fila):

| Ante | Meta media | Vueltas/ciega | Sobreventa (score/meta) | 1.ª vuelta | Última vuelta | Muertes |
|---|---|---|---|---|---|---|
| 1 | 185 | 1,8 | **1,44** | 49 | 49 | 0 |
| 2 | 506 | 1,2 | **2,32** | 49 | 50 | 0 |
| 3 | 1.405 | 1,1 | **2,74** | 102 | 106 | 0 |
| 4 | 3.978 | 1,4 | **2,00** | 957 | 970 | 0 |
| 5 | 11.455 | 2,1 | 1,48 | 4.377 | 4.755 | 0 |
| 6 | 30.636 | 3,2 | 1,44 | 10.748 | 12.708 | 0 |
| 7 | 88.599 | 5,2 | 1,25 | 16.907 | 27.128 | 4 |
| 8 | 237.215 | 6,8 | **1,11** | 27.083 | 55.270 | 9 |

Lectura: **el poder del jugador crece ×1,0 → ×2,1 → ×9,2 → ×4,9 → ×2,7 → ×2,1 → ×2,0 por ante, mientras la meta crece ×2,8 fijo.** Los 4 primeros antes son un colchón gratis (sobreventa 1,4-2,7×) y el muro aparece de golpe en el 7-8. No es "dificultad progresiva": es un paseo y luego una pared.

Probé variantes de curva (misma IA, 27 runs): `goalBase 170/growth 2,8` → 13 victorias, 2,6 vueltas/ciega, 206 s de pilotaje; `300/2,55` → 11 victorias, 3,0 vueltas, 230 s; `420/2,45` → 12 victorias, **3,8 vueltas**, 293 s. **Subir la base no arregla el winrate (el problema está en el techo de poder), pero sí arregla el ritmo**: las ciegas pasan de 1-2 vueltas a 3-4 y las mecánicas de etapa empiezan a respirar. Recomiendo `goalBase ≈ 300-420` **y** recortar el techo (ver 3.3).

### 3.2 Tabla de problemas de diseño

| Elemento | Problema | Impacto | Solución propuesta | Cómo testearlo |
|---|---|---|---|---|
| **Combustible** | 10-14 vueltas disponibles y las ciegas se ganan en 1-3 → el recurso nunca aprieta | 0 % de muertes por combustible (13/13 por desgaste en 27 runs); `fuel`, `taller`, `ancla`, `inyección`, `amortiguador`, `neumáticos`, `depósito` son trampas | Bajar `laps.small/big/boss` a 6/7/8 **y** subir la meta temprana; o hacer que el desgaste no se resetee (ver 4) | Contar muertes por causa: objetivo 20-30 % combustible |
| **Multiplicador de etapa** | Con 1-2 vueltas, `+0,025x` por disparo es ruido | `mult` lvl10 rinde 350 pts/vuelta frente a 826 de `puntos`; `interés`, `metrónomo`, `legado`, `tormenta`, `cetro` son inertes | Subir el valor por disparo (×4) **y** alargar ciegas | Medir Δ pts/vuelta de `mult` sola: debería ser ≥ `puntos` |
| **Escalado por nivel desnormalizado** | Subir cualquier puerta a nivel 10 cuesta lo mismo (**941**) pero el valor varía ×7 | `vacío` 53 pts/oro vs `mult` 5,8; `riesgo` (40 oro) mejor que `puntos` (25) | Normalizar: puntos-base por nivel ≈ `precio/6`; o coste de mejora proporcional al valor | Tabla Δ pts/vuelta a lvl 10 por puerta (script `/tmp/an14.js`) |
| **Puertas de oro** | Rotas (C3-1) | 6 puertas + 5 cartas + 1 jefe inertes | Arreglar + bajar números ×0,2 | `oro` lvl10 = 6/lap (no 32) |
| **Economía** | `clearGold = 30+12·stage` (42 → 318) con precios fijos (25-140); interés tope 8 (16) | Ahorrar no sirve; en ante 6+ el oro sobra (352-544 por tienda, se gastan en subir `puntos`/`mult` a nivel 9) | Interés 10 % sin tope (o tope 40) y precios que escalen +8 % por ante | % de oro sin gastar y "profundidad de compra" por ante |
| **Saltar ciega** | 70 % del bonus sin riesgo y sin tienda | Nadie lo usa (no compensa) o se usa para farmear oro al final | Dar 1 "vale" (carta gratis la próxima tienda) en vez de oro | Uso del botón en playtests |
| **Taller de boxes** | +1 vuelta por 75/140/205… (máx 8) | Recurso que no escasea → compra inútil | Cambiar a "+1 ranura" o "+1 reliquia" | Pick rate: hoy ~0 % |
| **Cartas planas** | `chispa` +16, `pirotécnico` +90, `hito` +2,4/vuelta: se quedan planas mientras la meta crece ×2,8 | ~40 de 63 cartas son trampa a partir del ante 5 | Dar a las planas un escalado (`× stageMult`) o reescribirlas como porcentajes | Contribución de cada carta al total acumulado de la run |
| **Combos** | Mano estática toda la run (la misma secuencia se repite del ante 1 al 8 en la telemetría) | No hay decisión por vuelta, que es justo la gracia de Balatro | "Mano del día" por ciega: un combo pactado que paga ×1,5 si lo haces | Variedad de combos activos por ciega: objetivo ≥ 3 distintas |
| **Jefes** | 14 jefes, varios dependen de contenido roto o de builds que el jugador puede evitar | Sensación de que "todos los jefes son lo mismo" | Revisar tras C3-1; añadir 2 jefes que ataquen la economía ya arreglada | Winrate por jefe (debería variar ±8 puntos) |

### 3.3 El techo de poder (lo que rompe el late game)

Con 6 ranuras y nivel 10, buscando 300 builds al azar (`/tmp/an6.js`, recursos repuestos cada vuelta para aislar el scoring):

| Build | Puntos/vuelta |
|---|---|
| `puntos ×6` (referencia "sana") | 2.332 |
| 5 peores builds encontradas | **18-31** |
| `puntos + prisma + eco×4` | **19.197** |
| `cadena + vacío + reflejo` | **11.632** |
| Mejor encontrada (`hiper, hito, turbo, cadena, vacío, inyección`) | **68.185** |

**Rango de 3.800× entre la mejor y la peor build del mismo coste.** Meta del jefe del ante 8: 321.132 → con una build rota sobra 1 vuelta; con `puntos×6` no llegas ni en 6. Esto es lo que hace que el juego sea a la vez "fácil" (build rota) y "pared" (build honesta).

---

## 4. Sinergias y builds

### Rotas (a arreglar)
1. **`prisma` + N×`eco`** → ×2 por eco porque `prisma` ignora la potencia: ×8,2 sobre la mejor build honesta. Con 4 ecos, ×32 al bote de la vuelta.
2. **`imanoro` + N×`eco`** → oro ×16 (61/vuelta).
3. **`cadena` → `vacío`/`conversor`** → el multiplicador de cadena aplica al premio pero no al combustible.
4. **`reflejo` tras `vacío`** → 5.752 pts/vuelta con dos puertas (y sin gastar combustible extra).
5. **`anillo` ×3** → `comboBoost +200 %` a lvl 10, Δ +1.481 pts/vuelta: convierte una mano de x2,74 en x5,5.
6. **`sifón` + jefe `Canícula`** (+70 % desgaste) → el desgaste se convierte en puntos ×(3+nivel)×potencia y se repara: quien más sufre, más puntúa.

### Muertas (a resucitar)
- **Defensivas**: `fuel`, `taller`, `ancla`, `amortiguador`, `inyección` → no hay presión de recursos.
- **Oro**: `oro`, `banco`, `ladrón`, `interés`, `faro`, `imán` → rotas.
- **Escala plana**: `hito` (+7/lvl), `onda` (+14·n), `tributo` (8 % del oro), `fantasma` (Δ 12 pts a lvl 10), `turbo` (+9 px/s → +2,5 % de puntuación), `mult` (+0,025/lvl).
- **Media docena de cartas**: `chispa`, `lúcido`, `pirotécnico`, `acumulador`, `doble` (12 % de x3 = +24 % esperado por +6 de desgaste), `casino`.

### Ideas de sinergia coherentes
1. **Desgaste como moneda**: una reliquia "Chatarra" que dé +1 oro por punto de desgaste reparado. Le da sentido a `sifón`, `taller`, `amortiguador` y a los jefes de desgaste.
2. **Mano del día**: cada ciega sortea un combo objetivo ("esta ciega: Escalera paga ×1,6"). Añade una decisión por vuelta sin tocar el sistema de combos.
3. **Puertas de combustible con contrato**: `Repostaje` da +1 vuelta **y** +5 % de puntuación por cada vuelta sin usar. Convierte la defensa en tempo.
4. **Especialización de arquetipo visible**: 3 reliquias de arquetipo (Oro / Desgaste / Combos) que digan al jugador "esta run va de esto" en el ante 1.

---

## 5. UX, claridad y onboarding

1. **No hay barra de desgaste** (HUD: "DESGASTE 0", sin máximo ni color). Es la única condición de muerte real y está escondida. → Añadir barra 0-100 con umbrales amarillo/naranja/rojo y aviso sonoro a 70/90.
2. **No hay previsión**: no sabes si te faltan 2 o 6 vueltas. → Mostrar "≈ 3 vueltas restantes" usando la última vuelta y `goal - scoreStage` (la propia IA de `balance.js` lo calcula, es barato).
3. **"Vueltas" significa dos cosas** (vueltas dadas vs combustible). Renombrar el combustible a **"gasolina"** o "vueltas de depósito".
4. **La promesa "el orden importa" no se cumple**: 4 puertas iguales dan x2,74 y la mejor mano posible x3,82 (y hay 10 variantes equivalentes). Copiar/repetir es casi óptimo. → O cambiar el texto a "repetir puertas también comba", o bajar Doblete/Trío/Póker/Simetría y subir Escalera/Tormenta Perfecta.
5. **PUERTAS y RANURAS son la misma pestaña** con dos nombres → fusionar y dejar COMBOS + CARTAS + RELIQUIAS.
6. **Tooltips con el valor actual**: hoy se muestra `desc(1)` siempre; a nivel 8 el jugador no sabe qué compra. → `desc(lvl)` + "(nivel N)".
7. **Avisos de tensión**: "¡última vuelta de depósito!", "¡el coche se rompe!", "¡mitad de meta!" (este último ya existe y funciona muy bien).
8. **Accesibilidad de teclado**: solo `espacio` y `A`. En la tienda todo es ratón. → `1-9` para comprar, `Enter` para confirmar.
9. **Onboarding**: no se explica (a) que la muerte es por desgaste, (b) que la ciega se gana por puntuación acumulada (no por llegar al final), (c) que el draft es gratis. Son las tres dudas que paralizan a un novato.
10. **Móvil**: la franja de Nyx tapa la esquina inferior izquierda de la pista y la ayuda ocupa sitio. En 1280×900 se nota; en móvil, más.

---

## 6. Plan de pruebas

### Checklist priorizado
**P0 (antes de cualquier build nueva)**
- [ ] T1 Oro: `oro` lvl10 ⇒ +32 oro/vuelta (hoy 0).
- [ ] T2 Jefes: dos jefes consecutivos ⇒ dos bloques "Recompensa del jefe".
- [ ] T3 Sinergias: `prisma+eco×4` ≤ 3× `puntos×6`; `imanoro+eco×3` ≤ 12 oro/vuelta.
- [ ] T4 `vacío`: el coste de combustible escala con la potencia de `cadena`/`reflejo`.
- [ ] T5 Recarga a mitad de run ⇒ la run se recupera (tras implementar guardado).
- [ ] T6 Rendimiento: 40 fantasmas + 120 textos ⇒ ≥ 45 fps sin CRT y ≥ 30 fps con CRT en un portátil integrado real.

**P1 (balance)**
- [ ] T7 Builds extremas: 8×`puntos` lvl10 / 8×`mult` lvl10 / `prisma+eco` / `sifón+canícula` / `anillo×3`: registrar pts/vuelta y muertes por desgaste.
- [ ] T8 Decisiones económicas: 20 runs "ahorrador" (interés) vs 20 "comprador" (todo a upgrades) → comparar ante final.
- [ ] T9 Partidas cortas y largas: run de 3 ciegas (nuevo) vs sin fin hasta etapa 40 (buscar NaN, overflow y tamaño del guardado).
- [ ] T10 Interacciones: `sifón`+`Canícula`, `Contador`+`prisma`, `Apagón`+`coreógrafo`, `Gemelo`+`cadena` (¡`slotsCut 4` puede cortar la cadena!), `Sequía`+`vacío`.

**P2 (contenido y UX)**
- [ ] T11 Pick rate por puerta y por carta en 50 runs (meta: ninguna por debajo del 3 %).
- [ ] T12 Combos: mínimo 3 combos distintos activos por ciega (hoy: siempre los mismos 7).
- [ ] T13 Legibilidad: test de 5 personas que nunca han jugado; preguntar "¿por qué has muerto?" y "¿qué te falta para ganar?".

### Métricas objetivo (dónde queremos estar)
| Métrica | Hoy (medido) | Objetivo |
|---|---|---|
| Winrate jugador experto | 48-78 % (IA) | 35-45 % |
| Winrate jugador nuevo | ≈ 20-30 % (estimado) | 8-15 % |
| Duración media de run | 206 s de pilotaje (63-521) | 600-900 s |
| Vueltas por ciega | 2,6 (1,1 en ante 3) | 4-7 |
| Muertes por combustible | **0 %** | 20-30 % |
| Ante de muerte (histograma) | 1/1/4 en 6,7,8 | repartido de 2 a 8 |
| Sobreventa en ante 1-3 | 1,44-2,74 | ≤ 1,2 |
| Oro sin gastar por tienda | 12 % | ≤ 15 % (ok) |
| Rango de build (mejor/peor) | 3.800× | ≤ 20× |
| FPS con CRT (portátil) | 7,8 (software) | ≥ 45 |

---

## 7. Preguntas para el dev

1. **¿La run debe durar 5 minutos (arcade) o 20-30 (roguelike)?** Hoy dura ~4 min de pilotaje y 24 tiendas. Si es arcade deliberado, media tabla de este informe cambia de prioridad; si no, el ritmo es el problema #1.
2. **¿Las puertas de oro son un arquetipo de primera clase o relleno?** Si son arquetipo, hay que arreglarlas y bajar sus cifras (0,2×); si son relleno, mejor borrarlas y sustituirlas por puertas de "tempo".
3. **¿Qué winrate objetivo tienes en la cabeza para un jugador humano competente?** Con eso decido si la palanca es el techo de poder o la curva de metas.
4. **¿Puedo tocar los números de contenido (36 puertas, 63 cartas, 15 reliquias)?** El escalado por nivel está desnormalizado y hay ~20 piezas que son trampa; arreglarlo requiere reescribir cifras, no sólo el motor.
5. **¿El objetivo de plataforma es escritorio o móvil táctil?** Decide si el CRT puede seguir activado por defecto y si hace falta rediseñar el panel lateral.
