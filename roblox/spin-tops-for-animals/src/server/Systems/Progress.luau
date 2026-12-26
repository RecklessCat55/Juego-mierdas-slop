--!strict
--[[
	Progreso del jugador: ingresos, mejoras, peonzas, renacer, ventajas y álbum.
	Es el único sistema que toca esos campos del perfil. El resto le pide cosas.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bulk = require(Shared.Kit.Bulk)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Net = require(Shared.Kit.Net)
local Pen = require(Shared.Util.Pen)
local Species = require(Shared.Species)
local Tops = require(Shared.Tops)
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

local Herd = require(script.Parent.Herd)
local Plots = require(script.Parent.Plots)

local Progress = {}

--- Paga lo que haya en el aire antes de reiniciar (lo rellena Runs).
Progress.settle = function(_player: Player) end

local income: { [Player]: number } = {}
--- tiradas automáticas desde la última zona abierta, y segundos para la siguiente compra
local autoRuns: { [Player]: number } = {}
local autoWait: { [Player]: number } = {}
--- cuándo se avisó por última vez de una venta por casita llena
local soldToldAt: { [Player]: number } = {}
--- segundos sin repetir ese aviso
local SOLD_QUIET = 60

local function profileOf(player: Player): Types.Profile?
	return Data.get(player) :: Types.Profile?
end

local function extraSlots(player: Player): number
	return if Market.owns(player, "pens") then 6 else 0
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

--- Recalcula ingresos y publica todo lo que dependa del corral.
function Progress.refresh(player: Player)
	local data = profileOf(player)
	if not data then
		return
	end
	local value = Economy.baseIncome(data) * LiveConfig.number("cash_mult")
	income[player] = value
	Rewards.publish(player)
	Pub.set(player, "cps", value * Boosts.multiplier(player, "cash"))
	Pub.set(player, "slots", Economy.slots(data, extraSlots(player)))
	leaderstat(player, "💵/s", Fmt.short(value))
	leaderstat(player, "Rebirths", tostring(data.rebirths))
end

local function publish(player: Player, data: Types.Profile)
	Pub.set(player, "up", { power = data.power, spin = data.spin, magnet = data.magnet, pen = data.pen })
	Pub.set(player, "top", data.top)
	Pub.set(player, "tops", data.tops)
	Pub.set(player, "zone", data.zone)
	Pub.set(player, "wall", data.wall)
	Pub.set(player, "start", data.start)
	Pub.set(player, "index", data.index)
	Pub.set(player, "indexZones", data.indexZones)
	Pub.set(player, "perks", data.perks)
	Pub.set(player, "rebirths", data.rebirths)
	Pub.set(player, "nyxWins", data.nyxWins)
	Pub.set(player, "auto", data.auto)
	Pub.set(player, "autoBuy", data.autoBuy)
	Pub.set(player, "step", data.step)
	Pub.set(player, "launches", data.stats.launches or 0)
	Pub.set(player, "pets", data.pets)
	Pub.set(player, "lodge", data.lodge)
	Plots.publishPets(player, data.pets)
	Progress.refresh(player)
end

local function publishPen(player: Player, data: Types.Profile)
	Pub.set(player, "pets", data.pets)
	Plots.publishPets(player, data.pets)
end

--- Ha cambiado algo de un animal sin moverlo (una victoria de duelo): se vuelve a mandar.
function Progress.touchPets(player: Player)
	local data = profileOf(player)
	if data then
		publishPen(player, data)
		Pub.set(player, "lodge", data.lodge)
	end
end

--- Lo que multiplica el dinero de un animal ahora mismo (al cazarlo o venderlo).
local function cashBoost(player: Player, data: Types.Profile): number
	return Economy.cashMultiplier(data) * Boosts.multiplier(player, "cash") * LiveConfig.number("cash_mult")
end

local function slotsOf(player: Player, data: Types.Profile): number
	return Economy.slots(data, extraSlots(player))
end

--- Avisos de la casita: cuando casi se llena y cuando se llena.
local function lodgeNotice(player: Player, data: Types.Profile, before: number)
	local after = #data.lodge
	local full, warn = Config.Pen.lodge, Config.Pen.warn
	if before < full and after >= full then
		Net.send(player, "Toast", "lodge_full", "bad")
	elseif before < warn and after >= warn then
		Net.send(player, "Toast", "lodge_warn", "info", { n = after, max = full })
	end
end

--- A la casita quien pierde su sitio. Devuelve el que se vende porque no cabe.
local function stash(player: Player, data: Types.Profile, pet: Types.Pet): Types.Pet?
	local before = #data.lodge
	local sold = Pen.toLodge(data.pets, data.lodge, pet, Config.Pen.lodge)
	if sold ~= pet then
		Pub.set(player, "lodge", data.lodge)
	end
	lodgeNotice(player, data, before)
	if sold and os.clock() - (soldToldAt[player] or -SOLD_QUIET) >= SOLD_QUIET then
		soldToldAt[player] = os.clock()
		Net.send(player, "Toast", "lodge_sold", "info")
	end
	return sold
end

function Progress.income(player: Player): number
	return income[player] or 0
end

--- Estadísticas de la próxima tirada, con pases y potenciadores.
function Progress.runStats(player: Player): Types.RunStats?
	local data = profileOf(player)
	if not data then
		return nil
	end
	local stats = Economy.stats(data, Boosts.multiplier(player, "power") * LiveConfig.number("power_mult"))
	if Market.owns(player, "fast") then
		stats.speed *= 1.6
	end
	if (data.stats.launches or 0) < Config.Run.rookieRuns then
		stats.magnet = math.max(stats.magnet, Config.Run.rookieMagnet)
	end
	if (data.stats.launches or 0) < Config.Run.guideRuns then
		stats.guide = true
	end
	-- el primer volador de cada cual cae de un toque
	stats.firstFlyer = (data.stats.flyers or 0) == 0
	-- el especial llega con la segunda peonza y el último tirón, a la 6.ª tirada
	local tops = 0
	for _ in data.tops do
		tops += 1
	end
	stats.special = tops >= Config.Special.tops
	stats.pull = (data.stats.launches or 0) >= Config.Pull.after
	return stats
end

--- Apunta una variante en el álbum. Devuelve true si la especie es nueva.
local function discover(player: Player, data: Types.Profile, pet: Types.Pet): boolean
	local seen = data.index[pet.s]
	local isNew = seen == nil
	if not seen then
		seen = {}
		data.index[pet.s] = seen
	end
	local key = Economy.variantKey(pet.z, pet.m)
	if seen[key] then
		return false
	end
	seen[key] = true
	Pub.set(player, "index", data.index)
	if isNew then
		Stats.add(player, "found", 1)
		Wallet.add(player, "gems", Config.Index.gemsPerSpecies, "Index")
		local zone = Species.byId[pet.s].zone
		local complete = true
		for _, species in Species.byZone[zone] do
			if species.rarity ~= "Secret" and not data.index[species.id] then
				complete = false
			end
		end
		if complete and not data.indexZones[tostring(zone)] then
			data.indexZones[tostring(zone)] = true
			Pub.set(player, "indexZones", data.indexZones)
			Rewards.grant(player, { kind = "gems", n = Config.Index.gemsPerZone }, "IndexZone")
		end
	end
	return isNew
end

--- Un animal vencido: al corral si mejora lo que hay; si no, se vende. Quien pierde
--- su sitio va a la casita. Devuelve (se queda, dinero ganado, especie nueva).
--- `mult` multiplica el dinero que paga esta caída.
function Progress.addPet(player: Player, pet: Types.Pet, combo: number, mult: number?): (boolean, number, boolean)
	local data = profileOf(player)
	if not data then
		return false, 0, false
	end
	data.petSeq += 1
	pet.id, pet.fav = data.petSeq, nil
	local boost = cashBoost(player, data)
	local worth = Economy.petIncome(pet) * boost
	local cash = if combo > 0 then Economy.bounty(worth, combo, data.perks.bounty) else 0
	local isNew = discover(player, data, pet)
	local stays, out = Economy.placePet(data.pets, pet, slotsOf(player, data))
	local sold: Types.Pet? = nil
	if not stays then
		sold = pet
	elseif out then
		sold = stash(player, data, out)
	end
	if sold then
		cash += Economy.sellValue(Economy.petIncome(sold) * boost)
	end
	cash = math.floor(cash * (mult or 1))
	Wallet.add(player, "cash", cash, "Animals")
	if stays then
		publishPen(player, data)
	end
	if stays or isNew then
		Progress.refresh(player)
	end
	return stays, cash, isNew
end

-- ──────────────────── El corral (docs/CORRAL.md) ────────────────────
-- Nada de esto espera a nadie: dos peticiones seguidas nunca ven el mismo animal a medias.

--- Busca un animal por su número SÓLO en este perfil: (lista, sitio).
local function locate(data: Types.Profile, id: number): ({ Types.Pet }?, number)
	for _, list in { data.pets, data.lodge } do
		local at = Pen.find(list, id)
		if at then
			return list, at
		end
	end
	return nil, 0
end

--- De la casita al corral. Con el corral lleno, el peor sin fijar le cambia el sitio.
local function bring(player: Player, data: Types.Profile, at: number): boolean
	local pet = data.lodge[at]
	if not Pen.awake(pet, data.zone) then
		return false
	end
	local out: Types.Pet? = nil
	if #data.pets >= slotsOf(player, data) then
		local worst = Economy.worstFree(data.pets)
		if not worst then
			return false
		end
		out = table.remove(data.pets, worst)
	end
	table.remove(data.lodge, at)
	if out then
		table.insert(data.lodge, out)
	end
	Economy.insertPet(data.pets, pet)
	Pub.set(player, "lodge", data.lodge)
	return true
end

local function favPet(player: Player, id: number, on: boolean)
	local data = profileOf(player)
	if not data then
		return
	end
	local list, at = locate(data, id)
	if not list then
		return
	end
	local pet = list[at]
	if (pet.fav == true) == on then
		return
	end
	if on then
		if Pen.favCount(data.pets) >= Economy.favLimit(data.rebirths, slotsOf(player, data)) then
			return
		end
		-- un fijado vive en el corral
		if list == data.lodge and not bring(player, data, at) then
			return
		end
		pet.fav = true
	else
		pet.fav = nil
	end
	publishPen(player, data)
	Progress.refresh(player)
end

local function movePet(player: Player, id: number, to: string)
	local data = profileOf(player)
	if not data then
		return
	end
	local list, at = locate(data, id)
	if to == "pen" then
		if list ~= data.lodge or not bring(player, data, at) then
			return
		end
	else
		if list ~= data.pets or data.pets[at].fav then
			return
		end
		-- a mano no se vende a nadie para hacer sitio
		if #data.lodge >= Config.Pen.lodge then
			Net.send(player, "Toast", "lodge_full", "bad")
			return
		end
		local before = #data.lodge
		table.insert(data.lodge, table.remove(data.pets, at) :: Types.Pet)
		Pub.set(player, "lodge", data.lodge)
		lodgeNotice(player, data, before)
	end
	publishPen(player, data)
	Progress.refresh(player)
end

local function sellPet(player: Player, id: number)
	local data = profileOf(player)
	if not data then
		return
	end
	local list, at = locate(data, id)
	if not list or list[at].fav then
		return
	end
	-- primero sale de la lista: el mismo número ya no se puede volver a cobrar
	local pet = table.remove(list, at) :: Types.Pet
	local cash = math.floor(Economy.sellValue(Economy.petIncome(pet) * cashBoost(player, data)))
	Wallet.add(player, "cash", cash, "Animals")
	if list == data.pets then
		publishPen(player, data)
		Progress.refresh(player)
	else
		Pub.set(player, "lodge", data.lodge)
	end
end

function Progress.openZone(player: Player, zone: number, wall: number)
	local data = profileOf(player)
	if not data then
		return
	end
	if zone > data.zone then
		data.zone = zone
		-- muro abierto: el automático va a verlo
		autoRuns[player] = nil
		Stats.max(player, "bestZone", zone)
		Pub.set(player, "zone", zone)
		Analytics.event(player, "Zone_" .. zone)
	end
	data.wall = wall
	Pub.set(player, "wall", wall)
end

local function buyUpgrade(player: Player, kind: string, many: boolean)
	local data: any = profileOf(player)
	if not data then
		return
	end
	local cash = Wallet.balance(player, "cash")
	local level, bought, total = Bulk.plan(data[kind], Economy.upgradeMax(kind), cash, function(at: number): number
		return Economy.upgradeCost(kind, at)
	end, nil, if many then nil else 1)
	if bought == 0 or not Wallet.spend(player, "cash", total, "Upgrade", kind) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	data[kind] = level
	Stats.add(player, "upgrades", bought)
	Pub.set(player, "up", { power = data.power, spin = data.spin, magnet = data.magnet, pen = data.pen })
	if kind == "pen" then
		Progress.refresh(player)
	end
end

function Progress.giveTop(player: Player, id: string)
	local data = profileOf(player)
	if not data or not Tops.byId[id] or data.tops[id] then
		return
	end
	data.tops[id] = true
	-- se equipa sola si pega más fuerte que la actual
	if Tops.byId[id].power >= (Tops.byId[data.top] or Tops.byId.wood).power then
		data.top = id
		Pub.set(player, "top", id)
	end
	Pub.set(player, "tops", data.tops)
	Progress.refresh(player)
end

local function buyTop(player: Player, id: string)
	local data = profileOf(player)
	local top = Tops.byId[id]
	if not data or not top or top.how or data.tops[id] or top.zone > data.zone then
		return
	end
	if not Wallet.spend(player, "cash", top.price, "Top", id) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	Progress.giveTop(player, id)
	Net.send(player, "Reward", "top", nil, id, "Shop")
	Analytics.event(player, "Top_" .. id)
end

local function equipTop(player: Player, id: string)
	local data = profileOf(player)
	if data and data.tops[id] and Tops.byId[id] then
		data.top = id
		Pub.set(player, "top", id)
		Progress.refresh(player)
	end
end

--- Zona 0 = ir a casa (no cambia la zona de lanzamiento).
local function setStart(player: Player, zone: number)
	local data = profileOf(player)
	if not data or zone > data.zone then
		return
	end
	if zone > 0 then
		data.start = zone
		Pub.set(player, "start", zone)
		Herd.setZone(player, zone)
	end
	Plots.place(player, zone)
end

--- Antes de cada tirada automática: elige la zona (Economy.autoStart).
function Progress.autoStart(player: Player)
	local data = profileOf(player)
	if not data then
		return
	end
	local count = (autoRuns[player] or 0) + 1
	autoRuns[player] = count
	local zone = Economy.autoStart(Economy.stats(data, 1).power, data.zone, count)
	if zone ~= data.start then
		setStart(player, zone)
	end
end

--- La compra del automático: por el mismo camino que un toque, y sólo con dinero.
local function autoBuy(player: Player)
	local data = profileOf(player)
	if not data or not data.auto or not data.autoBuy then
		autoWait[player] = nil
		return
	end
	local wait = (autoWait[player] or Config.Auto.every) - 1
	if wait <= 0 then
		wait = Config.Auto.every
		local kind, id = Economy.autoBuy(data, Wallet.balance(player, "cash"))
		if kind == "top" and id then
			buyTop(player, id)
		elseif kind then
			buyUpgrade(player, kind, false)
			Net.send(player, "Bought", kind)
		end
	end
	autoWait[player] = wait
end

local function setAutoBuy(player: Player, on: boolean)
	local data = profileOf(player)
	if data then
		data.autoBuy = on
		Pub.set(player, "autoBuy", on)
	end
end

local function rebirth(player: Player)
	local data = profileOf(player)
	if not data or data.rebirths >= Config.Rebirth.max then
		return
	end
	if data.zone < Economy.rebirthZone(data.rebirths) then
		return
	end
	if not Wallet.canAfford(player, "cash", Economy.rebirthCost(data.rebirths)) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	-- una tirada a medias devolvería después la zona antigua
	Progress.settle(player)
	data.rebirths += 1
	Wallet.set(player, "cash", 0)
	data.power, data.spin, data.magnet, data.pen = 0, 0, 0, 0
	data.zone, data.start, data.wall = 1, 1, Economy.wallHp(1)
	-- nadie se pierde al renacer: quien no se queda duerme en la casita, aunque rebose
	local stay, leave = Pen.split(data.pets, Config.Rebirth.keep)
	local before = #data.lodge
	table.clear(data.pets)
	table.move(stay, 1, #stay, 1, data.pets)
	table.move(leave, 1, #leave, before + 1, data.lodge)
	lodgeNotice(player, data, before)
	Herd.setZone(player, 1)
	Plots.place(player, 1)
	publish(player, data)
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
	if data and (not on or (data.stats.launches or 0) >= Config.Run.autoAfter) then
		data.auto = on
		Pub.set(player, "auto", on)
	end
end

local STEP_NAMES = { "Launch", "Knock", "Upgrade", "Upgrade3", "Wall", "Top", "Zone2", "Quest", "Done" }

local function setStep(player: Player, step: number)
	local data = profileOf(player)
	if data and step > data.step then
		data.step = step
		Pub.set(player, "step", step)
		Analytics.step(player, step, STEP_NAMES[step] or `Step{step}`)
	end
end

local function onLoad(player: Player, raw: any, isNew: boolean)
	local data = raw :: Types.Profile
	-- datos de versiones anteriores del catálogo: fuera lo que ya no exista
	for _, list in { data.pets, data.lodge } do
		for slot = #list, 1, -1 do
			if not Species.byId[list[slot].s] then
				table.remove(list, slot)
			end
		end
	end
	data.petSeq = Pen.repair(data.pets, data.lodge, data.petSeq)
	if not Tops.byId[data.top] then
		data.top = "wood"
	end
	data.tops.wood = true
	if data.wall <= 0 then
		data.wall = Economy.wallHp(data.zone)
	end
	data.start = math.clamp(data.start, 1, data.zone)
	Herd.setZone(player, data.start)
	publish(player, data)
	if not isNew and data.lastSeen > 0 then
		local away = os.time() - data.lastSeen
		if away >= Config.Offline.minimumSeconds then
			local amount = math.floor(Economy.offline(data, away))
			if amount > 0 then
				Wallet.add(player, "cash", amount, "Offline")
				Pub.set(player, "offline", { amount = amount, seconds = away })
			end
		end
	end
end

function Progress.init()
	Rewards.setIncome(Progress.income)
	Boosts.define("x2cash", { stat = "cash", mult = 2 })
	Boosts.define("x2power", { stat = "power", mult = 2 })
	Boosts.define("party", { stat = "cash", mult = 2 })
	Boosts.provide("cash", function(player: Player): number
		return (if Market.owns(player, "x2cash") then 2 else 1) * (if Market.owns(player, "vip") then 1.2 else 1)
	end)
	Boosts.provide("power", function(player: Player): number
		return if Market.owns(player, "x2power") then 2 else 1
	end)
	Boosts.onChange(Progress.refresh)
	Market.PassGranted:Connect(Progress.refresh)
	Rewards.register("top", function(player, reward)
		Progress.giveTop(player, reward.id or "wood")
		return nil
	end)
	--- id = especie/tamaño/mutación
	Rewards.register("pet", function(player, reward)
		local parts = string.split(reward.id or "", "/")
		local pet: Types.Pet = { s = parts[1], z = tonumber(parts[2]) or 1, m = tonumber(parts[3]) or 1 }
		if Species.byId[pet.s] then
			Progress.addPet(player, pet, 0)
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
	Net.handle("PetFav", favPet)
	Net.handle("PetMove", movePet)
	Net.handle("PetSell", sellPet)
	Net.handle("Upgrade", buyUpgrade)
	Net.handle("BuyTop", buyTop)
	Net.handle("EquipTop", equipTop)
	Net.handle("SetStart", setStart)
	Net.handle("Rebirth", rebirth)
	Net.handle("BuyPerk", buyPerk)
	Net.handle("SetAuto", setAuto)
	Net.handle("SetAutoBuy", setAutoBuy)
	Net.handle("Step", setStep)
end

function Progress.start()
	Players.PlayerRemoving:Connect(function(player)
		income[player] = nil
		autoRuns[player] = nil
		autoWait[player] = nil
		soldToldAt[player] = nil
	end)
	-- cobro una vez por segundo; el cliente anima el contador entre medias
	while true do
		task.wait(1)
		for _, player in Data.players() do
			autoBuy(player)
			local value = income[player] or 0
			if value > 0 then
				Wallet.add(player, "cash", value * Boosts.multiplier(player, "cash"), "Income")
			end
		end
	end
end

return Progress
