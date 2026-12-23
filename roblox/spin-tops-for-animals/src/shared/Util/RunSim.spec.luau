--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Economy = require(script.Parent.Economy)
	local Herding = require(script.Parent.Herding)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local RunSim = require(script.Parent.RunSim)
	local Species = require(script.Parent.Parent.Species)
	local Timeline = require(script.Parent.Timeline)
	local Tops = require(script.Parent.Parent.Tops)
	local Types = require(script.Parent.Parent.Types)

	local NOW = 1.79e9

	local function herd(zone: number, seed: number, mutation: number): { [number]: Types.Animal }
		local rng = Rng.new(seed)
		local animals: { [number]: Types.Animal } = {}
		for id = 1, 14 do
			local species, size =
				Herding.roll(rng, zone, { weatherChance = 0, weatherMutation = 1, needsStar = false, mutationMult = 0 })
			local hp = Economy.animalHp(species, size, mutation, zone)
			animals[id] = {
				id = id,
				zone = zone,
				species = species,
				size = size,
				mutation = mutation,
				seed = Herding.newSeed(rng),
				hp = hp,
				maxHp = hp,
			}
		end
		return animals
	end

	local function stats(top: string, power: number): Types.RunStats
		local profile: any = {
			power = power,
			spin = 20,
			magnet = 8,
			pen = 0,
			top = top,
			rebirths = 0,
			pets = {},
			index = {},
			perks = { cash = 0, power = 0, bounty = 0, offline = 0 },
		}
		return Economy.stats(profile, 1)
	end

	local function input(zone: number, top: string, power: number, seed: number, mutation: number): RunSim.Input
		return {
			stats = stats(top, power),
			launch = 1.25,
			animals = herd(zone, seed, mutation),
			now = NOW,
			startZone = zone,
			startX = 5,
			unlocked = zone,
			wallHp = Economy.wallHp(zone),
			wallHpOf = Economy.wallHp,
			focus = RunSim.FOCUS_AUTO,
			rng = Rng.new(seed + 1),
		}
	end

	local function print(result: RunSim.Result): string
		return buffer.tostring(Timeline.encode(result.events))
	end

	it("misma entrada, misma tirada (huella idéntica); otra semilla, otra tirada", function()
		local a = RunSim.run(input(2, "saw", 20, 7, 1))
		local b = RunSim.run(input(2, "saw", 20, 7, 1))
		local c = RunSim.run(input(2, "saw", 20, 8, 1))
		expect(print(a)).to.equal(print(b))
		expect(a.duration).to.equal(b.duration)
		expect(print(a) ~= print(c)).to.equal(true)
	end)

	it("matriz: toda peonza en toda zona y con toda mutación termina y cuadra", function()
		for _, top in Tops.list do
			for zone = 1, Config.World.zones do
				local mutation = (zone + #top.id) % #Species.MUTATIONS + 1
				local given = input(zone, top.id, zone * 14, zone * 31, mutation)
				local result = RunSim.run(given)
				expect(#result.events > 0 and #result.events <= Config.Run.maxEvents + 4).to.equal(true)
				expect(result.duration > 0 and result.duration < 60).to.equal(true)
				expect(result.events[#result.events].kind).to.equal(RunSim.KIND.End)
				-- los sucesos van en orden
				local last = 0
				for _, event in result.events do
					expect(event.t >= last).to.equal(true)
					last = event.t
				end
				-- nadie recibe más daño que la vida que tenía, y cada KO es de alguien vencido
				for id, damage in result.damage do
					expect(damage <= given.animals[id].hp + 1e-6).to.equal(true)
				end
				for _, knock in result.knocked do
					expect(result.damage[knock.id]).to.be.near(given.animals[knock.id].hp, 1e-6)
				end
				expect(result.unlocked >= zone and result.unlocked <= Config.World.zones).to.equal(true)
			end
		end
	end)

	it("con fuerza de sobra rompe el muro y sigue en la zona siguiente", function()
		local result = RunSim.run(input(1, "wood", 90, 3, 1))
		expect(#result.broken >= 1).to.equal(true)
		expect(result.unlocked >= 2).to.equal(true)
	end)

	it("apuntar al muro gasta el giro en el muro", function()
		local free = RunSim.run(input(3, "wood", 25, 3, 1))
		local given = input(3, "wood", 25, 3, 1)
		given.focus = RunSim.FOCUS_WALL
		expect(RunSim.run(given).wallDamage >= free.wallDamage).to.equal(true)
	end)

	it("la fuerza del lanzamiento: 0,80–0,94 es perfecto y nada pasa de ×1,25", function()
		for step = 0, 100 do
			local power = step / 100
			local mult, perfect = RunSim.launchMult(power)
			expect(perfect).to.equal(power >= Config.Run.perfectMin and power <= Config.Run.perfectMax)
			expect(mult >= 0.6 and mult <= Config.Run.perfectMult).to.equal(true)
		end
	end)
end
