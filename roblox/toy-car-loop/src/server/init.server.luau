--!strict
--[[
	ÚNICO Script del servidor. Orden: red → servicios del kit → sistemas del juego
	(init de todos, luego start) → y sólo al final se abren las puertas (perfiles):
	cuando entra el primer jugador ya está todo escuchando.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Goals = require(Shared.Goals)
local Net = require(Shared.Kit.Net)
local Products = require(Shared.Products)
local Remotes = require(Shared.Remotes)

local Kit = script.Kit
local Analytics = require(Kit.Analytics)
local Boosts = require(Kit.Boosts)
local Boot = require(Kit.Boot)
local Data = require(Kit.Data)
local LiveConfig = require(Kit.LiveConfig)
local Market = require(Kit.Market)
local Pub = require(Kit.Pub)
local Settings = require(Kit.Settings)
local SoundFinder = require(Kit.SoundFinder)
local Tips = require(Kit.Tips)
local Wallet = require(Kit.Wallet)

local Template = require(script.Template)

Net.setup(Remotes)
LiveConfig.start(Config.Live :: any)
Analytics.start()
Pub.start()
Wallet.start()
Boosts.start()
Market.start(Products)
Settings.start()
SoundFinder.start()
Tips.start(Goals.tips)

Boot.run(script.Systems, Config.TITLE)

Data.start({
	store = "ToyCarLoop_v1",
	version = Template.VERSION,
	template = Template.data :: any,
	migrations = Template.migrations,
})
