--!strict
--[[
	El desfile: los coches que pasan por el centro y se pueden comprar. Hay uno solo de
	cada: quien lo paga primero se lo queda. Cada coche se elige para un jugador, por
	turnos, así siempre pasa algo que cada uno puede pagar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Net = require(Shared.Kit.Net)
local ParadeRules = require(Shared.Util.Parade)
local Rng = require(Shared.Kit.Rng)
local Room = require(Shared.Util.Room)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Data = require(Kit.Data)
local LiveConfig = require(Kit.LiveConfig)
local Stats = require(Kit.Stats)
local Wallet = require(Kit.Wallet)

local Plots = require(script.Parent.Plots)
local Progress = require(script.Parent.Progress)

local Parade = {}

local SHOUT_RARITY = 4
--- lo que tarda en cruzar la cinta, con medio segundo de cortesía para quien pulsa al final
local LIFE = Config.World.beltLength / Config.Parade.speed + 0.5

local offers: { [number]: Types.Offer } = {}
local lastId = 0
local turn = 0
local rng: Rng.Rng

local function clock(): number
	return workspace:GetServerTimeNow()
end

local function row(offer: Types.Offer): { number }
	return { offer.id, offer.car, offer.size, offer.mutation, offer.price, offer.born }
end

local function create(car: number, size: number, mutation: number, born: number): Types.Offer
	lastId += 1
	local offer: Types.Offer = {
		id = lastId,
		car = car,
		size = size,
		mutation = mutation,
		price = Economy.carPrice(car, size, mutation),
		born = born,
	}
	offers[offer.id] = offer
	return offer
end

--- Un coche concreto al principio de la cinta (órdenes de prueba).
function Parade.push(car: number, size: number, mutation: number)
	Net.sendAll("Offer", row(create(car, size, mutation, clock())))
end

local function roll(born: number): Types.Offer?
	local players = Data.players()
	if #players == 0 then
		return nil
	end
	-- mismo orden siempre: nadie se queda sin turno
	table.sort(players, function(a: Player, b: Player): boolean
		return a.UserId < b.UserId
	end)
	turn += 1
	local player = players[turn % #players + 1]
	local money = Wallet.balance(player, "cash") + Progress.income(player) * Config.Parade.reachSeconds
	local event = Room.at(born)
	local kind = if event then Room.byId[event.id] else nil
	local car, size, mutation = ParadeRules.roll(rng, {
		reach = ParadeRules.reach(money),
		eventChance = if kind then kind.chance else 0,
		eventMutation = if kind then Cars.mutationOf[kind.mutation] else 1,
		mutationMult = LiveConfig.number("mutation_mult"),
	})
	return create(car, size, mutation, born)
end

local function interval(): number
	return ParadeRules.interval(#Data.players()) / math.max(0.25, LiveConfig.number("parade_mult"))
end

--- Llena la cinta de golpe: el primero en entrar no la ve vacía.
local function fill(now: number)
	local gap = interval()
	local count = math.floor(Config.World.beltLength / Config.Parade.speed / gap)
	for i = count, 1, -1 do
		roll(now - i * gap)
	end
end

local function buy(player: Player, id: number)
	local offer = offers[id]
	local data = Data.get(player) :: Types.Profile?
	-- el barrido sólo pasa con cada coche nuevo: aquí se mira la hora de verdad
	if not offer or not data or clock() - offer.born > LIFE then
		return
	end
	local def = Cars.list[offer.car]
	if not Wallet.spend(player, "cash", Economy.salePrice(offer.price, data.perks.sale), "Car", def.id) then
		Net.send(player, "Toast", "no_cash", "bad")
		return
	end
	offers[id] = nil
	Net.sendAll("Sold", id, Plots.indexOf(player) or 0)
	local stays, cash, isNew = Progress.addCar(player, { c = def.id, z = offer.size, m = offer.mutation })
	Stats.add(player, "bought", 1)
	Net.send(player, "Bought", offer.car, offer.size, offer.mutation, stays, cash, isNew)
	local rarity = table.find(Cars.RARITIES, def.rarity) or 1
	if offer.size == #Cars.SIZES or rarity > SHOUT_RARITY or (isNew and rarity == SHOUT_RARITY) then
		Net.sendAll("Shout", player.DisplayName, offer.car, offer.size, offer.mutation)
	end
end

function Parade.init()
	rng = Rng.new(os.time() + math.floor(os.clock() * 1000))
	Net.handle("BuyCar", buy)
	Data.onLoad(80, function(player)
		if next(offers) == nil then
			fill(clock())
		end
		local rows: { { number } } = {}
		for _, offer in offers do
			table.insert(rows, row(offer))
		end
		Net.send(player, "Parade", rows)
	end)
end

function Parade.start()
	while true do
		task.wait(interval())
		local now = clock()
		for id, offer in offers do
			if now - offer.born > LIFE then
				offers[id] = nil
			end
		end
		local offer = roll(now)
		if offer then
			Net.sendAll("Offer", row(offer))
		end
	end
end

return Parade
