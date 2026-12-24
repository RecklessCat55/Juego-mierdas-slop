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
Sfx.define({
	click = { builtin = S .. "volume_slider.ogg", volume = 0.4, pitch = 1.6, spread = 0 },
	deny = { builtin = S .. "ouch.ogg", volume = 0.25, pitch = 0.7 },
	open = { builtin = S .. "action_jump.mp3", volume = 0.3, pitch = 1.5, spread = 0 },
	reward = { builtin = S .. "action_get_up.mp3", volume = 0.7, pitch = 1.4, spread = 0 },
	upgrade = { builtin = S .. "action_jump.mp3", volume = 0.5, pitch = 1.2, spread = 0 },
	launch = { builtin = S .. "action_jump.mp3", volume = 0.7, pitch = 0.8, spread = 0 },
	charge = { builtin = S .. "volume_slider.ogg", volume = 0.35, spread = 0 },
	perfect = { builtin = S .. "action_get_up.mp3", volume = 0.7, pitch = 1.7, spread = 0 },
	hit = { builtin = S .. "action_jump_land.mp3", volume = 0.5, spread = 0.02 },
	crit = { builtin = S .. "impact_explosion_03.mp3", volume = 0.3, pitch = 1.8, spread = 0.08 },
	knock = { builtin = S .. "oof.ogg", volume = 0.4, pitch = 1.5, spread = 0.03 },
	wall = { builtin = S .. "action_jump_land.mp3", volume = 0.6, pitch = 0.6, spread = 0.05 },
	["break"] = { builtin = S .. "impact_explosion_03.mp3", volume = 0.7 },
	zap = { builtin = S .. "volume_slider.ogg", volume = 0.4, pitch = 2.4 },
	revive = { builtin = S .. "action_get_up.mp3", volume = 0.7, spread = 0 },
	fall = { builtin = S .. "action_falling.ogg", volume = 0.2, pitch = 1.6 },
	cash = { builtin = S .. "volume_slider.ogg", volume = 0.3, pitch = 2, spread = 0.1 },
	reveal = { builtin = S .. "action_get_up.mp3", volume = 0.6, pitch = 1.3, spread = 0 },
	jackpot = { builtin = S .. "impact_water.mp3", volume = 0.6, spread = 0 },
	target = { builtin = S .. "volume_slider.ogg", volume = 0.4, pitch = 1.3, spread = 0 },
	equip = { builtin = S .. "action_jump_land.mp3", volume = 0.5, pitch = 1.3 },
	mutate = { builtin = S .. "impact_water.mp3", volume = 0.3, pitch = 1.5, spread = 0 },
	weather = { builtin = S .. "action_swim.mp3", volume = 0.3, pitch = 0.8 },
	thunder = { builtin = S .. "impact_explosion_03.mp3", volume = 0.5, pitch = 0.5 },
	nyx = { builtin = S .. "impact_explosion_03.mp3", volume = 0.6, pitch = 0.6, spread = 0 },
	read = { builtin = S .. "action_falling.ogg", volume = 0.3, pitch = 1.2, spread = 0 },
	rage = { builtin = S .. "impact_explosion_03.mp3", volume = 0.7, pitch = 0.7 },
}, SoundIds)

Net.setup(Remotes)
Sfx.start()
Store.start()
Fx.start()
Toast.start()
Panels.start()
Guide.start()

-- El orden importa: los de abajo usan a los de arriba.
local ORDER = {
	"CameraRig",
	"Field",
	"Walls",
	"RunView",
	"Launcher",
	"Hud",
	"PlotView",
	"SkyView",
	"NyxView",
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

-- en el estadio suena la pista de Nyx; fuera, la del campo
Sfx.music(SoundIds.music)
Store.on("fighting", function(on: boolean)
	Sfx.music(if on then SoundIds.nyx else SoundIds.music)
end)
Store.ready()
