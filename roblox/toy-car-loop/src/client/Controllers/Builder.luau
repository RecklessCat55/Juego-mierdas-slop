--!strict
--[[
	El editor de puertas: la pantalla donde se aprende el juego. Abajo, la tira
	SALIDA → puertas → META; arriba, la cuenta que hará el coche, paso a paso. Nada se
	compra, se quita ni se cambia sin ver antes cuánto dará cada vuelta. En medio
	queda libre la pista, con la puerta tocada resaltada.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Bulk = require(Shared.Kit.Bulk)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Gates = require(Shared.Gates)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local Signal = require(Shared.Kit.Signal)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Dash = require(Kit.Dash)
local Panels = require(Kit.Panels)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Hud = require(script.Parent.Hud)
local ParadeView = require(script.Parent.ParadeView)
local TrackView = require(script.Parent.TrackView)
local Turbo = require(script.Parent.Turbo)

local Parts = script.Parent.Parent.Builder
local Math = require(Parts.Math)
local Sheets = require(Parts.Sheets)
local Strip = require(Parts.Strip)

type Action = { button: Ui.Button, title: TextLabel, preview: TextLabel }

local Builder = {}

--- Se ha abierto (true) o cerrado (false).
Builder.Changed = Signal.new() :: Signal.Signal<boolean>
--- El jugador acaba de cambiar dos puertas de sitio.
Builder.Swapped = Signal.new() :: Signal.Signal<>

--- segundos que se queda escrito «antes → ahora» tras un cambio
local FLASH = 4
--- ancho de la ficha de la puerta, sola y haciendo sitio a «TODO»
local INFO_WIDE = UDim2.fromScale(0.45, 1)
local INFO_NARROW = UDim2.fromScale(0.355, 1)

local isOpen = false
local gui: ScreenGui
local calc: TextLabel
local lapLine: TextLabel
local chips: Frame
local actionBar: Frame
local prompt: TextLabel
local info: Frame
local infoName: TextLabel
local infoDesc: TextLabel
local upgrade: Action
local remove: Action
local all: Dash.All
--- la puerta y el nivel para los que se ha contado «TODO»
local allSlot: number? = nil
local allLevel: number? = nil
--- hasta cuándo no vuelve a salir: la compra aún va de camino
local allWait = 0
--- puerta de prueba para preguntar precios sin crear una tabla cada vez
local probe: Types.Gate = { k = "add", l = 1 }
local closeButton: Ui.Button
local bulbButton: Ui.Button

--- las puertas que se ven: las del servidor, o las ya cambiadas mientras contesta
local gates: { Types.Gate } = {}
local selected: number? = nil
local hovered: number? = nil
local hinted: { number } = {}
local sure = false
local pending = 0
local flash: { sec: boolean, from: number, to: number, till: number }? = nil
local comboShown = ""

-- ───────────────────────────── Cuentas ────────────────────────────

-- ───────────────────────────── Pintar ─────────────────────────────

local repaint: () -> ()

local function choose(slot: number?)
	selected = slot
	sure = false
	if not slot then
		table.clear(hinted)
	end
	TrackView.highlight(slot)
end

local function paintCalc(result: LapSim.Result, base: number, unit: number)
	local long = #gates > 6
	local parts: { string } = { `🚗 {Fmt.cash(base * unit)}` }
	for slot, gate in gates do
		local text = `<font color="{Math.effectColor(gate.k)}">{Math.effectOf(gates, result, base, unit, slot)}</font>`
		-- con muchas puertas, los parciales ya se leen debajo de cada tarjeta
		if not long then
			text ..= ` = {Fmt.cash(result.steps[slot] * unit)}`
		end
		table.insert(parts, text)
	end
	if #result.combos > 0 then
		local icons = ""
		for _, id in result.combos do
			icons ..= Gates.comboById[id].icon
		end
		local total = Fmt.cash(result.value * unit)
		table.insert(parts, `<font color="{Math.GOLD}">{icons}×{Math.times(result.combo)} = {total}</font>`)
	elseif long then
		table.insert(parts, `<font color="{Math.GOLD}">{Fmt.cash(result.value * unit)}</font>`)
	end
	calc.Text = table.concat(parts, " → ")
end

local function paintLap()
	local other = hovered
	if selected and other and other ~= selected and gates[other] then
		local list = table.clone(gates)
		list[selected], list[other] = list[other], list[selected]
		local sec, from, to = Math.change(gates, list)
		lapLine.Text = `⇄ {Math.lapTitle(gates, sec)} {Math.arrowText(from, to)}`
		return
	end
	local now = flash
	if now and os.clock() < now.till then
		lapLine.Text = `{Math.lapTitle(gates, now.sec)} {Math.arrowText(now.from, now.to)}`
		return
	end
	lapLine.Text = `{Math.lapTitle(gates, false)} {Fmt.cash(Economy.lapValue(Math.profile(gates)))}`
end

local function chip(order: number, text: string, color: Color3, click: () -> ())
	local button: TextButton = Ui.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = color,
		Size = UDim2.fromScale(0.32, 1),
		LayoutOrder = order,
		Parent = chips,
	}, { Ui.corner(0.45), Ui.stroke(2) })
	Ui.text({
		Text = text,
		Size = UDim2.fromScale(0.94, 0.86),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		maxText = 22,
		Parent = button,
	})
	button.Activated:Connect(function()
		click()
	end)
end

local function paintChips(result: LapSim.Result)
	local combo, add, from = Math.nearCombo(gates)
	local key = `{table.concat(result.combos, ",")}|{if combo then combo.id else ""}|{add}|{from}`
	if key == comboShown then
		return
	end
	comboShown = key
	for _, child in chips:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local function explain(id: string)
		Toast.show(`{Gates.comboById[id].icon} {Loc.t("combo_" .. id .. "_d")}`, "gold")
	end
	for order, id in result.combos do
		if order > 2 then
			break
		end
		local def = Gates.comboById[id]
		chip(order, `{def.icon} {Loc.t("combo_" .. id)} ×{Math.times(def.mult)}`, Ui.ORANGE, function()
			explain(id)
		end)
	end
	if combo and add then
		local name = `{combo.icon} {Loc.t("combo_" .. combo.id)}`
		local text = if from
			then Loc.t("bld_near_change", { combo = name, from = Gates.byId[from].icon, gate = Gates.byId[add].icon })
			else Loc.t("bld_near", { combo = name, gate = Gates.byId[add].icon })
		local id = combo.id
		chip(10, text, Ui.darker(Ui.PURPLE, 0.2), function()
			explain(id)
		end)
	end
end

local swap: (a: number, b: number) -> ()

local function tap(slot: number)
	if not gates[slot] then
		return
	end
	local first = selected
	if not first then
		Sfx.play("place")
		choose(slot)
	elseif first == slot then
		choose(nil)
	else
		swap(first, slot)
	end
	repaint()
end

local function gatePrice(level: number): number
	probe.l = level
	return Economy.gateUpCost(probe, Store.number("rebirths"))
end

--- Niveles que caben en el dinero para la puerta elegida: nivel final y cuántos son.
local function planAll(gate: Types.Gate): (number, number)
	probe.k = gate.k
	local level, count = Bulk.plan(gate.l, Config.Gates.maxLevel, Store.number("cash"), gatePrice)
	return level, count
end

local function paintAll()
	local gate = if selected then gates[selected] else nil
	local count = 0
	if gate and os.clock() >= allWait then
		local _, levels = planAll(gate)
		count = levels
	end
	all.set(count)
	info.Size = if all.root.Visible then INFO_NARROW else INFO_WIDE
end

local function upgradeAll()
	local slot = selected
	local gate = if slot then gates[slot] else nil
	if not slot or not gate then
		return
	end
	local level, count = planAll(gate)
	if count == 0 then
		return
	end
	sure = false
	Net.fire("UpGate", slot, true)
	Sfx.play("upgrade", 0.9 + level * 0.02)
	local card = Strip.card(slot)
	if card then
		Dash.jump(card.root, count)
	end
	allWait = os.clock() + 0.6
	all.set(0)
	info.Size = INFO_WIDE
end

local function paintActions()
	local slot = selected
	local gate = if slot then gates[slot] else nil
	local level = if gate then gate.l else nil
	-- otra puerta u otro nivel: se cuenta ya, sin esperar al siguiente repaso
	if slot ~= allSlot or level ~= allLevel then
		allSlot, allLevel, allWait = slot, level, 0
		paintAll()
	end
	prompt.Visible = gate == nil
	info.Visible = gate ~= nil
	upgrade.button.root.Visible = gate ~= nil
	remove.button.root.Visible = gate ~= nil
	if not slot or not gate then
		prompt.Text = Loc.t(if #gates > 1 then "bld_pick" else "bld_new")
		prompt.Visible = #gates > 1
		return
	end
	local rebirths, cash = Store.number("rebirths"), Store.number("cash")
	infoName.Text = `{Math.gateLabel(gate.k)} · {Loc.t("level_n", { n = gate.l })}`
	infoDesc.Text = Loc.t("gate_" .. gate.k .. "_d")
	if gate.l >= Config.Gates.maxLevel then
		upgrade.title.Text = Loc.t("bld_max")
		upgrade.preview.Text = ""
		upgrade.button.setColor(Ui.GRAY)
	else
		local cost = Economy.gateUpCost(gate, rebirths)
		local list = table.clone(gates)
		list[slot] = { k = gate.k, l = gate.l + 1 }
		local _, from, to = Math.change(gates, list)
		upgrade.title.Text = `⬆ {Loc.t("bld_upgrade")} {Fmt.cash(cost)}`
		upgrade.preview.Text = Math.arrowText(from, to)
		upgrade.button.setColor(if cash >= cost then Ui.GREEN else Ui.GRAY)
	end
	if #gates <= 1 then
		remove.title.Text = `🗑 {Loc.t("bld_remove")}`
		remove.preview.Text = ""
		remove.button.setColor(Ui.GRAY)
	else
		local list = table.clone(gates)
		table.remove(list, slot)
		local _, from, to = Math.change(gates, list)
		local back = Economy.gateRefund(gates, slot, rebirths)
		remove.title.Text = if sure then Loc.t("bld_sure") else `🗑 {Loc.t("bld_remove")} +{Fmt.cash(back)}`
		remove.preview.Text = Math.arrowText(from, to)
		remove.button.setColor(if sure then Ui.ORANGE else Ui.RED)
	end
end

local function paintBulb(base: number)
	local a, b = LapSim.hint(base, gates, #Math.garage())
	if a and b then
		local list = table.clone(gates)
		list[a], list[b] = list[b], list[a]
		local _, from, to = Math.change(gates, list)
		bulbButton.setText(`💡 +{math.max(1, math.floor((to / math.max(from, 1e-6) - 1) * 100 + 0.5))}%`)
		bulbButton.setColor(Ui.YELLOW)
	else
		bulbButton.setText("👌 " .. Loc.t("bld_no_idea"))
		bulbButton.setColor(Ui.GRAY)
	end
	bulbButton.root.Visible = #gates > 1
end

repaint = function()
	if not isOpen or not Store.isLoaded() then
		return
	end
	if selected and not gates[selected] then
		choose(nil)
	end
	local result, base, unit = Math.run(gates)
	Strip.paint(gates, result, base, unit, selected, hinted)
	Strip.arrange(gates, false)
	paintCalc(result, base, unit)
	paintChips(result)
	paintActions()
	paintBulb(base)
	paintLap()
	if Sheets.catalog.Visible then
		Sheets.paintCatalog(gates)
	end
	if Sheets.breakdown.Visible then
		Sheets.paintBreakdown(gates, result, base, unit)
	end
end

--- Cambia las puertas que se ven y apunta cuánto ha cambiado la vuelta.
local function show(list: { Types.Gate })
	if isOpen and #gates > 0 and Math.signature(list) ~= Math.signature(gates) then
		local sec, from, to = Math.change(gates, list)
		local mine = { sec = sec, from = from, to = to, till = os.clock() + FLASH }
		flash = mine
		Ui.pop(lapLine, 1.25)
		task.delay(FLASH + 0.05, function()
			if flash == mine and isOpen then
				paintLap()
			end
		end)
	end
	gates = list
end

swap = function(a: number, b: number)
	local list = table.clone(gates)
	list[a], list[b] = list[b], list[a]
	Net.fire("SwapGates", a, b)
	Sfx.play("swap")
	choose(nil)
	hovered = nil
	show(list)
	Strip.swap(gates, a, b)
	Builder.Swapped:Fire()
	pending += 1
	local mine = pending
	task.delay(1.5, function()
		-- el servidor no contestó (ritmo): se vuelve a lo que él diga
		if pending == mine then
			gates = Store.get("gates") or gates
			repaint()
		end
	end)
end

-- ─────────────────────────── Abrir y cerrar ───────────────────────

local function overlay(which: Frame?)
	Sheets.catalog.Visible = which == Sheets.catalog
	Sheets.breakdown.Visible = which == Sheets.breakdown
	if which then
		choose(nil)
		Sheets.forget()
		Ui.pop(which, 0.85)
		Sfx.play("open")
	end
	repaint()
end

local function sheetOpen(): boolean
	return Sheets.catalog.Visible or Sheets.breakdown.Visible
end

function Builder.isOpen(): boolean
	return isOpen
end

--- La puerta tocada (nil = ninguna).
function Builder.selected(): number?
	return selected
end

function Builder.catalogOpen(): boolean
	return Sheets.catalog.Visible
end

--- Tarjeta de la puerta puesta en `slot`, o el hueco para añadir una.
function Builder.slotButton(slot: number): GuiObject
	local card = Strip.card(slot)
	return if card then card.root else Strip.plus()
end

--- El «+» de la tira.
function Builder.addButton(): GuiObject
	return Strip.plus()
end

--- El botón de comprar esa puerta, en el catálogo.
function Builder.catalogButton(kind: string): GuiObject
	return Sheets.button(kind)
end

function Builder.closeButton(): GuiObject
	return closeButton.root
end

function Builder.bulbButton(): GuiObject
	return bulbButton.root
end

local function idea()
	local result, base = Math.run(gates)
	local a, b = LapSim.hint(base, gates, #Math.garage())
	if not a or not b then
		Toast.show("👌 " .. Loc.t("bld_no_idea"), "good")
		return
	end
	if sheetOpen() then
		overlay(nil)
	end
	choose(a)
	hinted = { a, b }
	-- el ejemplo, escrito arriba antes de tocar nada
	hovered = b
	Sfx.play("reward", 1.3, 0.5)
	repaint()
	Strip.reveal(a)
	for _, slot in hinted do
		local card = Strip.card(slot)
		if card and result.steps[slot] then
			card.pop()
		end
	end
end

local function back()
	if sheetOpen() then
		overlay(nil)
	elseif selected then
		choose(nil)
		repaint()
	else
		Builder.close()
	end
end

function Builder.close()
	if not isOpen then
		return
	end
	isOpen = false
	choose(nil)
	flash = nil
	gui.Enabled = false
	Sheets.catalog.Visible = false
	Sheets.breakdown.Visible = false
	GuiService.TouchControlsEnabled = true
	GuiService.SelectedObject = nil
	Hud.setBuilding(false)
	Turbo.show(true)
	ParadeView.show(true)
	if CameraRig.mode() == "build" then
		CameraRig.track()
	end
	Builder.Changed:Fire(false)
end

function Builder.open()
	if isOpen or not Store.isLoaded() or Store.get("racing") == true or CameraRig.mode() == "race" then
		return
	end
	isOpen = true
	Panels.close()
	gates = Store.get("gates") or {}
	selected, hovered, flash, comboShown = nil, nil, nil, "?"
	gui.Enabled = true
	Hud.setBuilding(true)
	Turbo.show(false)
	ParadeView.show(false)
	CameraRig.build()
	-- aquí no se anda: fuera el joystick y el salto
	GuiService.TouchControlsEnabled = false
	Sfx.play("open")
	repaint()
	Strip.rewind()
	local first = Strip.card(1)
	if UserInputService.GamepadEnabled and first then
		GuiService.SelectedObject = first.root
	end
	Builder.Changed:Fire(true)
end

-- ─────────────────────────── Construcción ─────────────────────────

local function panel(y: number, height: number, name: string): Frame
	return Ui.frame({
		Name = name,
		Size = UDim2.fromScale(0.98, height),
		Position = UDim2.fromScale(0.5, y),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.18,
		Parent = gui,
	}, { Ui.corner(0.16), Ui.stroke(2.5) })
end

local function buildTop()
	local function top(text: string, color: Color3, x: number, width: number, click: () -> ()): Ui.Button
		return Ui.button({
			parent = gui,
			text = text,
			color = color,
			size = UDim2.fromScale(width, 0.11),
			position = UDim2.fromScale(x, 0.015),
			anchor = Vector2.new(1, 0),
			maxText = 28,
			onClick = click,
		})
	end
	closeButton = top("✔ " .. Loc.t("bld_done"), Ui.GREEN, 0.992, 0.15, function()
		Builder.close()
	end)
	top("📊 " .. Loc.t("bld_best"), Ui.BLUE, 0.832, 0.19, function()
		overlay(if Sheets.breakdown.Visible then nil else Sheets.breakdown)
	end)
	bulbButton = top("💡", Ui.YELLOW, 0.632, 0.2, idea)

	local sum = panel(0.14, 0.255, "Sum")
	local function line(y: number, height: number, maxText: number): TextLabel
		return Ui.text({
			RichText = true,
			Size = UDim2.fromScale(0.97, height),
			Position = UDim2.fromScale(0.5, y),
			AnchorPoint = Vector2.new(0.5, 0),
			maxText = maxText,
			Parent = sum,
		})
	end
	calc = line(0.04, 0.56, 46)
	lapLine = line(0.64, 0.33, 28)

	chips = Ui.frame({
		Size = UDim2.fromScale(0.98, 0.07),
		Position = UDim2.fromScale(0.5, 0.405),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.01, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = chips,
	})
end

local function buildActions()
	actionBar = Ui.frame({
		Size = UDim2.fromScale(0.98, 0.15),
		Position = UDim2.fromScale(0.5, 0.57),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	prompt = Ui.text({
		Size = UDim2.fromScale(0.6, 0.46),
		Position = UDim2.fromScale(0.5, 1),
		AnchorPoint = Vector2.new(0.5, 1),
		maxText = 24,
		Parent = actionBar,
	})
	info = Ui.frame({
		Size = INFO_WIDE,
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.18,
		Visible = false,
		Parent = actionBar,
	}, { Ui.corner(0.2), Ui.stroke(2.5) })
	local function line(y: number, height: number, maxText: number, color: Color3): TextLabel
		return Ui.text({
			TextColor3 = color,
			Size = UDim2.fromScale(0.95, height),
			Position = UDim2.fromScale(0.5, y),
			AnchorPoint = Vector2.new(0.5, 0),
			maxText = maxText,
			Parent = info,
		})
	end
	infoName = line(0.04, 0.44, 28, Ui.YELLOW)
	infoDesc = line(0.5, 0.46, 22, Ui.WHITE)
	local function action(x: number, click: () -> ()): Action
		local button = Ui.button({
			parent = actionBar,
			color = Ui.GREEN,
			size = UDim2.fromScale(0.265, 1),
			position = UDim2.fromScale(x, 0),
			onClick = click,
		})
		button.root.Visible = false
		local function text(y: number, height: number, maxText: number): TextLabel
			return Ui.text({
				RichText = true,
				Size = UDim2.fromScale(0.95, height),
				Position = UDim2.fromScale(0.5, y),
				AnchorPoint = Vector2.new(0.5, 0),
				ZIndex = 4,
				maxText = maxText,
				Parent = button.face,
			})
		end
		return { button = button, title = text(0.04, 0.48, 28), preview = text(0.53, 0.43, 24) }
	end
	upgrade = action(0.46, function()
		local slot = selected
		local gate = if slot then gates[slot] else nil
		if not slot or not gate or gate.l >= Config.Gates.maxLevel then
			return
		end
		if Store.number("cash") < Economy.gateUpCost(gate, Store.number("rebirths")) then
			Toast.show(Loc.t("no_cash"), "bad")
			return
		end
		sure = false
		Sfx.play("upgrade", 0.9 + gate.l * 0.02)
		Net.fire("UpGate", slot, false)
	end)
	all = Dash.all(actionBar, upgrade.button.root, upgradeAll)
	all.root.Position = UDim2.fromScale(0.365, 0)
	all.root.Size = UDim2.fromScale(0.08, 1)
	remove = action(0.735, function()
		local slot = selected
		if not slot or #gates <= 1 then
			return
		end
		-- quitar pierde dinero: se pide dos veces
		if not sure then
			sure = true
			repaint()
			return
		end
		Net.fire("SellGate", slot)
		Sfx.play("cash")
		choose(nil)
		repaint()
	end)
end

local function buy(kind: string)
	if Store.number("cash") < Economy.gateCost(kind, #gates, Store.number("rebirths")) then
		Toast.show(Loc.t("no_cash"), "bad")
		return
	end
	Net.fire("AddGate", kind)
	Sfx.play("buy")
	overlay(nil)
end

function Builder.start()
	gui = Ui.screen("Builder", 30)
	gui.Enabled = false
	buildTop()
	buildActions()
	Strip.build(panel(0.73, 0.262, "Strip"), {
		tap = tap,
		add = function()
			overlay(Sheets.catalog)
		end,
		hover = function(slot: number?)
			hovered = slot
			if isOpen and selected then
				paintLap()
			end
		end,
	})
	Sheets.build(gui, {
		back = function()
			overlay(nil)
		end,
		buy = buy,
	})

	Hud.BuilderPressed:Connect(Builder.open)
	CameraRig.Changed:Connect(function(mode: CameraRig.Mode)
		if isOpen and mode ~= "build" then
			Builder.close()
		end
	end)
	-- tocar un sitio de la pista abre el editor: en una puerta, su tarjeta; en un hueco,
	-- el catálogo
	TrackView.SlotTapped:Connect(function(slot: number)
		if Panels.current() or Store.get("racing") == true then
			return
		end
		Builder.open()
		if not isOpen or sheetOpen() then
			return
		end
		if gates[slot] then
			tap(slot)
			Strip.reveal(slot)
		else
			overlay(Sheets.catalog)
		end
	end)
	-- G o Y abren y cierran; con el editor abierto, B vuelve atrás y X es la bombilla
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		if handled and input.UserInputType ~= Enum.UserInputType.Gamepad1 then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.G or key == Enum.KeyCode.ButtonY then
			if isOpen then
				Builder.close()
			elseif not Panels.current() then
				Builder.open()
			end
		elseif isOpen and key == Enum.KeyCode.ButtonB then
			back()
		elseif isOpen and key == Enum.KeyCode.ButtonX then
			idea()
		end
	end)

	Store.on("gates", function(list: { Types.Gate })
		pending += 1
		local bought = #list > #gates
		show(list)
		repaint()
		if bought and isOpen then
			for slot = 1, #list do
				local card = Strip.card(slot)
				if card then
					card.pop()
				end
			end
		end
	end)
	for _, key in { "cash", "garage", "up", "slots", "rebirths", "step", "best", "index", "perks", "layout" } do
		Store.on(key, repaint)
	end
	Store.on("racing", function(on: boolean)
		if on then
			Builder.close()
		end
	end)
	-- el dinero cambia sin parar: «TODO» se recalcula a su ritmo
	task.spawn(function()
		while true do
			task.wait(0.25)
			if isOpen then
				paintAll()
			end
		end
	end)
end

return Builder
