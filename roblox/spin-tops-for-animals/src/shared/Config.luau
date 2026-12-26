--!strict
--[[
	Todos los números del juego en un sitio. Se ajustan con los bots de
	tests/balance.luau, que simulan horas de partida en segundos.
	Es legible desde el cliente: aquí no va nada secreto.
]]

local Config = {}

Config.TITLE = "Spin Tops For Animals"
Config.AUTHOR = "RecklessCat55"

Config.World = {
	--- ancho del campo y largo de cada zona, en studs
	laneWidth = 120,
	zoneLength = 130,
	--- z donde empieza la primera zona
	laneStart = 96,
	zones = 12,
	plots = 8,
	plotWidth = 46,
	plotDepth = 62,
	--- centro del estadio de Nyx
	stadium = Vector3.new(0, 0, -175),
	bowlRadius = 46,
}

Config.Run = {
	perfectMin = 0.8,
	perfectMax = 0.94,
	perfectMult = 1.25,
	--- giro que cuesta avanzar un stud y dar un golpe
	travelCost = 0.012,
	hitCost = 1,
	--- cada golpe quita al menos esta parte de la vida máxima del animal
	minHit = 0.17,
	moveSpeed = 55,
	hitTime = 0.15,
	hitTimeMin = 0.05,
	launchTime = 0.55,
	endTime = 0.55,
	--- golpes que está dispuesta a gastar en un animal que no has elegido tú
	patience = 11,
	maxEvents = 700,
	--- en los primeros lanzamientos el imán es generoso: siempre hay premio
	rookieRuns = 4,
	rookieMagnet = 46,
	--- lanzamientos en los que (además de siempre en la zona 1) la embestida ayuda:
	--- corrige la mala puntería y vence al primero que toca (`Dash.guidedHit`)
	guideRuns = 30,
	--- lanzamientos necesarios para desbloquear el lanzamiento automático (gratis)
	autoAfter = 12,
	autoPower = 0.3,
	--- el servidor calcula este margen por delante de lo que se ve, cada `tick` s
	--- el servidor calcula con este retraso, para que quepa el volante de quien juega
	lag = 0.25,
	tick = 0.1,
	--- duración máxima de una tirada, pase lo que pase
	maxTime = 25,
	--- rollo rugby: rumbo máximo respecto a «adelante» y al salir de un derribo (grados)
	cone = 45,
	exit = 35,
	--- cuánto gira por stud: base + por punto de imán (grados)
	turn = 2.2,
	turnPerMagnet = 0.035,
	--- el imán ve por delante `reach` + su valor, en studs
	reach = 16,
	--- un golpe empuja `push / radio del animal` studs, entre pushMin y pushMax
	push = 9,
	pushMin = 1.5,
	pushMax = 6,
	--- aplastado contra algo (ya no puede avanzar): daño extra
	squash = 0.25,
	--- retroceso al embestir el muro
	ramBack = 2.2,
	--- cada tantos golpes al muro cae un cascote sobre el animal más cercano (a menos
	--- de `debrisRadius`): el giro gastado contra la piedra también vence animales
	debrisEvery = 8,
	debrisRadius = 45,
	--- daño y giro que cuesta golpear de rebote a otro con el animal empujado
	caromDamage = 0.75,
}

--- La embestida: lo que hace el jugador durante la tirada
--- Conducir (docs/PARTIDA.md §3)
Config.Drive = {
	--- paso fijo de la simulación (s)
	step = 1 / 20,
	--- giro del volante (grados por segundo)
	turnRate = 200,
	--- sin tocar este rato, el cliente devuelve el volante al piloto
	release = 1.2,
	--- ayuda del imán con las manos puestas: studs antes de tocar y margen de roce
	assist = 4,
	assistPerMagnet = 0.2,
	graze = 1,
	grazePerMagnet = 0.04,
	assistRate = 70,
	--- corrección de la peonza propia: por debajo nada; por encima de `snap` salta
	tolerance = 1,
	snap = 10,
}

Config.Dash = {
	--- ¡PLACAJE!: golpe y ventana (s antes de tocar)
	tackle = 3,
	tackleWindow = 0.25,
	start = 2,
	max = 3,
	--- +1 carga cada tantos animales de combo
	comboPerCharge = 4,
	speed = 2.2,
	--- recorre hasta el punto y `follow` studs más, entre `min` y `reach`
	min = 20,
	reach = 60,
	follow = 14,
	--- daño del golpazo, contra un caparazón y contra el muro
	damage = 2,
	--- la embestida quita al menos esta parte de la vida máxima (ver Run.minHit)
	minHit = 0.38,
	--- lo mismo para quien empieza: con el 38 % atravesaba, lo dejaba herido atrás y
	--- embestir era tirar el lanzamiento
	guidedHit = 1,
	shell = 3,
	wall = 3,
	--- animales caídos con una sola embestida para que cuente como «strike»
	strike = 3,
}

--- El especial de cada peonza (docs/PARTIDA.md §12.3): la carga se llena con `combo`
--- animales vencidos y se guarda entre tiradas. Se abre al tener `tops` peonzas.
--- `times` = veces la fuerza de cada golpe (como poco, `Run.minHit`); `every` = cada
--- cuánto pega el que dura; distancias en studs, tiempos en segundos. `blow` = parte
--- de la vida que quitan como poco los de un solo golpe (como una embestida).
Config.Special = {
	combo = 8,
	tops = 2,
	blow = 0.38,
	wood = { time = 1, every = 0.35, radius = 10, times = 0.6 },
	rubber = { time = 0.8, radius = 16, times = 1.5 },
	saw = { time = 2, every = 0.6, times = 1 },
	hammer = { hit = 6, radius = 14, times = 1 },
	magnet = { radius = 40, most = 10 },
	drill = { length = 30, radius = 14, times = 1.5 },
	comet = { length = 110, width = 5 },
	storm = { count = 6, range = 60, times = 1.5 },
	twin = { time = 5, every = 0.5, times = 0.5, radius = 4, side = 6 },
	gravity = { time = 2, every = 0.5, ahead = 16, radius = 18, times = 0.6 },
	phoenix = { spin = 0.4, radius = 24, times = 1.5 },
	star = { count = 8, radius = 8, times = 1.5, range = 60 },
	crown = { time = 4, pay = 3 },
	lanegra = { rows = { 12, 26, 40 }, width = 5, times = 2 },
}

--- Racha de perfectos (§12.2): el `streak`-ésimo seguido es el LANZAMIENTO DE ORO.
Config.Gold = { streak = 3, radius = 1.4, power = 1.5 }

--- Último tirón (§12.5): al acabarse el giro, un aro de `time` s; pulsar entre `early`
--- y el cierre devuelve `spin` del giro. A partir de la tirada `after` + 1.
Config.Pull = { time = 0.9, early = 0.25, spin = 0.3, after = 5 }

--- Números de los rasgos (quién tiene cuál: shared/Traits)
Config.Traits = {
	shellHits = 3,
	shellMult = 0.35,
	--- veces más lejos que lanza un saltarín, y giro que devuelve (con tope por tirada)
	bouncyReach = 3,
	--- sólo rebota si le quedan menos de estos golpes de fuerza
	bouncyHits = 3,
	bouncySpin = 1,
	bouncyMax = 6,
	--- explosión al caer: veces la fuerza y radio
	boomPower = 2.5,
	boomRadius = 20,
	--- rodada de un grandullón: studs y veces la fuerza
	heavyRoll = 45,
	heavyPower = 2,
}

--- Animales voladores (docs/VOLADORES.md; la posición la calcula Util/Air)
Config.Air = {
	--- toques que aguanta, sea cual sea la fuerza
	touches = 3,
	--- segundos que se queda y cada cuánto aparece uno en cada zona
	stay = 75,
	every = { 120, 180 },
	--- el primero de cada zona, al arrancar el servidor
	first = { 20, 150 },
	--- altura a la que vuela (la del salto de la rampa)
	height = 12,
	--- dan vueltas alrededor de un punto `ahead` studs por delante de la rampa (nunca más
	--- allá de `far` dentro de la zona, para que el muro no tape el salto)
	ahead = 22,
	far = 108,
	orbit = 7,
	--- vueltas: radianes por segundo, y segundos que tarda en ir a la rampa del turno nuevo
	turn = 1.1,
	glide = 3,
	--- embestida hacia arriba: hasta dónde llega y margen de roce (studs)
	reach = 22,
	grace = 0.5,
	--- segundos que tarda en caer con él
	drop = 0.25,
}

--- Recargas y champiñones (Util/Pickups)
Config.Pickups = {
	mud = 2,
	mudRadius = 7,
	mudSlow = 0.5,
	rampRadius = 4,
	jumpTime = 1,
	crushRadius = 14,
	crushPower = 3,
	turn = 25,
	perZone = 3,
	--- batería: fracción del giro máximo
	battery = 0.3,
	giantTime = 5,
	giantRadius = 1.8,
	giantPower = 1.8,
	bombPower = 4,
	bombRadius = 24,
	coinsSeconds = 15,
	--- lo mínimo que da una recarga de monedas (quien empieza no tiene ingresos)
	coinsMin = 30,
	cloneTime = 6,
	cloneHits = 1,
	bumperSpin = 0.5,
	--- rebotes en champiñón que devuelven giro por tirada
	bumperMax = 6,
	bumperBoost = 1.5,
	bumperReach = 16,
}

--- coste = cost · (1 + nivel)^costPower · costGrowth^nivel: los primeros niveles son
--- casi gratis y después cada zona pide un esfuerzo parecido
--- `knee`/`late`: a partir de ese nivel cada uno cuesta `late` veces más (además de
--- costGrowth), para que ninguna mejora se agote antes de la última zona.
Config.Upgrades = {
	power = { base = 6, growth = 1.1, cost = 14, costPower = 1.2, costGrowth = 1.18, max = 400 },
	spin = { base = 8, step = 1, cost = 60, costPower = 1.5, costGrowth = 1.3, max = 52 },
	magnet = { base = 15, step = 2, cost = 45, costPower = 1.5, costGrowth = 1.45, max = 24, knee = 14, late = 1.9 },
	pen = { base = 8, step = 1, cost = 400, costPower = 1, costGrowth = 2.6, max = 12, knee = 6, late = 2.6 },
}

Config.Animals = {
	incomeBase = 1,
	incomePerZone = 3.2,
	hpBase = 20,
	hpPerZone = 3.2,
	--- al vencerlo paga al instante estos segundos de su ingreso
	bountySeconds = 4,
	--- lo que paga un animal que no cabe en el corral
	sellSeconds = 6,
	comboStep = 0.1,
	comboMax = 3,
	perZone = 12,
	perExtraPlayer = 2,
	maxPerZone = 20,
	respawn = { 5, 11 },
	--- segundos sin recibir golpes para que se recupere
	regenAfter = 25,
}

Config.Walls = { hpBase = 1200, hpGrowth = 5.5 }

Config.Rebirth = {
	--- zona necesaria para el primer renacer; una más cada vez
	firstZone = 4,
	cashStep = 0.5,
	powerStep = 0.3,
	--- precio de cada renacer, medido con tests/balance conduciendo: el primero a los
	--- 22-27 min jugando (en automático, más tarde) y los siguientes entre 12 y 40.
	costs = { 4e8, 8e9, 4e10, 4.5e11, 1.5e12, 2.4e12, 3.5e12, 4.8e12, 6.2e12, 8e12 },
	costGrowth = 1.8,
	--- animales que conservas
	keep = 3,
	--- renaceres que aún dan un hueco de corral más
	maxSlots = 10,
	max = 60,
	gems = 25,
}

--- El corral es tuyo (docs/CORRAL.md): animales fijados y la casita
Config.Pen = {
	--- fijados al empezar, uno más cada `favEvery` renaceres, hasta `favMax`
	favBase = 3,
	favEvery = 2,
	favMax = 8,
	--- sitios de la casita y desde cuántos ocupados se avisa
	lodge = 60,
	warn = 50,
}

--- Modo automático: compra sola (mejoras y peonzas de monedas) y elige dónde tirar
Config.Auto = {
	every = 6,
	--- lo que aporta cada compra: se elige la de menor precio por punto (Economy.bestBuy)
	value = { power = 1, spin = 1.2, magnet = 1.2, pen = 1.6, top = 14 },
	--- con la zona de renacer abierta, si con estos segundos de ingresos ya llega, ahorra
	saveSeconds = 120,
	--- tira a la zona más nueva, salvo una de cada `farm` tiradas, que va a la más alta
	--- donde un común cae con `hits` golpes a pulso
	farm = 4,
	hits = 5,
}

Config.Offline = { rate = 0.15, hours = 8, minimumSeconds = 120 }

Config.Index = { perSpecies = 0.02, perVariant = 0.005, gemsPerSpecies = 2, gemsPerZone = 15 }

--- Mejoras permanentes con gemas (no se pierden al renacer)
Config.Perks = {
	cash = { step = 0.1, cost = 10, costStep = 6, max = 50 },
	power = { step = 0.1, cost = 10, costStep = 6, max = 50 },
	bounty = { step = 0.2, cost = 8, costStep = 5, max = 30 },
	offline = { step = 0.05, cost = 8, costStep = 5, max = 10 },
}

Config.Nyx = {
	--- cada 10 min (reloj UTC: en todos los servidores a la vez), a los :05, :15…
	every = 600,
	offset = 300,
	duration = 80,
	warn = 30,
	hpBase = 12,
	hpPerPlayer = 50,
	relaunch = 1.6,
	--- segundos que una peonza caída espera un rescate y giro con el que vuelve
	downTime = 4,
	rescueSpin = 0.5,
	--- premios en minutos de ingresos y gemas
	winMinutes = 8,
	loseMinutes = 3,
	winGems = 12,
	loseGems = 4,
	--- victorias para llevarse su peonza
	winsForTop = 7,
}

--- Duelos de animales (docs/DUELOS.md). Los números del choque están medidos con miles de
--- duelos simulados (Util/DuelSim.spec): si se tocan, pasar las pruebas.
Config.Duel = {
	team = 3,
	--- segundos: el reto en pantalla, lo que se busca antes del rival de la casa, elegir
	--- equipo, elegir jugada, ver el choque y el duelo entero
	inviteTime = 10,
	searchTime = 15,
	teamTime = 15,
	moveTime = 5,
	revealTime = 1.7,
	introTime = 2,
	limit = 120,
	--- para que nadie moleste: segundos entre dos retos a la misma persona (de quien
	--- sea) y antes de que alguien pueda volver a retar a la misma
	quiet = 20,
	again = 90,
	--- premio en minutos de ingreso; contra la casa, `houseShare` y sin copas
	winMinutes = 3,
	loseMinutes = 1,
	houseShare = 1 / 3,
	--- duelos con premio al día (UTC) y contra la misma persona
	daily = 10,
	perRival = 3,
	--- el choque: mareo que aguanta cada animal, empujón al ganar y al empatar
	full = 100,
	hit = 30,
	tie = 8,
	--- rareza, tamaño y mutación: el mejor empuja como mucho esto más que el peor
	spread = 0.08,
	--- el carácter, una vez por animal
	dodge = 0.35,
	shell = 0.5,
	bounce = 0.5,
	boom = 18,
	heavy = 2,
	--- el pesado que gana su primer choque sin estar plantado (si el doble fuera sólo
	--- plantado, repetir 🛡️ ganaba 7 de cada 10 duelos entre pesados)
	heavyElse = 1.4,
	grit = 2,
}

Config.Friends = { perFriend = 0.15, maxFriends = 5 }

--- Lo que se puede tocar en caliente desde Creator Dashboard → Configs
Config.Live = {
	cash_mult = 1,
	power_mult = 1,
	mutation_mult = 1,
	event_message = "",
}

return Config
