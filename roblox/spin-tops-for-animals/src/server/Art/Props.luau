--!strict
--[[
	Decorado de las 12 zonas, descrito con datos (2-7 piezas por objeto).
	Abreviaturas:  col = cilindro de pie · bola · caja · cuna
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Make = require(ReplicatedStorage.Shared.Kit.Make)

type Piece = Make.Piece

local NEON = Enum.Material.Neon

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--- cilindro vertical: alto, diámetro, posición de su base
local function col(
	h: number,
	d: number,
	x: number,
	y: number,
	z: number,
	color: string,
	material: Enum.Material?
): Piece
	return {
		s = "cyl",
		z = v(h, d, d),
		p = v(x, y + h / 2, z),
		r = v(0, 0, 90),
		c = Color3.fromHex(color),
		m = material,
	}
end
local function bola(d: number, x: number, y: number, z: number, color: string, material: Enum.Material?): Piece
	return { s = "ball", z = v(d, d, d), p = v(x, y, z), c = Color3.fromHex(color), m = material }
end
local function caja(
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	color: string,
	turn: Vector3?,
	material: Enum.Material?
): Piece
	return { z = v(sx, sy, sz), p = v(x, y, z), c = Color3.fromHex(color), r = turn, m = material }
end
local function crystal(color: string): { Piece }
	return {
		caja(2.4, 9, 2.4, 0, 4, 0, color, v(8, 30, 6), NEON),
		caja(1.8, 6, 1.8, 2.2, 2.5, 0.8, color, v(-6, 10, -24), NEON),
		caja(1.6, 5, 1.6, -2, 2, -0.6, color, v(10, 50, 26), NEON),
	}
end

local Props: { [string]: { Piece } } = {
	-- pradera
	tree = {
		col(7, 2.2, 0, 0, 0, "8A5A34"),
		bola(9, 0, 10, 0, "3FAE4A"),
		bola(6.5, 3.4, 8.4, 1.4, "56C75A"),
		bola(6, -3, 8.8, -1.4, "49B951"),
	},
	flower = { col(2, 0.4, 0, 0, 0, "3FAE4A"), bola(1.7, 0, 2.4, 0, "FF6FB8"), bola(0.8, 0, 2.7, -0.7, "FFE14C") },
	bush = { bola(4.4, 0, 1.4, 0, "49B951"), bola(3.4, 2.2, 1, 0.6, "3FAE4A"), bola(3, -2, 1, 0.4, "5CCB5E") },
	hay = {
		{ s = "cyl", z = v(5, 4.6, 4.6), p = v(0, 2.3, 0), c = Color3.fromHex("F2C94C") },
		{ s = "cyl", z = v(5.1, 2.4, 2.4), p = v(0, 2.3, 0), c = Color3.fromHex("D9A92E") },
	},
	-- bosque
	pine = {
		col(4, 1.8, 0, 0, 0, "6E4526"),
		col(3.4, 9, 0, 3, 0, "2F8A45"),
		col(3.2, 6.6, 0, 6, 0, "38994E"),
		col(3, 4, 0, 9, 0, "46AD5B"),
	},
	mushroom = {
		col(3, 1.6, 0, 0, 0, "FFF3DF"),
		{ s = "ball", z = v(5.4, 5.4, 5.4), p = v(0, 3.4, 0), c = Color3.fromHex("E8453C") },
		bola(1.1, 1.6, 5.2, -1.2, "FFFFFF"),
		bola(0.9, -1.3, 5.4, -1, "FFFFFF"),
	},
	log = {
		{ s = "cyl", z = v(8, 2.8, 2.8), p = v(0, 1.3, 0), c = Color3.fromHex("8A5A34"), r = v(0, 24, 0) },
		{ s = "cyl", z = v(8.1, 1.8, 1.8), p = v(0, 1.3, 0), c = Color3.fromHex("D9B07C"), r = v(0, 24, 0) },
	},
	rock = { caja(5, 3.4, 4.4, 0, 1.4, 0, "9AA3AE", v(6, 24, 4)), caja(3, 2.4, 3, 3, 0.9, 1, "868F9B", v(-6, 50, 8)) },
	-- playa
	palm = {
		col(5, 1.5, 0, 0, 0, "A8753F"),
		col(5, 1.3, 0.7, 4.6, 0, "B98549"),
		caja(8, 0.5, 2, 4.4, 9.6, 0, "3FAE4A", v(0, 0, -20)),
		caja(8, 0.5, 2, -3.2, 9.6, 0, "49B951", v(0, 180, -20)),
		caja(8, 0.5, 2, 0.7, 9.6, 3.8, "3FAE4A", v(0, -90, -20)),
		caja(8, 0.5, 2, 0.7, 9.6, -3.8, "49B951", v(0, 90, -20)),
		bola(1.4, 1, 8.8, 0.8, "7A4A26"),
	},
	umbrella = {
		col(8, 0.5, 0, 0, 0, "F5F7FA"),
		col(0.8, 9, 0, 7.4, 0, "FF5A5F"),
		col(0.8, 5.4, 0, 8.1, 0, "FFFFFF"),
		col(0.7, 2, 0, 8.8, 0, "FF5A5F"),
	},
	shell = { bola(2.4, 0, 0.8, 0, "FFB6C9"), bola(1.6, 1, 0.6, 0.4, "FFD9E3") },
	sandcastle = {
		caja(6, 3, 6, 0, 1.5, 0, "EFCB7A"),
		col(5, 2.4, 2.6, 0, 2.6, "F5D88F"),
		col(5, 2.4, -2.6, 0, 2.6, "F5D88F"),
		col(6.4, 2.6, 0, 0, -1.4, "E5BD63"),
		caja(0.2, 1.4, 1.8, 1, 7.4, -1.4, "FF5A5F"),
	},
	-- desierto
	cactus = {
		col(9, 2.4, 0, 0, 0, "3C9E57"),
		{ s = "cyl", z = v(3, 1.5, 1.5), p = v(2, 4.4, 0), c = Color3.fromHex("3C9E57") },
		col(3.4, 1.5, 3.2, 4, 0, "46AD62"),
		{ s = "cyl", z = v(3, 1.4, 1.4), p = v(-2, 5.8, 0), c = Color3.fromHex("3C9E57") },
		col(2.6, 1.4, -3.1, 5.4, 0, "46AD62"),
		bola(1.2, 0, 9.4, 0, "FF6FB8"),
	},
	mesa = {
		caja(13, 8, 9, 0, 4, 0, "C96A35", v(0, 12, 0)),
		caja(10, 4, 7, 0, 9.6, 0, "DB7F45", v(0, 20, 0)),
		caja(13.4, 1.4, 9.4, 0, 5, 0, "E39A5B", v(0, 12, 0)),
	},
	bones = {
		{ s = "cyl", z = v(5, 0.9, 0.9), p = v(0, 0.6, 0), c = Color3.fromHex("FFF6E3"), r = v(0, 30, 0) },
		bola(2.2, 3, 1.1, 1.4, "FFFFFF"),
		bola(0.6, 3.7, 1.4, 0.7, "2B2430"),
	},
	-- jungla
	jungletree = {
		col(11, 2.6, 0, 0, 0, "7A4E2B"),
		bola(10, 0, 13, 0, "1F8A45"),
		bola(7.6, 4, 11, 1, "2BA655"),
		bola(7, -3.6, 11.4, -1, "249A4C"),
		caja(0.5, 6, 0.5, 3.6, 7.4, 2.6, "3FB55F"),
	},
	fern = {
		caja(5, 0.4, 1.2, 2, 1.4, 0, "2BA655", v(0, 0, 28)),
		caja(5, 0.4, 1.2, -2, 1.4, 0, "2BA655", v(0, 180, 28)),
		caja(5, 0.4, 1.2, 0, 1.4, 2, "35BD63", v(0, -90, 28)),
		caja(5, 0.4, 1.2, 0, 1.4, -2, "35BD63", v(0, 90, 28)),
	},
	totem = {
		caja(4, 4, 4, 0, 2, 0, "B8672F"),
		caja(4.6, 4, 4.6, 0, 6, 0, "E8A33D"),
		caja(4, 3.4, 4, 0, 9.6, 0, "3FA7D6"),
		caja(1, 1, 0.3, -1, 6.6, -2.4, "2B2430"),
		caja(1, 1, 0.3, 1, 6.6, -2.4, "2B2430"),
		caja(2.4, 0.7, 0.3, 0, 4.9, -2.4, "FFFFFF"),
	},
	-- sabana
	acacia = {
		col(8, 1.6, 0, 0, 0, "8F5F35"),
		col(1.8, 13, 0, 7.6, 0, "7FA83B"),
		col(1.6, 8.4, 0.6, 9.2, 0.4, "93BD49"),
	},
	grass = {
		caja(0.5, 4, 0.5, 0, 1.8, 0, "D9A92E", v(8, 0, 6)),
		caja(0.5, 3.4, 0.5, 0.9, 1.5, 0.4, "E3B93F", v(-8, 0, -12)),
		caja(0.5, 3, 0.5, -0.8, 1.4, -0.4, "C99A25", v(6, 0, 16)),
	},
	termite = {
		col(6, 3.4, 0, 0, 0, "B8672F"),
		col(8.4, 2, 1.2, 0, 0.6, "C9763B"),
		col(4, 1.8, -1.6, 0, -0.6, "A85B28"),
	},
	-- nieve
	snowpine = {
		col(4, 1.8, 0, 0, 0, "6E4526"),
		col(3.2, 9, 0, 3, 0, "3E8E7E"),
		col(0.8, 8, 0, 6, 0, "FFFFFF"),
		col(3, 5.8, 0, 6.6, 0, "4BA392"),
		col(1.4, 4, 0, 9.4, 0, "FFFFFF"),
	},
	snowman = {
		bola(5, 0, 2.2, 0, "FFFFFF"),
		bola(3.6, 0, 5.6, 0, "FFFFFF"),
		caja(0.5, 0.5, 1.6, 0, 5.6, -2.2, "FF8A2E"),
		bola(0.5, -0.7, 6.3, -1.5, "2B2430"),
		bola(0.5, 0.7, 6.3, -1.5, "2B2430"),
		col(0.4, 3.4, 0, 7, 0, "2B2430"),
		col(1.8, 2.2, 0, 7.2, 0, "2B2430"),
	},
	ice = {
		caja(3, 7, 3, 0, 3, 0, "9CE1FF", v(6, 30, 8), Enum.Material.Glass),
		caja(2.2, 4.6, 2.2, 2.4, 2, 1, "C4EEFF", v(-8, 0, -18), Enum.Material.Glass),
	},
	igloo = {
		bola(11, 0, 0.6, 0, "F4FBFF"),
		{ s = "cyl", z = v(4, 5, 5), p = v(0, 0.6, -5.4), c = Color3.fromHex("DCEEF9"), r = v(0, 90, 0) },
		{ s = "cyl", z = v(4.2, 3.4, 3.4), p = v(0, 0.4, -5.5), c = Color3.fromHex("3E4B66"), r = v(0, 90, 0) },
	},
	-- pantano
	willow = {
		col(8, 2.6, 0, 0, 0, "5E4A2F"),
		bola(11, 0, 9.4, 0, "5B8A3E"),
		caja(1, 7, 1, 4.6, 5.4, 0, "6E9E4A"),
		caja(1, 6, 1, -4.4, 5.8, 1.4, "6E9E4A"),
		caja(1, 7, 1, 1, 5.4, -4.6, "6E9E4A"),
	},
	lily = { col(0.4, 5, 0, 0, 0, "4DA34B"), bola(1.6, 0.6, 0.9, 0.2, "FF9ED3") },
	reeds = {
		col(6, 0.5, 0, 0, 0, "7F9E4A"),
		col(1.8, 1, 0, 5, 0, "7A4A26"),
		col(5, 0.5, 1.4, 0, 0.6, "7F9E4A"),
		col(1.6, 0.9, 1.4, 4.2, 0.6, "7A4A26"),
	},
	-- caramelo
	lollipop = {
		col(8, 0.9, 0, 0, 0, "FFFFFF"),
		{ s = "cyl", z = v(1.6, 7, 7), p = v(0, 10.4, 0), c = Color3.fromHex("FF4F9E"), r = v(0, 90, 0) },
		{ s = "cyl", z = v(1.7, 4.4, 4.4), p = v(0, 10.4, 0), c = Color3.fromHex("FFF1F8"), r = v(0, 90, 0) },
		{ s = "cyl", z = v(1.8, 2, 2), p = v(0, 10.4, 0), c = Color3.fromHex("FF4F9E"), r = v(0, 90, 0) },
	},
	candycane = {
		col(9, 1.6, 0, 0, 0, "FFFFFF"),
		col(1.6, 1.7, 0, 1.6, 0, "FF3F5E"),
		col(1.6, 1.7, 0, 5, 0, "FF3F5E"),
		{ s = "cyl", z = v(4, 1.6, 1.6), p = v(1.8, 9, 0), c = Color3.fromHex("FF3F5E") },
		col(2, 1.6, 3.6, 7.2, 0, "FFFFFF"),
	},
	donut = {
		{ s = "cyl", z = v(2.4, 7, 7), p = v(0, 3.2, 0), c = Color3.fromHex("E8B06A"), r = v(0, 70, 0) },
		{ s = "cyl", z = v(2.6, 6, 6), p = v(0, 3.2, 0), c = Color3.fromHex("FF7AC6"), r = v(0, 70, 0) },
		{ s = "cyl", z = v(2.8, 2.2, 2.2), p = v(0, 3.2, 0), c = Color3.fromHex("FFF1F8"), r = v(0, 70, 0) },
	},
	gumdrop = { bola(5, 0, 1.2, 0, "57D9A3"), bola(3.6, 3, 0.8, 1, "FFD23B"), bola(3.4, -2.6, 0.7, 1.2, "8A6BFF") },
	-- volcán
	volcano = {
		col(4, 15, 0, 0, 0, "3B2E34"),
		col(4, 11, 0, 4, 0, "463840"),
		col(3.6, 7.4, 0, 8, 0, "53434C"),
		col(0.6, 5.4, 0, 11.3, 0, "FF6A1F", NEON),
		caja(1.4, 9, 0.6, 3.4, 7, -3.6, "FF8A2E", v(30, -44, 0), NEON),
	},
	lavarock = {
		caja(4.6, 3.6, 4, 0, 1.4, 0, "3B2E34", v(8, 20, 6)),
		caja(4.8, 0.5, 4.2, 0, 1.6, 0, "FF6A1F", v(8, 20, 6), NEON),
	},
	burnttree = {
		col(8, 1.8, 0, 0, 0, "2B2126"),
		caja(4, 0.8, 0.8, 1.8, 6, 0, "2B2126", v(0, 0, 34)),
		caja(3.4, 0.7, 0.7, -1.6, 7, 0.4, "2B2126", v(0, 20, -38)),
		bola(1, 3.4, 7.4, 0, "FF8A2E", NEON),
	},
	crystalred = crystal("FF5A3C"),
	-- espacio
	planet = {
		bola(9, 0, 11, 0, "FF9ED3"),
		{ s = "cyl", z = v(0.6, 15, 15), p = v(0, 11, 0), c = Color3.fromHex("FFE7A8"), r = v(0, 0, 70), t = 0.15 },
	},
	crater = { col(1.2, 8, 0, 0, 0, "8A82D1"), col(1.3, 5.6, 0, 0, 0, "4D4596") },
	rocket = {
		col(9, 4, 0, 2, 0, "F5F7FF"),
		bola(4, 0, 11, 0, "FF4F5E"),
		caja(0.7, 4, 3, 2.4, 2.4, 0, "FF4F5E"),
		caja(0.7, 4, 3, -2.4, 2.4, 0, "FF4F5E"),
		bola(1.8, 0, 8, -1.5, "6FE3FF", NEON),
		col(2, 2.6, 0, 0, 0, "FFB52E", NEON),
	},
	antenna = {
		col(7, 0.7, 0, 0, 0, "C9D3E8"),
		{ s = "ball", z = v(4, 4, 4), p = v(0, 7.4, 0), c = Color3.fromHex("DDE5F5") },
		bola(1.2, 0, 8.4, -2.2, "FF4F5E", NEON),
	},
	crystalblue = crystal("5CE1FF"),
	-- vacío
	monolith = {
		caja(4, 13, 2, 0, 6, 0, "140D29", v(0, 16, 3)),
		caja(4.2, 0.5, 2.2, 0, 8, 0, "FF4CF0", v(0, 16, 3), NEON),
		caja(4.2, 0.5, 2.2, 0, 4, 0, "00FFD5", v(0, 16, 3), NEON),
	},
	crystalpurple = crystal("B04CFF"),
	eye = {
		bola(7, 0, 8, 0, "F5F0FF"),
		bola(4, 0, 8, -2, "8A2BFF"),
		bola(2.2, 0, 8, -3.2, "0E0820"),
		col(4.6, 1, 0, 0, 0, "3A2C5E"),
	},
	floatrock = {
		caja(6, 3, 5, 0, 7, 0, "3A2C5E", v(10, 30, 8)),
		caja(3.4, 2.4, 3, 0.6, 4.6, 0.4, "2A1F4E", v(-14, 10, 20)),
		caja(6.1, 0.4, 5.1, 0, 7.6, 0, "00FFD5", v(10, 30, 8), NEON),
	},
}

return Props
