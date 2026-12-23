--!strict
--[[
	Convierte la descripción de una especie en piezas. Estilo «cubito adorable»:
	cabeza grande, ojos grandes, colores planos. El frente mira a -Z.
	Las mutaciones repintan el mismo modelo: 54 especies × 7 acabados sin un solo
	modelo extra.
]]

local Make = require(script.Parent.Parent.Kit.Make)
local Species = require(script.Parent.Parent.Species)

type Piece = Make.Piece
type Look = Species.Look

local AnimalArt = {}

local NEON = Enum.Material.Neon
local BLACK = Color3.fromHex("231C33")
local WHITE = Color3.fromHex("FFFFFF")

local cache: { [string]: { Piece } } = {}

--- Altura aproximada (para colocar el cartel encima)
function AnimalArt.height(species: Species.Species): number
	local look = species.look
	return (4.6 + ((look.neck or 1) - 1) * 1.7 + ((look.legs or 1) - 1) * 1.1) * (look.size or 1)
end

local function build(look: Look): { Piece }
	local main, belly, accent = Color3.fromHex(look.main), Color3.fromHex(look.belly), Color3.fromHex(look.accent)
	local list: { Piece } = {}
	local function add(piece: Piece)
		table.insert(list, piece)
	end
	local function box(
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3,
		turn: Vector3?,
		material: Enum.Material?,
		name: string?
	)
		table.insert(list, {
			z = Vector3.new(sx, sy, sz),
			p = Vector3.new(x, y, z),
			c = color,
			r = turn,
			m = material,
			n = name,
		})
	end
	--- la misma pieza a izquierda y derecha
	local function pair(
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3,
		turn: Vector3?,
		material: Enum.Material?,
		name: string?
	)
		box(-x, y, z, sx, sy, sz, color, turn, material, if name then name .. "L" else nil)
		local mirror = if turn then Vector3.new(turn.X, -turn.Y, -turn.Z) else nil
		box(x, y, z, sx, sy, sz, color, mirror, material, if name then name .. "R" else nil)
	end
	local function eyes(x: number, y: number, z: number, big: number)
		pair(x, y, z, 0.55 * big, 0.85 * big, 0.2, BLACK)
		pair(x - 0.1 * big, y + 0.2 * big, z - 0.08, 0.22 * big, 0.28 * big, 0.12, WHITE)
	end

	local extra = look.extra
	local legs = 1 * (look.legs or 1)
	local neck = ((look.neck or 1) - 1) * 1.7
	-- centro y frente de la cabeza: los adornos se cuelgan de aquí
	local headY, headZ, headTop, face = 0, 0, 0, 0

	if look.body == "quad" then
		pair(0.8, legs / 2, -1.05, 0.8, legs, 0.8, main)
		pair(0.8, legs / 2, 1.05, 0.8, legs, 0.8, main)
		box(0, legs + 1.05, 0.1, 2.6, 2.1, 3.4, main)
		box(0, legs + 0.35, 0.1, 2.2, 0.9, 3.0, belly)
		if neck > 0 then
			box(0, legs + 1.6 + neck / 2, -1.35, 1.1, neck + 1.4, 1.1, main)
		end
		headY, headZ = legs + 2.45 + neck, -1.75 - (if neck > 0 then 0.3 else 0)
		box(0, headY, headZ, 2.8, 2.4, 2.3, main)
		headTop, face = headY + 1.2, headZ - 1.15
		if look.pattern == "patch" then
			box(-1.1, legs + 1.5, 0.7, 0.8, 1.0, 1.3, accent)
			box(1.1, legs + 1.0, -0.4, 0.8, 1.1, 1.0, accent)
			box(0.9, headY + 0.65, headZ + 0.1, 1.1, 1.2, 1.5, accent)
		elseif look.pattern == "stripes" then
			for i = -1, 1 do
				box(0, legs + 1.35, i * 0.95 + 0.2, 2.7, 1.55, 0.35, accent)
			end
			box(0, headTop - 0.2, headZ + 0.1, 1.9, 0.5, 0.35, accent)
		elseif look.pattern == "spots" then
			pair(1.2, legs + 1.5, 0.8, 0.3, 0.7, 0.8, accent)
			pair(1.2, legs + 0.9, -0.5, 0.3, 0.7, 0.7, accent)
			box(0, legs + 2.0, 0.2, 0.9, 0.3, 0.9, accent)
			if neck > 0 then
				box(0, legs + 1.6 + neck * 0.6, -1.35, 1.2, 0.6, 1.2, accent)
			end
		end
	elseif look.body == "bird" then
		local leg = 0.7 * (look.legs or 1)
		pair(0.55, leg / 2, 0, 0.28, leg, 0.28, accent)
		pair(0.55, 0.1, -0.25, 0.7, 0.2, 0.9, accent)
		box(0, leg + 1.2, 0.2, 2.4, 2.3, 2.7, main)
		box(0, leg + 0.95, -1.05, 1.9, 1.6, 0.4, belly)
		pair(1.35, leg + 1.3, 0.35, 0.4, 1.5, 1.9, main:Lerp(accent, 0.25), Vector3.new(0, 0, -8), nil, "Wing")
		box(0, leg + 1.7, 1.75, 1.4, 0.5, 1.0, main:Lerp(accent, 0.25), Vector3.new(24, 0, 0))
		if neck > 0 then
			box(0, leg + 2.2 + neck / 2, -0.8, 0.9, neck + 0.6, 0.9, main)
		end
		headY, headZ = leg + 2.75 + neck, -0.75 - (if neck > 0 then 0.25 else 0)
		box(0, headY, headZ, 2.1, 1.9, 1.9, main)
		headTop, face = headY + 0.95, headZ - 0.95
	elseif look.body == "blob" then
		box(0, 0.8, 0, 3.4, 1.6, 3.2, main)
		box(0, 2.0, -0.1, 2.7, 1.5, 2.5, main)
		box(0, 0.75, -1.5, 2.2, 1.0, 0.5, belly)
		headY, headZ = 2.0, -0.1
		headTop, face = 2.75, -1.35
	elseif look.body == "crab" then
		for i = -1, 1 do
			pair(1.9, 0.5, i * 0.75, 0.9, 0.3, 0.3, accent, Vector3.new(0, i * 14, 32))
		end
		box(0, 1.35, 0, 3.4, 1.6, 2.4, main)
		box(0, 0.9, -1.05, 2.4, 0.7, 0.5, belly)
		pair(2.15, 1.6, -1.3, 0.5, 0.5, 1.2, accent)
		pair(2.2, 2.1, -2.1, 1.2, 1.5, 0.8, main, nil, nil, "Claw")
		headY, headZ = 1.9, 0
		headTop, face = 2.15, -1.2
	elseif look.body == "turtle" then
		pair(1.25, 0.45, -1.0, 0.9, 0.9, 0.9, main)
		pair(1.25, 0.45, 1.2, 0.9, 0.9, 0.9, main)
		box(0, 1.05, 0.1, 3.0, 0.7, 3.6, belly)
		box(0, 1.95, 0.1, 3.3, 1.3, 3.8, accent)
		box(0, 2.85, 0.1, 2.3, 0.8, 2.7, accent:Lerp(WHITE, 0.18))
		headY, headZ = 1.9, -2.6
		box(0, headY, headZ, 1.9, 1.7, 1.6, main)
		headTop, face = headY + 0.85, headZ - 0.8
	elseif look.body == "fish" then
		box(0, 1.5, 0, 2.8, 2.4, 4.0, main)
		box(0, 0.75, -0.2, 2.4, 1.0, 3.8, belly)
		box(0, 1.6, 2.5, 1.5, 1.4, 1.4, main)
		pair(0.9, 1.8, 3.5, 1.7, 0.35, 1.1, accent, Vector3.new(0, 28, 0))
		pair(1.8, 0.8, -0.3, 1.4, 0.3, 1.0, accent, Vector3.new(0, 20, 24), nil, "Wing")
		headY, headZ = 1.7, -1.0
		headTop, face = 2.7, -2.0
	else -- lizard
		pair(1.15, 0.45, -1.1, 0.8, 0.9, 0.8, main)
		pair(1.15, 0.45, 1.2, 0.8, 0.9, 0.8, main)
		box(0, 1.35, 0.1, 2.2, 1.5, 3.8, main)
		box(0, 0.8, 0.1, 1.8, 0.6, 3.6, belly)
		box(0, 1.25, 2.6, 1.4, 1.0, 1.6, main)
		box(0, 1.15, 3.9, 0.8, 0.6, 1.5, accent)
		headY, headZ = 2.1, -2.2
		box(0, headY, headZ, 2.3, 1.7, 2.0, main)
		headTop, face = headY + 0.85, headZ - 1.0
		for i = 0, 2 do
			box(0, 2.3, -0.7 + i * 1.1, 0.4, 0.6, 0.6, accent, Vector3.new(45, 0, 0))
		end
	end

	-- ojos
	if extra == "frogeyes" then
		pair(0.8, headTop + 0.3, headZ - 0.5, 1.0, 1.0, 1.0, main)
		eyes(0.8, headTop + 0.35, headZ - 1.05, 1)
	elseif look.body == "crab" then
		pair(0.65, headTop + 0.4, face + 0.3, 0.25, 0.9, 0.25, main)
		eyes(0.65, headTop + 0.95, face + 0.2, 0.95)
	elseif look.body == "bird" then
		eyes(0.62, headY + 0.15, face - 0.03, 0.95)
	elseif look.body == "fish" then
		eyes(0.95, headY + 0.35, face - 0.03, 0.9)
	else
		eyes(0.78, headY + 0.2, face - 0.03, 1)
	end

	-- hocico
	local snout = look.snout or "none"
	if snout == "short" then
		box(0, headY - 0.55, face - 0.2, 1.2, 0.8, 0.5, belly)
		box(0, headY - 0.32, face - 0.5, 0.5, 0.35, 0.2, if belly == main then accent else BLACK)
	elseif snout == "long" then
		box(0, headY - 0.5, face - 0.45, 1.6, 1.1, 1.0, belly)
		pair(0.32, headY - 0.35, face - 0.98, 0.28, 0.34, 0.12, accent:Lerp(BLACK, 0.4))
	elseif snout == "beak" then
		box(0, headY - 0.3, face - 0.4, 0.75, 0.55, 0.9, Color3.fromHex("FFA52E"))
	elseif snout == "duck" then
		box(0, headY - 0.35, face - 0.5, 1.3, 0.4, 1.2, Color3.fromHex("FFA52E"))
	elseif snout == "trunk" then
		box(0, headY - 0.7, face - 0.4, 0.9, 1.4, 0.9, main)
		box(0, headY - 1.8, face - 0.75, 0.75, 1.3, 0.75, main, Vector3.new(-18, 0, 0))
	end

	-- orejas
	local ears = look.ears or "none"
	if ears == "round" then
		pair(1.1, headTop + 0.25, headZ + 0.1, 0.9, 0.9, 0.45, main)
		pair(1.1, headTop + 0.22, headZ - 0.12, 0.5, 0.5, 0.2, belly)
	elseif ears == "long" then
		pair(0.65, headTop + 1.05, headZ + 0.2, 0.75, 2.3, 0.45, main, Vector3.new(0, 0, 8))
		pair(0.65, headTop + 1.05, headZ - 0.04, 0.4, 1.7, 0.15, accent, Vector3.new(0, 0, 8))
	elseif ears == "point" then
		pair(0.95, headTop + 0.35, headZ + 0.1, 0.8, 0.95, 0.5, main, Vector3.new(0, 0, 14))
		pair(0.95, headTop + 0.3, headZ - 0.16, 0.42, 0.55, 0.15, accent, Vector3.new(0, 0, 14))
	elseif ears == "flop" then
		pair(1.6, headY + 0.35, headZ + 0.15, 0.4, 1.5, 0.9, if look.pattern then accent else main:Lerp(accent, 0.35))
	end

	-- cola (sólo cuadrúpedos)
	if look.body == "quad" then
		local back, high = 1.9, legs + 1.6
		if look.tail == "puff" then
			box(0, high, back, 0.9, 0.9, 0.7, belly)
		elseif look.tail == "long" then
			box(0, high + 0.2, back + 0.5, 0.35, 0.35, 1.4, main, Vector3.new(28, 0, 0))
			box(0, high + 0.85, back + 1.15, 0.55, 0.55, 0.6, accent, Vector3.new(28, 0, 0))
		elseif look.tail == "curl" then
			box(0, high, back + 0.1, 0.4, 0.8, 0.4, accent)
			box(0.25, high + 0.35, back + 0.35, 0.7, 0.35, 0.35, accent)
		elseif look.tail == "bushy" then
			box(0, high + 0.5, back + 0.6, 1.1, 1.2, 1.7, main, Vector3.new(40, 0, 0))
			box(0, high + 1.35, back + 1.25, 0.9, 1.0, 0.9, belly, Vector3.new(40, 0, 0))
		elseif look.tail == "flat" then
			box(0, high - 0.6, back + 0.8, 1.3, 0.35, 1.9, accent)
		end
	end

	-- detalles que hacen inconfundible a cada especie
	if extra == "horns" then
		pair(0.95, headTop + 0.45, headZ + 0.2, 0.4, 0.9, 0.4, Color3.fromHex("FFF1D0"), Vector3.new(0, 0, -18))
	elseif extra == "mask" then
		box(0, headY + 0.2, face - 0.02, 2.5, 0.9, 0.12, accent)
	elseif extra == "disco" then
		add({
			s = "ball",
			z = Vector3.new(2, 2, 2),
			p = Vector3.new(0, headTop + 1.5, headZ),
			c = Color3.fromHex("E8F0FF"),
			m = Enum.Material.Foil,
		})
		box(0, headTop + 0.4, headZ, 0.2, 0.8, 0.2, accent, nil, NEON)
		pair(0.78, headY + 0.25, face - 0.16, 1.1, 0.8, 0.2, accent, nil, NEON)
	elseif extra == "hump" then
		box(0, legs + 2.5, 0.4, 1.5, 1.2, 1.5, main)
	elseif extra == "stinger" then
		box(0, 2.4, 1.6, 0.8, 1.6, 0.8, main, Vector3.new(-20, 0, 0))
		box(0, 3.8, 1.5, 0.7, 1.4, 0.7, main, Vector3.new(25, 0, 0))
		box(0, 4.5, 0.6, 0.5, 0.5, 1.2, accent, nil, NEON)
	elseif extra == "taco" then
		pair(1.25, legs + 1.9, 0.2, 0.35, 2.4, 4.0, Color3.fromHex("FFB52E"), Vector3.new(0, 0, 16))
		box(0, legs + 2.5, 0.2, 1.9, 0.7, 3.6, accent)
		box(0, legs + 2.85, 0.5, 1.4, 0.5, 2.6, Color3.fromHex("FF4F4F"))
	elseif extra == "crest" then
		box(0, headTop + 0.4, headZ + 0.3, 0.4, 1.0, 1.4, belly, Vector3.new(-14, 0, 0))
	elseif extra == "mane" then
		box(0, headY + 0.05, headZ + 0.75, 4.0, 3.7, 1.1, accent)
	elseif extra == "banana" then
		pair(1.0, headTop - 0.3, headZ + 0.6, 0.35, 2.0, 1.2, Color3.fromHex("FFF27A"), Vector3.new(0, 0, 34))
		box(0, headTop + 0.55, headZ, 0.6, 1.2, 0.6, accent, Vector3.new(-12, 0, 0))
	elseif extra == "whiskers" then
		pair(1.0, headY - 0.35, face - 0.1, 0.9, 0.1, 0.1, WHITE, Vector3.new(0, 0, 10))
		box(0, headY - 0.1, face - 0.1, 0.6, 0.4, 0.25, BLACK)
	elseif extra == "tusks" then
		pair(0.85, headY - 1.0, face - 0.65, 0.35, 0.35, 1.7, accent, Vector3.new(18, 0, 0))
		box(0, headTop + 0.4, headZ + 0.2, 1.9, 0.9, 1.7, main)
	elseif extra == "teeth" then
		box(0, headY - 1.05, face - 0.42, 0.6, 0.5, 0.15, WHITE)
	elseif extra == "jaw" then
		box(0, headY - 0.05, face - 1.1, 1.8, 0.6, 2.2, main)
		box(0, headY - 0.6, face - 1.0, 1.7, 0.45, 2.0, belly)
		pair(0.7, headY - 0.35, face - 1.7, 0.2, 0.3, 0.2, WHITE)
	elseif extra == "orange" then
		add({
			s = "ball",
			z = Vector3.new(1.2, 1.2, 1.2),
			p = Vector3.new(0, headTop + 0.55, headZ),
			c = Color3.fromHex("FF9A2E"),
		})
		box(0.15, headTop + 1.2, headZ, 0.6, 0.12, 0.35, Color3.fromHex("4DB84A"), Vector3.new(0, 0, 16))
	elseif extra == "crown" or extra == "unicorn" then
		if extra == "crown" then
			box(0, headTop + 0.35, headZ, 2.0, 0.7, 1.7, Color3.fromHex("FFD23B"), nil, Enum.Material.Foil)
			for i = -1, 1 do
				box(
					i * 0.75,
					headTop + 0.95,
					headZ - 0.65,
					0.45,
					0.7,
					0.35,
					Color3.fromHex("FFD23B"),
					nil,
					Enum.Material.Foil
				)
			end
			box(0, headTop + 0.35, headZ - 0.9, 0.5, 0.4, 0.15, accent, nil, NEON)
		else
			box(0, headTop + 0.9, headZ - 0.5, 0.45, 2.0, 0.45, Color3.fromHex("FFE14C"), Vector3.new(-16, 0, 0), NEON)
			box(0, headTop - 0.2, headZ + 1.1, 0.7, 2.6, 0.9, accent, nil, NEON)
		end
	elseif extra == "jelly" then
		for _, piece in list do
			piece.t = if piece.c == BLACK or piece.c == WHITE then 0 else 0.18
			piece.m = piece.m or Enum.Material.Glass
		end
	elseif extra == "wool" then
		box(0, legs + 1.4, 0.2, 3.3, 2.6, 3.8, belly)
		box(0, headTop + 0.3, headZ + 0.3, 2.3, 0.9, 1.7, belly)
	elseif extra == "donut" then
		add({
			s = "cyl",
			z = Vector3.new(1.3, 4.2, 4.2),
			p = Vector3.new(0, legs + 1.4, 0.5),
			c = Color3.fromHex("E8B06A"),
			r = Vector3.new(0, 90, 0),
		})
		add({
			s = "cyl",
			z = Vector3.new(1.45, 3.7, 3.7),
			p = Vector3.new(0, legs + 1.4, 0.5),
			c = accent,
			r = Vector3.new(0, 90, 0),
		})
	elseif extra == "antlers" then
		pair(1.6, headTop + 0.7, headZ + 0.3, 1.9, 0.4, 0.5, accent, Vector3.new(0, 0, -24))
		pair(1.5, headTop + 1.4, headZ + 0.3, 0.4, 1.1, 0.5, accent)
		pair(2.4, headTop + 1.7, headZ + 0.3, 0.4, 1.1, 0.5, accent)
	elseif extra == "glow" then
		if look.body == "turtle" then
			box(0, 2.0, 0.1, 3.4, 0.25, 3.9, belly, nil, NEON)
			box(0, 2.9, 0.1, 0.4, 0.9, 2.8, belly, nil, NEON)
		elseif look.body == "blob" then
			pair(0.9, 2.55, 0.5, 0.7, 0.6, 0.7, belly, nil, NEON)
			box(0, 1.2, 1.4, 1.2, 0.8, 0.6, belly, nil, NEON)
		else
			pair(0.78, headY + 0.2, face - 0.06, 0.6, 0.9, 0.24, accent, nil, NEON)
		end
	elseif extra == "flame" then
		box(0, legs + 3.2, 2.9, 0.7, 1.3, 0.7, belly, Vector3.new(24, 45, 0), NEON)
		box(0, headTop + 0.4, headZ + 0.4, 0.5, 1.1, 0.9, accent, Vector3.new(-18, 0, 0), NEON)
	elseif extra == "wings" then
		pair(2.0, 2.9, 0.3, 2.4, 0.25, 1.9, accent, Vector3.new(0, 14, -28), nil, "Wing")
		pair(0.7, headTop + 0.4, headZ + 0.4, 0.35, 0.9, 0.35, belly, Vector3.new(22, 0, 0))
		box(0, headY - 0.45, face - 0.35, 1.5, 0.8, 0.8, belly)
	elseif extra == "robot" then
		box(0, headY - 0.35, face - 0.8, 1.9, 0.9, 1.6, main)
		box(0, headY + 0.25, face - 0.12, 2.4, 0.5, 0.2, accent, nil, NEON)
		box(0, 1.5, 0.1, 2.3, 0.3, 2.6, belly, nil, NEON)
		box(0, headTop + 0.6, headZ + 0.4, 0.2, 1.2, 0.2, belly)
		box(0, headTop + 1.3, headZ + 0.4, 0.5, 0.5, 0.5, accent, nil, NEON)
	elseif extra == "antennae" then
		pair(0.6, headTop + 0.6, headZ - 0.4, 0.18, 1.2, 0.18, main, Vector3.new(0, 0, 14))
		pair(0.75, headTop + 1.3, headZ - 0.4, 0.55, 0.55, 0.55, belly, nil, NEON)
		box(0, headY - 0.35, face - 0.05, 0.9, 0.3, 0.12, BLACK)
	elseif extra == "helmet" then
		add({
			s = "ball",
			z = Vector3.new(4.4, 4.4, 4.4),
			p = Vector3.new(0, headY + 0.1, headZ - 0.1),
			c = Color3.fromHex("BFEFFF"),
			t = 0.7,
			m = Enum.Material.Glass,
			shadow = false,
		})
	elseif extra == "stars" then
		pair(1.42, 1.9, 0.6, 0.12, 0.5, 0.5, accent, Vector3.new(45, 0, 0), NEON)
		pair(1.42, 2.3, -0.7, 0.12, 0.35, 0.35, accent, Vector3.new(45, 0, 0), NEON)
		box(0, 3.1, 0.2, 0.5, 1.0, 0.5, accent, nil, NEON)
	elseif extra == "glitch" then
		box(0.5, 1.9, 0.3, 2.6, 0.3, 2.8, accent, nil, NEON)
		box(-0.4, headY + 0.5, headZ, 2.4, 0.25, 2.0, Color3.fromHex("FF2EC4"), nil, NEON)
	elseif extra == "gills" then
		for i = 0, 2 do
			pair(
				1.5,
				headY + 0.5 - i * 0.45,
				headZ + 0.4,
				1.0,
				0.28,
				0.4,
				accent,
				Vector3.new(0, 0, -30 + i * 28),
				NEON
			)
		end
	elseif extra == "galaxy" then
		pair(0.78, headY + 0.2, face - 0.08, 0.7, 1.0, 0.26, accent, nil, NEON)
		pair(1.35, legs + 1.6, 0.4, 0.15, 0.45, 0.45, accent, Vector3.new(45, 0, 0), NEON)
		pair(1.35, legs + 1.0, -0.6, 0.15, 0.35, 0.35, WHITE, Vector3.new(45, 0, 0), NEON)
		box(0, legs + 2.2, 0.4, 1.4, 0.2, 2.2, belly, nil, NEON)
	end

	local size = look.size or 1
	if size ~= 1 then
		for _, piece in list do
			piece.z *= size
			piece.p *= size
		end
	end
	return list
end

local GOLD, GOLD2 = Color3.fromHex("FFE88A"), Color3.fromHex("D98E04")
local ICE, ICE2 = Color3.fromHex("E8FBFF"), Color3.fromHex("5BB8EE")
local VOLT, VOLT2 = Color3.fromHex("FFFBC2"), Color3.fromHex("E8B400")
local SWEET, SWEET2 = Color3.fromHex("FFF0FA"), Color3.fromHex("FF5DB8")
local DARK, DARK2 = Color3.fromHex("54408F"), Color3.fromHex("0F0820")

local function luminance(color: Color3): number
	return color.R * 0.3 + color.G * 0.59 + color.B * 0.11
end

--- Repinta según la mutación.
local function mutate(pieces: { Piece }, mutation: number): { Piece }
	if mutation <= 1 then
		return pieces
	end
	local id = Species.MUTATIONS[mutation].id
	local out: { Piece } = {}
	for index, piece in pieces do
		local copy = table.clone(piece)
		local isEye = piece.c == BLACK or (piece.c == WHITE and piece.z.X < 0.7)
		if not isEye then
			local light = luminance(piece.c)
			if id == "Golden" then
				copy.c = GOLD2:Lerp(GOLD, light)
				copy.m = Enum.Material.Foil
			elseif id == "Frozen" then
				copy.c = ICE2:Lerp(ICE, light)
				copy.m = Enum.Material.Ice
				copy.t = 0.08
			elseif id == "Shocked" then
				copy.c = VOLT2:Lerp(VOLT, light)
				copy.m = if index % 3 == 0 then NEON else piece.m
			elseif id == "Candy" then
				copy.c = if index % 2 == 0 then SWEET2:Lerp(SWEET, light) else SWEET:Lerp(SWEET2, light)
			elseif id == "Rainbow" then
				copy.c = Color3.fromHSV((piece.p.Z * 0.11 + piece.p.Y * 0.07) % 1, 0.72, 1)
			elseif id == "Shadow" then
				copy.c = DARK2:Lerp(DARK, light)
			end
		elseif id == "Shadow" and piece.c == BLACK then
			copy.c = Color3.fromHex("FF3FD8")
			copy.m = NEON
		end
		table.insert(out, copy)
	end
	return out
end

--- Piezas de una especie con su mutación (en caché: se describen una sola vez).
function AnimalArt.pieces(species: Species.Species, mutation: number): { Piece }
	local key = `{species.id}/{mutation}`
	local pieces = cache[key]
	if not pieces then
		pieces = mutate(build(species.look), mutation)
		cache[key] = pieces
	end
	return pieces
end

return AnimalArt
