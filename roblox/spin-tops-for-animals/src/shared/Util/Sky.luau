--!strict
--[[
	Calendario del cielo y de Nyx. Todo sale del reloj UTC, así que es igual en
	todos los servidores: se puede anunciar («eclipse a las 17:25») y quedar con
	amigos. Nada de esto se puede comprar.
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)
local Types = require(script.Parent.Parent.Types)

export type Kind = { id: string, icon: string, mutation: string, chance: number, weight: number, color: Color3 }

local Sky = {}

Sky.SLOT = 300
Sky.ACTIVE = 160

Sky.KINDS = {
	{ id = "golden", icon = "🌟", mutation = "Golden", chance = 0.3, weight = 26, color = Color3.fromHex("FFD75E") },
	{
		id = "blizzard",
		icon = "❄️",
		mutation = "Frozen",
		chance = 0.26,
		weight = 24,
		color = Color3.fromHex("BFE9FF"),
	},
	{
		id = "thunder",
		icon = "⚡",
		mutation = "Shocked",
		chance = 0.24,
		weight = 20,
		color = Color3.fromHex("7D86C9"),
	},
	{ id = "sugar", icon = "🍬", mutation = "Candy", chance = 0.22, weight = 15, color = Color3.fromHex("FFB0E0") },
	{
		id = "rainbow",
		icon = "🌈",
		mutation = "Rainbow",
		chance = 0.2,
		weight = 10,
		color = Color3.fromHex("9BE8FF"),
	},
	{ id = "eclipse", icon = "🌑", mutation = "Shadow", chance = 0.18, weight = 5, color = Color3.fromHex("3B2A66") },
} :: { Kind }

Sky.byId = {} :: { [string]: Kind }
for _, kind in Sky.KINDS do
	Sky.byId[kind.id] = kind
end

local function kindOfSlot(slot: number): Kind
	local rng = Rng.new(slot * 2654435 + 97)
	-- descartar el primer número: las semillas consecutivas arrancan parecidas
	rng:next()
	return rng:weighted(Sky.KINDS, function(kind: Kind): number
		return kind.weight
	end)
end

--- Tiempo activo ahora, o nil si está despejado.
function Sky.at(now: number): Types.Weather?
	local slot = math.floor(now / Sky.SLOT)
	local startsAt = slot * Sky.SLOT
	if now - startsAt >= Sky.ACTIVE then
		return nil
	end
	return { id = kindOfSlot(slot).id, startsAt = startsAt, endsAt = startsAt + Sky.ACTIVE }
end

--- Los próximos n cielos (el panel de pronóstico).
function Sky.forecast(now: number, count: number): { Types.Weather }
	local slot = math.floor(now / Sky.SLOT)
	local list: { Types.Weather } = {}
	for i = 1, count do
		local startsAt = (slot + i) * Sky.SLOT
		table.insert(list, { id = kindOfSlot(slot + i).id, startsAt = startsAt, endsAt = startsAt + Sky.ACTIVE })
	end
	return list
end

--- Próxima aparición de Nyx (≥ now), o la que está en curso.
function Sky.nyxAt(now: number): number
	local n = Config.Nyx
	local slot = math.floor((now - n.offset) / n.every)
	local current = slot * n.every + n.offset
	if now < current + n.duration then
		return current
	end
	return current + n.every
end

--- La siguiente que está por llegar, para las cuentas atrás cuando no hay pelea.
function Sky.nyxNext(now: number): number
	local at = Sky.nyxAt(now)
	return if at > now then at else at + Config.Nyx.every
end

return Sky
