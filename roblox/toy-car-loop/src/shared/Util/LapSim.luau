--!strict
--[[
	Qué vale una vuelta. El coche sale valiendo lo suyo y cada puerta, en orden, lo
	cambia. Puro: el servidor paga con esto y el editor lo usa para enseñar el efecto
	de cada cambio antes de hacerlo.
]]

local Config = require(script.Parent.Parent.Config)
local Gates = require(script.Parent.Parent.Gates)
local Types = require(script.Parent.Parent.Types)

export type Result = {
	value: number,
	--- lo que vale el coche después de cada puerta
	steps: { number },
	combos: { string },
	combo: number,
}

local LapSim = {}

--- Efecto de una puerta en su nivel («+7», «×2.2»…).
function LapSim.power(kind: string, level: number): number
	local gate = Gates.byId[kind]
	if gate.growth then
		return math.floor(gate.base * gate.growth ^ (level - 1) + 0.5)
	end
	return gate.base + (gate.step or 0) * (level - 1)
end

function LapSim.kinds(gates: { Types.Gate }): { string }
	local kinds: { string } = {}
	for slot, gate in gates do
		kinds[slot] = gate.k
	end
	return kinds
end

--- Combinaciones que hay y lo que multiplican juntas (la mejor cuenta entera; las
--- siguientes, cada vez menos: así no se dispara).
function LapSim.combos(gates: { Types.Gate }): ({ string }, number)
	local kinds = LapSim.kinds(gates)
	local found: { Gates.Combo } = {}
	for _, combo in Gates.combos do
		if combo.test(kinds) then
			table.insert(found, combo)
		end
	end
	table.sort(found, function(a: Gates.Combo, b: Gates.Combo): boolean
		return a.mult > b.mult
	end)
	local total, weight = 1, 1
	local ids: { string } = {}
	for order, combo in found do
		total += (combo.mult - 1) * weight
		weight *= Config.Gates.comboWeight
		ids[order] = combo.id
	end
	return ids, total
end

--- Una vuelta de un coche que vale `base`, con `cars` coches en la pista. `lap` sólo
--- importa para la puerta de fiesta (una de cada cinco).
function LapSim.run(base: number, gates: { Types.Gate }, cars: number, lap: number): Result
	local value = base
	local steps: { number } = {}
	local count = #gates
	-- lo último que se hizo, para el eco
	local added, times = 0, 1
	for slot, gate in gates do
		local power = LapSim.power(gate.k, gate.l)
		local plus, by = 0, 1
		if gate.k == "add" then
			plus = power
		elseif gate.k == "mult" then
			by = power
		elseif gate.k == "echo" then
			plus = added * power
			by = 1 + (times - 1) * power
		elseif gate.k == "chain" then
			by = 1 + power * (slot - 1)
		elseif gate.k == "convoy" then
			by = 1 + power * cars
		elseif gate.k == "pole" then
			by = if slot == 1 then power else Gates.MISPLACED
		elseif gate.k == "photo" then
			by = if slot == count then power else Gates.MISPLACED
		elseif gate.k == "jackpot" then
			by = if lap % Gates.JACKPOT_EVERY == 0 then power else 1
		end
		value = (value + plus) * by
		added, times = plus, by
		steps[slot] = value
	end
	local combos, combo = LapSim.combos(gates)
	return { value = value * combo, steps = steps, combos = combos, combo = combo }
end

--- Valor medio de la vuelta (reparte la puerta de fiesta entre sus cinco vueltas).
function LapSim.average(base: number, gates: { Types.Gate }, cars: number): number
	local plain = LapSim.run(base, gates, cars, 1).value
	local party = LapSim.run(base, gates, cars, Gates.JACKPOT_EVERY).value
	return plain + (party - plain) / Gates.JACKPOT_EVERY
end

--- Velocidad extra que dan las puertas de aire.
function LapSim.speed(gates: { Types.Gate }): number
	local total = 1
	for _, gate in gates do
		if gate.k == "boost" then
			total += LapSim.power("boost", gate.l)
		end
	end
	return total
end

--- El intercambio de dos puertas que más mejora la vuelta (la pista del editor), o
--- nil si ninguno la mejora.
function LapSim.hint(base: number, gates: { Types.Gate }, cars: number): (number?, number?, number)
	local now = LapSim.average(base, gates, cars)
	local bestA: number?, bestB: number?, best = nil, nil, now * 1.001
	local trial = table.clone(gates)
	for a = 1, #gates - 1 do
		for b = a + 1, #gates do
			trial[a], trial[b] = trial[b], trial[a]
			local value = LapSim.average(base, trial, cars)
			if value > best then
				bestA, bestB, best = a, b, value
			end
			trial[a], trial[b] = trial[b], trial[a]
		end
	end
	return bestA, bestB, best / now
end

return LapSim
