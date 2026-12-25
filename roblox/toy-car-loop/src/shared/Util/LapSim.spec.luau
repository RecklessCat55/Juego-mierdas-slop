--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Gates = require(script.Parent.Parent.Gates)
	local LapSim = require(script.Parent.LapSim)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local Types = require(script.Parent.Parent.Types)

	--- Una pista al azar de hasta doce puertas de los tipos dados.
	local function track(rng: Rng.Rng, kinds: { string }?): { Types.Gate }
		local gates: { Types.Gate } = {}
		for slot = 1, rng:int(1, Config.Gates.maxSlots) do
			local kind = if kinds then kinds[rng:int(1, #kinds)] else Gates.list[rng:int(1, #Gates.list)].id
			gates[slot] = { k = kind, l = rng:int(1, Config.Gates.maxLevel) }
		end
		return gates
	end

	describe("el orden importa", function()
		it("con dos puertas, sumar antes de multiplicar siempre gana", function()
			local rng = Rng.new(1)
			for _ = 1, 500 do
				local add: Types.Gate = { k = "add", l = rng:int(1, 40) }
				local mult: Types.Gate = { k = "mult", l = rng:int(1, 40) }
				local base = rng:range(1, 1e6)
				local good = LapSim.run(base, { add, mult }, 1, 1).value
				local bad = LapSim.run(base, { mult, add }, 1, 1).value
				expect(good > bad).to.equal(true)
			end
		end)

		it("sin contar combinaciones, todas las + delante es lo mejor", function()
			local rng = Rng.new(2)
			for _ = 1, 300 do
				local gates = track(rng, { "add", "mult" })
				local sorted = table.clone(gates)
				local at = 1
				for _, kind in { "add", "mult" } do
					for _, gate in gates do
						if gate.k == kind then
							sorted[at] = gate
							at += 1
						end
					end
				end
				local before = LapSim.run(7, gates, 3, 1)
				local after = LapSim.run(7, sorted, 3, 1)
				expect(after.value / after.combo >= before.value / before.combo * (1 - 1e-9)).to.equal(true)
			end
		end)

		it("ninguna puerta quita: la vuelta nunca vale menos que el coche", function()
			local rng = Rng.new(3)
			for _ = 1, 500 do
				local gates = track(rng)
				local base = rng:range(1, 1000)
				local result = LapSim.run(base, gates, rng:int(1, 10), rng:int(1, 10))
				expect(#result.steps).to.equal(#gates)
				expect(result.value >= base).to.equal(true)
				expect(result.value == result.value and result.value < math.huge).to.equal(true)
				local last = base
				for _, value in result.steps do
					expect(value >= last * (1 - 1e-9)).to.equal(true)
					last = value
				end
			end
		end)
	end)

	describe("la pista del editor", function()
		it("nunca empeora y no toca la pista que mira", function()
			local rng = Rng.new(4)
			for _ = 1, 200 do
				local gates = track(rng)
				local copy = table.clone(gates)
				local base, cars = rng:range(1, 500), rng:int(1, 10)
				local before = LapSim.average(base, gates, cars)
				local a, b, ratio = LapSim.hint(base, gates, cars)
				for slot, gate in gates do
					expect(gate).to.equal(copy[slot])
				end
				if a and b then
					copy[a], copy[b] = copy[b], copy[a]
					local after = LapSim.average(base, copy, cars)
					expect(after > before).to.equal(true)
					expect(after / before).to.be.near(ratio, 1e-6)
				else
					expect(ratio).to.be.near(1, 0.0011)
				end
			end
		end)

		it("arregla la lección del tutorial", function()
			local a, b = LapSim.hint(4, { { k = "mult", l = 1 }, { k = "add", l = 1 } }, 1)
			expect(a).to.equal(1)
			expect(b).to.equal(2)
		end)
	end)

	describe("puertas y combinaciones", function()
		it("todas mejoran al subir de nivel", function()
			for _, gate in Gates.list do
				local last = 0
				for level = 1, Config.Gates.maxLevel do
					local power = LapSim.power(gate.id, level)
					expect(power > last).to.equal(true)
					last = power
				end
			end
		end)

		it("un trío no cuenta además como pareja", function()
			local add: Types.Gate = { k = "add", l = 1 }
			local pair = LapSim.combos({ add, add })
			local trio = LapSim.combos({ add, add, add })
			expect(pair[1]).to.equal("pair")
			expect(trio[1]).to.equal("trio")
			expect(#trio).to.equal(1)
		end)

		it("la mejor combinación cuenta entera y las demás menos", function()
			local rng = Rng.new(5)
			for _ = 1, 500 do
				local ids, total = LapSim.combos(track(rng))
				local expected, weight = 1, 1
				for _, id in ids do
					expected += (Gates.comboById[id].mult - 1) * weight
					weight *= Config.Gates.comboWeight
				end
				expect(total).to.be.near(expected, 1e-9)
				for index = 2, #ids do
					expect(Gates.comboById[ids[index - 1]].mult >= Gates.comboById[ids[index]].mult).to.equal(true)
				end
			end
		end)

		it("la fiesta paga una de cada cinco vueltas y la media lo reparte", function()
			local gates: { Types.Gate } = { { k = "jackpot", l = 1 } }
			local total = 0
			for lap = 1, Gates.JACKPOT_EVERY do
				total += LapSim.run(10, gates, 1, lap).value
			end
			expect(LapSim.average(10, gates, 1)).to.be.near(total / Gates.JACKPOT_EVERY, 1e-9)
		end)

		it("sólo el viento cambia la velocidad", function()
			local rng = Rng.new(6)
			for _ = 1, 200 do
				local gates = track(rng)
				local expected = 1
				for _, gate in gates do
					if gate.k == "boost" then
						expected += LapSim.power("boost", gate.l)
					end
				end
				expect(LapSim.speed(gates)).to.be.near(expected, 1e-9)
			end
		end)
	end)
end
