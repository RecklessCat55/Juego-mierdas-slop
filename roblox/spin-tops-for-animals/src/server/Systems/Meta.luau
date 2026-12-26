--!strict
--[[ Conecta las piezas del kit con las reglas de este juego y las órdenes de prueba. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local DuelBook = require(Shared.Util.DuelBook)
local Goals = require(Shared.Goals)
local Pickups = require(Shared.Util.Pickups)
local Species = require(Shared.Species)

local Kit = script.Parent.Parent.Kit
local Boards = require(Kit.Boards)
local Boosts = require(Kit.Boosts)
local Cheats = require(Kit.Cheats)
local Codes = require(Kit.Codes)
local Daily = require(Kit.Daily)
local Data = require(Kit.Data)
local Market = require(Kit.Market)
local Pub = require(Kit.Pub)
local Quests = require(Kit.Quests)
local Rewards = require(Kit.Rewards)
local Social = require(Kit.Social)
local Wallet = require(Kit.Wallet)

local CodeList = require(script.Parent.Parent.CodeList)
local Herd = require(script.Parent.Herd)
local Nyx = require(script.Parent.Nyx)
local Progress = require(script.Parent.Progress)
local Runs = require(script.Parent.Runs)

local Meta = {}

local function registerCheats()
	Cheats.register("cash", function(player, args)
		Wallet.add(player, "cash", tonumber(args[1]) or 1e6, "GM")
		return nil
	end)
	Cheats.register("gems", function(player, args)
		Wallet.add(player, "gems", tonumber(args[1]) or 100, "GM")
		return nil
	end)
	Cheats.register("zone", function(player, args)
		local zone = math.clamp(tonumber(args[1]) or 2, 1, Config.World.zones)
		Progress.openZone(player, zone, 1)
		return `zona {zone}`
	end)
	--- /gm animal capybara 3 2   → aparece en la primera zona
	Cheats.register("animal", function(player, args)
		local species = Species.indexOf[args[1] or "capybara"]
		if not species then
			return "no existe"
		end
		local data = Data.get(player)
		Herd.create(if data then data.start else 1, species, tonumber(args[2]) or 1, tonumber(args[3]) or 1)
		return nil
	end)
	Cheats.register("give", function(player, args)
		Rewards.grant(player, { kind = "pet", id = args[1] or "capybara/2/2" }, "GM")
		return nil
	end)
	Cheats.register("top", function(player, args)
		Progress.giveTop(player, args[1] or "saw")
		return nil
	end)
	Cheats.register("boost", function(player, args)
		Boosts.give(player, args[1] or "x2cash", tonumber(args[2]) or 60)
		return nil
	end)
	Cheats.register("buy", function(player, args)
		Market.simulate(player, args[1] or "starter")
		return nil
	end)
	Cheats.register("nyx", function()
		Nyx.begin()
		return nil
	end)
	Cheats.register("launch", function(player, args)
		return tostring(Runs.launch(player, tonumber(args[1]) or 0.9, tonumber(args[2]) or 0))
	end)
	--- /gm charges 3   → cargas de embestida en la tirada en curso
	Cheats.register("charges", function(player, args)
		return tostring(Runs.give(player, tonumber(args[1]) or Config.Dash.max))
	end)
	--- /gm meter 8   → carga del especial con la que sale la próxima tirada
	Cheats.register("meter", function(player, args)
		Runs.fill(player, tonumber(args[1]) or Config.Special.combo)
		return nil
	end)
	--- /gm pickup bomb   → coge esa recarga ahora mismo
	Cheats.register("pickup", function(player, args)
		local class = table.find(Pickups.CLASSES, args[1] or "giant")
		return if class then tostring(Runs.force(player, class)) else "no existe"
	end)
	--- /gm dash [x z]   → embiste (sin argumentos, a lo mejor que haya delante)
	Cheats.register("dash", function(player, args)
		local x, z = tonumber(args[1]), tonumber(args[2])
		if not x or not z then
			x, z = Runs.aim(player)
		end
		return tostring(Runs.dash(player, x :: number, z :: number))
	end)
	--- Vuelve al perfil inicial (se conserva sólo lo comprado). Hay que volver a entrar.
	Cheats.register("reset", function(player)
		local profile = Data.profile(player)
		if profile then
			local receipts = profile.Data.receipts
			for key in profile.Data do
				profile.Data[key] = nil
			end
			profile:Reconcile()
			profile.Data.receipts = receipts
			player:Kick("Perfil reiniciado: vuelve a entrar")
		end
		return nil
	end)
end

function Meta.init()
	registerCheats()
	Data.onLoad(70, function(player)
		Pub.set(player, "author", Config.AUTHOR)
	end)
end

function Meta.start()
	Quests.start(Goals.quests)
	Daily.start(Goals.days, Goals.gifts)
	Codes.start(CodeList)
	Social.start({
		perFriend = Config.Friends.perFriend,
		maxFriends = Config.Friends.maxFriends,
		newcomer = { { kind = "gems", n = 15 }, { kind = "boost", id = "x2cash", n = 600 } },
		inviter = { { kind = "gems", n = 25 }, { kind = "boost", id = "x2cash", n = 900 } },
		maxInvited = 50,
	})
	Boards.start({
		{
			id = "earned",
			value = function(_player: Player, data: any): number
				return data.stats.earned or 0
			end,
		},
		{
			id = "rebirths",
			value = function(_player: Player, data: any): number
				return data.rebirths * 100 + data.zone
			end,
		},
		{
			id = "cups",
			weekly = true,
			value = function(_player: Player, data: any): number
				return DuelBook.weekCups(data.duels, os.time())
			end,
		},
	}, "v1")
	Cheats.start()
end

return Meta
