# El kit y las herramientas

Guía para trabajar en los dos juegos de Roblox de esta carpeta. Todo lo común vive en
`kit/` (fuente única) y `herramientas/sync-kit.py` lo copia dentro de cada proyecto
(`src/{shared,server,client}/Kit`), así cada juego es autocontenido. **No se edita
nunca una copia**: se edita `kit/` y se sincroniza.

```
roblox/
  kit/{shared,server,client}   código común · kit/root: ficheros comunes de la raíz (pruebas)
  herramientas/                comprobar, jugar sin Studio, fotos, publicar
  spin-tops-for-animals/       juego 1 (de Último Giro)
  toy-car-loop/                juego 2 (de The Loopler)
```

## Normas de código

- Todo `.luau` empieza por `--!strict` y pasa los **dos** analizadores de Luau, selene y stylua.
- Un solo `Script` (`src/server/init.server.luau`) y un solo `LocalScript`
  (`src/client/init.client.luau`). Lo demás, ModuleScripts: `server/Systems/*` y
  `client/Controllers/*` con dos fases (`init()` y `start()`; en el cliente sólo `start()`).
- Nada de `_G`, ni ciclos de `require`. Lógica pura en `shared/Util/` con su
  `<Módulo>.spec.luau` al lado; el azar se inyecta (`Kit.Rng`).
- El servidor decide todo. El cliente pide y pinta. Los remotos salen de una lista única
  (`shared/Remotes.luau`), sólo los crea el servidor y validan tipo → rango → permiso →
  plausibilidad, con límite de ritmo; lo inválido se ignora en silencio.
- Limpieza siempre: tablas por `Player` vaciadas en `PlayerRemoving`, conexiones con `Trove`,
  nada de crear tablas o instancias por fotograma, efectos reciclados, piezas ancladas y
  movidas con `Make.move` (BulkMoveTo). Remotos ≤ 10 por segundo.
- Interfaz en Scale, con `UIAspectRatioConstraint` y tamaño máximo de texto; pensada
  primero para un móvil en horizontal (nada importante bajo el joystick, abajo a la
  izquierda, ni bajo el botón de saltar, abajo a la derecha).
- Menos es más: cada cosa aparece cuando ya sirve para algo.
- Textos en inglés, español y portugués en `shared/Strings.luau`: `add(clave, en, es, pt)`
  con los mismos `{huecos}` en los tres. En el código, `Loc.t(clave, { hueco = valor })`.
- Comentarios en español, pocos y sobre el porqué. Miembros de Roblox no obsoletos (el
  simulador hace fallar la prueba si se usa uno).
- Nada aleatorio que se pueda comprar; nada que perjudique a otro jugador.

## Herramientas (ejecutar desde `roblox/`)

| Orden | Para qué |
| --- | --- |
| `herramientas/errores.sh <proy> [filtro]` | tipos (dos analizadores), lint y formato. Con filtro (regex de ruta) sólo formatea y enseña esos ficheros |
| `herramientas/todo.sh <proy>` | todo en paralelo: estático, unitarias, partidas y paquete |
| `cd <proy> && lune run tests/specs [filtro]` | pruebas unitarias (`*.spec.luau`, estilo TestEZ) |
| `cd <proy> && lune run tests/balance [min]` | bots de economía |
| `lune run herramientas/jugar.luau <proy> [filtro]` | partidas completas simuladas, servidor y clientes |
| `node herramientas/foto.js volcado.json salida.png` | dibuja un volcado del simulador |
| `python3 herramientas/sync-kit.py [--check]` | copia el kit a los proyectos |

`ANCHO=200 LINEAS=60` amplían lo que enseña `errores.sh`.

### Jugar sin Studio

`herramientas/mundo/` es un Roblox de mentira que ejecuta el código **real** del juego:
reloj virtual, instancias comprobadas contra la API del motor, interfaz con su maquetado,
DataStores, compras y red con retardo y pérdidas.

```lua
--!nocheck
local fs = require("@lune/fs")
local Partida = require("…/roblox/herramientas/mundo/partida")   -- ruta RELATIVA al script
local Volcado = require("…/roblox/herramientas/mundo/volcado")

local p = Partida.nueva("spin-tops-for-animals", { creador = 1001, compra = function(userId, id, tipo) end })
p:corre(2)                                   -- segundos virtuales
local c = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es", dispositivo = Partida.DISPOSITIVOS.movil })
p:hasta(20, function() return #c:botones() > 0 end)
c:botones(filtro)  c:pulsa(boton, segundos)  c:texto(objeto)  c:tecla("E", segundos)
c:tocaMundo(Vector3)  c:baja(x, y)  c:sube()  c:ve(punto)   -- c.guiJugador c.jugador c.jugadorServidor c.camara
p:modulo(c, "Controllers.Launcher")          -- módulo vivo del cliente ("Shared.Kit.Loc", "Kit.Store"…)
p:modulo(p.servidores[1], "Systems.Runs")    -- o del servidor
p:como(mundo, function() … end)              -- ejecuta código dentro de ese mundo
p:cierra(servidor, conGente)                 -- cierra el servidor; `true` = sin echar antes a nadie
fs.writeFile("x.json", Volcado.foto(c, { camara = CFrame, fov = 70, sinInterfaz = true }))
-- p.fallos p.avisos p.textos p.trafico p.nube(.fallos = prob) p.servidores p.clientes
-- p.nube.fallan.UserOwnsGamePassAsync = 3   (fallan las 3 próximas llamadas a ese método)
```

- Como en Roblox, un recibo sin confirmar sólo se repite al volver a entrar o con otra compra
  (`Servicios.recibo(servidor, userId, productId)` crea uno; `Servicios.ajuste(p.nube, clave,
  valor)` cambia la configuración en caliente; `Servicios` = `herramientas/mundo/servicios`).
- `DISPOSITIVOS`: `escritorio`, `movil`, `movilPequeno`, `tableta`.
- Órdenes de prueba (sólo creador o Studio), por el mismo camino que el juego real:
  `p:como(p.servidores[1], function() Cheats.run(c.jugadorServidor, "cash 1e6") end)` con
  `Cheats = p:modulo(p.servidores[1], "Kit.Cheats")`. En el chat del juego: `/gm cash 1e6`.
- `fs` sólo desde el hilo principal. Los `require` de lune son rutas relativas.
- Las partidas de cada juego están en `herramientas/partidas/<proy>.luau` (y las comunes a
  los dos en `comun.luau`, con sus datos en `<proy>.datos.luau`). API: `t.caso(nombre, fn)`,
  `t.nueva(opciones)`, `t.vale(cond, msg)`, `t.igual`, `t.cerca(a, b, tol, msg)`,
  `t.tolera(patrón)`, `t.datos(p, c)` (perfil vivo), `t.publico(p, c, clave)`,
  `t.orden(p, c, "gems 5")`, `t.ids`, `t.DISPOSITIVOS`. Cualquier error, aviso o miembro
  obsoleto durante una partida la hace fallar.
- Fotos: `MUNDO_NPM=<carpeta con three y @fontsource/{fredoka-one,luckiest-guy}>`.

No es Roblox: no comprueba física de personajes, ni el rendimiento real, ni el aspecto
exacto de luces y materiales. Antes de publicar hay que probar en Studio.

## API del kit

### shared
- **Signal** `new<T...>()` → `:Connect(fn)`, `:Fire(...)`, `:Once`, `:Wait` · **Trove** `new()` → `:add(x)`, `:clean()`
- **Validators** `finite boolean number(a,b) integer(a,b) text(max) keyOf(mapa) optional(v)`
- **Rng** `new(semilla)` → `:next() :range(a,b) :int(a,b) :chance(p) :pick(lista) :weighted(lista, peso)`; `seedOf(texto)`
- **Fmt** `short(1234)="1.23K" cash clock("4:05") span percent` · **Try** `Try(fn): (boolean, any)`
- **Loc** `add setLocale locale has t(clave, vars) all`
- **Net** lista `{ Nombre = { dir="S2C"|"C2S", args={validadores}, rate={perSecond, burst}, unreliable? } }`;
  servidor: `handle(nombre, fn(player, …))`, `send(player, nombre, …)`, `sendAll`; cliente: `fire`, `on`
- **Make** `part{…}` (anclada), `rig(nombre, piezas, escala) -> (Model, raíz)`, `static(nombre, piezas, cframe, escala, padre)`,
  `move(raíces, cframes)`, `rgb(hex)`. `Piece = { s="block|ball|cyl|wedge|corner", z=tamaño, p=posición, r=grados, c=Color3, m=material, t=transparencia, n=nombre, shadow }`,
  con el suelo en y=0 y el frente mirando a −Z; un cilindro de pie lleva `r=(0,0,90)` y `z=(alto, diámetro, diámetro)`.
- **KitRemotes** (S2C State, Reward, Toast; C2S Ready, BuyPass, BuyProduct, WatchAd, ClaimQuest, ClaimDaily, ClaimGift, Redeem, InviteOpened, SetSetting, Tip, Cheat) y **KitStrings**.

### server
- **Data** `onLoad(orden, fn(player, data, esNuevo))`, `onLeave(fn)` (al irse, al cerrarse el servidor o si otro toma la sesión; siempre antes de guardar), `get(player)`, `profile`, `players()` (con perfil cargado), `message(userId, {kind=…})`, `onMessage`. Perfil = tabla viva; ProfileStore guarda y bloquea la sesión.
- **Pub** estado público de cada jugador: `set(player, clave, valor)`, `get`, `onReady(fn(player))` (fotos completas para quien llega). Agrupa a 10 Hz.
- **Wallet** `balance add(player, "cash"|"gems", n, origen, sku?) canAfford spend(…): boolean set`
- **Stats** `get add(player, nombre, n) max` (las misiones miran aquí) · **Analytics** `step event(player, nombre, n?) funnel flow`
- **Boosts** `define(id, {stat, mult}) provide(stat, fn(player) -> mult) onChange(fn) multiplier(player, stat) give(player, id, segs) giveServer(id, segs)`
- **Rewards** `Reward = {kind, n?, id?, min?}` (cash = minutos de ingresos con mínimo, gems, boost, y los que registre el juego) · `register(kind, fn) setIncome(fn) publish(player) grant(player, reward, origen, callado?)`. La clave pública `base` es el ingreso por segundo sin pases ni potenciadores, con el que se pagan (y se deben describir) los premios por minutos; `publish` la pone al momento y, sin llamarlo, se refresca cada segundo
- **Market** `owns(player, pase) PassGranted Bought simulate(player, clave)`. Un pase comprado se entrega cuando `UserOwnsGamePassAsync` lo confirma (la señal del cliente no basta); quien tiene el pase `vip` lleva el atributo `Vip = true` en su `Player` (replicado) · **LiveConfig** `get number onChange(fn)` (al llegar valores nuevos; `Boosts` ya avisa por `onChange`)
- En una misión, `when(data, missing) -> boolean` dice si ahora se pueden hacer `missing` más: si no, ni sale ni se queda entre las activas (se revisa al entrar y al cobrar otra)
- **Quests/Daily/Codes/Social/Boards/Settings/Tips/Cheats** `.start(…)`; **Cheats** `register(nombre, fn(player, args) -> texto?)`

### client
- **Ui** `new(clase, props, hijos) tween(obj, info, meta) corner stroke aspect pad screen(nombre, orden) text{…, maxText, stroke} frame button{parent, text, icon, color, size, position, anchor, order, aspect, maxText, z, onClick} -> {root, face, label, setText, setColor, setEnabled, pop} bar{…} -> {set(fracción, texto?)} pop(obj, cuánto?) lighter darker`; colores `INK WHITE GREEN BLUE YELLOW ORANGE RED PINK PURPLE TEAL GRAY PANEL CARD SOFT`, `RARITY[…]`; `FONT` (FredokaOne), `TITLE` (LuckiestGuy); `FAST SMOOTH BOUNCY`
- **Store** espejo de `Pub`: `get number on(clave, fn(valor, anterior)) isLoaded Loaded`
- **Panels** `add{name, title(), color, size, build(body), onOpen, onClose} open close toggle current scroller row` · **Common.start{…}** tienda, misiones, diario, regalos y ajustes; `giftReady questReady invite describe`
- **Dash** `money(gui) corner(gui) menu(gui, {{id,icon,color}}, unlocked) -> {root, badge, tick} upgrades(gui, items, {cost,max,value}, unlocked) -> {root, tick, show} paintBoosts(Config.Friends) reveal(obj, abierto)`
- **Extras** `perks(lista, coste) offline(diario)` · **BoardView** `list(pieza, título, n) ranking(pieza, id, título, fn)`
- **Fx** `number(pos, texto, color, tamaño?) burst(pos, color, n?, tamaño?) confetti fly(icono, desdeVector2, objeto, n?) shake isCalm` · **Toast** `show(texto, "good|bad|info|gold|epic", icono?)` · **Sfx** `play(id, tono?, volumen?)`
- **Guide** (tutorial) `point(objeto, texto) say clear` · **Tips** (consejos de una vez) `offer(id, texto, objeto?) seen dismiss` · **Preview** `new(piezas, {parent, size, position, anchor, yaw, spin, shadow, z})` · **Counter** `new(pinta, segs)`
- Orden de pantallas: Hud 10, evento 15, acción 20, avisos 25, Pop 30, ventanas 40, Toasts 60, Fx 70, Guide 80.
- **Ui.outline(etiqueta, grosor, color?)** borde de texto que se va con el texto (`UIStroke.Transparency` es aparte de `TextTransparency`: sin esto quedan letras fantasma). `jugar.luau` falla si ve un texto invisible con borde.
- **Fx.number**: tamaño en píxeles (no crece sin límite junto a la cámara); `tamaño >= 1.45` es crítico.

### Pop: letras con vida
Sólo para momentos (veredictos, golpes, combo); la información sigue con `Ui.text`. Todo sale de reservas y se anima en un `Heartbeat`; con `Fx.isCalm()` no hay temblores ni destellos.
- `Pop.start()` crea las reservas al arrancar.
- `Pop.word(texto, estilo, {at?: UDim2, size?: number, quiet?: boolean})` cartel en pantalla; `quiet` = pequeño y apartado (automático).
- `Pop.world(posición, texto, estilo, tamaño?)` cartel de cómic en el mundo.
- `Pop.combo(cuenta, mejor?, quiet?)` contador vivo (a partir de 2; tramos 2, 4, 7, 11, 16).
- `Pop.comboEnd(total, {mult?, target?: GuiObject, onArrive?})` recuento y vuelo al dinero.
- `Pop.clear()` quita todo al cambiar de escena.
- Estilos: `perfect good weak smash crack dodge boing boom strike giant reward boss round` (uno desconocido sale como `good`).
