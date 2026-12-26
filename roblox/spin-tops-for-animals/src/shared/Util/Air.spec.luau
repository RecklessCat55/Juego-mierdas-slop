--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Air = require(script.Parent.Air)
	local Economy = require(script.Parent.Economy)
	local Herding = require(script.Parent.Herding)
	local Layout = require(script.Parent.Layout)
	local Pickups = require(script.Parent.Pickups)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local RunSim = require(script.Parent.RunSim)
	local Species = require(script.Parent.Parent.Species)
	local Timeline = require(script.Parent.Timeline)
	local Types = require(script.Parent.Parent.Types)

	local NOW = 1.79e9
	local KIND = RunSim.KIND

	local function animal(id: number, zone: number, species: string, seed: number): Types.Animal
		local index = Species.indexOf[species]
		local hp = Economy.animalHp(index, 1, 1, zone)
		return { id = id, zone = zone, species = index, size = 1, mutation = 1, seed = seed, hp = hp, maxHp = hp }
	end

	--- Un mundo con un volador en la zona 1 y, si se pide, animales de tierra.
	local function world(seed: number, ground: number): (RunSim.World, Types.Animal)
		local flyer = animal(999, 1, Species.flyers[1].id, seed)
		local list: { Types.Animal } = {}
		for index = 1, ground do
			table.insert(list, animal(index, 1, "bunny", index * 64 + index - 1))
		end
		local function get(id: number): Types.Animal?
			if id == flyer.id then
				return if flyer.hp > 0 then flyer else nil
			end
			for _, other in list do
				if other.id == id then
					return other
				end
			end
			return nil
		end
		return {
			inZone = function(zone: number): { Types.Animal }
				return if zone == 1 then table.clone(list) else {}
			end,
			flyer = function(zone: number): Types.Animal?
				return if zone == 1 and flyer.hp > 0 then flyer else nil
			end,
			get = get,
			hurt = function(id: number, amount: number): number
				local found = get(id)
				if not found then
					return 0
				end
				found.hp = math.max(0, found.hp - amount)
				if found.hp == 0 then
					local at = table.find(list, found)
					if at then
						table.remove(list, at)
					end
				end
				return found.hp
			end,
			take = function(_key: number): boolean
				return true
			end,
		},
			flyer
	end

	local function input(seed: number, of: RunSim.World, first: boolean?): RunSim.Input
		Herding.reset()
		local profile: any = {
			power = 400,
			spin = 40,
			magnet = 5,
			pen = 0,
			top = "wood",
			rebirths = 0,
			pets = {},
			index = {},
			perks = { cash = 0, power = 0, bounty = 0, offline = 0 },
		}
		local stats = Economy.stats(profile, 1)
		stats.firstFlyer = first
		return {
			stats = stats,
			launch = 1,
			world = of,
			now = NOW + seed * 13.7,
			startZone = 1,
			startX = 0,
			unlocked = 1,
			wallHp = math.huge,
			wallHpOf = Economy.wallHp,
			focus = 0,
			rng = Rng.new(seed),
		}
	end

	--- La pone justo antes de la rampa, mirando al frente, y la deja saltar.
	local function jump(seed: number, of: RunSim.World, first: boolean?): RunSim.State
		local state = RunSim.begin(input(seed, of, first))
		RunSim.step(state, Config.Run.launchTime)
		local ramp = Pickups.ramp(1, Pickups.turnAt(state.input.now + state.t))
		state.x, state.z = ramp.x, ramp.z - 3
		RunSim.steer(state, state.tick, 0)
		while not state.done and not (state.flight and state.flight.ramp) and state.tick < 40 do
			RunSim.step(state, state.tick * RunSim.STEP + 0.01)
		end
		return state
	end

	--- Salta y, si `dash`, embiste a lo que marque `aim` cuando el volador está a tiro.
	local function attempt(seed: number, of: RunSim.World, dash: boolean, first: boolean?): RunSim.State
		local state = jump(seed, of, first)
		local asked = false
		while not state.done and state.flight do
			local flyer = (of.flyer :: any)(1)
			if dash and not asked and flyer then
				local x, z = RunSim.aim(state)
				if z > state.z and math.sqrt((x - state.x) ^ 2 + (z - state.z) ^ 2) < Config.Air.reach - 4 then
					asked = RunSim.dash(state, x, z)
				end
			end
			RunSim.step(state, state.tick * RunSim.STEP + 0.01)
		end
		return state
	end

	local function count(state: RunSim.State, kind: number): number
		local total = 0
		for _, event in state.events do
			total += if event.kind == kind then 1 else 0
		end
		return total
	end

	it("van al final de la lista: los guardados de antes siguen igual", function()
		-- las 54 de siempre no cambian de sitio (la red manda su número)
		expect(Species.list[1].id).to.equal("chick")
		expect(Species.list[54].id).to.equal("galaxy_cat")
		for index, species in Species.list do
			expect(species.air == true).to.equal(index > 54)
		end
	end)

	it("la posición sale de la semilla y la hora, dentro del campo y delante del muro", function()
		for zone = 1, Config.World.zones do
			for step = 0, 400 do
				local now = NOW + step * 0.73
				local x, z = Air.at(77, zone, now)
				local again, deep = Air.at(77, zone, now)
				expect(x).to.equal(again)
				expect(z).to.equal(deep)
				expect(math.abs(x) < Config.World.laneWidth / 2).to.equal(true)
				expect(z > Herding.zoneStart(zone) and z < Layout.wallZ(zone) - 4).to.equal(true)
				-- sin saltos al cambiar la rampa de sitio
				local nx, nz = Air.at(77, zone, now + 0.05)
				expect(math.sqrt((nx - x) ^ 2 + (nz - z) ^ 2) < 5).to.equal(true)
			end
		end
	end)

	it("aguanta 3 toques, sea cual sea la zona, el tamaño o la mutación", function()
		for _, species in Species.flyers do
			expect(species.air).to.equal(true)
			for mutation = 1, #Species.MUTATIONS do
				local hp = Economy.animalHp(Species.indexOf[species.id], 4, mutation, species.zone)
				expect(hp).to.equal(Config.Air.touches)
			end
		end
		expect(#Species.flyers).to.equal(Config.World.zones)
	end)

	it("por el suelo no se le hace daño de ninguna forma", function()
		local jumps = 0
		for seed = 1, 150 do
			local of, flyer = world(seed, 10)
			local given = input(seed, of)
			given.stats.splash, given.stats.chain = 1, 1
			given.mods = { fuse = 3, sparkEvery = 2, carom = 2, radius = 1.5, wall = 1 }
			local rng = Rng.new(seed * 3)
			local result = RunSim.run(given, function(state: RunSim.State)
				if rng:chance(0.1) then
					RunSim.steer(state, state.tick, rng:range(-1, 1))
				end
				local jumping = state.flight ~= nil and state.flight.ramp
				if not jumping and rng:chance(0.03) then
					-- también con embestidas por el suelo, justo hacia él
					RunSim.dash(state, Air.at(flyer.seed, 1, state.input.now + state.t))
				end
			end)
			for _, event in result.events do
				expect(event.id == flyer.id).to.equal(false)
				jumps += if event.kind == KIND.Jump then 1 else 0
			end
			expect(flyer.hp).to.equal(Config.Air.touches)
		end
		expect(jumps > 0).to.equal(true)
	end)

	it("saltando y embistiendo bien apuntado se le toca; sin embestir, no", function()
		local hits, plain = 0, 0
		for seed = 1, 100 do
			local of, flyer = world(seed, 0)
			plain += count(attempt(seed, of, false), KIND.Air)
			expect(flyer.hp).to.equal(Config.Air.touches)
			local again = world(seed, 0)
			local state = attempt(seed, again, true)
			local touches = count(state, KIND.Air)
			hits += touches
			expect(touches <= 1).to.equal(true)
		end
		expect(plain).to.equal(0)
		expect(hits > 40).to.equal(true)
	end)

	it("un toque gasta una carga y si falla la conserva; una subida por salto", function()
		local hit, missed = 0, 0
		for seed = 1, 100 do
			local of = world(seed, 0)
			local state = jump(seed, of)
			if not (state.flight and state.flight.ramp) then
				-- un champiñón en medio: no llegó a saltar
				continue
			end
			local charges = state.charges
			-- hacia un lado, a ciegas
			RunSim.dash(state, state.x + (if seed % 2 == 0 then 40 else -40), state.z + 5)
			RunSim.step(state, state.tick * RunSim.STEP + 0.01)
			expect(RunSim.dash(state, state.x, state.z + 20)).to.equal(true)
			while state.flight do
				RunSim.step(state, state.tick * RunSim.STEP + 0.01)
			end
			expect(count(state, KIND.Rise)).to.equal(1)
			expect(count(state, KIND.Dash)).to.equal(0)
			local touches = count(state, KIND.Air)
			expect(state.charges).to.equal(charges - touches)
			hit += touches
			missed += 1 - touches
		end
		expect(missed > 50).to.equal(true)
		expect(hit < 50).to.equal(true)
	end)

	it("tres saltos con toque lo tiran; el primero de cada persona cae de uno", function()
		local touched = 0
		local of, flyer = world(5, 0)
		for seed = 1, 60 do
			if flyer.hp == 0 then
				break
			end
			local state = attempt(seed, of, true)
			local now = count(state, KIND.Air)
			touched += now
			expect(count(state, KIND.Knock)).to.equal(if now > 0 and flyer.hp == 0 then 1 else 0)
		end
		expect(flyer.hp).to.equal(0)
		expect(touched).to.equal(Config.Air.touches)

		local rookie = 0
		for seed = 1, 60 do
			local again, other = world(seed, 0)
			local state = attempt(seed, again, true, true)
			if count(state, KIND.Air) > 0 then
				rookie += 1
				expect(other.hp).to.equal(0)
				expect(count(state, KIND.Knock)).to.equal(1)
			end
		end
		expect(rookie > 0).to.equal(true)
	end)

	it("predicción: cliente y servidor calculan lo mismo, subida incluida", function()
		local rises, touches = 0, 0
		for seed = 1, 60 do
			local orders: { { number } } = {}
			-- cliente: conduce y embiste al momento; apunta en qué paso
			local client = jump(seed, (world(seed, 6)))
			while not client.done and client.tick < 200 do
				if client.tick % 3 == 0 then
					local wheel = math.sin(client.tick * 0.3 + seed)
					local at = RunSim.steer(client, client.tick, wheel)
					table.insert(orders, { at, wheel })
				end
				if client.flight and client.flight.ramp and client.tick % 4 == 0 then
					local x, z = RunSim.aim(client)
					if RunSim.dash(client, x, z) then
						table.insert(orders, { client.tick, x, z })
					end
				end
				RunSim.step(client, client.tick * RunSim.STEP + 0.01)
			end
			-- servidor: las mismas órdenes, con 5 pasos de retraso en el reloj
			local server = jump(seed, (world(seed, 6)))
			local next = 1
			while not server.done and server.tick < 200 do
				while orders[next] and orders[next][1] <= server.tick + 5 do
					local order = orders[next]
					if #order == 2 then
						RunSim.steer(server, order[1], order[2])
					elseif not RunSim.dash(server, order[2], order[3], order[1]) then
						break
					end
					next += 1
				end
				RunSim.step(server, server.tick * RunSim.STEP + 0.01)
			end
			local a, b = Timeline.encode(client.events), Timeline.encode(server.events)
			expect(buffer.tostring(a)).to.equal(buffer.tostring(b))
			rises += count(client, KIND.Rise)
			touches += count(client, KIND.Air)
		end
		expect(rises > 0).to.equal(true)
		expect(touches > 0).to.equal(true)
	end)
end
