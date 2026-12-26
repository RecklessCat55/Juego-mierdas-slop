--!strict
--[[
	Todos los números del juego en un sitio. Se ajustan con los bots de
	tests/balance.luau, que simulan horas de partida en segundos.
	Es legible desde el cliente: aquí no va nada secreto.
]]

local Config = {}

Config.TITLE = "Toy Car Loop"
Config.AUTHOR = "RecklessCat55"

Config.World = {
	plots = 6,
	--- distancia del centro de la parcela al desfile y separación entre parcelas
	plotX = 72,
	plotGap = 104,
	--- la alfombra de cada pista: ancho (a lo largo del desfile) y fondo
	plotWidth = 94,
	plotDepth = 92,
	beltLength = 336,
	beltWidth = 13,
	--- la habitación, de pared a pared
	room = Vector3.new(440, 170, 470),
	trackWidth = 10,
	--- circuito de la carrera contra Nyx, por encima de todo
	ringX = 158,
	ringZ = 178,
	ringY = 34,
	laneWidth = 9,
}

Config.Lap = {
	--- velocidad inicial, en studs por segundo
	speed = 38,
	--- studs por segundo → «km/h» de juguete
	kmh = 2,
}

--- coste = cost · (1 + nivel)^costPower · costGrowth^nivel
Config.Upgrades = {
	--- valor de los coches: ×growth por nivel
	engine = { base = 1, growth = 1.06, cost = 12, costPower = 1.15, costGrowth = 1.22, max = 400 },
	--- velocidad: +step de la inicial por nivel
	speed = { base = 1, step = 0.03, cost = 30, costPower = 1.35, costGrowth = 1.38, max = 50 },
	--- sitios para coches en la pista
	cars = { base = 1, step = 1, cost = 90, costPower = 1, costGrowth = 11, max = 7 },
}

Config.Gates = {
	--- sitios de puerta al empezar y como máximo; cada renacer abre uno más
	slots = 5,
	maxSlots = 12,
	--- precio de la puerta número n (la primera viene puesta)
	cost = 45,
	costGrowth = 30,
	--- precio de subir de nivel: cost · growth^(nivel−1)
	upCost = 26,
	upGrowth = 2.1,
	maxLevel = 40,
	--- parte de lo gastado que se recupera al quitarla
	refund = 0.5,
	--- las combinaciones se suman con peso decreciente
	comboWeight = 0.6,
}

Config.Turbo = {
	--- segundos de 0 a 100 % y de 100 a 0
	heat = 5,
	cool = 3.6,
	speed = 2.1,
	perfectMin = 0.78,
	perfectMax = 0.94,
	--- soltar en verde: dinero ×bonus durante unos segundos, y más si encadenas
	bonus = 1.6,
	streakStep = 0.15,
	streakMax = 4,
	seconds = 5,
	--- pasarse: los coches derrapan
	crashSpeed = 0.2,
	crashSeconds = 2.8,
	--- margen por el retardo de la red
	grace = 0.22,
	tolerance = 0.09,
	--- turbos necesarios para desbloquear el automático (gratis)
	autoAfter = 10,
	autoHeat = 0.7,
}

Config.Parade = {
	speed = 9.5,
	--- segundos entre coches con un jugador y con la sala llena
	every = 2.6,
	everyFull = 1.7,
	--- cada coche se elige para un jugador: lo que puede pagar en estos segundos
	reachSeconds = 75,
	--- probabilidad de cada distancia a su alcance
	offsets = {
		{ step = -3, weight = 6 },
		{ step = -2, weight = 14 },
		{ step = -1, weight = 24 },
		{ step = 0, weight = 28 },
		{ step = 1, weight = 15 },
		{ step = 2, weight = 8 },
		{ step = 4, weight = 3.6 },
		{ step = 7, weight = 1.2 },
		{ step = 12, weight = 0.25 },
	},
	--- lo que devuelve el coche que se queda sin sitio
	sell = 0.4,
}

Config.Rebirth = {
	cashStep = 0.5,
	cost = 2.5e6,
	costGrowth = 30,
	--- cuánto suben los precios de mejoras y puertas con cada renacer
	prices = 6,
	--- coches que conservas
	keep = 3,
	max = 60,
	gems = 25,
}

Config.Offline = { rate = 0.15, hours = 8, minimumSeconds = 120 }

Config.Index = { perCar = 0.02, perVariant = 0.005, gemsPerCar = 2, gemsPerRarity = 20 }

--- Mejoras permanentes con gemas (no se pierden al renacer)
Config.Perks = {
	cash = { step = 0.1, cost = 10, costStep = 6, max = 50 },
	turbo = { step = 0.1, cost = 10, costStep = 6, max = 30 },
	sale = { step = 0.03, cost = 8, costStep = 5, max = 15 },
	offline = { step = 0.05, cost = 8, costStep = 5, max = 10 },
}

Config.Race = {
	--- cada 10 min (reloj UTC: en todos los servidores a la vez), a los :05, :15…
	every = 600,
	offset = 300,
	duration = 60,
	warn = 30,
	--- últimos segundos de la parrilla, con números grandes
	countdown = 4,
	speed = 74,
	--- recuadro de impulso y mancha de aceite
	boost = 1.55,
	boostSeconds = 1.6,
	oil = 0.4,
	oilSeconds = 1.3,
	--- studs entre filas de objetos
	itemGap = 62,
	--- Nyx: velocidad media y cuánto se deja alcanzar
	nyxSpeed = 101,
	nyxPull = 0.09,
	nyxMin = 78,
	nyxMax = 126,
	winMinutes = 8,
	loseMinutes = 3,
	winGems = 12,
	loseGems = 4,
	--- victorias para llevarse su coche
	winsForCar = 7,
	--- su coche vale tantas veces tu mejor coche de los demás
	carFactor = 1.5,
}

Config.Friends = { perFriend = 0.15, maxFriends = 5 }

--- Lo que se puede tocar en caliente desde Creator Dashboard → Configs
Config.Live = {
	cash_mult = 1,
	parade_mult = 1,
	mutation_mult = 1,
	event_message = "",
}

return Config
