--!strict
-- Bots que juegan con las reglas reales y miden el ritmo: cuándo se abre cada
-- zona, cada cuánto hay algo que comprar y cuándo llega el primer renacer.
--   lune run tests/balance            → tabla resumida
--   lune run tests/balance 180        → minutos simulados
local process = require("@lune/process")
local Tree = require("./tree")

local shared, load = Tree.mount("src/shared")
local Config = load(shared.Config)
local Economy = load(shared.Util.Economy)
local Pen = load(shared.Util.Pen)
local Herding = load(shared.Util.Herding)
local RunSim = load(shared.Util.RunSim)
local Pickups = load(shared.Util.Pickups)
local RunPilot = load(shared.Util.RunPilot)
local Species = load(shared.Species)
local Tops = load(shared.Tops)
local Rng = load(shared.Kit.Rng)
local Cheer = load(shared.Util.Cheer)
local Hype = load(shared.Kit.Hype)
local Air = load(shared.Util.Air)

local MINUTES = tonumber(process.args[1]) or 150
-- ajustes de prueba sin tocar el código:  lune run tests/balance 90 Animals.sellSeconds=8
-- media del primer renacer con N semillas:  lune run tests/balance 60 media=12
local average = 0
local SEEDS = 2
local ONLY_ACTIVE = 0
--- quien conduce saca de la casita lo que mejora su corral en cuanto despierta (sacar=0 no)
local WAKE = 1
for index = 2, #process.args do
	local path, value = string.match(process.args[index], "^([%w%.]+)=([%-%d%.e]+)$")
	local at: any = Config
	local keys = string.split(path :: string, ".")
	for i = 1, #keys - 1 do
		at = at[tonumber(keys[i]) or keys[i]]
	end
	if path == "soloactivo" then
		ONLY_ACTIVE = tonumber(value) :: number
	elseif path == "sacar" then
		WAKE = tonumber(value) :: number
	elseif path == "semillas" then
		SEEDS = tonumber(value) :: number
	elseif path == "media" then
		average = tonumber(value) :: number
	else
		at[tonumber(keys[#keys]) or keys[#keys]] = tonumber(value)
	end
end

local function clock(s: number): string
	return string.format("%d:%02d", s // 60, math.floor(s % 60))
end

--- Quien conduce: cada cuarto de segundo mira adónde ir (recarga o grupo), con mal
--- pulso, y embiste bien la mitad de las veces. Con un volador en la zona va a por la
--- rampa y, en el aire, embiste una vez hacia él: tarde o pronto (hasta 0,7 s de
--- reacción) y algo desviado. El especial lo suelta un momento después de cargarse y
--- el último tirón lo pulsa a ojo: unas veces tarde y otras pronto (≈ 3 de cada 4).
local function driver(seed: number)
	local rng = Rng.new(seed)
	--- el salto en el que está y el paso en el que piensa embestir
	local jumping: any, press = nil, 0
	local tugging: any, tugAt = nil, 0
	return function(state: any)
		if state.ring and not state.tugged then
			if tugging ~= state then
				tugging, tugAt = state, state.ring + rng:range(0.2, 1.1)
			end
			if state.tick * RunSim.STEP >= tugAt then
				tugAt = math.huge
				RunSim.pull(state)
			end
		end
		if state.tick % 2 ~= 0 then
			return
		end
		if RunSim.charged(state) and rng:chance(0.2) then
			RunSim.special(state)
		end
		local flyer = state.input.world.flyer(state.zone)
		local flight = state.flight
		if flyer and flight and flight.ramp then
			if jumping ~= flight then
				jumping, press = flight, state.tick + rng:int(0, 14)
			end
			if not flight.tried and state.charges > 0 and state.tick >= press then
				local fx, fz = RunSim.aim(state)
				RunSim.dash(state, fx + rng:range(-5, 5), fz + rng:range(-5, 5))
			end
			return
		end
		-- el mismo objetivo que miraría el piloto; las recargas, sólo si pillan de camino
		local now = state.input.now + state.t
		local x, z = RunSim.aim(state)
		local goal = RunPilot.target(state)
		if goal then
			local gx, gz = Herding.at(goal.seed, goal.zone, now)
			local d = math.sqrt((gx - state.x) ^ 2 + (gz - state.z) ^ 2)
			x, z = Herding.at(goal.seed, goal.zone, now + d / (Config.Run.moveSpeed * state.input.stats.speed))
			local heading = math.atan2(x - state.x, z - state.z)
			for _, pickup in Pickups.at(state.zone, Pickups.turnAt(now)) do
				local dx, dz = pickup.x - state.x, pickup.z - state.z
				if not state.taken[pickup.key] and dz > 0 and dz < z - state.z then
					if math.abs(math.atan2(dx, dz) - heading) < 0.15 then
						x, z = pickup.x, pickup.z
					end
				end
			end
		end
		-- la rampa, si aún la puede pillar; entonces guarda las cargas
		local chasing = false
		if flyer then
			local ramp = Pickups.ramp(state.zone, Pickups.turnAt(now))
			local dz = ramp.z - state.z
			if not state.taken[ramp.key] and dz > 0 and math.abs(ramp.x - state.x) <= dz + 3 then
				x, z, chasing = ramp.x, ramp.z, true
			end
		end
		local angle = math.atan2(x - state.x, math.max(1, z - state.z)) / math.rad(Config.Run.cone)
		RunSim.steer(state, state.tick, math.clamp(angle + rng:range(-0.1, 0.1), -1, 1))
		if not chasing and state.charges > 0 and rng:chance(0.05) then
			if rng:chance(0.5) then
				RunSim.dash(state, x, z)
			else
				RunSim.dash(state, rng:range(-50, 50), state.z + rng:range(10, 50))
			end
		end
	end
end

--- `active` conduce; si no, va el piloto automático y lanza como el automático.
local function play(active: boolean, seed: number, verbose: boolean)
	local rng = Rng.new(seed)
	local p: any = {
		cash = 0, gems = 0, power = 0, spin = 0, magnet = 0, pen = 0, top = "wood", tops = { wood = true },
		pets = {}, lodge = {}, zone = 1, wall = Economy.wallHp(1), start = 1, index = {},
		perks = { cash = 0, power = 0, bounty = 0, offline = 0 }, rebirths = 0,
	}
	local animals: { [number]: any } = {}
	local byZone: { { any } } = {}
	for zone = 1, Config.World.zones do
		byZone[zone] = {}
	end
	local used: { [number]: boolean } = {}
	local hurtAt: { [number]: number } = {}
	local now = 0
	--- los voladores (uno por zona, con su reloj), como en el servidor
	local air = Rng.new(seed + 991)
	local flyers: { [number]: any } = {}
	local nextAir: { number } = {}
	for zone = 1, Config.World.zones do
		nextAir[zone] = air:range(Config.Air.first[1], Config.Air.first[2])
	end
	--- cuáles han volado por su zona mientras jugaba, cuántos ha cazado y los toques
	local seenAir: { [number]: boolean } = {}
	local appeared, caught, touches = 0, 0, 0
	local world = {
		flyer = function(zone: number)
			local found = flyers[zone]
			return if found and found.hp > 0 then found else nil
		end,
		inZone = function(zone: number)
			return byZone[zone]
		end,
		get = function(id: number)
			return animals[id]
		end,
		hurt = function(id: number, amount: number): number
			local a = animals[id]
			a.hp = math.max(0, a.hp - amount)
			if Species.list[a.species].air then
				-- el volador no se recupera: su daño dura hasta que se va
				if a.hp == 0 then
					animals[id] = nil
					flyers[a.zone] = nil
				end
				return a.hp
			end
			hurtAt[id] = now
			if a.hp == 0 then
				animals[id] = nil
				table.remove(byZone[a.zone], table.find(byZone[a.zone], a))
				Herding.forget(a.seed, a.zone)
			end
			return a.hp
		end,
		take = function(key: number): boolean
			if used[key] then
				return false
			end
			used[key] = true
			return true
		end,
	}
	local pilot = if active then driver(seed + 7) else nil
	local seconds, longest = 0, 0
	Herding.reset()
	local nextId = 1
	local pending: { { at: number, zone: number } } = {}

	local function spawn(zone: number)
		local star = true
		for _, a in byZone[zone] do
			if Species.INCOME[Species.list[a.species].rarity] >= 9 then
				star = false
			end
		end
		local species, size, mutation =
			Herding.roll(rng, zone, { weatherChance = 0.12, weatherMutation = 2, needsStar = star, mutationMult = 1 })
		local hp = Economy.animalHp(species, size, mutation, zone)
		local seats = {}
		for index, other in byZone[zone] do
			seats[index] = other.seed
		end
		animals[nextId] = {
			id = nextId, zone = zone, species = species, size = size, mutation = mutation,
			seed = Herding.seat(rng, seats, size), hp = hp, maxHp = hp,
		}
		table.insert(byZone[zone], animals[nextId])
		nextId += 1
	end
	for zone = 1, Config.World.zones do
		for _ = 1, Config.Animals.perZone do
			spawn(zone)
		end
	end

	local zoneAt: { [number]: number } = { [1] = 0 }
	local rebirthAt: { number } = {}
	--- cuándo se agota cada mejora
	local spent: { [string]: number } = {}
	local firstBuy, lastBuy, longestWait, runs, knocks = nil :: number?, 0, 0, 0, 0
	local cycleBest = 0
	--- por tramos de 10 min: tiradas, con algún vencido, vencidos
	local buckets: { { runs: number, with: number, kos: number } } = {}

	local function income(): number
		return Economy.baseIncome(p)
	end
	--- «Sacar»: quien está pendiente recupera de la casita lo que ya ha despertado y
	--- mejora su corral (el automático no lo hace nunca).
	local function wake()
		if not active or WAKE ~= 1 then
			return
		end
		local slots = Economy.slots(p, 0)
		while true do
			local at: number?, best = nil, 0
			for index, pet in p.lodge do
				local value = Economy.petIncome(pet)
				if value > best and Pen.awake(pet, p.zone) then
					at, best = index, value
				end
			end
			if not at then
				return
			end
			if #p.pets >= slots then
				local worst, least = Economy.worstFree(p.pets)
				if not worst or best <= least then
					return
				end
				table.insert(p.lodge, table.remove(p.pets, worst))
			end
			Economy.insertPet(p.pets, table.remove(p.lodge, at))
		end
	end
	local function bought()
		firstBuy = firstBuy or now
		if now < 3600 then
			longestWait = math.max(longestWait, now - lastBuy)
		end
		lastBuy = now
	end
	--- Compra lo que sea (mejora o peonza) al precio que marca el juego.
	local function pay(kind: string, id: string?, cost: number)
		p.cash -= cost
		if kind == "top" then
			p.tops[id :: string] = true
			p.top = id
		else
			p[kind] += 1
			if p[kind] == Economy.upgradeMax(kind) and not spent[kind] then
				spent[kind] = now
			end
		end
		bought()
	end
	--- El automático compra solo, con la función del juego: una cada `Config.Auto.every` s.
	local nextBuy = 0
	local function autoBuy()
		while nextBuy <= now do
			nextBuy += Config.Auto.every
			local kind, id, cost = Economy.autoBuy(p, p.cash)
			if kind then
				pay(kind, id, cost)
			end
		end
	end
	local function shopping()
		if not active then
			autoBuy()
			return
		end
		-- compra todo lo que alcanza, pero con renacer a mano ahorra como cualquiera
		-- (la misma regla que el automático: Economy.autoBuy)
		for _ = 1, 60 do
			local kind, id, cost = Economy.autoBuy(p, p.cash)
			if not kind then
				return
			end
			pay(kind, id, cost)
		end
	end

	-- la Fiebre, como la cuenta el servidor: quien conduce la gana y cobra doble
	local hype, volley, fevers = Hype.new(), Cheer.volley(), 0
	local firstFever: number? = nil

	--- dinero ganado (sin restar compras) a los 10, 25 y 33 min
	local earned, marks = 0, {}
	local autoRuns, seenZone = 0, 1
	--- perfectos seguidos, carga del especial y cuántas veces ha salido cada cosa
	local streak, meter = 0, 0
	local golds, specials, pulls = 0, 0, 0
	local function earn(amount: number)
		p.cash += amount
		earned += amount
	end

	while now < MINUTES * 60 do
		-- como en el servidor: quien lleva un rato sin golpes se recupera
		for id, at in hurtAt do
			if now - at >= Config.Animals.regenAfter then
				hurtAt[id] = nil
				local a = animals[id]
				if a then
					a.hp, a.shell = a.maxHp, nil
				end
			end
		end
		for zone = 1, Config.World.zones do
			local flyer = flyers[zone]
			if flyer and now >= flyer.leave then
				animals[flyer.id], flyers[zone] = nil, nil
			end
			if not flyers[zone] and now >= nextAir[zone] then
				nextAir[zone] = now + air:range(Config.Air.every[1], Config.Air.every[2])
				local _, size, mutation = Herding.roll(air, zone, { weatherChance = 0.12, weatherMutation = 2, needsStar = false, mutationMult = 1 })
				local species = Species.indexOf[Species.flyers[zone].id]
				local hp = Economy.animalHp(species, size, mutation, zone)
				animals[nextId] = {
					id = nextId, zone = zone, species = species, size = size, mutation = mutation,
					seed = air:int(1, 60000), hp = hp, maxHp = hp, leave = now + Config.Air.stay,
				}
				flyers[zone] = animals[nextId]
				nextId += 1
			end
		end
		-- los que caigan en esta tirada hay que recordarlos
		local dead = table.clone(animals)
		-- lanzamiento: el jugador humano acierta el perfecto según su habilidad
		local mult = if not active
			then RunSim.launchMult(Config.Run.autoPower)
			elseif rng:chance(0.5) then Config.Run.perfectMult
			else rng:range(0.85, 1)
		local stats = Economy.stats(p, 1)
		-- las mismas aperturas y la misma racha que pone el servidor
		local tops = 0
		for _ in p.tops do
			tops += 1
		end
		stats.special = tops >= Config.Special.tops
		stats.pull = active and runs >= Config.Pull.after
		stats.meter = meter
		streak = if mult == Config.Run.perfectMult then streak + 1 else 0
		if streak >= Config.Gold.streak then
			streak = 0
			golds += 1
			stats.gold = true
			mult *= Config.Gold.power
		end
		if not active then
			-- la zona, con la función del juego (muro recién abierto: empieza la cuenta)
			autoRuns = if p.zone ~= seenZone then 1 else autoRuns + 1
			seenZone = p.zone
			p.start = Economy.autoStart(stats.power, p.zone, autoRuns)
		end
		stats.firstFlyer = caught == 0
		local above = flyers[p.start]
		if above and not seenAir[above.id] then
			seenAir[above.id] = true
			appeared += 1
		end
		if runs < Config.Run.rookieRuns then
			stats.magnet = math.max(stats.magnet, Config.Run.rookieMagnet)
		end
		local r = RunSim.run({
			stats = stats, launch = mult, world = world, now = now, startZone = p.start,
			startX = rng:range(-30, 30), unlocked = p.zone, wallHp = p.wall, wallHpOf = Economy.wallHp,
			focus = 0, rng = rng, top = p.top,
		}, pilot)
		runs += 1
		meter = r.meter
		specials += r.specials
		pulls += r.pulls
		--- con el Decreto en marcha todo paga más
		local decree = -1
		if p.top == "crown" then
			for _, event in r.events do
				if event.kind == RunSim.KIND.Special then
					decree = event.t + Config.Special.crown.time
				end
			end
		end
		local function pays(t: number): number
			return if t <= decree then Config.Special.crown.pay else 1
		end
		local slot = math.floor(now / 600) + 1
		local bucket = buckets[slot] or { runs = 0, with = 0, kos = 0 }
		buckets[slot] = bucket
		bucket.runs += 1
		bucket.kos += #r.knocked
		if #r.knocked > 0 then
			bucket.with += 1
		end
		seconds += r.duration
		longest = math.max(longest, r.duration)
		local perSecond = income()
		for _, event in r.events do
			if event.kind == RunSim.KIND.Pickup and event.value == Pickups.CLASS.coins then
				local c = Config.Pickups
				earn(math.floor(math.max(c.coinsMin, perSecond * c.coinsSeconds) * pays(event.t)))
			end
		end
		for _, event in r.events do
			if event.kind == RunSim.KIND.Air then
				touches += 1
			end
		end
		--- qué vencidos caen con la Fiebre encendida
		local doubled: { [number]: boolean } = {}
		for _, event in r.events do
			local points = Cheer.points(event, dead[event.id], volley)
			if points > 0 then
				local was = hype.fever
				-- como en el servidor: la primera Fiebre no se enfría y se concede también en automático
				hype.hold = firstFever == nil
				Hype.feed(hype, if firstFever then points else points * Cheer.rookie(now + event.t), now + event.t, not active and firstFever ~= nil)
				if hype.fever > 0 and was == 0 then
					fevers += 1
					firstFever = firstFever or now + event.t
				end
			end
			if event.kind == RunSim.KIND.Knock then
				doubled[event.id] = Hype.isFever(hype, now + event.t)
			end
		end
		for _, ko in r.knocked do
			local a = dead[ko.id]
			local fever = (if doubled[ko.id] then 2 else 1) * pays(ko.t)
			local pet = { s = Species.list[a.species].id, z = a.size, m = a.mutation }
			local worth = Economy.petIncome(pet) * Economy.cashMultiplier(p)
			knocks += 1
			earn(Economy.bounty(worth, ko.combo, p.perks.bounty) * fever)
			local seen = p.index[pet.s] or {}
			p.index[pet.s] = seen
			seen[Economy.variantKey(pet.z, pet.m)] = true
			local stays, out = Economy.placePet(p.pets, pet, Economy.slots(p, 0))
			local sold = if not stays then pet elseif out then Pen.toLodge(p.pets, p.lodge, out, Config.Pen.lodge) else nil
			if sold then
				earn(Economy.sellValue(Economy.petIncome(sold) * Economy.cashMultiplier(p)) * fever)
			end
			if Species.list[a.species].air then
				caught += 1
			else
				table.insert(pending, { at = now + ko.t + rng:range(5, 11), zone = a.zone })
			end
		end
		p.wall = r.wallHp
		if r.unlocked > p.zone then
			for z = p.zone + 1, r.unlocked do
				if #rebirthAt == 0 then
					zoneAt[z] = now
				end
			end
			p.zone = r.unlocked
			wake()
		end
		-- la gente va siempre a la zona más nueva
		if active then
			p.start = p.zone
		end
		local dt = r.duration + 1.4
		earn(perSecond * dt)
		now += dt
		for i, minute in { 10, 25, 33 } do
			if not marks[i] and now >= minute * 60 then
				marks[i] = earned
			end
		end
		for i = #pending, 1, -1 do
			if pending[i].at <= now then
				spawn(pending[i].zone)
				table.remove(pending, i)
			end
		end
		shopping()
		local need = Economy.rebirthZone(p.rebirths)
		if p.zone >= need and p.cash >= Economy.rebirthCost(p.rebirths) then
			p.rebirths += 1
			table.insert(rebirthAt, now)
			p.cash, p.power, p.spin, p.magnet, p.pen = 0, 0, 0, 0, 0
			p.zone, p.wall, p.start = 1, Economy.wallHp(1), 1
			local stay, leave = Pen.split(p.pets, Config.Rebirth.keep)
			p.pets = stay
			table.move(leave, 1, #leave, #p.lodge + 1, p.lodge)
			wake()
		end
		cycleBest = math.max(cycleBest, p.zone)
	end

	if verbose then
		print(`{if active then "activo" else "auto"} {seed}: primera compra {clock(firstBuy or 0)} · espera máx. 1ª hora {clock(longestWait)} · {runs} tiradas · {knocks} KO`)
		print(string.format("  tirada media %.1f s, máx. %.1f s", seconds / runs, longest))
		local line = "  zonas: "
		for z = 2, Config.World.zones do
			line ..= `{z}@{if zoneAt[z] then clock(zoneAt[z]) else "—"}  `
		end
		print(line)
		local re = "  renaceres: "
		for i = 1, math.min(10, #rebirthAt) do
			re ..= clock(rebirthAt[i]) .. "  "
		end
		local out = "  mejoras agotadas:"
		for _, kind in { "power", "spin", "magnet", "pen" } do
			out ..= if spent[kind] then ` {kind}@{clock(spent[kind])}` else ""
		end
		print(out)
		local tramos = "  vencidos (min: % tiradas con alguno/media):"
		for i, b in buckets do
			tramos ..= string.format(" %d:%.0f%%/%.1f", (i - 1) * 10, 100 * b.with / b.runs, b.kos / b.runs)
		end
		print(tramos)
		if marks[3] then
			print(string.format("  ganado/min: 0-10 %.3g · 25-33 %.3g", marks[1] / 10, (marks[3] - marks[2]) / 8))
		end
		print(`  Fiebres: {fevers}, la primera a los {clock(firstFever or 0)}`)
		print(`  oro: {golds} · especiales: {specials} · tirones: {pulls}`)
		print(`  voladores: {appeared} en su zona, {caught} cazados, {touches} toques`)
		print(re .. `(total {#rebirthAt}, zona máx. {cycleBest}, ingreso final {string.format("%.3g", income())}/s)`)
	end
	return zoneAt, rebirthAt, firstBuy
end

if average > 0 then
	for _, active in { true, false } do
		local total, count = 0, 0
		for seed = 1, average do
			local _, rebirths = play(active, seed * 101, false)
			if rebirths[1] then
				total += rebirths[1]
				count += 1
			end
		end
		print(`{if active then "activo" else "auto"}: primer renacer medio {clock(total / math.max(1, count))} ({count}/{average})`)
	end
	return
end

for _, active in if ONLY_ACTIVE == 1 then { true } else { true, false } do
	for seed = 1, SEEDS do
		play(active, seed * 101, true)
	end
end
