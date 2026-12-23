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

-- Sonidos: propios si ya están subidos (SoundIds) y, si no, los que trae Roblox.
local S = "rbxasset://sounds/"
Sfx.define({
	click = { builtin = S .. "volume_slider.ogg", id = SoundIds.click, volume = 0.4, pitch = 1.6 },
	deny = { builtin = S .. "ouch.ogg", id = SoundIds.deny, volume = 0.25, pitch = 0.7 },
	open = { builtin = S .. "action_jump.mp3", id = SoundIds.open, volume = 0.3, pitch = 1.5 },
	reward = { builtin = S .. "action_get_up.mp3", id = SoundIds.reward, volume = 0.7, pitch = 1.4 },
	upgrade = { builtin = S .. "action_jump.mp3", id = SoundIds.upgrade, volume = 0.5, pitch = 1.2 },
	launch = { builtin = S .. "action_jump.mp3", id = SoundIds.launch, volume = 0.7, pitch = 0.8 },
	charge = { builtin = S .. "volume_slider.ogg", id = SoundIds.charge, volume = 0.35 },
	perfect = { builtin = S .. "action_get_up.mp3", id = SoundIds.perfect, volume = 0.7, pitch = 1.7 },
	hit = { builtin = S .. "action_jump_land.mp3", id = SoundIds.hit, volume = 0.5, spread = 0.05 },
	crit = { builtin = S .. "impact_explosion_03.mp3", id = SoundIds.crit, volume = 0.3, pitch = 1.8, spread = 0.08 },
	knock = { builtin = S .. "oof.ogg", id = SoundIds.knock, volume = 0.4, pitch = 1.5, spread = 0.08 },
	wall = { builtin = S .. "action_jump_land.mp3", id = SoundIds.wall, volume = 0.6, pitch = 0.6, spread = 0.05 },
	["break"] = { builtin = S .. "impact_explosion_03.mp3", id = SoundIds["break"], volume = 0.7 },
	zap = { builtin = S .. "volume_slider.ogg", id = SoundIds.zap, volume = 0.4, pitch = 2.4 },
	revive = { builtin = S .. "action_get_up.mp3", id = SoundIds.revive, volume = 0.7 },
	fall = { builtin = S .. "action_falling.ogg", id = SoundIds.fall, volume = 0.2, pitch = 1.6 },
	cash = { builtin = S .. "volume_slider.ogg", id = SoundIds.cash, volume = 0.3, pitch = 2, spread = 0.1 },
	reveal = { builtin = S .. "action_get_up.mp3", id = SoundIds.reveal, volume = 0.6, pitch = 1.3 },
	jackpot = { builtin = S .. "impact_water.mp3", id = SoundIds.jackpot, volume = 0.6 },
	target = { builtin = S .. "volume_slider.ogg", id = SoundIds.target, volume = 0.4, pitch = 1.3 },
	equip = { builtin = S .. "action_jump_land.mp3", id = SoundIds.equip, volume = 0.5, pitch = 1.3 },
	mutate = { builtin = S .. "impact_water.mp3", id = SoundIds.mutate, volume = 0.3, pitch = 1.5 },
	weather = { builtin = S .. "action_swim.mp3", id = SoundIds.weather, volume = 0.3, pitch = 0.8 },
	thunder = { builtin = S .. "impact_explosion_03.mp3", id = SoundIds.thunder, volume = 0.5, pitch = 0.5 },
	nyx = { builtin = S .. "impact_explosion_03.mp3", id = SoundIds.nyx, volume = 0.6, pitch = 0.6 },
	read = { builtin = S .. "action_falling.ogg", id = SoundIds.read, volume = 0.3, pitch = 1.2 },
	rage = { builtin = S .. "impact_explosion_03.mp3", id = SoundIds.rage, volume = 0.7, pitch = 0.7 },
})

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

if SoundIds.music > 0 then
	Sfx.music("rbxassetid://" .. tostring(SoundIds.music))
end
Store.ready()
