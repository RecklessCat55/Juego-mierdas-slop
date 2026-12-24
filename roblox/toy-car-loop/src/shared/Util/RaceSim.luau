--!strict
--[[
	La carrera contra Nyx. Tres carriles con recuadros de impulso y manchas de aceite
	que salen de una semilla: todos ven lo mismo sin enviarlo por la red. Todos corren
	igual de rápido; gana quien elige carril y maneja el turbo.
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)

export type Item = { s: number, lane: number, boost: boolean }

local RaceSim = {}

local R = Config.Race

--- Objetos de una vuelta, ordenados por distancia. Nunca se cierran los tres carriles.
function RaceSim.items(seed: number, length: number): { Item }
	local rng = Rng.new(seed)
	rng:next()
	local list: { Item } = {}
	local rows = math.floor((length - 90) / R.itemGap)
	for row = 1, rows do
		local s = 70 + row * R.itemGap
		local good = rng:int(-1, 1)
		if rng:chance(0.78) then
			table.insert(list, { s = s, lane = good, boost = true })
		end
		-- el aceite, en uno de los otros dos (a veces en ninguno)
		if rng:chance(0.7) then
			local bad = (good + 1 + rng:int(1, 2)) % 3 - 1
			table.insert(list, { s = s, lane = bad, boost = false })
		end
	end
	return list
end

--- Lo primero que pisa quien va por `lane` entre dos distancias recorridas.
function RaceSim.hit(items: { Item }, length: number, from: number, to: number, lane: number): Item?
	local best: Item?, nearest = nil, math.huge
	for _, item in items do
		if item.lane == lane then
			-- primera vez que pasa por el objeto después de `from`
			local at = item.s + math.ceil((from - item.s) / length) * length
			if at > from and at <= to and at < nearest then
				best, nearest = item, at
			end
		end
	end
	return best
end

--- Velocidad de un corredor: turbo por lo que haya pisado.
function RaceSim.rate(turbo: number, effect: number): number
	return R.speed * turbo * effect
end

--- Nyx corre a lo suyo, pero mira de reojo al primero: siempre se la puede ganar y
--- nunca se la pierde de vista.
function RaceSim.nyxRate(nyx: number, first: number): number
	return math.clamp(R.nyxSpeed + (first - nyx) * R.nyxPull, R.nyxMin, R.nyxMax)
end

return RaceSim
