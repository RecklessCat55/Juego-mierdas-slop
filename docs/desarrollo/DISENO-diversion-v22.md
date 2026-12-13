# DIVERSIÓN v22 · por qué The Loopler todavía no engancha (y qué tocar para que sí)

> Auditoría de diseño sobre la build **v21**, con datos de **32 runs / 663 ciegas** medidos con
> `node test/fun-audit.js 4` (bot de `test/exploit.js`) y con los renders de audio de la v21.
> Tono: el de un testaferro que quiere que el juego sea bueno, no que le dé la razón a nadie.
>
> **Aviso de método:** el bot coloca puertas mejor que un humano (fuerza bruta sobre los combos),
> así que sus márgenes son el **techo**; un humano jugará con márgenes 10-20 % peores. Todas las
> cifras de dificultad hay que validarlas con *dos* bots: el listo (`exploit`) y el tonto (`balance`).
> Donde aparecen dos cifras separadas por «–» son **dos muestras independientes** (672 y 663 ciegas,
> 32 runs cada una): la horquilla es la realidad, el promedio sería mentira.

---

## 1 · Veredicto

**El juego no falla por falta de contenido ni de pulido: falla porque dos tercios de lo que haces
no se puede perder.** Las ciegas normales están ganadas antes de empezar (margen ×1,70-1,82 y
×2,06-2,22, cien por cien superadas, **cero muertes en 448 ciegas**), y cuando por fin hay riesgo
—el jefe— la muerte no la decide tu build: la decide el depósito de combustible (**33 de 39 muertes
son «te has quedado sin vueltas»**).

Es decir: **construyes durante media hora para resolver un problema que el juego ya sabía
resolver.** El único momento con suspense está mal atribuido.

### Notas por perfil (sobre 10)

| Perfil | Nota | Qué vive hoy |
|---|---|---|
| **Nuevo** (primera hora) | **6,5** | Entiende la pantalla (v20 lo arregló), gana ciegas, se siente listo… y no sabe por qué. La primera muerte le llega en una ciega de jefe por una barra que no relaciona con sus decisiones. No hay momento «ajá». |
| **Medio** (5-10 runs) | **5,5** | Descubre que el 90 % de las compras son «subir nivel de lo que ya tengo» porque las ranuras están llenas el 89 % de las tiendas. Empieza a saltarse la lectura de la tienda: no hay nada que leer. |
| **Experto** (20+ runs) | **4,0** | Optimiza un problema resuelto: sabe que si llega al jefe con combustible comprado, gana. Las 24 ciegas son un peaje. La única decisión real es «¿compro vueltas o potencia?», y la respuesta casi siempre es la misma. |

**Diagnóstico en una línea:** el juego tiene un **techo de habilidad bajísimo en pista** y un
**suelo de decisión altísimo en tienda**, y los dos están mal conectados.

---

## 2 · Los cinco datos que lo explican

Medidos, no opinados (`test/fun-audit.js`):

| # | Dato | Qué significa |
|---|---|---|
| 1 | **448 de 448** ciegas pequeñas y grandes superadas (dos muestras). Margen mediano **×1,70-1,82** y **×2,06-2,22**: haces el doble de lo que te piden. **0 muertes.** | El 64 % del tiempo de pilotaje es intocable. Estás viendo una victoria anunciada. |
| 2 | **33 de 39 muertes** = «te has quedado sin vueltas»; 6 = desgaste. **Todas** en ciegas de jefe. | La dificultad es una barra de recursos, no una build. Morir no te enseña nada sobre tu mazo. |
| 3 | La previsión de la pantalla de ciega acierta el **86-90 %**; solo el **6 %** de las ciegas van «al filo» (margen 0,9-1,1). | El juego te dice el resultado antes de jugarlo. La carrera es un trámite con buena música. |
| 4 | **89 %** de las tiendas (567/640 y 559/629) tienen **las 6 ranuras de puertas llenas**. | Se te ofrecen 3 puertas por tienda que **no puedes comprar** casi nunca. 36 puertas en el juego, ~6-8 vistas por run. |
| 5 | **6,2 opciones ofertadas y 6,2 asequibles**; 0 % de tiendas con menos de 2 opciones pagables; 457-485 ◈ medios con 59-82 sin gastar. | El oro no aprieta: comprar no es elegir, es coger. El arquetipo de oro (v20) es real para *ganar* oro, decorativo para *gastarlo*. |

Datos de contraste que sí están bien y no hay que tocar:

- **Variedad de builds**: 32 firmas distintas en 32 runs (ninguna repetida).
- **Densidad**: una tienda cada **26 s** de pilotaje, 19,7 tiendas por run. El ritmo de *visitas* es correcto; lo que falla es lo que hay dentro.
- **Juice**: combos, flashes, banners, Nyx y la música de jefe (v21) funcionan. El problema no es la piel.

---

## 3 · PRIORIDAD 1 (crítico) · Que la meta vuelva a ser el rival

**Hipótesis:** si cada ciega se decide en las dos últimas vueltas, el pilotaje deja de ser un
trámite y toda la construcción de la tienda pasa a tener consecuencia visible.

**Cambio exacto** (`src/core.js`):

| Constante | Hoy | Propuesta |
|---|---|---|
| `GOAL_TABLE` (ciega pequeña) | `[700, 9.800, …]` | **×1,35** → `[945, 13.200, …]` |
| Meta de ciega grande | ×1,00 respecto a la base | **×1,70** |
| Meta de jefe | ×1,00 | **×1,15** (la regla de Nyx hace el resto, ver P2) |
| `CFG.laps` | `{small:14, big:16, boss:18}` | **`{small:17, big:19, boss:21}`** |

Las vueltas suben porque algo tiene que pagar la meta más alta: si solo subes la meta, el juego no
se vuelve más tenso, se vuelve un muro de combustible (lo que ya pasa en el jefe). Subiendo las dos
cosas, **la meta vuelve a mandar y el depósito pasa a ser el cronómetro**.

**Criterio de aceptación** (lo que tiene que salir en `node test/fun-audit.js`):

| Métrica | Hoy | Objetivo |
|---|---|---|
| Margen p50 · pequeña / grande / jefe | 1,70-1,82 / 2,06-2,22 / 1,64-1,93 | **1,05-1,15 / 1,10-1,20 / 1,00-1,10** |
| % ciegas superadas · pequeña / grande / jefe | 100 / 99-100 / 91-92 | **72-85 / 65-80 / 55-65** |
| Ciegas «al filo» (0,9-1,1) | 6 % | **30-40 %** |
| Acierto de la previsión | 86-90 % | **60-75 %** |
| Muertes por causa | fallo de meta 0 % · combustible 86 % · desgaste 14 % | **meta 50-70 % · combustible 20-35 % · desgaste 10-25 %** |
| Victorias de run | 40-53 % | **35-45 %** (se mantiene) |

**Riesgo:** se vuelve duro para el humano medio (sus márgenes son 10-20 % peores que los del bot).
Mitigación obligatoria: calibrar contra `test/balance.js` exigiendo que **no baje de 4,0 de etapa
media** (hoy 7,85 con el bot tonto) mientras el bot listo aterriza en la tabla de arriba.

---

## 4 · PRIORIDAD 2 (crítico) · El jefe es una regla, no un depósito

**Hipótesis:** si el jefe mata por regla y no por combustible, el jugador aprende algo cada vez que
pierde y se lleva esa lección a la siguiente run. Hoy solo aprende «compra más vueltas».

**Diagnóstico concreto:** el jefe tiene margen ×1,64-1,93 (holgado en puntuación) pero **33 de 39
muertes son por quedarse sin vueltas**. Traducción: la meta del jefe no es el enemigo; el
combustible sí. Eso convierte al jefe en una prueba de aguante y a Nyx en una barra.

**Cambio exacto:**

1. Meta de jefe **−15 %** sobre la propuesta de P1 (que siga siendo exigente, no una losa).
2. `CFG.laps.boss` **+2** → 23. El jefe se pierde por puntuación, no por depósito.
3. Cada regla de jefe pasa a tener **magnitud visible y número**: p. ej. «Sin combos» → «los combos
   no se forman (0 de 6 activos)», «Desgaste ×2» → «cada vuelta cuesta 2,8 de desgaste». En la
   pantalla de ciega, al lado de la regla, un número que el jugador pueda comparar con su build.
4. La pantalla de muerte debe decir **la causa y el número**: «Te faltaron 41.200 puntos: tu build
   hace 18.400/vuelta y necesitabas 24.900» (hoy dice la causa, no la brecha).

**Criterio de aceptación:**

- Muertes en jefe por **regla/meta ≥ 70 %**; por combustible ≤ 30 %.
- % de ciegas de jefe superadas: **55-65 %**.
- Al morir, la pantalla muestra **causa + cifra + qué comprar** (test: `deadReason` incluye la brecha
  numérica, comprobable con `node -e`).

**Riesgo:** si las reglas matan más, hay que revisar las 14 reglas para que ninguna sea
*auto-lose* (p. ej. «sin combos» con una build que vive de combos). Test nuevo: cada regla jugada
contra 3 builds de referencia; ninguna debe bajar del 25 % de victorias.

---

## 5 · PRIORIDAD 3 (alto) · Las ranuras: el 89 % de la tienda está muerta

**Hipótesis:** el jugador debe poder **decidir qué compra** durante toda la run. Hoy, a partir de la
ciega ~8, la sección de puertas es decorativa porque no hay hueco.

**Datos:** 559 de 629 tiendas con las ranuras llenas. Con 6 ranuras y 36 puertas en el pool, un
jugador toca 6-8 puertas por run: **el 80 % del contenido de puertas no se juega nunca.**

**Cambio exacto** (tres piezas, de menor a mayor):

1. **Ampliar circuito**: compra permanente `+1 ranura` (máx +2), precio 240 ◈ y 560 ◈. Es la compra
   más satisfactoria posible en un juego de puertas y da salida al oro sobrante.
2. **Compactar**: vender 2 puertas del mismo tipo → 1 al nivel de la mejor +1 (ya existe la lógica de
   `addGate` cuando no hay ranura: convertirla en acción voluntaria con precio 30 ◈).
3. **Recortar el pool a 24 puertas** con identidad fuerte (hoy 36, de las que 12 nunca se ven). Las
   que se queden: las 12 con mejor valor por oro medido + 12 con función propia (defensa, oro,
   motores). Consecuencia: la oferta de 3 puertas pasa a ser **una decisión real**.

**Criterio de aceptación:**

- Tiendas con ranuras llenas: de **89 % → < 45 %**.
- Puertas distintas compradas por run: de **2 → ≥ 5** (con el bot ancho, no solo con el whitelist).
- Nodos comprables ofertados por tienda: 6,2 → **5** (menos ruido, más peso).

**Riesgo:** más ranuras = más potencia = hay que subir metas otra vez. Por eso P3 va **después** de
P1 y se recalibra contra la misma tabla.

---

## 6 · PRIORIDAD 4 (alto) · Que el oro apriete (o el arquetipo de oro no significa nada)

**Datos:** 6,2 opciones ofertadas y **6,2 asequibles**. El oro se acumula (480 ◈) y se queda sin
gastar (82 ◈). Comprar no compite con nada: el límite son las ranuras, no el dinero. Un arquetipo
económico en un juego donde el dinero no escasea es una decoración cara.

**Cambio exacto:**

1. **Precios ×2,2** en puertas, cartas y subidas (puerta 25-75 → 55-165; subida de puerta 1→10 pasa
   de 1.538 a ~3.390; subida de carta 280 → 620). Los ingresos **no se tocan**: así los números de
   oro siguen siendo gordos (juice) y las puertas de oro pasan a ser el **habilitador** de una build
   gorda, no un extra.
2. **El draft deja de ser gratis**: «coge 1 carta **o** recházala por +45 ◈». Un draft con coste de
   oportunidad es una decisión; un draft gratis es una lista de la compra.
3. Interés: tope 12 → **20** y 1 % por cada 10 ◈ guardados (premia no gastar, que es la decisión más
   interesante que puede tener una economía).

**Criterio de aceptación:**

- Tiendas con menos de 2 opciones pagables: **0 % → 25-40 %**.
- Compras por tienda: 0,80 → **1,5-2,2**.
- % de drafts rechazados por oro: **15-30 %** (si es 0 %, el dinero sigue sin apretar; si es > 50 %,
  has empobrecido al jugador).
- Victorias de run: se mantiene en 35-45 % **con el arquetipo de oro ganando ≥ 1,15× la media**
  (medible: bot que prioriza puertas de oro vs. bot neutro).

**Riesgo:** doblar precios cambia el ritmo de las 10 primeras tiendas (las más sensibles). Mitigación:
escalonar la subida (×1,6 en antes 1-3, ×2,2 después).

---

## 7 · PRIORIDAD 5 (alto) · Devolver el suspense: la previsión no puede ser un oráculo

**Datos:** la previsión de la pantalla de ciega acierta el **86 %**. Da igual cómo de buena sea la
carrera: si ya sé el resultado, verla es una formalidad.

**Cambio exacto:** la pantalla de ciega deja de decir «llegas / no llegas» y pasa a decir un
**rango con su probabilidad**:

- «Con tu build haces **14.000-19.500** por vuelta. Necesitas **16.100**. Vas justo: **1 de cada 3
  ciegas así se pierden.**»
- El rango se calcula con la varianza real del bot entre vueltas (no inventada): el jugador ve el
  mismo número que el juego, pero con la incertidumbre incluida.
- Se mantiene el detalle (haces / necesitas / vueltas disponibles) porque es lo que hace legible el
  juego; lo que desaparece es el **veredicto binario**.

**Criterio de aceptación:**

- Acierto de la previsión: **86 % → 60-75 %** (esto se mide, no se opina: `fun-audit` ya lo calcula).
- Ciegas «al filo»: **6 % → 30-40 %** (viene de P1; si no sube, P1 no ha funcionado).
- Test de comprensión con 3 personas: que sepan decir **si van justos** mirando la pantalla (hoy
  aciertan porque se lo dice el juego; el test tiene que preguntar «¿cuánto margen crees que
  llevas?» y comparar con el real).

**Riesgo:** menos claridad aparente (la nota de Claridad era 5,5 en la auditoría y la v20 la subió).
Se compensa con la cifra del rango y con la frase de riesgo: es más información, no menos.

---

## 8 · PRIORIDAD 6 (medio) · Una decisión cada 26 s: la pista también se toca

**Hipótesis:** no hace falta convertir el juego en un arcade para que la carrera sea activa. Basta
con **una** decisión legible por vuelta.

**Cambio exacto:** **cambio en caliente** — durante la carrera (y sólo durante la carrera) puedes
intercambiar dos puertas adyacentes de sitio. Cuesta **1 de desgaste** y sólo se puede hacer **una
vez por vuelta**. En teclado: `1-6` selecciona ranura, `←/→` intercambia; en ratón, arrastrar.

- No cambia la fantasía («tú no conduces, construyes»): sigues sin tocar el volante, pero **el
  circuito deja de estar congelado**.
- Convierte la colocación en habilidad viva y no en un puzle resuelto en la tienda.
- Hace que el desgaste sea también una moneda táctica (P1 lo necesita).

**Criterio de aceptación:**

- Un jugador competente lo usa **1-3 veces por ciega** (instrumentar: contador en `run.stat`).
- Cambia el resultado en **10-20 %** de las ciegas (medible: misma run con/sin hot-swap por el bot).
- Victorias globales: variación **≤ ±5 %** (es expresión de habilidad, no potencia).

**Riesgo:** ruido visual y accidental en móvil. Mitigación: **sólo PC** (el usuario ya priorizó PC),
con interruptor en Ajustes, desactivado por defecto en pantallas táctiles.

---

## 9 · PRIORIDAD 7 (medio) · El momento «una más»

**Dato de contexto:** hoy morir cuesta **volver a empezar**: 24 ciegas, ~8 minutos de pilotaje, ~20
tiendas. La lección que aprendes al morir («me faltó esto») caduca antes de poder usarla. Eso es lo
que separa un roguelike de un juego de mesa largo.

**Cambio exacto:** al morir, botón **«Revancha: la ciega que te mató»**.

- Guarda un *snapshot* del run al empezar cada ciega (build, oro, meta, ciega, reglas). Al morir
  puedes repetir **esa** ciega con **tu** build, una vez por run (o a cambio de 40 de legado en la
  segunda).
- Al reintentar, la tienda previa sigue disponible con las mismas ofertas (semilla guardada en el
  snapshot).
- Junto al botón, una línea de *post-mortem*: «te faltaron X puntos; la compra más barata que te los
  daba era Y».

**Criterio de aceptación:**

- Tiempo de muerte → siguiente intento: de **~15 min (nueva run) → < 20 s**.
- % de muertes seguidas de revancha: **≥ 40 %** (instrumentar contador local).
- % de revanchas ganadas: **25-45 %** (si es < 15 %, la ciega es injusta; si > 60 %, la dificultad es
  ruido).

**Riesgo:** abaratar la derrota puede quitar tensión. Por eso es **una** por run y no gratis siempre.

---

## 10 · Lo que NO tocaría

1. **El juice** (combos, flashes, banners, Nyx, música de jefe v21): está bien y es lo que hace que
   el juego parezca caro.
2. **La estructura de 3 ciegas por ante** (pequeña / grande / jefe): el problema no es la
   estructura, es la calibración. Cambiarla ahora sería huir del dato.
3. **El coche que conduce solo**: es la fantasía del original y el diferencial. La decisión en pista
   (P6) se añade **encima**, no en su lugar.
4. **El winrate del 40 %**: está donde se pidió. Lo que cambia (P1) es *de qué* se muere, no cuánto.
5. **La estética, la paleta, el CRT**: aprobados y estables desde la v9.

---

## 11 · Plan en tres tandas (si se implementa)

| Tanda | Contenido | Coste | Riesgo |
|---|---|---|---|
| **v22.1 · calibración** | P1 + P2 (metas por tipo de ciega, vueltas, causa de muerte visible) | Bajo: son 6 números y 1 pantalla | Medio: hay que re-medir con los dos bots |
| **v22.2 · tienda** | P3 + P4 (ranuras ampliables, compactar, precios ×2,2, draft con rechazo) | Medio: UI de tienda + economía | Alto: toca la economía entera |
| **v22.3 · tensión** | P5 + P6 + P7 (rango en vez de veredicto, hot-swap, revancha) | Medio-alto: UI + snapshot del run | Medio |

Cada tanda se cierra con la misma tabla de aceptación de §3, §5, §6 y §7. **Ninguna tanda se da por
buena sin `fun-audit` y `balance` a la vez**: el primero mide la tensión, el segundo que el juego no
se haya vuelto imposible para quien no optimiza.

---

## 12 · Cómo se mide (herramienta ya escrita)

```bash
cd /home/user/loopler-html
node test/fun-audit.js 4     # márgenes por tipo de ciega, sorpresa, densidad, variedad
node test/v20-metrics.js 6   # victorias, vueltas/ciega, muertes por causa, oro
node test/balance.js         # bot tonto: suelo de dificultad (hoy 7,85 etapas)
```

`fun-audit` imprime exactamente las seis cifras que hay que mover:

1. margen p50 por tipo de ciega (1,70-1,82 / 2,06-2,22 / 1,64-1,93)
2. % de ciegas superadas por tipo (100 / 99-100 / 91-92)
3. acierto de la previsión (86-90 %)
4. ciegas al filo (6 %)
5. tiendas con ranuras llenas (89 %)
6. tiendas con menos de 2 opciones pagables (0 %)

Si esas seis no se mueven, el juego no habrá cambiado por mucho contenido que se le añada.

---

## 13 · Cinco preguntas antes de tocar nada

1. **¿Aceptas que cada ciega sea exigente aunque el winrate se quede en el 40 %?** (Es el cambio de
   fondo: hoy el 64 % del tiempo no se puede perder.)
2. **¿La pista puede dejar de estar congelada?** Hot-swap de dos puertas una vez por vuelta, con
   coste de desgaste. Si la respuesta es no, la carrera seguirá siendo pasiva y habrá que aceptar
   que el juego es «tienda con cinemáticas».
3. **¿La revancha es gratis una vez por run o cuesta legado?** (Gratis = más runs, menos peso de la
   derrota.)
4. **¿Precios ×2,2 con los mismos ingresos, o bajar ingresos y mantener precios?** Lo primero hace
   que el oro se sienta fuerte; lo segundo, escaso. Recomiendo lo primero.
5. **¿Recortamos el pool de 36 puertas a 24 con identidad fuerte?** Es la forma más rápida de que la
   tienda de puertas vuelva a ser una decisión, pero se pierde contenido que ya está escrito.
