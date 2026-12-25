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
	moveSpeed = 120,
	hitTime = 0.15,
	hitTimeMin = 0.05,
	launchTime = 0.55,
	endTime = 0.55,
	--- golpes que está dispuesta a gastar en un animal que no has elegido tú
	patience = 8,
	maxEvents = 170,
	--- en los primeros lanzamientos el imán es generoso: siempre hay premio
	rookieRuns = 4,
	rookieMagnet = 46,
	--- lanzamientos necesarios para desbloquear el lanzamiento automático (gratis)
	autoAfter = 12,
	autoPower = 0.7,
}

--- coste = cost · (1 + nivel)^costPower · costGrowth^nivel: los primeros niveles son
--- casi gratis y después cada zona pide un esfuerzo parecido
Config.Upgrades = {
	power = { base = 6, growth = 1.1, cost = 14, costPower = 1.2, costGrowth = 1.18, max = 400 },
	spin = { base = 8, step = 1, cost = 60, costPower = 1.5, costGrowth = 1.3, max = 52 },
	magnet = { base = 15, step = 2, cost = 45, costPower = 1.5, costGrowth = 1.45, max = 24 },
	pen = { base = 8, step = 1, cost = 400, costPower = 1, costGrowth = 2.6, max = 12 },
}

Config.Animals = {
	incomeBase = 1,
	incomePerZone = 3.2,
	hpBase = 20,
	hpPerZone = 4,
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
	cost = 2e6,
	costPerZone = 5,
	--- animales que conservas
	keep = 3,
	--- renaceres que aún dan un hueco de corral más
	maxSlots = 10,
	max = 60,
	gems = 25,
}

Config.Offline = { rate = 0.5, hours = 8, minimumSeconds = 120 }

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

Config.Friends = { perFriend = 0.15, maxFriends = 5 }

--- Lo que se puede tocar en caliente desde Creator Dashboard → Configs
Config.Live = {
	cash_mult = 1,
	power_mult = 1,
	mutation_mult = 1,
	event_message = "",
}

return Config
