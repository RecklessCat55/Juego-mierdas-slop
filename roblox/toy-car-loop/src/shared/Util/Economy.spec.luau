--!strict
return function()
	local Cars = require(script.Parent.Parent.Cars)
	local Config = require(script.Parent.Parent.Config)
	local Economy = require(script.Parent.Economy)
	local Gates = require(script.Parent.Parent.Gates)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local Tracks = require(script.Parent.Parent.Tracks)
	local Types = require(script.Parent.Parent.Types)

	local function profile(changes: { [string]: any }?): Types.Profile
		local base: any = {
			version = 1,
			cash = 0,
			gems = 0,
			engine = 0,
			speed = 0,
			cars = 0,
			garage = { { c = "woody", z = 1, m = 1 } },
			gates = { { k = "add", l = 1 } },
			layout = 1,
			index = {},
			indexRarities = {},
			perks = { cash = 0, turbo = 0, sale = 0, offline = 0 },
			rebirths = 0,
			nyxWins = 0,
			best = 0,
			auto = false,
			step = 0,
			stats = {},
			lastSeen = 0,
		}
		for key, value in (changes or {}) :: { [string]: any } do
			base[key] = value
		end
		return base
	end
	--- Cada término mayor que el anterior y finito.
	local function grows(from: number, to: number, value: (n: number) -> number)
		local last = -1
		for n = from, to do
			local now = value(n)
			expect(now > last and now < math.huge).to.equal(true)
			last = now
		end
	end

	describe("los costes crecen siempre", function()
		it("mejoras, con el nivel y con los renaceres", function()
			for kind in Config.Upgrades :: any do
				for rebirths = 0, 8 do
					grows(0, Economy.upgradeMax(kind) - 1, function(level: number): number
						return Economy.upgradeCost(kind, level, rebirths)
					end)
				end
				grows(0, 20, function(rebirths: number): number
					return Economy.upgradeCost(kind, 1, rebirths)
				end)
				grows(0, Economy.upgradeMax(kind), function(level: number): number
					return Economy.upgradeValue(kind, level)
				end)
			end
		end)

		it("puertas: poner y subir", function()
			for _, gate in Gates.list do
				grows(1, Config.Gates.maxSlots - 1, function(owned: number): number
					return Economy.gateCost(gate.id, owned, 0)
				end)
				grows(1, Config.Gates.maxLevel - 1, function(level: number): number
					return Economy.gateUpCost({ k = gate.id, l = level }, 0)
				end)
				grows(0, 20, function(rebirths: number): number
					return Economy.gateCost(gate.id, 1, rebirths)
				end)
			end
		end)

		it("coches: mejores, más grandes y más raros cuestan y valen más", function()
			for size = 1, #Cars.SIZES do
				for mutation = 1, #Cars.MUTATIONS do
					grows(1, #Cars.list, function(tier: number): number
						return Economy.carPrice(tier, size, mutation)
					end)
				end
			end
			for tier = 1, #Cars.list do
				grows(1, #Cars.SIZES, function(size: number): number
					return Economy.carPrice(tier, size, 1)
				end)
				grows(1, #Cars.MUTATIONS, function(mutation: number): number
					return Economy.carPrice(tier, 1, mutation)
				end)
			end
			grows(1, #Cars.list, function(tier: number): number
				return Economy.carValue({ c = Cars.list[tier].id, z = 1, m = 1 })
			end)
		end)

		it("renaceres y ventajas", function()
			grows(0, 30, Economy.rebirthCost)
			for kind, def in Config.Perks :: any do
				grows(0, def.max, function(level: number): number
					return Economy.perkCost(kind, level)
				end)
			end
		end)
	end)

	describe("nada da dinero de la nada", function()
		it("ni con todas las rebajas se vende un coche por lo que costó", function()
			for tier, car in Cars.list do
				for size = 1, #Cars.SIZES do
					local price = Economy.salePrice(Economy.carPrice(tier, size, 1), Config.Perks.sale.max)
					expect(Economy.sellValue({ c = car.id, z = size, m = 1 }) < price).to.equal(true)
				end
			end
		end)

		it("cambiar una puerta por otra no devuelve más de lo que cuesta", function()
			for owned = 1, Config.Gates.maxSlots - 1 do
				for _, bought in Gates.list do
					for _, sold in Gates.list do
						local gates: { Types.Gate } = {}
						for slot = 1, owned do
							gates[slot] = { k = "add", l = 1 }
						end
						table.insert(gates, { k = sold.id, l = 1 })
						local back = Economy.gateRefund(gates, #gates, 0)
						expect(back <= Economy.gateCost(bought.id, owned, 0)).to.equal(true)
					end
				end
			end
		end)

		it("quitar una puerta nunca devuelve más de lo gastado en sus niveles", function()
			local gates: { Types.Gate } = { { k = "add", l = 1 }, { k = "mult", l = 12 } }
			local spent = Economy.gateCost("mult", 1, 0)
			for level = 1, 11 do
				spent += Economy.gateUpCost({ k = "mult", l = level }, 0)
			end
			expect(Economy.gateRefund(gates, 2, 0) <= spent).to.equal(true)
		end)
	end)

	describe("la pista", function()
		it("se queda siempre con los mejores coches, de mejor a peor", function()
			local rng = Rng.new(11)
			for _ = 1, 200 do
				local spots = rng:int(1, 10)
				local garage: { Types.Car } = {}
				local all: { number } = {}
				for _ = 1, 25 do
					local car: Types.Car = {
						c = Cars.list[rng:int(1, #Cars.list)].id,
						z = rng:int(1, #Cars.SIZES),
						m = rng:int(1, #Cars.MUTATIONS),
					}
					table.insert(all, Economy.carValue(car))
					local stays, out = Economy.placeCar(garage, car, spots)
					expect(stays or out == nil).to.equal(true)
				end
				table.sort(all, function(a: number, b: number): boolean
					return a > b
				end)
				expect(#garage).to.equal(math.min(spots, #all))
				for slot, car in garage do
					expect(Economy.carValue(car)).to.equal(all[slot])
				end
			end
		end)

		it("con cualquier circuito se gana lo mismo por segundo sin piruetas", function()
			local first = Economy.baseIncome(profile())
			for layout = 2, #Tracks do
				expect(Economy.baseIncome(profile({ layout = layout })) / first).to.be.near(1, 1e-6)
			end
		end)

		it("cada mejora sube los ingresos", function()
			local before = Economy.baseIncome(profile())
			for _, change in
				{
					{ engine = 1 },
					{ speed = 1 },
					{ rebirths = 1 },
					{ gates = { { k = "add", l = 2 } } },
					{ garage = { { c = "brick", z = 1, m = 1 } } },
					{ index = { woody = { ["1_1"] = true } } },
				} :: { { [string]: any } }
			do
				expect(Economy.baseIncome(profile(change)) > before).to.equal(true)
			end
		end)

		it("la primera mejora se paga con dos vueltas", function()
			local lap = Economy.lapValue(profile())
			expect(Economy.upgradeCost("engine", 0, 0) <= lap * 2).to.equal(true)
		end)

		it("sitios de puerta y circuitos crecen con los renaceres hasta su tope", function()
			expect(Economy.gateSlots(profile())).to.equal(Config.Gates.slots)
			expect(Economy.gateSlots(profile({ rebirths = 60 }))).to.equal(Config.Gates.maxSlots)
			expect(Economy.layouts(0)).to.equal(1)
			expect(Economy.layouts(60)).to.equal(#Tracks)
		end)
	end)

	describe("premios", function()
		it("sin estar se gana más cuanto más tiempo, hasta un tope", function()
			local p = profile()
			local hours = Config.Offline.hours
			expect(Economy.offline(p, -5)).to.equal(0)
			expect(Economy.offline(p, 600) < Economy.offline(p, 1200)).to.equal(true)
			expect(Economy.offline(p, hours * 3600)).to.equal(Economy.offline(p, hours * 36000))
		end)

		it("la racha de perfectos premia más hasta su tope", function()
			local max = Config.Turbo.streakMax + 1
			grows(1, max, function(streak: number): number
				return Economy.perfectBonus(streak, 0)
			end)
			expect(Economy.perfectBonus(max + 5, 0)).to.equal(Economy.perfectBonus(max, 0))
		end)
	end)
end
