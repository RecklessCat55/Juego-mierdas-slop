--!strict
--[[
	Progreso del jugador: coches, puertas, mejoras, circuito, renacer, ventajas y álbum.
	Es el único sistema que cambia esos campos del perfil. El resto le pide cosas.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bulk = require(Shared.Kit.Bulk)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Gates = require(Shared.Gates)
local Goals = require(Shared.Goals)
local Net = require(Shared.Kit.Net)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Analytics = require(Kit.Analytics)
local Boosts = require(Kit.Boosts)
local Data = require(Kit.Data)
local LiveConfig = require(Kit.LiveConfig)
local Market = require(Kit.Market)
local Pub = require(Kit.Pub)
local Rewards = require(Kit.Rewards)
local Stats = require(Kit.Stats)
local Wallet = require(Kit.Wallet)

local Laps = require(script.Parent.Laps)
local Plots = require(script.Parent.Plots)

local Progress = {}

local income: { [Player]: number } = {}

local function profileOf(player: Player): Types.Profile?
	return Data.get(player) :: Types.Profile?
end

local function extraSpots(player: Player): number
	return if Market.owns(player, "spots") then 2 else 0
end

--- Valores de la lista de jugadores de Roblox (texto: las cifras no caben en un entero).
local function leaderstat(player: Player, name: string, value: string)
	local folder: Instance = player:FindFirstChild("leaderstats") or Instance.new("Folder")
	folder.Name = "leaderstats"
	local stat: Instance = folder:FindFirstChild(name) or Instance.new("StringValue")
	stat.Name = name
	if stat:IsA("StringValue") then
		stat.Value = value
	end
	stat.Parent = folder
	folder.Parent = player
end

--- Ha cambiado algo de la pista: recalcula lo que gana y lo publica.
function Progress.refresh(player: Player)
	local data = profileOf(player)
	if not data then
		return
	end
	local value = Economy.baseIncome(data) * LiveConfig.number("cash_mult")
	income[player] = value
	-- `base`: con lo que se pagan los premios por minutos
	Rewards.publish(player)
	Pub.set(player, "cps", value * Boosts.multiplier(player, "cash") * Boosts.multiplier(player, "speed"))
	Pub.set(player, "spots", Economy.spots(data, extraSpots(player)))
	Pub.set(player, "garage", data.garage)
	Pub.set(player, "gates", data.gates)
	Pub.set(player, "slots", Economy.gateSlots(data))
	Pub.set(player, "layout", data.layout)
	Pub.set(player, "up", { engine = data.engine, speed = data.speed, cars = data.cars })
	-- a qué nivel lleva la siguiente compra cuando no es el siguiente (ver Dash)
	Pub.set(player, "upNext", { cars = Economy.nextCarsLevel(data, extraSpots(player)) })
	leaderstat(player, "💵/s", Fmt.short(value))
	leaderstat(player, "Rebirths", tostring(data.rebirths))
	Plots.publish(player, data)
	Laps.refresh(player)
end

local function publish(player: Player, data: Types.Profile)
	Pub.set(player, "index", data.index)
	Pub.set(player, "indexRarities", data.indexRarities)
	Pub.set(player, "perks", data.perks)
	Pub.set(player, "rebirths", data.rebirths)
	Pub.set(player, "nyxWins", data.nyxWins)
	Pub.set(player, "best", data.best)
	Pub.set(player, "auto", data.auto)
	Pub.set(player, "step", data.step)
	Pub.set(player, "turbos", data.stats.turbos or 0)
	Progress.refresh(player)
end

--- Lo que gana por segundo sin tocar nada (sin potenciadores temporales).
function Progress.income(player: Player): number
	return income[player] or 0
end

-- ────────────────────────────── Coches ────────────────────────────

--- Apunta una variante en el álbum. Devuelve true si el modelo es nuevo.
local function discover(player: Player, data: Types.Profile, car: Types.Car): boolean
	local seen = data.index[car.c]
	local isNew = seen == nil
	if not seen then
		seen = {}
		data.index[car.c] = seen
	end
	local key = Economy.variantKey(car.z, car.m)
	if seen[key] then
		return false
	end
	seen[key] = true
	Pub.set(player, "index", data.index)
	if isNew then
		Stats.add(player, "found", 1)
		Wallet.add(player, "gems", Config.Index.gemsPerCar, "Index")
		local rarity = Cars.byId[car.c].rarity
		local complete = true
		for _, other in Cars.byRarity[rarity] do
			if not Cars.SPECIAL[other.id] and not data.index[other.id] then
				complete = false
			end
		end
		if complete and not data.indexRarities[rarity] then
			data.indexRarities[rarity] = true
			Pub.set(player, "indexRarities", data.indexRarities)
			Rewards.grant(player, { kind = "gems", n = Config.Index.gemsPerRarity }, "IndexRarity")
		end
	end
	return isNew
end

--- Un coche nuevo: a la pista si mejora lo que hay; el que sobra se vende.
--- Devuelve (se queda, dinero de la venta, modelo nuevo en el álbum).
function Progress.addCar(player: Player, car: Types.Car): (boolean, number, boolean)
	local data = profileOf(player)
	if not data then
		return false, 0, false
	end
	local isNew = discover(player, data, car)
	if car.z > 1 then
		Stats.add(player, "bigs", 1)
	end
	if car.m > 1 then
		Stats.add(player, "mutants", 1)
	end
	local stays, out = Economy.placeCar(data.garage, car, Economy.spots(data, extraSpots(player)))
	local sold = if stays then out else car
	local cash = 0
	if sold then
		cash = math.floor(Economy.sellValue(sold))
		Wallet.add(player, "cash", cash, "CarSale")
	end
	Progress.refresh(player)
	return stays, cash, isNew
end

-- ───────────────────────── Mejoras y puertas ──────────────────────

local function buyUpgrade(player: Player, kind: string, many: boolean)
	local data: any = profileOf(player)
	if not data then
		return
	end
	local max = Economy.upgradeMax(kind)
	-- al máximo no falta dinero: no hay nada que decir
	if data[kind] >= max then
		return
	end
	-- «Coches» salta de una compra a los sitios que hagan falta
	local needed = if kind == "cars" then Economy.nextCarsLevel(data, extraSpots(player)) else 0
	local level, bought, total = Bulk.plan(data[kind], max, Wallet.balance(player, "cash"), function(at: number): number
		return Economy.upgradeCost(kind, at, data.rebirths)
	end, function(at: number): number
		return math.max(at + 1, needed)
	end, if many then nil else 1)
	if bought == 0 or not Wallet.spend(player, "cash", total, "Upgrade", kind) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	data[kind] = level
	Stats.add(player, "upgrades", bought)
	Progress.refresh(player)
end

local function count(gates: { Types.Gate }, kind: string): number
	local total = 0
	for _, gate in gates do
		total += if gate.k == kind then 1 else 0
	end
	return total
end

local function addGate(player: Player, kind: string)
	local data = profileOf(player)
	local def = Gates.byId[kind]
	if not data or not def or def.rebirths > data.rebirths or #data.gates >= Economy.gateSlots(data) then
		return
	end
	if def.limit and count(data.gates, kind) >= def.limit then
		return
	end
	if not Wallet.spend(player, "cash", Economy.gateCost(kind, #data.gates, data.rebirths), "Gate", kind) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	-- la primera «×» se pone mal a propósito: la lección del juego es darle la vuelta
	local lesson = kind == "mult" and data.step < 5 and #data.gates == 1 and data.gates[1].k == "add"
	table.insert(data.gates, if lesson then 1 else #data.gates + 1, { k = kind, l = 1 })
	Stats.add(player, "gates", 1)
	Analytics.event(player, "Gate_" .. kind)
	Progress.refresh(player)
end

local function swapGates(player: Player, a: number, b: number)
	local data = profileOf(player)
	if not data or a == b or a > #data.gates or b > #data.gates then
		return
	end
	data.gates[a], data.gates[b] = data.gates[b], data.gates[a]
	Stats.add(player, "swaps", 1)
	Progress.refresh(player)
end

local function upGate(player: Player, slot: number, many: boolean)
	local data = profileOf(player)
	local gate = if data then data.gates[slot] else nil
	if not data or not gate or gate.l >= Config.Gates.maxLevel then
		return
	end
	local cash = Wallet.balance(player, "cash")
	local level, bought, total = Bulk.plan(gate.l, Config.Gates.maxLevel, cash, function(at: number): number
		return Economy.gateUpCost({ k = gate.k, l = at }, data.rebirths)
	end, nil, if many then nil else 1)
	if bought == 0 or not Wallet.spend(player, "cash", total, "GateLevel", gate.k) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	gate.l = level
	Stats.add(player, "gateups", bought)
	Progress.refresh(player)
end

--- Siempre queda al menos una puerta: una pista vacía no enseña nada.
local function sellGate(player: Player, slot: number)
	local data = profileOf(player)
	if not data or #data.gates <= 1 or slot > #data.gates then
		return
	end
	Wallet.add(player, "cash", Economy.gateRefund(data.gates, slot, data.rebirths), "GateSale")
	table.remove(data.gates, slot)
	Progress.refresh(player)
end

local function setLayout(player: Player, layout: number)
	local data = profileOf(player)
	if data and layout ~= data.layout and layout <= Economy.layouts(data.rebirths) then
		data.layout = layout
		Progress.refresh(player)
	end
end

-- ───────────────────────── Renacer y ventajas ─────────────────────

local function rebirth(player: Player)
	local data = profileOf(player)
	if not data or data.rebirths >= Config.Rebirth.max then
		return
	end
	-- las vueltas de antes se cobran antes: no pueden caer en la partida nueva
	Laps.settle(player)
	if not Wallet.canAfford(player, "cash", Economy.rebirthCost(data.rebirths)) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	data.rebirths += 1
	Wallet.set(player, "cash", 0)
	data.engine, data.speed = 0, 0
	data.gates = { { k = "add", l = 1 } }
	-- estrena circuito si le toca uno nuevo
	data.layout = Economy.layouts(data.rebirths)
	-- se quedan los mejores, con sitio para ellos
	data.cars = Economy.rebirthGarage(data.garage)
	publish(player, data)
	Plots.place(player)
	Stats.max(player, "rebirths", data.rebirths)
	Rewards.grant(player, { kind = "gems", n = Config.Rebirth.gems }, "Rebirth")
	Analytics.event(player, "Rebirth", data.rebirths)
	Data.save(player)
end

local function buyPerk(player: Player, kind: string)
	local data = profileOf(player)
	if not data then
		return
	end
	local perks: any = data.perks
	local level = perks[kind]
	if level >= (Config.Perks :: any)[kind].max then
		return
	end
	if not Wallet.spend(player, "gems", Economy.perkCost(kind, level), "Perk", kind) then
		Net.send(player, "Toast", "no_gems", "bad")
		return
	end
	perks[kind] = level + 1
	Pub.set(player, "perks", data.perks)
	Progress.refresh(player)
end

local function setAuto(player: Player, on: boolean)
	local data = profileOf(player)
	if data and (not on or (data.stats.turbos or 0) >= Config.Turbo.autoAfter) then
		data.auto = on
		Pub.set(player, "auto", on)
	end
end

local function setStep(player: Player, step: number)
	local data = profileOf(player)
	if data and step > data.step and step <= #Goals.steps then
		data.step = step
		Pub.set(player, "step", step)
		Analytics.step(player, step, Goals.steps[step])
	end
end

-- ────────────────────────────── Carga ─────────────────────────────

--- Datos de versiones anteriores del catálogo: fuera lo que ya no exista.
local function tidy(data: Types.Profile)
	local nyx = false
	for slot = #data.garage, 1, -1 do
		local car = data.garage[slot]
		local known = Cars.byId[car.c] and Cars.SIZES[car.z] and Cars.MUTATIONS[car.m]
		-- y el de Nyx, una sola vez
		if not known or (nyx and car.c == Cars.SPECIAL.nyx) then
			table.remove(data.garage, slot)
		else
			nyx = nyx or car.c == Cars.SPECIAL.nyx
		end
	end
	if #data.garage == 0 then
		data.garage[1] = { c = "woody", z = 1, m = 1 }
	end
	-- si cambian los valores del catálogo, la pista sigue de mejor a peor
	Economy.sortGarage(data.garage)
	data.cars = math.max(data.cars, Economy.minCarsLevel(data))
	for slot = #data.gates, 1, -1 do
		local gate = data.gates[slot]
		if not Gates.byId[gate.k] then
			table.remove(data.gates, slot)
		else
			gate.l = math.clamp(math.floor(gate.l), 1, Config.Gates.maxLevel)
		end
	end
	if #data.gates == 0 then
		data.gates[1] = { k = "add", l = 1 }
	end
	data.layout = math.clamp(data.layout, 1, Economy.layouts(data.rebirths))
end

local function onLoad(player: Player, raw: any, isNew: boolean)
	local data = raw :: Types.Profile
	tidy(data)
	publish(player, data)
	if not isNew and data.lastSeen > 0 then
		local gone = os.time() - data.lastSeen
		if gone >= Config.Offline.minimumSeconds then
			local amount = math.floor(Economy.offline(data, gone))
			if amount > 0 then
				Wallet.add(player, "cash", amount, "Offline")
				Pub.set(player, "offline", { amount = amount, seconds = gone })
			end
		end
	end
end

function Progress.init()
	Rewards.setIncome(Progress.income)
	Boosts.define("x2cash", { stat = "cash", mult = 2 })
	Boosts.define("party", { stat = "cash", mult = 2 })
	Boosts.define("rush", { stat = "speed", mult = 1.5 })
	Boosts.provide("cash", function(player: Player): number
		return (if Market.owns(player, "x2cash") then 2 else 1) * (if Market.owns(player, "vip") then 1.2 else 1)
	end)
	Boosts.provide("speed", function(player: Player): number
		return if Market.owns(player, "fast") then 1.4 else 1
	end)
	Boosts.onChange(Progress.refresh)
	Market.PassGranted:Connect(Progress.refresh)
	--- id = modelo/tamaño/acabado
	Rewards.register("car", function(player, reward)
		local parts = string.split(reward.id or "", "/")
		local car = { c = parts[1], z = tonumber(parts[2]) or 1, m = tonumber(parts[3]) or 1 }
		if Cars.byId[car.c] and Cars.SIZES[car.z] and Cars.MUTATIONS[car.m] then
			Progress.addCar(player, car)
		end
		return nil
	end)
	Rewards.register("server", function(player, reward)
		Boosts.giveServer(reward.id or "party", reward.n or 900)
		Net.sendAll("Toast", "party_on", "gold", { who = player.DisplayName })
		return reward.n
	end)
	Data.onLoad(50, onLoad)
	-- aviso escrito en Creator Dashboard → Configs («event_message»), sin publicar nada
	Data.onLoad(90, function(player)
		local message = LiveConfig.get("event_message")
		if type(message) == "string" and message ~= "" then
			Net.send(player, "Toast", message, "epic")
		end
	end)
	Net.handle("Upgrade", buyUpgrade)
	Net.handle("AddGate", addGate)
	Net.handle("SwapGates", swapGates)
	Net.handle("UpGate", upGate)
	Net.handle("SellGate", sellGate)
	Net.handle("SetLayout", setLayout)
	Net.handle("Rebirth", rebirth)
	Net.handle("BuyPerk", buyPerk)
	Net.handle("SetAuto", setAuto)
	Net.handle("Step", setStep)
	Net.handle("GoHome", Plots.place)
end

function Progress.start()
	Players.PlayerRemoving:Connect(function(player)
		income[player] = nil
	end)
end

return Progress
