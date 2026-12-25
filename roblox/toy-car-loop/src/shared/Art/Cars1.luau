--!strict
-- Los coches de rareza 1 y 2 (Común y Raro). Cómo se monta uno: ver CarParts.

local P = require(script.Parent.CarParts)

type Piece = P.Piece

local GOLD = "FFC93B"
local B = P.B
local W = P.W
local ball = P.ball
local CY = P.CY
local E = P.E
local CX = P.CX
local CZ = P.CZ
local join = P.join

local MODELS: { [string]: () -> P.Model } = {}

MODELS.woody = function(): P.Model
	-- ranchera: capó y aletas redondos, lunas, panel de madera oscura y la tabla
	local wood, oak = "E7AC5C", "7C4320"
	return {
		paint = {
			B(0, 1.65, 0.12, 3.9, 1.7, 7.76, wood),
			B(0, 3.3, 1.65, 3.5, 1.8, 4.7, "F6D597"),
			E(0, 4.2, 1.45, 3.82, 1.05, 5.3, "FFF1CF"),
			-- asoma también por detrás: el portón oscuro
			B(0, 1.75, 1.25, 4.0, 0.9, 5.6, oak),
			table.unpack(P.detail({
				E(0, 2.45, -1.95, 3.86, 1.3, 3.8, "F0BF74"),
				P.arch(P.FRONT, "C98438"),
				P.arch(P.REAR, "C98438"),
			})),
		},
		trim = join(
			{
				E(0, 4.88, 1.1, 1.8, 0.4, 6.4, "1FC4D6"),
				B(0, 3.45, 1.95, 3.56, 0.9, 4.16, "26446B"),
			},
			P.detail({
				W(0, 3.25, -1.15, 3.42, 1.7, 1.05, "79CFF2"),
				-- la raya de la tabla: otro óvalo, fino y apenas más alto
				E(0, 4.89, 1.1, 0.42, 0.45, 6.44, "F4503F"),
				B(0, 1.55, -3.78, 2.2, 0.5, 0.2, "3A2012"),
				CX(4.3, 0.55, 0, 0.98, -3.88, P.CHROME),
				CZ(1, 0.6, -1.15, 0.95, 3.95, P.CHROME),
			}),
			P.eyes({ x = 0.95, y = 2.75, z = -3.66, w = 1.25, h = 1.2 }),
			P.tails(1.45, 2.3, 4.02, 0.66)
		),
		rim = "E8503F",
		spoke = "FFF1CF",
		through = true,
	}
end

MODELS.brick = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 2.4, 0, 3.8, 2.6, 6.8, "D0573A"),
			CY(0.3, 1.7, 0, 3.72, -2.1, "7A2A1C"),
			CY(0.3, 1.7, 0, 3.72, 0.1, "7A2A1C"),
			CY(0.3, 1.7, 0, 3.72, 2.3, "7A2A1C"),
		},
		trim = P.oldEyes(0.95, 2.7, -3.4, 1.4),
		rim = "FFD23B",
	})
end

MODELS.crayon = function(): P.Model
	return P.legacy({
		paint = {
			CZ(5.2, 3, 0, 2.4, 1.1, "2766E8"),
			CZ(3.2, 3.18, 0, 2.4, 1.3, "8FCBFF"),
			CZ(1.2, 2.1, 0, 2.4, -2, "2766E8"),
			CZ(1.4, 0.95, 0, 2.4, -3.2, "2766E8"),
		},
		trim = P.oldEyes(0.72, 4.05, -0.9, 1.25),
		rim = "8FCBFF",
	})
end

MODELS.banana = function(): P.Model
	return P.legacy({
		paint = {
			CZ(4.4, 2.7, 0, 2.3, 0.1, "FFD52E"),
			CZ(2.6, 2.25, 0, 2.95, -2.7, "FFD52E", nil, 30),
			CZ(2.6, 2.1, 0, 3.15, 2.8, "FFD52E", nil, -40),
			CZ(1.3, 0.85, 0, 4.25, 4.05, "7A5A1E", nil, -45),
		},
		trim = P.oldEyes(0.58, 3.8, -3.8, 1.1),
		rim = "7A5A1E",
	})
end

MODELS.sneaker = function(): P.Model
	-- suela gorda de faldón, puntera redonda, cordones, lengüeta de parabrisas y se
	-- conduce desde dentro del zapato
	local red, rubber = "EE3B47", "FFFFFF"
	return {
		paint = {
			E(0, 2.15, -0.85, 3.84, 2.4, 4.9, red),
			CY(2.3, 3.86, 0, 2.8, 1.95, red),
			table.unpack(P.detail({ P.arch(P.REAR, red, 0.82) })),
		},
		trim = join(
			{
				B(0, 1.18, 0.7, 4.04, 1.15, 6.5, rubber),
				E(0, 1.66, -2.55, 4.04, 2.1, 3.5, rubber),
				-- el borde acolchado y el hueco donde va el piloto
				E(0, 3.95, 1.95, 4.12, 1.05, 4.12, rubber),
				-- la lengüeta nace dentro del empeine
				E(0, 3.6, -0.05, 2.3, 2.7, 0.6, rubber, Vector3.new(24, 0, 0)),
			},
			P.detail({
				CY(0.12, 2.8, 0, 4.46, 1.95, "3A1420"),
				E(0, 4.2, -0.06, 1.2, 0.8, 0.5, red, Vector3.new(24, 0, 0)),
				P.arch(P.FRONT, rubber, 0.8),
				-- la raya: un óvalo que sólo asoma por los dos costados, afilado
				E(0, 2.55, 1.55, 3.98, 0.7, 4.4, "2D7BE8", Vector3.new(-17, 0, 0)),
				B(0, 3.26, -1.3, 2.2, 0.2, 0.4, rubber, Vector3.new(0, 26, 0)),
				B(0, 3.28, -1.3, 2.2, 0.2, 0.4, rubber, Vector3.new(0, -26, 0)),
				E(0, 1.5, -4.22, 2, 0.42, 0.45, "46161E"),
				CZ(0.9, 0.6, -1, 1.1, 4.1, P.CHROME),
			}),
			P.eyes({ x = 0.86, y = 3.0, z = -3.05, w = 1.15, h = 1.25, lid = red, shut = 0.24, tilt = 6 }),
			P.tails(1.05, 3.3, 3.62, 0.62)
		),
		rim = "2D7BE8",
		spoke = rubber,
		through = true,
	}
end

MODELS.soap = function(): P.Model
	-- pastilla ovalada vista desde arriba, espuma encima y una pompa que se escapa
	local bubble = ball(-0.9, 5.9, -0.9, 1.3, "BFEBFF", Enum.Material.Glass)
	bubble.t = 0.3
	return P.legacy({
		paint = {
			B(0, 2.15, 0, 3.9, 1.9, 3.4, "FF7FB4"),
			CY(1.9, 3.9, 0, 2.15, -1.7, "FF7FB4"),
			CY(1.9, 3.9, 0, 2.15, 1.7, "FF7FB4"),
		},
		trim = join({
			ball(-0.5, 3.7, 1.15, 2.6, "EAF8FF"),
			ball(0.95, 3.4, 0.2, 1.8, "D2EEFF"),
			bubble,
		}, P.oldEyes(0.9, 2.4, -3.35, 1.25)),
		tire = "3FBFB0",
	})
end

MODELS.duck = function(): P.Model
	return P.legacy({
		paint = {
			CZ(5.2, 3.6, 0, 2.5, 0.7, "FFD21F"),
			B(0, 3.75, 3.1, 2.3, 1.5, 1.7, "FFD21F", Vector3.new(-32, 0, 0)),
			ball(0, 4.75, -1.6, 3.3, "FFD21F"),
		},
		trim = join({ B(0, 4.2, -3.35, 2, 0.6, 1.3, "FF7A14") }, P.oldEyes(0.72, 5.3, -2.85, 1)),
		rim = "FF7A14",
	})
end

MODELS.toaster = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 2.75, 0, 3.9, 3.1, 6, "F2604C"),
		},
		trim = join({
			B(0, 4.9, -1.25, 3.1, 2.1, 1, "F0B85A"),
			B(0, 4.7, 1.3, 3.1, 2.1, 1, "D9953F"),
			B(2.1, 3.1, 1.6, 0.5, 0.45, 1.3, "FFF0DA"),
		}, P.oldEyes(0.95, 3.05, -3, 1.35)),
		rim = "FFF0DA",
	})
end

MODELS.burger = function(): P.Model
	return P.legacy({
		paint = {
			CY(1, 4.9, 0, 1.65, 0, "E59A3E"),
			CY(0.85, 5.1, 0, 2.5, 0, "6B341F"),
			B(0, 3.1, 0, 4.1, 0.45, 4.1, "62C636", Vector3.new(0, 45, 0)),
			ball(0, 3.35, 0, 4.7, "F0A848"),
		},
		trim = P.oldEyes(0.85, 4.35, -2.05, 1.25),
		rim = "E8453C",
	})
end

MODELS.bathtub = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 2.45, 0, 3.9, 2.6, 6.4, "35C3D8"),
			CX(4.3, 1, 0, 3.8, -3.15, GOLD),
		},
		trim = join({
			ball(0.3, 3.9, 0.9, 3.1, "F1FCFF"),
			ball(-0.9, 3.9, -1.2, 1.9, "DDF6FF"),
		}, P.oldEyes(0.95, 2.55, -3.2, 1.3)),
		rim = GOLD,
	})
end

MODELS.pizza = function(): P.Model
	-- una pizza entera rodando de canto, con la cara al frente
	return P.legacy({
		paint = {
			CZ(1.7, 6, 0, 3.7, 0, "D88A33"),
			CZ(2, 4.9, 0, 3.7, 0, "FFD03A"),
		},
		trim = join({
			CZ(2.2, 1.35, -1.25, 5, 0, "D8351F"),
			CZ(2.2, 1.2, 1.3, 2.55, 0, "D8351F"),
		}, P.oldEyes(0.82, 3.9, -1.15, 1.35)),
		rim = "DE3A26",
	}, 1.7)
end

MODELS.cactus = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 1.95, 0, 3.7, 1.7, 6, "DD6E3A"),
			CY(4.4, 2.7, 0, 4.9, 0, "34A853"),
			CY(2.9, 1.5, -1.75, 5.25, 0.1, "34A853", nil, 34),
			CY(2.9, 1.5, 1.75, 4.7, 0.1, "34A853", nil, -34),
		},
		trim = P.oldEyes(0.62, 5.3, -1.3, 1.15),
		rim = "FF6FB8",
	})
end

return MODELS
