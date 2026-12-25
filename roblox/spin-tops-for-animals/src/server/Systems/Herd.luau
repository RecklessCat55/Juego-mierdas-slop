--!strict
--[[
	El rebaño: qué animales hay en cada zona, con cuánta vida. Es la única verdad;
	los clientes sólo los dibujan. Un animal son 8 números, no un modelo.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Herding = require(Shared.Util.Herding)
local Net = require(Shared.Kit.Net)
local Rng = require(Shared.Kit.Rng)
local Sky = require(Shared.Util.Sky)
local Species = require(Shared.Species)
local Types = require(Shared.Types)

local LiveConfig = require(script.Parent.Parent.Kit.LiveConfig)
local Pub = require(script.Parent.Parent.Kit.Pub)

local Herd = {}

Herd.animals = {} :: { [number]: Types.Animal }

local rng = Rng.new(os.time() + math.random(1, 1e6))
local nextId = 0
--- los de cada zona, por orden de id (lo que recorre el simulador)
local byZone: { { Types.Animal } } = {}
for zone = 1, Config.World.zones do
	byZone[zone] = {}
end
--- reposiciones ya programadas: cuentan como presentes para no adelantarlas
local coming: { [number]: number } = {}
local lastHurt: { [number]: number } = {}
--- zona en la que está jugando cada uno (para poblar más donde hay más gente)
local zoneOf: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

--- Fila compacta para la red.
local function row(a: Types.Animal): { number }
	local fields = { a.id, a.zone, a.species, a.size, a.mutation, a.seed, a.hp, a.maxHp }
	-- sólo si el caparazón está tocado
	if a.shell then
		table.insert(fields, a.shell)
	end
	return fields
end

--- Vivos de una zona, en orden estable.
function Herd.inZone(zone: number): { Types.Animal }
	return byZone[zone] or {}
end

local function wanted(zone: number): number
	local a = Config.Animals
	local extra = -1
	for _, where in zoneOf do
		if where == zone then
			extra += 1
		end
	end
	return math.min(a.maxPerZone, a.perZone + a.perExtraPlayer * math.max(0, extra))
end

local function hasStar(zone: number): boolean
	for _, a in byZone[zone] do
		local rarity = Species.list[a.species].rarity
		if rarity ~= "Common" and rarity ~= "Rare" then
			return true
		end
	end
	return false
end

--- Crea un animal concreto (lo usan la aparición normal y las pruebas).
function Herd.create(zone: number, species: number, size: number, mutation: number): Types.Animal
	nextId += 1
	local hp = Economy.animalHp(species, size, mutation, zone)
	local seats: { number } = {}
	for index, other in byZone[zone] do
		seats[index] = other.seed
	end
	local animal: Types.Animal = {
		id = nextId,
		zone = zone,
		species = species,
		size = size,
		mutation = mutation,
		seed = Herding.seat(rng, seats, size),
		hp = hp,
		maxHp = hp,
	}
	Herd.animals[nextId] = animal
	table.insert(byZone[zone], animal)
	Net.sendAll("Spawn", row(animal))
	return animal
end

local function spawnIn(zone: number)
	local weather = Sky.at(now())
	local kind = if weather then Sky.byId[weather.id] else nil
	local species, size, mutation = Herding.roll(rng, zone, {
		weatherChance = if kind then kind.chance else 0,
		weatherMutation = if kind then Species.MUTATION_INDEX[kind.mutation] else 1,
		needsStar = not hasStar(zone),
		mutationMult = LiveConfig.number("mutation_mult"),
	})
	Herd.create(zone, species, size, mutation)
end

function Herd.snapshot(): { { number } }
	local rows: { { number } } = {}
	for _, animal in Herd.animals do
		table.insert(rows, row(animal))
	end
	return rows
end

--- Aplica el daño de una tirada. Los vencidos salen del rebaño ya; los clientes
--- los hacen caer cuando la peonza llega a ellos.
function Herd.hurt(id: number, amount: number): Types.Animal?
	local animal = Herd.animals[id]
	if not animal then
		return nil
	end
	animal.hp = math.max(0, animal.hp - amount)
	lastHurt[id] = os.clock()
	if animal.hp > 0 then
		return nil
	end
	Herd.animals[id] = nil
	lastHurt[id] = nil
	table.remove(byZone[animal.zone], table.find(byZone[animal.zone], animal))
	Herding.forget(animal.seed, animal.zone)
	return animal
end

--- Repone un animal en la zona pasado un tiempo.
function Herd.refillAfter(zone: number, seconds: number)
	coming[zone] = (coming[zone] or 0) + 1
	task.delay(seconds, function()
		coming[zone] -= 1
		if #byZone[zone] < wanted(zone) then
			spawnIn(zone)
		end
	end)
end

function Herd.setZone(player: Player, zone: number)
	zoneOf[player] = zone
	-- si ha llegado más gente, más animales
	for _ = #byZone[zone] + (coming[zone] or 0) + 1, wanted(zone) do
		spawnIn(zone)
	end
end

function Herd.mutate(id: number, mutation: number)
	local animal = Herd.animals[id]
	if not animal or animal.mutation ~= 1 then
		return
	end
	local fraction = animal.hp / animal.maxHp
	animal.mutation = mutation
	animal.maxHp = Economy.animalHp(animal.species, animal.size, mutation, animal.zone)
	animal.hp = math.ceil(animal.maxHp * fraction)
	Net.sendAll("Mutate", id, mutation, animal.hp, animal.maxHp)
end

--- El cielo toca a un animal normal de cada zona con jugadores.
local function strikeFromSky()
	local weather = Sky.at(now())
	if not weather then
		return
	end
	local mutation = Species.MUTATION_INDEX[Sky.byId[weather.id].mutation]
	local done: { [number]: boolean } = {}
	for _, zone in zoneOf do
		if not done[zone] then
			done[zone] = true
			local options: { number } = {}
			for id, animal in Herd.animals do
				if animal.zone == zone and animal.mutation == 1 then
					table.insert(options, id)
				end
			end
			if #options > 0 then
				table.sort(options)
				Herd.mutate(rng:pick(options), mutation)
			end
		end
	end
end

local function regenerate()
	local healed: { number } = {}
	local clock = os.clock()
	for id, at in lastHurt do
		if clock - at >= Config.Animals.regenAfter then
			lastHurt[id] = nil
			local animal = Herd.animals[id]
			if animal then
				animal.hp = animal.maxHp
				animal.shell = nil
				table.insert(healed, id)
			end
		end
	end
	if #healed > 0 then
		Net.sendAll("Heal", healed)
	end
end

function Herd.init()
	Pub.onReady(function(player: Player)
		Net.send(player, "Herd", Herd.snapshot())
	end)
end

function Herd.start()
	for zone = 1, Config.World.zones do
		for _ = 1, Config.Animals.perZone do
			spawnIn(zone)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		zoneOf[player] = nil
	end)
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(3)
			ticks += 1
			regenerate()
			if ticks % 2 == 0 then
				strikeFromSky()
			end
		end
	end)
end

return Herd
