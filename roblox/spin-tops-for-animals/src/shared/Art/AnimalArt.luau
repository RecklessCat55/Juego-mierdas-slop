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

	Los voladores (`body = "flyer"`, docs/VOLADORES.md) no tienen patas; las piezas
	`Wing…L/R` aletean y las `Rotor` giran (Controllers/Field y PlotView).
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

--- El cuerpo de cada volador: tronco, cabeza, alas y lo suyo. Devuelve además dónde van
--- los ojos (separación, alto, frente y tamaño; tamaño 0 = sin ojos).
local function flyer(list: { Piece }, look: Look): (Block, Block, { number })
	local main, belly, accent = Color3.fromHex(look.main), Color3.fromHex(look.belly), Color3.fromHex(look.accent)
	local orange = Color3.fromHex("FFA52E")
	local function box(at: Vector3, size: Vector3, color: Color3, turn: Vector3?, material: Enum.Material?): Piece
		local piece: Piece = { z = size, p = at, c = color, r = turn, m = material }
		table.insert(list, piece)
		return piece
	end
	--- la misma pieza a izquierda y derecha (con `name`, «…L» y «…R»)
	local function pair(at: Vector3, size: Vector3, color: Color3, turn: Vector3?, name: string?, see: number?)
		for _, side in { -1, 1 } do
			local piece = box(
				Vector3.new(side * at.X, at.Y, at.Z),
				size,
				color,
				if turn then Vector3.new(turn.X, side * turn.Y, side * turn.Z) else nil
			)
			piece.n = if name then name .. (if side < 0 then "L" else "R") else nil
			piece.t = see
		end
	end
	--- alas de dos tramos, con la punta de otro color
	local function wings(at: Vector3, span: number, chord: number, color: Color3, tip: Color3, see: number?)
		pair(at + Vector3.new(span * 0.3, 0, 0), Vector3.new(span * 0.6, 0.25, chord), color, nil, "Wing", see)
		pair(
			at + Vector3.new(span * 0.78, 0, chord * 0.12),
			Vector3.new(span * 0.45, 0.2, chord * 0.65),
			tip,
			nil,
			"Wing",
			see
		)
	end

	local extra = look.extra
	local v = Vector3.new
	local trunk: Block = block(1.7, 0.2, 2.2, 2.0, 2.6)
	local head: Block = block(2.5, -1.6, 2.0, 1.8, 1.7)
	local eyes = { 0.55, 2.65, -2.48, 0.9 }
	--- el tronco y la cabeza del que se esté montando
	local function body(color: Color3, front: Color3)
		local t = trunk :: Block
		box(v(0, t.y, t.z), v(t.w, t.h, t.d), color)
		box(v(0, t.y - t.h * 0.28, t.z - 0.1), v(t.w * 0.82, t.h * 0.5, t.d * 0.95), front)
	end
	local function skull(color: Color3)
		local h = head :: Block
		box(v(0, h.y, h.z), v(h.w, h.h, h.d), color)
	end

	if extra == "bee" then
		body(main, belly)
		for i = 0, 1 do
			box(v(0, trunk.y, 0.15 + i * 0.95), v(2.3, 2.1, 0.45), accent)
		end
		box(v(0, 1.6, 1.85), v(0.6, 0.6, 0.9), accent)
		box(v(0, 1.55, 2.45), v(0.25, 0.25, 0.5), accent)
		skull(main)
		-- antenas y corona: es la reina
		pair(v(0.55, 3.75, -1.9), v(0.16, 0.9, 0.16), accent, v(0, 0, -22))
		pair(v(0.75, 4.2, -1.9), v(0.34, 0.34, 0.34), accent)
		box(v(0, 3.55, -1.4), v(1.0, 0.35, 0.8), Color3.fromHex("FFB300"), nil, Enum.Material.Neon)
		for i = -1, 1 do
			box(v(i * 0.38, 3.9, -1.4), v(0.22, 0.45, 0.22), Color3.fromHex("FFB300"), nil, Enum.Material.Neon)
		end
		wings(v(0.7, 2.95, 0), 2.6, 1.3, Color3.fromHex("E8F8FF"), Color3.fromHex("BFE6FF"), 0.35)
	elseif extra == "owl" then
		trunk, head = block(1.8, 0.2, 2.5, 2.6, 2.3), block(3.3, -0.6, 2.8, 2.1, 2.0)
		body(main, belly)
		skull(main)
		-- la cara en dos discos, penachos y pico
		pair(v(0.68, 3.35, -1.65), v(1.25, 1.35, 0.15), belly)
		pair(v(1.05, 4.65, -0.6), v(0.55, 0.9, 0.5), accent, v(0, 0, -24))
		box(v(0, 3.0, -1.85), v(0.4, 0.6, 0.4), orange)
		for i = 0, 2 do
			box(v((i - 1) * 0.6, 1.3 + (i % 2) * 0.35, -1.02), v(0.3, 0.2, 0.1), accent)
		end
		wings(v(1.2, 2.3, 0.3), 2.6, 1.8, main, accent)
		pair(v(0.5, 0.4, -0.2), v(0.45, 0.35, 0.7), orange)
		eyes = { 0.68, 3.45, -1.76, 1.15 }
	elseif extra == "flyfish" then
		trunk, head = block(1.7, 0.2, 1.7, 1.8, 3.4), block(1.8, -1.9, 1.6, 1.6, 1.2)
		body(main, belly)
		skull(main)
		box(v(0, 1.45, -2.55), v(0.8, 0.35, 0.3), belly)
		box(v(0, 1.7, 2.2), v(0.9, 0.9, 0.9), main)
		box(v(0, 2.35, 3.0), v(0.2, 1.4, 0.8), accent, v(32, 0, 0))
		box(v(0, 1.05, 3.0), v(0.2, 1.4, 0.8), accent, v(-32, 0, 0))
		box(v(0, 2.85, 0.5), v(0.18, 0.8, 1.5), accent, v(-20, 0, 0))
		wings(v(0.7, 1.9, -0.4), 3.0, 1.4, accent, belly, 0.3)
		pair(v(0.9, 1.0, 1.2), v(1.1, 0.18, 0.6), accent, v(0, 30, 18))
		eyes = { 0.62, 2.1, -2.52, 0.8 }
	elseif extra == "vulture" then
		trunk, head = block(1.6, 0.4, 2.2, 2.0, 2.7), block(3.4, -1.7, 1.5, 1.4, 1.5)
		body(main, main)
		box(v(0, 2.45, -0.9), v(1.8, 0.7, 1.0), accent)
		box(v(0, 2.85, -1.35), v(0.7, 0.9, 0.7), belly, v(38, 0, 0))
		skull(belly)
		-- las gafas y el pico ganchudo
		box(v(0, 3.65, -2.48), v(1.75, 0.2, 0.14), Color3.fromHex("5A3A1E"))
		pair(v(0.42, 3.62, -2.55), v(0.72, 0.62, 0.12), Color3.fromHex("5A3A1E"))
		box(v(0, 3.1, -2.75), v(0.5, 0.4, 0.8), orange)
		box(v(0, 2.82, -3.05), v(0.34, 0.36, 0.3), Color3.fromHex("5A3A1E"))
		box(v(0, 1.8, 2.1), v(1.4, 0.35, 1.1), main, v(18, 0, 0))
		wings(v(1.0, 2.2, 0.3), 3.2, 1.9, main, Color3.fromHex("2E242A"))
		eyes = { 0.42, 3.62, -2.64, 0.7 }
	elseif extra == "toucan" then
		trunk, head = block(1.7, 0.3, 2.0, 2.3, 2.3), block(3.2, -0.8, 1.8, 1.7, 1.7)
		body(main, main)
		box(v(0, 2.3, -0.9), v(1.6, 1.3, 0.2), belly)
		skull(main)
		box(v(0, 3.15, -2.2), v(0.95, 0.9, 1.1), orange)
		box(v(0, 3.1, -3.15), v(0.8, 0.7, 0.85), Color3.fromHex("FFD63B"))
		box(v(0, 2.9, -3.8), v(0.62, 0.55, 0.55), accent)
		box(v(0, 3.65, -2.5), v(0.3, 0.2, 1.6), Color3.fromHex("57C43F"))
		box(v(0, 1.7, 2.1), v(0.9, 0.3, 1.7), main, v(-14, 0, 0))
		box(v(0, 1.2, 1.55), v(0.9, 0.4, 0.5), accent)
		wings(v(0.9, 2.2, 0.3), 2.5, 1.5, main, Color3.fromHex("2B8CFF"))
		eyes = { 0.58, 3.55, -1.68, 0.85 }
	elseif extra == "bat" then
		trunk, head = block(1.6, 0.3, 1.6, 1.7, 1.8), block(2.7, -0.7, 2.2, 1.9, 1.9)
		body(main, belly)
		skull(main)
		pair(v(0.95, 4.2, -0.6), v(0.75, 1.5, 0.35), main, v(0, 0, -18))
		pair(v(0.92, 4.1, -0.8), v(0.35, 0.9, 0.12), belly, v(0, 0, -18))
		box(v(0, 2.35, -1.75), v(0.55, 0.4, 0.2), accent)
		pair(v(0.3, 2.0, -1.68), v(0.18, 0.34, 0.1), Color3.fromHex("FFFDF0"))
		-- membrana con sus varillas
		wings(v(0.7, 1.9, 0.3), 3.4, 1.6, accent, accent)
		pair(v(2.2, 2.08, -0.45), v(3.0, 0.18, 0.18), main, nil, "Wing")
		pair(v(1.3, 0.7, 0.4), v(0.35, 0.5, 0.35), accent)
		eyes = { 0.55, 2.95, -1.68, 1 }
	elseif extra == "snowdragon" then
		trunk, head = block(1.7, 0.2, 2.0, 1.9, 2.8), block(3.4, -2.0, 1.9, 1.6, 1.9)
		body(main, belly)
		box(v(0, 2.6, -1.3), v(1.0, 1.6, 1.0), main, v(30, 0, 0))
		skull(main)
		box(v(0, 3.05, -3.1), v(1.2, 0.8, 0.6), belly)
		pair(v(0.65, 4.5, -1.5), v(0.28, 1.2, 0.28), accent, v(34, 0, -14))
		-- cola que se afina, con púas
		for i = 1, 3 do
			local wide = 1.2 - i * 0.25
			box(v(0, 1.6 + i * 0.12, 1.3 + i * 0.85), v(wide, wide, 1.0), main)
			box(v(0, 1.75 + i * 0.12 + wide / 2, 1.3 + i * 0.85), v(0.25, 0.5, 0.4), accent, v(45, 0, 0))
		end
		box(v(0, 2.1, 4.6), v(0.9, 0.2, 0.9), accent, v(0, 45, 0))
		for i = 0, 1 do
			box(v(0, 2.85, -0.4 + i * 1.0), v(0.3, 0.6, 0.45), accent, v(45, 0, 0))
		end
		wings(v(0.9, 2.5, 0.2), 3.4, 1.7, accent, Color3.fromHex("BFE6FF"), 0.15)
		pair(v(0.75, 0.55, -0.6), v(0.55, 0.6, 0.55), main)
		eyes = { 0.6, 3.65, -2.98, 0.85 }
	elseif extra == "dragonfly" then
		trunk, head = block(2.0, -0.2, 1.3, 1.3, 1.6), block(2.2, -1.6, 1.8, 1.4, 1.3)
		body(main, belly)
		skull(main)
		for i = 1, 5 do
			local wide = 0.85 - i * 0.07
			box(v(0, 2.0, 0.55 + i * 0.68), v(wide, wide, 0.66), if i % 2 == 0 then belly else main)
		end
		box(v(0, 2.0, 4.6), v(0.3, 0.3, 0.6), accent)
		-- ojos saltones y cuatro alas largas
		pair(v(0.8, 2.55, -1.85), v(0.95, 0.95, 0.95), accent)
		wings(v(0.4, 2.75, -0.5), 3.4, 0.75, Color3.fromHex("E8FDFF"), accent, 0.35)
		wings(v(0.4, 2.55, 0.45), 3.0, 0.65, Color3.fromHex("E8FDFF"), accent, 0.35)
		pair(v(0.4, 1.1, -0.4), v(0.12, 0.8, 0.12), main, v(0, 0, 30))
		eyes = { 0.8, 2.65, -2.38, 0.75 }
	elseif extra == "fairy" then
		trunk, head = block(1.5, 0.1, 1.5, 1.6, 1.4), block(3.1, -0.2, 2.2, 1.9, 1.9)
		box(v(0, 1.5, 0.1), v(1.5, 1.6, 1.4), main).t = 0.15
		box(v(0, 0.8, 0.1), v(2.1, 0.6, 1.9), belly).t = 0.15
		skull(belly)
		box(v(0, 4.15, -0.1), v(2.35, 0.5, 2.05), main)
		box(v(0, 4.6, -0.3), v(0.8, 0.55, 0.8), main)
		pair(v(1.15, 3.35, 0.1), v(0.35, 1.2, 1.5), main)
		-- la varita, con su estrella
		box(v(-1.45, 1.9, -0.6), v(0.14, 1.6, 0.14), Color3.fromHex("FFF1DC"), v(32, 0, 10))
		box(v(-1.6, 2.75, -1.1), v(0.55, 0.55, 0.2), Color3.fromHex("FFF04C"), v(0, 0, 45), Enum.Material.Neon)
		wings(v(0.5, 2.3, 0.75), 2.7, 1.5, accent, belly, 0.3)
		wings(v(0.4, 1.3, 0.75), 1.9, 1.0, accent, main, 0.3)
		eyes = { 0.55, 3.2, -1.18, 1 }
	elseif extra == "drone" then
		trunk, head = block(1.9, 0, 2.4, 1.3, 2.4), block(1.8, -1.3, 1.6, 1.0, 0.6)
		local dark = Color3.fromHex("3A4358")
		box(v(0, 1.9, 0), v(2.4, 1.3, 2.4), main, nil, Enum.Material.Metal)
		box(v(0, 2.75, 0), v(1.5, 0.45, 1.5), dark)
		skull(dark)
		box(v(0, 1.8, -1.65), v(0.8, 0.55, 0.14), belly, nil, Enum.Material.Neon)
		box(v(0, 3.45, 0.4), v(0.14, 1.0, 0.14), dark)
		box(v(0, 4.05, 0.4), v(0.36, 0.36, 0.36), accent, nil, Enum.Material.Neon)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				box(v(x * 1.7, 2.1, z * 1.5), v(1.6, 0.22, 0.22), dark, v(0, x * z * -40, 0))
				box(v(x * 2.25, 2.45, z * 1.9), v(0.3, 0.6, 0.3), dark)
				local rotor = box(v(x * 2.25, 2.82, z * 1.9), v(1.9, 0.12, 0.24), accent)
				rotor.n = "Rotor"
			end
		end
		pair(v(0.8, 0.95, 0), v(0.18, 0.7, 1.6), dark)
		eyes = { 0, 0, 0, 0 }
	elseif extra == "phoenix" then
		trunk, head = block(1.8, 0.2, 1.9, 1.9, 2.4), block(3.2, -1.3, 1.6, 1.5, 1.6)
		body(main, belly)
		box(v(0, 2.6, -0.95), v(0.8, 1.2, 0.8), main, v(25, 0, 0))
		skull(main)
		box(v(0, 2.95, -2.4), v(0.5, 0.45, 0.8), belly)
		-- cresta y cola de fuego
		for i = 0, 2 do
			box(
				v(0, 4.3 + i * 0.12, -1.5 + i * 0.45),
				v(0.22, 1.1 + i * 0.2, 0.35),
				if i == 1 then belly else accent,
				v(30 + i * 8, 0, 0),
				Enum.Material.Neon
			)
		end
		for i = -1, 1 do
			box(
				v(i * 0.65, 1.3, 2.9),
				v(0.35, 0.18, 3.2),
				if i == 0 then belly else accent,
				v(14, i * 16, 0),
				Enum.Material.Neon
			)
		end
		wings(v(0.85, 2.4, 0.2), 3.6, 1.8, main, belly)
		pair(v(3.95, 2.45, 0.9), v(1.0, 0.15, 0.6), accent, nil, "Wing")
		eyes = { 0.52, 3.45, -2.13, 0.85 }
	else -- starwhale
		trunk, head = block(1.9, 0.2, 3.0, 2.4, 3.8), block(2.0, -1.5, 3.0, 2.2, 1.8)
		body(main, belly)
		skull(main)
		box(v(0, 1.25, -1.65), v(2.6, 0.8, 1.7), belly)
		box(v(0, 1.9, 2.5), v(1.7, 1.4, 1.2), main)
		box(v(0, 2.1, 3.4), v(0.9, 0.8, 0.9), main)
		pair(v(0.95, 2.25, 4.0), v(1.6, 0.3, 1.0), main, v(0, -28, -10))
		wings(v(1.3, 1.4, -0.2), 2.4, 1.3, main, belly)
		-- estrellas en el lomo y el chorro
		for i, at in { v(-0.8, 3.15, -0.6), v(0.9, 3.15, 0.3), v(-0.3, 3.15, 1.4) } do
			box(at, v(0.55 - i * 0.08, 0.15, 0.55 - i * 0.08), accent, v(0, 45, 0), Enum.Material.Neon)
		end
		box(v(0, 3.65, -1.3), v(0.18, 0.9, 0.18), belly, nil, Enum.Material.Neon)
		box(v(0, 4.3, -1.3), v(0.7, 0.7, 0.2), accent, v(0, 0, 45), Enum.Material.Neon)
		pair(v(1.52, 2.0, 0.9), v(0.12, 0.45, 0.45), accent, v(45, 0, 0))
		eyes = { 1.05, 2.35, -2.42, 1 }
	end
	return trunk :: Block, head :: Block, eyes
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

	if look.body == "flyer" then
		local trunk, head, at = flyer(list, look)
		if at[4] > 0 then
			eyes(at[1], at[2], at[3], at[4])
		end
		return list, { trunk = trunk, head = head }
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
