--!strict
--[[ Un jugador de mentira que juega con las reglas reales: turbo, desfile, puertas,
     mejoras y renacer. Lo usan tests/balance.luau y las pruebas de ritmo. ]]
local Tree = require("./tree")

local shared, load = Tree.mount("src/shared")
local Cars = load(shared.Cars)
local Config = load(shared.Config)
local Economy = load(shared.Util.Economy)
local Gates = load(shared.Gates)
local LapSim = load(shared.Util.LapSim)
local Parade = load(shared.Util.Parade)
local Rng = load(shared.Kit.Rng)

local Bot = {}

export type Options = {
	--- probabilidad de clavar cada turbo
	skill: number,
	seed: number,
	minutes: number,
	--- se deja de jugar al llegar a tantos renaceres
	maxRebirths: number?,
	--- o al hacer tantas compras (para descartar economías disparadas)
	maxBought: number?,
	--- cada minuto simulado
	onMinute: ((minute: number, state: any) -> ())?,
}
export type Result = {
	first: number,
	--- mayor rato sin comprar nada en la primera hora
	longest: number,
	bought: number,
	--- cuándo llegó cada renacer y cada puerta (la número n)
	rebirths: { number },
	gates: { [number]: number },
	--- mejor modelo en el momento de cada renacer
	cars: { number },
	--- carreras ganadas y cuándo llegó el coche de Nyx (nil = no llegó)
	wins: number,
	nyx: number?,
	minutes: number,
}

--- Gana a Nyx el 35, 60 u 85 % de las carreras según su habilidad.
local function winChance(skill: number): number
	local points = { { 0.1, 0.35 }, { 0.4, 0.6 }, { 0.8, 0.85 } }
	for index = 2, #points do
		local low, high = points[index - 1], points[index]
		if skill <= high[1] or index == #points then
			return math.clamp(low[2] + (skill - low[1]) / (high[1] - low[1]) * (high[2] - low[2]), 0, 1)
		end
	end
	return 0
end

--- Orden razonable de quien ha entendido «sumar antes de multiplicar».
local RANK = { pole = 1, add = 2, boost = 3, mult = 4, echo = 5, convoy = 6, jackpot = 7, chain = 8, photo = 9 }

--- Cambia un número del juego: «Gates.cost», «coche.valor» (escalón entre un coche y
--- el siguiente), «coche.precio» o «puerta.mult.step».
function Bot.set(path: string, value: number)
	local keys = string.split(path, ".")
	local at: any = Config
	if keys[1] == "coche" then
		local field = if keys[2] == "valor" then "value" else "price"
		for tier, car in Cars.list do
			car[field] = Cars.list[1][field] * value ^ (tier - 1)
		end
		return
	elseif keys[1] == "puerta" then
		at = Gates.byId
		table.remove(keys, 1)
	end
	for index = 1, #keys - 1 do
		at = at[keys[index]]
	end
	assert(at[keys[#keys]] ~= nil, path)
	at[keys[#keys]] = value
end

type Option = { cost: number, ratio: number, buy: () -> () }

function Bot.play(options: Options): Result
	local skill = options.skill
	local rng = Rng.new(options.seed)
	-- la suerte en carrera va aparte: el desfile no cambia por correrlas
	local luck = Rng.new(options.seed + 1)
	local p: any = {
		cash = 0,
		engine = 0,
		speed = 0,
		cars = 0,
		garage = { { c = "woody", z = 1, m = 1 } },
		gates = { { k = "add", l = 1 } },
		layout = 1,
		index = { woody = { ["1_1"] = true } },
		rebirths = 0,
		perks = { cash = 0, turbo = 0, sale = 0, offline = 0 },
	}
	local now, nextCar = 0, 1
	local result: Result = {
		first = -1,
		longest = 0,
		bought = 0,
		rebirths = {},
		gates = {},
		cars = {},
		wins = 0,
		minutes = options.minutes,
	}
	local gems, race, raceEnd = 0, Config.Race.offset, nil :: number?
	local lastBuy = 0
	-- turbo: fase del ciclo
	local phase, left, mult, bonus, bonusLeft, streak = "rest", 1, 1, 1, 0, 0
	local income, idle = 0, 0

	local function refresh()
		local speed = Economy.trackSpeed(p)
		idle = Economy.baseIncome(p)
		income = idle * mult * Economy.stunts(p, speed * mult) / Economy.stunts(p, speed)
	end
	local function mark()
		if result.first < 0 then
			result.first = now
		end
		if now < 3600 then
			result.longest = math.max(result.longest, now - lastBuy)
		end
		lastBuy = now
		result.bought += 1
	end
	local function sort()
		table.sort(p.gates, function(a, b)
			return RANK[a.k] < RANK[b.k]
		end)
	end

	local plan: { Option }? = nil
	--- Todo lo que se puede comprar, de lo que antes se amortiza a lo que más tarda. No
	--- depende del dinero: vale hasta la próxima compra.
	local function offers(): { Option }
		local before = Economy.baseIncome(p)
		local list: { Option } = {}
		local function consider(cost: number, ratio: number, buy: () -> ())
			table.insert(list, { cost = cost, ratio = ratio, buy = buy })
		end
		for _, kind in { "engine", "speed", "cars" } do
			if p[kind] < Economy.upgradeMax(kind) then
				local ratio = 1 + 0.55 / (1 + p.cars)
				if kind ~= "cars" then
					p[kind] += 1
					ratio = Economy.baseIncome(p) / before
					p[kind] -= 1
				end
				consider(Economy.upgradeCost(kind, p[kind], p.rebirths), ratio, function()
					p[kind] = if kind == "cars" then Economy.nextCarsLevel(p, 0) else p[kind] + 1
				end)
			end
		end
		for _, gate in p.gates do
			if gate.l < Config.Gates.maxLevel then
				gate.l += 1
				local ratio = Economy.baseIncome(p) / before
				gate.l -= 1
				consider(Economy.gateUpCost(gate, p.rebirths), ratio, function()
					gate.l += 1
				end)
			end
		end
		if #p.gates < Economy.gateSlots(p) then
			for _, def in Gates.list do
				local have = 0
				for _, gate in p.gates do
					have += if gate.k == def.id then 1 else 0
				end
				if def.rebirths <= p.rebirths and (not def.limit or have < def.limit) then
					local copy = table.clone(p.gates)
					table.insert(p.gates, { k = def.id, l = 1 })
					sort()
					local ratio = Economy.baseIncome(p) / before
					p.gates = copy
					consider(Economy.gateCost(def.id, #p.gates, p.rebirths), ratio, function()
						table.insert(p.gates, { k = def.id, l = 1 })
						sort()
						-- y sigue la pista del editor
						local a, b = LapSim.hint(Economy.carValue(p.garage[1], p.garage), p.gates, #p.garage)
						if a and b then
							p.gates[a], p.gates[b] = p.gates[b], p.gates[a]
						end
						if p.rebirths == 0 then
							result.gates[#p.gates] = now
						end
					end)
				end
			end
		end
		table.sort(list, function(a: Option, b: Option): boolean
			return a.cost / math.max(1e-12, a.ratio - 1) < b.cost / math.max(1e-12, b.ratio - 1)
		end)
		return list
	end
	--- Compra lo mejor; si aún no llega, lo que se amortice antes de llegar.
	local function choose(): Option?
		local list = plan or offers()
		plan = list
		local top = list[1]
		if not top or top.cost <= p.cash then
			return top
		end
		local wait = (top.cost - p.cash) / math.max(1e-9, idle)
		for index = 2, #list do
			local option = list[index]
			if option.cost <= p.cash and option.cost / math.max(1e-9, idle * (option.ratio - 1)) < wait then
				return option
			end
		end
		return nil
	end
	local function shopping()
		for _ = 1, 40 do
			local option = choose()
			if not option then
				return
			end
			p.cash -= option.cost
			option.buy()
			plan = nil
			mark()
			refresh()
		end
	end

	--- Las gemas de las carreras van a la ventaja de dinero.
	local function perks()
		local perk = Config.Perks.cash
		while p.perks.cash < perk.max and gems >= Economy.perkCost("cash", p.perks.cash) do
			gems -= Economy.perkCost("cash", p.perks.cash)
			p.perks.cash += 1
			plan = nil
			refresh()
		end
	end
	local function finishRace()
		local won = luck:chance(winChance(skill))
		local minutes = if won then Config.Race.winMinutes else Config.Race.loseMinutes
		p.cash += math.max(200, idle * 60 * minutes)
		gems += if won then Config.Race.winGems else Config.Race.loseGems
		if won then
			result.wins += 1
			if result.wins == Config.Race.winsForCar then
				local nyx = { c = Cars.SPECIAL.nyx, z = 1, m = 1 }
				Economy.placeCar(p.garage, nyx, Economy.spots(p, 0))
				result.nyx = now
				plan = nil
				refresh()
			end
		end
		perks()
	end

	refresh()
	while now < options.minutes * 60 and result.bought < (options.maxBought or math.huge) do
		local dt = 0.25
		now += dt
		left -= dt
		bonusLeft -= dt
		if now >= race then
			-- mientras corre no atiende el turbo de casa
			raceEnd = race + Config.Race.duration
			race += Config.Race.every
			phase, mult, bonusLeft, streak = "rest", 1, 0, 0
			refresh()
		end
		if raceEnd then
			left = 1
			if now >= raceEnd then
				raceEnd = nil
				finishRace()
			end
		end
		if left <= 0 then
			if phase == "rest" then
				phase, left, mult = "hold", Config.Turbo.heat * 0.86, Config.Turbo.speed
			elseif rng:chance(skill) then
				streak += 1
				phase, left, mult = "rest", 0.4, 1
				bonus, bonusLeft = Economy.perfectBonus(streak, 0), Config.Turbo.seconds
			elseif rng:chance(0.12) then
				streak = 0
				phase, left, mult = "rest", Config.Turbo.crashSeconds, Config.Turbo.crashSpeed
			else
				streak = 0
				phase, left, mult = "rest", 2.4, 1
			end
			refresh()
		end
		p.cash += income * dt * (if bonusLeft > 0 then bonus else 1)
		if now >= nextCar then
			nextCar = now + Parade.interval(1)
			local reach = Parade.reach(p.cash + idle * Config.Parade.reachSeconds)
			local index, size, mutation =
				Parade.roll(rng, { reach = reach, eventChance = 0.12, eventMutation = 2, mutationMult = 1 })
			local price = Economy.carPrice(index, size, mutation)
			if price <= p.cash then
				local garage = table.clone(p.garage)
				local before = Economy.baseIncome(p)
				local car = { c = Cars.list[index].id, z = size, m = mutation }
				local stays, out = Economy.placeCar(p.garage, car, Economy.spots(p, 0))
				-- compra si se amortiza en un par de minutos o si es nuevo y barato
				local seconds = price / math.max(1e-9, Economy.baseIncome(p) - before)
				local new = not p.index[car.c]
				if (stays and seconds < 150) or (new and price < p.cash * 0.25) then
					if not stays then
						p.cash += Economy.sellValue(car)
					end
					p.cash += (if out then Economy.sellValue(out) else 0) - price
					p.index[car.c] = p.index[car.c] or {}
					p.index[car.c][Economy.variantKey(size, mutation)] = true
					plan = nil
					mark()
					refresh()
				else
					p.garage = garage
				end
			end
		end
		if now % 1 < dt then
			local cost = Economy.rebirthCost(p.rebirths)
			if p.cash >= cost then
				table.insert(result.rebirths, now)
				local top = 1
				for _, car in p.garage do
					if car.c ~= Cars.SPECIAL.nyx then
						top = math.max(top, Cars.indexOf[car.c])
					end
				end
				table.insert(result.cars, top)
				p.rebirths += 1
				if p.rebirths >= (options.maxRebirths or math.huge) then
					return result
				end
				p.cash, p.engine, p.speed = 0, 0, 0
				p.gates = { { k = "add", l = 1 } }
				p.layout = Economy.layouts(p.rebirths)
				p.cars = Economy.rebirthGarage(p.garage)
				plan = nil
				refresh()
			elseif idle * 90 < cost then
				shopping()
			else
				-- a punto de renacer se deja de gastar: esa espera tiene un premio a la vista
				lastBuy = now
			end
		end
		if options.onMinute and now % 60 < dt then
			options.onMinute(math.floor(now / 60), {
				cash = p.cash,
				idle = idle,
				profile = p,
				kinds = LapSim.kinds(p.gates),
			})
		end
	end
	return result
end

return Bot
