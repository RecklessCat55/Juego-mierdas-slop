--!strict
--[[
	El entrenador: mira cómo se juega y, si alguien tropieza varias veces en lo mismo,
	le dice UNA frase útil y nunca la repite. Quien va bien no lo ve jamás.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local Pen = require(Shared.Util.Pen)
local Species = require(Shared.Species)

local Kit = script.Parent.Parent.Kit
local Store = require(Kit.Store)
local Guide = require(Kit.Guide)
local Tips = require(Kit.Tips)

local Field = require(script.Parent.Field)
local Hud = require(script.Parent.Hud)
local Launcher = require(script.Parent.Launcher)
local PenView = require(script.Parent.PenView)
local RunView = require(script.Parent.RunView)

local Coach = {}

--- fallos seguidos de cada tipo
local offGreen = 0
local runsAtWall = 0
local blocked = 0
--- ha caído un raro y aún no se ha explicado el corazón
local rareCaught = false

local function fighting(): boolean
	return Store.get("fighting") == true
end

--- Al terminar una tirada es cuando se mira la pantalla: como mucho, un consejo.
local function review()
	if fighting() or Store.get("dueling") == true then
		return
	end
	-- la primera vez que se queda un raro: cómo no perderlo
	if rareCaught and PenView.unpinned() then
		local button = Hud.menuButton("pets")
		if Tips.offer("fav", Loc.t("tip_fav"), if button.Visible then button else nil) then
			return
		end
	end
	if Store.number("step") < 5 then
		return
	end
	if offGreen >= 4 and Tips.offer("green", Loc.t("tip_green"), Launcher.button()) then
		return
	end
	if
		runsAtWall >= 8
		and Field.focus ~= -1
		and Launcher.wallButton().Visible
		and Tips.offer("wall", Loc.t("tip_wall"), Launcher.wallButton())
	then
		return
	end
	if Hud.canRebirth() and Tips.offer("rebirth", Loc.t("tip_rebirth"), Hud.menuButton("rebirth")) then
		return
	end
	local pets = Store.get("pets")
	if
		type(pets) == "table"
		and #pets >= Store.number("slots")
		and Store.number("slots") > 0
		and Tips.offer("pens", Loc.t("tip_pens"), Hud.upgradeButton("pen"))
	then
		return
	end
	if
		Store.number("launches") >= Config.Run.autoAfter + 3
		and Store.get("auto") ~= true
		and Tips.offer("auto", Loc.t("tip_auto"), Launcher.autoButton())
	then
		return
	end
	if Store.number("gems") >= Config.Perks.cash.cost then
		Tips.offer("perks", Loc.t("tip_perks"), Hud.menuButton("perks"))
	end
end

function Coach.start()
	Net.on("Catch", function(species: number, size: number, mutation: number, kept: boolean)
		local found = Species.list[species]
		if kept and found and Pen.rare({ s = found.id, z = size, m = mutation }) then
			rareCaught = true
		end
	end)
	-- la primera tirada con cargas: se puede embestir (también con el automático)
	RunView.Started:Connect(function()
		task.delay(1.3, function()
			if RunView.isPlaying() and RunView.charges() > 0 then
				local key = if Store.get("auto") == true then "tip_dash_auto" else "tip_dash"
				Tips.offer("dash", Loc.t(key), Launcher.button())
			end
		end)
	end)
	Launcher.Fired:Connect(function(power: number)
		Tips.dismiss()
		Guide.hush()
		if fighting() then
			return
		end
		local cfg = Config.Run
		offGreen = if power >= cfg.perfectMin and power <= cfg.perfectMax then 0 else offGreen + 1
	end)
	RunView.Ended:Connect(function()
		runsAtWall += 1
		task.delay(0.4, review)
	end)
	Store.on("zone", function()
		runsAtWall = 0
	end)
	-- contra Nyx el fallo típico es insistir con la intensidad que ha bloqueado
	Net.on("NyxHit", function(key: number, damage: number)
		if key ~= Store.get("plot") or not fighting() then
			return
		end
		blocked = if damage < 0.9 then blocked + 1 else 0
		if blocked >= 4 then
			Tips.offer("nyx", Loc.t("tip_nyx"), Launcher.button())
		end
	end)
end

return Coach
