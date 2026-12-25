--!strict
--[[
	Letras de juego: carteles letra a letra (en pantalla y en el mundo) y el contador de
	combo. Cada letra son cuatro capas (canto de tinta, relieve, cara con degradado y
	brillo) y todo sale de reservas que se crean una vez: usar un cartel no crea nada.

	No se usan Tweens (serían instancias nuevas en cada uso): un único Heartbeat calcula
	la pose de cada letra a partir de su edad, así que volver a usar un hueco lo
	reinicia limpio y nada se queda a medias. Todo se diseña en unidades con la letra a
	100 y un UIScale lo lleva a la pantalla.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fmt = require(ReplicatedStorage.Shared.Kit.Fmt)

local Fx = require(script.Parent.Fx)
local Ui = require(script.Parent.Ui)

export type Options = { at: UDim2?, size: number?, quiet: boolean? }
export type EndOptions = { mult: number?, target: GuiObject?, onArrive: (() -> ())? }

type Look = {
	colors: ColorSequence,
	depth: Color3,
	ink: Color3,
	--- alto de la letra como fracción del alto de pantalla: los escalones de intensidad
	size: number,
	life: number,
	tilt: number,
	--- altura en pantalla (0 arriba, 1 abajo)
	at: number,
}

type Glyph = {
	root: Frame,
	scale: UIScale,
	base: TextLabel,
	mid: TextLabel,
	face: TextLabel,
	shine: TextLabel,
	baseEdge: UIStroke,
	faceEdge: UIStroke,
	shade: UIGradient,
	sweep: UIGradient,
	x: number,
	y: number,
	--- 0 = primera letra, 1 = última
	n: number,
	size: number,
	alpha: number,
}

type Shape = {
	frame: Frame,
	corner: UICorner,
	grad: UIGradient,
	edge: UIStroke,
	kind: string,
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	p: number,
	vx: number,
	vy: number,
}

type Rig = {
	root: Frame,
	scale: UIScale,
	behind: Frame,
	letters: Frame,
	front: Frame,
	glyphs: { Glyph },
	used: number,
	shapes: { Shape },
	shapesUsed: number,
	text: string,
	width: number,
	height: number,
}

type Word = {
	rig: Rig,
	style: string,
	look: Look,
	age: number,
	live: boolean,
	k: number,
	x: number,
	y: number,
	channel: string,
}

type Sign = { word: Word, gui: BillboardGui, anchor: Attachment, studs: number }

local Pop = {}

local hex = Color3.fromHex

local function gradient(top: string, mid: string, bottom: string): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex(top)),
		ColorSequenceKeypoint.new(0.25, hex(top)),
		ColorSequenceKeypoint.new(0.55, hex(mid)),
		ColorSequenceKeypoint.new(1, hex(bottom)),
	})
end

local function look(
	colors: ColorSequence,
	depth: string,
	ink: string,
	size: number,
	life: number,
	tilt: number?,
	at: number?
): Look
	return {
		colors = colors,
		depth = hex(depth),
		ink = hex(ink),
		size = size,
		life = life,
		tilt = tilt or 0,
		at = at or 0.3,
	}
end

local TIERS = {
	{ top = "#FFFDE0", mid = "#FFE234", bottom = "#FFA800", depth = "#B86400", ink = "#2E1600" },
	{ top = "#FFF0B8", mid = "#FFA21E", bottom = "#FF5A00", depth = "#9C2E00", ink = "#2B0C00" },
	{ top = "#FFE0D0", mid = "#FF4D5A", bottom = "#D8003C", depth = "#7C0026", ink = "#26000C" },
	{ top = "#FBE4FF", mid = "#D05CFF", bottom = "#7A20F0", depth = "#3D0E8C", ink = "#160233" },
	{ top = "#F0FFFF", mid = "#32E6FF", bottom = "#1E63FF", depth = "#0B2C96", ink = "#020B30" },
}
--- llamas por tramo: { exterior, interior }
local FIRE = {
	{ "#FF9A1E", "#FFE259" },
	{ "#FF7A1A", "#FFE259" },
	{ "#E8231E", "#FFA62E" },
	{ "#8A24E0", "#FF6AE0" },
	{ "#1E55FF", "#7CF6FF" },
}
--- combos a partir de los que se sube de tramo
local STEPS = { 2, 4, 7, 11, 16 }

local LOOKS: { [string]: Look } = {
	perfect = look(gradient("#FFFDE8", "#FFD21E", "#FF8400"), "#B24E00", "#331600", 0.15, 1.5),
	good = look(gradient("#F6FFD0", "#86E84A", "#27B84C"), "#137034", "#06240F", 0.105, 1),
	weak = look(gradient("#F4F7FF", "#B4C0D8", "#77839F"), "#4A5270", "#1C2033", 0.1, 1.5),
	smash = look(gradient("#FFF7A0", "#FF8A1A", "#EE1C2E"), "#86081C", "#240206", 0.155, 1.2, -8),
	crack = look(gradient("#FFFFFF", "#A8E8FF", "#2F86E8"), "#16478C", "#07112C", 0.13, 1.25),
	dodge = look(gradient("#F0FFFA", "#46E8D4", "#0FA6B4"), "#096270", "#03262C", 0.105, 0.95),
	boing = look(gradient("#FFF0FA", "#FF86D0", "#F0309C"), "#98146A", "#2E0420", 0.115, 1.25),
	boom = look(gradient("#FFFFE4", "#FFC21E", "#FF4A00"), "#932000", "#260800", 0.155, 1.1),
	strike = look(gradient("#FFFFFF", "#FFFFFF", "#FF3B4E"), "#94101F", "#170C30", 0.135, 1.6),
	giant = look(gradient("#FBEBFF", "#C078FF", "#6A24DC"), "#33107A", "#10032A", 0.18, 1.6, 0, 0.32),
	reward = look(gradient("#FFFFE0", "#B8F05A", "#1FAE4C"), "#0C662C", "#05230E", 0.12, 1.3),
	boss = look(gradient("#FFE7B0", "#FF4438", "#A80020"), "#4A000C", "#100003", 0.17, 2.2, 0, 0.36),
	round = look(gradient("#FFFFFF", "#FFE04A", "#FFA600"), "#A85C00", "#0E1A4C", 0.12, 1.6, 0, 0.34),
}
for index, tier in TIERS do
	LOOKS["combo" .. index] = look(
		gradient(tier.top, tier.mid, tier.bottom),
		"#" .. hex(tier.depth):ToHex(),
		"#" .. hex(tier.ink):ToHex(),
		0.1 + index * 0.01,
		1.1,
		if index % 2 == 0 then 6 else -6
	)
end

--- anchura de cada signo en LuckiestGuy con TextSize 100
local WIDTH: { [string]: number } = { [" "] = 22 }
--- Parte en signos (no en bytes): tildes, ñ, ¡ y × cuentan como una letra. Las marcas que
--- van pegadas a la anterior (acentos sueltos, selector de emoji) no se separan.
local function letterList(text: string): { string }
	local chars: { string } = {}
	for _, code in utf8.codes(text) do
		local glued = (code >= 0x300 and code <= 0x36F) or code == 0xFE0F or code == 0x200D
		if glued and #chars > 0 then
			chars[#chars] ..= utf8.char(code)
		else
			table.insert(chars, utf8.char(code))
		end
	end
	return chars
end

local function measure(chars: string, width: number)
	for _, char in letterList(chars) do
		WIDTH[char] = width
		WIDTH[string.lower(char)] = width
	end
end
measure("AGHUÁÚÜÃÂÀ0", 54)
measure("BDPRSXY", 50)
measure("CJZÇ23456789", 45)
measure("EFLÉÊ", 41)
measure("KOQVÓÕÔÑN", 55)
measure("MW", 74)
measure("IÍ!¡'.,:", 24)
measure("?¿×+-$/", 40)
measure("%…", 64)
measure("T", 47)
measure("1", 34)

local BOX = UDim2.fromOffset(180, 140)
local CENTRE = Vector2.new(0.5, 0.5)
local CLEAR = NumberSequence.new(0)
--- transparencias de las piezas: puntas fundidas, humo, banda del brillo
local ENDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})
local BAND = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.36, 1),
	NumberSequenceKeypoint.new(0.5, 0.1),
	NumberSequenceKeypoint.new(0.64, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local SIDES = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.18, 0.05),
	NumberSequenceKeypoint.new(0.82, 0.05),
	NumberSequenceKeypoint.new(1, 1),
})

local screen: ScreenGui? = nil
local words: { Word } = {}
local signs: { Sign } = {}
local clock = 0
local flashes = { -9, -9, -9 }
local flashAt = 1
local stepCombo: (dt: number) -> ()

local function viewport(): Vector2
	local gui = screen
	local size = if gui then gui.AbsoluteSize else Vector2.zero
	if size.Y < 50 then
		local camera = workspace.CurrentCamera
		size = if camera then camera.ViewportSize else Vector2.new(844, 390)
	end
	return size
end

--- Como mucho tres destellos grandes por segundo, y ninguno con «menos movimiento».
local function flash(): boolean
	if Fx.isCalm() or clock - flashes[flashAt] < 1 then
		return false
	end
	flashes[flashAt] = clock
	flashAt = flashAt % 3 + 1
	return true
end

-- ---------------------------------------------------------------- curvas
local function unit(x: number): number
	return math.clamp(x, 0, 1)
end
--- llega pasándose un poco y vuelve
local function back(x: number): number
	local t = unit(x) - 1
	return 1 + t * t * (2.7 * t + 1.7)
end
local function out(x: number): number
	return 1 - (1 - unit(x)) ^ 3
end
--- golpe: de `from` a 1 en `seconds`, aplastándose un momento al llegar
local function stamp(t: number, from: number, seconds: number): number
	if t < seconds then
		local a = t / seconds
		return from + (0.86 - from) * a * a
	end
	local a = unit((t - seconds) / 0.14)
	return 0.86 + 0.14 * back(a)
end

-- ---------------------------------------------------------------- reservas
local function layer(parent: Instance, z: number): Frame
	return Ui.frame({ BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = z, Parent = parent })
end

local function newRig(parent: Instance): Rig
	local root = layer(parent, 1)
	root.Visible = false
	return {
		root = root,
		scale = Ui.new("UIScale", { Parent = root }),
		behind = layer(root, 1),
		letters = layer(root, 2),
		front = layer(root, 3),
		glyphs = {},
		used = 0,
		shapes = {},
		shapesUsed = 0,
		text = "",
		width = 0,
		height = 100,
	}
end

local function newGlyph(rig: Rig): Glyph
	local root = layer(rig.letters, 1)
	local function label(z: number, x: number, y: number): TextLabel
		return Ui.new("TextLabel", {
			BackgroundTransparency = 1,
			Size = BOX,
			Position = UDim2.fromOffset(x, y),
			AnchorPoint = CENTRE,
			FontFace = Ui.TITLE,
			TextSize = 100,
			TextColor3 = Ui.WHITE,
			Text = "",
			ZIndex = z,
			Parent = root,
		})
	end
	-- el canto va detrás y algo más abajo: su contorno gordo hace de borde de todo
	local base = label(1, 1, 7)
	local mid = label(2, 1, 8)
	local face = label(3, 0, 0)
	local shine = label(4, 0, 0)
	shine.Visible = false
	return {
		root = root,
		scale = Ui.new("UIScale", { Parent = root }),
		base = base,
		mid = mid,
		face = face,
		shine = shine,
		baseEdge = Ui.outline(base, 11),
		faceEdge = Ui.outline(face, 2.5),
		shade = Ui.new("UIGradient", { Rotation = 90, Parent = face }),
		sweep = Ui.new("UIGradient", { Rotation = 22, Transparency = BAND, Parent = shine }),
		x = 0,
		y = 0,
		n = 0,
		size = 1,
		alpha = 1,
	}
end

--- Escribe `text` centrado en el origen del aparejo. `lines` = 2 lo parte por el
--- espacio más centrado; `small` achica el primer signo (el «×» del combo).
local function write(rig: Rig, text: string, style: Look, lines: number?, small: number?)
	local chars = letterList(text)
	local cut = 0
	if lines == 2 then
		for index, char in chars do
			if char == " " and (cut == 0 or math.abs(index - #chars / 2) < math.abs(cut - #chars / 2)) then
				cut = index
			end
		end
	end
	local used, widest = 0, 0
	local rows = if cut > 0 then 2 else 1
	for row = 1, rows do
		local from = if row == 2 then cut + 1 else 1
		local to = if row == 1 and cut > 0 then cut - 1 else #chars
		local width = 0
		for index = from, to do
			width += ((WIDTH[chars[index]] or 52) + 7) * (if index == 1 and small then small else 1)
		end
		widest = math.max(widest, width)
		local x = -width / 2
		for index = from, to do
			local char = chars[index]
			local size = if index == 1 and small then small else 1
			local advance = ((WIDTH[char] or 52) + 7) * size
			if char ~= " " then
				used += 1
				local glyph = rig.glyphs[used]
				if not glyph then
					glyph = newGlyph(rig)
					rig.glyphs[used] = glyph
				end
				glyph.x = x + advance / 2
				glyph.y = (row - (rows + 1) / 2) * 104 + (1 - size) * 28
				glyph.size = size
				glyph.root.Visible = true
				glyph.base.Text = char
				glyph.mid.Text = char
				glyph.face.Text = char
				glyph.shine.Text = char
				glyph.shade.Color = style.colors
				glyph.mid.TextColor3 = style.depth
				glyph.base.TextColor3 = style.ink
				glyph.baseEdge.Color = style.ink
				glyph.faceEdge.Color = style.ink
			end
			x += advance
		end
	end
	for index = 1, used do
		rig.glyphs[index].n = if used > 1 then (index - 1) / (used - 1) else 0.5
	end
	for index = used + 1, #rig.glyphs do
		rig.glyphs[index].root.Visible = false
	end
	rig.used = used
	rig.text = text
	rig.width = widest
	rig.height = rows * 100
end

local function paint(glyph: Glyph, x: number, y: number, rotation: number, size: number, alpha: number)
	glyph.root.Position = UDim2.fromOffset(x, y)
	glyph.root.Rotation = rotation
	glyph.scale.Scale = size * glyph.size
	if alpha ~= glyph.alpha then
		glyph.alpha = alpha
		-- los contornos siguen solos a la letra (Ui.outline)
		glyph.base.TextTransparency = 1 - alpha
		glyph.mid.TextTransparency = 1 - alpha
		glyph.face.TextTransparency = 1 - alpha
		glyph.shine.TextTransparency = 1 - alpha
	end
end

--- Brillo que cruza la palabra: `at` va de 0 a 1 en cada pasada.
local function shine(glyph: Glyph, at: number)
	local local_ = (at * 1.6 - glyph.n * 0.6) * 2 - 1
	local on = local_ > -0.9 and local_ < 0.9
	glyph.shine.Visible = on
	if on then
		glyph.sweep.Offset = Vector2.new(local_, 0)
	end
end

local function shape(
	rig: Rig,
	parent: Frame,
	kind: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	round: number?,
	stroke: number?,
	ink: Color3?
): Shape
	rig.shapesUsed += 1
	local s = rig.shapes[rig.shapesUsed]
	if not s then
		local frame = Ui.frame({ AnchorPoint = CENTRE })
		s = {
			frame = frame,
			corner = Ui.new("UICorner", { Parent = frame }),
			grad = Ui.new("UIGradient", { Parent = frame }),
			edge = Ui.new("UIStroke", {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				LineJoinMode = Enum.LineJoinMode.Round,
				Parent = frame,
			}),
			kind = "",
			x = 0,
			y = 0,
			w = 0,
			h = 0,
			r = 0,
			p = 0,
			vx = 0,
			vy = 0,
		}
		rig.shapes[rig.shapesUsed] = s
	end
	s.kind, s.x, s.y, s.w, s.h = kind, x, y, w, h
	s.r, s.p, s.vx, s.vy = 0, 0, 0, 0
	local frame = s.frame
	frame.Parent = parent
	frame.Visible = true
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(w, h)
	frame.Rotation = 0
	s.corner.CornerRadius = UDim.new(round or 0, 0)
	s.grad.Transparency = CLEAR
	s.grad.Rotation = 0
	s.edge.Enabled = stroke ~= nil
	s.edge.Thickness = stroke or 0
	s.edge.Color = ink or Ui.INK
	s.edge.Transparency = 0
	return s
end

local function put(s: Shape, x: number, y: number, w: number, h: number, rotation: number, alpha: number)
	local frame = s.frame
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(math.max(0, w), math.max(0, h))
	frame.Rotation = rotation
	frame.BackgroundTransparency = 1 - alpha
	s.edge.Transparency = 1 - alpha
	frame.Visible = alpha > 0.01
end

local function freeShapes(rig: Rig)
	for index = 1, rig.shapesUsed do
		rig.shapes[index].frame.Visible = false
	end
	rig.shapesUsed = 0
end

--- Gota: un círculo y un cuadrado girado que le hace la punta.
local function drop(rig: Rig, kind: string, parent: Frame, color: Color3): (Shape, Shape)
	local body = shape(rig, parent, kind, 0, 0, 1, 1, color, 0.5)
	local tip = shape(rig, parent, "tip", 0, 0, 1, 1, color, 0.06)
	return body, tip
end

local function putDrop(body: Shape, tip: Shape, x: number, y: number, d: number, alpha: number, lean: number)
	put(body, x, y, d, d, 0, alpha)
	local r = d / 2
	local angle = math.rad(lean)
	put(tip, x + math.sin(angle) * r * 0.72, y - math.cos(angle) * r * 0.72, r, r, 45 + lean, alpha)
end

-- ---------------------------------------------------------------- adornos
--- Estallido de cómic: picos (cuadrados girados) sobre una elipse, en tres tandas.
local function burstDecor(rig: Rig, w: number, h: number, outer: Color3, inner: Color3, ink: Color3)
	local passes = {
		{ color = ink, grow = 17 },
		{ color = outer, grow = 0 },
		{ color = inner, grow = -26 },
	}
	for pass, style in passes do
		local rx, ry = w / 2 + style.grow * 0.4, h / 2 + style.grow * 0.4
		for index = 1, 10 do
			local angle = index / 10 * math.pi * 2 + 0.2
			local side = (if index % 2 == 0 then 0.56 else 0.4) * h + style.grow
			local s =
				shape(rig, rig.behind, "burst", math.cos(angle) * rx, math.sin(angle) * ry, side, side, style.color)
			s.r = math.deg(math.atan2(math.sin(angle) * rx, math.cos(angle) * ry)) + 45
			s.p = pass
		end
		local core = shape(rig, rig.behind, "burst", 0, 0, w + style.grow, h * 0.92 + style.grow, style.color, 0.5)
		core.p = pass
	end
end

--- Destellos: estrellas de cuatro puntas (dos pastillas cruzadas).
local function sparkDecor(rig: Rig, w: number, h: number, color: Color3, count: number)
	for index = 1, count do
		local angle = index / count * math.pi * 2 + 0.7
		for arm = 0, 1 do
			local s = shape(
				rig,
				rig.front,
				"spark",
				math.cos(angle) * (w / 2 + 28 + (index % 3) * 14),
				math.sin(angle) * (h / 2 + 30),
				30 + (index % 3) * 12,
				0,
				color,
				0.5
			)
			s.p, s.r = index / count, arm * 90
		end
	end
end

local function puffDecor(rig: Rig, x: number, y: number, at: number, color: Color3)
	for index = -1, 1, 2 do
		local s = shape(rig, rig.behind, "puff", x + index * 16, y, 34, 34, color, 0.5, 3, Ui.INK)
		s.p = at
		s.vx = index * 90
	end
end

--- Cuánto se aprietan las entradas letra a letra (1 hasta 9 letras).
local function pace(rig: Rig): number
	return math.min(1, 9 / math.max(1, rig.used))
end

--- Las piezas que acompañan a cada estilo.
local function decorate(rig: Rig, style: string, l: Look)
	local w, h = rig.width, rig.height
	if style == "perfect" then
		for index = 1, 9 do
			local s = shape(rig, rig.behind, "ray", 0, 0, 34, math.max(360, w * 0.85), hex("#FFE66A"))
			s.grad.Transparency = ENDS
			s.grad.Rotation = 90
			s.r = index * 20
		end
		sparkDecor(rig, w, h, Ui.WHITE, 9)
	elseif style == "smash" then
		burstDecor(rig, w * 0.92, h * 1.3, hex("#FFD81E"), hex("#FFF7C8"), l.ink)
	elseif style == "crack" then
		-- grieta en zigzag, de arriba abajo
		for index = 1, 4 do
			local side = if index % 2 == 0 then 1 else -1
			local rise = h * 0.34
			local s = shape(rig, rig.front, "bolt", 0, (index - 2.5) * rise, 11, rise + 12, Ui.WHITE, 0.4, 5, l.ink)
			s.r = side * math.deg(math.atan2(22, rise))
		end
	elseif style == "dodge" then
		for index = 1, 5 do
			local s = shape(
				rig,
				rig.behind,
				"speed",
				-w * 0.3,
				(index - 3) * 24,
				w * (0.5 + (index % 3) * 0.2),
				9,
				Ui.WHITE,
				0.5
			)
			s.grad.Transparency = ENDS
			s.p = index * 0.03
		end
	elseif style == "boing" then
		for index = 1, 3 do
			local s = shape(rig, rig.behind, "ring", 0, h * 0.55, w * 0.5, 22, l.depth, 0.5, 7, hex("#FFB6E4"))
			s.frame.BackgroundTransparency = 1
			s.p = (index - 1) * 0.22
		end
		sparkDecor(rig, w, h, hex("#FFD6F1"), 6)
	elseif style == "boom" then
		if flash() then
			local s = shape(rig, rig.behind, "blast", 0, 0, 60, 60, hex("#FFF3B0"), 0.5)
			s.p = 0.55
		end
		for index = 1, 2 do
			local s = shape(rig, rig.behind, "ring", 0, 0, 60, 60, l.depth, 0.5, 15 - index * 5, hex("#FFB01E"))
			s.frame.BackgroundTransparency = 1
			s.p = 0.5 + index * 0.08
		end
		for index = 1, 10 do
			local angle = index / 10 * math.pi * 2
			local s = shape(rig, rig.behind, "chunk", 0, 0, 30, 30, hex("#FF8A1A"), 0.2, 4)
			s.vx, s.vy = math.cos(angle) * 420, math.sin(angle) * 300
			s.p = 0.55
		end
	elseif style == "strike" then
		local ball = shape(rig, rig.front, "ball", 0, 0, 96, 96, hex("#3A2C8C"), 0.5, 7, l.ink)
		ball.p = 0.62
		for index = 1, 3 do
			local s = shape(rig, rig.front, "hole", 0, 0, 17, 17, l.ink, 0.5)
			s.p, s.r = 0.62, index * 34
		end
		local shineDot = shape(rig, rig.front, "hole", 0, 0, 24, 15, hex("#A99BFF"), 0.5)
		shineDot.p, shineDot.r, shineDot.vx = 0.62, -1, 1
	elseif style == "giant" then
		for index = 1, rig.used do
			local glyph = rig.glyphs[index]
			puffDecor(rig, glyph.x, glyph.y + 44, (index - 1) * pace(rig) * 0.08 + 0.14, hex("#E9DCC8"))
		end
	elseif style == "weak" then
		for index = 1, rig.used, 2 do
			puffDecor(rig, rig.glyphs[index].x, 118, 0.78 + index * 0.04, hex("#C9D0E0"))
		end
	elseif style == "reward" then
		for index = 1, 8 do
			local s = shape(rig, rig.behind, "chunk", 0, 0, 38, 38, hex("#FFD21E"), 0.5, 5, hex("#6A3C00"))
			s.vx = (index - 4.5) * (w / 14 + 26)
			s.vy = -250 - (index % 3) * 80
			s.p = 0.05
		end
		sparkDecor(rig, w, h, hex("#FFFFB0"), 7)
	elseif style == "boss" then
		local wide = math.max(w + 260, 700)
		local band = shape(rig, rig.behind, "band", 0, 8, wide, h * 1.25, hex("#1A0006"))
		band.grad.Transparency = SIDES
		for side = -1, 1, 2 do
			local rim = shape(rig, rig.behind, "band", 0, 8 + side * h * 0.64, wide, 11, hex("#FF2233"))
			rim.grad.Transparency = SIDES
		end
		-- corona: tres picos con su bola sobre una base
		for index = -1, 1 do
			local tall = if index == 0 then 26 else 10
			local point = shape(rig, rig.behind, "crown", index * 50, -h / 2 - 46 - tall, 40, 40, hex("#FFC928"))
			point.r = 45
			point.edge.Enabled, point.edge.Thickness, point.edge.Color = true, 6, l.ink
			shape(rig, rig.behind, "crown", index * 50, -h / 2 - 72 - tall, 19, 19, hex("#FFF1A0"), 0.5, 5, l.ink)
		end
		shape(rig, rig.behind, "crown", 0, -h / 2 - 36, 144, 30, hex("#FFC928"), 0.2, 6, l.ink)
	elseif style == "round" then
		for side = -1, 1, 2 do
			local tail =
				shape(rig, rig.behind, "ribbon", side * (w / 2 + 62), 20, 72, 72, hex("#1D46C8"), 0.08, 7, l.ink)
			tail.r = 45
		end
		local ribbon = shape(rig, rig.behind, "ribbon", 0, 6, w + 110, h * 1.08, hex("#2F6BFF"), 0.22, 9, l.ink)
		ribbon.grad.Rotation = 0
		shape(rig, rig.behind, "ribbon", 0, 6 - h * 0.36, w + 70, 10, hex("#8FC0FF"), 0.5)
	elseif string.sub(style, 1, 5) == "combo" then
		sparkDecor(rig, w, h, l.colors.Keypoints[3].Value, 5)
	end
end

local function moveShape(word: Word, s: Shape, t: number, fade: number)
	local kind = s.kind
	local appear = out(t / 0.14)
	if kind == "ray" then
		local spin = if Fx.isCalm() then s.r else s.r + t * 40
		put(s, s.x, s.y, s.w, s.h * back(t / 0.35), spin, 0.85 * appear * fade)
	elseif kind == "burst" then
		local grow = back((t - (s.p - 1) * 0.025) / 0.18) * (1 + (1 - fade) * 0.2)
		put(s, s.x * grow, s.y * grow, s.w * grow, s.h * grow, s.r, fade)
	elseif kind == "spark" then
		local beat = (t * 1.7 + s.p * 3) % 1
		local side = s.w * math.sin(math.pi * beat) * (if t < 0.1 then 0 else 1)
		put(s, s.x, s.y - beat * 14, side * 0.2, side * 1.6, s.r + beat * 16, fade)
	elseif kind == "puff" then
		local a = unit((t - s.p) / 0.4)
		local side = s.w * (0.5 + a)
		put(s, s.x + s.vx * out(a), s.y - a * 22, side, side * 0.7, 0, if t < s.p then 0 else (1 - a) * fade)
	elseif kind == "ring" then
		local a = unit((t - s.p) / 0.42)
		local grow = 1 + out(a) * (if word.style == "boom" then 7 else 0.8)
		put(s, s.x, s.y, s.w * grow, s.h * grow, 0, 1)
		s.frame.BackgroundTransparency = 1
		s.edge.Transparency = if t < s.p then 1 else math.max(a, 1 - fade)
		s.frame.Visible = t >= s.p and a < 1
	elseif kind == "blast" then
		local a = unit((t - s.p) / 0.25)
		local side = s.w * (1 + out(a) * 6)
		put(s, s.x, s.y, side, side * 0.7, 0, if t < s.p then 0 else (1 - a) * 0.75)
	elseif kind == "chunk" then
		local a = math.max(0, t - s.p)
		local x, y = s.x + s.vx * a * (1 - a * 0.3), s.y + s.vy * a + 420 * a * a
		put(s, x, y, s.w, s.h * (0.4 + 0.6 * math.abs(math.cos(a * 11))), a * 300, if t < s.p then 0 else fade)
	elseif kind == "bolt" then
		put(s, s.x, s.y, s.w, s.h, s.r, if t < 0.32 then 0 else (1 - unit((t - 0.75) / 0.25)) * fade)
	elseif kind == "speed" then
		local a = unit((t - s.p) / 0.3)
		put(s, s.x + out(a) * word.rig.width * 0.2 - (1 - appear) * 200, s.y, s.w * (1.2 - a * 0.5), s.h, 0, fade)
	elseif kind == "ball" or kind == "hole" then
		local a = (t - s.p) / 0.5
		local x = -word.rig.width / 2 - 150 + a * (word.rig.width + 300)
		local angle = math.rad(x * 0.9 + s.r)
		local y = 12
		if kind == "hole" then
			if s.r < 0 then
				x, y = x - 16, y - 24
			else
				x, y = x + math.cos(angle) * 20, y + math.sin(angle) * 20
			end
		end
		put(s, x, y, s.w, s.h, 0, if a < 0 or a > 1 then 0 else 1)
	elseif kind == "band" then
		local open = back(t / 0.22) * fade
		put(s, s.x, s.y, s.w * out(t / 0.18), s.h * open, 0, 0.96 * fade)
	elseif kind == "crown" then
		local a = unit((t - 0.45) / 0.22)
		put(s, s.x, s.y - (1 - back(a)) * 90, s.w, s.h, s.r, if t < 0.45 then 0 else fade)
	elseif kind == "ribbon" then
		local slide = (1 - back(t / 0.24)) * -900 + (1 - fade) ^ 2 * 900
		put(s, s.x + slide, s.y, s.w, s.h, s.r, fade)
	end
end

-- ---------------------------------------------------------------- poses
--- Dónde está la palabra entera: desplazamiento, giro, escala.
local function poseWord(style: string, l: Look, t: number): (number, number, number, number)
	local x, y, tilt, size = 0, 0, l.tilt, 1
	local calm = Fx.isCalm()
	if style == "smash" then
		size = stamp(t, 2, 0.11)
		if not calm then
			local shake = math.max(0, 0.4 - t) * 36
			x, y = math.sin(t * 91) * shake, math.cos(t * 77) * shake
			tilt += math.sin(t * 40) * math.max(0, 0.35 - t) * 14
		end
		size *= 1 + out((t - (l.life - 0.22)) / 0.22) * 0.3
	elseif style == "boom" then
		if t < 0.55 then
			size = 0.4 + 0.85 * (t / 0.55) ^ 2
			local shake = if calm then 0 else (t / 0.55) ^ 2 * 11
			x, y = math.sin(t * 103) * shake, math.cos(t * 89) * shake
		else
			size = 1.25 + out((t - 0.55) / 0.3) * 0.15
		end
	elseif style == "perfect" then
		size = 1 + (if calm then 0 else math.sin(t * 7) * 0.025)
	elseif style == "boss" then
		if not calm and t > 0.5 then
			x, y = math.sin(t * 61) * 2.5, math.cos(t * 47) * 2
		end
	elseif style == "crack" then
		size = stamp(t, 1.9, 0.1)
	end
	return x, y, tilt, size
end

--- Cada letra: posición, giro, escala y opacidad según la edad de la palabra.
local function poseGlyph(word: Word, g: Glyph, index: number, t: number): (number, number, number, number, number)
	local style, life = word.style, word.look.life
	local x, y, rotation, size, alpha = g.x, g.y, 0, 1, 1
	local calm = Fx.isCalm()
	local i = index - 1
	--- turno de entrada: en las palabras largas se aprietan para que lleguen todas a tiempo
	local late = i * pace(word.rig)
	--- salida de 0 a 1 en los últimos `seconds`, con las letras algo escalonadas
	local function leave(seconds: number, stagger: number): number
		return unit((t - (life - seconds) - g.n * stagger) / (seconds - stagger))
	end
	local side = g.n - 0.5
	if calm then
		-- menos movimiento: aparece creciendo un poco y se desvanece
		local e = leave(0.25, 0)
		return x, y, 0, 0.9 + 0.1 * out(t / 0.2), out(t / 0.15) * (1 - e)
	end
	if style == "perfect" then
		local a = t - late * 0.035
		size = stamp(math.max(0, a), 2.6, 0.13)
		y -= (1 - out(a / 0.13)) * 70
		rotation = side * 12 * (1 - unit(a / 0.4)) + math.sin(t * 6 - i * 0.7) * 2.5
		y += math.sin(t * 6 - i * 0.7) * 3.5 - math.cos(side * math.pi) * 12
		alpha = unit(a / 0.06)
		local e = leave(0.3, 0.08)
		x += side * e * e * 420
		y -= e * e * 150
		rotation += side * e * 90
		size *= 1 - e * 0.55
		alpha *= 1 - e * e
	elseif style == "good" then
		local a = t - late * 0.028
		y += (1 - back(a / 0.24)) * 62
		size = 0.5 + 0.5 * back(a / 0.24)
		rotation = side * 9 + math.sin(t * 8 - i) * 2
		alpha = unit(a / 0.08)
		local e = leave(0.25, 0.07)
		y -= e * e * 58
		alpha *= 1 - e
	elseif style == "weak" then
		local a = t - late * 0.02
		size = 0.7 + 0.3 * back(a / 0.3)
		alpha = unit(a / 0.12)
		-- primero se desinfla y después se cae, letra a letra
		local sag = unit((t - 0.3) / 0.35)
		y += sag * sag * 9 * (1 + math.sin(i * 2.1))
		rotation = sag * (if i % 2 == 0 then 9 else -11)
		local fall = t - 0.6 - ((i * 7) % 5) * 0.06
		if fall > 0 then
			local floor = 100 - g.y
			local down = 560 * fall * fall
			if down > floor then
				local bounce = math.max(0, fall - math.sqrt(floor / 560))
				down = floor - math.abs(math.sin(bounce * 13)) * 26 * math.max(0, 1 - bounce * 3)
			end
			y += down
			rotation += (if i % 2 == 0 then 1 else -1) * unit(fall / 0.4) * (46 + (i % 3) * 18)
		end
		alpha *= 1 - leave(0.22, 0)
	elseif style == "smash" then
		rotation = (if i % 2 == 0 then -6 else 6) * (1 + math.max(0, 0.3 - t) * 3)
		y += (if i % 2 == 0 then -5 else 7)
		size = 1 + math.sin(math.min(math.pi, math.max(0, t - 0.12 - i * 0.02) * 14)) * 0.18
		alpha = unit(t / 0.04) * (1 - leave(0.22, 0.05))
	elseif style == "crack" then
		alpha = unit(t / 0.05)
		local a = unit((t - 0.32) / 0.14)
		local half = if g.n < 0.5 then -1 else 1
		local fall = math.max(0, t - 0.75)
		x += half * (back(a) * 30 + fall * 90)
		y += back(a) * (if half < 0 then 10 else 22) + fall * fall * (if half < 0 then 420 else 620)
		rotation = half * back(a) * 12 + half * fall * 50
		-- cada mitad gira alrededor de su centro
		y += (g.n - (if half < 0 then 0.22 else 0.78)) * word.rig.width * math.rad(half * back(a) * 12)
		alpha *= 1 - leave(0.25, 0)
	elseif style == "dodge" then
		local a = t - (1 - g.n) * 0.1
		x -= (1 - out(a / 0.16)) * 330
		rotation = -(1 - out(a / 0.26)) * 26 - 7
		y += math.sin(t * 14 - i * 0.9) * 4
		alpha = unit(a / 0.08)
		local e = unit((t - (life - 0.36) - (1 - g.n) * 0.12) / 0.22)
		x += e * e * 420
		rotation += e * 34
		size = 1 - e * 0.35
		alpha *= 1 - e
	elseif style == "boing" then
		local a = t - late * 0.045
		local decay = math.max(0.12, 1 - a * 0.85)
		local hop = math.abs(math.sin(a * 8.5))
		y -= (if a > 0 then hop * 52 * decay else 0)
		size = (0.4 + 0.6 * back(a / 0.2)) * (1 - math.max(0, 0.35 - hop) * 0.6 * decay + hop * 0.12 * decay)
		rotation = math.sin(a * 8.5) * 11 * decay
		alpha = unit(a / 0.06)
		local e = leave(0.28, 0.1)
		y -= e * 120 * (1 - e * 0.4)
		size *= 1 - e * 0.8
		alpha *= 1 - e * e
	elseif style == "boom" then
		y -= math.cos(side * math.pi) * 10
		rotation = side * 16
		alpha = unit(t / 0.08)
		local e = unit((t - 0.72) / 0.36)
		x += side * out(e) * (260 + word.rig.width * 0.4)
		y += (if i % 2 == 0 then -1 else 1) * out(e) * 110
		rotation += side * e * 220
		size *= 1 + out(e) * 0.3
		alpha *= 1 - e * e
	elseif style == "strike" then
		local a = t - late * 0.045
		local roll = out(a / 0.3)
		x -= (1 - roll) * 420
		rotation = -(1 - roll) * 360
		alpha = unit(a / 0.05)
		-- la bola pasa y tumba los bolos
		local hit = t - 0.62 - (g.x / math.max(1, word.rig.width + 300) + 0.5) * 0.5
		if hit > 0 then
			local e = math.min(hit, 0.6)
			x += e * (130 + (i % 3) * 90)
			y += -e * (430 - (i % 2) * 150) + e * e * 900
			rotation += e * (380 + (i % 4) * 90) * (if i % 2 == 0 then 1 else -1)
		end
		alpha *= 1 - leave(0.3, 0)
	elseif style == "giant" then
		local a = t - late * 0.08
		local fall = unit(a / 0.14)
		y -= (1 - fall * fall) * 230
		local squash = math.max(0, a - 0.14)
		size = 1 + math.sin(math.min(math.pi, squash * 13)) * 0.22 * math.max(0, 1 - squash * 2)
		rotation = side * 8
		alpha = unit(a / 0.04)
		local e = leave(0.3, 0.1)
		y += e * e * 120
		size *= 1 - e * 0.6
		alpha *= 1 - e
	elseif style == "reward" then
		local a = t - late * 0.03
		size = stamp(math.max(0, a), 0.2, 0.14)
		y += (1 - back(a / 0.2)) * 50 + math.sin(t * 9 - i * 0.8) * 4
		rotation = side * 8
		alpha = unit(a / 0.06)
		-- se va volando hacia el dinero, arriba a la izquierda
		local e = leave(0.34, 0.1)
		x -= e * e * (viewport().X * 0.42 / word.k)
		y -= e * e * (viewport().Y * 0.24 / word.k)
		size *= 1 - e * 0.75
		alpha *= 1 - e * e * e
	elseif style == "boss" then
		local a = t - late * 0.06
		size = stamp(math.max(0, a), 3.2, 0.14)
		rotation = (if i % 2 == 0 then -3 else 3)
		y += math.sin(t * 3 - i * 0.6) * 3
		alpha = unit(a / 0.06)
		local e = leave(0.3, 0.06)
		x += side * e * 90
		size *= 1 + e * 0.6
		alpha *= 1 - e
	elseif style == "round" then
		local a = t - late * 0.03
		local come = back(a / 0.26)
		x -= (1 - come) * 560
		rotation = (1 - unit(a / 0.3)) * -20
		y += math.sin(t * 6 - i * 0.6) * 3
		alpha = unit(a / 0.05)
		local e = unit((t - (life - 0.34) - (1 - g.n) * 0.1) / 0.24)
		x += e * e * 900
		rotation += e * 18
		alpha *= 1 - e
	else
		local a = t - late * 0.03
		size = stamp(math.max(0, a), 2.2, 0.1)
		rotation = side * 8
		alpha = unit(a / 0.05)
		local e = leave(0.22, 0.05)
		y -= e * e * 40
		size *= 1 + e * 0.3
		alpha *= 1 - e
	end
	return x, y, rotation, size, alpha
end

local function stop(word: Word)
	word.live = false
	word.rig.root.Visible = false
	freeShapes(word.rig)
end

local function pose(word: Word)
	local rig, t, l = word.rig, word.age, word.look
	local x, y, tilt, size = poseWord(word.style, l, t)
	rig.scale.Scale = word.k * size
	rig.root.Position = UDim2.fromOffset(word.x + x * word.k, word.y + y * word.k)
	rig.root.Rotation = tilt
	for index = 1, rig.used do
		local glyph = rig.glyphs[index]
		local gx, gy, rotation, s, alpha = poseGlyph(word, glyph, index, t)
		paint(glyph, gx, gy, rotation, s, alpha)
		local sweep = if word.style == "weak" or Fx.isCalm() then -1 else (t - 0.3) / 0.45
		if word.style == "perfect" and sweep > 1.3 then
			sweep = (t - 0.95) / 0.4
		end
		shine(glyph, sweep)
	end
	local fade = 1 - unit((t - (l.life - 0.25)) / 0.25)
	for index = 1, rig.shapesUsed do
		local s = rig.shapes[index]
		if s.kind ~= "tip" then
			moveShape(word, s, t, fade)
		end
	end
end

-- ---------------------------------------------------------------- arranque
local function ensure(): ScreenGui
	local gui = screen
	if gui then
		return gui
	end
	local fresh = Ui.screen("Pop", 30)
	screen = fresh
	RunService.Heartbeat:Connect(function(dt: number)
		clock += dt
		for _, word in words do
			if word.live then
				word.age += dt
				if word.age >= word.look.life then
					stop(word)
				else
					pose(word)
				end
			end
		end
		for _, sign in signs do
			local word = sign.word
			if word.live then
				word.age += dt
				local camera = workspace.CurrentCamera
				local depth = if camera
					then (sign.anchor.WorldPosition - camera.CFrame.Position):Dot(camera.CFrame.LookVector)
					else 0
				if word.age >= word.look.life or not camera or depth < 8 then
					stop(word)
					sign.gui.Enabled = false
				else
					-- tamaño en píxeles con tope: cerca de la cámara no se hace gigante
					local height = camera.ViewportSize.Y
					local perStud = height / (2 * math.tan(math.rad(camera.FieldOfView) / 2) * math.max(26, depth))
					word.k = math.min(height * 0.11, sign.studs * perStud) / 100
					sign.gui.Size = UDim2.fromOffset((word.rig.width + 160) * word.k, (word.rig.height + 160) * word.k)
					word.x = (word.rig.width + 160) * word.k / 2
					word.y = (word.rig.height + 160) * word.k / 2
					pose(word)
				end
			end
		end
		stepCombo(dt)
	end)
	return fresh
end

local function newWord(parent: Instance): Word
	return {
		rig = newRig(parent),
		style = "good",
		look = LOOKS.good,
		age = 0,
		live = false,
		k = 1,
		x = 0,
		y = 0,
		channel = "",
	}
end

local function newSign(): Sign
	local anchor = Instance.new("Attachment")
	anchor.Name = "PopSign"
	anchor.Parent = workspace.Terrain
	local gui: BillboardGui = Ui.new("BillboardGui", {
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 220,
		ClipsDescendants = false,
		Adornee = anchor,
		Enabled = false,
		Parent = ensure(),
	})
	local sign: Sign = { word = newWord(gui), gui = gui, anchor = anchor, studs = 3 }
	table.insert(signs, sign)
	return sign
end

--- El hueco libre y, si no hay, el más viejo.
local function oldest<T>(list: { T }, max: number, make: () -> T, word: (T) -> Word): T
	local best: T? = nil
	for _, item in list do
		local w = word(item)
		if not w.live then
			return item
		end
		if not best or w.age > word(best).age then
			best = item
		end
	end
	if #list < max then
		return make()
	end
	return best :: T
end

local function show(word: Word, text: string, style: string)
	local l = LOOKS[style] or LOOKS.good
	word.style = if LOOKS[style] then style else "good"
	word.look = l
	word.age = 0
	word.live = true
	freeShapes(word.rig)
	write(word.rig, text, l)
	word.rig.root.Visible = true
end

--- Cartel en pantalla. `at` manda el sitio; `quiet` = mitad de tamaño y apartado.
function Pop.word(text: string, style: string, options: Options?)
	ensure()
	local o: Options = options or {}
	local view = viewport()
	local quiet = o.quiet == true
	local l = LOOKS[style] or LOOKS.good
	local at = o.at or (if quiet then UDim2.fromScale(0.39, 0.26) else UDim2.fromScale(0.5, l.at))
	local channel = `{math.round(at.X.Scale * 10)}:{math.round(at.Y.Scale * 10)}`
	-- dos carteles nunca comparten sitio: el que estaba se va ya
	for _, other in words do
		if other.live and other.channel == channel then
			other.age = math.max(other.age, other.look.life - 0.14)
		end
	end
	local word = oldest(words, 4, function(): Word
		local fresh = newWord(ensure())
		table.insert(words, fresh)
		return fresh
	end, function(w: Word): Word
		return w
	end)
	word.channel = channel
	show(word, text, style)
	local rig = word.rig
	local tall = math.max(14, l.size * view.Y * (o.size or 1) * (if quiet then 0.5 else 1))
	local max = view.X * (if quiet then 0.36 else 0.68)
	if rig.width * tall / 100 > max and string.find(text, " ") then
		write(rig, text, l, 2)
	end
	-- el estallido, la cinta y la corona sobresalen: se cuenta en el ancho
	word.k = math.min(tall / 100, max / math.max(1, rig.width + 40))
	local half = (rig.width / 2 + 30) * word.k
	word.x =
		math.clamp(at.X.Scale * view.X + at.X.Offset, math.min(half, view.X / 2), math.max(view.X - half, view.X / 2))
	word.y = at.Y.Scale * view.Y + at.Y.Offset
	decorate(rig, word.style, l)
	pose(word)
end

--- Cartel de cómic pegado a un punto del mundo.
function Pop.world(position: Vector3, text: string, style: string, size: number?)
	ensure()
	local sign = oldest(signs, 4, newSign, function(s: Sign): Word
		return s.word
	end)
	local word = sign.word
	show(word, text, style)
	sign.studs = 2.6 * (size or 1)
	sign.anchor.WorldPosition = position
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 390
	word.k = math.min(height * 0.11, sign.studs * height / 50) / 100
	word.x, word.y = (word.rig.width + 160) * word.k / 2, (word.rig.height + 160) * word.k / 2
	-- sin adorno propio de cómic, un estallido detrás para que sea cartel
	if word.style == "smash" or word.style == "perfect" or word.style == "boss" or word.style == "round" then
		decorate(word.rig, word.style, word.look)
	else
		local l = word.look
		burstDecor(word.rig, word.rig.width * 0.9, word.rig.height * 1.15, Ui.WHITE, hex("#FFF2B8"), l.ink)
	end
	sign.gui.Size = UDim2.fromOffset(word.x * 2, word.y * 2)
	sign.gui.Enabled = true
	pose(word)
end

-- ---------------------------------------------------------------- combo
type Combo = {
	root: Frame,
	scale: UIScale,
	fire: Rig,
	number: Rig,
	label: Rig,
	money: Rig,
	mult: Rig,
	best: TextLabel,
	state: "off" | "live" | "ending",
	count: number,
	record: number,
	tier: number,
	quiet: boolean,
	--- segundos desde el último golpe (o desde que empezó el final)
	age: number,
	--- segundos en total, para las llamas
	time: number,
	raised: boolean,
	k: number,
	x: number,
	y: number,
	total: number,
	ending: EndOptions,
}

local combo: Combo? = nil
local FLAMES = 18
--- trozos de cada llama: borde de tinta, color de fuera y color de dentro (cada uno gota)
local flames: { { Shape } } = {}
local ring: Shape? = nil

local function newCombo(): Combo
	local root = layer(ensure(), 4)
	root.Visible = false
	local scale: UIScale = Ui.new("UIScale", { Parent = root })
	local best = Ui.text({
		FontFace = Ui.TITLE,
		Size = UDim2.fromOffset(200, 46),
		Position = UDim2.fromOffset(0, 134),
		AnchorPoint = CENTRE,
		stroke = 5,
		maxText = 40,
		ZIndex = 4,
		Parent = root,
	})
	local made: Combo = {
		root = root,
		scale = scale,
		fire = newRig(root),
		number = newRig(root),
		label = newRig(root),
		money = newRig(root),
		mult = newRig(root),
		best = best,
		state = "off",
		count = 0,
		record = 0,
		tier = 1,
		quiet = false,
		age = 0,
		time = 0,
		raised = false,
		k = 1,
		x = 0,
		y = 0,
		total = 0,
		ending = {},
	}
	for _, rig in { made.fire, made.number, made.label, made.money, made.mult } do
		rig.root.Visible = true
	end
	made.fire.root.ZIndex = 0
	made.number.root.ZIndex = 2
	made.label.root.ZIndex = 3
	made.money.root.ZIndex = 5
	made.mult.root.ZIndex = 6
	local fire = made.fire
	local halo = shape(fire, fire.behind, "halo", 0, 0, 10, 10, Ui.WHITE, 0.5, 10)
	halo.frame.BackgroundTransparency = 1
	ring = halo
	-- primero todas las tintas, luego todos los colores: el contorno del fuego es uno
	for index = 1, FLAMES do
		local parts = {}
		for depth = 1, 3 do
			local parent = if depth == 1 then fire.behind elseif depth == 2 then fire.letters else fire.front
			local body, tip = drop(fire, "flame", parent, Ui.INK)
			table.insert(parts, body)
			table.insert(parts, tip)
		end
		flames[index] = parts
	end
	return made
end

local function tierOf(count: number): number
	local tier = 1
	for index, at in STEPS do
		if count >= at then
			tier = index
		end
	end
	return tier
end

local function burn(c: Combo, strength: number)
	local tier = c.tier
	local amount = if tier < 2 or strength <= 0 then 0 else math.min(FLAMES, 6 + tier * 3)
	local colors = FIRE[tier]
	local calm = Fx.isCalm()
	local wide = math.max(110, c.number.width * 1.08)
	for index, parts in flames do
		if index > amount then
			for _, part in parts do
				part.frame.Visible = false
			end
			continue
		end
		local seat = ((index * 7) % amount) / math.max(1, amount - 1) - 0.5
		local beat = ((if calm then 0 else c.time * (1.5 + (index % 4) * 0.2)) + index * 0.37) % 1
		local x = seat * wide + (if calm then 0 else math.sin(c.time * 7 + index) * 7)
		local rise = 84 + tier * 17 - math.abs(seat) * 70
		local y = 40 - beat * rise
		local d = (40 + tier * 7) * (1 - beat * 0.72) * (1 - math.abs(seat) * 0.3) * strength
		local lean = -seat * 26 + (if calm then 0 else math.sin(c.time * 9 + index * 2) * 14)
		for depth = 1, 3 do
			local body, tip = parts[depth * 2 - 1], parts[depth * 2]
			local color = if depth == 1 then Ui.INK else hex(colors[depth - 1])
			body.frame.BackgroundColor3 = color
			tip.frame.BackgroundColor3 = color
			local side = if depth == 1 then d + 10 elseif depth == 2 then d else d * 0.55
			putDrop(body, tip, x, y + (if depth == 3 then d * 0.16 else 0), side, 1, lean)
		end
	end
end

local function hideCombo()
	local c = combo
	if c then
		c.state = "off"
		c.root.Visible = false
	end
end

--- Coloca las letras de una parte del contador.
local function letters(rig: Rig, x: number, y: number, size: number, rotation: number, wave: number, t: number)
	rig.root.Position = UDim2.fromOffset(x, y)
	rig.scale.Scale = size
	rig.root.Rotation = rotation
	for index = 1, rig.used do
		local g = rig.glyphs[index]
		local bob = if Fx.isCalm() then 0 else math.sin(t * 7 - index * 0.8) * wave
		paint(g, g.x, g.y + bob, bob * 0.8, 1, 1)
		shine(g, if Fx.isCalm() then -1 else ((t * 0.9) % 1.4) / 0.6)
	end
end

local function place(c: Combo)
	local t, calm = c.age, Fx.isCalm()
	local tier = c.tier
	local ending = c.state == "ending"
	local grow = 1 + (tier - 1) * 0.085
	-- cada subida estampa el número; si además cambia de tramo, más fuerte
	local hit = if ending or calm then 1 else stamp(t, if c.raised then 2.4 else 1.75, 0.09)
	local lean = (if c.count % 2 == 0 then 1 else -1) * (if calm then 0 else 5 + tier * 1.3)
	local tilt = if ending then lean * 0.5 else lean * (1 + math.max(0, 0.3 - t) * 2.5)
	local x, y, size = c.x, c.y, c.k
	local spin = 0
	if not calm and not ending then
		local shake = ({ 0, 0.8, 1.7, 2.8, 4 })[tier] * (1 + math.max(0, 0.35 - t) * 3)
		x += math.sin(c.time * 67) * shake * c.k
		y += math.cos(c.time * 53) * shake * c.k
	end
	local fire = 1
	if ending then
		-- final: recuento, multiplicador y vuelo al dinero
		local fly = unit((t - 1.35) / 0.45)
		local view = viewport()
		local goal = Vector2.new(view.X * 0.1, view.Y * 0.07)
		local target = c.ending.target
		local gui = screen
		if target and target.Parent and gui then
			goal = target.AbsolutePosition + target.AbsoluteSize / 2 - gui.AbsolutePosition
		end
		local e = fly * fly
		x += (goal.X - c.x) * e
		y += (goal.Y - c.y) * e - math.sin(math.pi * fly) * view.Y * 0.1
		size *= (1 - e * 0.82) * (1 + math.sin(math.pi * unit(t / 0.16)) * -0.12)
		spin = if calm then 0 else -e * 40
		fire = 1 - unit((t - 0.9) / 0.4)
		if fly >= 1 then
			hideCombo()
			if target and target.Parent then
				Ui.pop(target, 1.22)
			end
			local arrive = c.ending.onArrive
			if arrive then
				arrive()
			end
			return
		end
	end
	c.root.Position = UDim2.fromOffset(x, y)
	c.root.Rotation = spin
	c.scale.Scale = size
	letters(c.number, 0, -6, grow * hit * 1.5, tilt, if tier >= 4 then 2.5 else 0, c.time)
	c.fire.root.Position = UDim2.fromOffset(0, 0)
	c.fire.scale.Scale = grow * 1.4 * (if calm then 1 else 1 + math.max(0, 0.2 - t) * 1.2)
	burn(c, fire)
	local halo = ring
	if halo then
		local a = unit(t / 0.35)
		local side = 120 + out(a) * 260
		put(halo, 0, -6, side, side * 0.75, 0, 1)
		halo.frame.BackgroundTransparency = 1
		halo.edge.Color = c.number.glyphs[1].shade.Color.Keypoints[3].Value
		halo.edge.Transparency = a
		halo.frame.Visible = c.raised and not ending and a < 1 and not calm
	end
	local counting = ending and c.total > 0
	c.label.root.Visible = not counting
	c.best.Visible = not ending and c.record >= 2
	local under = 74 * grow + 10
	letters(c.label, 0, under, 0.5 + tier * 0.02, tilt * 0.4, 7, c.time)
	c.best.Position = UDim2.fromOffset(0, under + 50)
	c.money.root.Visible = counting and t > 0.1
	c.mult.root.Visible = counting and (c.ending.mult or 1) > 1.001 and t > 0.8
	if counting then
		local sum = c.total * out((t - 0.15) / 0.6)
		local text = "+" .. Fmt.cash(if t > 0.75 then c.total else math.floor(sum))
		if text ~= c.money.text then
			write(c.money, text, LOOKS.reward)
		end
		local thump = if calm then 1 else 1 + math.max(0, 0.12 - math.abs(t - 0.8)) * 2.4
		letters(c.money, 0, under + 8, 0.78 * thump * (0.4 + 0.6 * back((t - 0.1) / 0.2)), -3, 0, c.time)
		letters(
			c.mult,
			math.max(70, c.number.width * grow) * 0.95,
			-70 * grow,
			0.86 * (if calm then 1 else stamp(math.max(0, t - 0.8), 3, 0.1)),
			14,
			0,
			c.time
		)
	end
end

stepCombo = function(dt: number)
	local c = combo
	if not c or c.state == "off" then
		return
	end
	c.age += dt
	c.time += dt
	-- por si nadie lo cierra
	if c.state == "live" and c.age > 30 then
		hideCombo()
		return
	end
	place(c)
end

--- Contador vivo de combo. `best` es el mejor hasta ahora; `quiet`, para el automático.
function Pop.combo(count: number, best: number?, quiet: boolean?)
	ensure()
	if count < 2 then
		return
	end
	local c = combo or newCombo()
	combo = c
	local fresh = c.state ~= "live"
	local tier = tierOf(count)
	c.raised = fresh or tier > c.tier
	c.state = "live"
	c.count = count
	c.tier = tier
	c.record = math.max(best or 0, if fresh then 0 else c.record)
	c.quiet = quiet == true
	c.age = 0
	if fresh then
		c.time = 0
	end
	if c.raised and tier > 1 and not flash() then
		c.raised = false
	end
	local view = viewport()
	c.k = view.Y * (if c.quiet then 0.068 else 0.125) / 100
	-- a la derecha del centro, sin tapar la peonza ni las mejoras
	c.x = view.X * (if c.quiet then 0.63 else 0.595)
	c.y = view.Y * (if c.quiet then 0.31 else 0.43)
	local style = LOOKS["combo" .. tier]
	write(c.number, "×" .. count, style, 1, 0.55)
	write(c.label, "COMBO", style)
	local record = c.record >= 2
	c.best.Text = if record then `👑 {math.max(c.record, count)}` else ""
	c.best.TextColor3 = if count > c.record then hex("#FFD21E") else Ui.WHITE
	c.root.Visible = true
	place(c)
end

--- Fin de la tirada: recuenta `total` (dinero), enseña el multiplicador y vuela al dinero.
function Pop.comboEnd(total: number, options: EndOptions?)
	local c = combo
	if not c or c.state ~= "live" then
		return
	end
	c.state = "ending"
	c.age = 0
	c.raised = false
	c.total = total
	c.ending = options or {}
	local mult = c.ending.mult
	if mult and mult > 1.001 then
		write(c.mult, "×" .. (string.gsub(string.format("%.1f", mult), "%.0$", "")), LOOKS.combo3)
	end
	place(c)
end

--- Quita todo al instante (al cambiar de pantalla).
function Pop.clear()
	for _, word in words do
		stop(word)
	end
	for _, sign in signs do
		stop(sign.word)
		sign.gui.Enabled = false
	end
	hideCombo()
end

--- Crea las reservas de antemano para que el primer golpe no dé un tirón.
function Pop.start()
	ensure()
	while #words < 3 do
		local word = newWord(ensure())
		write(word.rig, "MMMMMMMMMMMM", LOOKS.good)
		table.insert(words, word)
	end
	while #signs < 3 do
		write(newSign().word.rig, "MMMMMMMM", LOOKS.good)
	end
	combo = combo or newCombo()
end

return Pop
