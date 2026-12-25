--!strict
-- Los coches de rareza 3 y 4 (Épico y Legendario). Cómo se monta uno: ver CarParts.

local P = require(script.Parent.CarParts)

type Piece = P.Piece

local NEON = Enum.Material.Neon
local BLACK = "1C1530"
local GOLD = "FFC93B"
local B = P.B
local W = P.W
local ball = P.ball
local CX = P.CX
local CY = P.CY
local CZ = P.CZ
local join = P.join
local named = P.named
local cylinder = P.cylinder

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
	-- morro en punta con dientes, aleta en lo alto, cola y aletas en flecha
	return P.legacy({
		paint = {
			CZ(5.2, 3.5, 0, 2.75, 0.4, "72A9E0"),
			W(0, 3.65, -3.15, 3, 1.7, 1.9, "72A9E0"),
			W(0, 5.6, 0.5, 0.6, 3, 3.1, "4A74B4"),
			W(0, 4.5, 3.9, 0.55, 3.2, 1.9, "4A74B4"),
			W(-2.35, 2.2, 0.7, 0.4, 1.7, 2.4, "4A74B4", Vector3.new(0, 0, 90)),
			W(2.35, 2.2, 0.7, 0.4, 1.7, 2.4, "4A74B4", Vector3.new(0, 0, -90)),
		},
		trim = {
			W(-0.75, 2.3, -3.45, 0.35, 1.1, 1.25, "FFFFFF", Vector3.new(0, -90, 180)),
			W(0.75, 2.3, -3.45, 0.35, 1.1, 1.25, "FFFFFF", Vector3.new(0, 90, 180)),
			named(ball(-1.3, 3.75, -2.25, 1, BLACK), "Eye"),
			named(ball(1.3, 3.75, -2.25, 1, BLACK), "Eye"),
		},
		tire = "33486E",
	})
end

MODELS.melon = function(): P.Model
	-- dos discos por el centro: las rayas van de polo a polo, como en una sandía
	local stripes: { Piece } = {}
	for _, turn in { 42, 138 } do
		table.insert(stripes, cylinder(0.6, 5.08, 0, 3.45, 0, "1C6E2C", Vector3.new(0, turn, 0)))
	end
	return P.legacy({
		paint = join({ ball(0, 3.45, 0, 5, "6FD04A") }, stripes),
		trim = join({ CY(1.1, 0.55, 0, 6.3, 0, "7A5A24", nil, 22) }, P.oldEyes(0.85, 3.8, -2.4, 1.3)),
		rim = "FF4F63",
	})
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
	return P.legacy({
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
		}, P.oldEyes(0.72, 4.45, -1.9, 1.15, true)),
		rim = GOLD,
	})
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
