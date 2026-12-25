--!strict
--[[
	Las cosas del campo (docs/PARTIDA.md §5). Pura y sin red: con (zona, turno,
	índice) servidor y cliente calculan lo mismo. Cada jugador tiene las suyas; el
	servidor apunta las cogidas (suceso Pickup).

		local turn = Pickups.turnAt(workspace:GetServerTimeNow())
		for _, pickup in Pickups.at(zone, turn) do … end   -- 3, cambian cada 25 s
		for _, bumper in Pickups.bumpers(zone) do … end    -- 2 champiñones, fijos
		Pickups.extra(zone, turn)                          -- monedas de más (mods.coins)
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Rng = require(Shared.Kit.Rng)
local Types = require(Shared.Types)

local Herding = require(script.Parent.Herding)

local Pickups = {}

export type Pickup = Types.Pickup
export type Bumper = Types.Bumper

--- El número de clase (suceso Pickup) es la posición en esta lista.
Pickups.CLASSES = { "battery", "giant", "bomb", "coins", "clones" }
Pickups.CLASS = { battery = 1, giant = 2, bomb = 3, coins = 4, clones = 5 }
local WEIGHTS = { 30, 20, 20, 18, 12 }

local BUMPERS_PER_ZONE = 2
--- turnos que caben en la clave antes de repetirse (más de 9 años)
local TURNS = 2 ^ 24

local bumpers: { { Bumper } } = {}
local cache: { [number]: { Pickup } } = {}
local cached = 0

function Pickups.turnAt(now: number): number
	return math.floor(now / Config.Pickups.turn)
end

--- Los champiñones de una zona: en el pasillo central, siempre en el mismo sitio.
function Pickups.bumpers(zone: number): { Bumper }
	local found: { Bumper }? = bumpers[zone]
	if found then
		return found
	end
	local rng = Rng.new(zone * 613 + 7)
	local first = if zone % 2 == 0 then 1 else -1
	local list: { Bumper } = {}
	for index = 1, BUMPERS_PER_ZONE do
		local side = if index == 1 then first else -first
		table.insert(list, {
			id = (zone - 1) * BUMPERS_PER_ZONE + index,
			zone = zone,
			x = side * rng:range(7, 13),
			z = Herding.zoneStart(zone) + (if index == 1 then 47 else 85) + rng:range(-4, 4),
		})
	end
	bumpers[zone] = list
	return list
end

function Pickups.bumper(id: number): Bumper?
	local zone = (id - 1) // BUMPERS_PER_ZONE + 1
	if zone < 1 or zone > Config.World.zones then
		return nil
	end
	return Pickups.bumpers(zone)[(id - 1) % BUMPERS_PER_ZONE + 1]
end

function Pickups.key(zone: number, turn: number, index: number): number
	return (turn % TURNS) * 64 + (zone - 1) * 4 + index - 1
end

--- De una clave: (zona, índice).
function Pickups.parse(key: number): (number, number)
	local rest = key % 64
	return rest // 4 + 1, rest % 4 + 1
end

local function clear(zone: number, x: number, z: number): boolean
	for _, bumper in Pickups.bumpers(zone) do
		if (bumper.x - x) ^ 2 + (bumper.z - z) ^ 2 < 100 then
			return false
		end
	end
	return true
end

local function place(rng: Rng.Rng, zone: number, lane: number): (number, number)
	local half = Config.World.laneWidth / 2 - 16
	local x, z = 0, 0
	for _ = 1, 8 do
		x = rng:range(-half, half)
		z = Herding.zoneStart(zone) + 20 + (lane - 1) * 32 + rng:range(0, 26)
		if clear(zone, x, z) then
			break
		end
	end
	return x, z
end

local function build(zone: number, turn: number): { Pickup }
	local rng = Rng.new((turn % 1000003) * 131 + zone * 17)
	local list: { Pickup } = {}
	for index = 1, Config.Pickups.perZone + 1 do
		local x, z = place(rng, zone, math.min(index, Config.Pickups.perZone))
		local class = Pickups.CLASS.coins
		if index <= Config.Pickups.perZone then
			local pick = rng:range(0, 100)
			class = 1
			while class < #WEIGHTS and pick > WEIGHTS[class] do
				pick -= WEIGHTS[class]
				class += 1
			end
		end
		table.insert(list, {
			key = Pickups.key(zone, turn, index),
			zone = zone,
			index = index,
			class = class,
			x = x,
			z = z,
		})
	end
	return list
end

local function all(zone: number, turn: number): { Pickup }
	local id = turn * 16 + zone
	local list = cache[id]
	if not list then
		if cached > 200 then
			table.clear(cache)
			cached = 0
		end
		list = build(zone, turn)
		cache[id] = list
		cached += 1
	end
	return list
end

--- Las 3 recargas de una zona en un turno.
function Pickups.at(zone: number, turn: number): { Pickup }
	local list = all(zone, turn)
	return { list[1], list[2], list[3] }
end

--- La recarga de monedas de más que sólo ve quien lleva la carta Dorada.
function Pickups.extra(zone: number, turn: number): Pickup
	return all(zone, turn)[Config.Pickups.perZone + 1]
end

export type Spot = { key: number, x: number, z: number }

local ground: { [number]: { Spot } } = {}

--- Charcos de barro (1…n) y, el último, la rampa de una zona en un turno.
local function spots(zone: number, turn: number): { Spot }
	local id = turn * 16 + zone
	local list: { Spot }? = ground[id]
	if list then
		return list
	end
	local rng = Rng.new((turn % 1000003) * 577 + zone * 31)
	local made: { Spot } = {}
	for index = 1, Config.Pickups.mud + 1 do
		local x, z = place(rng, zone, (index - 1) % 3 + 1)
		table.insert(made, { key = -(id * 8 + index), x = x, z = z })
	end
	ground[id] = made
	return made
end

function Pickups.mud(zone: number, turn: number): { Spot }
	local list = spots(zone, turn)
	return table.move(list, 1, Config.Pickups.mud, 1, {})
end

function Pickups.ramp(zone: number, turn: number): Spot
	return spots(zone, turn)[Config.Pickups.mud + 1]
end

return Pickups
