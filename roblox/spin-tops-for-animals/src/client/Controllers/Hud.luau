--!strict
--[[
	La pantalla de juego. Mitad izquierda: dinero y menús. Derecha: mejoras (lo que
	más se pulsa, al lado del pulgar). Arriba: zona y muro. Pensada primero para un
	móvil en horizontal: nada importante bajo el joystick ni bajo el botón de saltar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local Sky = require(Shared.Util.Sky)
local Tops = require(Shared.Tops)
local Zones = require(Shared.Zones)

local Kit = script.Parent.Parent.Kit
local Dash = require(Kit.Dash)
local Panels = require(Kit.Panels)
local Pop = require(Kit.Pop)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Field = require(script.Parent.Field)
local RunView = require(script.Parent.RunView)

local Hud = {}

local gui: ScreenGui
local cashPill: GuiObject
local menu: Dash.Menu
local upgrades: Dash.Upgrades
local topBar: Frame
local zoneTitle: TextLabel
local wallBar: any
local previous: Ui.Button
local following: Ui.Button
local skyChip: TextLabel
local nyxButton: Ui.Button
local targetText: TextLabel

local UPGRADES: { Dash.Item } = {
	{ id = "power", icon = "💪", color = Ui.RED },
	{ id = "spin", icon = "🌀", color = Ui.ORANGE },
	{ id = "magnet", icon = "🧲", color = Ui.PURPLE },
	{ id = "pen", icon = "🏡", color = Ui.TEAL },
}

function Hud.cashTarget(): GuiObject?
	return cashPill
end

function Hud.upgradeButton(id: string): GuiObject
	return upgrades.root(id)
end

function Hud.menuButton(id: string): GuiObject
	return menu.root(id)
end

local function amount(map: { [any]: any }?): number
	local count = 0
	if map then
		for _ in map do
			count += 1
		end
	end
	return count
end

--- Menos es más: cada cosa aparece cuando ya sirve para algo. Quien acaba de entrar
--- sólo ve su dinero, una mejora y el botón de lanzar.
local function unlocked(id: string): boolean
	local step, zone = Store.number("step"), Store.number("zone")
	if Store.number("rebirths") > 0 or id == "shop" or id == "power" then
		return true
	elseif id == "spin" or id == "magnet" or id == "quests" or id == "sky" then
		return step >= 3 or zone >= 2
	elseif id == "gifts" or id == "daily" then
		return step >= 4 or zone >= 2
	elseif id == "pen" then
		return zone >= 2 or amount(Store.get("pets")) >= 5
	elseif id == "tops" then
		return zone >= 2 or amount(Store.get("tops")) > 1 or Hud.affordableTop() ~= nil
	elseif id == "index" then
		return amount(Store.get("index")) >= 3
	elseif id == "rebirth" then
		return zone >= 3
	elseif id == "perks" then
		return Store.number("gems") >= 8
	end
	return true
end

local MENU: { Dash.Item } = {
	{ id = "shop", icon = "🛒", color = Ui.GREEN },
	{ id = "tops", icon = "🌀", color = Ui.YELLOW },
	{ id = "quests", icon = "📜", color = Ui.ORANGE },
	{ id = "gifts", icon = "🎁", color = Ui.PINK },
	{ id = "index", icon = "📖", color = Ui.TEAL },
	{ id = "rebirth", icon = "♻️", color = Ui.RED },
	{ id = "perks", icon = "💎", color = Ui.PURPLE },
	{ id = "daily", icon = "📅", color = Ui.BLUE },
}

local function paintZone()
	local start = math.max(1, Store.number("start"))
	local zone = math.max(1, Store.number("zone"))
	local look = Zones[start]
	zoneTitle.Text = `{look.icon} {Loc.t("zone_" .. look.id)}`
	previous.setEnabled(start > 1)
	following.setEnabled(start < zone)
	following.root.Visible = start < Config.World.zones
	local max = Economy.wallHp(zone)
	local left = Store.number("wall")
	local after = Zones[zone + 1]
	wallBar.set(1 - left / max, if after then `🧱 {Fmt.short(left)} → {after.icon}` else "🏆")
end

local function go(step: number)
	local target = math.max(1, Store.number("start")) + step
	if target >= 1 and target <= Store.number("zone") then
		Net.fire("SetStart", target)
	end
end

local function buildTop()
	local root = Ui.frame({
		Size = UDim2.fromScale(0.3, 0.17),
		Position = UDim2.fromScale(0.5, 0.008),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	topBar = root
	previous = Ui.button({
		parent = root,
		text = "◀",
		color = Ui.BLUE,
		size = UDim2.fromScale(0.14, 0.6),
		position = UDim2.fromScale(0, 0),
		onClick = function()
			go(-1)
		end,
	})
	following = Ui.button({
		parent = root,
		text = "▶",
		color = Ui.BLUE,
		size = UDim2.fromScale(0.14, 0.6),
		position = UDim2.fromScale(1, 0),
		anchor = Vector2.new(1, 0),
		onClick = function()
			go(1)
		end,
	})
	local title: TextButton = Ui.new("TextButton", {
		Text = "",
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Size = UDim2.fromScale(0.68, 0.6),
		Position = UDim2.fromScale(0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = root,
	}, { Ui.corner(0.35), Ui.stroke(2.5) })
	title.Activated:Connect(function()
		Panels.toggle("zones")
	end)
	zoneTitle = Ui.text({
		Size = UDim2.fromScale(0.94, 0.8),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		maxText = 40,
		Parent = title,
	})
	wallBar = Ui.bar({
		parent = root,
		size = UDim2.fromScale(0.82, 0.3),
		position = UDim2.fromScale(0.5, 0.68),
		anchor = Vector2.new(0.5, 0),
		color = Ui.ORANGE,
	})
	for _, key in { "start", "zone", "wall" } do
		Store.on(key, paintZone)
	end
	skyChip = Ui.text({
		Size = UDim2.fromScale(0.17, 0.055),
		Position = UDim2.fromScale(0.885, 0.02),
		AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		maxText = 24,
		Visible = false,
		Parent = gui,
	})
	nyxButton = Ui.button({
		parent = gui,
		text = "",
		color = Ui.PURPLE,
		size = UDim2.fromScale(0.17, 0.075),
		position = UDim2.fromScale(0.885, 0.088),
		anchor = Vector2.new(1, 0),
		maxText = 26,
		onClick = function()
			local at = Sky.nyxAt(workspace:GetServerTimeNow())
			if workspace:GetServerTimeNow() >= at or Hud.nyxOpen then
				Net.fire("JoinNyx", Store.get("fighting") ~= true)
			end
		end,
	})
	nyxButton.root.Visible = false
end

--- La pelea está abierta (lo dice NyxView, que escucha al servidor).
Hud.nyxOpen = false

local function buildBottom()
	targetText = Ui.text({
		Size = UDim2.fromScale(0.4, 0.05),
		Position = UDim2.fromScale(0.5, 0.815),
		AnchorPoint = Vector2.new(0.5, 1),
		maxText = 26,
		Parent = gui,
	})
end

--- El combo es un contador vivo (Kit.Pop); al acabar la tirada recuenta lo ganado, enseña
--- el multiplicador y vuela hacia el dinero.
local function buildCombo()
	local count, best, money = 0, 0, 0
	RunView.Started:Connect(function()
		count, money = 0, 0
	end)
	RunView.Combo:Connect(function(combo: number)
		count = combo
		if Store.get("fighting") ~= true then
			Pop.combo(combo, best, Store.get("auto") == true)
		end
	end)
	Net.on("Catch", function(_species, _size, _mutation, _kept, cash: number)
		money += cash
	end)
	RunView.Ended:Connect(function()
		local animals = Config.Animals
		Pop.comboEnd(money, {
			mult = math.min(animals.comboMax, 1 + animals.comboStep * (count - 1)),
			target = cashPill,
		})
		best = math.max(best, count)
		count, money = 0, 0
	end)
end

--- Una vez por segundo: relojes, avisos y globos rojos.
local function tick()
	menu.tick()
	upgrades.tick()
	Dash.reveal(skyChip, unlocked("sky"))
	Dash.reveal(nyxButton.root, unlocked("sky"))
	Dash.paintBoosts(Config.Friends)
	menu.badge("rebirth", Hud.canRebirth())
	menu.badge("tops", Hud.affordableTop() ~= nil)

	local now = workspace:GetServerTimeNow()
	local weather = Sky.at(now)
	if weather then
		local kind = Sky.byId[weather.id]
		skyChip.Text = `{kind.icon} {Loc.t("sky_" .. kind.id)} {Fmt.clock(weather.endsAt - now)}`
		skyChip.TextColor3 = kind.color:Lerp(Ui.WHITE, 0.3)
	else
		local coming = Sky.forecast(now, 1)[1]
		local kind = Sky.byId[coming.id]
		skyChip.Text = `{kind.icon} {Loc.t("in_time", { t = Fmt.clock(coming.startsAt - now) })}`
		skyChip.TextColor3 = Ui.WHITE
	end
	if Hud.nyxOpen then
		nyxButton.setText(if Store.get("fighting") then Loc.t("nyx_leave") else Loc.t("nyx_join"))
		nyxButton.setColor(if Store.get("fighting") then Ui.GRAY else Ui.RED)
		if not Store.get("fighting") then
			nyxButton.pop()
		end
	else
		local left = Sky.nyxNext(now) - now
		nyxButton.setText(Loc.t("nyx_soon", { t = Fmt.clock(left) }))
		nyxButton.setColor(if left <= Config.Nyx.warn then Ui.RED else Ui.PURPLE)
	end

	local text = ""
	if not Store.get("fighting") and not RunView.isPlaying() then
		if Field.focus > 0 then
			text = "🎯 " .. (Field.describe(Field.focus) or "")
		elseif Field.focus == -1 then
			text = "🎯 " .. Loc.t("target_wall")
		elseif Store.number("launches") < 25 and Store.number("launches") > 3 then
			text = Loc.t("target_tip")
		end
	end
	targetText.Text = text
end

function Hud.canRebirth(): boolean
	local rebirths = Store.number("rebirths")
	return Store.number("zone") >= Economy.rebirthZone(rebirths)
		and Store.number("cash") >= Economy.rebirthCost(rebirths)
		and rebirths < Config.Rebirth.max
end

--- La mejor peonza que se puede pagar ahora y no se tiene.
function Hud.affordableTop(): string?
	local tops = Store.get("tops")
	if not tops then
		return nil
	end
	local best: string? = nil
	local power = (Tops.byId[Store.get("top") or "wood"] or Tops.byId.wood).power
	for _, top in Tops.list do
		if
			not top.how
			and not tops[top.id]
			and top.zone <= Store.number("zone")
			and top.price <= Store.number("cash")
			and top.power > power
		then
			best = top.id
			power = top.power
		end
	end
	return best
end

function Hud.start()
	gui = Ui.screen("Hud", 10)
	cashPill = Dash.money(gui)
	Dash.corner(gui)
	menu = Dash.menu(gui, MENU, unlocked)
	upgrades = Dash.upgrades(gui, UPGRADES, {
		cost = Economy.upgradeCost,
		max = Economy.upgradeMax,
		value = function(id: string, level: number): string
			return Fmt.short(Economy.upgradeValue(id, level))
		end,
	}, unlocked)
	buildTop()
	buildBottom()
	Pop.start()
	buildCombo()
	-- al abrir una zona nueva se juega en ella: menos pasos para quien empieza
	RunView.Ended:Connect(function()
		-- se gasta al usarla: después se puede volver a una zona anterior
		local follow = Hud.followFrontier
		Hud.followFrontier = false
		local zone, start = Store.number("zone"), Store.number("start")
		if follow and zone > start then
			Net.fire("SetStart", zone)
		end
	end)
	Store.on("zone", function(zone: number, old: number?)
		Hud.followFrontier = old ~= nil and Store.number("start") == old and zone == old + 1
	end)
	task.spawn(function()
		while true do
			if Store.isLoaded() then
				tick()
			end
			task.wait(0.5)
		end
	end)
	Field.FocusChanged:Connect(function()
		if Store.isLoaded() then
			tick()
		end
	end)
	-- en el estadio sobran las mejoras, la zona y los carteles de la tirada anterior
	Store.on("fighting", function(on: boolean)
		if on then
			Pop.clear()
			targetText.Text = ""
		end
		upgrades.show(not on)
		topBar.Visible = not on
	end)
end

--- Venía jugando en la última zona y acaba de abrir la siguiente.
Hud.followFrontier = false

return Hud
