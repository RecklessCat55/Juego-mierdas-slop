--!strict
--[[
	La pantalla de juego. Mitad izquierda: dinero y menús. Derecha: mejoras (lo que
	más se pulsa, al lado del pulgar). Arriba: zona y muro. Pensada primero para un
	móvil en horizontal: nada importante bajo el joystick ni bajo el botón de saltar.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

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
local Guide = require(Kit.Guide)
local Loot = require(Kit.Loot)
local Panels = require(Kit.Panels)
local Pop = require(Kit.Pop)
local Sfx = require(Kit.Sfx)
local Show = require(Kit.Show)
local Store = require(Kit.Store)
local Tally = require(Kit.Tally)
local Tips = require(Kit.Tips)
local Ui = require(Kit.Ui)

local FeverView = require(script.Parent.FeverView)
local Field = require(script.Parent.Field)
local Launcher = require(script.Parent.Launcher)
local RunView = require(script.Parent.RunView)
local Stage = require(script.Parent.Stage)

local Hud = {}

local gui: ScreenGui
local cashPill: GuiObject
local menu: Dash.Menu
--- «Animales»: el botón de «Mis animales»
local petsButton: Ui.Button
--- «Duelo»: aparece con los primeros tres animales
local duelButton: Ui.Button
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
	return if id == "pets" then petsButton.root elseif id == "duel" then duelButton.root else menu.root(id)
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

--- Menos es más: cada cosa aparece cuando ya sirve para algo (de una en una, Dash.reveal).
--- Quien acaba de entrar sólo ve su dinero, la Fuerza y el botón de lanzar.
local function unlocked(id: string): boolean
	local step, zone = Store.number("step"), Store.number("zone")
	if Store.number("rebirths") > 0 or id == "power" then
		return true
	elseif id == "shop" then
		return zone >= 2
	elseif id == "spin" or id == "magnet" or id == "quests" or id == "sky" then
		return step >= 3 or zone >= 2
	elseif id == "gifts" or id == "daily" then
		return step >= 4 or zone >= 2
	elseif id == "pets" or id == "duel" then
		return amount(Store.get("pets")) + amount(Store.get("lodge")) >= 3
	elseif id == "pen" then
		return zone >= 2 or amount(Store.get("pets")) >= 5
	elseif id == "tops" then
		return zone >= 2 or amount(Store.get("tops")) > 1 or Hud.affordableTop() ~= nil
	elseif id == "index" then
		return amount(Store.get("index")) >= 3
	elseif id == "rebirth" then
		-- cuando ya sólo falta una zona para poder
		return zone >= Economy.rebirthZone(0) - 1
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

--- Como los de la rejilla del kit, pero fuera de ella: una quinta fila caería bajo el
--- joystick, así que va en una tercera columna, por debajo del medidor de Fiebre.
local function buildSide(icon: string, name: string, panel: string, color: Color3, x: number, y: number): Ui.Button
	local button = Ui.button({
		parent = gui,
		icon = icon,
		color = color,
		size = UDim2.fromScale(0.072, 0.131),
		position = UDim2.fromScale(x, y),
		onClick = function()
			Panels.toggle(panel)
		end,
	})
	button.label.Size = UDim2.fromScale(0.8, 0.56)
	button.label.Position = UDim2.fromScale(0.5, 0.36)
	Ui.text({
		Text = Loc.t(name),
		Size = UDim2.fromScale(0.92, 0.3),
		Position = UDim2.fromScale(0.5, 0.8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 4,
		maxText = 20,
		Parent = button.root,
	})
	Ui.new("UISizeConstraint", { MinSize = Vector2.new(44, 44), Parent = button.root })
	button.root.Visible = false
	return button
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
end

--- El combo es un contador vivo (Kit.Pop); al acabar la tirada, el recuento (Kit.Tally)
--- enseña lo ganado y los multiplicadores que ya lo han multiplicado.
local function buildCombo()
	local count, best, money, boosted, record, runs, round = 0, 0, 0, 0, 0, 0, 0
	RunView.Started:Connect(function()
		count, money, boosted = 0, 0, 0
		round += 1
		Tally.finish()
	end)
	RunView.Combo:Connect(function(combo: number)
		count = combo
		if Store.get("fighting") ~= true and Store.get("dueling") ~= true then
			Pop.combo(combo, best, Store.get("auto") == true)
		end
	end)
	Net.on("Catch", function(_species, _size, _mutation, _kept, cash: number, _new, _combo, mult: number?)
		money += cash
		-- lo que ha puesto la Fiebre
		boosted += cash - cash / (mult or 1)
	end)
	RunView.Ended:Connect(function()
		local mine = round
		-- los últimos cobros llegan un instante después
		task.delay(Config.Run.lag + 0.15, function()
			if mine ~= round or Store.get("fighting") == true or Store.get("dueling") == true then
				return
			end
			Pop.comboHide()
			if money <= 0 then
				-- tirada sólo contra el muro: se recuenta lo que queda de él
				local left = Store.number("wall")
				local max = Economy.wallHp(math.max(1, Store.number("zone")))
				if left > 0 and left < max then
					Pop.word(`🧱 {math.ceil(100 * left / max)}%`, "crack", { quiet = true })
					Sfx.play("crack")
					Show.mark(2, "wall_left")
				end
				return
			end
			local animals = Config.Animals
			local mults: { Tally.Mult } = {}
			local function mult(key: string, value: number, color: Color3)
				if value >= 1.05 then
					local text = string.gsub(string.format("%.1f", value), "%.0$", "")
					table.insert(mults, { text = Loc.t(key, { n = text }), value = value, color = color })
				end
			end
			mult("tally_combo", math.min(animals.comboMax, 1 + animals.comboStep * (count - 1)), Ui.YELLOW)
			mult("tally_fever", money / math.max(1, money - boosted), Ui.PINK)
			runs += 1
			local beaten = runs > 3 and money > record
			record = math.max(record, money)
			Loot.toCounter(cashPill, nil, Loot.tier(money, Store.number("cps")))
			Tally.play({
				total = money,
				mults = mults,
				record = if beaten then Loc.t("tally_record") else nil,
				small = Store.get("auto") == true,
				onRecord = function()
					local character = (Players.LocalPlayer :: Player).Character
					local root = character and character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						Stage.ring(root.Position, 2, 60, Ui.YELLOW, 0.7)
					end
				end,
			})
			best = math.max(best, count)
		end)
	end)
end

-- ---------------------------------------------------------------- escenario limpio
--- Conduciendo, lo que no hace falta sale de la pantalla («hidden»); con el automático
--- se queda a media transparencia («half») y opaco un rato si se toca; si no, «full».
local SLIDE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SOLID = 4
local NYX_SIZE, NYX_SMALL = UDim2.fromScale(0.17, 0.075), UDim2.fromScale(0.13, 0.06)

type Aside = {
	root: GuiObject,
	home: UDim2,
	away: UDim2,
	tween: Tween?,
	fade: boolean,
	--- transparencias de antes de fundirlo
	was: { { object: any, property: string, value: number } },
}

local asides: { Aside } = {}
local stage = "full"
local solidUntil = 0
--- ha cogido el volante en esta tirada automática: cuenta como conducida hasta que acabe
local taken = false

local function shade(aside: Aside, object: Instance)
	local function dim(property: string)
		local value = (object :: any)[property]
		if value < 1 then
			table.insert(aside.was, { object = object, property = property, value = value })
			local half = 1 - (1 - value) * 0.5
			(object :: any)[property] = half
		end
	end
	if object:IsA("GuiObject") then
		dim("BackgroundTransparency")
		if object:IsA("TextLabel") or object:IsA("TextButton") then
			dim("TextTransparency")
		end
	elseif object:IsA("UIStroke") then
		-- el contorno de letra sigue solo a su texto (Ui.outline)
		local parent = object.Parent
		local letters = parent and (parent:IsA("TextLabel") or parent:IsA("TextButton"))
		if not letters or object.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			dim("Transparency")
		end
	end
end

local function faded(aside: Aside, on: boolean)
	if not aside.fade or on == (#aside.was > 0) then
		return
	end
	if on then
		shade(aside, aside.root)
		for _, object in aside.root:GetDescendants() do
			shade(aside, object)
		end
	else
		for _, entry in aside.was do
			entry.object[entry.property] = entry.value
		end
		table.clear(aside.was)
	end
end

local function touched()
	solidUntil = os.clock() + SOLID
end

local function watch(object: Instance)
	if object:IsA("GuiButton") then
		object.MouseButton1Down:Connect(touched)
	end
end

--- Apunta algo que estorba al conducir. Sale por el lado del que está más cerca.
--- `fade` = false para lo que ya gestiona su propia transparencia.
function Hud.tidy(root: GuiObject, fade: boolean?)
	local home = root.Position
	local x, y = home.X.Scale, home.Y.Scale
	local away = if x < 0.3
		then home - UDim2.fromScale(0.45, 0)
		elseif x > 0.7 then home + UDim2.fromScale(0.45, 0)
		elseif y < 0.5 then home - UDim2.fromScale(0, 0.35)
		else home + UDim2.fromScale(0, 0.35)
	table.insert(asides, { root = root, home = home, away = away, fade = fade ~= false, was = {} })
	watch(root)
	for _, object in root:GetDescendants() do
		watch(object)
	end
end

--- Cómo está la pantalla ahora: «full», «half» o «hidden».
function Hud.stage(): string
	return stage
end

local function wanted(): string
	local playing = RunView.isPlaying()
	if not playing then
		taken = false
		return "full"
	end
	taken = taken or RunView.steering()
	local character = (Players.LocalPlayer :: Player).Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		Panels.current()
		or Store.get("fighting") == true
		or Store.get("dueling") == true
		or (humanoid and humanoid.Health <= 0)
	then
		return "full"
	end
	if Store.get("auto") ~= true or taken then
		return "hidden"
	end
	return if os.clock() < solidUntil then "full" else "half"
end

local function setStage()
	local next = wanted()
	if next == stage then
		return
	end
	local moved = (next == "hidden") ~= (stage == "hidden")
	stage = next
	if next == "hidden" then
		-- conduciendo no quedan globos
		Tips.dismiss()
		Guide.hush()
	end
	for _, aside in asides do
		faded(aside, next == "half")
		if moved then
			if aside.tween then
				aside.tween:Cancel()
			end
			local tween = TweenService:Create(
				aside.root,
				SLIDE,
				{ Position = if next == "hidden" then aside.away else aside.home }
			)
			aside.tween = tween
			tween:Play()
		end
	end
	if moved then
		Ui.tween(nyxButton.root, SLIDE, { Size = if next == "hidden" then NYX_SMALL else NYX_SIZE })
	end
end

--- Una vez por segundo: relojes, avisos y globos rojos.
local function tick()
	menu.tick()
	Dash.reveal(petsButton.root, unlocked("pets"))
	Dash.reveal(duelButton.root, unlocked("duel"))
	upgrades.tick()
	Dash.reveal(skyChip, unlocked("sky"))
	-- Nyx no abre ninguna ventana: su botón aparece (si no estaba) y late
	Dash.reveal(nyxButton.root, unlocked("sky") or Hud.nyxOpen)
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
	cashPill = Dash.money(gui, true)
	Dash.corner(gui)
	menu = Dash.menu(gui, MENU, unlocked)
	petsButton = buildSide("🐾", "pets_btn", "pets", Ui.ORANGE, 0.176, 0.669)
	-- encima y al lado: más abajo pisaría el medidor del tiro
	duelButton = buildSide("⚔️", "duel_btn", "duel", Ui.RED, 0.214, 0.525)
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
	Loot.setCounter(cashPill)
	FeverView.watch(Hud.upgradeButton)
	buildCombo()
	-- quedan el dinero, las gemas y el contador de Nyx; el resto se aparta al conducir
	for _, child in gui:GetChildren() do
		if child:IsA("GuiObject") and child ~= cashPill and child.Name ~= "Gems" and child ~= nyxButton.root then
			Hud.tidy(child)
		end
	end
	Hud.tidy(Launcher.autoButton())
	Hud.tidy(Launcher.autoBuyButton())
	Hud.tidy(Launcher.wallButton())
	RunService.Heartbeat:Connect(setStage)
	-- que se vea qué compra el automático
	Net.on("Bought", function(kind: string)
		Dash.jump(upgrades.root(kind), 12)
		Sfx.play("upgrade", 1.2, 0.35)
	end)
	-- al abrir una zona nueva se juega en ella: menos pasos para quien empieza
	--- la última zona que se ha pedido sola (su `start` puede no haber llegado aún)
	local asked = 0
	RunView.Ended:Connect(function()
		-- se gasta al usarla: después se puede volver a una zona anterior
		local follow = Hud.followFrontier
		Hud.followFrontier = false
		local zone, start = Store.number("zone"), Store.number("start")
		if follow and zone > start then
			asked = zone
			Net.fire("SetStart", zone)
		end
	end)
	-- quien jugaba en la última zona la sigue aunque en una tirada caigan varios muros
	-- (tras renacer): si no, se quedaba lanzando desde la primera y todo caía de un golpe
	Store.on("zone", function(zone: number, old: number?)
		if old == nil or zone <= old then
			Hud.followFrontier, asked = false, 0
			return
		end
		local start = Store.number("start")
		Hud.followFrontier = Hud.followFrontier or start == old or asked == old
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
