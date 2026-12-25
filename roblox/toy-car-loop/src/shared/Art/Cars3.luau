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
local named = P.named

--- Orejas triangulares vistas de frente.
local function ears(half: number, y: number, z: number, w: number, h: number, t: number, color: string): { Piece }
	return {
		W(-half, y, z, t, h, w, color, Vector3.new(0, -90, 0)),
		W(half, y, z, t, h, w, color, Vector3.new(0, 90, 0)),
	}
end

--- Corre piezas a un lado (la cara de la luna va en su parte gorda).
local function shift(list: { Piece }, x: number): { Piece }
	for _, piece in list do
		piece.p += Vector3.new(x, 0, 0)
	end
	return list
end

local MODELS: { [string]: () -> P.Model } = {}

MODELS.dragon = function(): P.Model
	-- alas en alto y echadas atrás: se ven de arriba sin salirse de los arcos
	local wings: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(wings, W(side * 2.25, 5.3, 1, 0.35, 3.6, 2.5, "FF8420", Vector3.new(0, side * 64, 0)))
		table.insert(wings, B(side * 2.25, 5.3, 0.95, 4, 0.45, 0.55, "FFD23B", Vector3.new(0, side * -26, side * 60)))
	end
	local slits: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(slits, named(ball(side * 0.85, 6.1, -3.65, 1.2, "FFF23C", NEON), "Eye"))
		table.insert(slits, named(B(side * 0.82, 6.1, -4.22, 0.22, 0.8, 0.2, BLACK), "Pupil"))
	end
	return P.legacy({
		paint = {
			B(0, 2.75, 0.5, 3.4, 2.4, 5, "CE2438"),
			B(0, 4.2, -1.6, 2.2, 2.4, 1.8, "CE2438"),
			B(0, 5.6, -2.4, 3.1, 2.2, 2.6, "CE2438"),
			B(0, 5.15, -4, 2.3, 1.2, 1, "CE2438"),
			B(0, 2.9, 3.9, 1.6, 1.3, 2.4, "CE2438", Vector3.new(-14, 0, 0)),
		},
		trim = join(wings, slits, {
			B(0, 1.85, 0.5, 3.48, 0.7, 4.6, "FFD23B"),
			B(-1.05, 6.4, -1.45, 0.5, 1.6, 0.5, "FFEBB0", Vector3.new(34, 0, 0)),
			B(1.05, 6.4, -1.45, 0.5, 1.6, 0.5, "FFEBB0", Vector3.new(34, 0, 0)),
			B(0, 3.3, 5.2, 0.45, 1.6, 1.6, "FFD23B", Vector3.new(45, 0, 0)),
			ball(0, 4.85, -5, 1, "FFA01F", NEON),
		}),
		rim = "FFA01F",
	})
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
	local face: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(face, named(ball(side * 0.88, 4.2, -3.9, 1.35, "C6FF3C", NEON), "Eye"))
		table.insert(face, named(B(side * 0.84, 4.2, -4.54, 0.24, 0.95, 0.2, "0B0712"), "Pupil"))
		table.insert(face, B(side * 2.05, 3.05, -4.05, 1.7, 0.12, 0.12, "F1E9FF", Vector3.new(0, 0, side * 8)))
	end
	return P.legacy({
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
		rim = "B64CFF",
	}, 3)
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
