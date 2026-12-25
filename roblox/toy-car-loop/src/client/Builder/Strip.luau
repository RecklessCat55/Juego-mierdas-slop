--!strict
--[[
	La tira del editor: SALIDA, una tarjeta por puerta, el hueco para otra y la META.
	Pinta lo que le dicen; lo que pasa al tocar lo decide el editor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fmt = require(Shared.Kit.Fmt)
local Gates = require(Shared.Gates)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Math = require(script.Parent.Math)

export type Events = {
	--- se ha tocado la puerta `slot`
	tap: (slot: number) -> (),
	--- se ha tocado el «+»
	add: () -> (),
	--- el puntero o el foco están sobre una puerta (nil = sobre ninguna)
	hover: (slot: number?) -> (),
}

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

local Strip = {}

local on: Events
local strip: ScrollingFrame
local startCard: Frame
local startValue: TextLabel
local finishCard: Frame
local finishValue: TextLabel
local plus: Ui.Button
local plusText: TextLabel
local arrows: { TextLabel } = {}
local cards: { Card } = {}
--- las puertas pintadas, para recolocar si cambia el tamaño de la pantalla
local shown: { Types.Gate } = {}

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

local function newCard(): Card
	local card: Card
	local button = Ui.button({
		parent = strip,
		color = Ui.BLUE,
		onClick = function()
			local slot = table.find(cards, card)
			if slot then
				on.tap(slot)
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
	local function hover(over: boolean)
		on.hover(if over then table.find(cards, card) else nil)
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
function Strip.arrange(gates: { Types.Gate }, glide: boolean)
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
function Strip.reveal(slot: number)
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

function Strip.paint(
	gates: { Types.Gate },
	result: LapSim.Result,
	base: number,
	unit: number,
	selected: number?,
	hinted: { number }
)
	shown = gates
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
		card.effect.Text = Math.effectOf(gates, result, base, unit, slot)
		card.level.Text = if gate.l > 1 then Loc.t("level_n", { n = gate.l }) else ""
		card.ring.Visible = selected == slot
		card.bulb.Visible = table.find(hinted, slot) ~= nil
		local first = selected
		if first and first ~= slot and gates[first] then
			-- lo que pasaría al tocarla
			local list = table.clone(gates)
			list[first], list[slot] = list[slot], list[first]
			local _, from, to = Math.change(gates, list)
			local color = Math.tint(from, to)
			local delta = if color then `{if to > from then "+" else "-"}{Fmt.cash(math.abs(to - from))}` else "="
			-- «⇄» para que no se confunda con lo que hace la puerta
			card.value.Text = "⇄ " .. delta
			card.footer.BackgroundColor3 = if color == Math.GOOD
				then Color3.fromRGB(34, 150, 60)
				elseif color == Math.BAD then Color3.fromRGB(196, 48, 62)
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

--- La tarjeta de la puerta puesta en `slot`, si la hay.
function Strip.card(slot: number): Ui.Button?
	local card = cards[slot]
	return if card then card.button else nil
end

function Strip.plus(): GuiObject
	return plus.root
end

--- Las dos tarjetas cruzan la tira; `gates` ya viene cambiada.
function Strip.swap(gates: { Types.Gate }, a: number, b: number)
	shown = gates
	cards[a], cards[b] = cards[b], cards[a]
	cards[a].button.root.ZIndex = 3
	cards[b].button.root.ZIndex = 2
	Strip.arrange(gates, true)
	cards[a].button.pop()
	cards[b].button.pop()
end

function Strip.rewind()
	strip.CanvasPosition = Vector2.zero
end

function Strip.build(parent: Frame, events: Events)
	on = events
	strip = Ui.new("ScrollingFrame", {
		Size = UDim2.fromScale(0.99, 1),
		Position = UDim2.fromScale(0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = parent,
	})
	startCard, startValue = flag("🚩", Loc.t("bld_start"), Ui.darker(Ui.GREEN, 0.25))
	finishCard, finishValue = flag("🏁", Loc.t("bld_finish"), Ui.darker(Ui.PURPLE, 0.25))
	plus = Ui.button({
		parent = strip,
		color = Ui.GREEN,
		onClick = function()
			on.add()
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
		Strip.arrange(shown, false)
	end)
end

return Strip
