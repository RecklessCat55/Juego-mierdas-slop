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

-- Sonidos (Sounds) y canciones (Shared/Music): propios si ya están subidos y, si no, reserva
local Sounds = require(script.Sounds)
local Music = require(Shared.Music)
Sfx.define(Sounds.list, SoundIds, Sounds.desks)
Sfx.playlist(Music.sites, Music.desks)

-- la rareza de los voladores (docs/VOLADORES.md) no está en el kit: azul cielo
require(Kit.Ui).RARITY.Flyer = Color3.fromRGB(110, 205, 255)

Net.setup(Remotes)
Sfx.start()
Store.start()
Fx.start()
Toast.start()
require(Kit.Loot).start()
require(Kit.Tally).start()
Panels.start()
-- con un menú abierto, la música baja
Sfx.duckWhile(function()
	return Panels.current() ~= nil
end)
Guide.start()

-- El orden importa: los de abajo usan a los de arriba.
local ORDER = {
	"CameraRig",
	"Stage",
	"Specials",
	"Field",
	"Walls",
	"PickupsView",
	"SkyView",
	"FeverView",
	"RunView",
	"Drive",
	"Launcher",
	"Hud",
	"PenView",
	"PlotView",
	"NyxView",
	"DuelView",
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
Sfx.music("field")
Store.on("fighting", function(on: boolean)
	Sfx.music(if on then "nyx" else "field")
end)
Store.ready()
