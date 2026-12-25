--!strict
--[[
	Los primeros minutos. Una mano señala UNA cosa cada vez y desaparece en cuanto se
	hace. No bloquea nada: quien se adelanta salta pasos, quien ya sabe no los ve. Los
	pasos los guarda el servidor (analítica de embudo) y quien vuelve no repite.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Util.Economy)
local Goals = require(Shared.Goals)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Common = require(Kit.Common)
local Guide = require(Kit.Guide)
local Panels = require(Kit.Panels)
local Store = require(Kit.Store)

local Builder = require(script.Parent.Builder)
local Hud = require(script.Parent.Hud)
local ParadeView = require(script.Parent.ParadeView)
local Turbo = require(script.Parent.Turbo)

local Tutorial = {}

--- en el orden de Goals.steps
local TURBO, PERFECT, UPGRADE, GATE, ORDER, CAR, UPGRADE3, QUEST, DONE = 1, 2, 3, 4, 5, 6, 7, 8, 9
--- quien no le coge el punto al verde no se queda atascado
local TRIES = 4

local done: { [number]: boolean } = {}
local releases = 0
local reported = 0
local shownText = ""
local shownObject: GuiObject? = nil

local function hide()
	if shownObject then
		shownObject = nil
		shownText = ""
		Guide.clear()
	end
end

local function point(object: GuiObject, key: string)
	if not object.Visible then
		hide()
		return
	end
	-- Guide.isBusy: un consejo que caduca puede haber borrado la mano
	if shownObject ~= object or shownText ~= key or not Guide.isBusy() then
		shownObject, shownText = object, key
		Guide.point(object, Loc.t(key))
	end
end

--- Se apunta hasta el último paso seguido: así el servidor sabe qué falta.
local function report()
	local last = 0
	while done[last + 1] do
		last += 1
	end
	if last == QUEST then
		done[DONE] = true
		last = DONE
	end
	if last > math.max(reported, Store.number("step")) then
		reported = last
		Net.fire("Step", last)
	end
end

local function bestValue(): number
	local garage = Store.get("garage")
	return if garage and garage[1] then Economy.carValue(garage[1], garage) else 1
end

--- El cambio de puertas que más mejora, o nil si ya están bien puestas.
local function better(): (number?, number?)
	local gates: { Types.Gate } = Store.get("gates") or {}
	local garage = Store.get("garage") or {}
	local a, b = LapSim.hint(bestValue(), gates, #garage)
	return a, b
end

--- Mira lo que ya está hecho, se haya hecho como se haya hecho.
local function check()
	for step = 1, Store.number("step") do
		done[step] = true
	end
	local up = Store.get("up")
	local levels = if up then up.engine + up.speed + up.cars else 0
	local gates = Store.get("gates") or {}
	if Store.number("turbos") > 0 then
		done[TURBO] = true
	end
	if levels >= 1 then
		done[UPGRADE] = true
	end
	if levels >= 3 then
		done[UPGRADE3] = true
	end
	if #gates >= 2 then
		done[GATE] = true
		if not better() then
			done[ORDER] = true
		end
	end
	for id in Store.get("index") or {} do
		if id ~= "woody" then
			done[CAR] = true
		end
	end
	if Store.number("questsDone") > 0 then
		done[QUEST] = true
	end
	report()
end

--- Mejora que se puede pagar ya, por orden de importancia.
local function affordable(): GuiObject?
	local up = Store.get("up")
	if not up then
		return nil
	end
	local cash, rebirths = Store.number("cash"), Store.number("rebirths")
	for _, id in { "engine", "speed", "cars" } do
		local button = Hud.upgradeButton(id)
		if button.Visible and cash >= Economy.upgradeCost(id, up[id], rebirths) then
			return button
		end
	end
	return nil
end

local function gateLesson(step: number)
	local gates: { Types.Gate } = Store.get("gates") or {}
	if step == GATE then
		local rich = Store.number("cash") >= Economy.gateCost("mult", #gates, Store.number("rebirths"))
		if not Builder.isOpen() then
			if rich then
				point(Hud.menuButton("builder"), "tuto_builder")
			else
				hide()
			end
		elseif not rich then
			point(Builder.closeButton(), "tuto_back")
		elseif Builder.catalogOpen() then
			point(Builder.catalogButton("mult"), "tuto_times")
		else
			point(Builder.addButton(), "tuto_add")
		end
		return
	end
	local a, b = better()
	if not Builder.isOpen() then
		point(Hud.menuButton("builder"), "tuto_fix")
	elseif Builder.catalogOpen() or not a or not b then
		hide()
	elseif Builder.selected() == a then
		point(Builder.slotButton(b), "tuto_swap")
	elseif Builder.selected() == b then
		point(Builder.slotButton(a), "tuto_swap")
	else
		point(Builder.slotButton(a), "tuto_tap")
	end
end

--- El «cobrar» de la primera misión cumplida, ya dentro de su ventana. El kit no lo
--- expone: se busca por su texto.
local function claimButton(): GuiObject?
	local player = Players.LocalPlayer :: Player
	local screen = player:FindFirstChildOfClass("PlayerGui")
	local layer = screen and screen:FindFirstChild("Panels")
	local window = layer and layer:FindFirstChild("quests")
	if not window then
		return nil
	end
	local claim = Loc.t("claim")
	local buttons: { GuiButton } = {}
	for _, label in window:GetDescendants() do
		if label:IsA("TextLabel") and label.Text == claim then
			local button = label:FindFirstAncestorWhichIsA("GuiButton")
			if button then
				table.insert(buttons, button)
			end
		end
	end
	table.sort(buttons, function(a: GuiButton, b: GuiButton): boolean
		return a.AbsolutePosition.Y < b.AbsolutePosition.Y
	end)
	for index, quest in Store.get("quests") or {} do
		if quest.have >= quest.goal then
			return buttons[index]
		end
	end
	return nil
end

local function update()
	check()
	if done[DONE] or Store.get("racing") == true then
		hide()
		return
	end
	local window = Panels.current()
	if window then
		local claim = if window == "quests" and Store.number("step") >= ORDER then claimButton() else nil
		if claim then
			point(claim, "tuto_quest")
		else
			hide()
		end
		return
	end
	local step = 1
	while done[step] do
		step += 1
	end
	if step <= PERFECT then
		-- quien ha abierto el editor por su cuenta está a otra cosa
		if Builder.isOpen() then
			hide()
		else
			point(Turbo.button(), if step == TURBO and not Turbo.isOn() then "tuto_turbo" else "tuto_green")
		end
		return
	elseif step == UPGRADE then
		local button = Hud.upgradeButton("engine")
		local up = Store.get("up")
		if
			not Builder.isOpen()
			and up
			and Store.number("cash") >= Economy.upgradeCost("engine", up.engine, Store.number("rebirths"))
		then
			point(button, "tuto_engine")
		else
			hide()
		end
		return
	elseif step == GATE or step == ORDER then
		gateLesson(step)
		return
	end
	if Builder.isOpen() then
		if step == CAR then
			point(Builder.closeButton(), "tuto_back")
		else
			hide()
		end
		return
	end
	-- los últimos, en el orden en que se puedan hacer
	if not done[CAR] and ParadeView.canBuy() then
		-- la mano en el botón: en medio de la tarjeta taparía lo que se gana
		point(ParadeView.buyButton(), "tuto_car")
		return
	end
	local upgrade = if done[UPGRADE3] then nil else affordable()
	if upgrade then
		point(upgrade, "tuto_more")
	elseif not done[QUEST] and Common.questReady() then
		point(Hud.menuButton("quests"), "tuto_quest")
	else
		hide()
	end
end

--- Lo que la mano está señalando ahora (nil = nada).
function Tutorial.target(): GuiObject?
	return shownObject
end

function Tutorial.start()
	assert(#Goals.steps == DONE, "El tutorial y Goals.steps no coinciden")
	Turbo.Pressed:Connect(function()
		done[TURBO] = true
	end)
	Turbo.Result:Connect(function(result: string)
		done[TURBO] = true
		releases += 1
		if result == "perfect" or releases >= TRIES then
			done[PERFECT] = true
		end
	end)
	ParadeView.Bought:Connect(function()
		done[CAR] = true
	end)
	task.spawn(function()
		while not done[DONE] do
			task.wait(0.2)
			if Store.isLoaded() then
				update()
			end
		end
		hide()
	end)
end

return Tutorial
