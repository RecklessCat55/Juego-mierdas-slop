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
		paint = join(
			{
				B(0, 1.65, 0.12, 3.9, 1.7, 7.76, wood),
				B(0, 3.3, 1.65, 3.5, 1.8, 4.7, "F6D597"),
				E(0, 4.2, 1.45, 3.82, 1.05, 5.3, "FFF1CF"),
				-- asoma también por detrás: el portón oscuro
				B(0, 1.75, 1.25, 4.0, 0.9, 5.6, oak),
			},
			P.detail({
				E(0, 2.45, -1.95, 3.86, 1.3, 3.8, "F0BF74"),
				P.arch(P.FRONT, "C98438"),
				P.arch(P.REAR, "C98438"),
			})
		),
		trim = join(
			P.group("crown", { E(0, 4.88, 1.1, 1.8, 0.4, 6.4, "1FC4D6") }),
			{ B(0, 3.45, 1.95, 3.56, 0.9, 4.16, "26446B") },
			P.detail({ W(0, 3.25, -1.15, 3.42, 1.7, 1.05, "79CFF2") }),
			P.group(
				"face",
				P.detail({
					B(0, 1.55, -3.78, 2.2, 0.5, 0.2, "3A2012"),
					CX(4.3, 0.55, 0, 0.98, -3.88, P.CHROME),
				})
			),
			P.group(
				"tail",
				P.detail({
					-- la rueda de repuesto con su tapa de madera, y el escape
					CZ(0.34, 1.7, 0, 2.05, 4.12, "2A2430"),
					CZ(1, 0.6, -1.15, 0.95, 3.95, P.CHROME),
				})
			),
			P.eyes({ x = 0.95, y = 2.75, z = -3.66, w = 1.25, h = 1.2 }),
			P.tails(1.45, 2.3, 4.02, 0.66)
		),
		mount = {
			roof = Vector3.new(0, 4.7, 1.3),
			rear = Vector3.new(0, 2.0, 4.0),
			flank = Vector3.new(1.95, 2.4, 0.3),
			nose = Vector3.new(0, 2.0, -3.76),
			width = 3.7,
		},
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
	local red, rubber, blue = "EE3B47", "FFFFFF", "2D7BE8"
	return {
		paint = join({
			E(0, 2.15, -0.85, 3.84, 2.4, 4.9, red),
			CY(2.3, 3.86, 0, 2.8, 1.95, red),
		}, P.detail({ P.arch(P.REAR, red, 0.82) })),
		trim = join(
			{
				B(0, 1.18, 0.7, 4.04, 1.15, 6.5, rubber),
				E(0, 1.66, -2.55, 4.04, 2.1, 3.5, rubber),
				-- el borde acolchado y el hueco donde va el piloto
				E(0, 3.95, 1.95, 4.12, 1.05, 4.12, rubber),
			},
			-- la lengüeta nace dentro del empeine
			P.group("crown", { E(0, 3.6, -0.05, 2.3, 2.7, 0.6, rubber, Vector3.new(24, 0, 0)) }),
			P.group(
				"crown",
				P.detail({
					B(0, 3.26, -1.3, 2.2, 0.2, 0.4, rubber, Vector3.new(0, 26, 0)),
					B(0, 3.28, -1.3, 2.2, 0.2, 0.4, rubber, Vector3.new(0, -26, 0)),
				})
			),
			P.detail({
				CY(0.12, 2.8, 0, 4.46, 1.95, "3A1420"),
				-- la raya: un óvalo que sólo asoma por los dos costados, afilado
				E(0, 2.3, 0.55, 4.12, 0.8, 4.6, blue, Vector3.new(-14, 0, 0)),
			}),
			P.group("face", P.detail({ E(0, 1.5, -4.22, 2, 0.42, 0.45, "46161E") })),
			P.group(
				"tail",
				P.detail({
					-- el tirador del talón
					E(0, 3.9, 4.0, 1, 1.5, 0.45, blue),
					CZ(0.9, 0.6, -1, 1.1, 4.1, P.CHROME),
				})
			),
			P.eyes({ x = 0.86, y = 3.0, z = -3.05, w = 1.15, h = 1.25 }),
			P.tails(1.05, 3.3, 3.62, 0.62)
		),
		mount = {
			roof = Vector3.new(0, 3.3, -0.8),
			rear = Vector3.new(0, 2.8, 3.85),
			flank = Vector3.new(1.95, 2.3, 0.5),
			nose = Vector3.new(0, 1.7, -4.25),
			width = 3.8,
		},
		rim = blue,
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
	-- pato de goma piloto: gafas de aviador, alas de aletas y la cola de alerón
	local yellow, wing, orange = "FFD21F", "FFB70A", "FF7A14"
	return {
		paint = join(
			{
				E(0, 2.15, 0.2, 4.1, 2.9, 7.8, yellow),
				E(0, 4.5, -1.8, 3.2, 3, 3, yellow),
			},
			P.group("side", {
				E(-2.35, 2.75, 1.8, 1.25, 1.7, 3.8, wing, Vector3.new(-14, 0, 0)),
				E(2.35, 2.75, 1.8, 1.25, 1.7, 3.8, wing, Vector3.new(-14, 0, 0)),
			}),
			P.group("tail", { E(0, 3.85, 3.85, 3.2, 0.65, 2.2, wing, Vector3.new(-36, 0, 0)) })
		),
		trim = join(
			P.group("face", { E(0, 3.85, -3.45, 2.1, 0.75, 1.8, orange) }),
			-- las patas hacen de aletas delanteras
			P.detail({ P.arch(P.FRONT, orange, 0.9), E(0, 3.6, 0.95, 1.9, 0.7, 1.9, "E8333F") }),
			P.group(
				"crown",
				P.detail({
					CY(0.34, 2.75, 0, 5.45, -1.8, "6B3A1E", nil, 0, -8),
					CZ(0.5, 1.15, -0.66, 5.62, -2.82, "2A4A6E", Enum.Material.Glass),
					CZ(0.5, 1.15, 0.66, 5.62, -2.82, "2A4A6E", Enum.Material.Glass),
				})
			),
			P.group("tail", P.detail({ CZ(1, 0.6, -0.95, 1.45, 3.45, P.CHROME) })),
			P.eyes({ x = 0.66, y = 4.7, z = -3.12, w = 0.9, h = 1.05 }),
			P.tails(1.05, 2.6, 3.45, 0.62)
		),
		mount = {
			roof = Vector3.new(0, 5.45, -1.8),
			rear = Vector3.new(0, 2.6, 3.6),
			flank = Vector3.new(2.0, 2.4, 0.9),
			nose = Vector3.new(0, 3.85, -3.3),
			width = 3.4,
		},
		rim = orange,
		spoke = "FFFFFF",
	}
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
	-- por capas: pan de chasis, lechuga de aletas, carne, queso que asoma por las
	-- cuatro esquinas, pan con sésamo de techo y dos patatas de escape. La cara va
	-- en la carne: así el pan de arriba se puede cambiar de coche
	local bun, green, seed = "F2A23C", "5CCB2E", "FFF3CF"
	return {
		paint = join({
			E(0, 1.55, 0.1, 4.3, 1.9, 7.8, "E08E30"),
			E(0, 2.6, 0.05, 4.5, 1.15, 6.8, "6B2E18"),
			P.arch(P.FRONT, green, 0.85),
			P.arch(P.REAR, green, 0.85),
		}, P.group("crown", { E(0, 3.95, 0.35, 4.4, 2.9, 5.6, bun) })),
		trim = join(
			{ B(0, 3.1, 0.1, 3.95, 0.24, 3.95, "FFD21F", Vector3.new(0, 45, 0)) },
			P.group(
				"crown",
				P.detail({
					E(0.1, 5.43, 0.25, 0.46, 0.28, 0.8, seed, Vector3.new(0, 25, 0)),
					E(-1.15, 5.1, 1, 0.46, 0.28, 0.8, seed, Vector3.new(0, -30, 24)),
					E(1.2, 5.07, 0.75, 0.46, 0.28, 0.8, seed, Vector3.new(0, 40, -24)),
				})
			),
			P.group("face", P.detail({ E(0, 2.7, -3.32, 1.7, 0.44, 0.45, "2A0806") })),
			P.group(
				"tail",
				P.detail({
					B(-0.85, 1.6, 3.95, 0.5, 0.5, 1.7, "FFCB2E", Vector3.new(-12, -8, 0)),
					B(0.85, 1.6, 3.95, 0.5, 0.5, 1.7, "FFCB2E", Vector3.new(-12, 8, 0)),
				})
			),
			P.eyes({ x = 0.86, y = 3.6, z = -2.95, w = 1.15, h = 1.2, lid = bun, shut = 0.22, tilt = -10 }),
			P.tails(1.1, 3.6, 2.85, 0.62)
		),
		mount = {
			roof = Vector3.new(0, 3.2, 0.3),
			rear = Vector3.new(0, 2.2, 3.5),
			flank = Vector3.new(2.15, 2.6, 0),
			nose = Vector3.new(0, 2.6, -3.35),
			width = 4.1,
		},
		rim = "4A2414",
		spoke = seed,
		through = true,
	}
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
