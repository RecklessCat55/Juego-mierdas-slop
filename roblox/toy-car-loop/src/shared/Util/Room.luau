--!strict
--[[
	Lo que pasa en la habitación (se apagan las luces, fiesta disco…) y cuándo hay
	carrera contra Nyx. Todo sale del reloj UTC: es igual en todos los servidores, se
	puede anunciar y quedar con amigos. Nada de esto se puede comprar.
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)
local Types = require(script.Parent.Parent.Types)

export type Kind = { id: string, icon: string, mutation: string, chance: number, weight: number, color: Color3 }

local Room = {}

Room.SLOT = 300
Room.ACTIVE = 160

Room.KINDS = {
	{ id = "golden", icon = "🌟", mutation = "gold", chance = 0.3, weight = 27, color = Color3.fromHex("FFD75E") },
	{ id = "sugar", icon = "🍬", mutation = "candy", chance = 0.27, weight = 24, color = Color3.fromHex("FFB0E0") },
	{
		id = "bubbles",
		icon = "🫧",
		mutation = "bubble",
		chance = 0.25,
		weight = 20,
		color = Color3.fromHex("9BE8FF"),
	},
	{ id = "lights", icon = "🌙", mutation = "glow", chance = 0.23, weight = 17, color = Color3.fromHex("5A5FC4") },
	{ id = "disco", icon = "🪩", mutation = "disco", chance = 0.2, weight = 12, color = Color3.fromHex("C08CFF") },
} :: { Kind }

Room.byId = {} :: { [string]: Kind }
for _, kind in Room.KINDS do
	Room.byId[kind.id] = kind
end

local function kindOfSlot(slot: number): Kind
	local rng = Rng.new(slot * 7919 + 4211)
	-- descartar el primer número: las semillas consecutivas arrancan parecidas
	rng:next()
	return rng:weighted(Room.KINDS, function(kind: Kind): number
		return kind.weight
	end)
end

--- Lo que pasa ahora, o nil.
function Room.at(now: number): Types.RoomEvent?
	local slot = math.floor(now / Room.SLOT)
	local startsAt = slot * Room.SLOT
	if now - startsAt >= Room.ACTIVE then
		return nil
	end
	return { id = kindOfSlot(slot).id, startsAt = startsAt, endsAt = startsAt + Room.ACTIVE }
end

--- Lo próximo que va a pasar (el tablero de la pared).
function Room.forecast(now: number, count: number): { Types.RoomEvent }
	local slot = math.floor(now / Room.SLOT)
	local list: { Types.RoomEvent } = {}
	for i = 1, count do
		local startsAt = (slot + i) * Room.SLOT
		table.insert(list, { id = kindOfSlot(slot + i).id, startsAt = startsAt, endsAt = startsAt + Room.ACTIVE })
	end
	return list
end

--- Hora de salida de la próxima carrera, o de la que está en curso.
function Room.raceAt(now: number): number
	local r = Config.Race
	local slot = math.floor((now - r.offset) / r.every)
	local current = slot * r.every + r.offset
	if now < current + r.duration then
		return current
	end
	return current + r.every
end

return Room
