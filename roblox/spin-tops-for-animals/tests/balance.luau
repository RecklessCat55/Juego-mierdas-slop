--!strict
-- Bots que juegan con las reglas reales y miden el ritmo: cuándo se abre cada
-- zona, cada cuánto hay algo que comprar y cuándo llega el primer renacer.
--   lune run tests/balance            → tabla resumida
--   lune run tests/balance 180        → minutos simulados
local process = require("@lune/process")
local Tree = require("../../herramientas/lib/tree")

local shared, load = Tree.mount("src/shared")
local Config = load(shared.Config)
local Economy = load(shared.Util.Economy)
local Herding = load(shared.Util.Herding)
local RunSim = load(shared.Util.RunSim)
local Species = load(shared.Species)
local Tops = load(shared.Tops)
local Rng = load(shared.Kit.Rng)

local MINUTES = tonumber(process.args[1]) or 150
-- ajustes de prueba sin tocar el código:  lune run tests/balance 90 Animals.sellSeconds=8
for index = 2, #process.args do
	local path, value = string.match(process.args[index], "^([%w%.]+)=([%-%d%.e]+)$")
	local at: any = Config
	local keys = string.split(path :: string, ".")
	for i = 1, #keys - 1 do
		at = at[keys[i]]
	end
	at[keys[#keys]] = tonumber(value)
end

local function clock(s: number): string
	return string.format("%d:%02d", s // 60, math.floor(s % 60))
end

local function play(skill: number, seed: number, verbose: boolean)
	local rng = Rng.new(seed)
	local p: any = {
		cash = 0, gems = 0, power = 0, spin = 0, magnet = 0, pen = 0, top = "wood", tops = { wood = true },
		pets = {}, zone = 1, wall = Economy.wallHp(1), start = 1, index = {},
		perks = { cash = 0, power = 0, bounty = 0, offline = 0 }, rebirths = 0,
	}
	local animals: { [number]: any } = {}
	local nextId = 1
	local pending: { { at: number, zone: number } } = {}
	local now = 0

	local function spawn(zone: number)
		local star = true
		for _, a in animals do
			if a.zone == zone and Species.INCOME[Species.list[a.species].rarity] >= 9 then
				star = false
			end
		end
		local species, size, mutation =
			Herding.roll(rng, zone, { weatherChance = 0.12, weatherMutation = 2, needsStar = star, mutationMult = 1 })
		local hp = Economy.animalHp(species, size, mutation, zone)
		animals[nextId] = {
			id = nextId, zone = zone, species = species, size = size, mutation = mutation,
			seed = Herding.newSeed(rng), hp = hp, maxHp = hp,
		}
		nextId += 1
	end
	for zone = 1, Config.World.zones do
		for _ = 1, Config.Animals.perZone do
			spawn(zone)
		end
	end

	local zoneAt: { [number]: number } = { [1] = 0 }
	local rebirthAt: { number } = {}
	local firstBuy, lastBuy, longestWait, runs, knocks = nil :: number?, 0, 0, 0, 0
	local cycleBest = 0

	local function income(): number
		return Economy.baseIncome(p)
	end
	local function bought()
		firstBuy = firstBuy or now
		if now < 3600 then
			longestWait = math.max(longestWait, now - lastBuy)
		end
		lastBuy = now
	end
	local function shopping()
		for _ = 1, 60 do
			local options: { { cost: number, value: number, buy: () -> () } } = {}
			for _, kind in { "power", "spin", "magnet", "pen" } do
				if p[kind] < Economy.upgradeMax(kind) then
					local weight = if kind == "power" then 1 elseif kind == "pen" then 1.6 else 1.25
					table.insert(options, {
						cost = Economy.upgradeCost(kind, p[kind]),
						value = weight,
						buy = function()
							p[kind] += 1
						end,
					})
				end
			end
			for _, top in Tops.list do
				if not top.how and not p.tops[top.id] and top.zone <= p.zone then
					table.insert(options, {
						cost = top.price,
						value = 14,
						buy = function()
							p.tops[top.id] = true
							p.top = top.id
						end,
					})
				end
			end
			table.sort(options, function(a, b)
				return a.cost / a.value < b.cost / b.value
			end)
			local best = options[1]
			if not best or best.cost > p.cash then
				return
			end
			p.cash -= best.cost
			best.buy()
			bought()
		end
	end

	while now < MINUTES * 60 do
		-- lanzamiento: el jugador humano acierta el perfecto según su habilidad
		local mult = if rng:chance(skill) then Config.Run.perfectMult else rng:range(0.85, 1)
		local stats = Economy.stats(p, 1)
		if runs < Config.Run.rookieRuns then
			stats.magnet = math.max(stats.magnet, Config.Run.rookieMagnet)
		end
		local r = RunSim.run({
			stats = stats, launch = mult, animals = animals, now = now, startZone = p.start, startX = 0,
			unlocked = p.zone, wallHp = p.wall, wallHpOf = Economy.wallHp, focus = 0, rng = rng,
		})
		runs += 1
		for id, dmg in r.damage do
			animals[id].hp -= dmg
		end
		local perSecond = income()
		for _, ko in r.knocked do
			local a = animals[ko.id]
			local pet = { s = Species.list[a.species].id, z = a.size, m = a.mutation }
			local worth = Economy.petIncome(pet) * Economy.cashMultiplier(p)
			knocks += 1
			p.cash += Economy.bounty(worth, ko.combo, p.perks.bounty)
			local seen = p.index[pet.s] or {}
			p.index[pet.s] = seen
			seen[Economy.variantKey(pet.z, pet.m)] = true
			local stays, out = Economy.placePet(p.pets, pet, Economy.slots(p, 0))
			local sold = if not stays then pet else out
			if sold then
				p.cash += Economy.sellValue(Economy.petIncome(sold) * Economy.cashMultiplier(p))
			end
			animals[ko.id] = nil
			table.insert(pending, { at = now + ko.t + rng:range(5, 11), zone = a.zone })
		end
		p.wall = r.wallHp
		if r.unlocked > p.zone then
			for z = p.zone + 1, r.unlocked do
				if #rebirthAt == 0 then
					zoneAt[z] = now
				end
			end
			p.zone = r.unlocked
		end
		-- elige zona de salida: la más alta donde aún vence comunes en ≤ 4 golpes
		local power = Economy.stats(p, 1).power
		p.start = 1
		for z = 1, p.zone do
			if Config.Animals.hpBase * Config.Animals.hpPerZone ^ (z - 1) <= power * 5 then
				p.start = z
			end
		end
		local dt = r.duration + 1.4
		p.cash += perSecond * dt
		now += dt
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
			while #p.pets > Config.Rebirth.keep do
				table.remove(p.pets)
			end
		end
		cycleBest = math.max(cycleBest, p.zone)
	end

	if verbose then
		print(`habilidad {skill}: primera compra {clock(firstBuy or 0)} · espera máx. 1ª hora {clock(longestWait)} · {runs} tiradas · {knocks} KO`)
		local line = "  zonas: "
		for z = 2, Config.World.zones do
			line ..= `{z}@{if zoneAt[z] then clock(zoneAt[z]) else "—"}  `
		end
		print(line)
		local re = "  renaceres: "
		for i = 1, math.min(10, #rebirthAt) do
			re ..= clock(rebirthAt[i]) .. "  "
		end
		print(re .. `(total {#rebirthAt}, zona máx. {cycleBest}, ingreso final {string.format("%.3g", income())}/s)`)
	end
	return zoneAt, rebirthAt, firstBuy
end

for _, skill in { 0.25, 0.7 } do
	for seed = 1, 2 do
		play(skill, seed * 101, true)
	end
end
