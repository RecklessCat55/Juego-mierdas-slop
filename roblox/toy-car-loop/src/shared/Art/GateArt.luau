--!strict
--[[
	El arco de cada tipo de puerta. Color y silueta propios: se reconoce de lejos y sin
	leer. Las medidas son para una pista de 10 studs, con el asfalto en y = 0 y los
	coches yendo hacia −Z.
]]

local Cars = require(script.Parent.Parent.Cars)
local Fmt = require(script.Parent.Parent.Kit.Fmt)
local Gates = require(script.Parent.Parent.Gates)
local LapSim = require(script.Parent.Parent.Util.LapSim)
local Make = require(script.Parent.Parent.Kit.Make)

export type Detail = "full" | "cheap" | "flat"
--- dónde está puesta, para los que dependen de ello, y cuánto vale un punto en dinero
export type Context = { slot: number?, count: number?, cars: number?, unit: number? }

local GateArt = {}

--- altura a la que va el cartel
GateArt.TOP = 15.5

local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(35, 26, 61)
local POST = 5.8
local BEAM = 8.6

function GateArt.color(kind: string): Color3
	return Color3.fromHex(Gates.byId[kind].color)
end

local function block(size: Vector3, at: Vector3, color: Color3, turn: Vector3?): Make.Piece
	return { s = "block", z = size, p = at, c = color, r = turn, shadow = false }
end

local function ball(size: number, at: Vector3, color: Color3, glow: boolean?): Make.Piece
	return {
		s = "ball",
		z = Vector3.new(size, size, size),
		p = at,
		c = color,
		m = if glow then Enum.Material.Neon else nil,
		shadow = false,
	}
end

--- cilindro tumbado a lo ancho de la pista
local function bar(length: number, thick: number, at: Vector3, color: Color3): Make.Piece
	return { s = "cyl", z = Vector3.new(length, thick, thick), p = at, c = color, shadow = false }
end

local function add(list: { Make.Piece }, ...: Make.Piece)
	for _, piece in { ... } do
		table.insert(list, piece)
	end
end

--- los dos postes, desde debajo del asfalto
local function posts(list: { Make.Piece }, height: number, thick: number, color: Color3, round: boolean?, z: number?)
	for _, side in { -1, 1 } do
		local at = Vector3.new(side * POST, height / 2 - 0.6, z or 0)
		if round then
			add(list, {
				s = "cyl",
				z = Vector3.new(height + 1.2, thick, thick),
				p = at,
				r = Vector3.new(0, 0, 90),
				c = color,
			})
		else
			add(list, block(Vector3.new(thick, height + 1.2, thick), at, color))
		end
	end
end

local SHAPES: { [string]: (list: { Make.Piece }, color: Color3) -> () } = {
	-- redondo y con un «+» encima
	add = function(list, color)
		posts(list, BEAM, 1.4, color, true)
		add(list, bar(POST * 2, 1.5, Vector3.new(0, BEAM, 0), color))
		add(list, ball(2.1, Vector3.new(-POST, BEAM, 0), color), ball(2.1, Vector3.new(POST, BEAM, 0), color))
		add(
			list,
			block(Vector3.new(1, 3.2, 1), Vector3.new(0, BEAM + 2.2, 0), WHITE),
			block(Vector3.new(3.2, 1, 1), Vector3.new(0, BEAM + 2.2, 0), WHITE)
		)
	end,
	-- tejado en punta y un aspa
	mult = function(list, color)
		posts(list, BEAM - 1, 1.3, color)
		for _, side in { -1, 1 } do
			add(
				list,
				block(
					Vector3.new(6.6, 1.3, 1.5),
					Vector3.new(side * 2.95, BEAM + 0.3, 0),
					color,
					Vector3.new(0, 0, -side * 22)
				)
			)
		end
		for _, turn in { -45, 45 } do
			add(list, block(Vector3.new(0.9, 3.6, 0.9), Vector3.new(0, BEAM + 2.6, 0), WHITE, Vector3.new(0, 0, turn)))
		end
	end,
	-- dos arcos finos, uno detrás de otro
	echo = function(list, color)
		for index, z in { -1.3, 1.3 } do
			local tone = if index == 1 then color else color:Lerp(WHITE, 0.55)
			local top = BEAM + (index - 1) * 1.6
			posts(list, top, 0.8, tone, true, z)
			add(list, bar(POST * 2 + 0.8, 0.9, Vector3.new(0, top, z), tone))
		end
	end,
	-- eslabones
	chain = function(list, color)
		for _, side in { -1, 1 } do
			for link = 0, 2 do
				local wide = if link % 2 == 0 then Vector3.new(1.9, 3.3, 0.8) else Vector3.new(0.8, 3.3, 1.9)
				add(list, block(wide, Vector3.new(side * POST, 1.2 + link * 3, 0), color))
			end
		end
		for link = -1, 1 do
			local wide = if link == 0 then Vector3.new(4.6, 0.8, 2) else Vector3.new(4.6, 2, 0.8)
			add(list, block(wide, Vector3.new(link * 3.9, BEAM + 0.4, 0), color))
		end
	end,
	-- un remolque con ruedas
	convoy = function(list, color)
		posts(list, BEAM, 1.2, color)
		add(list, block(Vector3.new(POST * 2 + 1.2, 1.8, 2.2), Vector3.new(0, BEAM + 0.5, 0), color))
		add(list, block(Vector3.new(3, 2, 2), Vector3.new(3.4, BEAM + 2.4, 0), WHITE))
		for _, x in { -4.6, -1.8, 4.6 } do
			add(list, {
				s = "cyl",
				z = Vector3.new(2.6, 2.1, 2.1),
				p = Vector3.new(x, BEAM - 0.3, 0),
				r = Vector3.new(0, 90, 0),
				c = DARK,
				shadow = false,
			})
		end
	end,
	-- semáforo de salida
	pole = function(list, color)
		posts(list, BEAM, 1.3, color)
		add(list, block(Vector3.new(POST * 2, 1.3, 1.4), Vector3.new(0, BEAM, 0), WHITE))
		add(list, block(Vector3.new(6.6, 2.8, 1.4), Vector3.new(0, BEAM + 2, 0), DARK))
		for index, light in { "FF4050", "FFD23B", "4CFF66" } do
			add(list, ball(1.8, Vector3.new((index - 2) * 2.1, BEAM + 2, 0.6), Color3.fromHex(light), true))
		end
	end,
	-- cámara de fotos
	photo = function(list, color)
		posts(list, BEAM, 0.9, color)
		add(list, block(Vector3.new(POST * 2, 0.9, 0.9), Vector3.new(0, BEAM, 0), color))
		add(list, block(Vector3.new(5.6, 3.6, 2.2), Vector3.new(0, BEAM + 2.1, 0), color))
		add(list, {
			s = "cyl",
			z = Vector3.new(1.4, 2.7, 2.7),
			p = Vector3.new(0, BEAM + 2, 1.3),
			r = Vector3.new(0, 90, 0),
			c = WHITE,
			shadow = false,
		})
		add(list, ball(1.4, Vector3.new(2, BEAM + 4.2, 0), Color3.fromHex("BFF4FF"), true))
	end,
	-- postes inclinados y flechas de velocidad
	boost = function(list, color)
		for _, side in { -1, 1 } do
			add(
				list,
				block(
					Vector3.new(1.2, BEAM + 2, 1.2),
					Vector3.new(side * POST, BEAM / 2, 0),
					color,
					Vector3.new(-16, 0, 0)
				)
			)
		end
		add(list, block(Vector3.new(POST * 2, 1, 1), Vector3.new(0, BEAM + 0.2, -1.2), color))
		for index = 0, 2 do
			for _, side in { -1, 1 } do
				add(
					list,
					block(
						Vector3.new(3.2, 0.8, 1),
						Vector3.new(side * 1.25, BEAM + 1.2, 1.4 - index * 2),
						if index == 1 then WHITE else color,
						Vector3.new(0, side * -38, 0)
					)
				)
			end
		end
	end,
	-- arco de bombillas
	jackpot = function(list, color)
		posts(list, BEAM - 2, 1.4, color)
		local bulbs = { "FF5A7A", "38A2FF", "4CFF66" }
		for index = 0, 6 do
			local angle = math.pi * index / 6
			local at = Vector3.new(-math.cos(angle) * POST, BEAM - 2 + math.sin(angle) * 5, 0)
			local tone = if index % 2 == 0 then color else Color3.fromHex(bulbs[(index + 1) // 2 % 3 + 1])
			add(list, ball(2.3, at, tone, index % 2 == 1))
		end
	end,
}

function GateArt.pieces(kind: string, detail: Detail?): { Make.Piece }
	local color = GateArt.color(kind)
	local list: { Make.Piece } = {}
	if detail == "flat" then
		add(list, block(Vector3.new(9.6, 0.3, 3), Vector3.new(0, 0.1, 0), color))
	elseif detail == "cheap" then
		posts(list, BEAM, 1.3, color)
		add(list, block(Vector3.new(POST * 2 + 1.3, 1.8, 1.4), Vector3.new(0, BEAM + 0.2, 0), color))
	else
		SHAPES[kind](list, color)
	end
	return list
end

--- El arco puesto en `at` (un marco de la pista).
function GateArt.build(kind: string, at: CFrame, parent: Instance, detail: Detail?): Model
	return Make.static(kind, GateArt.pieces(kind, detail), at, 1, parent)
end

local function times(value: number): string
	local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
	return "×" .. text
end

--- Lo que pone el cartel: lo que hace ESA puerta donde está.
function GateArt.label(kind: string, level: number, context: Context?): string
	local where: Context = context or {}
	local power = LapSim.power(kind, level)
	local slot = where.slot or 1
	if kind == "add" then
		return "+" .. Fmt.short(power * (where.unit or 1))
	elseif kind == "mult" then
		return times(power)
	elseif kind == "echo" then
		return `🔁 {math.floor(power * 100 + 0.5)}%`
	elseif kind == "chain" then
		return `🔗 {times(1 + power * (slot - 1))}`
	elseif kind == "convoy" then
		return `🚗 {times(1 + power * math.min(where.cars or 1, #Cars.list))}`
	elseif kind == "pole" then
		return `🚥 {times(if slot == 1 then power else Gates.MISPLACED)}`
	elseif kind == "photo" then
		return `📸 {times(if slot == (where.count or slot) then power else Gates.MISPLACED)}`
	elseif kind == "boost" then
		return `💨 +{math.floor(power * 100 + 0.5)}%`
	end
	return `🎉 {times(power)}`
end

--- El cartel flotante (quien lo llama le pone padre, `Adornee` y altura).
function GateArt.sign(kind: string): (BillboardGui, TextLabel)
	local color = GateArt.color(kind)
	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSign"
	gui.Size = UDim2.new(3.4, 30, 1.7, 13)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = color
	card.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.34, 0)
	corner.Parent = card
	local rim = Instance.new("UIStroke")
	rim.Thickness = 2
	rim.Color = WHITE
	rim.Parent = card
	card.Parent = gui
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.92)
	label.Position = UDim2.fromScale(0.03, 0.04)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	label.TextColor3 = WHITE
	label.TextScaled = true
	local outline = Instance.new("UIStroke")
	outline.Thickness = 2
	outline.Color = DARK
	outline.Parent = label
	label.Parent = card
	return gui, label
end

return GateArt
