--!strict
--[[
	Dónde está cada animal en cada instante. Determinista a partir de su semilla y
	del reloj compartido (GetServerTimeNow): servidor y clientes coinciden sin
	enviar ni una posición por la red. También decide qué animal aparece.
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)
local Species = require(script.Parent.Parent.Species)

local Herding = {}

local W = Config.World
local MARGIN_X = 13
local MARGIN_START = 24
local MARGIN_END = 20

type Path = { x: number, z: number, a: number, b: number, w1: number, w2: number, r: number }
local paths: { [number]: Path } = {}

local function pathOf(seed: number): Path
	local path = paths[seed]
	if not path then
		local rng = Rng.new(seed * 7919 + 13)
		path = {
			x = rng:range(-W.laneWidth / 2 + MARGIN_X, W.laneWidth / 2 - MARGIN_X),
			z = rng:range(MARGIN_START, W.zoneLength - MARGIN_END),
			a = rng:range(0, math.pi * 2),
			b = rng:range(0, math.pi * 2),
			w1 = rng:range(0.18, 0.4),
			w2 = rng:range(0.18, 0.4),
			r = rng:range(3, 7),
		}
		paths[seed] = path
	end
	return path
end

function Herding.zoneStart(zone: number): number
	return W.laneStart + (zone - 1) * W.zoneLength
end

function Herding.zoneAt(z: number): number
	return math.clamp(math.floor((z - W.laneStart) / W.zoneLength) + 1, 1, W.zones)
end

--- Suelta el recorrido de un animal que ya no está (se recalcula solo si hiciera falta).
function Herding.forget(seed: number)
	paths[seed] = nil
end

--- Posición (x, z) en el mundo a la hora `now`.
function Herding.at(seed: number, zone: number, now: number): (number, number)
	local p = pathOf(seed)
	return p.x + p.r * math.sin(now * p.w1 + p.a), Herding.zoneStart(zone) + p.z + p.r * math.sin(now * p.w2 + p.b)
end

--- Rumbo (radianes) para orientar el modelo.
function Herding.heading(seed: number, now: number): number
	local p = pathOf(seed)
	return math.atan2(p.w1 * math.cos(now * p.w1 + p.a), p.w2 * math.cos(now * p.w2 + p.b))
end

function Herding.newSeed(rng: Rng.Rng): number
	return rng:int(1, 60000)
end

export type Odds = {
	--- probabilidad de la mutación del tiempo que hace
	weatherChance: number,
	weatherMutation: number,
	--- la zona no tiene ningún Épico o mejor: que haya siempre algo que perseguir
	needsStar: boolean,
	mutationMult: number,
}

--- Elige especie, tamaño y mutación de un animal nuevo.
function Herding.roll(rng: Rng.Rng, zone: number, odds: Odds): (number, number, number)
	local species = rng:weighted(Species.poolOf(zone), function(candidate: Species.Species): number
		local weight = Species.WEIGHT[candidate.rarity]
		if odds.needsStar and (candidate.rarity == "Epic" or candidate.rarity == "Legendary") then
			weight *= 4
		end
		return weight
	end)
	local size = rng:weighted(Species.SIZES, function(entry: Species.Size): number
		return entry.weight
	end)
	local mutation = 1
	if odds.weatherMutation > 1 and rng:chance(odds.weatherChance * odds.mutationMult) then
		mutation = odds.weatherMutation
	elseif rng:chance(0.02 * odds.mutationMult) then
		mutation = Species.MUTATION_INDEX.Golden
	end
	return Species.indexOf[species.id], table.find(Species.SIZES, size) or 1, mutation
end

return Herding
