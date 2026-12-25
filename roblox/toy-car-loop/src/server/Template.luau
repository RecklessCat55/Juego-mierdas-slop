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
	-- niveles de mejora
	engine = 0,
	speed = 0,
	cars = 0,
	-- coches en la pista { c = modelo, z = tamaño, m = acabado }, de mejor a peor
	garage = { { c = "woody", z = 1, m = 1 } } :: { { c: string, z: number, m: number } },
	-- puertas { k = tipo, l = nivel }, en el orden en que se cruzan
	gates = { { k = "add", l = 1 } } :: { { k: string, l: number } },
	layout = 1,
	index = { woody = { ["1_1"] = true } } :: { [string]: { [string]: boolean } },
	indexRarities = {} :: { [string]: boolean },
	perks = { cash = 0, turbo = 0, sale = 0, offline = 0 },
	rebirths = 0,
	nyxWins = 0,
	-- lo máximo que ha pagado una sola vuelta de un coche
	best = 0,
	auto = false,
	-- paso del tutorial
	step = 0,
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
