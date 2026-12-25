--!strict
--[[
	El entrenador: mira cómo se juega y, cuando algo viene a cuento, dice UNA frase y no
	la repite nunca. Calla mientras el tutorial enseña lo básico.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local TrackPath = require(Shared.Util.TrackPath)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Panels = require(Kit.Panels)
local Store = require(Kit.Store)
local Tips = require(Kit.Tips)

local Builder = require(script.Parent.Builder)
local Hud = require(script.Parent.Hud)
local RaceView = require(script.Parent.RaceView)
local Turbo = require(script.Parent.Turbo)

local Coach = {}

--- turbos seguidos fuera del verde
local offGreen = 0
--- desde cuándo hay un orden mejor sin aprovechar
local badSince: number? = nil

local function offer(id: string, object: GuiObject?): boolean
	if object and not object.Visible then
		return false
	end
	return Tips.offer(id, Loc.t("tip_" .. id), object)
end

local function hasBetterOrder(): boolean
	local gates: { Types.Gate } = Store.get("gates") or {}
	local garage = Store.get("garage")
	if #gates < 2 or not garage or not garage[1] then
		return false
	end
	return LapSim.hint(Economy.carValue(garage[1], garage), gates, #garage) ~= nil
end

--- ¿Hay una pirueta en tu pista a la que aún no llegas?
local function tooSlow(): boolean
	local up = Store.get("up")
	if not up then
		return false
	end
	local speed = Config.Lap.speed * Economy.upgradeValue("speed", up.speed) * LapSim.speed(Store.get("gates") or {})
	for _, stunt in TrackPath.get(math.max(1, Store.number("layout"))).stunts do
		if speed * Config.Lap.kmh < stunt.need then
			return true
		end
	end
	return false
end

local function review()
	local now = os.clock()
	if hasBetterOrder() then
		badSince = badSince or now
	else
		badSince = nil
	end
	if Store.number("step") < 5 or RaceView.isRacing() or Store.get("racing") == true then
		return
	end
	if Builder.isOpen() then
		if badSince and now - badSince > 25 and offer("order", Builder.bulbButton()) then
			return
		end
		local gates = Store.get("gates") or {}
		if #gates >= 2 and #(LapSim.combos(gates)) == 0 then
			offer("combo", Builder.addButton())
		end
		return
	end
	if offGreen >= 4 and offer("green", Turbo.button()) then
		return
	end
	if Store.number("turbos") >= Config.Turbo.autoAfter and Store.get("auto") ~= true then
		if offer("auto", Turbo.autoButton()) then
			return
		end
	end
	if badSince and now - badSince > 40 and offer("order", Hud.menuButton("builder")) then
		return
	end
	-- lo que sigue ya no es del principio: espera a que acabe el tutorial
	if Store.number("step") < 9 then
		return
	end
	if Hud.canRebirth() and offer("rebirth", Hud.menuButton("rebirth")) then
		return
	end
	local up = Store.get("up")
	local garage = Store.get("garage")
	if
		up
		and garage
		and #garage >= Store.number("spots")
		and Store.number("cash") >= Economy.upgradeCost("cars", up.cars, Store.number("rebirths"))
		and offer("spots", Hud.upgradeButton("cars"))
	then
		return
	end
	if tooSlow() and offer("stunt", Hud.upgradeButton("speed")) then
		return
	end
	if Store.number("gems") >= Config.Perks.sale.cost then
		offer("perks", Hud.menuButton("perks"))
	end
end

function Coach.start()
	Turbo.Result:Connect(function(result: string)
		offGreen = if result == "perfect" then 0 else offGreen + 1
		if result == "perfect" and Tips.seen("green") then
			Tips.dismiss()
		end
	end)
	-- lo señalado puede haber desaparecido al cambiar de pantalla
	Builder.Changed:Connect(function()
		Tips.dismiss()
	end)
	Net.on("Race", function(kind: string)
		if kind == "open" and Store.number("step") >= 5 then
			offer("race", nil)
		end
	end)
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(0.25)
			-- un consejo no puede quedarse encima de una ventana
			if Panels.current() or Builder.catalogOpen() then
				Tips.dismiss()
			end
			ticks += 1
			if ticks % 4 == 0 and Store.isLoaded() then
				review()
			end
		end
	end)
end

return Coach
