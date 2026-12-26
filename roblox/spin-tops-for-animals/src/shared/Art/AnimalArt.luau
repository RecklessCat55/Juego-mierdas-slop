--!strict
--[[
	Convierte la descripción de una especie en piezas. Estilo «cubito adorable»:
	cabeza grande, ojos grandes, colores planos. El frente mira a -Z.
	Las mutaciones repintan el mismo modelo y le añaden su forma propia (pinchos,
	rayos, piruleta…): 54 especies × 7 acabados sin un solo modelo extra.

	El nombre de una pieza dice quién la anima (Controllers/Specials):
	`gest:<gesto>` es el gesto de un secreto y el sufijo `~x` lo que hace su
	mutación (`~w` ola de color, `~g` brillo, `~k` parpadeo, `~b` rayo, `~v` velo).
	Ninguna de estas piezas cuenta para el contacto (se mide sin mutación).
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

--- Caja de referencia (tronco o cabeza) de la que cuelgan los adornos.
type Block = { y: number, z: number, w: number, h: number, d: number }
type Anatomy = { trunk: Block, head: Block }

local function block(y: number, z: number, w: number, h: number, d: number): Block
	return { y = y, z = z, w = w, h = h, d = d }
end

local function build(look: Look): ({ Piece }, Anatomy)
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
	local trunk: Block = block(0, 0, 0, 0, 0)
	local head: Block = block(0, 0, 0, 0, 0)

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
		trunk = block(legs + 1.05, 0.1, 2.6, 2.1, 3.4)
		head = block(headY, headZ, 2.8, 2.4, 2.3)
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
		trunk = block(leg + 1.2, 0.2, 2.4, 2.3, 2.7)
		head = block(headY, headZ, 2.1, 1.9, 1.9)
	elseif look.body == "blob" then
		box(0, 0.8, 0, 3.4, 1.6, 3.2, main)
		box(0, 2.0, -0.1, 2.7, 1.5, 2.5, main)
		box(0, 0.75, -1.5, 2.2, 1.0, 0.5, belly)
		headY, headZ = 2.0, -0.1
		headTop, face = 2.75, -1.35
		trunk = block(0.8, 0, 3.4, 1.6, 3.2)
		head = block(2.0, -0.1, 2.7, 1.5, 2.5)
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
		trunk = block(1.35, 0, 3.4, 1.6, 2.4)
		head = block(1.35, 0, 3.4, 1.6, 2.4)
	elseif look.body == "turtle" then
		pair(1.25, 0.45, -1.0, 0.9, 0.9, 0.9, main)
		pair(1.25, 0.45, 1.2, 0.9, 0.9, 0.9, main)
		box(0, 1.05, 0.1, 3.0, 0.7, 3.6, belly)
		box(0, 1.95, 0.1, 3.3, 1.3, 3.8, accent)
		box(0, 2.85, 0.1, 2.3, 0.8, 2.7, accent:Lerp(WHITE, 0.18))
		headY, headZ = 1.9, -2.6
		box(0, headY, headZ, 1.9, 1.7, 1.6, main)
		headTop, face = headY + 0.85, headZ - 0.8
		trunk = block(2.15, 0.1, 3.3, 1.9, 3.8)
		head = block(headY, headZ, 1.9, 1.7, 1.6)
	elseif look.body == "fish" then
		box(0, 1.5, 0, 2.8, 2.4, 4.0, main)
		box(0, 0.75, -0.2, 2.4, 1.0, 3.8, belly)
		box(0, 1.6, 2.5, 1.5, 1.4, 1.4, main)
		pair(0.9, 1.8, 3.5, 1.7, 0.35, 1.1, accent, Vector3.new(0, 28, 0))
		pair(1.8, 0.8, -0.3, 1.4, 0.3, 1.0, accent, Vector3.new(0, 20, 24), nil, "Wing")
		headY, headZ = 1.7, -1.0
		headTop, face = 2.7, -2.0
		trunk = block(1.5, 0, 2.8, 2.4, 4.0)
		head = block(1.7, -1.0, 2.8, 2.0, 2.0)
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
		trunk = block(1.35, 0.1, 2.2, 1.5, 3.8)
		head = block(headY, headZ, 2.3, 1.7, 2.0)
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

	-- hocico (marcado: hay acabados que no lo tocan)
	local snout = look.snout or "none"
	local beforeSnout = #list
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

	for index = beforeSnout + 1, #list do
		list[index].g = "snout"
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
			n = "gest:disco",
		})
		-- espejitos de colores alrededor de la bola: se ve que gira
		for i = 0, 7 do
			local angle = i / 8 * math.pi * 2
			box(
				math.sin(angle) * 1.02,
				headTop + 1.5 + (i % 3 - 1) * 0.45,
				headZ + math.cos(angle) * 1.02,
				0.36,
				0.36,
				0.12,
				if i % 2 == 0 then accent else belly,
				Vector3.new(0, math.deg(angle), 0),
				NEON,
				"gest:disco"
			)
		end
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
		-- hojas de lechuga que asoman: las va perdiendo
		for i = 1, 4 do
			local side = if i % 2 == 0 then 1 else -1
			box(
				side * 1.55,
				legs + 2.7,
				-1.2 + i * 0.65,
				0.95,
				0.22,
				1.0,
				accent:Lerp(WHITE, 0.3),
				Vector3.new(0, i * 20, side * -22),
				nil,
				`gest:leaf{i}`
			)
		end
	elseif extra == "crest" then
		box(0, headTop + 0.4, headZ + 0.3, 0.4, 1.0, 1.4, belly, Vector3.new(-14, 0, 0))
	elseif extra == "mane" then
		box(0, headY + 0.05, headZ + 0.75, 4.0, 3.7, 1.1, accent)
	elseif extra == "banana" then
		pair(
			1.2,
			headTop - 0.3,
			headZ + 0.5,
			0.35,
			2.0,
			1.2,
			Color3.fromHex("FFF27A"),
			Vector3.new(0, 0, 34),
			nil,
			"gest:peel"
		)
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
			-- la corona del rey va flotando sobre la cabeza
			local up = headTop + 1.1
			local gold = Color3.fromHex("FFD23B")
			box(0, up, headZ, 2.0, 0.7, 1.7, gold, nil, Enum.Material.Foil, "gest:crown")
			for i = -1, 1 do
				box(i * 0.75, up + 0.6, headZ - 0.65, 0.45, 0.7, 0.35, gold, nil, Enum.Material.Foil, "gest:crown")
			end
			box(0, up, headZ - 0.9, 0.5, 0.4, 0.15, accent, nil, NEON, "gest:crown")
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
		-- la luz que barre el visor
		box(0, headY + 0.25, face - 0.27, 0.5, 0.62, 0.14, WHITE:Lerp(accent, 0.15), nil, NEON, "gest:scan")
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
		-- estrellas por dentro del pelaje: se mueven por los costados
		local starry = Color3.fromHex("BFE6FF")
		for i = 0, 3 do
			local high, long = legs + 0.55 + (i * 0.37) % 1 * 1.1, -0.9 + i * 0.7
			local edge = if i % 2 == 0 then 0.45 else 0.32
			pair(
				1.33,
				high,
				long,
				0.12,
				edge,
				edge,
				if i % 2 == 0 then accent else starry,
				Vector3.new(45, 0, 0),
				NEON,
				"gest:orbit"
			)
		end
		box(0, legs + 2.2, 0.4, 1.4, 0.2, 2.2, belly, nil, NEON)
	end

	return list, { trunk = trunk, head = head }
end

local GOLD, GOLD2 = Color3.fromHex("FFF09A"), Color3.fromHex("F0A800")
local ICE, ICE2 = Color3.fromHex("E8FBFF"), Color3.fromHex("5BB8EE")
local STORM, STORM2 = Color3.fromHex("4A5173"), Color3.fromHex("1B1E31")
local VOLT = Color3.fromHex("FFF04C")
local SWEET, SWEET2 = Color3.fromHex("FFF4FB"), Color3.fromHex("FF4FA8")
local DARK, DARK2 = Color3.fromHex("2A1B45"), Color3.fromHex("07040F")
local VIOLET = Color3.fromHex("C44BFF")

local function luminance(color: Color3): number
	return color.R * 0.3 + color.G * 0.59 + color.B * 0.11
end

local function tag(piece: Piece, suffix: string)
	piece.n = (piece.n or "") .. suffix
end

--- Una barra de `a` a `b`.
local function bar(a: Vector3, b: Vector3, thick: number, color: Color3, material: Enum.Material, name: string): Piece
	local x, y, z = CFrame.lookAt(a, b):ToEulerAnglesXYZ()
	return {
		z = Vector3.new(thick, thick, (b - a).Magnitude + thick * 0.5),
		p = (a + b) / 2,
		r = Vector3.new(math.deg(x), math.deg(y), math.deg(z)),
		c = color,
		m = material,
		n = name,
	}
end

--- Lo que cada mutación añade al modelo: su silueta propia, que se reconoce en gris.
local function decorate(out: { Piece }, id: string, anatomy: Anatomy, top: number)
	local trunk, head = anatomy.trunk, anatomy.head
	local headTop, back = head.y + head.h / 2, trunk.z + trunk.d / 2
	local roof = trunk.y + trunk.h / 2
	-- el lomo libre: desde donde acaba la cabeza (o a mitad, si la cabeza es el cuerpo)
	local nape = math.min(head.z + head.d / 2 + 0.25, back - 1.4)
	local function add(piece: Piece)
		table.insert(out, piece)
	end
	local function box(
		x: number,
		y: number,
		z: number,
		size: Vector3,
		color: Color3,
		material: Enum.Material?,
		name: string?
	)
		add({ z = size, p = Vector3.new(x, y, z), c = color, m = material, n = name })
	end
	local function turned(x: number, y: number, z: number, size: Vector3, turn: Vector3, color: Color3, name: string?)
		add({ z = size, p = Vector3.new(x, y, z), r = turn, c = color, n = name })
	end

	if id == "Golden" then
		box(0, head.y - head.h / 2 + 0.12, head.z + 0.1, Vector3.new(head.w + 0.16, 0.22, head.d + 0.16), GOLD, NEON)
		-- destello flotante de ocho puntas, sobre la cabeza
		local y = top + 1.2
		for index, long in { 2.1, 1.1, 2.1, 1.1 } do
			add({
				z = Vector3.new(0.18, long, 0.18),
				p = Vector3.new(0, y, head.z),
				r = Vector3.new(0, 0, (index - 1) * 45),
				c = GOLD,
				m = NEON,
			})
		end
		add({
			z = Vector3.new(0.55, 0.55, 0.26),
			p = Vector3.new(0, y, head.z),
			r = Vector3.new(0, 0, 45),
			c = GOLD,
			m = NEON,
		})
	elseif id == "Frozen" then
		--- un pico: dos cuñas espalda con espalda
		local function spike(x: number, y: number, z: number, tall: number, lean: number)
			for _, side in { -1, 1 } do
				local tilt = CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(lean))
				local at = tilt * CFrame.new(0, tall / 2 - 0.15, side * 0.24)
				local rx, ry, rz = (tilt.Rotation * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)):ToEulerAnglesXYZ()
				add({
					s = "wedge",
					z = Vector3.new(0.4, tall, 0.48),
					p = at.Position,
					r = Vector3.new(math.deg(rx), math.deg(ry), math.deg(rz)),
					c = Color3.fromHex("BDEBFF"),
					m = Enum.Material.Glass,
					t = 0.15,
					n = "fx:spike",
				})
			end
		end
		for i = 0, 2 do
			local z = nape + (back - 0.3 - nape) * i / 2
			spike(0, roof, z, 1.9 - i * 0.35, 0)
		end
		for _, side in { -1, 1 } do
			spike(side * trunk.w * 0.4, roof, (nape + back) / 2, 1.3, side * -34)
			spike(side * head.w * 0.3, headTop, head.z + head.d * 0.2, 1, side * -22)
		end
	elseif id == "Shocked" then
		for _, k in { -0.3, 0.04, 0.36 } do
			box(0, trunk.y, trunk.z + trunk.d * k, Vector3.new(trunk.w + 0.12, trunk.h + 0.12, 0.26), VOLT, NEON, "~k")
		end
		box(0, headTop + 0.04, head.z, Vector3.new(0.34, 0.1, head.d + 0.1), VOLT, NEON, "~k")
		--- quebrada en zigzag por varios puntos
		local function zigzag(points: { Vector3 }, thick: number, name: string, color: Color3)
			for i = 1, #points - 1 do
				add(bar(points[i], points[i + 1], thick, color, NEON, name))
			end
		end
		local tips: { Vector3 } = {}
		for _, side in { -1, 1 } do
			local foot = Vector3.new(side * head.w * 0.3, headTop, head.z)
			local tip = foot + Vector3.new(side * 0.5, 1.7, 0.1)
			table.insert(tips, tip)
			zigzag(
				{ foot, foot + Vector3.new(side * 0.65, 0.75, 0), foot + Vector3.new(side * 0.1, 0.95, 0), tip },
				0.24,
				"~k",
				VOLT
			)
		end
		local rump = Vector3.new(0, roof - 0.2, back)
		local tail = rump + Vector3.new(0, 1.9, 0.9)
		zigzag({ rump, rump + Vector3.new(0, 0.9, 0.9), rump + Vector3.new(0, 1.05, 0.25), tail }, 0.3, "~k", VOLT)
		-- el arco entre las orejas y la cola (sólo se ve cuando salta)
		for index, tip in tips do
			local side = if index == 1 then -1 else 1
			local path = {
				tip,
				tip:Lerp(tail, 0.28) + Vector3.new(side * 0.7, 0.65, 0),
				tip:Lerp(tail, 0.45) + Vector3.new(-side * 0.15, -0.35, 0),
				tip:Lerp(tail, 0.76) + Vector3.new(side * 0.6, 0.7, 0),
				tail,
			}
			for i = 1, #path - 1 do
				local piece = bar(path[i], path[i + 1], 0.11, Color3.fromHex("DFFBFF"), NEON, "~b")
				piece.t = 1
				piece.shadow = false
				add(piece)
			end
		end
	elseif id == "Candy" then
		-- rayas de bastón: en diagonal por los costados, el lomo y la cabeza
		local wide = 0.42
		for _, part in { trunk, head } do
			local long = (part.h - wide * 0.57) / 0.82
			local across = (part.w - wide * 0.57) / 0.82
			for _, k in { -0.24, 0.24 } do
				local z = part.z + part.d * k
				for _, side in { -1, 1 } do
					turned(
						side * (part.w / 2 + 0.03),
						part.y,
						z,
						Vector3.new(0.08, long, wide),
						Vector3.new(35, 0, 0),
						SWEET2
					)
				end
				turned(0, part.y + part.h / 2 + 0.03, z, Vector3.new(across, 0.08, wide), Vector3.new(0, 35, 0), SWEET2)
			end
		end
		-- piruleta en la cabeza
		local x, y, z = head.w * 0.42, headTop + 1.45, head.z
		box(x, headTop + 0.55, z, Vector3.new(0.2, 1.2, 0.2), SWEET)
		for index, disc in { { 1.55, 0.3 }, { 1.05, 0.36 }, { 0.55, 0.42 } } do
			add({
				s = "cyl",
				z = Vector3.new(disc[2], disc[1], disc[1]),
				p = Vector3.new(x, y, z),
				r = Vector3.new(0, 90, 0),
				c = if index == 2 then SWEET else SWEET2,
			})
		end
	elseif id == "Rainbow" then
		-- franjas en los costados: el cuerpo entero enseña la ola, no solo las puntas
		for i = 0, 3 do
			local z = trunk.z - trunk.d * 0.36 + trunk.d * 0.24 * i
			for _, side in { -1, 1 } do
				box(
					side * (trunk.w / 2 + 0.03),
					trunk.y,
					z,
					Vector3.new(0.08, trunk.h * 0.62, trunk.d * 0.15),
					Color3.fromHSV((1 - (i + 1) / 5 * 0.85) % 1, 0.75, 0.95),
					NEON,
					"~w"
				)
			end
		end
		-- cresta en arco, de la frente a la cola: su silueta, y por ella se ve correr la ola
		local from = head.z - head.d / 2 + 0.3
		for i = 0, 6 do
			local z = from + (back - 0.2 - from) * i / 6
			local y = if z <= head.z + head.d / 2 then math.max(headTop, roof) else roof
			local tall = 0.5 + math.sin(i / 6 * math.pi) * 1.15
			box(
				0,
				y + tall / 2,
				z,
				Vector3.new(0.34, tall, 0.4),
				Color3.fromHSV((1 - i / 6 * 0.85) % 1, 0.7, 0.95),
				NEON,
				"~w"
			)
		end
	elseif id == "Shadow" then
		local edge = 0.1
		for _, part in { trunk, head } do
			local y = part.y + part.h / 2
			for _, side in { -1, 1 } do
				box(side * part.w / 2, y, part.z, Vector3.new(edge, edge, part.d), VIOLET, NEON)
				box(0, y, part.z + side * part.d / 2, Vector3.new(part.w, edge, edge), VIOLET, NEON)
				box(side * part.w / 2, part.y, part.z + part.d / 2, Vector3.new(edge, part.h, edge), VIOLET, NEON)
			end
		end
	end
end

--- Repinta según la mutación y le añade su forma.
local function mutate(pieces: { Piece }, mutation: number, anatomy: Anatomy): { Piece }
	if mutation <= 1 then
		return pieces
	end
	local id = Species.MUTATIONS[mutation].id
	local out: { Piece } = {}
	local top = 0
	local low: number, high: number = math.huge, -math.huge
	for _, piece in pieces do
		low = math.min(low, piece.p.Z)
		high = math.max(high, piece.p.Z)
		if (piece.t or 0) < 0.5 then
			top = math.max(top, piece.p.Y + piece.z.Y / 2)
		end
	end
	for index, piece in pieces do
		local copy = table.clone(piece)
		local isEye = piece.c == BLACK or (piece.c == WHITE and piece.z.X < 0.7)
		if not isEye then
			local light = luminance(piece.c)
			local glass = (piece.t or 0) >= 0.5
			if id == "Golden" then
				copy.c = GOLD2:Lerp(GOLD, light)
				copy.m = if piece.m == NEON then NEON else Enum.Material.Metal
				tag(copy, "~g")
			elseif id == "Frozen" then
				copy.c = ICE2:Lerp(ICE, light)
				copy.m = Enum.Material.Ice
				copy.t = if glass then piece.t else 0.2
			elseif id == "Shocked" then
				if piece.m == NEON then
					copy.c = VOLT
					tag(copy, "~k")
				elseif not glass then
					copy.c = STORM2:Lerp(STORM, light)
				end
			elseif id == "Candy" then
				copy.c = SWEET2:Lerp(SWEET, math.clamp(light * 1.15 - 0.1, 0.35, 1))
			elseif id == "Rainbow" then
				if piece.g ~= "snout" and not glass then
					-- neón suave en lo pequeño; lo grande, mate: la forma y la cara se siguen leyendo
					local u = (piece.p.Z - low) / math.max(0.1, high - low)
					local small = piece.z.X * piece.z.Y * piece.z.Z < 2.4
					copy.c = Color3.fromHSV((1 - u * 0.85) % 1, if small then 0.7 else 0.62, if small then 0.92 else 1)
					copy.m = if small then NEON else Enum.Material.SmoothPlastic
					tag(copy, "~w")
				end
			elseif id == "Shadow" then
				if piece.m == NEON then
					copy.c = VIOLET
				elseif not glass then
					copy.c = DARK2:Lerp(DARK, light)
					tag(copy, "~v")
				end
			end
		elseif id == "Shadow" and piece.c == BLACK then
			copy.c = Color3.fromHex("E04CFF")
			copy.m = NEON
		end
		out[index] = copy
	end
	decorate(out, id, anatomy, top)
	return out
end

--- El lomo libre, de donde salen las alas y la cinta (docs/ESPECIALES.md): su alto, dónde
--- empieza (tras la cabeza), dónde acaba y lo ancho, a escala 1.
function AnimalArt.back(species: Species.Species): (number, number, number, number)
	local _, anatomy = build(species.look)
	local trunk, head = anatomy.trunk, anatomy.head
	local size = species.look.size or 1
	local rear = trunk.z + trunk.d / 2
	local nape = math.min(head.z + head.d / 2 + 0.25, rear - 1.4)
	return (trunk.y + trunk.h / 2) * size, nape * size, rear * size, trunk.w * size
end

--- Piezas de una especie con su mutación (en caché: se describen una sola vez).
function AnimalArt.pieces(species: Species.Species, mutation: number): { Piece }
	local key = `{species.id}/{mutation}`
	local found = cache[key]
	if found then
		return found
	end
	local base, anatomy = build(species.look)
	local pieces = mutate(base, mutation, anatomy)
	local size = species.look.size or 1
	if size ~= 1 then
		for _, piece in pieces do
			piece.z *= size
			piece.p *= size
		end
	end
	cache[key] = pieces
	return pieces
end

return AnimalArt
