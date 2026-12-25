--!strict
-- Los coches de rareza 1 y 2 (Común y Raro). Cómo se monta uno: ver CarParts.

local P = require(script.Parent.CarParts)

type Piece = P.Piece

local GOLD = "FFC93B"
local B = P.B
local W = P.W
local ball = P.ball
local CX = P.CX
local CY = P.CY
local CZ = P.CZ
local join = P.join

local MODELS: { [string]: () -> P.Model } = {}

MODELS.woody = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 2.05, 0, 3.7, 1.9, 7, "D29A5C"),
			B(0, 3.7, 1.1, 3.1, 1.5, 3.4, "EDC388"),
			B(0, 2.1, 0.2, 3.78, 0.3, 6.6, "9C6834"),
		},
		trim = join({ CY(1.3, 1.6, 0, 5.05, 1.1, "E8503F") }, P.oldEyes(0.9, 2.45, -3.45, 1.3)),
		rim = "E8503F",
	})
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
	-- puntera y suela blancas, cordones en aspa y bota alta: no se tiñen
	return P.legacy({
		paint = {
			B(0, 3.05, 2.1, 3.7, 2.5, 3.2, "F4454F"),
			W(0, 2.7, -0.75, 3.7, 1.8, 2.5, "F4454F"),
		},
		trim = join({
			B(0, 1.35, 1, 4.3, 0.9, 6, "FFFFFF"),
			CY(1.3, 4.3, 0, 1.55, -2, "FFFFFF"),
			B(0, 2.88, -0.55, 2.9, 0.22, 0.5, "FFFFFF", Vector3.new(-36, 38, 0)),
			B(0, 2.88, -0.55, 2.9, 0.22, 0.5, "FFFFFF", Vector3.new(-36, -38, 0)),
		}, P.oldEyes(0.95, 2.75, -3.45, 1.2)),
		tire = "2D6FD0",
	})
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
