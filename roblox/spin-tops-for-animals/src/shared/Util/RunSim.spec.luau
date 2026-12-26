--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Contact = require(script.Parent.Contact)
	local Economy = require(script.Parent.Economy)
	local Herding = require(script.Parent.Herding)
	local Pickups = require(script.Parent.Pickups)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local RunSim = require(script.Parent.RunSim)
	local Timeline = require(script.Parent.Timeline)
	local Types = require(script.Parent.Parent.Types)

	local NOW = 1.79e9
	local KIND = RunSim.KIND

	local function world(zone: number, seed: number): (RunSim.World, { [number]: Types.Animal })
		local rng = Rng.new(seed)
		local all: { [number]: Types.Animal } = {}
		local zones: { { Types.Animal } } = {}
		local id = 0
		for z = 1, Config.World.zones do
			zones[z] = {}
			if z < zone or z > zone + 2 then
				continue
			end
			local seats: { number } = {}
			for index = 1, 14 do
				local species, size = Herding.roll(
					rng,
					z,
					{ weatherChance = 0, weatherMutation = 1, needsStar = false, mutationMult = 0 }
				)
				id += 1
				local hp = Economy.animalHp(species, size, 1, z)
				seats[index] = Herding.seat(rng, seats, size)
				all[id] = {
					id = id,
					zone = z,
					species = species,
					size = size,
					mutation = 1,
					seed = seats[index],
					hp = hp,
					maxHp = hp,
				}
				table.insert(zones[z], all[id])
			end
		end
		return {
			inZone = function(z: number): { Types.Animal }
				return zones[z]
			end,
			get = function(which: number): Types.Animal?
				return all[which]
			end,
			hurt = function(which: number, amount: number): number
				local animal = all[which]
				animal.hp = math.max(0, animal.hp - amount)
				if animal.hp == 0 then
					all[which] = nil
					table.remove(zones[animal.zone], table.find(zones[animal.zone], animal))
					Herding.forget(animal.seed, animal.zone)
				end
				return animal.hp
			end,
			take = function(_key: number): boolean
				return true
			end,
		},
			all
	end

	local function input(seed: number, magnet: number, mods: Types.Mods?): RunSim.Input
		Herding.reset()
		local zone = seed % 5 + 1
		local profile: any = {
			power = zone * 9,
			spin = 10 + seed % 25,
			magnet = magnet,
			pen = seed % 5,
			top = "wood",
			rebirths = 0,
			pets = {},
			index = {},
			perks = { cash = 0, power = 0, bounty = 0, offline = 0 },
		}
		return {
			stats = Economy.stats(profile, 1),
			mods = mods,
			launch = 1.25,
			world = (world(zone, seed)),
			now = NOW + seed * 13,
			startZone = zone,
			startX = seed % 70 - 35,
			unlocked = zone,
			wallHp = Economy.wallHp(zone),
			wallHpOf = Economy.wallHp,
			focus = RunSim.FOCUS_AUTO,
			rng = Rng.new(seed + 1),
		}
	end

	--- Conduce a lo loco: volantazos, suelta y embiste.
	local function chaos(seed: number): (state: RunSim.State) -> ()
		local rng = Rng.new(seed * 7 + 3)
		return function(state: RunSim.State)
			if rng:chance(0.12) then
				RunSim.steer(state, state.tick, if rng:chance(0.2) then nil else rng:range(-1, 1))
			end
			if rng:chance(0.02) then
				RunSim.dash(state, rng:range(-50, 50), state.z + rng:range(-20, 60))
			end
		end
	end

	local function print(events: { Types.RunEvent }): string
		return buffer.tostring(Timeline.encode(events))
	end

	it("regla 9 de rugby: 500 tiradas al azar, siempre hacia delante y sin solaparse", function()
		local broken: { string } = {}
		local maxMagnet = Config.Upgrades.magnet.max
		local worst = { back = 0, overlap = 0, gap = 0 }
		for run = 1, 500 do
			local magnet = if run % 2 == 0 then maxMagnet else 0
			local given = input(run, magnet, nil)
			local state = RunSim.begin(given)
			local pilot = chaos(run)
			local airborne: { [Types.RunEvent]: boolean } = {}
			while not state.done do
				if run % 4 >= 2 then
					pilot(state)
				end
				local flying = state.lunge ~= nil or state.flight ~= nil or state.wanted ~= nil
				local before = #state.events
				RunSim.step(state, state.tick * RunSim.STEP + 0.001)
				if flying or state.lunge ~= nil or state.flight ~= nil then
					for index = math.max(1, before), #state.events do
						airborne[state.events[index]] = true
					end
				end
			end
			-- se repasa como lo haría un cliente: mismos empujones, mismas caídas
			given = input(run, magnet, nil)
			local mirror = given.world
			local last: Types.RunEvent? = nil
			local rammed = false
			local giantUntil = 0
			local radius = Contact.topRadius("wood")
			for _, event in state.events do
				local r = if event.t < giantUntil then radius * Config.Pickups.giantRadius else radius
				if last then
					local dx, dz = event.x - last.x, event.z - last.z
					if dz < -0.01 then
						worst.back = math.max(worst.back, -dz)
						if not rammed or dz < -2.6 then
							table.insert(broken, `tirada {run}: retrocede {-dz} en t={event.t}`)
						end
					elseif math.abs(dx) > dz + 0.05 then
						table.insert(broken, `tirada {run}: de lado {dx}/{dz} en t={event.t} tipo {event.kind}`)
					end
				end
				last = event
				if event.kind == KIND.Wall then
					rammed = true
				elseif event.kind == KIND.Pickup and event.value == Pickups.CLASS.giant then
					giantUntil = event.t + Config.Pickups.giantTime
				end
				local animal = mirror.get(event.id)
				if event.kind == KIND.Push then
					if animal then
						Herding.push(animal.seed, animal.zone, event.value, given.now + event.t)
					end
					continue
				end
				if not airborne[event] then
					for zone = 1, Config.World.zones do
						for _, other in mirror.inZone(zone) do
							local x, z = Herding.at(other.seed, other.zone, given.now + event.t)
							local reach = r + Contact.animalRadius(other.species, other.size)
							local overlap = reach - math.sqrt((x - event.x) ^ 2 + (z - event.z) ^ 2)
							worst.overlap = math.max(worst.overlap, overlap)
							if overlap > 0.3 then
								table.insert(broken, `tirada {run}: solapa {overlap} en t={event.t} tipo {event.kind}`)
							end
						end
					end
				end
				if animal and (event.kind == KIND.Hit or event.kind == KIND.Crit or event.kind == KIND.Miss) then
					local x, z = Herding.at(animal.seed, animal.zone, given.now + event.t)
					local reach = r + Contact.animalRadius(animal.species, animal.size)
					local gap = math.abs(math.sqrt((x - event.x) ^ 2 + (z - event.z) ^ 2) - reach)
					worst.gap = math.max(worst.gap, gap)
					if gap > 0.3 then
						table.insert(broken, `tirada {run}: golpe a {gap} del borde en t={event.t}`)
					end
				end
				if event.kind == KIND.Knock and animal then
					mirror.hurt(event.id, animal.hp)
				end
			end
			if state.duration > Config.Run.maxTime + 0.01 then
				table.insert(broken, `tirada {run}: dura {state.duration}`)
			end
		end
		expect(table.concat(broken, "\n", 1, math.min(8, #broken))).to.equal("")
	end)

	it("determinista: mismo mundo y 200 volantazos dan exactamente lo mismo", function()
		for seed = 1, 4 do
			local orders: { { tick: number, wheel: number? } } = {}
			local rng = Rng.new(seed * 991)
			for index = 1, 200 do
				orders[index] = { tick = rng:int(0, 400), wheel = if rng:chance(0.2) then nil else rng:range(-1, 1) }
			end
			table.sort(orders, function(a: { tick: number }, b: { tick: number })
				return a.tick < b.tick
			end)
			-- uno los recibe todos al principio; el otro, cada uno en su paso y a otro ritmo
			local early = RunSim.begin(input(seed, 15, nil))
			for _, order in orders do
				RunSim.steer(early, order.tick, order.wheel)
			end
			RunSim.step(early, math.huge)
			local live = RunSim.begin(input(seed, 15, nil))
			local index = 1
			while not live.done do
				while orders[index] and orders[index].tick <= live.tick + 6 do
					RunSim.steer(live, orders[index].tick, orders[index].wheel)
					index += 1
				end
				RunSim.step(live, live.tick * RunSim.STEP + 0.2)
			end
			expect(print(live.events)).to.equal(print(early.events))
		end
	end)

	it("volantes que llegan hasta 0,3 s tarde: el error se corrige y no se dispara", function()
		for seed = 1, 6 do
			local rng = Rng.new(seed * 57)
			local orders: { { tick: number, late: number, wheel: number } } = {}
			for index = 1, 60 do
				orders[index] = { tick = index * 5, late = rng:int(0, 6), wheel = rng:range(-1, 1) }
			end
			-- el servidor, con su retraso de 5 pasos; el cliente, al momento
			local server = RunSim.begin(input(seed, 15, nil))
			for _, order in orders do
				RunSim.steer(server, order.tick + math.max(0, order.late - 5), order.wheel)
			end
			RunSim.step(server, math.huge)
			local client = RunSim.begin(input(seed, 15, nil))
			for _, order in orders do
				RunSim.steer(client, order.tick, order.wheel)
			end
			RunSim.step(client, math.huge)
			local worst, after = 0, 0
			for _, event in server.events do
				if event.kind ~= KIND.Push and event.t <= client.t then
					local err = RunSim.correct(client, event.t, event.x, event.z)
					worst = math.max(worst, err)
					after = math.max(after, (RunSim.correct(client, event.t, event.x, event.z)))
				end
			end
			expect(worst < 25).to.equal(true)
			expect(after < Config.Drive.tolerance).to.equal(true)
		end
	end)

	it("conducir lleva la peonza adonde se pide, sin salir del cono", function()
		local function endX(wheel: number): number
			local state = RunSim.begin(input(1, 0, nil))
			RunSim.steer(state, 0, wheel)
			RunSim.step(state, 1.2)
			expect(math.abs(state.heading) <= math.rad(Config.Run.cone) + 1e-6).to.equal(true)
			return state.x
		end
		expect(endX(1) > endX(0) + 5).to.equal(true)
		expect(endX(-1) < endX(0) - 5).to.equal(true)
	end)

	it("reglas del suelo: con agarre 0,5 gira la mitad de deprisa", function()
		local function turned(grip: number): number
			local given = input(1, 0, nil)
			given.rules = { grip = grip, spinCost = 1, speed = 1, wind = 0 }
			local state = RunSim.begin(given)
			RunSim.steer(state, 0, 1)
			RunSim.step(state, Config.Run.launchTime + 0.09)
			return state.heading
		end
		expect(turned(0.5)).to.be.near(turned(1) / 2, 0.01)
	end)

	it("la embestida gasta carga, sale por el cono y golpea", function()
		local smashed = 0
		for seed = 1, 20 do
			local state = RunSim.begin(input(seed, 15, nil))
			RunSim.step(state, 1)
			local x, z = RunSim.aim(state)
			expect(RunSim.dash(state, x, z)).to.equal(true)
			expect(RunSim.dash(state, x, z)).to.equal(false)
			RunSim.step(state, 1.1)
			expect(state.dashes).to.equal(1)
			RunSim.step(state, math.huge)
			smashed += state.smashes + state.tackles
			expect(RunSim.dash(state, x, z)).to.equal(false)
		end
		expect(smashed > 10).to.equal(true)
		local state = RunSim.begin(input(1, 15, nil))
		expect(RunSim.dash(state, 0 / 0, 10)).to.equal(false)
		RunSim.step(state, 0.8)
		RunSim.dash(state, -50, state.z - 30)
		RunSim.step(state, 0.9)
		expect(math.abs(state.heading)).to.be.near(math.rad(Config.Run.cone), 0.01)
	end)

	it("quien empieza: la embestida mal apuntada va al animal cercano y lo vence", function()
		--- Una tirada con un solo animal delante, embistiendo al lado contrario.
		local function miss(zone: number, guide: boolean, seed: number): (boolean, boolean)
			Herding.reset()
			local herd, all = world(zone, seed)
			local animal = herd.inZone(zone)[1]
			for _, other in table.clone(herd.inZone(zone)) do
				if other ~= animal then
					herd.hurt(other.id, other.hp)
				end
			end
			local given = input(seed, 15, nil)
			given.world, given.startZone, given.unlocked = herd, zone, zone
			given.wallHp, given.startX = Economy.wallHp(zone), 0
			given.stats.guide = guide
			given.stats.power = 1
			local state = RunSim.begin(given)
			RunSim.step(state, Config.Run.launchTime)
			local x, z = Herding.at(animal.seed, zone, given.now + state.t)
			local dx, dz = x - state.x, z - state.z
			-- sólo vale si lo tiene delante, al alcance y lejos de donde va a apuntar
			if dz < 15 or dz > 40 or math.abs(dx) > dz * 0.5 then
				return false, false
			end
			RunSim.dash(state, state.x + (if dx > 0 then -40 else 40), state.z + 5)
			RunSim.step(state, state.t + 2)
			local smashed = false
			for _, event in state.events do
				smashed = smashed or (event.kind == KIND.Smash or event.kind == KIND.Tackle) and event.id == animal.id
			end
			return true, smashed and all[animal.id] == nil
		end
		local tried = 0
		for seed = 1, 400 do
			local ready, knocked = miss(1, false, seed)
			if ready then
				tried += 1
				expect(knocked).to.equal(true)
			end
			-- fuera de la zona 1, sólo en las primeras tiradas
			local far, guided = miss(3, true, seed)
			if far then
				expect(guided).to.equal(true)
				local _, alone = miss(3, false, seed)
				expect(alone).to.equal(false)
			end
		end
		expect(tried > 10).to.equal(true)
	end)

	it("¡placaje!: embestir justo antes de tocar pega x3 y devuelve la carga", function()
		local tackles = 0
		for seed = 1, 40 do
			local state = RunSim.begin(input(seed, 15, nil))
			while not state.done and state.dashes == 0 do
				-- el primero que tenga delante y esté a punto de tocar
				for _, animal in state.input.world.inZone(state.zone) do
					local x, z = Herding.at(animal.seed, animal.zone, state.input.now + state.t)
					local reach = Contact.topRadius("wood") + Contact.animalRadius(animal.species, animal.size)
					local gap = math.sqrt((x - state.x) ^ 2 + (z - state.z) ^ 2) - reach
					if
						state.damage[animal.id] == nil
						and gap > 1
						and gap < 9
						and z > state.z + math.abs(x - state.x)
					then
						RunSim.dash(state, x, z)
						break
					end
				end
				RunSim.step(state, state.tick * RunSim.STEP + 0.001)
			end
			RunSim.step(state, state.t + 0.3)
			if state.tackles > 0 then
				tackles += 1
				expect(state.charges).to.equal(Config.Dash.start)
			end
		end
		expect(tackles > 10).to.equal(true)
	end)

	it("sin cartas es igual que con cartas vacías, y cada efecto aplicado cambia la tirada", function()
		for seed = 1, 10 do
			local plain = RunSim.run(input(seed, 15, nil))
			local empty = RunSim.run(input(seed, 15, {}))
			expect(print(plain.events)).to.equal(print(empty.events))
		end
		local mods: { Types.Mods } = {
			{ push = 0.6, carom = 0.5 },
			{ sparkEvery = 4, sparkTargets = 3 },
			{ fuse = 1.6 },
			{ echo = 0.35 },
			{ damage = 0.3, radius = 0.2 },
			{ fury = 0.04 },
			{ charges = 1, dashDamage = 0.4 },
			{ magnet = 0.35, pull = 6 },
		}
		for _, mod in mods do
			local changed = false
			for seed = 1, 12 do
				local plain = RunSim.run(input(seed, 15, nil), chaos(seed))
				local carded = RunSim.run(input(seed, 15, mod), chaos(seed))
				changed = changed or print(plain.events) ~= print(carded.events)
			end
			expect(changed).to.equal(true)
		end
	end)

	it("con fuerza de sobra rompe el muro y sigue en la zona siguiente", function()
		local given = input(5, 15, nil)
		given.stats.power *= 20
		given.stats.spin = 60
		local result = RunSim.run(given)
		expect(#result.broken >= 1).to.equal(true)
		expect(result.unlocked > given.unlocked).to.equal(true)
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
