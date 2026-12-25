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

type Card = {
	button: Ui.Button,
	icon: TextLabel,
	effect: TextLabel,
	level: TextLabel,
	footer: Frame,
	value: TextLabel,
	ring: Frame,
	bulb: TextLabel,
}
type Choice = { root: Frame, preview: TextLabel, button: Ui.Button }
type Action = { button: Ui.Button, title: TextLabel, preview: TextLabel }

local Builder = {}

--- Se ha abierto (true) o cerrado (false).
Builder.Changed = Signal.new() :: Signal.Signal<boolean>
--- El jugador acaba de cambiar dos puertas de sitio.
Builder.Swapped = Signal.new() :: Signal.Signal<>

local GOOD, BAD, GOLD = "#7CFF8A", "#FF8A8A", "#FFE14C"
--- segundos que se queda escrito «antes → ahora» tras un cambio
local FLASH = 4

local isOpen = false
local gui: ScreenGui
local calc: TextLabel
local lapLine: TextLabel
local chips: Frame
local strip: ScrollingFrame
local startCard: Frame
local startValue: TextLabel
local finishCard: Frame
local finishValue: TextLabel
local plus: Ui.Button
local plusText: TextLabel
local arrows: { TextLabel } = {}
local cards: { Card } = {}
local actionBar: Frame
local prompt: TextLabel
local info: Frame
local infoName: TextLabel
local infoDesc: TextLabel
local upgrade: Action
local remove: Action
local closeButton: Ui.Button
local bulbButton: Ui.Button
local catalog: Frame
local choices: { [string]: Choice } = {}
local breakdown: Frame
local breakdownList: ScrollingFrame? = nil
local breakdownShown = ""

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

local function signature(list: { Types.Gate }): string
	local parts: { string } = {}
	for index, gate in list do
		parts[index] = gate.k .. gate.l
	end
	return table.concat(parts, " ")
end

local function garage(): { Types.Car }
	local list = Store.get("garage")
	return if list and #list > 0 then list else { { c = "woody", z = 1, m = 1 } }
end

--- El perfil tal y como lo necesita Economy, con las puertas que se quieran probar.
local function profile(list: { Types.Gate }): any
	local up = Store.get("up") or { engine = 0, speed = 0, cars = 0 }
	return {
		engine = up.engine,
		speed = up.speed,
		cars = up.cars,
		garage = garage(),
		gates = list,
		layout = math.max(1, Store.number("layout")),
		index = Store.get("index") or {},
		rebirths = Store.number("rebirths"),
		perks = Store.get("perks") or { cash = 0, turbo = 0, sale = 0, offline = 0 },
	}
end

--- Qué cambia al pasar a `list`: lo que da una vuelta o, si cambia la velocidad,
--- lo que entra por segundo (con la puerta de viento una vuelta vale lo mismo).
local function change(list: { Types.Gate }, from: { Types.Gate }?): (boolean, number, number)
	local before = from or gates
	if math.abs(LapSim.speed(list) - LapSim.speed(before)) > 1e-6 then
		return true, Economy.baseIncome(profile(before)), Economy.baseIncome(profile(list))
	end
	return false, Economy.lapValue(profile(before)), Economy.lapValue(profile(list))
end

local function tint(from: number, to: number): string?
	if to > from * 1.0001 then
		return GOOD
	elseif to < from * 0.9999 then
		return BAD
	end
	return nil
end

local function arrowText(from: number, to: number): string
	local color = tint(from, to)
	local text = Fmt.cash(to)
	if color then
		text = `<font color="{color}">{text}</font>`
	end
	return `{Fmt.cash(from)} → {text}`
end

local function lapTitle(sec: boolean): string
	local count = #garage()
	if sec then
		return Loc.t("bld_sec")
	end
	local title = if count > 1 then Loc.t("bld_lap_all", { n = count }) else Loc.t("bld_lap")
	-- la media cuenta la vuelta fiesta, así que no cuadra con la suma de arriba
	for _, gate in gates do
		if gate.k == "jackpot" then
			return "🎉 " .. title
		end
	end
	return title
end

local function times(value: number): string
	if value >= 10 then
		return Fmt.short(value)
	end
	local text = string.format("%.2f", value)
	text = string.gsub(text, "0+$", "")
	return (string.gsub(text, "%.$", ""))
end

local function run(list: { Types.Gate }, lap: number?): (LapSim.Result, number, number)
	local cars = garage()
	local base = Economy.carValue(cars[1])
	return LapSim.run(base, list, #cars, lap or 1), base, Economy.unit(profile(list))
end

--- Lo que hace la puerta `slot` al coche, escrito como se lee: «+$5» o «×2».
local function effectOf(list: { Types.Gate }, result: LapSim.Result, base: number, unit: number, slot: number): string
	local gate = list[slot]
	local before = if slot > 1 then result.steps[slot - 1] else base
	local after = result.steps[slot]
	if gate.k == "boost" then
		return `💨+{math.floor(LapSim.power("boost", gate.l) * 100 + 0.5)}%`
	end
	local sums = gate.k == "add" or (gate.k == "echo" and slot > 1 and list[slot - 1].k == "add")
	if sums then
		return "+" .. Fmt.cash((after - before) * unit)
	end
	return "×" .. times(if before > 0 then after / before else 1)
end

local function effectColor(kind: string): string
	return if kind == "add" then GOOD elseif kind == "boost" then "#8FD8FF" else "#FFB347"
end

--- La combinación que no está y cuya falta es de una sola puerta: primero añadiendo;
--- si no caben más, cambiando una.
local function nearCombo(): (Gates.Combo?, string?, string?)
	if #gates == 0 then
		return nil, nil, nil
	end
	local active: { [string]: boolean } = {}
	for _, id in LapSim.combos(gates) do
		active[id] = true
	end
	local kinds = LapSim.kinds(gates)
	local available: { string } = {}
	for _, def in Gates.list do
		local count = 0
		for _, kind in kinds do
			count += if kind == def.id then 1 else 0
		end
		if def.rebirths <= Store.number("rebirths") and (not def.limit or count < def.limit) then
			table.insert(available, def.id)
		end
	end
	local best: Gates.Combo?, add: string?, from: string? = nil, nil, nil
	local function try(trial: { string }, kind: string, old: string?)
		for _, combo in Gates.combos do
			if
				not active[combo.id]
				and (best == nil or combo.mult > (best :: Gates.Combo).mult)
				and combo.test(trial)
			then
				best, add, from = combo, kind, old
			end
		end
	end
	if #gates < Store.number("slots") then
		for _, kind in available do
			for at = 1, #kinds + 1 do
				local trial = table.clone(kinds)
				table.insert(trial, at, kind)
				try(trial, kind, nil)
			end
		end
	else
		for at = 1, #kinds do
			for _, kind in available do
				if kind ~= kinds[at] then
					local trial = table.clone(kinds)
					trial[at] = kind
					try(trial, kind, kinds[at])
				end
			end
		end
	end
	return best, add, from
end

local function gateLabel(kind: string): string
	return `{Gates.byId[kind].icon} {Loc.t("gate_" .. kind)}`
end

--- Las puertas tras comprar una de este tipo, donde la va a poner el servidor.
local function after(kind: string): { Types.Gate }
	local list = table.clone(gates)
	local lesson = kind == "mult" and Store.number("step") < 5 and #list == 1 and list[1].k == "add"
	table.insert(list, if lesson then 1 else #list + 1, { k = kind, l = 1 })
	return list
end

local function count(kind: string): number
	local total = 0
	for _, gate in gates do
		total += if gate.k == kind then 1 else 0
	end
	return total
end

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
		local text = `<font color="{effectColor(gate.k)}">{effectOf(gates, result, base, unit, slot)}</font>`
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
		table.insert(parts, `<font color="{GOLD}">{icons}×{times(result.combo)} = {total}</font>`)
	elseif long then
		table.insert(parts, `<font color="{GOLD}">{Fmt.cash(result.value * unit)}</font>`)
	end
	calc.Text = table.concat(parts, " → ")
end

local function paintLap()
	local other = hovered
	if selected and other and other ~= selected and gates[other] then
		local list = table.clone(gates)
		list[selected], list[other] = list[other], list[selected]
		local sec, from, to = change(list)
		lapLine.Text = `⇄ {lapTitle(sec)} {arrowText(from, to)}`
		return
	end
	local now = flash
	if now and os.clock() < now.till then
		lapLine.Text = `{lapTitle(now.sec)} {arrowText(now.from, now.to)}`
		return
	end
	lapLine.Text = `{lapTitle(false)} {Fmt.cash(Economy.lapValue(profile(gates)))}`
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
	local combo, add, from = nearCombo()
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
		chip(order, `{def.icon} {Loc.t("combo_" .. id)} ×{times(def.mult)}`, Ui.ORANGE, function()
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

--- Un hueco de la tira (salida, meta).
local function flag(icon: string, title: string, color: Color3): (Frame, TextLabel)
	local root = Ui.frame({
		BackgroundColor3 = color,
		Parent = strip,
	}, { Ui.corner(0.16), Ui.stroke(2.5) })
	Ui.text({
		Text = icon,
		stroke = false,
		Size = UDim2.fromScale(0.8, 0.38),
		Position = UDim2.fromScale(0.5, 0.05),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = root,
	})
	Ui.text({
		Text = title,
		Size = UDim2.fromScale(0.92, 0.24),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 22,
		Parent = root,
	})
	local value = Ui.text({
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.92, 0.26),
		Position = UDim2.fromScale(0.5, 0.71),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 30,
		Parent = root,
	})
	return root, value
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

local function newCard(): Card
	local card: Card
	local button = Ui.button({
		parent = strip,
		color = Ui.BLUE,
		onClick = function()
			local slot = table.find(cards, card)
			if slot then
				tap(slot)
			end
		end,
	})
	local face = button.face
	local function label(y: number, height: number, maxText: number): TextLabel
		return Ui.text({
			Size = UDim2.fromScale(0.94, height),
			Position = UDim2.fromScale(0.5, y),
			AnchorPoint = Vector2.new(0.5, 0),
			ZIndex = 4,
			maxText = maxText,
			Parent = face,
		})
	end
	local icon = label(0.03, 0.36, 44)
	local effect = label(0.38, 0.32, 36)
	local footer = Ui.frame({
		Size = UDim2.fromScale(0.9, 0.26),
		Position = UDim2.fromScale(0.5, 0.71),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.INK,
		ZIndex = 3,
		Parent = face,
	}, { Ui.corner(0.35) })
	local value = Ui.text({
		Size = UDim2.fromScale(0.94, 0.92),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 4,
		maxText = 24,
		Parent = footer,
	})
	local level = Ui.text({
		Size = UDim2.fromScale(0.36, 0.18),
		Position = UDim2.fromScale(0.97, 0.02),
		AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Ui.YELLOW,
		ZIndex = 5,
		maxText = 16,
		Parent = face,
	})
	local ring = Ui.frame({
		Size = UDim2.fromScale(1.02, 1.02),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 6,
		Parent = button.root,
	}, { Ui.corner(0.22), Ui.stroke(5, Ui.YELLOW) })
	local bulb = Ui.text({
		Text = "💡",
		stroke = false,
		Size = UDim2.fromScale(0.36, 0.26),
		Position = UDim2.fromScale(0, 0),
		Visible = false,
		ZIndex = 7,
		Parent = button.root,
	})
	card = {
		button = button,
		icon = icon,
		effect = effect,
		level = level,
		footer = footer,
		value = value,
		ring = ring,
		bulb = bulb,
	}
	local function hover(on: boolean)
		local slot = table.find(cards, card)
		hovered = if on then slot else nil
		if isOpen and selected then
			paintLap()
		end
	end
	button.root.MouseEnter:Connect(function()
		hover(true)
	end)
	button.root.MouseLeave:Connect(function()
		hover(false)
	end)
	button.root.SelectionGained:Connect(function()
		hover(true)
	end)
	return card
end

--- Coloca la tira. Con `glide` las tarjetas viajan hasta su sitio.
local function arrange(glide: boolean)
	local view = strip.AbsoluteSize
	if view.X <= 0 or view.Y <= 0 then
		return
	end
	local height = math.floor(view.Y * 0.9)
	local width = math.floor(height * 0.82)
	local gap = math.floor(width * 0.24)
	local ends = math.floor(width * 0.8)
	local withPlus = #gates < Store.number("slots")
	local pieces: { { object: GuiObject, width: number, card: boolean } } = {}
	local function add(object: GuiObject, size: number, card: boolean?)
		table.insert(pieces, { object = object, width = size, card = card == true })
	end
	add(startCard, ends)
	local used = 0
	local function arrow()
		used += 1
		local label = arrows[used]
		if not label then
			label = Ui.text({ Text = "▶", TextColor3 = Ui.YELLOW, maxText = 24, Parent = strip })
			arrows[used] = label
		end
		label.Visible = true
		add(label, gap)
	end
	for _, card in cards do
		arrow()
		add(card.button.root, width, true)
	end
	if withPlus then
		arrow()
		add(plus.root, width)
	end
	plus.root.Visible = withPlus
	arrow()
	add(finishCard, ends)
	for index = used + 1, #arrows do
		arrows[index].Visible = false
	end
	local total = 0
	for _, piece in pieces do
		total += piece.width + 2
	end
	strip.CanvasSize = UDim2.fromOffset(total + 8, 0)
	local x = math.max(4, math.floor((view.X - total) / 2))
	local y = math.floor((view.Y - height) / 2)
	for _, piece in pieces do
		local position = UDim2.fromOffset(x, y)
		piece.object.Size = UDim2.fromOffset(piece.width, height)
		if glide and piece.card then
			Ui.tween(piece.object, Ui.BOUNCY, { Position = position })
		else
			piece.object.Position = position
		end
		x += piece.width + 2
	end
end

--- Deja la tarjeta `slot` a la vista cuando la tira no cabe entera.
local function reveal(slot: number)
	local card = cards[slot]
	if not card then
		return
	end
	local root = card.button.root
	local left, width, view = root.Position.X.Offset, root.Size.X.Offset, strip.AbsoluteSize.X
	local at = strip.CanvasPosition.X
	if left < at + width * 0.5 or left + width * 1.5 > at + view then
		strip.CanvasPosition = Vector2.new(math.max(0, left + width / 2 - view / 2), 0)
	end
end

local function paintCards(result: LapSim.Result, base: number, unit: number)
	while #cards < #gates do
		table.insert(cards, newCard())
	end
	while #cards > #gates do
		local card = table.remove(cards) :: Card
		card.button.root:Destroy()
	end
	for slot, gate in gates do
		local card = cards[slot]
		local def = Gates.byId[gate.k]
		card.button.setColor(Color3.fromHex(def.color))
		card.icon.Text = def.icon
		card.effect.Text = effectOf(gates, result, base, unit, slot)
		card.level.Text = if gate.l > 1 then Loc.t("level_n", { n = gate.l }) else ""
		card.ring.Visible = selected == slot
		card.bulb.Visible = table.find(hinted, slot) ~= nil
		local first = selected
		if first and first ~= slot and gates[first] then
			-- lo que pasaría al tocarla
			local list = table.clone(gates)
			list[first], list[slot] = list[slot], list[first]
			local _, from, to = change(list)
			local color = tint(from, to)
			local delta = if color then `{if to > from then "+" else "-"}{Fmt.cash(math.abs(to - from))}` else "="
			-- «⇄» para que no se confunda con lo que hace la puerta
			card.value.Text = "⇄ " .. delta
			card.footer.BackgroundColor3 = if color == GOOD
				then Color3.fromRGB(34, 150, 60)
				elseif color == BAD then Color3.fromRGB(196, 48, 62)
				else Ui.GRAY
		else
			card.value.Text = "= " .. Fmt.cash(result.steps[slot] * unit)
			card.footer.BackgroundColor3 = Ui.INK
		end
	end
	startValue.Text = Fmt.cash(base * unit)
	finishValue.Text = Fmt.cash(result.value * unit)
	plusText.Text = Loc.t("bld_free", { a = #gates, b = Store.number("slots") })
end

local function paintActions()
	local slot = selected
	local gate = if slot then gates[slot] else nil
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
	infoName.Text = `{gateLabel(gate.k)} · {Loc.t("level_n", { n = gate.l })}`
	infoDesc.Text = Loc.t("gate_" .. gate.k .. "_d")
	if gate.l >= Config.Gates.maxLevel then
		upgrade.title.Text = Loc.t("bld_max")
		upgrade.preview.Text = ""
		upgrade.button.setColor(Ui.GRAY)
	else
		local cost = Economy.gateUpCost(gate, rebirths)
		local list = table.clone(gates)
		list[slot] = { k = gate.k, l = gate.l + 1 }
		local _, from, to = change(list)
		upgrade.title.Text = `⬆ {Loc.t("bld_upgrade")} {Fmt.cash(cost)}`
		upgrade.preview.Text = arrowText(from, to)
		upgrade.button.setColor(if cash >= cost then Ui.GREEN else Ui.GRAY)
	end
	if #gates <= 1 then
		remove.title.Text = `🗑 {Loc.t("bld_remove")}`
		remove.preview.Text = ""
		remove.button.setColor(Ui.GRAY)
	else
		local list = table.clone(gates)
		table.remove(list, slot)
		local _, from, to = change(list)
		local back = Economy.gateRefund(gates, slot, rebirths)
		remove.title.Text = if sure then Loc.t("bld_sure") else `🗑 {Loc.t("bld_remove")} +{Fmt.cash(back)}`
		remove.preview.Text = arrowText(from, to)
		remove.button.setColor(if sure then Ui.ORANGE else Ui.RED)
	end
end

local function paintBulb(base: number)
	local a, b = LapSim.hint(base, gates, #garage())
	if a and b then
		local list = table.clone(gates)
		list[a], list[b] = list[b], list[a]
		local _, from, to = change(list)
		bulbButton.setText(`💡 +{math.max(1, math.floor((to / math.max(from, 1e-6) - 1) * 100 + 0.5))}%`)
		bulbButton.setColor(Ui.YELLOW)
	else
		bulbButton.setText("👌 " .. Loc.t("bld_no_idea"))
		bulbButton.setColor(Ui.GRAY)
	end
	bulbButton.root.Visible = #gates > 1
end

local function paintCatalog()
	local cash, rebirths = Store.number("cash"), Store.number("rebirths")
	local full = #gates >= Store.number("slots")
	for kind, choice in choices do
		local def = Gates.byId[kind]
		local button, preview = choice.button, choice.preview
		if def.rebirths > rebirths then
			preview.Text = ""
			button.setText("🔒 " .. Loc.t("bld_locked", { n = def.rebirths }))
			button.setColor(Ui.GRAY)
			button.setEnabled(false)
		elseif def.limit and count(kind) >= def.limit then
			preview.Text = Loc.t("bld_limit")
			button.setText(Loc.t("max"))
			button.setEnabled(false)
		elseif full then
			preview.Text = Loc.t("bld_full")
			button.setText(Loc.t("max"))
			button.setEnabled(false)
		else
			local cost = Economy.gateCost(kind, #gates, rebirths)
			local sec, from, to = change(after(kind))
			preview.Text = `{lapTitle(sec)} {arrowText(from, to)}`
			button.setText(Fmt.cash(cost))
			button.setEnabled(true)
			button.setColor(if cash >= cost then Ui.GREEN else Ui.GRAY)
		end
	end
end

--- Cuánto ha puesto cada puerta en la vuelta de tu mejor coche.
local function paintBreakdown(result: LapSim.Result, base: number, unit: number)
	local best = Store.number("best")
	local key = `{signature(gates)}|{base * unit}|{best}`
	if key == breakdownShown then
		return
	end
	breakdownShown = key
	if breakdownList then
		breakdownList:Destroy()
	end
	local holder = breakdown:FindFirstChild("Holder") :: Frame
	local list = Panels.scroller(holder)
	breakdownList = list
	local total = math.max(result.value, 1e-6)
	local order = 0
	local function row(text: string, amount: string, share: number, color: Color3)
		order += 1
		local line = Panels.row(list, holder, 0.17, order, Ui.lighter(color, 0.75))
		if share > 0 then
			Ui.frame({
				Size = UDim2.fromScale(math.clamp(share, 0.02, 1), 1),
				BackgroundColor3 = Ui.lighter(color, 0.25),
				ZIndex = 2,
				Parent = line,
			}, { Ui.corner(0.16) })
		end
		Ui.text({
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.64, 0.74),
			Position = UDim2.fromScale(0.03, 0.13),
			ZIndex = 3,
			maxText = 30,
			Parent = line,
		})
		Ui.text({
			Text = amount,
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.fromScale(0.3, 0.74),
			Position = UDim2.fromScale(0.67, 0.13),
			ZIndex = 3,
			maxText = 30,
			Parent = line,
		})
	end
	row(`🚗 {Loc.t("bld_car")}`, Fmt.cash(base * unit), base / total, Ui.BLUE)
	local before = base
	for slot, gate in gates do
		local gained = result.steps[slot] - before
		before = result.steps[slot]
		row(
			`{gateLabel(gate.k)} {effectOf(gates, result, base, unit, slot)}`,
			"+" .. Fmt.cash(gained * unit),
			gained / total,
			Color3.fromHex(Gates.byId[gate.k].color)
		)
	end
	if #result.combos > 0 then
		local names: { string } = {}
		for _, id in result.combos do
			table.insert(names, Gates.comboById[id].icon .. " " .. Loc.t("combo_" .. id))
		end
		local gained = result.value - before
		row(table.concat(names, " "), "+" .. Fmt.cash(gained * unit), gained / total, Ui.ORANGE)
	end
	row(`🏁 {Loc.t("bld_total")}`, Fmt.cash(result.value * unit), 0, Ui.YELLOW)
	if count("jackpot") > 0 then
		local party = run(gates, Gates.JACKPOT_EVERY)
		order += 1
		local line = Panels.row(list, holder, 0.14, order, Ui.lighter(Ui.PINK, 0.3))
		Ui.text({
			Text = "🎉 " .. Loc.t("bld_party", { cash = Fmt.cash(party.value * unit) }),
			Size = UDim2.fromScale(0.94, 0.74),
			Position = UDim2.fromScale(0.03, 0.13),
			ZIndex = 3,
			maxText = 28,
			Parent = line,
		})
	end
	if best > 0 then
		order += 1
		local line = Panels.row(list, holder, 0.14, order, Ui.lighter(Ui.INK, 0.2))
		Ui.text({
			Text = "🏆 " .. Loc.t("bld_record", { cash = Fmt.cash(best) }),
			Size = UDim2.fromScale(0.94, 0.74),
			Position = UDim2.fromScale(0.03, 0.13),
			ZIndex = 3,
			maxText = 28,
			Parent = line,
		})
	end
end

repaint = function()
	if not isOpen or not Store.isLoaded() then
		return
	end
	if selected and not gates[selected] then
		choose(nil)
	end
	local result, base, unit = run(gates)
	paintCards(result, base, unit)
	arrange(false)
	paintCalc(result, base, unit)
	paintChips(result)
	paintActions()
	paintBulb(base)
	paintLap()
	if catalog.Visible then
		paintCatalog()
	end
	if breakdown.Visible then
		paintBreakdown(result, base, unit)
	end
end

--- Cambia las puertas que se ven y apunta cuánto ha cambiado la vuelta.
local function show(list: { Types.Gate })
	if isOpen and #gates > 0 and signature(list) ~= signature(gates) then
		local sec, from, to = change(list)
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
	-- las dos tarjetas cruzan la tira
	cards[a], cards[b] = cards[b], cards[a]
	cards[a].button.root.ZIndex = 3
	cards[b].button.root.ZIndex = 2
	arrange(true)
	cards[a].button.pop()
	cards[b].button.pop()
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
	catalog.Visible = which == catalog
	breakdown.Visible = which == breakdown
	if which then
		choose(nil)
		breakdownShown = ""
		Ui.pop(which, 0.85)
		Sfx.play("open")
	end
	repaint()
end

function Builder.isOpen(): boolean
	return isOpen
end

--- La puerta tocada (nil = ninguna).
function Builder.selected(): number?
	return selected
end

function Builder.catalogOpen(): boolean
	return catalog.Visible
end

--- Tarjeta de la puerta puesta en `slot`, o el hueco para añadir una.
function Builder.slotButton(slot: number): GuiObject
	local card = cards[slot]
	return if card then card.button.root else plus.root
end

--- El «+» de la tira.
function Builder.addButton(): GuiObject
	return plus.root
end

--- El botón de comprar esa puerta, en el catálogo.
function Builder.catalogButton(kind: string): GuiObject
	return choices[kind].button.root
end

function Builder.closeButton(): GuiObject
	return closeButton.root
end

function Builder.bulbButton(): GuiObject
	return bulbButton.root
end

local function idea()
	local result, base = run(gates)
	local a, b = LapSim.hint(base, gates, #garage())
	if not a or not b then
		Toast.show("👌 " .. Loc.t("bld_no_idea"), "good")
		return
	end
	if catalog.Visible or breakdown.Visible then
		overlay(nil)
	end
	choose(a)
	hinted = { a, b }
	-- el ejemplo, escrito arriba antes de tocar nada
	hovered = b
	Sfx.play("reward", 1.3, 0.5)
	repaint()
	reveal(a)
	for _, slot in hinted do
		if result.steps[slot] then
			cards[slot].button.pop()
		end
	end
end

local function back()
	if catalog.Visible or breakdown.Visible then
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
	catalog.Visible = false
	breakdown.Visible = false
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
	strip.CanvasPosition = Vector2.zero
	if UserInputService.GamepadEnabled and cards[1] then
		GuiService.SelectedObject = cards[1].button.root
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
		overlay(if breakdown.Visible then nil else breakdown)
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

local function buildStrip()
	local back_ = panel(0.73, 0.262, "Strip")
	strip = Ui.new("ScrollingFrame", {
		Size = UDim2.fromScale(0.99, 1),
		Position = UDim2.fromScale(0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = back_,
	})
	startCard, startValue = flag("🚩", Loc.t("bld_start"), Ui.darker(Ui.GREEN, 0.25))
	finishCard, finishValue = flag("🏁", Loc.t("bld_finish"), Ui.darker(Ui.PURPLE, 0.25))
	plus = Ui.button({
		parent = strip,
		color = Ui.GREEN,
		onClick = function()
			overlay(catalog)
		end,
	})
	local function onPlus(text: string, y: number, height: number, maxText: number): TextLabel
		return Ui.text({
			Text = text,
			Size = UDim2.fromScale(0.94, height),
			Position = UDim2.fromScale(0.5, y),
			AnchorPoint = Vector2.new(0.5, 0),
			ZIndex = 4,
			maxText = maxText,
			Parent = plus.face,
		})
	end
	onPlus("➕", 0.04, 0.4, 44)
	onPlus(Loc.t("bld_new"), 0.45, 0.28, 22)
	plusText = onPlus("", 0.74, 0.22, 20)
	strip:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		arrange(false)
	end)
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
		Size = UDim2.fromScale(0.45, 1),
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

--- Las dos ventanas de dentro del editor (catálogo y desglose), con su «volver».
local function sheet(name: string, title: string): (Frame, Frame)
	local root = Ui.frame({
		Name = name,
		Size = UDim2.fromScale(0.98, 0.85),
		Position = UDim2.fromScale(0.5, 0.992),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Ui.PANEL,
		Visible = false,
		Active = true,
		ZIndex = 10,
		Parent = gui,
	}, { Ui.corner(0.045), Ui.stroke(3) })
	Ui.text({
		Text = title,
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.6, 0.12),
		Position = UDim2.fromScale(0.5, 0.02),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		maxText = 44,
		ZIndex = 11,
		Parent = root,
	})
	Ui.button({
		parent = root,
		text = "◀ " .. Loc.t("bld_back"),
		color = Ui.RED,
		size = UDim2.fromScale(0.17, 0.13),
		position = UDim2.fromScale(0.015, 0.015),
		maxText = 26,
		z = 12,
		onClick = function()
			overlay(nil)
		end,
	})
	local holder = Ui.frame({
		Name = "Holder",
		Size = UDim2.fromScale(0.98, 0.83),
		Position = UDim2.fromScale(0.5, 0.985),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = root,
	})
	return root, holder
end

local function buildCatalog()
	local root, holder = sheet("Catalog", Loc.t("bld_catalog"))
	catalog = root
	local list = Panels.scroller(holder, 3, Vector2.new(0.315, 0.74))
	for order, def in Gates.list do
		local color = Color3.fromHex(def.color)
		local card = Ui.frame({
			BackgroundColor3 = Ui.lighter(color, 0.62),
			LayoutOrder = order,
			ZIndex = 2,
			Parent = list,
		}, { Ui.corner(0.1), Ui.stroke(2.5) })
		local function line(y: number, height: number, maxText: number): TextLabel
			return Ui.text({
				Size = UDim2.fromScale(0.94, height),
				Position = UDim2.fromScale(0.5, y),
				AnchorPoint = Vector2.new(0.5, 0),
				ZIndex = 3,
				maxText = maxText,
				Parent = card,
			})
		end
		local name = line(0.03, 0.22, 30)
		name.Text = gateLabel(def.id)
		local desc = line(0.26, 0.24, 18)
		desc.Text = Loc.t("gate_" .. def.id .. "_d")
		desc.TextColor3 = Ui.INK
		local stroke = desc:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke:Destroy()
		end
		local shade = Ui.frame({
			Size = UDim2.fromScale(0.94, 0.19),
			Position = UDim2.fromScale(0.5, 0.515),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Ui.INK,
			ZIndex = 2,
			Parent = card,
		}, { Ui.corner(0.35) })
		local preview = Ui.text({
			RichText = true,
			Size = UDim2.fromScale(0.95, 0.92),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 3,
			maxText = 20,
			Parent = shade,
		})
		local kind = def.id
		local button = Ui.button({
			parent = card,
			text = "",
			size = UDim2.fromScale(0.8, 0.25),
			position = UDim2.fromScale(0.5, 0.97),
			anchor = Vector2.new(0.5, 1),
			z = 3,
			onClick = function()
				if Store.number("cash") < Economy.gateCost(kind, #gates, Store.number("rebirths")) then
					Toast.show(Loc.t("no_cash"), "bad")
					return
				end
				Net.fire("AddGate", kind)
				Sfx.play("buy")
				overlay(nil)
			end,
		})
		choices[def.id] = { root = card, preview = preview, button = button }
	end
end

function Builder.start()
	gui = Ui.screen("Builder", 30)
	gui.Enabled = false
	buildTop()
	buildActions()
	buildStrip()
	buildCatalog()
	local root = sheet("Breakdown", Loc.t("bld_best"))
	breakdown = root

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
		if not isOpen or catalog.Visible or breakdown.Visible then
			return
		end
		if gates[slot] then
			tap(slot)
			reveal(slot)
		else
			overlay(catalog)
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
				cards[slot].button.pop()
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
end

return Builder
