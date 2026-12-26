--!strict
--[[
	Matemática del juego. Pura: números dentro, números fuera, sin servicios ni
	azar propio. El servidor la usa para decidir y el cliente sólo para mostrar.
]]

local Config = require(script.Parent.Parent.Config)
local Species = require(script.Parent.Parent.Species)
local Tops = require(script.Parent.Parent.Tops)
local Types = require(script.Parent.Parent.Types)

local Economy = {}

function Economy.upgradeCost(kind: string, level: number): number
	local def = (Config.Upgrades :: any)[kind]
	local late = if def.knee and level > def.knee then def.late ^ (level - def.knee) else 1
	return math.floor(def.cost * (1 + level) ^ def.costPower * def.costGrowth ^ level * late)
end

function Economy.upgradeMax(kind: string): number
	return (Config.Upgrades :: any)[kind].max
end

--- Valor que da una mejora en un nivel (fuerza, giro, radio del imán, corrales).
function Economy.upgradeValue(kind: string, level: number): number
	if kind == "power" then
		return Config.Upgrades.power.base * Config.Upgrades.power.growth ^ level
	end
	local def = (Config.Upgrades :: any)[kind]
	return def.base + def.step * level
end

function Economy.animalHp(speciesIndex: number, size: number, mutation: number, zone: number): number
	local species = Species.list[speciesIndex]
	if species.air then
		-- el volador aguanta toques, no daño
		return Config.Air.touches
	end
	local a = Config.Animals
	return math.ceil(
		a.hpBase
			* a.hpPerZone ^ (zone - 1)
			* Species.HP[species.rarity]
			* Species.SIZES[size].hp
			* Species.MUTATIONS[mutation].hp
	)
end

--- Ingreso base por segundo de un animal del corral.
function Economy.petIncome(pet: Types.Pet): number
	local species = Species.byId[pet.s]
	if not species then
		return 0
	end
	local a = Config.Animals
	return a.incomeBase
		* a.incomePerZone ^ (species.zone - 1)
		* Species.INCOME[species.rarity]
		* Species.SIZES[pet.z].income
		* Species.MUTATIONS[pet.m].income
end

function Economy.bounty(income: number, combo: number, perk: number): number
	local a = Config.Animals
	local chain = math.min(a.comboMax, 1 + a.comboStep * (combo - 1))
	return income * a.bountySeconds * chain * (1 + Config.Perks.bounty.step * perk)
end

function Economy.sellValue(income: number): number
	return income * Config.Animals.sellSeconds
end

function Economy.wallHp(zone: number): number
	return math.floor(Config.Walls.hpBase * Config.Walls.hpGrowth ^ (zone - 1))
end

--- Bonus del álbum: cada especie y cada variante suman para siempre.
function Economy.indexBonus(index: { [string]: { [string]: boolean } }): number
	local species, variants = 0, 0
	for _, seen in index do
		species += 1
		for _ in seen do
			variants += 1
		end
	end
	return 1 + Config.Index.perSpecies * species + Config.Index.perVariant * math.max(0, variants - species)
end

function Economy.variantKey(size: number, mutation: number): string
	return `{size}_{mutation}`
end

--- Multiplicador permanente de dinero (álbum × renaceres × gemas × peonza).
function Economy.cashMultiplier(profile: Types.Profile): number
	local top = Tops.byId[profile.top]
	return Economy.indexBonus(profile.index)
		* (1 + Config.Rebirth.cashStep * profile.rebirths)
		* (1 + Config.Perks.cash.step * profile.perks.cash)
		* (if top and top.income then top.income else 1)
end

function Economy.slots(profile: Types.Profile, extra: number): number
	return Economy.upgradeValue("pen", profile.pen) + math.min(Config.Rebirth.maxSlots, profile.rebirths) + extra
end

--- El sitio y el ingreso del peor sin fijar de un corral (nil si todos lo están).
function Economy.worstFree(pets: { Types.Pet }): (number?, number)
	local worst: number?, least = nil, math.huge
	for index, pet in pets do
		local value = Economy.petIncome(pet)
		if not pet.fav and value <= least then
			worst, least = index, value
		end
	end
	return worst, least
end

--- Lo que da cada animal del corral, en su orden. Un fijado gana como mínimo lo que
--- el peor sin fijar (si no hay otros, lo suyo). ÚNICO sitio donde se calcula esto:
--- servidor, cliente, ganancias sin conexión y tests/balance pasan por aquí.
function Economy.penIncomes(pets: { Types.Pet }): { number }
	local worst, least = Economy.worstFree(pets)
	local list: { number } = {}
	for index, pet in pets do
		local value = Economy.petIncome(pet)
		list[index] = if pet.fav and worst then math.max(value, least) else value
	end
	return list
end

--- Suma del corral, sin potenciadores temporales.
function Economy.baseIncome(profile: Types.Profile): number
	local total = 0
	for _, value in Economy.penIncomes(profile.pets) do
		total += value
	end
	return total * Economy.cashMultiplier(profile)
end

--- Cuántos animales se pueden fijar: siempre menos que los sitios del corral.
function Economy.favLimit(rebirths: number, slots: number): number
	local p = Config.Pen
	return math.max(0, math.min(p.favMax, p.favBase + rebirths // p.favEvery, slots - 1))
end

function Economy.stats(profile: Types.Profile, powerMult: number): Types.RunStats
	local top = Tops.byId[profile.top] or Tops.byId.wood
	return {
		power = Economy.upgradeValue("power", profile.power)
			* top.power
			* (1 + Config.Rebirth.powerStep * profile.rebirths)
			* (1 + Config.Perks.power.step * profile.perks.power)
			* powerMult,
		spin = Economy.upgradeValue("spin", profile.spin) + (top.spin or 0),
		magnet = Economy.upgradeValue("magnet", profile.magnet) * (top.magnet or 1),
		speed = top.speed or 1,
		hitCost = Config.Run.hitCost * (top.hitCost or 1),
		multi = top.multi or 0,
		crit = 0.05 + (top.crit or 0),
		critMult = top.critMult or 2.5,
		opener = top.opener or 1,
		wall = top.wall or 1,
		chain = top.chain or 0,
		splash = top.splash or 0,
		revive = top.revive or 0,
	}
end

function Economy.rebirthZone(rebirths: number): number
	return math.min(Config.World.zones, Config.Rebirth.firstZone + rebirths)
end

--- Dinero que cuesta renacer (además de haber abierto la zona).
function Economy.rebirthCost(rebirths: number): number
	local costs = Config.Rebirth.costs
	local extra = math.max(0, rebirths + 1 - #costs)
	return math.floor(costs[math.min(#costs, rebirths + 1)] * Config.Rebirth.costGrowth ^ extra)
end

--- Lo que más conviene comprar (precio entre lo que aporta, `Config.Auto.value`), llegue
--- o no: una mejora, o `"top"` y su id. Sólo cosas que se pagan con monedas y de la
--- zona abierta; una peonza, únicamente si pega más que la puesta.
function Economy.bestBuy(profile: Types.Profile): (string?, string?, number)
	local levels: any = profile
	local value: any = Config.Auto.value
	local kind: string?, id: string?, price, score = nil, nil, math.huge, math.huge
	for _, upgrade in { "power", "spin", "magnet", "pen" } do
		if levels[upgrade] < Economy.upgradeMax(upgrade) then
			local cost = Economy.upgradeCost(upgrade, levels[upgrade])
			if cost / value[upgrade] < score then
				kind, price, score = upgrade, cost, cost / value[upgrade]
			end
		end
	end
	local mine = (Tops.byId[profile.top] or Tops.byId.wood).power
	for _, top in Tops.list do
		if not top.how and not profile.tops[top.id] and top.zone <= profile.zone and top.power > mine then
			if top.price / value.top < score then
				kind, id, price, score = "top", top.id, top.price, top.price / value.top
			end
		end
	end
	return kind, id, price
end

--- Qué compra el automático con `cash`: lo que más conviene (`bestBuy`), y si aún no
--- le llega, ahorra. Con renacer de verdad cerca (a `Config.Auto.saveSeconds` de
--- ingresos) no gasta. Nunca gasta gemas ni Robux.
function Economy.autoBuy(profile: Types.Profile, cash: number): (string?, string?, number)
	local kind, id, price = Economy.bestBuy(profile)
	if not kind or price > cash then
		return nil, nil, 0
	end
	local rebirths = profile.rebirths
	if
		profile.zone >= Economy.rebirthZone(rebirths)
		and cash + Economy.baseIncome(profile) * Config.Auto.saveSeconds >= Economy.rebirthCost(rebirths)
	then
		return nil, nil, 0
	end
	return kind, id, price
end

--- La zona donde el automático tumba más: la más alta (hasta `unlocked`) en la que
--- un animal común aguanta pocos golpes con esta fuerza.
function Economy.autoZone(power: number, unlocked: number): number
	local a = Config.Animals
	for zone = unlocked, 2, -1 do
		if a.hpBase * a.hpPerZone ^ (zone - 1) <= power * Config.Auto.hits then
			return zone
		end
	end
	return 1
end

--- A qué zona va la tirada número `count` del automático: la más nueva, que paga más y
--- abre muros, salvo una de cada `Config.Auto.farm`, que va a `autoZone`.
function Economy.autoStart(power: number, unlocked: number, count: number): number
	return if count % Config.Auto.farm == 0 then Economy.autoZone(power, unlocked) else unlocked
end

function Economy.perkCost(kind: string, level: number): number
	local def = (Config.Perks :: any)[kind]
	return def.cost + def.costStep * level
end

function Economy.offline(profile: Types.Profile, seconds: number): number
	local limit = (Config.Offline.hours + profile.perks.offline) * 3600
	local rate = Config.Offline.rate + Config.Perks.offline.step * profile.perks.offline
	return Economy.baseIncome(profile) * rate * math.clamp(seconds, 0, limit)
end

--- Coloca en el corral, que va ordenado de mejor a peor.
function Economy.insertPet(pets: { Types.Pet }, pet: Types.Pet)
	local income = Economy.petIncome(pet)
	for index, other in pets do
		if income > Economy.petIncome(other) then
			table.insert(pets, index, pet)
			return
		end
	end
	table.insert(pets, pet)
end

--- Mete un animal en el corral si hay sitio o mejora al peor sin fijar. Devuelve si
--- se queda y, si ha desplazado a otro, cuál (ése va a la casita: Pen.toLodge). Un
--- fijado no sale nunca.
function Economy.placePet(pets: { Types.Pet }, pet: Types.Pet, slots: number): (boolean, Types.Pet?)
	local out: Types.Pet? = nil
	if #pets >= slots then
		local worst, least = Economy.worstFree(pets)
		if not worst or Economy.petIncome(pet) <= least then
			return false, nil
		end
		out = table.remove(pets, worst)
	end
	Economy.insertPet(pets, pet)
	return true, out
end

return Economy
