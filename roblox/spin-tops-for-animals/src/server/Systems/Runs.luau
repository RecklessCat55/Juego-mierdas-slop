--!strict
--[[
	Lanzamientos. El cliente sólo dice «lanzo con esta fuerza y apuntando a esto»;
	el servidor calcula la tirada entera, la difunde y va pagando cada animal
	cuando la peonza llega a él. Si el jugador se va a mitad, se le paga todo.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Net = require(Shared.Kit.Net)
local Rng = require(Shared.Kit.Rng)
local RunSim = require(Shared.Util.RunSim)
local Species = require(Shared.Species)
local Timeline = require(Shared.Util.Timeline)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Data = require(Kit.Data)
local Pub = require(Kit.Pub)
local Stats = require(Kit.Stats)

local Herd = require(script.Parent.Herd)
local Nyx = require(script.Parent.Nyx)
local Progress = require(script.Parent.Progress)

local Runs = {}

--- Pago pendiente de una tirada en curso
type Due = { t: number, pay: () -> () }

local busyUntil: { [Player]: number } = {}
local pending: { [Player]: { Due } } = {}
local rng = Rng.new(os.time() * 31 + math.random(1, 1e6))

local function payAll(player: Player)
	local list = pending[player]
	pending[player] = nil
	if list then
		for _, due in list do
			due.pay()
		end
	end
end

local function catch(player: Player, animal: Types.Animal, combo: number)
	local species = Species.list[animal.species]
	local pet: Types.Pet = { s = species.id, z = animal.size, m = animal.mutation }
	local kept, cash, isNew = Progress.addPet(player, pet, combo)
	Stats.add(player, "knocks", 1)
	if animal.size > 1 then
		Stats.add(player, "bigs", 1)
	end
	if animal.mutation > 1 then
		Stats.add(player, "mutants", 1)
	end
	if species.rarity ~= "Common" and species.rarity ~= "Rare" then
		Stats.add(player, "epics", 1)
	end
	Net.send(player, "Catch", animal.species, animal.size, animal.mutation, kept, cash, isNew, combo)
	-- las rarezas grandes se anuncian a todo el servidor
	if species.rarity == "Secret" or animal.size == 4 or (species.rarity == "Legendary" and animal.mutation >= 5) then
		Net.sendAll("Shout", player.DisplayName, species.id, animal.size, animal.mutation)
	end
end

--- Lanza para un jugador. Devuelve false si todavía tiene la peonza en juego.
function Runs.launch(player: Player, power: number, focus: number): boolean
	local data = Data.get(player) :: Types.Profile?
	local stats = Progress.runStats(player)
	if not data or not stats then
		return false
	end
	local clock = os.clock()
	if (busyUntil[player] or 0) > clock then
		return false
	end
	-- en tiradas largas se puede relanzar antes del último pago: se cobra ya, y la
	-- nueva tirada se calcula con los muros que han quedado
	payAll(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local startX = 0
	if root and root:IsA("BasePart") then
		startX = math.clamp(root.Position.X, -42, 42)
	end
	local mult, perfect = RunSim.launchMult(power)
	local startedAt = workspace:GetServerTimeNow()
	local result = RunSim.run({
		stats = stats,
		launch = mult,
		animals = Herd.animals,
		now = startedAt,
		startZone = data.start,
		startX = startX,
		unlocked = data.zone,
		wallHp = data.wall,
		wallHpOf = Economy.wallHp,
		focus = focus,
		rng = rng,
	})
	busyUntil[player] = clock + result.duration * 0.92

	local dues: { Due } = {}
	local fallen: { [number]: Types.Animal } = {}
	for id, amount in result.damage do
		local dead = Herd.hurt(id, amount)
		if dead then
			fallen[id] = dead
		end
	end
	for _, knock in result.knocked do
		local animal = fallen[knock.id]
		if animal then
			table.insert(dues, {
				t = knock.t,
				pay = function()
					catch(player, animal, knock.combo)
				end,
			})
			Herd.refillAfter(animal.zone, knock.t + rng:range(Config.Animals.respawn[1], Config.Animals.respawn[2]))
		end
	end
	for _, wall in result.broken do
		table.insert(dues, {
			t = wall.t,
			pay = function()
				Stats.add(player, "walls", 1)
			end,
		})
	end
	local finalZone, finalWall = result.unlocked, result.wallHp
	table.insert(dues, {
		t = result.duration - Config.Run.endTime,
		pay = function()
			Progress.openZone(player, finalZone, if finalWall > 0 then finalWall else Economy.wallHp(finalZone))
			Stats.max(player, "distance", math.floor(result.distance))
			Stats.max(player, "combo", result.combo)
		end,
	})
	table.sort(dues, function(a: Due, b: Due)
		return a.t < b.t
	end)
	pending[player] = dues

	Stats.add(player, "launches", 1)
	if perfect then
		Stats.add(player, "perfects", 1)
	end
	Pub.set(player, "launches", data.stats.launches)
	Net.sendAll(
		"Run",
		player.UserId,
		data.top,
		startedAt,
		data.start,
		startX,
		perfect,
		Timeline.encode(result.events),
		result.duration
	)

	task.spawn(function()
		while pending[player] == dues and #dues > 0 do
			local due = dues[1]
			local wait = due.t - (os.clock() - clock)
			if wait > 0 then
				task.wait(wait)
			end
			if pending[player] ~= dues then
				return
			end
			table.remove(dues, 1)
			due.pay()
		end
		if pending[player] == dues then
			pending[player] = nil
		end
	end)
	return true
end

function Runs.init()
	Progress.settle = payAll
	Net.handle("Launch", function(player: Player, power: number, focus: number)
		if Nyx.isFighting(player) then
			Nyx.launch(player, power)
		else
			Runs.launch(player, power, focus)
		end
	end)
	-- quien se va a mitad de tirada no pierde nada: se paga antes de guardar
	Data.onLeave(function(player)
		payAll(player)
		busyUntil[player] = nil
	end)
end

return Runs
