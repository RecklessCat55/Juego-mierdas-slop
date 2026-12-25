--!strict
--[[
	ÚNICO LocalScript. Primero textos y sonidos, luego el kit, después los
	controladores, y sólo cuando todos escuchan se pide el estado al servidor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitStrings = require(Shared.Kit.KitStrings)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local Remotes = require(Shared.Remotes)
local SoundIds = require(Shared.SoundIds)
local Strings = require(Shared.Strings)

local Kit = script.Kit
local Fx = require(Kit.Fx)
local Guide = require(Kit.Guide)
local Panels = require(Kit.Panels)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)

local Player = game:GetService("Players").LocalPlayer :: Player

Loc.add(KitStrings)
Loc.add(Strings)
Loc.setLocale(Player.LocaleId)

-- Sonidos: propios si ya están subidos (SoundIds) y, si no, los que trae Roblox, afinados con
-- `volume` y `pitch`. Lo que tiene nota va sin `spread`, para que no desafine con la música.
local S = "rbxasset://sounds/"
local Music = require(Shared.Music)
Sfx.playlist(Music.sites, Music.desks)
Sfx.define({
	click = { builtin = S .. "volume_slider.ogg", volume = 0.4, pitch = 1.6, spread = 0 },
	deny = { builtin = S .. "ouch.ogg", volume = 0.25, pitch = 0.7 },
	open = { builtin = S .. "action_jump.mp3", volume = 0.3, pitch = 1.5, spread = 0 },
	reward = { builtin = S .. "action_get_up.mp3", volume = 0.7, pitch = 1.4, spread = 0 },
	upgrade = { builtin = S .. "action_jump.mp3", volume = 0.5, pitch = 1.2, spread = 0 },
	cash = {
		variants = {
			{ builtin = S .. "volume_slider.ogg", volume = 0.3, pitch = 2 },
			{ builtin = S .. "volume_slider.ogg", volume = 0.3, pitch = 2.4 },
			{
				builtin = S .. "volume_slider.ogg",
				volume = 0.25,
				pitch = 1.8,
				layers = { { builtin = S .. "volume_slider.ogg", volume = 0.2, pitch = 2.7, delay = 0.05 } },
			},
		},
	},
	reveal = { builtin = S .. "action_get_up.mp3", volume = 0.6, pitch = 1.3, spread = 0 },
	jackpot = { builtin = S .. "impact_water.mp3", volume = 0.6, spread = 0 },
	equip = { builtin = S .. "action_jump_land.mp3", volume = 0.5, pitch = 1.3 },
	perfect = { builtin = S .. "action_get_up.mp3", volume = 0.7, pitch = 1.7, spread = 0 },
	weather = { builtin = S .. "action_swim.mp3", volume = 0.3, pitch = 0.8 },
	nyx = { builtin = S .. "impact_explosion_03.mp3", volume = 0.6, pitch = 0.6, spread = 0 },
	rage = { builtin = S .. "impact_explosion_03.mp3", volume = 0.7, pitch = 0.7 },
	gate = {
		variants = {
			{ builtin = S .. "volume_slider.ogg", volume = 0.3, pitch = 1.3, spread = 0 },
			{
				builtin = S .. "volume_slider.ogg",
				volume = 0.3,
				pitch = 1.3,
				spread = 0,
				layers = { { builtin = S .. "volume_slider.ogg", volume = 0.12, pitch = 2.6, spread = 0 } },
			},
			{
				builtin = S .. "volume_slider.ogg",
				volume = 0.3,
				pitch = 1.3,
				spread = 0,
				layers = { { builtin = S .. "action_jump_land.mp3", volume = 0.12, pitch = 2.2, spread = 0.06 } },
			},
		},
	},
	lap = { builtin = S .. "action_get_up.mp3", volume = 0.25, pitch = 2, spread = 0 },
	turbo = { builtin = S .. "action_falling.ogg", volume = 0.3, pitch = 1.8, spread = 0.03 },
	burn = { builtin = S .. "impact_explosion_03.mp3", volume = 0.4, pitch = 1.3 },
	buy = { builtin = S .. "action_get_up.mp3", volume = 0.6, pitch = 1.1, spread = 0 },
	horn = { builtin = S .. "oof.ogg", volume = 0.35, pitch = 1.8, spread = 0.02 },
	place = { builtin = S .. "action_jump_land.mp3", volume = 0.6, pitch = 1.1 },
	swap = { builtin = S .. "action_jump.mp3", volume = 0.45, pitch = 1.8, spread = 0 },
	boost = { builtin = S .. "action_jump.mp3", volume = 0.6, pitch = 0.8, spread = 0 },
	oil = { builtin = S .. "impact_water.mp3", volume = 0.4, pitch = 0.7 },
	count = { builtin = S .. "volume_slider.ogg", volume = 0.6, pitch = 1, spread = 0 },
	go = { builtin = S .. "volume_slider.ogg", volume = 0.8, pitch = 2, spread = 0 },
	finish = { builtin = S .. "action_get_up.mp3", volume = 0.8, pitch = 0.9, spread = 0 },
	ride = { builtin = S .. "action_swim.mp3", volume = 0.4, pitch = 1.4 },
}, SoundIds)

Net.setup(Remotes)
Sfx.start()
Store.start()
Fx.start()
Toast.start()
Panels.start()
-- con un menú abierto, la música baja
Sfx.duckWhile(function()
	return Panels.current() ~= nil
end)
Guide.start()

-- El orden importa: los de abajo usan a los de arriba.
local ORDER = {
	"CameraRig",
	"TrackView",
	"Turbo",
	"ParadeView",
	"RaceView",
	"Hud",
	"Builder",
	"RoomView",
	"Feed",
	"Menus",
	"Tutorial",
	"Coach",
}
for _, name in ORDER do
	local module = script.Controllers:FindFirstChild(name)
	assert(module and module:IsA("ModuleScript"), `Falta el controlador {name}`)
	local controller = (require :: any)(module)
	controller.start()
end

-- en la carrera suena la pista de Nyx
Sfx.music("room")
Store.on("racing", function(on: boolean)
	Sfx.music(if on then "race" else "room")
end)
Store.ready()
