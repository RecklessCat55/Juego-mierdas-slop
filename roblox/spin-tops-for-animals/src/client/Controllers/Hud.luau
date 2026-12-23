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
local Common = require(Kit.Common)
local Counter = require(Kit.Counter)
local Panels = require(Kit.Panels)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Field = require(script.Parent.Field)
local RunView = require(script.Parent.RunView)

local Hud = {}

local gui: ScreenGui
local cashPill: Frame
local cashText: TextLabel
local upgrades: { [string]: { button: Ui.Button, level: TextLabel, cost: TextLabel } } = {}
local menu: { [string]: { button: Ui.Button, badge: Frame } } = {}
local topBar: Frame
local zoneTitle: TextLabel
local wallBar: any
local previous: Ui.Button
local following: Ui.Button
local skyChip: TextLabel
local nyxButton: Ui.Button
local boostChip: TextLabel
local targetText: TextLabel
local comboText: TextLabel

local UPGRADES = {
	{ id = "power", icon = "💪", color = Ui.RED },
	{ id = "spin", icon = "🌀", color = Ui.BLUE },
	{ id = "magnet", icon = "🧲", color = Ui.PURPLE },
	{ id = "pen", icon = "🏡", color = Ui.TEAL },
}

function Hud.cashTarget(): GuiObject?
	return cashPill
end

function Hud.upgradeButton(id: string): GuiObject
	return upgrades[id].button.root
end

function Hud.menuButton(id: string): GuiObject
	menu[id].button.root.Visible = true
	return menu[id].button.root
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

--- Lo enseña con un saltito la primera vez que se abre (no al cargar la partida).
local settled = false
local function reveal(id: string, object: GuiObject)
	if object.Visible or not unlocked(id) then
		return
	end
	object.Visible = true
	if settled then
		Ui.pop(object, 1.5)
		Sfx.play("open")
	end
end

local function pill(position: UDim2, size: UDim2, icon: string, color: Color3): (Frame, TextLabel)
	local root = Ui.frame({
		Size = size,
		Position = position,
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.25,
		Parent = gui,
	}, { Ui.corner(0.45), Ui.stroke(2.5) })
	Ui.text({
		Text = icon,
		stroke = false,
		Size = UDim2.fromScale(0.2, 0.84),
		Position = UDim2.fromScale(0.02, 0.08),
		Parent = root,
	})
	local label = Ui.text({
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(0.74, 0.9),
		Position = UDim2.fromScale(0.235, 0.05),
		maxText = 46,
		Parent = root,
	})
	return root, label
end

local function buildMoney()
	cashPill, cashText = pill(UDim2.fromScale(0.008, 0.01), UDim2.fromScale(0.215, 0.115), "💵", Ui.GREEN)
	local counter = Counter.new(function(value: number)
		cashText.Text = Fmt.cash(value)
	end)
	local first = true
	Store.on("cash", function(value: number)
		counter.set(value, first)
		first = false
	end)
	local rate = Ui.text({
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(0.13, 0.055),
		Position = UDim2.fromScale(0.02, 0.13),
		TextColor3 = Ui.WHITE,
		maxText = 24,
		Parent = gui,
	})
	Store.on("cps", function(value: number)
		rate.Text = `+{Fmt.cash(value)}/s`
	end)
	local _, gems = pill(UDim2.fromScale(0.232, 0.018), UDim2.fromScale(0.115, 0.09), "💎", Ui.TEAL)
	Store.on("gems", function(value: number)
		gems.Text = Fmt.short(value)
	end)
	boostChip = Ui.text({
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.24, 0.05),
		Position = UDim2.fromScale(0.15, 0.132),
		maxText = 22,
		Parent = gui,
	})
end

local function buildMenu()
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.16, 0.62),
		Position = UDim2.fromScale(0.008, 0.2),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromScale(0.45, 0.212),
		CellPadding = UDim2.fromScale(0.06, 0.04),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local items: { { id: string, icon: string, key: string, color: Color3, click: (() -> ())? } } = {
		{ id = "shop", icon = "🛒", key = "shop", color = Ui.GREEN },
		{ id = "tops", icon = "🌀", key = "tops", color = Ui.BLUE },
		{ id = "quests", icon = "📜", key = "quests", color = Ui.ORANGE },
		{ id = "gifts", icon = "🎁", key = "gifts", color = Ui.PINK },
		{ id = "index", icon = "📖", key = "index", color = Ui.PURPLE },
		{ id = "rebirth", icon = "♻️", key = "rebirth", color = Ui.RED },
		{ id = "perks", icon = "💎", key = "perks", color = Ui.TEAL },
		{ id = "daily", icon = "📅", key = "daily", color = Ui.YELLOW },
	}
	for order, item in items do
		local button = Ui.button({
			parent = holder,
			icon = item.icon,
			color = item.color,
			order = order,
			onClick = function()
				Panels.toggle(item.id)
			end,
		})
		button.label.Size = UDim2.fromScale(0.8, 0.56)
		button.label.Position = UDim2.fromScale(0.5, 0.36)
		button.root.Visible = item.id == "shop"
		Ui.text({
			Text = Loc.t(item.key),
			Size = UDim2.fromScale(0.92, 0.3),
			Position = UDim2.fromScale(0.5, 0.8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 4,
			maxText = 20,
			Parent = button.root,
		})
		local badge = Ui.frame({
			Size = UDim2.fromScale(0.34, 0.34),
			Position = UDim2.fromScale(0.95, 0.05),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ui.RED,
			Visible = false,
			ZIndex = 6,
			Parent = button.root,
		}, { Ui.corner(0.5), Ui.stroke(2, Ui.WHITE), Ui.aspect(1) })
		Ui.text({ Text = "!", ZIndex = 7, Parent = badge })
		menu[item.id] = { button = button, badge = badge }
	end
	Ui.button({
		parent = gui,
		icon = "⚙️",
		color = Ui.GRAY,
		size = UDim2.fromScale(0.05, 0.09),
		aspect = 1,
		position = UDim2.fromScale(0.992, 0.012),
		anchor = Vector2.new(1, 0),
		onClick = function()
			Panels.toggle("settings")
		end,
	})
	Ui.button({
		parent = gui,
		icon = "👥",
		color = Ui.BLUE,
		size = UDim2.fromScale(0.05, 0.09),
		aspect = 1,
		position = UDim2.fromScale(0.94, 0.012),
		anchor = Vector2.new(1, 0),
		onClick = Common.invite,
	})
end

--- Cuántas mejoras seguidas se pueden pagar (para el «×n» del botón).
local function paintUpgrades()
	local levels = Store.get("up")
	if not levels then
		return
	end
	local cash = Store.number("cash")
	for _, item in UPGRADES do
		local view = upgrades[item.id]
		local level = levels[item.id]
		local value = Economy.upgradeValue(item.id, level)
		view.level.Text = `{Loc.t("up_" .. item.id)} {Fmt.short(value)}`
		if level >= Economy.upgradeMax(item.id) then
			view.cost.Text = Loc.t("max")
			view.button.setColor(Ui.GRAY)
		else
			local cost = Economy.upgradeCost(item.id, level)
			view.cost.Text = Fmt.cash(cost)
			view.button.setColor(if cash >= cost then item.color else Ui.GRAY)
			view.cost.TextColor3 = if cash >= cost then Ui.WHITE else Color3.fromRGB(255, 190, 190)
		end
	end
end

--- Mantener pulsado compra sin parar.
local function holdToBuy(button: Ui.Button, id: string)
	local token = 0
	local function buy()
		local levels = Store.get("up")
		if levels and levels[id] < Economy.upgradeMax(id) then
			local before = Store.number("cash")
			if before >= Economy.upgradeCost(id, levels[id]) then
				Net.fire("Upgrade", id, false)
				Sfx.play("upgrade", 0.9 + math.min(levels[id], 60) * 0.012)
				button.pop()
				return true
			end
		end
		return false
	end
	button.root.MouseButton1Down:Connect(function()
		token += 1
		local mine = token
		if not buy() then
			Sfx.play("deny")
			return
		end
		task.wait(0.32)
		while token == mine and buy() do
			task.wait(0.13)
		end
	end)
	local function stop()
		token += 1
	end
	button.root.MouseButton1Up:Connect(stop)
	button.root.MouseLeave:Connect(stop)
	-- mando
	button.root.Activated:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			buy()
		end
	end)
end

local function buildUpgrades()
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.19, 0.5),
		Position = UDim2.fromScale(0.992, 0.2),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Ui.new("UIListLayout", {
		Padding = UDim.new(0.022, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	for order, item in UPGRADES do
		local button = Ui.button({
			parent = holder,
			color = item.color,
			order = order,
			size = UDim2.fromScale(1, 0.232),
		})
		button.root.Visible = item.id == "power"
		Ui.text({
			Text = item.icon,
			stroke = false,
			Size = UDim2.fromScale(0.24, 0.72),
			Position = UDim2.fromScale(0.02, 0.12),
			ZIndex = 4,
			Parent = button.face,
		})
		local level = Ui.text({
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.7, 0.42),
			Position = UDim2.fromScale(0.28, 0.06),
			ZIndex = 4,
			maxText = 26,
			Parent = button.face,
		})
		local cost = Ui.text({
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.7, 0.46),
			Position = UDim2.fromScale(0.28, 0.47),
			ZIndex = 4,
			maxText = 30,
			Parent = button.face,
		})
		upgrades[item.id] = { button = button, level = level, cost = cost }
		holdToBuy(button, item.id)
	end
	Store.on("up", paintUpgrades)
	Store.on("cash", paintUpgrades)
end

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
	comboText = Ui.text({
		FontFace = Ui.TITLE,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.3, 0.1),
		Position = UDim2.fromScale(0.5, 0.3),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextTransparency = 1,
		stroke = 3,
		maxText = 64,
		Parent = gui,
	})
	RunView.Combo:Connect(function(combo: number)
		if combo >= 2 then
			comboText.Text = Loc.t("combo", { n = combo })
			comboText.TextTransparency = 0
			comboText.TextColor3 = if combo >= 8 then Ui.PINK elseif combo >= 5 then Ui.ORANGE else Ui.YELLOW
			Ui.pop(comboText, 1.35)
		end
	end)
	RunView.Ended:Connect(function()
		Ui.tween(comboText, Ui.SMOOTH, { TextTransparency = 1 })
	end)
end

--- Una vez por segundo: relojes, avisos y globos rojos.
local function tick()
	for id, view in menu do
		reveal(id, view.button.root)
	end
	if Store.get("fighting") ~= true then
		for id, view in upgrades do
			reveal(id, view.button.root)
		end
	end
	reveal("sky", skyChip)
	reveal("sky", nyxButton.root)
	settled = true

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
	local at = Sky.nyxAt(now)
	if Hud.nyxOpen then
		nyxButton.setText(if Store.get("fighting") then Loc.t("nyx_leave") else Loc.t("nyx_join"))
		nyxButton.setColor(if Store.get("fighting") then Ui.GRAY else Ui.RED)
		if not Store.get("fighting") then
			nyxButton.pop()
		end
	else
		local left = math.max(0, at - now)
		nyxButton.setText(Loc.t("nyx_soon", { t = Fmt.clock(left) }))
		nyxButton.setColor(if left <= Config.Nyx.warn then Ui.RED else Ui.PURPLE)
	end

	local parts: { string } = {}
	for id, seconds in Store.get("boosts") or {} do
		table.insert(parts, `⚡{Loc.t("boost_" .. id)} {Fmt.clock(seconds)}`)
	end
	local partyUntil = workspace:GetAttribute("Boost_party")
	if type(partyUntil) == "number" and partyUntil > os.time() then
		table.insert(parts, `🎉x2 {Fmt.clock(partyUntil - os.time())}`)
	end
	local friends = Store.number("friends")
	if friends > 0 then
		local percent = math.min(friends, Config.Friends.maxFriends) * Config.Friends.perFriend * 100
		table.insert(parts, `👥+{math.floor(percent)}%`)
	end
	boostChip.Text = table.concat(parts, " ")

	menu.quests.badge.Visible = Common.questReady()
	menu.gifts.badge.Visible = Common.giftReady()
	local daily = Store.get("daily")
	menu.daily.badge.Visible = daily ~= nil and daily.ready == true
	menu.rebirth.badge.Visible = Hud.canRebirth()
	menu.tops.badge.Visible = Hud.affordableTop() ~= nil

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
	buildMoney()
	buildMenu()
	buildUpgrades()
	buildTop()
	buildBottom()
	-- al abrir una zona nueva se juega en ella: menos pasos para quien empieza
	RunView.Ended:Connect(function()
		local zone, start = Store.number("zone"), Store.number("start")
		if zone > start and Hud.followFrontier then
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
	-- en el estadio sobran las mejoras y la zona
	Store.on("fighting", function(on: boolean)
		for id, view in upgrades do
			view.button.root.Visible = not on and unlocked(id)
		end
		topBar.Visible = not on
	end)
end

--- Venía jugando en la última zona y acaba de abrir la siguiente.
Hud.followFrontier = false

return Hud
