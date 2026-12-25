# Toy Car Loop: contrato entre piezas

Quién hace qué, qué se envía y qué promete cada módulo. Las normas de código, las
herramientas y la API del kit están en `../../docs/KIT.md`.

## El juego en una frase

Tus coches de juguete dan vueltas solos por tu pista y pagan en la meta. Tú pones
**puertas** (`+5`, `×2`, …) y **el orden importa**: sumar antes de multiplicar gana mucho
más. Un turbo que hay que soltar **en verde**, un **desfile** central con coches que
cualquiera puede comprar y una **carrera contra Nyx** cada 10 minutos.

Tres cosas que tienen que sentirse siempre: se entiende sin leer, siempre hay algo que
comprar en menos de un minuto y el número de encima del coche explica el dinero.

## Mundo

- Una habitación de juguete gigante. Studs. `StreamingEnabled = false`.
- El desfile es una cinta a lo largo de Z en `x = 0`. Parcelas 1..6: impares a la
  izquierda (`x = −72`) y pares a la derecha. Todo sale de `shared/Util/Layout`:
  `plot(i)` (CFrame; −Z local mira al desfile y ahí está la meta), `spawn(i)`,
  `belt(recorrido)`, `board(1..3)`, `ring()` (circuito de la carrera), `racer(dist, carril)`,
  `spot(n)` (ventaja del coche n, de 0 a 1 de vuelta).
- `shared/Util/TrackPath`: `get(circuito)` → `{ length, step, frames, stunts, flat }`,
  `at(path, s)` → CFrame, `gates(path, sitios)` → distancia de cada sitio de puerta.
  Los CFrame de la pista son **locales a la parcela**: `Layout.plot(i) * TrackPath.at(path, s)`.

### Lo que crea el servidor (`Systems/World`)

`workspace.Map` con `Floor`, `Belt`, `Spawn`, `Plots/<1..6>` (con `Rug`) y
`Boards/<1..3>` (piezas donde el cliente pinta: 1 y 2 clasificaciones, 3 pronóstico),
más toda la decoración. **No** crea pistas, puertas, coches ni el circuito de la carrera:
eso lo dibuja cada cliente a partir de los atributos.

### Atributos de `workspace.Map.Plots.<i>` (los publica `Systems/Plots`)

| Atributo | Qué es |
| --- | --- |
| `Owner`, `OwnerName` | UserId y nombre (0 y "" si está libre) |
| `Layout` | circuito, 1.. |
| `Slots` | sitios de puerta |
| `Gates` | JSON `[[tipo, nivel], …]` en orden |
| `Cars` | JSON `[[modelo, tamaño, acabado], …]`, de mejor a peor |
| `Run` | `"d0|t0|velocidad|humor"`: distancia `d0` en el instante `t0` (reloj del servidor) y velocidad en studs/s. Humor: 0 normal, 1 turbo, 2 derrape, 3 premio |

Posición del coche `n`: `d0 + (ahora − t0) · velocidad + spot(n) · longitud`, con
`ahora = workspace:GetServerTimeNow()`.

## Números que se ven

Todo lo que se ve en la pista va multiplicado por `Economy.unit(perfil)`, y así cuadra:
la burbuja del coche = pasos de `LapSim.run` × unidad; la etiqueta «+N» de una puerta de
suma × unidad; el cartel de la meta = además × combinaciones × piruetas × potenciadores ×
premio del turbo perfecto.

## Estado público del jugador (`Pub` → `Store`)

`cash gems cps base up{engine,speed,cars} spots garage gates slots layout index
indexRarities perks rebirths nyxWins best auto turbos step plot author racing offline`
más las del kit (misiones, regalos, ajustes, pases, potenciadores…). `base` son los ingresos
sin potenciadores: con ellos se calculan los premios «por minutos».

## Mensajes (`shared/Remotes`)

Servidor → cliente

| Nombre | Datos |
| --- | --- |
| `Parade` | filas `{id, coche, tamaño, acabado, precio, nacido}`: foto completa al entrar |
| `Offer` | una fila igual: coche nuevo en el desfile |
| `Sold` | `id, parcela`: ya no está |
| `Bought` | `coche, tamaño, acabado, se_queda, vendido_por, es_nuevo` |
| `Shout` | `quién, coche, tamaño, acabado`: compra que ve todo el servidor |
| `Turbo` | `Turbo.pack(estado), suceso?, premio`: suceso `perfect good weak crash` o nil |
| `Race` | `"open", salida, semilla` · `"end", filas{clave, nombre, distancia}, distancia_de_Nyx` |
| `Racer` | `{clave, nombre, coche, acabado, d0, t0, velocidad, carril, humor}`; clave 0 = Nyx; fila de un solo elemento = se ha ido |
| `Hit` | `true` impulso, `false` aceite |

Cliente → servidor: `Pedal(pisado, calor)`, `BuyCar(id)`, `Upgrade(tipo, varios)`,
`AddGate(tipo)`, `SwapGates(a, b)`, `UpGate(sitio, varios)`, `SellGate(sitio)`,
`SetLayout(n)`, `SetAuto(sí)`, `GoHome`, `Rebirth`, `BuyPerk(tipo)`, `JoinRace(sí)`,
`Lane(−1..1)`, `Step(1..n)`.

La carrera: `open` llega `Config.Race.warn` segundos antes de la salida; dura
`Config.Race.duration`; se puede entrar hasta 20 s después de la salida. Los objetos de la
pista salen de `RaceSim.items(semilla, longitud)`: servidor y clientes calculan los mismos.

## Controladores del cliente

Cada uno tiene `start()`. Arrancan en este orden y sólo requieren a los de arriba:
`CameraRig, TrackView, Turbo, ParadeView, RaceView, Hud, Builder, RoomView, Feed, Menus,
Tutorial, Coach`. Las firmas públicas están en los esqueletos: se rellenan, no se cambian
sin avisar a quien coordina.

- **CameraRig** — `mode() Changed walk() track() ride(fn) build() race(fn) start()`. Al
  entrar, vista `track`: desde el otro lado del desfile, a unos 70 de altura, mirando a la
  pista propia, de modo que los coches en venta pasan en primer plano. Mover al personaje
  vuelve a `walk`. Botón de cámara; tocar un coche propio se sube a él (`ride`). Con
  «menos efectos» no hay sacudidas ni giros bruscos.
- **TrackView** — dibuja las seis pistas (asfalto por tramos, bordes, soportes, rizos),
  puertas con su cartel, coches y burbujas; mueve todo con `Make.move`. Predice la pista
  propia al pisar el turbo y se funde con lo que diga el servidor. Las ajenas, más baratas:
  sin burbujas y sin números. `Lap Gate speed() gateFrame(sitio) carFrame(n) highlight(sitio)`.
- **Turbo** — el botón grande (ratón, dedo, F, gatillo derecho del mando). Aguja de calor
  con zona verde. `Result Pressed button() autoButton() isOn() heat() show(sí)`.
- **ParadeView** — coches 3D por la cinta con precio encima y tarjeta abajo del que más
  conviene o el más cercano: BUY / tecla E, «sólo para el álbum» si no mejora la pista,
  «falta $X» si no llega. Se puede comprar tocando el coche. `Bought card() canBuy() show(sí)`.
- **RaceView** — aviso con botón para entrar, cuenta atrás, cámara, carriles (deslizar,
  A/D o flechas), objetos, puesto, distancia a Nyx, resultado. `Hit isRacing()`.
- **Hud** — dinero, menú, mejoras y `menuButton(id) upgradeButton(id) canRebirth()`.
- **Builder** — el editor: tira `SALIDA → puertas → META`; intercambiar con dos toques,
  comprar, subir de nivel, quitar; «por vuelta $X → $Y» antes de confirmar; pista del
  intercambio que más mejora (`LapSim.hint`); desglose de tu mejor vuelta puerta a puerta.
  `isOpen() open() close() slotButton(sitio)`.
- **RoomView** — sucesos de la habitación (luz, partículas), tableros y pronóstico.
- **Feed** — avisos: compras, gritos del servidor, coche nuevo en el álbum.
- **Menus** — álbum, circuitos, renacer, ventajas y «mientras no estabas».
- **Tutorial** — los pasos de `Goals.steps`, señalando siempre un solo objeto.
- **Coach** — consejos de una vez (`Goals.tips`).

## Textos

`shared/Strings.luau` tiene lo del catálogo. Lo de jugar (pista, turbo, desfile, carrera,
habitación) va en `StringsPlay.luau`; lo de ventanas, tutorial y consejos, en
`StringsUi.luau`. En inglés, español y portugués.

## Presupuesto de piezas

Móvil primero. Por cliente: pistas ≤ 900 piezas en total, coches ≤ 14 piezas cada uno (24
los legendarios o más raros), decoración del servidor ≤ 700 piezas. Sin sombras en lo
pequeño (`CastShadow = false`), sin transparencias superpuestas y sin crear nada por
fotograma.
