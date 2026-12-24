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

--- Lo que vale una vuelta del coche sin motor ni puertas.
function Economy.carValue(car: Types.Car): number
	local def = Cars.byId[car.c]
	if not def then
		return 0
	end
	return def.value * Cars.SIZES[car.z].value * Cars.MUTATIONS[car.m].value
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

function Economy.sellValue(car: Types.Car): number
	return Economy.carPrice(Cars.indexOf[car.c], car.z, car.m) * Config.Parade.sell
end

function Economy.variantKey(size: number, mutation: number): string
	return `{size}_{mutation}`
end

function Economy.spots(profile: Types.Profile, extra: number): number
	return Economy.upgradeValue("cars", profile.cars) + extra
end

--- Mete un coche en la pista si mejora lo que hay. Devuelve si se queda y, si ha
--- desplazado a otro, cuál. La pista queda ordenada de mejor a peor.
function Economy.placeCar(garage: { Types.Car }, car: Types.Car, spots: number): (boolean, Types.Car?)
	local value = Economy.carValue(car)
	local at = #garage + 1
	for index, other in garage do
		if value > Economy.carValue(other) then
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
		total += LapSim.average(Economy.carValue(car), profile.gates, #profile.garage)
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
