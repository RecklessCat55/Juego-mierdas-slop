--!strict
--[[
	Perfil inicial y migraciones. Al cambiar la forma de los datos: sube VERSION y
	añade migrations[versiónAnterior]. Los campos nuevos con valor por defecto no
	necesitan migración (ProfileStore los completa con Reconcile).
]]

local Template = {}

Template.VERSION = 2

Template.data = {
	version = 2,
	cash = 0,
	gems = 0,
	-- mejoras
	power = 0,
	spin = 0,
	magnet = 0,
	pen = 0,
	top = "wood",
	tops = { wood = true } :: { [string]: boolean },
	-- corral: { s = especie, z = tamaño, m = mutación, id, fav }, de mejor a peor
	pets = {} :: { { s: string, z: number, m: number, id: number, fav: boolean?, wins: number? } },
	-- la casita: quien pierde su sitio en el corral (docs/CORRAL.md)
	lodge = {} :: { { s: string, z: number, m: number, id: number, wins: number? } },
	-- último id de animal repartido
	petSeq = 0,
	-- avance: zona abierta, vida que le queda a su muro y zona de lanzamiento
	zone = 1,
	wall = 0,
	start = 1,
	index = {} :: { [string]: { [string]: boolean } },
	indexZones = {} :: { [string]: boolean },
	perks = { cash = 0, power = 0, bounty = 0, offline = 0 },
	rebirths = 0,
	nyxWins = 0,
	-- duelos (docs/DUELOS.md): premios cobrados hoy (UTC) y contra quién, copas de la
	-- semana y el último equipo. Los campos nuevos los completa Reconcile.
	duels = { day = 0, paid = 0, vs = {} :: { [string]: number }, week = 0, cups = 0, team = {} :: { number } },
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
	settings = { music = true, sfx = true, voice = true, low = false, noDuels = false },
	referredBy = 0,
	invited = {} :: { [string]: boolean },
	lastSeen = 0,
}

Template.migrations = {
	-- 1 → 2: cada animal que ya había recibe su número y aparece la casita
	[1] = function(data: any)
		local seq = 0
		for _, pet in data.pets or {} do
			seq += 1
			pet.id = seq
		end
		data.petSeq = seq
		data.lodge = data.lodge or {}
	end,
} :: { [number]: (data: any) -> () }

return Template
