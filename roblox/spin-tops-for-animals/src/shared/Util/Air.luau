--!strict
--[[
	Dónde está un animal volador (docs/VOLADORES.md). Pura, como Herding: sale de su
	semilla y de la hora del servidor, así que no viaja ni una posición por la red.

	Da vueltas cerca de la rampa de su zona. La rampa cambia cada turno (Pickups.turn):
	entonces se desliza hasta la nueva en `Config.Air.glide` s.
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)

local Herding = require(script.Parent.Herding)
local Pickups = require(script.Parent.Pickups)

local Air = {}

local cfg = Config.Air

--- Alrededor de dónde da vueltas en un turno: por delante de la rampa.
function Air.center(zone: number, turn: number): (number, number)
	local ramp = Pickups.ramp(zone, turn)
	return ramp.x, math.min(ramp.z + cfg.ahead, Herding.zoneStart(zone) + cfg.far)
end

--- Posición (x, z) en el mundo a la hora `now`; la altura es Config.Air.height.
function Air.at(seed: number, zone: number, now: number): (number, number)
	local turn = Pickups.turnAt(now)
	local x, z = Air.center(zone, turn)
	local k = (now - turn * Config.Pickups.turn) / cfg.glide
	if k < 1 then
		local bx, bz = Air.center(zone, turn - 1)
		k = k * k * (3 - 2 * k)
		x, z = bx + (x - bx) * k, bz + (z - bz) * k
	end
	local angle = now * cfg.turn + seed
	return x + cfg.orbit * math.sin(angle), z + cfg.orbit * 0.6 * math.cos(angle)
end

--- Rumbo (radianes) para orientar el modelo: hacia donde va.
function Air.heading(seed: number, zone: number, now: number): number
	local x0, z0 = Air.at(seed, zone, now)
	local x1, z1 = Air.at(seed, zone, now + 0.05)
	return math.atan2(x1 - x0, z1 - z0)
end

return Air
