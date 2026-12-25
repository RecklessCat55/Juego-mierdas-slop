--!strict
--[[
	Matemática del juego. Pura: números dentro, números fuera, sin servicios ni
	azar propio. El servidor la usa para decidir y el cliente sólo para mostrar.
]]

local Cars = require(script.Parent.Parent.Cars)
local Config = require(script.Parent.Parent.Config)
local Gates = require(script.Parent.Parent.Gates)
local Tracks = require(script.Parent.Parent.Tracks)
local Types = require(script.Parent.Parent.Types)

local LapSim = require(script.Parent.LapSim)
local TrackPath = require(script.Parent.TrackPath)

local Economy = {}

--- Con cada renacer todo empieza más caro (y tú, mucho más rico): así cada vuelta
--- dura parecido y no se acaba en un minuto.
local function era(rebirths: number): number
	return Config.Rebirth.prices ^ rebirths
end

function Economy.upgradeCost(kind: string, level: number, rebirths: number): number
	local def = (Config.Upgrades :: any)[kind]
	return math.floor(def.cost * (1 + level) ^ def.costPower * def.costGrowth ^ level * era(rebirths))
end

function Economy.upgradeMax(kind: string): number
	return (Config.Upgrades :: any)[kind].max
end

--- Valor que da una mejora en un nivel (motor ×, velocidad ×, sitios). El motor
--- multiplica todo lo que pasa en la pista: coches y puertas de suma.
function Economy.upgradeValue(kind: string, level: number): number
	if kind == "engine" then
		return Config.Upgrades.engine.growth ^ level
	end
	local def = (Config.Upgrades :: any)[kind]
	return def.base + def.step * level
end

-- ────────────────────────────── Coches ────────────────────────────

--- El de Nyx no vale por sí mismo: escala con el resto del garaje.
local function isNyx(car: Types.Car): boolean
	return car.c == Cars.SPECIAL.nyx
end

local function ownValue(car: Types.Car): number
	local def = Cars.byId[car.c]
	if not def then
		return 0
	end
	return def.value * Cars.SIZES[car.z].value * Cars.MUTATIONS[car.m].value
end

function Economy.hasNyx(garage: { Types.Car }): boolean
	for _, car in garage do
		if isNyx(car) then
			return true
		end
	end
	return false
end

--- El mejor valor del garaje sin contar el de Nyx; como poco, el del coche número 1.
function Economy.bestValue(garage: { Types.Car }): number
	local best = Cars.list[1].value
	for _, car in garage do
		if not isNyx(car) then
			best = math.max(best, ownValue(car))
		end
	end
	return best
end

--- Lo que vale una vuelta del coche sin motor ni puertas. `garage` es el garaje en el
--- que está: el de Nyx vale según lo que tenga al lado (su tamaño y acabado no cuentan).
function Economy.carValue(car: Types.Car, garage: { Types.Car }?): number
	if isNyx(car) then
		return Config.Race.carFactor * Economy.bestValue(garage or {})
	end
	return ownValue(car)
end

--- Precio redondeado a dos cifras: «$1,300» se lee; «$1,287» no.
function Economy.carPrice(index: number, size: number, mutation: number): number
	local raw = Cars.list[index].price * Cars.SIZES[size].price * Cars.MUTATIONS[mutation].price
	local unit = 10 ^ math.max(0, math.floor(math.log10(raw)) - 1)
	return math.floor(raw / unit + 0.5) * unit
end

--- Descuento de la ventaja «rebajas».
function Economy.salePrice(price: number, level: number): number
	return math.floor(price * (1 - Config.Perks.sale.step * level))
end

--- El de Nyx no se vende: ni un duplicado vale dinero.
function Economy.sellValue(car: Types.Car): number
	if isNyx(car) then
		return 0
	end
	return Economy.carPrice(Cars.indexOf[car.c], car.z, car.m) * Config.Parade.sell
end

function Economy.variantKey(size: number, mutation: number): string
	return `{size}_{mutation}`
end

--- Sitios en la pista. El coche de Nyx trae el suyo: no le quita plaza a nadie.
function Economy.spots(profile: Types.Profile, extra: number): number
	local own = if Economy.hasNyx(profile.garage) then 1 else 0
	return Economy.upgradeValue("cars", profile.cars) + extra + own
end

--- El nivel más bajo de «Coches» que da al menos `count` sitios.
function Economy.carsLevel(count: number): number
	local def = Config.Upgrades.cars
	return math.clamp(math.ceil((count - def.base) / def.step), 0, def.max)
end

local function others(garage: { Types.Car }): number
	return #garage - (if Economy.hasNyx(garage) then 1 else 0)
end

--- El nivel que queda al comprar un «Coches». Siempre deja un sitio libre de más,
--- aunque el garaje guardado tuviera más coches que sitios.
function Economy.nextCarsLevel(profile: Types.Profile, extra: number): number
	local needed = Economy.carsLevel(others(profile.garage) + 1 - extra)
	return math.min(Economy.upgradeMax("cars"), math.max(profile.cars + 1, needed))
end

--- Renacer: quedan los mejores (y el de Nyx, que no ocupa ninguna de esas plazas).
--- Devuelve el nivel de «Coches» con el que se empieza para que quepan.
function Economy.rebirthGarage(garage: { Types.Car }): number
	local kept = 0
	local slot = 1
	while slot <= #garage do
		if isNyx(garage[slot]) then
			slot += 1
		elseif kept < Config.Rebirth.keep then
			kept += 1
			slot += 1
		else
			table.remove(garage, slot)
		end
	end
	return Economy.carsLevel(kept)
end

--- El nivel mínimo de una partida guardada: la de quien ya renació puede traer los
--- coches que conservó sin sitios para ellos.
function Economy.minCarsLevel(profile: Types.Profile): number
	if profile.rebirths < 1 then
		return 0
	end
	return Economy.carsLevel(math.min(others(profile.garage), Config.Rebirth.keep))
end

--- Ordena el garaje de mejor a peor (el de Nyx, siempre delante).
function Economy.sortGarage(garage: { Types.Car })
	local best = Economy.bestValue(garage)
	local function value(car: Types.Car): number
		return if isNyx(car) then Config.Race.carFactor * best else ownValue(car)
	end
	table.sort(garage, function(a: Types.Car, b: Types.Car): boolean
		return value(a) > value(b)
	end)
end

--- Mete un coche en la pista si mejora lo que hay. Devuelve si se queda y, si ha
--- desplazado a otro, cuál. La pista queda ordenada de mejor a peor. El de Nyx entra
--- siempre (una vez) y nadie lo desplaza.
function Economy.placeCar(garage: { Types.Car }, car: Types.Car, spots: number): (boolean, Types.Car?)
	if isNyx(car) then
		if Economy.hasNyx(garage) then
			return false, nil
		end
		table.insert(garage, 1, car)
		return true, nil
	end
	local value = ownValue(car)
	local at = #garage + 1
	for index, other in garage do
		if not isNyx(other) and value > ownValue(other) then
			at = index
			break
		end
	end
	if at > spots then
		return false, nil
	end
	table.insert(garage, at, car)
	if #garage > spots then
		return true, table.remove(garage)
	end
	return true, nil
end

-- ────────────────────────────── Puertas ───────────────────────────

function Economy.gateSlots(profile: Types.Profile): number
	return math.min(Config.Gates.maxSlots, Config.Gates.slots + profile.rebirths)
end

--- Precio de poner una puerta más cuando ya hay `owned`.
function Economy.gateCost(kind: string, owned: number, rebirths: number): number
	local place = Config.Gates.cost * Config.Gates.costGrowth ^ math.max(0, owned - 1)
	return math.floor(place * Gates.byId[kind].price * era(rebirths))
end

function Economy.gateUpCost(gate: Types.Gate, rebirths: number): number
	local level = Config.Gates.upCost * Config.Gates.upGrowth ^ (gate.l - 1) * gate.l
	return math.floor(level * Gates.byId[gate.k].price * era(rebirths))
end

--- Lo que se recupera al quitar la puerta `slot` (parte de sus niveles y de su sitio).
function Economy.gateRefund(gates: { Types.Gate }, slot: number, rebirths: number): number
	local gate = gates[slot]
	local spent = Economy.gateCost(gate.k, #gates - 1, rebirths)
	for level = 1, gate.l - 1 do
		spent += Economy.gateUpCost({ k = gate.k, l = level }, rebirths)
	end
	return math.floor(spent * Config.Gates.refund)
end

-- ───────────────────────────── Ingresos ───────────────────────────

--- Bonus del álbum: cada coche y cada variante suman para siempre.
function Economy.indexBonus(index: { [string]: { [string]: boolean } }): number
	local cars, variants = 0, 0
	for _, seen in index do
		cars += 1
		for _ in seen do
			variants += 1
		end
	end
	return 1 + Config.Index.perCar * cars + Config.Index.perVariant * math.max(0, variants - cars)
end

--- Multiplicador permanente de dinero (álbum × renaceres × gemas).
function Economy.cashMultiplier(profile: Types.Profile): number
	return Economy.indexBonus(profile.index)
		* (1 + Config.Rebirth.cashStep * profile.rebirths)
		* (1 + Config.Perks.cash.step * profile.perks.cash)
end

--- Studs por segundo de la pista, sin turbo.
function Economy.trackSpeed(profile: Types.Profile): number
	return Config.Lap.speed * Economy.upgradeValue("speed", profile.speed) * LapSim.speed(profile.gates)
end

--- Una vuelta larga paga más: con cualquier pista se gana lo mismo por segundo.
function Economy.lengthFactor(layout: number): number
	return TrackPath.get(layout).length / TrackPath.get(1).length
end

--- Dinero que vale cada punto de la pista. Todo lo que se ve en ella (el valor de un
--- coche, un «+5») va multiplicado por esto, así los números siempre cuadran.
function Economy.unit(profile: Types.Profile): number
	return Economy.upgradeValue("engine", profile.engine)
		* Economy.cashMultiplier(profile)
		* Economy.lengthFactor(profile.layout)
end

--- Lo que paga de media una vuelta entera de todos los coches.
function Economy.lapValue(profile: Types.Profile): number
	local total = 0
	for _, car in profile.garage do
		total += LapSim.average(Economy.carValue(car, profile.garage), profile.gates, #profile.garage)
	end
	return total * Economy.unit(profile)
end

--- Lo que multiplican las piruetas de su pista a la velocidad de siempre.
function Economy.stunts(profile: Types.Profile, speed: number): number
	return TrackPath.stuntBonus(TrackPath.get(profile.layout), speed * Config.Lap.kmh)
end

--- Ingreso medio por segundo sin tocar nada y sin potenciadores.
function Economy.baseIncome(profile: Types.Profile): number
	local speed = Economy.trackSpeed(profile)
	return Economy.lapValue(profile) * speed * Economy.stunts(profile, speed) / TrackPath.get(profile.layout).length
end

-- ─────────────────────────── Renacer y gemas ───────────────────────

function Economy.rebirthCost(rebirths: number): number
	return math.floor(Config.Rebirth.cost * Config.Rebirth.costGrowth ^ rebirths)
end

--- Circuitos abiertos.
function Economy.layouts(rebirths: number): number
	return math.min(#Tracks, 1 + rebirths)
end

function Economy.perkCost(kind: string, level: number): number
	local def = (Config.Perks :: any)[kind]
	return def.cost + def.costStep * level
end

--- Lo que multiplica el dinero un turbo perfecto (y la racha).
function Economy.perfectBonus(streak: number, perk: number): number
	local t = Config.Turbo
	return t.bonus + t.streakStep * math.min(streak - 1, t.streakMax) + Config.Perks.turbo.step * perk
end

function Economy.offline(profile: Types.Profile, seconds: number): number
	local limit = (Config.Offline.hours + profile.perks.offline) * 3600
	local rate = Config.Offline.rate + Config.Perks.offline.step * profile.perks.offline
	return Economy.baseIncome(profile) * rate * math.clamp(seconds, 0, limit)
end

return Economy
