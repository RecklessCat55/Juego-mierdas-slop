--!strict
--[[
	Juguetes y muebles de la habitación, descritos como listas de piezas. Cada uno
	pisa en y = 0 y mira a −Z; World decide dónde van.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Make = require(ReplicatedStorage.Shared.Kit.Make)

type Piece = Make.Piece

local NEON = Enum.Material.Neon
local WOOD = Enum.Material.Wood
local FABRIC = Enum.Material.Fabric

local Props = {}

-- ---------------------------------------------------------------- piezas sueltas
function Props.box(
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
local B = Props.box

function Props.ball(x: number, y: number, z: number, d: number, color: string, material: Enum.Material?): Piece
	local piece = B(x, y, z, d, d, d, color, nil, material)
	piece.s = "ball"
	return piece
end
local ball = Props.ball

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

local function CX(length: number, d: number, x: number, y: number, z: number, color: string, m: Enum.Material?): Piece
	return cylinder(length, d, x, y, z, color, nil, m)
end
local function CY(length: number, d: number, x: number, y: number, z: number, color: string, m: Enum.Material?): Piece
	return cylinder(length, d, x, y, z, color, Vector3.new(0, 0, 90), m)
end
local function CZ(length: number, d: number, x: number, y: number, z: number, color: string, m: Enum.Material?): Piece
	return cylinder(length, d, x, y, z, color, Vector3.new(0, 90, 0), m)
end
Props.CX, Props.CY, Props.CZ = CX, CY, CZ

-- ---------------------------------------------------------------- juguetes
function Props.ballStriped(): { Piece }
	return {
		ball(0, 8, 0, 16, "FF4F5E"),
		cylinder(3.4, 16.15, 0, 8, 0, "FFF4E0", Vector3.new(0, 0, 70)),
		cylinder(3.4, 15.4, 0, 8, 0, "3FA7FF", Vector3.new(0, 100, 0)),
		ball(0, 16, 0, 2.4, "FFD23B"),
	}
end

function Props.teddy(): { Piece }
	local fur, light, dark = "B9793F", "F0CE96", "2B1B14"
	local list: { Piece } = {
		ball(0, 7, 0, 12, fur),
		ball(0, 6.5, -3, 8, light),
		ball(0, 16, -0.5, 10, fur),
		ball(0, 14.8, -4.8, 4.6, light),
		ball(0, 15.9, -7, 1.5, dark),
		W(-1.6, 11.3, -5.2, 1.2, 2.4, 3, "FF4F5E", Vector3.new(0, -90, 0)),
		W(1.6, 11.3, -5.2, 1.2, 2.4, 3, "FF4F5E", Vector3.new(0, 90, 0)),
		ball(0, 11.3, -5.4, 1.6, "FF4F5E"),
	}
	for side = -1, 1, 2 do
		table.insert(list, ball(side * 3.8, 20, 0, 4.2, fur))
		table.insert(list, ball(side * 3.7, 20, -1.3, 2.2, light))
		table.insert(list, ball(side * 2, 17.4, -4.6, 1.2, dark))
		table.insert(list, cylinder(7, 4, side * 6.2, 8.2, -1.8, fur, Vector3.new(30, 0, side * 55)))
		table.insert(list, CZ(8, 5, side * 4, 2.6, -4.5, fur))
		table.insert(list, CZ(0.4, 4, side * 4, 2.6, -8.6, light))
	end
	return list
end

--- Locomotora de cuerda con tres vagones; el tren mira a −Z.
function Props.train(): { Piece }
	local list: { Piece } = {
		-- locomotora
		B(0, 4, -20, 9, 2, 15, "2F3452"),
		CZ(9, 7.4, 0, 8.4, -22, "E8453C"),
		CZ(1, 7.8, 0, 8.4, -26.8, "FFD23B"),
		B(0, 10, -14.8, 9, 10, 5.4, "E8453C"),
		B(0, 15.6, -14.8, 10.4, 1.4, 7, "FFD23B"),
		CY(4, 2.6, 0, 13.6, -24, "2F3452"),
		CY(1.4, 3.8, 0, 16, -24, "FFD23B"),
		ball(0, 8.4, -27.6, 2.4, "FFF6C0", NEON),
		W(0, 3.2, -29, 9, 2.6, 3, "FFD23B"),
		ball(0.5, 19.5, -23, 3.6, "F4F4FF"),
	}
	for _, z in { -25, -15.5 } do
		table.insert(list, CX(10.6, 5, 0, 2.9, z, "3FA7FF"))
		table.insert(list, CX(10.9, 1.8, 0, 2.9, z, "FFD23B"))
	end
	for i, color in { "3FBF6A", "3FA7FF", "B06CF0" } do
		local z = -9 + (i - 1) * 13
		table.insert(list, B(0, 4.6, z, 8.4, 2, 11, color))
		for _, dz in { -3.4, 3.4 } do
			table.insert(list, CX(10, 3.8, 0, 2.5, z + dz, "2F3452"))
		end
	end
	-- la carga de cada vagón es distinta: troncos, bola y bloques
	table.insert(list, CZ(10, 3.6, -1.9, 7.4, -9, "C28A52"))
	table.insert(list, CZ(10, 3.6, 1.9, 7.4, -9, "D7A066"))
	table.insert(list, ball(0, 9, 4, 7, "FFD23B"))
	table.insert(list, B(-1, 8.4, 16, 5.4, 5.4, 5.4, "FF4F5E", Vector3.new(0, 20, 0)))
	table.insert(list, B(1.6, 7.4, 19.4, 3.2, 3.2, 3.2, "3FBF6A", Vector3.new(0, -25, 0)))
	for _, x in { -3.6, 3.6 } do
		table.insert(list, B(x, 0.5, -3, 1, 0.7, 62, "9AA2B8"))
	end
	return list
end

function Props.robot(): { Piece }
	local steel, dark, red = "AFC3E6", "3C466B", "FF5A5F"
	local list: { Piece } = {
		B(0, 11.5, 0, 11, 11, 8, steel),
		B(0, 12.5, -4.1, 7, 5, 0.4, "FFF4E0"),
		CZ(0.6, 2, -1.8, 12.5, -4.4, red),
		CZ(0.6, 2, 1.8, 12.5, -4.4, "3FBF6A"),
		CY(1.5, 3, 0, 17.6, 0, dark),
		B(0, 21.4, 0, 9, 6.4, 7, steel),
		B(0, 19.8, -3.6, 5, 1, 0.3, dark),
		CY(2.4, 0.7, 0, 25.6, 0, dark),
		ball(0, 27.2, 0, 1.8, "FF4F5E", NEON),
		-- llave de la cuerda
		CZ(3, 1.4, 0, 12, 5.4, "E0A82E"),
		B(0, 12, 7.2, 7, 2.6, 0.8, "FFC93B"),
	}
	for side = -1, 1, 2 do
		table.insert(list, CY(5, 3.4, side * 3, 3.6, 0, dark))
		table.insert(list, B(side * 3, 1, -0.8, 4.4, 2, 6, red))
		table.insert(list, B(side * 7, 12.2, 0, 2.6, 8, 3, red))
		table.insert(list, ball(side * 7, 7, 0, 3.4, dark))
		table.insert(list, CZ(0.4, 2.4, side * 2.2, 22.2, -3.6, "4BF0FF", NEON))
		table.insert(list, CX(1.2, 3, side * 5, 21.4, 0, red))
	end
	return list
end

function Props.rocket(): { Piece }
	local list: { Piece } = {
		CY(1.4, 15, 0, 0.7, 0, "7A84A8"),
		CY(2.4, 5, 0, 2.6, 0, "FF9F1F", NEON),
		CY(14, 8.4, 0, 10.6, 0, "F4F7FF"),
		CY(1.4, 8.8, 0, 6, 0, "F4404F"),
		CY(2, 7, 0, 18.4, 0, "F4404F"),
		CY(2, 5, 0, 20.4, 0, "F4404F"),
		CY(1.8, 3, 0, 22.2, 0, "F4404F"),
		ball(0, 23.5, 0, 2, "FFD23B"),
		CZ(0.8, 5, 0, 13.4, -4, "FFC93B"),
		CZ(1, 3.6, 0, 13.4, -4.1, "54E6FF", NEON),
	}
	for _, turn in { 45, 135, 225, 315 } do
		local a = math.rad(turn)
		table.insert(list, W(math.sin(a) * 5, 5.6, math.cos(a) * 5, 1, 7, 4, "F4404F", Vector3.new(0, turn + 180, 0)))
	end
	return list
end

--- Lapicero con cuatro lápices de colores.
function Props.pencilCup(): { Piece }
	local list: { Piece } = {
		CY(11, 12, 0, 5.5, 0, "8A6BFF"),
		CY(1.2, 12.4, 0, 9.4, 0, "FFD23B"),
		CY(0.3, 10.4, 0, 11.1, 0, "4A3590"),
	}
	local spots = {
		{ x = -2.6, z = -1.4, color = "FF4F5E", lean = 7 },
		{ x = 2.4, z = -2, color = "3FA7FF", lean = -6 },
		{ x = 0.4, z = 2.6, color = "3FBF6A", lean = 3 },
		{ x = 0.2, z = -0.8, color = "FF9F2E", lean = -2 },
	}
	for i, spot in spots do
		local x, z, color, lean = spot.x, spot.z, spot.color, spot.lean
		local top = 19 + (i % 3) * 1.8
		-- el lápiz vence hacia fuera: la punta se corre con la inclinación
		local turn = Vector3.new(0, 0, 90 + lean)
		local function along(y: number): number
			return x - math.sin(math.rad(lean)) * (y - 14)
		end
		table.insert(list, cylinder(top - 8, 2.4, along((top + 8) / 2), (top + 8) / 2, z, color, turn))
		table.insert(list, cylinder(1.6, 2, along(top + 0.8), top + 0.8, z, "EFCB8E", turn))
		table.insert(list, cylinder(1.3, 0.9, along(top + 2), top + 2, z, color, turn))
	end
	return list
end

--- Un lápiz tumbado, a lo largo de Z, con la punta hacia −Z.
function Props.pencil(color: string): { Piece }
	return {
		CZ(26, 3.4, 0, 1.7, 0, color),
		CZ(2.4, 2.8, 0, 1.7, -14.2, "EFCB8E"),
		CZ(1.6, 1.8, 0, 1.7, -16.2, "EFCB8E"),
		CZ(1.4, 0.9, 0, 1.7, -17.7, color),
		CZ(2, 3.7, 0, 1.7, 14, "C9D2E8"),
		CZ(3, 3.4, 0, 1.7, 16.4, "FF9EC4"),
	}
end

function Props.drum(): { Piece }
	local list: { Piece } = {
		CY(9, 15, 0, 5, 0, "E8453C"),
		CY(1.4, 15.8, 0, 1, 0, "FFD23B"),
		CY(1.4, 15.8, 0, 9.4, 0, "FFD23B"),
		CY(0.5, 14, 0, 10.2, 0, "FFF4E0"),
	}
	for i, turn in { 30, -40 } do
		table.insert(list, cylinder(14, 0.9, (i - 1.5) * 3, 11.3 + i * 0.3, 0, "D9A05B", Vector3.new(0, turn, 4), WOOD))
		local a = math.rad(turn)
		local x, z = (i - 1.5) * 3 + math.cos(a) * 7, -math.sin(a) * 7
		table.insert(list, ball(x, 11.8 + i * 0.3, z, 2.2, "FFF4E0"))
	end
	for k = 0, 5 do
		local a = math.rad(k * 60)
		local turn = Vector3.new(0, math.deg(a), if k % 2 == 0 then 28 else -28)
		table.insert(list, B(math.sin(a) * 7.55, 5.2, math.cos(a) * 7.55, 0.7, 8.4, 0.5, "FFF4E0", turn))
	end
	return list
end

--- Aros apilados en un palo.
function Props.stacker(): { Piece }
	local list: { Piece } = { CY(2, 16, 0, 1, 0, "FFC93B"), CY(22, 2.4, 0, 12, 0, "FFF4E0") }
	for i, color in { "FF4F5E", "FF9F2E", "FFE14C", "3FBF6A", "3FA7FF" } do
		table.insert(list, CY(3.4, 15 - i * 1.7, 0, i * 3.6 + 0.2, 0, color))
	end
	table.insert(list, ball(0, 23, 0, 4.4, "B06CF0"))
	return list
end

function Props.spinningTop(): { Piece }
	return {
		CY(3, 2, 0, 1.5, 0, "FFD23B"),
		CY(2.4, 7, 0, 4, 0, "3FA7FF"),
		CY(3.2, 14, 0, 6.6, 0, "FF4F5E"),
		CY(1.6, 14.4, 0, 6.6, 0, "FFF4E0"),
		CY(2.4, 9, 0, 9.2, 0, "3FBF6A"),
		CY(4, 2, 0, 12.2, 0, "FFD23B"),
		ball(0, 14.4, 0, 3, "FF4F5E"),
	}
end

--- Castillo de construcción con cuatro torres y banderas.
function Props.castle(): { Piece }
	local list: { Piece } = {
		B(0, 6, 0, 22, 12, 14, "F2C98A"),
		B(0, 4, -7.2, 6, 8, 0.6, "7A4A2E"),
		CZ(0.62, 6, 0, 8, -7.2, "7A4A2E"),
		B(0, 14.5, 0, 9, 5, 9, "E8B06A"),
		W(0, 19, -2.4, 10, 4, 4.8, "3FA7FF"),
		W(0, 19, 2.4, 10, 4, 4.8, "3FA7FF", Vector3.new(0, 180, 0)),
	}
	for _, x in { -11, 11 } do
		for _, z in { -7, 7 } do
			table.insert(list, CY(18, 6, x, 9, z, "FFDDA8"))
			table.insert(list, CY(2.6, 7.6, x, 19, z, "FF5A6E"))
			table.insert(list, CY(2.4, 4.8, x, 21.4, z, "FF5A6E"))
			table.insert(list, CY(2, 2.2, x, 23.4, z, "FF5A6E"))
		end
		table.insert(list, B(x, 25.8, -7, 0.4, 3, 0.4, "FFF4E0"))
		table.insert(list, B(x + 1.6, 26.4, -7, 3, 1.8, 0.3, "FFD23B"))
	end
	return list
end

function Props.marbles(): { Piece }
	local list: { Piece } = {}
	local spots = {
		{ x = 0, z = 0, d = 7, color = "3FA7FF" },
		{ x = 7, z = 3, d = 5, color = "FF4F9E" },
		{ x = -5, z = 6, d = 4.4, color = "3FBF6A" },
		{ x = 2, z = 9, d = 3.4, color = "FFD23B" },
	}
	for _, spot in spots do
		table.insert(list, ball(spot.x, spot.d / 2, spot.z, spot.d, spot.color, Enum.Material.Glass))
	end
	return list
end

--- Cubo de madera de 10 con las aristas de color; la letra la pone World.
function Props.cube(color: string): { Piece }
	return {
		B(0, 5, 0, 10, 10, 10, "F4D9A8", nil, WOOD),
		B(0, 9.5, 0, 10.4, 1.05, 10.4, color),
		B(0, 0.6, 0, 10.4, 1.2, 10.4, color),
	}
end

-- ---------------------------------------------------------------- muebles
--- Cama enorme de lado: el cabecero a −X y el costado mirando a −Z.
function Props.bed(): { Piece }
	local wood, dark = "B5763F", "96592A"
	local list: { Piece } = {
		B(0, 17, 0, 132, 8, 34, wood, nil, WOOD),
		B(-69, 34, 0, 6, 68, 36, dark, nil, WOOD),
		B(69, 23, 0, 6, 46, 36, dark, nil, WOOD),
		B(0, 26, 0, 130, 10, 32, "FFF7EC"),
		-- manta y la caída por el costado
		B(16, 32.4, -0.6, 98, 3.4, 34, "4E6BE0", nil, FABRIC),
		B(16, 24, -17.4, 98, 16, 1.4, "4E6BE0", nil, FABRIC),
		B(-35, 33, -0.6, 9, 4.4, 34.4, "FFF7EC", nil, FABRIC),
		B(16, 17.5, -18.2, 98, 2.4, 0.3, "FFD23B"),
		B(-52, 35, 0, 22, 7, 24, "FFB0CB", nil, FABRIC),
		CZ(24, 7, -63, 35, 0, "FFB0CB", FABRIC),
		CZ(24, 7, -41, 35, 0, "FFB0CB", FABRIC),
	}
	for _, x in { -69, 69 } do
		for _, z in { -15, 15 } do
			table.insert(list, CY(13, 7, x, 6.5, z, dark, WOOD))
			table.insert(list, ball(x, if x < 0 then 70.5 else 48.5, z, 8, "FFC93B"))
		end
	end
	for i = 0, 6 do
		local x, y = -22 + i * 13, if i % 2 == 0 then 27 else 22
		table.insert(list, B(x, y, -18.3, 3.6, 3.6, 0.3, "FFE066"))
		table.insert(list, B(x, y, -18.3, 3.6, 3.6, 0.26, "FFE066", Vector3.new(0, 0, 45)))
	end
	return list
end

--- Mesilla con cajones, lámpara encendida, despertador y un par de libros.
function Props.nightstand(): { Piece }
	local list: { Piece } = {
		B(0, 22, 0, 40, 30, 30, "D98E5A", nil, WOOD),
		B(0, 38, 0, 44, 2.4, 34, "F2B57E", nil, WOOD),
		B(0, 28.5, -15.2, 34, 12, 0.6, "F7C998", nil, WOOD),
		B(0, 15, -15.2, 34, 12, 0.6, "F7C998", nil, WOOD),
		ball(0, 28.5, -16.4, 3, "FFC93B"),
		ball(0, 15, -16.4, 3, "FFC93B"),
		-- lámpara
		CY(2.4, 14, -6, 40.4, 2, "3FB8C4"),
		ball(-6, 47, 2, 12, "3FB8C4"),
		CY(10, 2, -6, 56, 2, "FFF4E0"),
		CY(6, 23, -6, 62, 2, "FFDF9E", NEON),
		CY(6, 19, -6, 68, 2, "FFD58A", NEON),
		CY(4, 15, -6, 73, 2, "FFCB76", NEON),
		-- despertador
		CZ(5, 11, 12, 46, -4, "FF5A5F"),
		CZ(0.5, 9, 12, 46, -6.6, "FFF7EC"),
		B(12, 47.8, -7, 0.7, 4, 0.3, "2B2350"),
		B(13.4, 46, -7, 3, 0.7, 0.3, "2B2350"),
		ball(8.6, 52, -4, 3.6, "FFC93B"),
		ball(15.4, 52, -4, 3.6, "FFC93B"),
		B(11, 40.3, 9, 16, 2.2, 12, "8A6BFF", Vector3.new(0, 12, 0)),
		B(11, 42.4, 9, 14, 2, 11, "3FBF6A", Vector3.new(0, -6, 0)),
	}
	for _, x in { -17, 17 } do
		for _, z in { -12, 12 } do
			table.insert(list, CY(7, 4, x, 3.5, z, "A8663A", WOOD))
		end
	end
	return list
end

--- Baúl de juguetes abierto y a rebosar.
function Props.chest(): { Piece }
	return {
		B(0, 14, 0, 52, 28, 28, "3FB8C4"),
		B(0, 3, 0, 53, 4, 29, "FFC93B"),
		B(0, 26, 0, 53, 4, 29, "FFC93B"),
		B(0, 14, -14.4, 8, 10, 0.8, "FFC93B"),
		ball(0, 13, -15, 3, "2B2350"),
		-- la tapa abierta, apoyada atrás
		B(0, 42, 17.5, 52, 28, 3, "4FCBD6", Vector3.new(14, 0, 0)),
		ball(-14, 30, 0, 17, "FF4F5E"),
		B(5, 31, -2, 12, 12, 12, "FFD23B", Vector3.new(18, 30, 12)),
		CY(16, 6, 18, 33, 2, "3FBF6A"),
		ball(18, 43, 2, 9, "B06CF0"),
		B(-2, 36, 6, 5, 18, 5, "FF9F2E", Vector3.new(0, 0, -24)),
	}
end

--- Patas y tablero de una mesa de dibujo, con su silla.
function Props.table(): { Piece }
	local list: { Piece } = {
		B(0, 74, 0, 132, 7, 40, "E3A15F", nil, WOOD),
		B(0, 68, 0, 118, 6, 34, "C9854A", nil, WOOD),
		-- cosas que asoman por el borde
		CY(14, 14, 44, 84.5, 0, "FF5A5F"),
		B(-30, 79, -6, 30, 3, 22, "3FA7FF", Vector3.new(0, 14, 0)),
		ball(-52, 86, 2, 17, "FFD23B"),
	}
	for _, x in { -60, 60 } do
		for _, z in { -14, 14 } do
			table.insert(list, CY(66, 9, x, 33, z, "C9854A", WOOD))
		end
	end
	return list
end

function Props.chair(): { Piece }
	local list: { Piece } = {
		B(0, 34, 0, 34, 5, 30, "FF7A4F"),
		B(0, 70, 13, 34, 12, 4, "FF7A4F"),
		B(0, 56, 13, 34, 7, 4, "FF9A72"),
	}
	for _, x in { -14, 14 } do
		for _, z in { -12, 12 } do
			local high = if z > 0 then 76 else 32
			table.insert(list, CY(high, 5, x, high / 2, z, "D9603A"))
		end
	end
	return list
end

--- Cojines apilados contra la pared.
function Props.cushions(): { Piece }
	return {
		B(0, 7, 0, 40, 14, 36, "FF8FBC", Vector3.new(0, 8, 0), FABRIC),
		B(2, 19, 2, 32, 10, 30, "FFD23B", Vector3.new(0, -12, 0), FABRIC),
		B(-1, 28, 3, 24, 8, 22, "8A6BFF", Vector3.new(0, 20, 0), FABRIC),
		ball(-1, 33, 3, 4, "FFF4E0"),
	}
end

return Props
