--!strict
--[[
	Perfil inicial y migraciones. Al cambiar la forma de los datos: sube VERSION y
	añade migrations[versiónAnterior]. Los campos nuevos con valor por defecto no
	necesitan migración (ProfileStore los completa con Reconcile).
]]

local Template = {}

Template.VERSION = 1

Template.data = {
	version = 1,
	cash = 0,
	gems = 0,
	-- mejoras
	power = 0,
	spin = 0,
	magnet = 0,
	pen = 0,
	top = "wood",
	tops = { wood = true } :: { [string]: boolean },
	-- corral: { s = especie, z = tamaño, m = mutación }, de mejor a peor
	pets = {} :: { { s: string, z: number, m: number } },
	-- avance: zona abierta, vida que le queda a su muro y zona de lanzamiento
	zone = 1,
	wall = 0,
	start = 1,
	index = {} :: { [string]: { [string]: boolean } },
	indexZones = {} :: { [string]: boolean },
	perks = { cash = 0, power = 0, bounty = 0, offline = 0 },
	rebirths = 0,
	nyxWins = 0,
	auto = false,
	-- con el automático, compra sola la mejora más barata
	autoBuy = true,
	-- paso del tutorial
	step = 0,
	-- ya ha tenido su primera Fiebre
	fevered = false,
	-- campos del kit
	stats = {} :: { [string]: number },
	boosts = {} :: { [string]: number },
	receipts = {} :: { string },
	once = {} :: { [string]: boolean },
	daily = { last = 0, streak = 0 },
	gifts = { day = 0, secs = 0, claimed = 0 },
	codes = {} :: { [string]: number },
	quests = { active = {}, done = {} } :: { active: { any }, done: { [string]: number } },
	settings = { music = true, sfx = true, voice = true, low = false },
	referredBy = 0,
	invited = {} :: { [string]: boolean },
	lastSeen = 0,
}

Template.migrations = {} :: { [number]: (data: any) -> () }

return Template
