--!strict
--[[
	Los primeros 90 segundos. Una mano señala UNA cosa cada vez y desaparece en
	cuanto se hace. Los pasos los cuenta el servidor (analítica de embudo) y quien
	vuelve no repite nada.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Util.Economy)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)

local Kit = script.Parent.Parent.Kit
local Common = require(Kit.Common)
local Guide = require(Kit.Guide)
local Panels = require(Kit.Panels)
local Store = require(Kit.Store)

local Hud = require(script.Parent.Hud)
local Launcher = require(script.Parent.Launcher)
local Menus = require(script.Parent.Menus)
local RunView = require(script.Parent.RunView)

local Tutorial = {}

local STEP = { launch = 1, knock = 2, upgrade = 3, upgrade3 = 4, wall = 5, top = 6, zone2 = 7, quest = 8, done = 9 }

--- parada este rato y sin otra cosa que señalar, la mano vuelve al botón de lanzar
local IDLE = 4
--- vista la ventana de peonzas, no se vuelve a insistir en ella hasta pasado esto
local AGAIN = 90

local shown = ""
local sawTops = -AGAIN

local function show(id: string, fn: () -> ())
	if shown ~= id then
		shown = id
		fn()
	end
end

local function hide()
	if shown ~= "" then
		shown = ""
		Guide.clear()
	end
end

local function done(step: number)
	if Store.number("step") < step then
		Net.fire("Step", step)
	end
end

--- Decide qué señalar ahora mismo.
local function update()
	local step = Store.number("step")
	if Panels.current() == "tops" then
		sawTops = os.clock()
		-- dentro de la ventana, la mano sigue hasta el botón de comprar la primera
		local best = if step < STEP.top then Hud.affordableTop() else nil
		local buy = if best then Menus.topButton(best) else nil
		if buy then
			show("buy", function()
				Guide.point(buy, Loc.t("tuto_top"))
			end)
			return
		end
	end
	if step >= STEP.done or Panels.current() or Store.get("fighting") then
		hide()
		return
	end
	if RunView.isPlaying() then
		if step >= STEP.knock then
			hide()
		end
		return
	end
	local levels = Store.get("up")
	if not levels then
		return
	end
	if Launcher.isCharging() and step < STEP.upgrade3 then
		show("stop", function()
			Guide.point(Launcher.button(), Loc.t("tuto_power"))
		end)
	elseif step < STEP.launch then
		show("launch", function()
			Guide.point(Launcher.button(), Loc.t("tuto_launch"))
		end)
	elseif step < STEP.upgrade3 and Store.number("cash") >= Economy.upgradeCost("power", levels.power) then
		show("upgrade", function()
			Guide.point(Hud.upgradeButton("power"), Loc.t("tuto_upgrade"))
		end)
	elseif step < STEP.top and Hud.affordableTop() ~= nil and os.clock() - sawTops > AGAIN then
		show("top", function()
			Guide.point(Hud.menuButton("tops"), Loc.t("tuto_top"))
		end)
	elseif step >= STEP.top and step < STEP.quest and Common.questReady() then
		show("quest", function()
			Guide.point(Hud.menuButton("quests"), Loc.t("claim"))
		end)
	elseif Launcher.idleSeconds() >= IDLE then
		show("again", function()
			Guide.point(Launcher.button(), Loc.t("tuto_launch"))
		end)
	else
		hide()
	end
end

function Tutorial.start()
	RunView.Started:Connect(function()
		done(STEP.launch)
		hide()
	end)
	Net.on("Catch", function()
		done(STEP.knock)
	end)
	Store.on("up", function(levels: { [string]: number }, old: any)
		if old == nil then
			return
		end
		done(STEP.upgrade)
		if levels.power + levels.spin + levels.magnet + levels.pen >= 3 and Store.number("step") < STEP.upgrade3 then
			done(STEP.upgrade3)
			-- presentar el muro: es el siguiente objetivo
			Guide.say(Loc.t("tuto_wall"))
			shown = "wall"
			task.delay(4, hide)
		end
	end)
	Store.on("zone", function(zone: number)
		if zone >= 2 then
			done(STEP.wall)
		end
	end)
	Store.on("tops", function(tops: { [string]: boolean })
		local count = 0
		for _ in tops do
			count += 1
		end
		if count >= 2 then
			-- recién estrenada la primera: fuera la ventana, a probarla
			if Store.number("step") < STEP.top and Panels.current() == "tops" then
				task.delay(0.8, function()
					if Panels.current() == "tops" then
						Panels.close()
					end
				end)
			end
			done(STEP.top)
		end
	end)
	Store.on("start", function(start: number)
		if start >= 2 then
			done(STEP.zone2)
		end
	end)
	Store.on("quests", function(_, old: any)
		-- una misión cobrada se sustituye por otra: el número de misiones no cambia
		if old == nil then
			return
		end
		local stats = Store.get("questsDone")
		if stats and stats > 0 then
			done(STEP.done)
		end
	end)
	task.spawn(function()
		while Store.number("step") < STEP.done do
			task.wait(0.25)
			if Store.isLoaded() and shown ~= "wall" then
				update()
			end
		end
		hide()
	end)
end

return Tutorial
