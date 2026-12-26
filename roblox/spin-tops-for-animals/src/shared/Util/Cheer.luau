--!strict
--[[
	Cuántos puntos de Fiebre vale cada suceso de una tirada. Lo usan igual el cliente
	(para verlo al momento) y el servidor (el que cuenta).
]]

local RunState = require(script.Parent.RunState)
local Species = require(script.Parent.Parent.Species)
local Types = require(script.Parent.Parent.Types)

local KIND = RunState.KIND

local Cheer = {}

Cheer.HIT = 0.6
Cheer.KNOCK = 1.8
Cheer.MANY = 6
Cheer.RARE = 5
Cheer.BREAK = 20
Cheer.TACKLE = 2.5
--- quien empieza suma así hasta su primera Fiebre, y cada vez más: el doble a los
--- `ROOKIE_DOUBLES` segundos de juego. El medidor, mientras, no se enfría.
Cheer.ROOKIE = 2.5
Cheer.ROOKIE_DOUBLES = 25

function Cheer.rookie(played: number): number
	return Cheer.ROOKIE * (1 + played / Cheer.ROOKIE_DOUBLES)
end

export type Volley = { n: number, at: number }

local HITS = {
	[KIND.Hit] = true,
	[KIND.Crit] = true,
	[KIND.Zap] = true,
	[KIND.Carom] = true,
	[KIND.Smash] = true,
	[KIND.Tackle] = true,
	[KIND.Wall] = true,
}

--- ¿Merece columna de luz? Épico o mejor, dorado, arcoíris o sombra. Las mutaciones
--- que reparte el clima salen a montones: con columna para todas, ninguna destaca.
function Cheer.rare(animal: Types.Animal): boolean
	return Cheer.special(Species.list[animal.species].rarity, animal.mutation)
end

--- La misma regla con la rareza y la mutación sueltas (la usa también Util/Pen).
function Cheer.special(rarity: string, mutation: number): boolean
	return mutation == 2 or mutation >= 6 or (rarity ~= "Common" and rarity ~= "Rare")
end

function Cheer.volley(): Volley
	return { n = 0, at = -math.huge }
end

function Cheer.points(event: Types.RunEvent, animal: Types.Animal?, volley: Volley): number
	local kind = event.kind
	if HITS[kind] then
		return Cheer.HIT + (if kind == KIND.Tackle then Cheer.TACKLE else 0)
	elseif kind == KIND.Break then
		return Cheer.BREAK
	elseif kind == KIND.Knock then
		volley.n = if math.abs(event.t - volley.at) < 0.15 then volley.n + 1 else 1
		volley.at = event.t
		return Cheer.KNOCK
			+ (if volley.n == 3 then Cheer.MANY else 0)
			+ (if animal and Cheer.rare(animal) then Cheer.RARE else 0)
	end
	return 0
end

return Cheer
