--!strict
-- Los coches de rareza 3 y 4 (Épico y Legendario). Cómo se monta uno: ver CarParts.

local P = require(script.Parent.CarParts)

type Piece = P.Piece

local NEON = Enum.Material.Neon
local GOLD = "FFC93B"
local B = P.B
local W = P.W
local ball = P.ball
local CX = P.CX
local CY = P.CY
local CZ = P.CZ
local join = P.join
local E = P.E
local named = P.named

--- Orejas triangulares vistas de frente.
local function ears(half: number, y: number, z: number, w: number, h: number, t: number, color: string): { Piece }
	return {
		W(-half, y, z, t, h, w, color, Vector3.new(0, -90, 0)),
		W(half, y, z, t, h, w, color, Vector3.new(0, 90, 0)),
	}
end

local MODELS: { [string]: () -> P.Model } = {}

MODELS.cat = function(): P.Model
	return P.legacy({
		paint = join({ B(0, 2.9, -0.2, 4, 3.2, 5.6, "FF962E") }, ears(1.25, 5.15, -2.4, 1.5, 1.5, 0.8, "FF962E")),
		-- una sola varilla atraviesa el morro y hace los bigotes de los dos lados
		trim = join({ B(0, 2.45, -3.1, 5.4, 0.16, 0.16, "FFF4E6") }, P.oldEyes(0.95, 3.45, -2.95, 1.45)),
		rim = "FFF0DA",
	})
end

MODELS.shark = function(): P.Model
	-- morro en punta, panza blanca, dientes de parachoques, branquias, la aleta del
	-- lomo de alerón y las pectorales de aletas
	local blue, dark = "3F8FDB", "22609F"
	local function tooth(x: number, y: number, side: number): Piece
		return W(x, y, -3.99, 0.3, 0.62, 0.62, "FFFFFF", Vector3.new(0, side * 90, if y > 2 then 180 else 0))
	end
	return {
		paint = join(
			{
				E(0, 2.55, 0.2, 3.9, 2.9, 7.6, blue),
				E(0, 1.95, -0.1, 3.75, 1.9, 7.35, "F4F8FF"),
				W(0, 2.95, -3.55, 2.1, 1, 1.9, blue),
			},
			P.group("crown", { W(0, 4.65, 0.95, 0.5, 1.9, 2.4, dark) }),
			P.group("tail", { W(0, 4.05, 3.9, 0.45, 3.1, 1.5, dark, Vector3.new(24, 0, 0)) }),
			P.group("side", {
				E(-2.45, 2.75, 2.2, 1.6, 0.6, 3.4, dark, Vector3.new(-12, -16, 16)),
				E(2.45, 2.75, 2.2, 1.6, 0.6, 3.4, dark, Vector3.new(-12, 16, -16)),
			}),
			P.detail({ P.arch(P.FRONT, blue, 0.82) })
		),
		trim = join(
			P.group("face", { P.named(E(0, 1.95, -3.35, 2.5, 0.95, 1.3, "6E0F2A"), "Mouth") }),
			P.group(
				"face",
				P.detail({
					tooth(-0.7, 2.14, -1),
					tooth(0.7, 2.14, 1),
					tooth(-0.3, 1.74, -1),
					tooth(0.3, 1.74, 1),
				})
			),
			P.detail({
				-- cada branquia atraviesa y sale por los dos costados
				B(0, 2.6, -1.25, 3.74, 0.95, 0.14, dark, Vector3.new(18, 0, 0)),
				B(0, 2.6, -0.7, 3.86, 0.95, 0.14, dark, Vector3.new(18, 0, 0)),
				W(0, 4.2, -0.5, 1.9, 0.85, 0.9, "A8ECFF"),
			}),
			P.group(
				"tail",
				P.detail({
					CZ(1.3, 0.62, -0.75, 1.55, 3.75, P.CHROME),
					CZ(1.3, 0.62, 0.75, 1.55, 3.75, P.CHROME),
				})
			),
			P.eyes({ x = 1.1, y = 3.3, z = -2.62, w = 0.95, h = 0.95, brow = dark, tilt = 20, beady = true }),
			P.tails(1.05, 2.85, 3.42, 0.6)
		),
		mount = {
			roof = Vector3.new(0, 3.85, 0.9),
			rear = Vector3.new(0, 2.6, 3.8),
			flank = Vector3.new(1.95, 2.5, 0.6),
			nose = Vector3.new(0, 2.3, -3.9),
			width = 3.7,
		},
		rim = "F4F8FF",
		spoke = dark,
	}
end

MODELS.melon = function(): P.Model
	-- media sandía: cáscara a rayas de casco, el corte rojo arriba con el asiento
	-- hundido en la pulpa, una tajada de cresta y el rabito de cola
	local rind, deep, flesh = "57BF38", "166B2A", "FF4156"
	--- una raya de polo a polo: un óvalo fino girado, apenas mayor que el casco
	local function stripe(turn: number): Piece
		local a = math.rad(turn)
		local reach = 2 / math.sqrt((math.sin(a) / 2.25) ^ 2 + (math.cos(a) / 1.45) ^ 2)
		return E(0, 2.4, 0.1, 0.8, reach + 0.14, 7.78, deep, Vector3.new(0, 0, turn))
	end
	return {
		paint = join(
			{
				E(0, 2.4, 0.1, 4.5, 2.9, 7.7, rind),
				E(0, 2.92, 0.1, 4.82, 0.62, 8, deep),
				E(0, 3.2, 0.1, 4.68, 0.72, 7.86, "EFFFD6"),
				E(0, 3.45, 0.1, 4.28, 1, 7.3, flesh),
			},
			P.detail({
				stripe(68),
				stripe(-68),
				P.fender(P.FRONT, -1, deep),
				P.fender(P.FRONT, 1, deep),
				P.fender(P.REAR, -1, deep, 0.92),
				P.fender(P.REAR, 1, deep, 0.92),
			})
		),
		trim = join(
			-- la tajada: verde debajo, roja encima y pepitas que salen por las dos caras
			P.group("crown", {
				E(0, 4.6, -0.7, 0.42, 2.5, 2.9, deep),
				E(0, 4.82, -0.7, 0.54, 2.2, 2.45, flesh),
			}),
			P.group(
				"crown",
				P.detail({
					CX(0.66, 0.3, 0, 5.3, -0.95, "1C0F10"),
				})
			),
			P.detail({ E(0, 4.2, 1.55, 2.3, 1.7, 0.7, "5A3522", Vector3.new(14, 0, 0)) }),
			P.group("face", P.detail({ E(0, 1.5, -2.9, 1.9, 0.55, 0.6, "4A0F16") })),
			P.group(
				"tail",
				P.detail({
					CY(1.5, 0.45, 0, 4.0, 3.5, "8A6A2A", nil, 0, 34),
					CZ(1.5, 0.62, -0.8, 1.4, 3.25, P.CHROME),
					CZ(1.5, 0.62, 0.8, 1.4, 3.25, P.CHROME),
				})
			),
			P.eyes({ x = 0.9, y = 2.52, z = -3.68, w = 1.15, h = 1.15, lid = rind, shut = 0.2, tilt = -8 }),
			P.tails(1.25, 2.4, 3.42, 0.62)
		),
		mount = {
			roof = Vector3.new(0, 3.85, -0.6),
			rear = Vector3.new(0, 2.6, 3.8),
			flank = Vector3.new(2.25, 2.5, 0),
			nose = Vector3.new(0, 2.2, -3.75),
			width = 4.3,
		},
		tire = "14481F",
		rim = flesh,
		spoke = "EFFFD6",
	}
end

MODELS.robot = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 2.3, 0, 3.6, 2.2, 5.8, "7F9AC2"),
			B(0, 4.7, -0.8, 3.4, 2.5, 3, "D3E2F5"),
			CX(4.3, 1.1, 0, 4.7, -0.8, "FF5A5F"),
			CY(0.7, 0.35, 0, 6.2, -0.8, "4F5F7E"),
		},
		trim = {
			ball(0, 6.75, -0.8, 0.95, "FF4F5E", NEON),
			named(B(-0.78, 5.1, -2.32, 0.95, 0.95, 0.2, "43EFFF", nil, NEON), "Eye"),
			named(B(0.78, 5.1, -2.32, 0.95, 0.95, 0.2, "43EFFF", nil, NEON), "Eye"),
			B(0, 4.05, -2.32, 1.9, 0.45, 0.2, "33264F"),
		},
		rim = "43EFFF",
	})
end

MODELS.piano = function(): P.Model
	-- las teclas hacen de sonrisa: no le hacen falta ojos
	local keys: { Piece } = { named(B(0, 2.55, -3.2, 3.7, 0.4, 1.4, "FFFFFF"), "Mouth") }
	for _, x in { -0.95, -0.3, 0.95 } do
		table.insert(keys, B(x, 2.85, -2.95, 0.4, 0.3, 0.9, "0E0A18"))
	end
	return P.legacy({
		paint = {
			B(0, 2.35, 0.45, 3.9, 2.3, 6.2, "3A2D52"),
			B(-0.2, 4.45, 0.9, 4.1, 0.3, 5, "3A2D52", Vector3.new(0, 0, 28)),
		},
		trim = join(keys, {
			CY(1.75, 0.25, 1.35, 4.35, 0.9, GOLD),
			B(0, 1.6, -2.75, 3, 0.3, 0.15, GOLD),
		}),
		rim = GOLD,
	})
end

MODELS.frog = function(): P.Model
	return P.legacy({
		paint = {
			B(0, 2.5, 0, 4, 2.6, 5.6, "55C233"),
			ball(-1.15, 4.1, -1.8, 2, "55C233"),
			ball(1.15, 4.1, -1.8, 2, "55C233"),
		},
		trim = join({ B(0, 2.25, -2.85, 3.1, 0.4, 0.2, "C2245F") }, P.oldEyes(1.15, 4.4, -2.55, 1.35)),
		rim = "FF8FBC",
	})
end

MODELS.dino = function(): P.Model
	local plates: { Piece } = {}
	for i, z in { -0.4, 1.1, 2.6 } do
		table.insert(plates, B(0, 4.3, z, 0.55, 1.75 - i * 0.15, 1.75 - i * 0.15, "FF9020", Vector3.new(45, 0, 0)))
	end
	return P.legacy({
		paint = {
			B(0, 2.7, 0.5, 3.6, 2.4, 5, "3DAA48"),
			B(0, 1.9, 0.5, 3.68, 0.75, 4.4, "C8F06E"),
			B(0, 4.2, -1.7, 2.4, 2.4, 1.8, "3DAA48"),
			B(0, 5.6, -2.4, 3.3, 2.3, 2.9, "3DAA48"),
			W(0, 2.8, 4, 2.2, 1.9, 2.2, "3DAA48", Vector3.new(0, 180, 0)),
			B(-2, 3, -1.5, 0.55, 0.55, 1.5, "3DAA48", Vector3.new(-18, 0, 0)),
			B(2, 3, -1.5, 0.55, 0.55, 1.5, "3DAA48", Vector3.new(-18, 0, 0)),
		},
		trim = join(plates, { B(0, 4.6, -3.8, 2.7, 0.4, 0.25, "FFFFFF") }, P.oldEyes(0.85, 6, -3.8, 1.3, true)),
		rim = GOLD,
	})
end

MODELS.unicorn = function(): P.Model
	-- cabeza de caballo, cuerno largo hacia delante y la crin arcoíris de punta a cola
	return P.legacy({
		paint = join({
			B(0, 2.6, 0.7, 3.4, 2.2, 5, "FFFFFF"),
			B(0, 3.9, -1.55, 2, 2.4, 1.7, "FFFFFF", Vector3.new(-24, 0, 0)),
			B(0, 5, -2.5, 2.7, 2.1, 2.2, "FFFFFF"),
		}, ears(1.05, 6.4, -1.9, 0.8, 0.95, 0.5, "FFFFFF")),
		trim = join({
			B(0, 4.45, -3.95, 2.1, 1.35, 1.3, "FFB6D9"),
			CY(1.7, 0.85, 0, 6.2, -3.75, GOLD, nil, 0, -65),
			CY(1.4, 0.5, 0, 6.8, -5, "FFE88A", NEON, 0, -65),
			B(0, 6.3, -1.95, 1.5, 0.8, 1.6, "FF4F9E"),
			B(0, 5.45, -0.95, 1.7, 1.6, 1.2, "FF9A2E", Vector3.new(-24, 0, 0)),
			B(0, 4.35, -0.4, 1.75, 1.6, 1.2, "FFE03B", Vector3.new(-24, 0, 0)),
			B(0, 3.95, 0.95, 1.7, 0.65, 1.5, "3FD3FF"),
			B(0, 3.95, 2.45, 1.7, 0.65, 1.5, "9A6BFF"),
			B(0, 3.3, 3.75, 1.5, 2.4, 1.1, "FF4F9E", Vector3.new(-32, 0, 0)),
		}, P.oldEyes(0.82, 5.2, -3.55, 1.15)),
		rim = "FF8FD0",
	})
end

MODELS.toilet = function(): P.Model
	return P.legacy({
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
		}, P.oldEyes(0.9, 3.05, -2.75, 1.25, true)),
		rim = GOLD,
	})
end

MODELS.icecream = function(): P.Model
	local sprinkles: { Piece } = {}
	for _, spot in
		{
			{ at = Vector3.new(-1.4, 4.85, -0.7), color = "45D6FF" },
			{ at = Vector3.new(1.5, 4.4, -0.5), color = "FFE14C" },
			{ at = Vector3.new(0.65, 6.05, -0.95), color = "9A6BFF" },
		}
	do
		local at = spot.at
		table.insert(sprinkles, B(at.X, at.Y, at.Z, 0.3, 0.75, 0.3, spot.color, Vector3.new(0, 0, 35), NEON))
	end
	return P.legacy({
		paint = {
			B(0, 1.6, 0, 3.6, 1.1, 6.6, "8A5CE0"),
			CY(0.65, 1.9, 0, 2.35, 0, "E5A04C"),
			CY(0.65, 2.9, 0, 2.95, 0, "E5A04C"),
			ball(0, 4.2, 0, 3.5, "FF6FA8"),
			ball(0, 5.6, 0.1, 2.5, "FFF1C4"),
		},
		trim = join({
			CY(0.4, 3.9, 0, 3.4, 0, "B9722C"),
			ball(0, 6.75, 0, 1, "E31B3C"),
			B(1.25, 6.1, 0.6, 0.4, 2, 0.9, "E5A04C", Vector3.new(0, 0, -34)),
		}, sprinkles, P.oldEyes(0.75, 4.4, -1.65, 1.15, true)),
		rim = "FFE14C",
	})
end

MODELS.rocket = function(): P.Model
	-- cohete tumbado: morro rojo, ojo de buey, cuatro aletas en aspa, dos
	-- propulsores sobre las ruedas de atrás y la llama
	local white, red = "F4F7FF", "F0343F"
	--- aleta a `turn` grados de la vertical, hacia fuera del fuselaje
	local function fin(turn: number): Piece
		local a = math.rad(turn)
		local x, y = math.sin(a) * 2.35, 2.9 + math.cos(a) * 2.35
		return W(x, y, 2.45, 0.5, 2.1, 2.6, red, Vector3.new(0, 0, -turn))
	end
	return {
		paint = join(
			{
				CZ(5, 3.4, 0, 2.9, 0.1, white),
				E(0, 2.9, -2.4, 3.38, 3.38, 4.2, red),
			},
			P.group("crown", { fin(42), fin(-42) }),
			P.group("tail", { CZ(3, 1.25, -2.35, 2.95, 1.6, white), CZ(3, 1.25, 2.35, 2.95, 1.6, white) }),
			P.group(
				"tail",
				P.detail({
					fin(132),
					fin(-132),
					E(-2.35, 2.95, 0.1, 1.24, 1.24, 1.7, red),
					E(2.35, 2.95, 0.1, 1.24, 1.24, 1.7, red),
				})
			),
			P.detail({ CZ(0.55, 3.56, 0, 2.9, 1.9, red), P.arch(P.FRONT, red) })
		),
		trim = join(
			-- los dos ojos de buey, uno por costado, de una sola pasada
			P.detail({
				CX(3.56, 1.9, 0, 3.05, 0.05, GOLD),
				CX(3.68, 1.35, 0, 3.05, 0.05, "55D6FF", Enum.Material.Glass),
			}),
			P.group(
				"tail",
				P.detail({
					CZ(0.85, 2.3, 0, 2.9, 3, "46557A"),
					CZ(1.1, 1.65, 0, 2.9, 3.9, "FF8A14", NEON),
					CZ(0.9, 0.9, 0, 2.9, 4.7, "FFE14C", NEON),
				})
			),
			P.group("face", P.detail({ E(0, 2.1, -4.12, 1.35, 0.4, 0.6, "3A0A14") })),
			P.eyes({ x = 0.78, y = 3.4, z = -4.15, w = 1.1, h = 1.2, lid = red, shut = 0.2, tilt = 8 }),
			-- los pilotos van en la culata de los propulsores
			P.tails(2.35, 2.95, 3.18, 0.85)
		),
		mount = {
			roof = Vector3.new(0, 4.55, 1.4),
			rear = Vector3.new(0, 2.9, 2.6),
			flank = Vector3.new(1.7, 2.9, 0),
			nose = Vector3.new(0, 2.6, -4.3),
			width = 3.4,
		},
		tire = "1F2746",
		rim = GOLD,
		spoke = red,
	}
end

MODELS.penguin = function(): P.Model
	return P.legacy({
		paint = {
			CY(3.2, 3.9, 0, 3.05, 0.4, "282A55"),
			ball(0, 4.55, 0.4, 3.6, "282A55"),
			B(-2.2, 3.05, 0.4, 0.5, 2.5, 1.7, "282A55", Vector3.new(0, 0, -20)),
			B(2.2, 3.05, 0.4, 0.5, 2.5, 1.7, "282A55", Vector3.new(0, 0, 20)),
		},
		trim = join({
			B(0, 1.35, 0, 3.8, 0.8, 6.6, "A8E4FF", nil, Enum.Material.Ice),
			CY(2.7, 3, 0, 2.9, -0.5, "FFFFFF"),
			ball(0, 4.6, -0.45, 2.7, "FFFFFF"),
			B(0, 4.15, -1.95, 1.3, 0.55, 1.1, "FF9414"),
			B(-1.05, 1.85, -2.2, 1.4, 0.45, 1.5, "FF9414"),
			B(1.05, 1.85, -2.2, 1.4, 0.45, 1.5, "FF9414"),
			CY(0.6, 4.1, 0, 3.55, 0.4, "F4404F"),
			B(1.35, 2.75, -1.85, 0.85, 1.6, 0.3, "F4404F"),
			CY(0.65, 2.5, 0, 6.3, 0.4, "F4404F"),
			ball(0, 6.8, 0.4, 0.95, "FFFFFF"),
		}, P.oldEyes(0.64, 5.05, -1.55, 0.95)),
		rim = "54E6FF",
	})
end

return MODELS
