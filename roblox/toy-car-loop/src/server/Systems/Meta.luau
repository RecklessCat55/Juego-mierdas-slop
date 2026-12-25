--!strict
--[[ Conecta las piezas del kit con las reglas de este juego y las órdenes de prueba. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Goals = require(Shared.Goals)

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
local Parade = require(script.Parent.Parade)
local Progress = require(script.Parent.Progress)
local Race = require(script.Parent.Race)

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
	--- /gm car duck/2/3   → directo a la pista
	Cheats.register("car", function(player, args)
		Rewards.grant(player, { kind = "car", id = args[1] or "duck/2/2" }, "GM")
		return nil
	end)
	--- /gm offer dragon 3 2   → aparece al principio del desfile
	Cheats.register("offer", function(_player, args)
		local car = Cars.indexOf[args[1] or "duck"]
		if not car then
			return "no existe"
		end
		Parade.push(car, tonumber(args[2]) or 1, tonumber(args[3]) or 1)
		return nil
	end)
	--- /gm rebirths 3   → sube renaceres sin pagar (abre circuitos y puertas)
	Cheats.register("rebirths", function(player, args)
		local data = Data.get(player)
		if data then
			data.rebirths = math.clamp(tonumber(args[1]) or data.rebirths + 1, 0, Config.Rebirth.max)
			Pub.set(player, "rebirths", data.rebirths)
			Progress.refresh(player)
		end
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
	--- /gm race 8   → carrera dentro de 8 segundos
	Cheats.register("race", function(_player, args)
		task.spawn(Race.open, workspace:GetServerTimeNow() + (tonumber(args[1]) or 8))
		return nil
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
				return data.rebirths
			end,
		},
	}, "v1")
	Cheats.start()
end

return Meta
