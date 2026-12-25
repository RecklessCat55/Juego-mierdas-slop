--!strict
--[[
	La pantalla de juego. Izquierda: dinero y menús. Derecha: mejoras y, debajo, el
	botón de las puertas. Abajo no hay nada: ahí van el joystick, el turbo y el salto.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Signal = require(Shared.Kit.Signal)

local Kit = script.Parent.Parent.Kit
local Common = require(Kit.Common)
local Dash = require(Kit.Dash)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local TrackView = require(script.Parent.TrackView)

local Hud = {}

--- Han pulsado el botón de las puertas (lo atiende Builder, que arranca después).
Hud.BuilderPressed = Signal.new() :: Signal.Signal<>

local gui: ScreenGui
local cashPill: GuiObject
local menu: Dash.Menu
local upgrades: Dash.Upgrades
local menuHolder: GuiObject
local builder: Ui.Button
local builderBadge: Frame
local building = false
--- lo ya enseñado no se vuelve a esconder aunque baje el dinero
local opened: { [string]: boolean } = {}
local couldRebirth = false
local ticks = 0

local UPGRADES: { Dash.Item } = {
	{ id = "engine", icon = "⚙️", color = Ui.RED },
	{ id = "speed", icon = "💨", color = Ui.BLUE },
	{ id = "cars", icon = "🚗", color = Ui.PURPLE },
}

local MENU: { Dash.Item } = {
	{ id = "shop", icon = "🛒", color = Ui.GREEN },
	{ id = "quests", icon = "📜", color = Ui.ORANGE },
	{ id = "gifts", icon = "🎁", color = Ui.PINK },
	{ id = "index", icon = "📖", color = Ui.PURPLE },
	{ id = "tracks", icon = "🏁", color = Ui.BLUE },
	{ id = "daily", icon = "📅", color = Ui.YELLOW },
	{ id = "rebirth", icon = "♻️", color = Ui.RED },
	{ id = "perks", icon = "💎", color = Ui.TEAL },
}

local function size(map: { [any]: any }?): number
	local count = 0
	if map then
		for _ in map do
			count += 1
		end
	end
	return count
end

local function level(kind: string): number
	local up = Store.get("up")
	return if up then up[kind] else 0
end

function Hud.cashTarget(): GuiObject?
	return cashPill
end

function Hud.upgradeButton(id: string): GuiObject
	return upgrades.root(id)
end

--- «builder» es el botón grande; el resto, los de la rejilla.
function Hud.menuButton(id: string): GuiObject
	if id == "builder" then
		return builder.root
	end
	return menu.root(id)
end

function Hud.canRebirth(): boolean
	local rebirths = Store.number("rebirths")
	return rebirths < Config.Rebirth.max and Store.number("cash") >= Economy.rebirthCost(rebirths)
end

local function rule(id: string): boolean
	local step, rebirths, cash = Store.number("step"), Store.number("rebirths"), Store.number("cash")
	local veteran = rebirths > 0 or step >= 9
	local gates = size(Store.get("gates"))
	if id == "engine" or id == "shop" then
		return true
	elseif id == "speed" then
		return veteran or step >= 3 or level("engine") >= 1
	elseif id == "cars" then
		return veteran or step >= 5 or cash >= Economy.upgradeCost("cars", level("cars"), rebirths)
	elseif id == "builder" then
		return veteran or step >= 3 or gates >= 2 or cash >= Economy.gateCost("add", 1, rebirths)
	elseif id == "quests" then
		return veteran or step >= 6 or Common.questReady()
	elseif id == "gifts" then
		return veteran or step >= 6 or Common.giftReady()
	elseif id == "daily" then
		return veteran or step >= 8
	elseif id == "index" then
		return veteran or size(Store.get("index")) >= 2
	elseif id == "tracks" or id == "rebirth" then
		return rebirths > 0 or cash >= Economy.rebirthCost(rebirths) * 0.05
	elseif id == "perks" then
		return veteran or Store.number("gems") >= Config.Perks.sale.cost
	end
	return true
end

local function unlocked(id: string): boolean
	if not opened[id] and Store.isLoaded() and rule(id) then
		opened[id] = true
	end
	return opened[id] == true
end

--- ¿Cabe una puerta más y se puede pagar la más barata?
local function canBuildMore(): boolean
	local gates = Store.get("gates")
	if not gates or #gates >= Store.number("slots") then
		return false
	end
	return Store.number("cash") >= Economy.gateCost("add", #gates, Store.number("rebirths"))
end

local function tick()
	ticks += 1
	menu.tick()
	upgrades.tick()
	Dash.reveal(builder.root, not building and unlocked("builder"))
	Dash.paintBoosts(Config.Friends)
	builderBadge.Visible = canBuildMore()
	local can = Hud.canRebirth()
	menu.badge("rebirth", can)
	menu.badge("tracks", false)
	if can and unlocked("rebirth") then
		if not couldRebirth then
			couldRebirth = true
			Toast.show(Loc.t("hud_can_rebirth"), "epic")
		end
		if ticks % 4 == 0 then
			Ui.pop(menu.root("rebirth"), 1.2)
		end
	elseif not can then
		couldRebirth = false
	end
end

--- El editor de puertas necesita la pantalla: queda sólo el dinero.
function Hud.setBuilding(on: boolean)
	if building == on then
		return
	end
	building = on
	for _, child in gui:GetChildren() do
		if child:IsA("GuiObject") and child ~= cashPill and child ~= builder.root then
			-- se recuerda cómo estaba cada cosa para dejarla igual al volver
			if on then
				child:SetAttribute("WasVisible", child.Visible)
				child.Visible = false
			else
				child.Visible = child:GetAttribute("WasVisible") ~= false
			end
		end
	end
	upgrades.show(not on)
	builder.root.Visible = not on and unlocked("builder")
end

--- Todo lo del dinero en la columna izquierda: arriba en el centro queda el fondo de
--- la pista, y con las gemas allí la cámara tendría que alejarse.
local function compactMoney()
	for _, child in gui:GetChildren() do
		if child:IsA("Frame") and child ~= cashPill then
			child.Position = UDim2.fromScale(0.008, 0.133)
			child.Size = UDim2.fromScale(0.096, 0.062)
		elseif child:IsA("TextLabel") then
			if child.TextColor3 == Ui.YELLOW then
				-- potenciadores activos: debajo de los menús
				child.Position = UDim2.fromScale(0.01, 0.668)
				child.Size = UDim2.fromScale(0.228, 0.085)
			else
				child.Position = UDim2.fromScale(0.11, 0.137)
				child.Size = UDim2.fromScale(0.128, 0.055)
			end
		end
	end
end

local function buildBuilderButton()
	builder = Ui.button({
		parent = gui,
		icon = "🧩",
		text = Loc.t("builder"),
		color = Ui.ORANGE,
		size = UDim2.fromScale(0.19, 0.118),
		position = UDim2.fromScale(0.992, 0.47),
		anchor = Vector2.new(1, 0),
		onClick = function()
			Hud.BuilderPressed:Fire()
		end,
	})
	builder.root.Visible = false
	builderBadge = Ui.frame({
		Size = UDim2.fromScale(0.3, 0.45),
		Position = UDim2.fromScale(0.02, 0.05),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.RED,
		Visible = false,
		ZIndex = 6,
		Parent = builder.root,
	}, { Ui.corner(0.5), Ui.stroke(2, Ui.WHITE), Ui.aspect(1) })
	Ui.text({ Text = "!", ZIndex = 7, Parent = builderBadge })
end

function Hud.start()
	gui = Ui.screen("Hud", 10)
	cashPill = Dash.money(gui)
	TrackView.moneyTarget(cashPill)
	compactMoney()
	Dash.corner(gui)
	menu = Dash.menu(gui, MENU, unlocked)
	for _, child in gui:GetChildren() do
		local grid = child:FindFirstChildOfClass("UIGridLayout")
		if child:IsA("GuiObject") and grid then
			-- tres columnas: con dos, las filas bajas acababan bajo el joystick
			menuHolder = child
			menuHolder.Size = UDim2.fromScale(0.23, 0.46)
			grid.CellSize = UDim2.fromScale(0.31, 0.285)
			grid.CellPadding = UDim2.fromScale(0.035, 0.04)
		end
	end
	upgrades = Dash.upgrades(gui, UPGRADES, {
		cost = function(id: string, at: number): number
			return Economy.upgradeCost(id, at, Store.number("rebirths"))
		end,
		max = Economy.upgradeMax,
		value = function(id: string, at: number): string
			local value = Economy.upgradeValue(id, at)
			if id == "cars" then
				-- con los sitios de más (pase) incluidos
				local extra = Store.number("spots") - Economy.upgradeValue("cars", level("cars"))
				return tostring(value + math.max(0, extra))
			end
			-- dos decimales: con uno, el primer nivel parecería no hacer nada
			if value < 10 then
				return "x" .. (string.gsub(string.format("%.2f", value), "%.00$", ""))
			end
			return "x" .. Fmt.short(value)
		end,
	}, unlocked)
	-- la columna de mejoras sube para dejar sitio a las puertas, encima del turbo
	local column = upgrades.root("engine").Parent
	if column and column:IsA("GuiObject") then
		column.Position = UDim2.fromScale(0.992, 0.115)
		column.Size = UDim2.fromScale(0.19, 0.47)
	end
	buildBuilderButton()
	Store.on("racing", function(on: boolean)
		gui.Enabled = not on
	end)
	task.spawn(function()
		while true do
			if Store.isLoaded() then
				tick()
			end
			task.wait(0.5)
		end
	end)
	Store.Loaded:Connect(function()
		tick()
	end)
end

return Hud
