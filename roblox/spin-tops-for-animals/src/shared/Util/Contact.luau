--!strict
--[[
	Contacto de verdad: un solo sitio con los radios, para servidor y cliente. Se
	miden sobre el propio dibujo (AnimalArt y TopArt), así que lo que se ve tocar,
	toca. Pura.

	Las escalas de pintado también viven aquí: quien dibuje un animal usa
	`size.scale * Contact.ANIMAL_SCALE`, y una peonza `Contact.TOP_SCALE`.
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Species = require(Shared.Species)
local AnimalArt = require(Shared.Art.AnimalArt)
local TopArt = require(Shared.Art.TopArt)
local Make = require(Shared.Kit.Make)

local Layout = require(script.Parent.Layout)

local Contact = {}

Contact.ANIMAL_SCALE = 1.15
Contact.TOP_SCALE = 1.35
--- recargas y champiñones: quien los pinte, que ocupen este radio en planta
Contact.PICKUP_RADIUS = 2.2
Contact.BUMPER_RADIUS = 2.4
--- cara interior de los bordillos laterales, y de los pilares del muro
Contact.FENCE_X = Config.World.laneWidth / 2
Contact.PILLAR_X = Config.World.laneWidth / 2 - 1.5
--- media profundidad de los pilares y de los ladrillos del muro
Contact.PILLAR_DEPTH = 4.5
Contact.BRICK_DEPTH = 2

--- Para que un adorno (cola, orejas, alas, cuernos…) no cuente como cuerpo: una
--- pieza cuenta si abulta al menos esta fracción de la mayor pieza opaca.
local BODY_SHARE = 0.15

type Piece = Make.Piece

--- Las 8 esquinas de una pieza, en planta.
local function corners(piece: Piece, visit: (x: number, z: number) -> ())
	local turn = piece.r
	local frame = CFrame.new(piece.p)
	if turn then
		frame *= CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
	end
	local half = piece.z / 2
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local at = frame * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
				visit(at.X, at.Z)
			end
		end
	end
end

local bodies: { [number]: number } = {}

--- Medio ancho en planta del cuerpo de una especie a escala 1: la media entre su
--- semiancho y su semifondo (el animal gira, así que el contacto es un círculo).
local function bodyRadius(species: number): number
	local found = bodies[species]
	if found then
		return found
	end
	local pieces = AnimalArt.pieces(Species.list[species], 1)
	local biggest = 0
	for _, piece in pieces do
		if (piece.t or 0) < 0.5 then
			biggest = math.max(biggest, piece.z.X * piece.z.Y * piece.z.Z)
		end
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, piece in pieces do
		if (piece.t or 0) < 0.5 and piece.z.X * piece.z.Y * piece.z.Z >= biggest * BODY_SHARE then
			corners(piece, function(x: number, z: number)
				x0, x1 = math.min(x0, x), math.max(x1, x)
				z0, z1 = math.min(z0, z), math.max(z1, z)
			end)
		end
	end
	local radius = (x1 - x0 + z1 - z0) / 4
	bodies[species] = radius
	return radius
end

--- Radio de un animal tal como se pinta. `species` es el índice en Species.list y
--- `size` el índice en Species.SIZES.
function Contact.animalRadius(species: number, size: number): number
	return bodyRadius(species) * Species.SIZES[size].scale * Contact.ANIMAL_SCALE
end

local tops: { [string]: number } = {}

--- Radio de una peonza: como gira, cuenta lo que más se aleja de su eje.
function Contact.topRadius(topId: string, scale: number?): number
	local radius = tops[topId]
	if not radius then
		local most = 0
		for _, piece in TopArt.pieces(topId) do
			-- discos tumbados y bolas son redondos: sus «esquinas» no existen
			if piece.s == "ball" or piece.s == "cyl" then
				local at = piece.p
				most = math.max(most, math.sqrt(at.X * at.X + at.Z * at.Z) + piece.z.Z / 2)
			else
				corners(piece, function(x: number, z: number)
					most = math.max(most, math.sqrt(x * x + z * z))
				end)
			end
		end
		radius = most
		tops[topId] = most
	end
	return (radius :: number) * (scale or Contact.TOP_SCALE)
end

--- Primer contacto de un punto que va en línea recta de (x0, z0) a (x1, z1) contra
--- un círculo de centro (cx, cz) y radio `r` (la SUMA de los dos radios).
--- Devuelve (x, z, fracción del recorrido) o nil. Si ya sale solapado y va hacia
--- dentro, el contacto es el propio punto de salida; si se aleja, no hay contacto.
function Contact.sweep(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	cx: number,
	cz: number,
	r: number
): (number?, number?, number?)
	local dx, dz = x1 - x0, z1 - z0
	local ox, oz = x0 - cx, z0 - cz
	local a = dx * dx + dz * dz
	local b = ox * dx + oz * dz
	local c = ox * ox + oz * oz - r * r
	if c <= 0 then
		if b < 0 then
			return x0, z0, 0
		end
		return nil, nil, nil
	end
	local disc = b * b - a * c
	if a <= 0 or b >= 0 or disc < 0 then
		return nil, nil, nil
	end
	local f = (-b - math.sqrt(disc)) / a
	if f > 1 then
		return nil, nil, nil
	end
	return x0 + dx * f, z0 + dz * f, f
end

--- Cara del muro de una zona, del lado de la peonza.
function Contact.wallFace(zone: number): number
	return Layout.wallZ(zone) - Contact.BRICK_DEPTH
end

--- Hasta dónde puede estar el CENTRO de una peonza de radio `r` que juega en `zone`
--- y está a la altura `z`: (|x| máximo, z mínimo, z máximo). `wall` = muro en pie.
function Contact.bounds(zone: number, z: number, r: number, wall: boolean): (number, number, number)
	local back = Layout.wallZ(zone - 1)
	local ahead = Layout.wallZ(zone)
	-- junto a los pilares del arco hay menos sitio
	local pillars = z + r > ahead - Contact.PILLAR_DEPTH or z - r < back + Contact.PILLAR_DEPTH
	local maxX = (if pillars then Contact.PILLAR_X else Contact.FENCE_X) - r
	local maxZ = if wall then Contact.wallFace(zone) - r else ahead + 3
	return maxX, back + 3, maxZ
end

return Contact
