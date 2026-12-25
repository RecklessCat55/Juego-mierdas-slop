--!strict
--[[
	El dibujo de cada coche: una lista de piezas, como un juguete de construcción. Lo
	usan las pistas, el desfile, la carrera y las miniaturas de los menús.
	Un coche normal mide unos 8 studs de largo (z) y 5 de ancho (x), pisa en y = 0 y
	mira a −Z.

	Cada modelo separa `paint` (la carrocería, que el acabado tiñe) de `trim` (cara,
	luces y adornos, que no cambian): así ningún acabado deja al coche sin ojos.
	Presupuesto: 14 piezas hasta Épico y 24 de Legendario en adelante, ruedas incluidas.
]]

local Cars = require(script.Parent.Parent.Cars)
local Make = require(script.Parent.Parent.Kit.Make)

type Piece = Make.Piece
type Model = {
	paint: { Piece },
	trim: { Piece },
	--- color del tapacubos
	hub: string?,
	--- separación de las ruedas de atrás y distancia entre ejes, si el objeto lo pide
	rear: number?,
	axle: number?,
}

local CarArt = {}

CarArt.LENGTH = 8

local NEON = Enum.Material.Neon
local WHITE = Color3.fromHex("FFFFFF")
local SHADE = Color3.fromHex("140E22")
local BLACK = "1C1530"
local TIRE = "2E2A40"
local GOLD = "FFC93B"

-- ---------------------------------------------------------------- piezas sueltas
local function B(
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
	turn: Vector3?,
	material: Enum.Material?
): Piece
	return { z = Vector3.new(sx, sy, sz), p = Vector3.new(x, y, z), c = Color3.fromHex(color), r = turn, m = material }
end

--- cuña: alta por detrás (+Z)
local function W(
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
	turn: Vector3?
): Piece
	local piece = B(x, y, z, sx, sy, sz, color, turn)
	piece.s = "wedge"
	return piece
end

local function ball(x: number, y: number, z: number, d: number, color: string, material: Enum.Material?): Piece
	local piece = B(x, y, z, d, d, d, color, nil, material)
	piece.s = "ball"
	return piece
end

local function cylinder(
	length: number,
	d: number,
	x: number,
	y: number,
	z: number,
	color: string,
	turn: Vector3?,
	material: Enum.Material?
): Piece
	local piece = B(x, y, z, length, d, d, color, turn, material)
	piece.s = "cyl"
	return piece
end

--- cilindro tumbado de lado a lado
local function CX(length: number, d: number, x: number, y: number, z: number, color: string, m: Enum.Material?): Piece
	return cylinder(length, d, x, y, z, color, nil, m)
end

--- cilindro de pie; `lean` lo vence hacia −X y `back` hacia atrás
local function CY(
	length: number,
	d: number,
	x: number,
	y: number,
	z: number,
	color: string,
	m: Enum.Material?,
	lean: number?,
	back: number?
): Piece
	return cylinder(length, d, x, y, z, color, Vector3.new(back or 0, 0, 90 + (lean or 0)), m)
end

--- cilindro a lo largo del coche; `up` levanta el morro
local function CZ(
	length: number,
	d: number,
	x: number,
	y: number,
	z: number,
	color: string,
	m: Enum.Material?,
	up: number?
): Piece
	return cylinder(length, d, x, y, z, color, Vector3.new(up or 0, 90, 0), m)
end

local function join(...: { Piece }): { Piece }
	local all: { Piece } = {}
	for i = 1, select("#", ...) do
		for _, piece in (select(i, ...)) do
			table.insert(all, piece)
		end
	end
	return all
end

--- Corre piezas a un lado (la cara de la luna va en su parte gorda).
local function shift(list: { Piece }, x: number): { Piece }
	for _, piece in list do
		piece.p += Vector3.new(x, 0, 0)
	end
	return list
end

local function named(piece: Piece, name: string): Piece
	piece.n = name
	return piece
end

--- Dos ojos saltones: a `half` del centro, mirando al frente. `glint` añade el brillo
--- que sólo se permiten los coches caros.
local function eyes(half: number, y: number, z: number, d: number, glint: boolean?, iris: string?): { Piece }
	local list: { Piece } = {}
	for side = -1, 1, 2 do
		local ring = ball(side * half, y, z, d, iris or "FFFFFF", if iris then NEON else nil)
		local pupil = ball(side * half * 0.94, y - d * 0.03, z - d * 0.34, d * 0.6, BLACK)
		table.insert(list, named(ring, "Eye"))
		table.insert(list, named(pupil, "Pupil"))
		if glint then
			local shine = ball(side * half * 0.94 - d * 0.12, y + d * 0.13, z - d * 0.62, d * 0.2, "FFFFFF", NEON)
			table.insert(list, shine)
		end
	end
	return list
end

--- Orejas triangulares vistas de frente.
local function ears(half: number, y: number, z: number, w: number, h: number, t: number, color: string): { Piece }
	return {
		W(-half, y, z, t, h, w, color, Vector3.new(0, -90, 0)),
		W(half, y, z, t, h, w, color, Vector3.new(0, 90, 0)),
	}
end

-- ---------------------------------------------------------------- los 36 modelos
local MODELS: { [string]: () -> Model } = {}

-- Comunes: un solo objeto, una sola idea

MODELS.woody = function(): Model
	return {
		paint = {
			B(0, 2.05, 0, 3.7, 1.9, 7, "D29A5C"),
			B(0, 3.7, 1.1, 3.1, 1.5, 3.4, "EDC388"),
			B(0, 2.1, 0.2, 3.78, 0.3, 6.6, "9C6834"),
		},
		trim = join({ CY(1.3, 1.6, 0, 5.05, 1.1, "E8503F") }, eyes(0.9, 2.45, -3.45, 1.3)),
		hub = "E8503F",
	}
end

MODELS.brick = function(): Model
	return {
		paint = {
			B(0, 2.4, 0, 3.8, 2.6, 6.8, "D0573A"),
			CY(0.3, 1.7, 0, 3.72, -2.1, "7A2A1C"),
			CY(0.3, 1.7, 0, 3.72, 0.1, "7A2A1C"),
			CY(0.3, 1.7, 0, 3.72, 2.3, "7A2A1C"),
		},
		trim = eyes(0.95, 2.7, -3.4, 1.4),
		hub = "FFD23B",
	}
end

MODELS.crayon = function(): Model
	return {
		paint = {
			CZ(5.2, 3, 0, 2.4, 1.1, "2766E8"),
			CZ(3.2, 3.18, 0, 2.4, 1.3, "8FCBFF"),
			CZ(1.2, 2.1, 0, 2.4, -2, "2766E8"),
			CZ(1.4, 0.95, 0, 2.4, -3.2, "2766E8"),
		},
		trim = eyes(0.72, 4.05, -0.9, 1.25),
		hub = "8FCBFF",
	}
end

MODELS.banana = function(): Model
	return {
		paint = {
			CZ(4.4, 2.7, 0, 2.3, 0.1, "FFD52E"),
			CZ(2.6, 2.25, 0, 2.95, -2.7, "FFD52E", nil, 30),
			CZ(2.6, 2.1, 0, 3.15, 2.8, "FFD52E", nil, -40),
			CZ(1.3, 0.85, 0, 4.25, 4.05, "7A5A1E", nil, -45),
		},
		trim = eyes(0.58, 3.8, -3.8, 1.1),
		hub = "7A5A1E",
	}
end

MODELS.sneaker = function(): Model
	return {
		paint = {
			B(0, 1.4, 0, 4.1, 0.9, 8, "FFFFFF"),
			W(0, 2.7, -1.6, 3.7, 1.7, 4.2, "F4454F"),
			B(0, 3.2, 2.15, 3.7, 2.7, 3.3, "F4454F"),
		},
		trim = join({ B(0, 2.8, -1.2, 1.3, 0.25, 3.2, "FFFFFF", Vector3.new(-22, 0, 0)) }, eyes(1.05, 3.05, -2.4, 1.2)),
		hub = "3FA7FF",
	}
end

MODELS.soap = function(): Model
	return {
		paint = {
			B(0, 2.3, 0, 3.8, 2.3, 4.8, "FF8FBC"),
			CX(3.8, 2.3, 0, 2.3, -2.4, "FF8FBC"),
			CX(3.8, 2.3, 0, 2.3, 2.4, "FF8FBC"),
		},
		trim = join({ ball(0.5, 4.2, 1, 2.3, "E9FBFF") }, eyes(0.9, 2.75, -3.35, 1.25)),
		hub = "7FE3D0",
	}
end

-- Raros

MODELS.duck = function(): Model
	return {
		paint = {
			CZ(5.2, 3.6, 0, 2.5, 0.7, "FFD21F"),
			B(0, 3.75, 3.1, 2.3, 1.5, 1.7, "FFD21F", Vector3.new(-32, 0, 0)),
			ball(0, 4.75, -1.6, 3.3, "FFD21F"),
		},
		trim = join({ B(0, 4.2, -3.35, 2, 0.6, 1.3, "FF7A14") }, eyes(0.72, 5.3, -2.85, 1)),
		hub = "FF7A14",
	}
end

MODELS.toaster = function(): Model
	return {
		paint = {
			B(0, 2.75, 0, 3.9, 3.1, 6, "F2604C"),
		},
		trim = join({
			B(0, 4.9, -1.25, 3.1, 2.1, 1, "F0B85A"),
			B(0, 4.7, 1.3, 3.1, 2.1, 1, "D9953F"),
			B(2.1, 3.1, 1.6, 0.5, 0.45, 1.3, "FFF0DA"),
		}, eyes(0.95, 3.05, -3, 1.35)),
		hub = "FFF0DA",
	}
end

MODELS.burger = function(): Model
	return {
		paint = {
			CY(1, 4.9, 0, 1.65, 0, "E59A3E"),
			CY(0.85, 5.1, 0, 2.5, 0, "6B341F"),
			B(0, 3.1, 0, 4.1, 0.45, 4.1, "62C636", Vector3.new(0, 45, 0)),
			ball(0, 3.35, 0, 4.7, "F0A848"),
		},
		trim = eyes(0.85, 4.35, -2.05, 1.25),
		hub = "E8453C",
	}
end

MODELS.bathtub = function(): Model
	return {
		paint = {
			B(0, 2.45, 0, 3.9, 2.6, 6.4, "35C3D8"),
			CX(4.3, 1, 0, 3.8, -3.15, GOLD),
		},
		trim = join({
			ball(0.3, 3.9, 0.9, 3.1, "F1FCFF"),
			ball(-0.9, 3.9, -1.2, 1.9, "DDF6FF"),
		}, eyes(0.95, 2.55, -3.2, 1.3)),
		hub = GOLD,
	}
end

MODELS.pizza = function(): Model
	-- una pizza entera rodando de canto, con la cara al frente
	return {
		paint = {
			CZ(1.7, 6, 0, 3.7, 0, "D88A33"),
			CZ(2, 4.9, 0, 3.7, 0, "FFD03A"),
		},
		trim = join({
			CZ(2.2, 1.35, -1.25, 5, 0, "D8351F"),
			CZ(2.2, 1.2, 1.3, 2.55, 0, "D8351F"),
		}, eyes(0.82, 3.9, -1.15, 1.35)),
		hub = "DE3A26",
		axle = 1.7,
	}
end

MODELS.cactus = function(): Model
	return {
		paint = {
			B(0, 1.95, 0, 3.7, 1.7, 6, "DD6E3A"),
			CY(4.8, 2.7, 0, 5.1, 0, "34A853"),
			CY(3.1, 1.5, -1.9, 5.5, 0.1, "34A853", nil, 38),
			CY(3.1, 1.5, 1.9, 4.9, 0.1, "34A853", nil, -38),
		},
		trim = eyes(0.62, 5.5, -1.3, 1.15),
		hub = "FF6FB8",
	}
end

-- Épicos

MODELS.cat = function(): Model
	return {
		paint = join({ B(0, 2.9, -0.2, 4, 3.2, 5.6, "FF962E") }, ears(1.25, 5.15, -2.4, 1.5, 1.5, 0.8, "FF962E")),
		-- una sola varilla atraviesa el morro y hace los bigotes de los dos lados
		trim = join({ B(0, 2.45, -3.1, 5.4, 0.16, 0.16, "FFF4E6") }, eyes(0.95, 3.45, -2.95, 1.45)),
		hub = "FFF0DA",
	}
end

MODELS.shark = function(): Model
	return {
		paint = {
			CZ(6.2, 3.7, 0, 2.75, 0.2, "5F87B8"),
			W(0, 5.65, 0.7, 0.55, 2.6, 2.8, "3F6391"),
			B(0, 2.3, 0.9, 6.4, 0.4, 1.7, "3F6391"),
		},
		trim = join({ B(0, 1.9, -2.95, 2.5, 0.55, 0.2, "FFFFFF") }, eyes(0.9, 3.4, -2.9, 1.3)),
		hub = "BFE0FF",
	}
end

MODELS.melon = function(): Model
	-- dos discos por el centro: las rayas van de polo a polo, como en una sandía
	local stripes: { Piece } = {}
	for _, turn in { 42, 138 } do
		table.insert(stripes, cylinder(0.6, 5.08, 0, 3.45, 0, "1C6E2C", Vector3.new(0, turn, 0)))
	end
	return {
		paint = join({ ball(0, 3.45, 0, 5, "6FD04A") }, stripes),
		trim = join({ CY(1.1, 0.55, 0, 6.3, 0, "7A5A24", nil, 22) }, eyes(0.85, 3.8, -2.4, 1.3)),
		hub = "FF4F63",
	}
end

MODELS.robot = function(): Model
	return {
		paint = {
			B(0, 2.3, 0, 3.6, 2.2, 5.8, "7F9AC2"),
			B(0, 4.7, -0.8, 3.4, 2.5, 3, "D3E2F5"),
			CX(4.3, 1.1, 0, 4.7, -0.8, "FF5A5F"),
			CY(1.4, 0.35, 0, 6.6, -0.8, "4F5F7E"),
		},
		trim = {
			ball(0, 7.5, -0.8, 0.95, "FF4F5E", NEON),
			B(-0.78, 5.1, -2.32, 0.95, 0.95, 0.2, "43EFFF", nil, NEON),
			B(0.78, 5.1, -2.32, 0.95, 0.95, 0.2, "43EFFF", nil, NEON),
			B(0, 4.05, -2.32, 1.9, 0.45, 0.2, "33264F"),
		},
		hub = "43EFFF",
	}
end

MODELS.piano = function(): Model
	-- las teclas hacen de sonrisa: no le hacen falta ojos
	local keys: { Piece } = { B(0, 2.55, -3.2, 3.7, 0.4, 1.4, "FFFFFF") }
	for _, x in { -0.95, -0.3, 0.95 } do
		table.insert(keys, B(x, 2.85, -2.95, 0.4, 0.3, 0.9, "0E0A18"))
	end
	return {
		paint = {
			B(0, 2.35, 0.45, 3.9, 2.3, 6.2, "3A2D52"),
			B(-0.2, 4.45, 0.9, 4.1, 0.3, 5, "3A2D52", Vector3.new(0, 0, 28)),
		},
		trim = join(keys, {
			CY(1.75, 0.25, 1.35, 4.35, 0.9, GOLD),
			B(0, 1.6, -2.75, 3, 0.3, 0.15, GOLD),
		}),
		hub = GOLD,
	}
end

MODELS.frog = function(): Model
	return {
		paint = {
			B(0, 2.5, 0, 4, 2.6, 5.6, "55C233"),
			ball(-1.15, 4.1, -1.8, 2, "55C233"),
			ball(1.15, 4.1, -1.8, 2, "55C233"),
		},
		trim = join({ B(0, 2.25, -2.85, 3.1, 0.4, 0.2, "C2245F") }, eyes(1.15, 4.4, -2.55, 1.35)),
		hub = "FF8FBC",
	}
end

-- Legendarios

MODELS.dino = function(): Model
	local plates: { Piece } = {}
	for i, z in { -0.4, 1.1, 2.6 } do
		table.insert(plates, B(0, 4.3, z, 0.55, 1.75 - i * 0.15, 1.75 - i * 0.15, "FF9020", Vector3.new(45, 0, 0)))
	end
	return {
		paint = {
			B(0, 2.7, 0.5, 3.6, 2.4, 5, "3DAA48"),
			B(0, 1.9, 0.5, 3.68, 0.75, 4.4, "C8F06E"),
			B(0, 4.2, -1.7, 2.4, 2.4, 1.8, "3DAA48"),
			B(0, 5.6, -2.4, 3.3, 2.3, 2.9, "3DAA48"),
			W(0, 2.8, 4, 2.2, 1.9, 2.2, "3DAA48", Vector3.new(0, 180, 0)),
			B(-2, 3, -1.5, 0.55, 0.55, 1.5, "3DAA48", Vector3.new(-18, 0, 0)),
			B(2, 3, -1.5, 0.55, 0.55, 1.5, "3DAA48", Vector3.new(-18, 0, 0)),
		},
		trim = join(plates, { B(0, 4.6, -3.8, 2.7, 0.4, 0.25, "FFFFFF") }, eyes(0.85, 6, -3.8, 1.3, true)),
		hub = GOLD,
	}
end

MODELS.unicorn = function(): Model
	return {
		paint = join({
			B(0, 2.7, 0.5, 3.6, 2.4, 5.2, "FFFFFF"),
			B(0, 4.2, -1.6, 2.4, 2.4, 1.8, "FFFFFF"),
			B(0, 5.5, -2.3, 3.1, 2.4, 2.6, "FFFFFF"),
		}, ears(1.1, 7.1, -1.7, 0.9, 1, 0.6, "FFFFFF")),
		trim = join({
			B(0, 4.85, -3.75, 2.3, 1.2, 0.8, "FFB6D9"),
			CY(0.9, 0.95, 0, 7.05, -2.75, GOLD, nil, 0, -18),
			CY(0.9, 0.65, 0, 7.85, -3, "FFF6D0", NEON, 0, -18),
			CY(0.9, 0.38, 0, 8.65, -3.25, GOLD, nil, 0, -18),
			B(0.35, 7, -1.2, 1.3, 1, 1.5, "FF4F9E", Vector3.new(0, 0, -16)),
			B(1.45, 5.9, -0.9, 0.8, 1.6, 1.3, "FFD23B"),
			B(1.4, 4.45, -0.45, 0.8, 1.6, 1.3, "45D6FF"),
			B(0, 3.75, 3.55, 1.3, 2.1, 1, "FF4F9E", Vector3.new(-28, 0, 0)),
			B(0, 2.4, 4.15, 1.3, 1.6, 1, "9A6BFF", Vector3.new(-12, 0, 0)),
		}, eyes(0.85, 5.95, -3.55, 1.2)),
		hub = "FF8FD0",
	}
end

MODELS.toilet = function(): Model
	return {
		paint = {
			B(0, 1.55, 0.4, 3.3, 1.1, 5.6, "DCE6FA"),
			CY(2.3, 4.1, 0, 2.9, -0.9, "FFFFFF"),
			B(0, 4.5, 2.3, 3.9, 4, 1.8, "FFFFFF"),
		},
		trim = join({
			CY(0.55, 4.7, 0, 4.25, -0.9, GOLD),
			CY(0.2, 3.2, 0, 4.55, -0.9, "3FD0FF", NEON),
			B(0, 6.75, 2.3, 4.3, 0.55, 2.2, GOLD),
			B(-1.3, 5.7, 1.3, 1.1, 0.4, 0.3, GOLD),
			CX(1.5, 1.7, 2.6, 4.9, 2.3, "FFF6E8"),
			B(2.6, 3.9, 1.5, 1.4, 1.6, 0.15, "FFF6E8"),
		}, eyes(0.9, 3.05, -2.75, 1.25, true)),
		hub = GOLD,
	}
end

MODELS.icecream = function(): Model
	local sprinkles: { Piece } = {}
	for _, spot in
		{
			{ at = Vector3.new(-1.45, 5.7, -0.7), color = "45D6FF" },
			{ at = Vector3.new(1.5, 5.2, -0.5), color = "FFE14C" },
			{ at = Vector3.new(0.7, 7.5, -1.2), color = "9A6BFF" },
		}
	do
		local at = spot.at
		table.insert(sprinkles, B(at.X, at.Y, at.Z, 0.3, 0.75, 0.3, spot.color, Vector3.new(0, 0, 35), NEON))
	end
	return {
		paint = {
			B(0, 1.6, 0, 3.6, 1.1, 6.6, "8A5CE0"),
			CY(0.9, 1.9, 0, 2.55, 0, "E5A04C"),
			CY(0.9, 2.9, 0, 3.4, 0, "E5A04C"),
			ball(0, 4.9, 0, 4, "FF6FA8"),
			ball(0, 6.75, 0.1, 3, "FFF1C4"),
		},
		trim = join({
			CY(0.45, 4.1, 0, 3.95, 0, "B9722C"),
			ball(0, 8.45, 0, 1.2, "E31B3C"),
			B(1.35, 7.7, 0.6, 0.4, 2.6, 1, "E5A04C", Vector3.new(0, 0, -32)),
		}, sprinkles, eyes(0.8, 5.05, -1.9, 1.25, true)),
		hub = "FFE14C",
	}
end

MODELS.rocket = function(): Model
	return {
		paint = {
			CZ(5.2, 3.3, 0, 2.9, 0, "F4F7FF"),
			CZ(0.8, 3.45, 0, 2.9, -1.7, "F4404F"),
			CZ(0.9, 2.6, 0, 2.9, -2.95, "F4404F"),
			CZ(0.7, 1.7, 0, 2.9, -3.7, "F4404F"),
			W(0, 5.3, 1.7, 0.45, 2.2, 2.2, "F4404F"),
			B(-2.1, 2.9, 2.1, 1.7, 0.45, 1.9, "F4404F", Vector3.new(0, -32, 0)),
			B(2.1, 2.9, 2.1, 1.7, 0.45, 1.9, "F4404F", Vector3.new(0, 32, 0)),
		},
		trim = join({
			ball(0, 4.1, 0, 1.9, "54E6FF", NEON),
			CZ(0.8, 2.4, 0, 2.9, 2.9, "55628A"),
			CZ(1.2, 1.8, 0, 2.9, 3.8, "FF8A14", NEON),
			CZ(0.9, 1, 0, 2.9, 4.75, "FFE14C", NEON),
		}, eyes(0.72, 4.45, -1.9, 1.15, true)),
		hub = GOLD,
	}
end

MODELS.penguin = function(): Model
	return {
		paint = {
			CY(4, 3.9, 0, 3.8, 0.4, "282A55"),
			ball(0, 5.8, 0.4, 3.9, "282A55"),
			B(-2.2, 3.9, 0.4, 0.5, 3, 1.7, "282A55", Vector3.new(0, 0, -20)),
			B(2.2, 3.9, 0.4, 0.5, 3, 1.7, "282A55", Vector3.new(0, 0, 20)),
		},
		trim = join({
			B(0, 1.45, 0, 3.8, 1, 6.6, "A8E4FF", nil, Enum.Material.Ice),
			CY(3.3, 3, 0, 3.6, -0.5, "FFFFFF"),
			ball(0, 5.85, -0.5, 2.8, "FFFFFF"),
			B(0, 5.4, -2.05, 1.3, 0.55, 1.1, "FF9414"),
			B(-1.05, 2.1, -2.2, 1.4, 0.45, 1.5, "FF9414"),
			B(1.05, 2.1, -2.2, 1.4, 0.45, 1.5, "FF9414"),
			CY(0.65, 4.15, 0, 4.7, 0.4, "F4404F"),
			B(1.35, 3.8, -1.85, 0.85, 1.8, 0.3, "F4404F"),
			CY(0.9, 2.7, 0, 7.7, 0.4, "F4404F"),
			ball(0, 8.45, 0.4, 1.2, "FFFFFF"),
		}, eyes(0.66, 6.35, -1.65, 0.95)),
		hub = "54E6FF",
	}
end

-- Míticos

MODELS.dragon = function(): Model
	local wings: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(wings, W(side * 3.4, 5.5, 1, 0.35, 3.6, 3.8, "FF8420", Vector3.new(0, side * 90, 0)))
		table.insert(wings, B(side * 3.35, 5.6, 0.95, 5.2, 0.45, 0.6, "FFD23B", Vector3.new(0, 0, side * 43)))
	end
	local slits: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(slits, named(ball(side * 0.85, 6.1, -3.65, 1.2, "FFF23C", NEON), "Eye"))
		table.insert(slits, named(B(side * 0.82, 6.1, -4.22, 0.22, 0.8, 0.2, BLACK), "Pupil"))
	end
	return {
		paint = {
			B(0, 2.75, 0.5, 3.4, 2.4, 5, "CE2438"),
			B(0, 4.2, -1.6, 2.2, 2.4, 1.8, "CE2438"),
			B(0, 5.6, -2.4, 3.1, 2.2, 2.6, "CE2438"),
			B(0, 5.15, -4, 2.3, 1.2, 1, "CE2438"),
			B(0, 2.9, 3.9, 1.6, 1.3, 2.4, "CE2438", Vector3.new(-14, 0, 0)),
		},
		trim = join(wings, slits, {
			B(0, 1.85, 0.5, 3.48, 0.7, 4.6, "FFD23B"),
			B(-1.05, 7.15, -1.6, 0.5, 2, 0.5, "FFEBB0", Vector3.new(34, 0, 0)),
			B(1.05, 7.15, -1.6, 0.5, 2, 0.5, "FFEBB0", Vector3.new(34, 0, 0)),
			B(0, 3.3, 5.2, 0.45, 1.6, 1.6, "FFD23B", Vector3.new(45, 0, 0)),
			ball(0, 4.85, -5, 1, "FFA01F", NEON),
		}),
		hub = "FFA01F",
	}
end

MODELS.kraken = function(): Model
	local arms: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(arms, CZ(2.9, 1.2, side * 1.5, 2.1, -2.7, "8E3BD6", nil, -6))
		table.insert(arms, CY(2.1, 0.9, side * 1.7, 2.95, -4.1, "A957EC", nil, -side * 16, -14))
		table.insert(arms, CY(3.6, 1.15, side * 3.2, 3, 0.3, "8E3BD6", nil, side * 62))
		table.insert(arms, CZ(2.8, 1.1, side * 1.5, 2.4, 3, "A957EC", nil, -20))
	end
	return {
		paint = join({ ball(0, 4.9, 0.3, 5.3, "8E3BD6") }, arms),
		trim = join({
			ball(-1.3, 6.8, -1, 1.1, "3DF5E0", NEON),
			ball(1.9, 5.8, -0.9, 0.8, "3DF5E0", NEON),
			CY(1, 2.2, 0, 7.8, 0.3, GOLD),
		}, eyes(1.05, 5, -2.05, 1.8, true)),
		hub = "3DF5E0",
	}
end

MODELS.ufo = function(): Model
	local lights: { Piece } = {}
	for i, angle in { -150, -90, -30, 40, 140 } do
		local a = math.rad(angle)
		local color = if i % 2 == 0 then "FF4FD0" else "FFF23C"
		table.insert(lights, ball(math.cos(a) * 3.55, 3.45, math.sin(a) * 3.55, 0.85, color, NEON))
	end
	local alien: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(alien, named(ball(side * 0.5, 5.25, -1.05, 0.85, BLACK), "Eye"))
		table.insert(alien, ball(side * 0.5 - 0.12, 5.4, -1.45, 0.25, "FFFFFF", NEON))
	end
	local dome = ball(0, 4.55, 0, 4.1, "BDF1FF", Enum.Material.Glass)
	dome.t = 0.62
	return {
		paint = {
			CY(1, 7.4, 0, 2.95, 0, "AEB9DE"),
			CY(0.9, 5, 0, 2.05, 0, "7480AE"),
			CY(0.55, 4.8, 0, 3.65, 0, "E4EBFF"),
		},
		trim = join({
			CY(0.35, 7.75, 0, 2.95, 0, "3DF5E0", NEON),
			ball(0, 4.9, 0, 2.2, "76DE3E"),
			CY(1.5, 0.2, 0, 6.9, 0, "AEB9DE"),
			ball(0, 7.8, 0, 0.75, "FF4FD0", NEON),
			dome,
		}, lights, alien),
		hub = "3DF5E0",
	}
end

MODELS.volcano = function(): Model
	return {
		paint = {
			B(0, 1.45, 0, 3.6, 0.9, 6.6, "3A2522"),
			CY(1.4, 5.5, 0, 2.3, 0, "8A4B39"),
			CY(1.35, 4.4, 0, 3.6, 0, "8A4B39"),
			CY(1.3, 3.3, 0, 4.9, 0, "7A3E30"),
		},
		trim = join({
			CY(0.45, 2.8, 0, 5.7, 0, "FF7A14", NEON),
			B(-0.95, 4.65, -1.6, 0.65, 2.1, 0.35, "FF7A14", Vector3.new(14, 25, 0), NEON),
			B(1, 5, -1.45, 0.55, 1.4, 0.35, "FF7A14", Vector3.new(14, -30, 0), NEON),
			B(2.05, 4.4, 0.3, 0.35, 2, 0.65, "FF7A14", Vector3.new(0, 0, 16), NEON),
			ball(0, 6.5, 0, 1.5, "FFB52E", NEON),
			ball(0.95, 7.6, 0.2, 0.9, "FF7A14", NEON),
			ball(-0.85, 8.2, -0.2, 0.7, "FFE14C", NEON),
			ball(0.2, 9, 0.6, 1.6, "8B8398"),
			B(-0.9, 4.3, -2.35, 1.3, 0.3, 0.3, BLACK, Vector3.new(0, 0, -20)),
			B(0.9, 4.3, -2.35, 1.3, 0.3, 0.3, BLACK, Vector3.new(0, 0, 20)),
		}, eyes(0.85, 3.4, -2.35, 1.2)),
		hub = "FF7A14",
	}
end

MODELS.king = function(): Model
	local points: { Piece } = {}
	for i, angle in { -90, -18, 54, 126, 198 } do
		local a = math.rad(angle)
		local x, z = math.cos(a) * 1.85, math.sin(a) * 1.85
		table.insert(points, B(x, 5.55, z, 1.6, 1.6, 0.55, "FFDD55", Vector3.new(0, -angle - 90, 45)))
		if i == 1 or i == 2 then
			local jewel = if i == 1 then "FF2E5F" else "3FD0FF"
			table.insert(points, ball(x, 6.95, z, 0.95, jewel, NEON))
		end
	end
	return {
		paint = {
			CY(2.7, 4.4, 0, 3.55, 0, GOLD),
			B(0, 1.65, 0, 3.7, 1.1, 6.6, "8C1F55"),
		},
		trim = join(points, {
			ball(0, 4.6, 0, 3.5, "D92B58"),
			B(-0.72, 2.75, -2.25, 1.5, 0.5, 0.35, "FFFFFF", Vector3.new(0, 0, 16)),
			B(0.72, 2.75, -2.25, 1.5, 0.5, 0.35, "FFFFFF", Vector3.new(0, 0, -16)),
		}, eyes(0.82, 3.75, -2.1, 1.3, true)),
		hub = "FF2E5F",
	}
end

MODELS.phoenix = function(): Model
	local wings: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(wings, B(side * 3.1, 4.1, 0.5, 3.8, 0.45, 2, "FF4A14", Vector3.new(0, 0, side * 28)))
		table.insert(wings, B(side * 3.55, 5.3, 1.2, 3.5, 0.4, 1.5, "FF9A14", Vector3.new(0, 0, side * 42), NEON))
		table.insert(wings, B(side * 3.7, 6.55, 1.85, 2.9, 0.35, 1.1, "FFE14C", Vector3.new(0, 0, side * 55), NEON))
	end
	return {
		paint = {
			B(0, 2.75, 0.4, 3.3, 2.4, 4.8, "FF4A14"),
			ball(0, 4.95, -1.8, 3.1, "FF4A14"),
		},
		trim = join(wings, {
			B(0, 2.6, -2.05, 2.8, 2, 0.7, "FFC93B"),
			W(0, 4.6, -3.55, 1.1, 0.8, 1.2, "FFE14C"),
			B(0, 7.1, -1.3, 0.45, 2, 0.7, "FFE14C", Vector3.new(32, 0, 0), NEON),
			B(0, 4.35, 3.9, 0.9, 0.4, 3.8, "FF9A14", Vector3.new(-36, 0, 0), NEON),
			B(-1.15, 3.45, 3.8, 0.65, 0.35, 3.2, "FFE14C", Vector3.new(-22, -22, 0), NEON),
			B(1.15, 3.45, 3.8, 0.65, 0.35, 3.2, "FFE14C", Vector3.new(-22, 22, 0), NEON),
		}, eyes(0.72, 5.35, -3.05, 1.05)),
		hub = "FFE14C",
	}
end

-- Secretos

MODELS.moon = function(): Model
	-- media luna de frente: bolas que engordan por el medio y brillan como una sola
	local crescent: { Piece } = {}
	local balls = {
		{ 60, 0.8 },
		{ 82, 1.25 },
		{ 106, 1.75 },
		{ 134, 2.25 },
		{ 166, 2.65 },
		{ 200, 2.85 },
		{ 234, 2.6 },
		{ 268, 2.15 },
		{ 300, 1.55 },
		{ 326, 0.95 },
	}
	for _, spec in balls do
		local a = math.rad(spec[1])
		local x, y = math.cos(a) * 2.75, 5.1 + math.sin(a) * 2.75
		table.insert(crescent, ball(x, y, 0, spec[2], "FFE58A", NEON))
	end
	return {
		paint = join(crescent, { B(0, 1.5, 0, 3.6, 1, 6.6, "3B3A8C") }),
		trim = join({
			B(1.1, 5.4, 0, 1.3, 1.3, 0.4, "FFFFFF", nil, NEON),
			B(1.1, 5.4, 0, 1.3, 1.3, 0.36, "FFFFFF", Vector3.new(0, 0, 45), NEON),
			ball(1.3, 2.25, -2.1, 1.7, "C9C4FF"),
		}, shift(eyes(0.55, 4.55, -1.3, 1), -2.45)),
		hub = "C9C4FF",
	}
end

MODELS.glitch = function(): Model
	local cubes: { Piece } = {}
	local spots = {
		{ at = Vector3.new(-3, 5.6, -1.2), d = 1, color = "FF2FD0" },
		{ at = Vector3.new(3.1, 4.4, 0.6), d = 0.85, color = "00F0FF" },
		{ at = Vector3.new(2.3, 7, -0.4), d = 0.7, color = "F8FF3C" },
		{ at = Vector3.new(-2.2, 7.4, 1.4), d = 0.55, color = "00F0FF" },
		{ at = Vector3.new(-3.1, 3.2, 2.6), d = 0.6, color = "F8FF3C" },
		{ at = Vector3.new(2.8, 2.6, 3.4), d = 0.75, color = "FF2FD0" },
	}
	for i, spot in spots do
		local at, d = spot.at, spot.d
		table.insert(cubes, B(at.X, at.Y, at.Z, d, d, d, spot.color, Vector3.new(i * 17, i * 29, 0), NEON))
	end
	local face: { Piece } = {
		B(0, 5.1, -2.1, 2.9, 1.5, 0.2, "08050F"),
		named(B(-0.7, 5.35, -2.28, 0.6, 0.6, 0.15, "4BFF7A", nil, NEON), "Eye"),
		named(B(0.7, 5.35, -2.28, 0.6, 0.6, 0.15, "4BFF7A", nil, NEON), "Eye"),
		B(-0.6, 4.75, -2.28, 0.4, 0.3, 0.15, "4BFF7A", nil, NEON),
		B(0, 4.55, -2.28, 0.8, 0.3, 0.15, "4BFF7A", nil, NEON),
		B(0.6, 4.75, -2.28, 0.4, 0.3, 0.15, "4BFF7A", nil, NEON),
	}
	return {
		paint = {
			B(0, 2.05, 0.1, 3.5, 1.7, 6.6, "2A1A52"),
			B(0.1, 5.05, 0, 3.4, 1.9, 4, "2A1A52"),
		},
		trim = join(face, cubes, {
			B(0.65, 3.1, -0.6, 3.8, 0.75, 4.2, "FF2FD0", nil, NEON),
			B(-0.65, 3.8, 0.55, 3.6, 0.75, 4.6, "00F0FF", nil, NEON),
		}),
		hub = "00F0FF",
	}
end

MODELS.goldthrone = function(): Model
	return {
		paint = {
			B(0, 2.65, 0.2, 4, 1.4, 3.8, GOLD),
			B(0, 1.55, 0, 3.8, 1, 6.6, GOLD),
			B(0, 5.5, 2.05, 4.3, 4.8, 0.8, GOLD),
			B(-2.05, 3.95, 0.2, 0.8, 1.3, 3.8, "FFDD6B"),
			B(2.05, 3.95, 0.2, 0.8, 1.3, 3.8, "FFDD6B"),
		},
		trim = join({
			B(0, 3.55, -0.1, 3.2, 0.55, 3.2, "D92B58"),
			B(0, 5.3, 1.55, 2.9, 3.6, 0.25, "D92B58"),
			ball(-2.05, 8.15, 2.05, 1.3, "FFF0A8", NEON),
			ball(2.05, 8.15, 2.05, 1.3, "FFF0A8", NEON),
			CY(0.9, 2.3, 0, 8.3, 2.05, "FFDD6B"),
			B(0, 9.05, 2.05, 1.1, 1.1, 0.5, "FFDD6B", Vector3.new(0, 0, 45)),
			ball(0, 6.6, 1.35, 1, "3FD0FF", NEON),
		}, eyes(0.95, 2.75, -1.7, 1.2, true)),
		hub = "D92B58",
	}
end

MODELS.nyx = function(): Model
	local face: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(face, named(ball(side * 0.88, 4.2, -3.9, 1.35, "C6FF3C", NEON), "Eye"))
		table.insert(face, named(B(side * 0.84, 4.2, -4.54, 0.24, 0.95, 0.2, "0B0712"), "Pupil"))
		table.insert(face, B(side * 2.05, 3.05, -4.05, 1.7, 0.12, 0.12, "F1E9FF", Vector3.new(0, 0, side * 8)))
	end
	return {
		paint = join({
			B(0, 2.25, 0.5, 3.9, 2.1, 8.2, "241B38"),
			B(0, 3.8, -2.85, 3.7, 2.8, 2.5, "241B38"),
			B(0, 3.8, 1.7, 3.4, 1.2, 4.6, "241B38"),
			CY(3.2, 0.85, 0, 4.7, 4.6, "241B38", nil, 0, 14),
			CZ(1.5, 0.85, 0, 6.25, 4.45, "241B38", nil, 22),
		}, ears(1.2, 5.85, -2.9, 1.3, 1.4, 0.8, "241B38")),
		trim = join(face, ears(1.2, 5.65, -3.35, 0.75, 0.85, 0.15, "FF6FB8"), {
			B(0, 3.85, 1.7, 3.5, 0.6, 4, "B64CFF", nil, NEON),
			B(0, 1.1, 0.5, 3.1, 0.25, 7.2, "B64CFF", nil, NEON),
			ball(0, 2.1, -4.1, 1.05, GOLD),
		}),
		hub = "B64CFF",
		axle = 3,
	}
end

MODELS.galaxy = function(): Model
	local stars: { Piece } = {}
	for _, spot in { { -1.9, 5.6, -1.2 }, { 1.95, 3.6, -1.35 }, { 0.3, 6.1, -1.55 }, { 1.7, 5.7, 1.2 } } do
		table.insert(stars, B(spot[1], spot[2], spot[3], 0.45, 0.45, 0.45, "FFF7B0", Vector3.new(35, 40, 45), NEON))
	end
	return {
		paint = {
			ball(0, 4.1, 0, 4.9, "3B2A9E"),
			B(0, 1.45, 0, 3.2, 0.9, 6, "221659"),
		},
		trim = join(stars, {
			CY(0.34, 7.2, 0, 3.9, 0, "FF6FD8", NEON, 0, -20),
			CY(0.18, 8.5, 0, 3.9, 0, "4FD9FF", NEON, 0, -20),
			ball(-3.5, 6.3, 0.6, 1.3, "FF9F3C"),
			ball(3.3, 7.1, -0.2, 0.9, "6BF0A0"),
			B(0, 7.7, 0, 1.2, 1.2, 0.35, "FFF23C", nil, NEON),
			B(0, 7.7, 0, 1.2, 1.2, 0.31, "FFF23C", Vector3.new(0, 0, 45), NEON),
		}, eyes(0.92, 4.7, -2.2, 1.45, true)),
		hub = "FF6FD8",
	}
end

MODELS.blackhole = function(): Model
	local motes: { Piece } = {}
	local spots = {
		{ at = Vector3.new(-3.6, 6, 1), color = "FFE9A0" },
		{ at = Vector3.new(3.4, 6.6, 0.2), color = "4FD9FF" },
		{ at = Vector3.new(2.4, 7.8, 1), color = "FF6FD8" },
		{ at = Vector3.new(-2.5, 7.4, -0.5), color = "B45CFF" },
		{ at = Vector3.new(4.2, 4.9, 1.8), color = "FFE9A0" },
	}
	for i, spot in spots do
		local at, d = spot.at, 0.35 + (i % 3) * 0.15
		table.insert(motes, B(at.X, at.Y, at.Z, d, d, d, spot.color, Vector3.new(i * 23, i * 31, 45), NEON))
	end
	return {
		paint = {
			B(0, 1.45, 0, 3.2, 0.9, 6, "4A2A7A"),
		},
		trim = join(motes, {
			ball(0, 4.3, 0, 4.7, "080410"),
			CY(0.5, 6.4, 0, 4, 0, "FFF0B8", NEON, 0, -19),
			CY(0.34, 8.2, 0, 4, 0, "FF7A14", NEON, 0, -19),
			CY(0.18, 9.6, 0, 4, 0, "B45CFF", NEON, 0, -19),
			CY(1.3, 0.8, 0, 7.1, 0.2, "4FD9FF", NEON),
			CY(1.2, 0.35, 0, 8.3, 0.2, "BDF1FF", NEON),
		}, eyes(0.9, 4.95, -2.1, 1.35, true)),
		hub = "FF7A14",
	}
end

-- ---------------------------------------------------------------- montaje
local function wheels(model: Model, rarity: number): { Piece }
	local list: { Piece } = {}
	local axle = model.axle or 2.5
	local hub = model.hub or "FFFFFF"
	-- del Mítico en adelante los tapacubos brillan
	local shine = if rarity >= 5 then NEON else nil
	for _, z in { -axle, axle } do
		local half = if z > 0 then model.rear or 2.15 else 2.15
		for _, side in { -1, 1 } do
			table.insert(list, named(CX(1, 2, side * half, 1, z, TIRE), "Wheel"))
		end
		-- un solo eje de lado a lado hace de tapacubos en las dos ruedas
		table.insert(list, named(CX(half * 2 + 1.08, 0.8, 0, 1, z, hub, shine), "Hub"))
	end
	return list
end

local function luma(color: Color3): number
	return color.R * 0.3 + color.G * 0.6 + color.B * 0.1
end

local function volume(piece: Piece): number
	return piece.z.X * piece.z.Y * piece.z.Z
end

local MATERIALS: { [string]: Enum.Material } = {
	gold = Enum.Material.Foil,
	candy = Enum.Material.Glass,
	bubble = Enum.Material.Ice,
	disco = Enum.Material.DiamondPlate,
}

--- Repinta la carrocería conservando sus claros y oscuros.
local function repaint(paint: { Piece }, mutation: Cars.Mutation): { Piece }
	local color = mutation.color :: Color3
	local main = paint[1]
	for _, piece in paint do
		if volume(piece) > volume(main) then
			main = piece
		end
	end
	local list: { Piece } = {}
	for i, piece in paint do
		local copy = table.clone(piece)
		local contrast = luma(piece.c) - luma(paint[1].c)
		if contrast > 0.18 then
			copy.c = color:Lerp(WHITE, 0.55)
		elseif contrast < -0.18 then
			copy.c = color:Lerp(SHADE, 0.42)
		else
			copy.c = color
		end
		copy.m = MATERIALS[mutation.id]
		-- el fosforito deja sin brillo la pieza mayor para que no se borre la forma
		if mutation.id == "glow" and piece ~= main then
			copy.m = NEON
		end
		list[i] = copy
	end
	return list
end

local cache: { [string]: { Piece } } = {}

--- Piezas de un modelo con su acabado (índice de Cars.MUTATIONS).
function CarArt.pieces(id: string, mutation: number): { Piece }
	local key = `{id}|{mutation}`
	local found = cache[key]
	if not found then
		local model = (MODELS[id] or MODELS.woody)()
		local finish = Cars.MUTATIONS[mutation] or Cars.MUTATIONS[1]
		local paint = model.paint
		if finish.color then
			paint = repaint(paint, finish)
		end
		local rarity = ((Cars.indexOf[id] or 1) - 1) // 6 + 1
		found = join(paint, model.trim, wheels(model, rarity))
		cache[key] = found
	end
	return table.clone(found :: { Piece })
end

return CarArt
