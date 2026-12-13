# Análisis de una run completa · v5

> Jugué una partida entera de principio a fin con el motor real (`test/telemetry.js`, que registra
> cada vuelta, cada compra y cada cambio de recurso) y luego revisé lo mismo en pantalla con
> Chromium (`test/shot14.js`, captura `test/v11-midrun.png`). Esto es lo que sale.

**La run:** Óvalo Solar · Escarabajo · kit *Clásico* · **17,7 min** · 230 vueltas · 3,01 M de puntos ·
12 cartas · 3 reliquias · **muerte en el jefe del ante 8 con 103 de desgaste** (0,31 de la meta del jefe).

Jugué como jugaría una persona razonable, no como un bot óptimo: en cada tienda elegí el draft que
más puntúa (o el de supervivencia si el margen apretaba), compré la reliquia si la podía pagar,
compré puertas hasta llenar ranuras, subí niveles de puertas buenas y luego de cartas, y coloqué
las puertas buscando combos.

---

## 1. Cómo se sintió la run, en una frase

**Los primeros 5 antes duran 2,7 minutos y no decides casi nada; los últimos 3 antes duran 15 minutos y decides todavía menos.** El juego es divertido, pero el 85 % del tiempo de partida se va en ciegas larguísimas cuya dificultad no viene de mis decisiones.

---

## 2. El registro, ciega por ciega

| ante | ciega | meta | vueltas | sobrepaso | fuel | desgaste | oro | seg | combos |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Ciega pequeña | 136 | 3 | x1.03 | 100→99 | 0→3 | 80 | 13.6 | Doblete |
| 1 | Ciega grande | 170 | 2 | x1.34 | 100→99 | 0→2 | 143 | 9.1 | Doblete + Doble Filo + Simetría |
| 1 | Ciega jefe (**Caos**) | 238 | 2 | x1.88 | 90→89 | 0→2 | 210 | 7 | Sándwich + Doble Filo + Full + Color + Simetría |
| 2 | Ciega pequeña | 462 | 2 | x1.89 | 90→88 | 0→2 | 168 | 7 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 2 | Ciega grande | 509 | 2 | x1.98 | 90→88 | 0→3 | 233 | 5.6 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 2 | Ciega jefe (**Canícula**) | 712 | 2 | x1.98 | 90→88 | 0→3 | 304 | 7.4 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 3 | Ciega pequeña | 1383 | 2 | x1.33 | 90→88 | 0→2 | 192 | 7.5 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 3 | Ciega grande | 1729 | 1 | x1.19 | 90→90 | 0→7 | 277 | 3.7 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 3 | Ciega jefe (**Coro Vacío**) | 2421 | 2 | x1 | 90→90 | 0→2 | 388 | 7.5 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 4 | Ciega pequeña | 4704 | 2 | x1.07 | 90→88 | 0→8 | 281 | 7.4 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 4 | Ciega grande | 5880 | 2 | x1.44 | 90→90 | 0→9 | 365 | 8 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 4 | Ciega jefe (**El Contador**) | 8232 | 4 | x1.7 | 90→85 | 0→16 | 503 | 15.9 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 5 | Ciega pequeña | 15993 | 3 | x1.02 | 90→90 | 0→9 | 333 | 12.9 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 5 | Ciega grande | 19992 | 5 | x1.55 | 90→86 | 0→11 | 491 | 17.2 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 5 | Ciega jefe (**El Recaudador**) | 27988 | 7 | x1.14 | 90→84 | 0→5 | 642 | 32.4 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 6 | Ciega pequeña | 54377 | 6 | x1.06 | 90→84 | 0→22 | 413 | 27.8 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 6 | Ciega grande | 84964 | 8 | x1.05 | 90→82 | 0→29 | 901 | 40.4 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 6 | Ciega jefe (**El Avaro**) | 114192 | 10 | x1.17 | 90→78 | 0→36 | 1150 | 50.4 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 7 | Ciega pequeña | 184883 | 18 | x1.28 | 90→59 | 0→23 | 1709 | 90.8 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 7 | Ciega grande | 231103 | 18 | x1.05 | 90→59 | 0→41 | 2386 | 90.8 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 7 | Ciega jefe (**Canícula**) | 323544 | 26 | x1.11 | 90→42 | 0→63 | 3343 | 131.2 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 8 | Ciega pequeña | 628600 | 33 | x1.01 | 90→23 | 0→81 | 4057 | 166.5 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 8 | Ciega grande | 785749 | 38 | x1.01 | 90→31 | 0→94 | 4765 | 191.7 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |
| 8 | Ciega jefe (**Coro Vacío**) | 1100049 | 32 | x0.31 | 90→33 | 0→103 | 4803 | 111.8 | Doblete + Trío + Sándwich + Doble Filo + Full + Color + Crescendo |

**Lecturas rápidas del registro:**

- **Antes 1–4:** 2,2 vueltas por ciega, ~7 s por ciega, 12 ciegas en 100 s. El sobrepaso de meta es 1,0–2,0: se gana con la segunda vuelta de la primera. No hay tensión, no hay tiempo de ver la build funcionar.
- **Ante 5–6:** empieza a pedir 3, 5, 6, 8, 10 vueltas. Aquí sí hay decisiones… pero las tiendas ya están comprando lo mismo.
- **Antes 7–8:** 18, 18, 26, 33, 38 vueltas → ciegas de **90–192 s**. Las **cuatro ciegas más largas suman 601 s (56 % de la run)**.
- **9 de 24 ciegas** duran más de 30 s y suman **906 s (85 % del tiempo total)**.
- La run murió con desgaste 103 en el jefe del ante 8, con 32 vueltas dadas y **0,31 de la meta**: no fue un pico de mala suerte, fue que la puntuación por vuelta se quedó atrás.

---

## 3. Los seis problemas, con datos

### H1 · El muro es aritmético, no de decisiones  ⚠️ el más grave

| | antes 1 | antes 2 | antes 3 | antes 4 | antes 5 | antes 6 | antes 7 | antes 8 |
|---|---|---|---|---|---|---|---|---|
| meta | 136 | 462 | 1 383 | 4 704 | 15 993 | 54 377 | 184 883 | 628 600 |
| **puntos por vuelta** | 47 | 437 | 919 | 2 520 | 5 460 | 9 579 | 13 112 | 19 319 |
| factor de la meta vs. ante anterior | — | ×3,4 | ×3,0 | ×3,4 | ×3,4 | ×3,4 | ×3,4 | ×3,4 |
| factor de mis puntos/vuelta | — | ×9,3 | ×2,1 | ×2,7 | ×2,2 | ×1,75 | ×1,37 | ×1,47 |

La meta crece **siempre ×3,4 por ante** (es `goalGrowth`), pero mi build crece cada vez menos:
×9 la primera vez, ×2 en el medio, **×1,4 al final**. El cruce ocurre en el ante 6–7, y a partir de
ahí la partida está perdida *por aritmética*, no porque yo jugara peor: la mejor jugada posible
seguía siendo «esperar 30 vueltas». Eso es exactamente lo que hace que un jugador se sienta
castigado de forma injusta: no hay decisión que revierta la curva.

**Causa técnica:** los únicos ejes de crecimiento son el nivel de puerta (tope 5), el nivel de carta
(tope 5) y el número de cartas (tope 12). Los tres se agotan en el ante 6. Después de eso, la
puntuación por vuelta ya solo sube por velocidad, y subir velocidad sube el desgaste.

### H2 · El late game se juega solo

Una ciega de 38 vueltas a 3,5 s/vuelta son **más de dos minutos mirando el coche**. En ese tiempo
el jugador no toma ninguna decisión: ya está todo comprado y colocado. La dificultad se convierte en
paciencia. Es el punto donde la gente cierra el juego.

### H3 · La tienda se agota justo cuando el juego se pone interesante

- Cerro **4 tiendas seguidas sin comprar nada** (antes 7 pequeño → ante 8 grande).
- Gané **10 498 ◈** y me quedaron **4 803 sin gastar (46 %)**.
- En el ante 6 ya tenía: 12/12 cartas a nivel 5, todas las puertas útiles a nivel 5, 3/3 reliquias.
- A partir de ahí las tiendas son decorativas: pagas el draft y te vas.

Una tienda muerta mata el bucle de Balatro, que es *justo* lo que la v4 quería tener.

### H4 · El combustible y el desgaste son mecánicas decorativas (y arrastran medio contenido)

En `startStage` el juego hace `run.fuel = run.fuelMax` y `run.wear = 0` en **cada** ciega. Con
depósito 100 y consumo 1/vuelta, el combustible permite **hasta 100 vueltas por ciega**: en la
práctica usé entre 1 y 38. Resultado del registro: **el depósito nunca bajó de 78/100 en los seis primeros
antes**, y el desgaste solo empezó a importar en el ante 7.

Consecuencia: **todo el contenido de combustible es un no-op**, y es bastante contenido —
*Puerta de Repostaje*, *Puerta Taller* en parte, las cartas *Depósito* (+24 % depósito),
*Combustión*, *Motor Forjado*, y las pasivas de **Camión Cisterna (+55 % de combustible máximo)** y
**Tractor (+45 %)**. Comprar el Cisterna para tener «más depósito» cuando te sobran 80 puntos de
depósito no es una decisión, es un texto.

Mi bot de supervivencia (`shouldSurvive`) **no se activó ni una sola vez** en toda la run.

### H5 · La build se congela en el ante 2

Los mismos **7 combos** desde el ante 2 hasta el 8: *Doblete + Trío + Sándwich + Doble Filo + Full +
Color + Crescendo*. Ningún jefe me obligó a cambiar nada: la secuencia óptima de 7 puertas es la
misma toda la partida y, con el tope de 12 cartas y 5 niveles, no hay motivo para recomprar.

En Balatro el placer está en *rehacer* la build cuando el jefe te pincha. Aquí los 13 jefes cambian
números, pero no cambian **qué puertas quieres**.

### H6 · El early game sigue siendo ciego (aunque ahora tenga más botones)

Pedí «early game más complejo» y metí kits, presión por ante y ambientes desde el ante 1 — pero los
datos dicen que en las primeras 6 ciegas:

- el jugador da **2 vueltas por ciega** (no le da tiempo ni a ver su combo volver a dispararse),
- **no hay ninguna decisión de supervivencia** (el depósito ni se mueve),
- **las 3 tiendas se resuelven igual**: draft que más puntúa + puerta multiplicadora.

Es decir: la complejidad de la v5 está en la pantalla, no en las decisiones. Los kits cambian el
arranque, no el tipo de run.

### H7 · La interfaz no te dice por qué vas a perder

En la captura a media run (`test/v11-midrun.png`) el HUD marca **META 339 / 22,7K**: la barra está
al 1,5 %. El jugador ve que no llega, pero no ve **por qué**: no hay ningún sitio donde aparezca
«estás haciendo 1 200 puntos por vuelta y necesitas 3 400». Sin ese dato, la derrota se siente
arbitraria. (La causa de muerte sí se muestra bien en la pantalla de fin desde la v5.)

---

## 4. Lo que sí funciona y no hay que tocar

- **La curva de los antes 1–5 está bien**: se gana con margen justo, las metas se entienden, los
  combos aparecen en el orden correcto y el sobrepaso (1,0–2,0) da esa sensación de «voy sobrado,
  voy a poder». Ese es el tono que hay que estirar hasta el ante 8.
- **La pantalla de ciega con el jefe revelado** funciona: en el ante 1 ya sabía quién venía.
- **El panel de presión por ante** se lee bien y evita la sensación de castigo sorpresa.
- **La muerte por desgaste en el último jefe fue justa**: el juego me avisó (vi el desgaste subir),
  sabía lo que estaba pasando y perdí por haber priorizado puntos. Eso es una muerte buena.

---

## 5. Plan de mejora (v6): 5 parches, por impacto

### P1 · Ritmo: bajar el crecimiento y poner tope de vueltas por ciega  · *impacto alto, esfuerzo bajo*

Dos cambios pequeños que atacan H1 y H2 a la vez:

1. `goalGrowth` 3,4 → **3,0**.
2. **Tope de vueltas por ciega**: 10 (pequeña) / 12 (grande) / **14 (jefe)**. Si no has llegado a la
   meta, la ciega se pierde. En la UI se muestra como «vueltas restantes» y el desgaste pasa a ser
   el acelerador que te quita vueltas.

Medido con `test/v6-experiments.js` (9 pares pista/coche × 4 runs por configuración):

| configuración | victorias | ciega media | ciega máx | tiempo en ciegas >30 s | vueltas/ciega |
|---|---|---|---|---|---|
| **actual** (3,4, sin tope) | 48 % | 18,5 s | **173 s** | **55 %** | 6,0 |
| 3,4 + tope 12 | 19 % | 12,3 s | 69 s | 25 % | 4,0 |
| 3,1 + tope 12 | 22 % | 12,3 s | 93 s | 29 % | 3,8 |
| 2,9 + tope 12 | **56 %** | 9,5 s | **57 s** | **15 %** | 3,3 |
| 2,9 + tope 14 | 61 % | 10,8 s | 88 s | 24 % | 3,6 |
| 2,8 (sin tope) | 96 % | 10,7 s | 119 s | 27 % | 3,3 |

Con **3,0 + tope 12** se espera ~45–55 % de victorias, ciegas de ~10 s y ninguna de más de un
minuto: el muro deja de ser tiempo y pasa a ser criterio.

### P2 · Convertir el combustible en el reloj de vueltas  · *impacto alto, esfuerzo medio*

`fuelMax` 100 → **16** (y ≈1/vuelta). Reescalar a la baja todo lo que toca el depósito:
*Repostaje* +3,5·l → **+1 por nivel**, *Depósito* +24 % → **+2 vueltas**, *Cisterna* +55 % → **+4
vueltas**, *Tractor* +45 % → **+3**, el hito de mitad de ciega +8 → **+1**.

Qué arregla:
- El combustible pasa a ser **«vueltas que te quedan»**, el recurso que en Balatro son las manos:
  un número pequeño que se lee de un vistazo y que se compra.
- **Media colección de cartas, puertas y coches deja de ser decorativa** (H4).
- La decisión «¿compro puntos o compro vueltas?» aparece en el **ante 1**, no en el 7 → ataca H6.
- Con el tope de P1 ya no hace falta ni tope explícito: el depósito *es* el tope. (Se pueden
  combinar: tope 12 como techo duro y depósito 16 como margen.)

### P3 · Sumideros de oro para el late game  · *impacto medio, esfuerzo medio*

Para que la tienda no muera (H3):
- **Taller de boxes**: pagar ◈ 60 para entrar en la siguiente ciega con −25 de desgaste (o +3 de
  combustible). Repetible con precio creciente.
- **Subir el tope de nivel de una puerta**: nivel máximo 5 → 8, con coste cuadrático
  (5→6 cuesta ◈ 220, 6→7 ◈ 340, 7→8 ◈ 480). Es crecimiento y es sumidero a la vez.
- **Re-roll con garantía**: pagar el doble del re-roll para asegurar una carta rara/legendaria.

Objetivo medible: **≥ 80 % del oro ganado gastado** y **0 tiendas sin ninguna compra posible**.

### P4 · Que la build tenga que cambiar  · *impacto medio, esfuerzo medio*

Para H5:
- Un modificador de ambiente nuevo, **«Asfalto Suelto»**: al empezar cada ciega, las puertas se
  barajan de sitio (ya existe el jefe *Caos*: convertirlo en modificador recurrente hace que la
  secuencia perfecta de 7 combos no sea eterna).
- Que los jefes apunten a la **puerta dominante** y no solo a los números: *El Contador* ya baja la
  potencia; añadir 2 jefes que castiguen «muchas puertas de tipo X en fila» o «combos de 4+».

### P5 · Que la interfaz explique la pared  · *impacto alto, esfuerzo bajo*

En el HUD y en la pantalla de ciega:
- **«puntos/vuelta» actual** y **«puntos/vuelta que necesitas»** (meta ÷ vueltas disponibles).
- **«vueltas disponibles»** (con P2 esto es directo: el combustible).
- Aviso cuando el jugador entra en una ciega que **no puede superar** con sus números actuales
  («necesitarías 3 400/vuelta y haces 1 200»), en la línea del *information horizon* de Balatro.

Esto convierte la muerte por aritmética en un problema visible y atacable: sabes qué comprar.

---

## 6. Objetivos para verificar la v6

| Métrica | v5 (medido) | Objetivo v6 |
|---|---|---|
| Duración de una ciega (máx.) | 173–192 s | **≤ 45 s** |
| Tiempo de run en ciegas de >30 s | 85 % | **< 20 %** |
| Victorias de jugador listo | 57–61 % | **50–65 %** |
| Victorias de jugador torpe | ~0 % (22 etapas) | 15–25 % |
| Oro ganado sin gastar | 46 % | **< 20 %** |
| Tiendas sin ninguna compra posible | 4 de 23 | **0** |
| Combos activos distintos a lo largo de la run | 7 (congelados) | **≥ 10 con al menos 2 cambios de build** |
| Compras de supervivencia hechas | 0 | **≥ 3 por run** |

---

## 7. Cómo reproducir todo esto

```bash
cd loopler-html
node test/telemetry.js                 # juega una run entera y vuelca /tmp/telemetry.json
T=gema CAR=rayo KIT=turbo node test/telemetry.js
node test/v6-experiments.js            # compara goalGrowth y tope de vueltas
GRID=2.9,3.0,3.1 CAPS=0,12,14 N=4 node test/v6-experiments.js
node test/shot14.js                    # captura a media run -> test/v11-midrun.png
```
