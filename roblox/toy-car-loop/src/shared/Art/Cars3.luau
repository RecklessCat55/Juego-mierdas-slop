--!strict
-- Los coches de rareza 5 y 6 (Mítico y Secreto). Cómo se monta uno: ver CarParts.

local P = require(script.Parent.CarParts)

type Piece = P.Piece

local NEON = Enum.Material.Neon
local BLACK = "1C1530"
local GOLD = "FFC93B"
local B = P.B
local W = P.W
local ball = P.ball
local CY = P.CY
local CZ = P.CZ
local join = P.join
local E = P.E
local named = P.named

--- Corre piezas a un lado (la cara de la luna va en su parte gorda).
local function shift(list: { Piece }, x: number): { Piece }
	for _, piece in list do
		piece.p += Vector3.new(x, 0, 0)
	end
	return list
end

local MODELS: { [string]: () -> P.Model } = {}

MODELS.dragon = function(): P.Model
	-- alas de murciélago abiertas, cuernos, cresta, humo en la nariz, cola con punta
	-- y brasas bajo la panza
	local red, deep, gold, bone = "DB2440", "9C1431", "FFC93B", "FFE9BC"
	local function wing(side: number): Piece
		return W(side * 1.9, 4.75, 1.25, 0.22, 2.8, 3, "FF8A1E", Vector3.new(0, side * 65, 0))
	end
	local function arm(side: number): Piece
		return P.rod(Vector3.new(side * 0.55, 3.35, 0.6), Vector3.new(side * 3.25, 6.3, 1.9), 0.34, deep)
	end
	local function horn(side: number): Piece
		-- la barra da la dirección y el óvalo le saca punta
		local piece = P.rod(Vector3.new(side * 0.7, 5.45, -2.15), Vector3.new(side * 1.45, 7, -0.95), 0.62, bone)
		piece.s = "egg"
		return piece
	end
	local function spike(y: number, z: number): Piece
		return W(0, y, z, 0.34, 0.85, 1, gold)
	end
	local function tooth(side: number): Piece
		return W(side * 0.66, 3.75, -4.72, 0.26, 0.55, 0.45, "FFFFFF", Vector3.new(0, side * 90, 180))
	end
	local function smoke(side: number): Piece
		local puff = P.ball(side * 0.6, 5.15, -4.8, 0.46, "D8D3E4")
		puff.t = 0.3
		return puff
	end
	return {
		paint = join(
			{
				E(0, 2.55, 0.45, 3.5, 2.4, 5.7, red),
				E(0, 4.72, -2.55, 3.05, 2.3, 2.8, red),
				E(0, 4.32, -3.9, 2.25, 1.3, 2.4, red),
			},
			P.group("tail", { E(0, 2.7, 3.35, 1.6, 1.35, 2.4, red) }),
			P.group("tail", P.detail({ E(0, 3.2, 4.2, 0.9, 0.9, 1.9, red, Vector3.new(-32, 0, 0)) })),
			P.detail({
				E(0, 3.7, -1.75, 2.05, 2.8, 1.9, red),
				E(0, 3.42, -3.5, 1.95, 0.62, 2.3, deep),
				P.fender(P.FRONT, -1, deep),
				P.fender(P.FRONT, 1, deep),
				P.arch(P.REAR, deep, 0.85),
			})
		),
		trim = join(
			P.group("side", { wing(-1), wing(1) }),
			P.group("side", P.detail({ arm(-1), arm(1) })),
			P.detail({ E(0, 2.05, 0.15, 3.1, 1.9, 5.5, gold), spike(3.95, 0.9) }),
			P.group("crown", P.detail({ horn(-1), horn(1), spike(6.1, -2) })),
			P.group(
				"tail",
				P.detail({
					B(0, 3.95, 4.55, 0.34, 1.05, 1.05, gold, Vector3.new(45, 0, 0)),
					CZ(1.2, 0.7, -0.85, 1.6, 3.25, gold),
				})
			),
			P.group("face", P.detail({ tooth(-1), tooth(1), smoke(-1), smoke(1) })),
			P.detail({ B(0, 1.05, 0.3, 1.5, 0.14, 3.8, "FF7A14", nil, NEON) }),
			P.eyes({ x = 0.8, y = 5.3, z = -3.62, w = 1.05, h = 1.05, iris = "FFF23C", brow = deep, tilt = 22 }),
			P.tails(1, 2.85, 3.95, 0.55)
		),
		mount = {
			roof = Vector3.new(0, 5.75, -2.3),
			rear = Vector3.new(0, 2.7, 3.2),
			flank = Vector3.new(1.7, 2.9, 0.8),
			nose = Vector3.new(0, 4.2, -5),
			width = 3.3,
		},
		rim = "FF9414",
		spoke = gold,
	}
end

MODELS.kraken = function(): P.Model
	local arms: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(arms, CZ(2.9, 1.2, side * 1.5, 2.1, -2.7, "8E3BD6", nil, -6))
		table.insert(arms, CY(2.1, 0.9, side * 1.7, 2.95, -4.1, "A957EC", nil, -side * 16, -14))
		table.insert(arms, CY(2.8, 1.15, side * 2.05, 3, 0.3, "8E3BD6", nil, side * 42))
		table.insert(arms, CZ(2.8, 1.1, side * 1.5, 2.4, 3, "A957EC", nil, -20))
	end
	return P.legacy({
		paint = join({ ball(0, 4.4, 0.3, 4.8, "8E3BD6") }, arms),
		trim = join({
			ball(-1.2, 6.05, -0.8, 1, "3DF5E0", NEON),
			ball(1.7, 5.2, -0.85, 0.8, "3DF5E0", NEON),
			CY(0.65, 2.1, 0, 6.9, 0.3, GOLD),
		}, P.oldEyes(1.02, 4.5, -1.85, 1.7, true)),
		rim = "3DF5E0",
	})
end

MODELS.ufo = function(): P.Model
	local lights: { Piece } = {}
	for i, angle in { -150, -90, -30, 40, 140 } do
		local a = math.rad(angle)
		local color = if i % 2 == 0 then "FF4FD0" else "FFF23C"
		table.insert(lights, ball(math.cos(a) * 3.05, 3.45, math.sin(a) * 3.05, 0.75, color, NEON))
	end
	local alien: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(alien, named(ball(side * 0.5, 5.1, -1.05, 0.85, BLACK), "Eye"))
		table.insert(alien, ball(side * 0.5 - 0.12, 5.25, -1.45, 0.25, "FFFFFF", NEON))
	end
	local dome = ball(0, 4.4, 0, 3.8, "BDF1FF", Enum.Material.Glass)
	dome.t = 0.62
	return P.legacy({
		paint = {
			CY(1, 6.55, 0, 2.95, 0, "AEB9DE"),
			CY(0.9, 4.6, 0, 2.05, 0, "7480AE"),
			CY(0.55, 4.4, 0, 3.65, 0, "E4EBFF"),
		},
		trim = join({
			CY(0.35, 6.8, 0, 2.95, 0, "3DF5E0", NEON),
			ball(0, 4.75, 0, 2.2, "76DE3E"),
			CY(0.8, 0.2, 0, 6.45, 0, "AEB9DE"),
			ball(0, 6.85, 0, 0.75, "FF4FD0", NEON),
			dome,
		}, lights, alien),
		rim = "3DF5E0",
	})
end

MODELS.volcano = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 1.45, 0, 3.6, 0.9, 6.6, "3A2522"),
			CY(1.1, 5.5, 0, 2.15, 0, "8A4B39"),
			CY(1.05, 4.4, 0, 3.2, 0, "8A4B39"),
			CY(1, 3.3, 0, 4.2, 0, "7A3E30"),
		},
		trim = join({
			CY(0.4, 2.8, 0, 4.85, 0, "FF7A14", NEON),
			B(-0.95, 3.85, -1.6, 0.65, 1.7, 0.35, "FF7A14", Vector3.new(14, 25, 0), NEON),
			B(1, 4.15, -1.45, 0.55, 1.15, 0.35, "FF7A14", Vector3.new(14, -30, 0), NEON),
			B(2.05, 3.55, 0.3, 0.35, 1.6, 0.65, "FF7A14", Vector3.new(0, 0, 16), NEON),
			ball(0, 5.4, 0, 1.4, "FFB52E", NEON),
			ball(1.05, 6, 0.2, 0.85, "FF7A14", NEON),
			ball(-0.95, 6.35, -0.2, 0.65, "FFE14C", NEON),
			ball(0.15, 6.55, 0.7, 1.4, "8B8398"),
			B(-0.9, 3.8, -2.3, 1.3, 0.3, 0.3, BLACK, Vector3.new(0, 0, -20)),
			B(0.9, 3.8, -2.3, 1.3, 0.3, 0.3, BLACK, Vector3.new(0, 0, 20)),
		}, P.oldEyes(0.85, 3, -2.4, 1.2)),
		rim = "FF7A14",
	})
end

MODELS.king = function(): P.Model
	local points: { Piece } = {}
	for i, angle in { -90, -18, 54, 126, 198 } do
		local a = math.rad(angle)
		local x, z = math.cos(a) * 1.85, math.sin(a) * 1.85
		table.insert(points, B(x, 5.55, z, 1.6, 1.6, 0.55, "FFDD55", Vector3.new(0, -angle - 90, 45)))
		if i == 1 or i == 2 then
			local jewel = if i == 1 then "FF2E5F" else "3FD0FF"
			table.insert(points, ball(x, 6.7, z, 0.95, jewel, NEON))
		end
	end
	return P.legacy({
		paint = {
			CY(2.7, 4.4, 0, 3.55, 0, GOLD),
			B(0, 1.65, 0, 3.7, 1.1, 6.6, "8C1F55"),
		},
		trim = join(points, {
			ball(0, 4.6, 0, 3.5, "D92B58"),
			B(-0.72, 2.75, -2.25, 1.5, 0.5, 0.35, "FFFFFF", Vector3.new(0, 0, 16)),
			B(0.72, 2.75, -2.25, 1.5, 0.5, 0.35, "FFFFFF", Vector3.new(0, 0, -16)),
		}, P.oldEyes(0.82, 3.75, -2.1, 1.3, true)),
		rim = "FF2E5F",
	})
end

MODELS.phoenix = function(): P.Model
	local wings: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(wings, B(side * 2.15, 4.15, 0.5, 2.8, 0.45, 2, "FF4A14", Vector3.new(0, 0, side * 40)))
		table.insert(wings, B(side * 2.35, 5.05, 1.2, 3, 0.4, 1.5, "FF9A14", Vector3.new(0, 0, side * 58), NEON))
		table.insert(wings, B(side * 2.6, 5.8, 1.85, 2.7, 0.35, 1.1, "FFE14C", Vector3.new(0, 0, side * 72), NEON))
	end
	return P.legacy({
		paint = {
			B(0, 2.75, 0.4, 3.3, 2.4, 4.8, "FF4A14"),
			ball(0, 4.95, -1.8, 3.1, "FF4A14"),
		},
		trim = join(wings, {
			B(0, 2.6, -2.05, 2.8, 2, 0.7, "FFC93B"),
			W(0, 4.6, -3.55, 1.1, 0.8, 1.2, "FFE14C"),
			B(0, 6.35, -1.25, 0.45, 1.5, 0.7, "FFE14C", Vector3.new(32, 0, 0), NEON),
			B(0, 4.35, 3.9, 0.9, 0.4, 3.8, "FF9A14", Vector3.new(-36, 0, 0), NEON),
			B(-1.15, 3.45, 3.8, 0.65, 0.35, 3.2, "FFE14C", Vector3.new(-22, -22, 0), NEON),
			B(1.15, 3.45, 3.8, 0.65, 0.35, 3.2, "FFE14C", Vector3.new(-22, 22, 0), NEON),
		}, P.oldEyes(0.72, 5.35, -3.05, 1.05)),
		rim = "FFE14C",
	})
end

MODELS.moon = function(): P.Model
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
		local x, y = math.cos(a) * 2.2, 4.4 + math.sin(a) * 2.2
		table.insert(crescent, ball(x, y, 0, spec[2] * 0.85, "FFE58A", NEON))
	end
	return P.legacy({
		paint = join(crescent, { B(0, 1.5, 0, 3.6, 1, 6.6, "3B3A8C") }),
		trim = join({
			B(0.95, 4.7, 0, 1.15, 1.15, 0.4, "FFFFFF", nil, NEON),
			B(0.95, 4.7, 0, 1.15, 1.15, 0.36, "FFFFFF", Vector3.new(0, 0, 45), NEON),
			ball(1.3, 2.25, -2.1, 1.7, "C9C4FF"),
		}, shift(P.oldEyes(0.47, 3.95, -1.15, 0.9), -1.95)),
		rim = "C9C4FF",
	})
end

MODELS.glitch = function(): P.Model
	local cubes: { Piece } = {}
	local spots = {
		{ at = Vector3.new(-2.6, 5.35, -1.2), d = 1, color = "FF2FD0" },
		{ at = Vector3.new(2.65, 4.4, 0.6), d = 0.85, color = "00F0FF" },
		{ at = Vector3.new(2.1, 6.55, -0.4), d = 0.7, color = "F8FF3C" },
		{ at = Vector3.new(-2, 6.7, 1.4), d = 0.55, color = "00F0FF" },
		{ at = Vector3.new(-2.75, 3.2, 2.6), d = 0.6, color = "F8FF3C" },
		{ at = Vector3.new(2.55, 2.6, 3.4), d = 0.75, color = "FF2FD0" },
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
	return P.legacy({
		paint = {
			B(0, 2.05, 0.1, 3.5, 1.7, 6.6, "2A1A52"),
			B(0.1, 5.05, 0, 3.4, 1.9, 4, "2A1A52"),
		},
		trim = join(face, cubes, {
			B(0.65, 3.1, -0.6, 3.8, 0.75, 4.2, "FF2FD0", nil, NEON),
			B(-0.65, 3.8, 0.55, 3.6, 0.75, 4.6, "00F0FF", nil, NEON),
		}),
		rim = "00F0FF",
	})
end

MODELS.goldthrone = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 2.65, 0.2, 4, 1.4, 3.8, GOLD),
			B(0, 1.55, 0, 3.8, 1, 6.6, GOLD),
			B(0, 4.45, 2.05, 4.3, 3.3, 0.8, GOLD),
			B(-2.05, 3.95, 0.2, 0.8, 1.3, 3.8, "FFDD6B"),
			B(2.05, 3.95, 0.2, 0.8, 1.3, 3.8, "FFDD6B"),
		},
		trim = join({
			B(0, 3.55, -0.1, 3.2, 0.55, 3.2, "D92B58"),
			B(0, 4.5, 1.55, 2.9, 2.4, 0.25, "D92B58"),
			ball(-2.05, 6.55, 2.05, 1.3, "FFF0A8", NEON),
			ball(2.05, 6.55, 2.05, 1.3, "FFF0A8", NEON),
			CY(0.6, 2.3, 0, 6.35, 2.05, "FFDD6B"),
			B(0, 6.75, 2.05, 0.75, 0.75, 0.5, "FFDD6B", Vector3.new(0, 0, 45)),
			ball(0, 5.15, 1.35, 1, "3FD0FF", NEON),
		}, P.oldEyes(0.95, 2.75, -1.7, 1.2, true)),
		rim = "D92B58",
	})
end

MODELS.nyx = function(): P.Model
	-- deportiva negra, baja y afilada, con cara de gata: orejas de toma de aire,
	-- bigotes, garras, rabo en alto y esquirlas de neón flotando
	local black, shine, purple, cream = "2A1F47", "47357A", "B64CFF", "F3EBFF"
	local function ear(side: number): Piece
		return W(side * 1.15, 4.05, -0.55, 0.55, 1.55, 1.35, black, Vector3.new(0, side * 90, 0))
	end
	local function inner(side: number): Piece
		return W(side * 1.17, 3.9, -0.87, 0.14, 0.95, 0.8, "FF6FC8", Vector3.new(0, side * 90, 0))
	end
	local function whisker(tilt: number): Piece
		return B(0, 1.55, -4.62, 5.8, 0.09, 0.09, cream, Vector3.new(0, 0, tilt))
	end
	local function claw(side: number, z: number): Piece
		return W(side * 2.2, 0.95, z, 0.32, 0.5, 0.95, cream, Vector3.new(0, 0, side * 14))
	end
	local function shard(x: number, y: number, z: number, d: number, color: string): Piece
		return B(x, y, z, d, d, d, color, Vector3.new(45, 20, 45), NEON)
	end
	return {
		paint = join(
			{
				B(0, 1.5, 0.2, 3.9, 1.25, 7.1, black),
				W(0, 1.5, -3.95, 3.9, 1.25, 1.2, black),
			},
			P.group("crown", { ear(-1), ear(1) }),
			P.group("tail", {
				P.rod(Vector3.new(0, 2.4, 3.6), Vector3.new(0, 4.9, 4.75), 0.6, black),
				P.rod(Vector3.new(0, 4.72, 4.78), Vector3.new(0, 5.85, 3.55), 0.6, shine),
			}),
			P.detail({
				E(0, 2.05, -2.15, 3.8, 1.15, 3.9, shine),
				P.arch(P.FRONT, shine, 0.9),
				P.arch(P.REAR, shine, 1.05),
			})
		),
		trim = join(
			P.detail({
				E(0, 2.7, 0.3, 2.9, 1.75, 3.8, "8C6CF0"),
				B(0, 1.75, 0.2, 3.98, 0.22, 6.8, purple, nil, NEON),
				B(0, 0.82, 0.2, 3, 0.16, 6.4, purple, nil, NEON),
			}),
			P.group("crown", P.detail({ inner(-1), inner(1) })),
			P.group(
				"face",
				P.detail({
					E(0, 1.75, -4.45, 0.55, 0.34, 0.35, "FF6FC8"),
					whisker(7),
					whisker(-7),
				})
			),
			P.group("side", P.detail({ claw(-1, -1.3), claw(1, -1.3), claw(-1, -0.2), claw(1, -0.2) })),
			P.group(
				"tail",
				P.detail({
					CZ(1, 0.6, -0.9, 1.3, 3.9, purple, NEON),
					CZ(1, 0.6, 0.9, 1.3, 3.9, purple, NEON),
				})
			),
			-- imposible: flotan sin nada que las sujete
			P.detail({
				shard(-2.85, 4.7, -0.6, 0.55, purple),
				shard(2.8, 5.35, 0.9, 0.45, "FFF23C"),
				shard(-2.3, 6.1, 2.1, 0.38, "FFF23C"),
			}),
			P.eyes({ x = 1, y = 2.5, z = -3.65, w = 1.2, h = 1.05, iris = "EEFF3A", brow = shine, tilt = 22 }),
			P.tails(1.45, 1.75, 3.82, 0.6)
		),
		mount = {
			roof = Vector3.new(0, 3.5, -0.1),
			rear = Vector3.new(0, 2.1, 3.75),
			flank = Vector3.new(1.95, 1.7, -0.6),
			nose = Vector3.new(0, 1.55, -4.5),
			width = 3.6,
		},
		rim = purple,
		spoke = "EEFF3A",
	}
end

MODELS.galaxy = function(): P.Model
	local stars: { Piece } = {}
	for _, spot in { { -1.75, 5.2, -1.2 }, { 1.8, 3.4, -1.3 }, { 0.3, 5.7, -1.4 }, { 1.55, 5.3, 1.1 } } do
		table.insert(stars, B(spot[1], spot[2], spot[3], 0.45, 0.45, 0.45, "FFF7B0", Vector3.new(35, 40, 45), NEON))
	end
	return P.legacy({
		paint = {
			ball(0, 3.9, 0, 4.5, "3B2A9E"),
			B(0, 1.45, 0, 3.2, 0.9, 6, "221659"),
		},
		trim = join(stars, {
			CY(0.34, 5.9, 0, 3.7, 0, "FF6FD8", NEON, 0, -20),
			CY(0.18, 6.85, 0, 3.7, 0, "4FD9FF", NEON, 0, -20),
			ball(-2.75, 5.95, 0.6, 1.2, "FF9F3C"),
			ball(2.75, 6.25, -0.2, 0.9, "6BF0A0"),
			B(0, 6.4, 0, 1.15, 1.15, 0.35, "FFF23C", nil, NEON),
			B(0, 6.4, 0, 1.15, 1.15, 0.31, "FFF23C", Vector3.new(0, 0, 45), NEON),
		}, P.oldEyes(0.86, 4.45, -2, 1.4, true)),
		rim = "FF6FD8",
	})
end

MODELS.blackhole = function(): P.Model
	local motes: { Piece } = {}
	local spots = {
		{ at = Vector3.new(-2.8, 5.55, 1), color = "FFE9A0" },
		{ at = Vector3.new(2.7, 5.9, 0.2), color = "4FD9FF" },
		{ at = Vector3.new(1.9, 6.6, 1), color = "FF6FD8" },
		{ at = Vector3.new(-2, 6.45, -0.5), color = "B45CFF" },
		{ at = Vector3.new(2.85, 4.7, 1.8), color = "FFE9A0" },
	}
	for i, spot in spots do
		local at, d = spot.at, 0.35 + (i % 3) * 0.15
		table.insert(motes, B(at.X, at.Y, at.Z, d, d, d, spot.color, Vector3.new(i * 23, i * 31, 45), NEON))
	end
	return P.legacy({
		paint = {
			B(0, 1.45, 0, 3.2, 0.9, 6, "4A2A7A"),
		},
		trim = join(motes, {
			ball(0, 4, 0, 4.4, "080410"),
			CY(0.5, 5.4, 0, 3.7, 0, "FFF0B8", NEON, 0, -19),
			CY(0.34, 6.2, 0, 3.7, 0, "FF7A14", NEON, 0, -19),
			CY(0.18, 6.85, 0, 3.7, 0, "B45CFF", NEON, 0, -19),
			CY(0.7, 0.8, 0, 6.35, 0.2, "4FD9FF", NEON),
			CY(0.6, 0.35, 0, 6.95, 0.2, "BDF1FF", NEON),
		}, P.oldEyes(0.85, 4.6, -1.95, 1.3, true)),
		rim = "FF7A14",
	})
end

return MODELS
