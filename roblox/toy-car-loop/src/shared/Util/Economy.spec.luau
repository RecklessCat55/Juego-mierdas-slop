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
			-- el de Nyx no tiene valor propio
			local own: { number } = {}
			for _, car in Cars.list do
				if not Cars.SPECIAL[car.id] then
					table.insert(own, Economy.carValue({ c = car.id, z = 1, m = 1 }))
				end
			end
			grows(1, #own, function(index: number): number
				return own[index]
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
						c = Cars.list[rng:int(1, Cars.indexOf.nyx - 1)].id,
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

	local function nyx(): Types.Car
		return { c = "nyx", z = 1, m = 1 }
	end

	local function randomCar(rng: any): Types.Car
		local car = Cars.list[rng:int(1, #Cars.list)]
		while Cars.SPECIAL[car.id] do
			car = Cars.list[rng:int(1, #Cars.list)]
		end
		return { c = car.id, z = rng:int(1, #Cars.SIZES), m = rng:int(1, #Cars.MUTATIONS) }
	end

	describe("el coche de Nyx", function()
		it("vale siempre 1,5 veces tu mejor coche, con su tamaño y acabado", function()
			local rng = Rng.new(5)
			for _ = 1, 100 do
				local spots = rng:int(1, 8)
				local garage: { Types.Car } = { nyx() }
				for _ = 1, 15 do
					Economy.placeCar(garage, randomCar(rng), spots + 1)
					local best = 0
					for slot = 2, #garage do
						best = math.max(best, Economy.carValue(garage[slot]))
					end
					expect(garage[1].c).to.equal("nyx")
					expect(Economy.carValue(garage[1], garage) / best).to.be.near(Config.Race.carFactor, 1e-9)
				end
			end
		end)

		it("sin otro coche vale 1,5 veces el número 1, y su tamaño no multiplica", function()
			local least = Config.Race.carFactor * Cars.list[1].value
			expect(Economy.carValue(nyx())).to.be.near(least, 1e-9)
			local big: Types.Car = { c = "nyx", z = #Cars.SIZES, m = #Cars.MUTATIONS }
			expect(Economy.carValue(big, { big })).to.be.near(least, 1e-9)
		end)

		it("cuenta en lo que paga la vuelta", function()
			local garage: { Types.Car } = { nyx(), { c = "duck", z = 2, m = 2 } }
			local alone = Economy.lapValue(profile({ garage = { garage[2] }, gates = { { k = "mult", l = 1 } } }))
			local both = Economy.lapValue(profile({ garage = garage, gates = { { k = "mult", l = 1 } } }))
			expect(both / alone).to.be.near(1 + Config.Race.carFactor, 1e-9)
		end)

		it("entra con su propio sitio, una sola vez, y nadie lo desplaza ni se vende", function()
			local garage: { Types.Car } = { { c = "duck", z = 1, m = 1 } }
			local stays, out = Economy.placeCar(garage, nyx(), 1)
			expect(stays).to.equal(true)
			expect(out).to.equal(nil)
			expect(#garage).to.equal(2)
			expect(Economy.spots(profile({ garage = garage }), 0)).to.equal(2)
			expect((Economy.placeCar(garage, nyx(), 2))).to.equal(false)
			local _, gone = Economy.placeCar(garage, { c = "blackhole", z = 4, m = 6 }, 2)
			expect((gone :: Types.Car).c).to.equal("duck")
			expect(garage[1].c).to.equal("nyx")
			expect(Economy.sellValue(nyx())).to.equal(0)
		end)
	end)

	describe("sitios para los coches que conservas", function()
		it("renacer deja los mejores, el de Nyx aparte, y sitio justo para ellos", function()
			local rng = Rng.new(9)
			for _ = 1, 100 do
				local garage: { Types.Car } = {}
				local hasNyx = rng:chance(0.5)
				if hasNyx then
					garage[1] = nyx()
				end
				local cars = rng:int(1, 8)
				for _ = 1, cars do
					Economy.placeCar(garage, randomCar(rng), cars + (if hasNyx then 1 else 0))
				end
				local level = Economy.rebirthGarage(garage)
				local kept = math.min(cars, Config.Rebirth.keep)
				expect(#garage).to.equal(kept + (if hasNyx then 1 else 0))
				expect(Economy.hasNyx(garage)).to.equal(hasNyx)
				expect(Economy.spots(profile({ garage = garage, cars = level }), 0)).to.equal(#garage)
			end
		end)

		it("cada compra de «Coches» deja un sitio libre, venga como venga la partida", function()
			for count = 1, 9 do
				local garage: { Types.Car } = {}
				for slot = 1, count do
					garage[slot] = { c = "duck", z = 1, m = 1 }
				end
				for _, extra in { 0, 2 } do
					for level = 0, Config.Upgrades.cars.max - 1 do
						local data = profile({ garage = garage, cars = level })
						local after = Economy.nextCarsLevel(data, extra)
						expect(after > level).to.equal(true)
						if after < Config.Upgrades.cars.max then
							data.cars = after
							expect(Economy.spots(data, extra) > count).to.equal(true)
						end
						-- y sin coches de más, se compra un nivel y ya está
						if count <= Economy.upgradeValue("cars", level) + extra then
							expect(after).to.equal(level + 1)
						end
					end
				end
			end
		end)

		it("una partida guardada tras renacer sin sitios los recupera; sin renacer, no se regala nada", function()
			local garage: { Types.Car } = { nyx() }
			for slot = 2, 6 do
				garage[slot] = { c = "duck", z = 1, m = 1 }
			end
			expect(Economy.minCarsLevel(profile({ garage = garage, rebirths = 1 }))).to.equal(Config.Rebirth.keep - 1)
			expect(Economy.minCarsLevel(profile({ garage = garage }))).to.equal(0)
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
