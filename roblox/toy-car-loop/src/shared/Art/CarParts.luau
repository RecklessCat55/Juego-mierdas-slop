--!strict
--[[
	Con qué se monta un coche (el diseño, en docs/COCHES.md). El coche pisa en y = 0,
	mira a −Z (el morro) y +X es un costado. Un modelo es una función que devuelve:

	  paint  la carrocería: el acabado la tiñe conservando claros y oscuros
	  trim   cara, luces y adornos: no cambian con el acabado
	  rim, spoke, tire   colores de la llanta, del radio y de la goma
	  front, rear        sólo si el objeto pide otras ruedas (ver P.FRONT y P.REAR)

	Las ruedas las pone el montaje; el modelo sólo les hace las aletas.

	Presupuesto sin ruedas (ellas gastan 12 piezas, 10 con `through`; 4 en el
	ligero): 18 en Común y Raro, 26 en Épico y Legendario, 34 en Mítico y Secreto
	(2 más con `through`); y 10 en el ligero, que es lo que queda tras quitar las
	piezas `d`. Lo comprueba CarArt.spec.

	Trucos: una pieza que atraviesa el coche de lado a lado se ve en los dos costados
	y cuenta una vez; un óvalo (E) grande redondea morros y techos; dos piezas en el
	mismo plano se separan 0,04 para que no parpadeen.
]]

local Make = require(script.Parent.Parent.Kit.Make)

export type Piece = Make.Piece
--- diámetro, ancho, distancia del centro a cada costado y sitio a lo largo
export type Wheel = { d: number, w: number, x: number, z: number }
--- A qué parte del coche pertenece una pieza; las fusiones cambian grupos enteros.
export type Group = "body" | "face" | "crown" | "tail" | "side" | "wheel"
--- Dónde apoya cada grupo en esta carrocería (`flank` es el costado derecho, +X) y lo
--- ancha que es, para escalar lo que venga de otra.
export type Mount = { roof: Vector3, rear: Vector3, flank: Vector3, nose: Vector3, width: number }
export type Model = {
	paint: { Piece },
	trim: { Piece },
	mount: Mount?,
	front: Wheel?,
	rear: Wheel?,
	tire: string?,
	rim: string?,
	spoke: string?,
	--- llanta pasante: una pieza por eje en vez de dos. Sólo si la carrocería baja
	--- hasta y ≈ 0,75 y tapa el centro, para que no se vea un eje
	through: boolean?,
}

local P = {}

--- Postura de coche trucado: detrás, más grandes.
P.FRONT = { d = 2.1, w = 1.1, x = 2.55, z = -2.45 } :: Wheel
P.REAR = { d = 2.6, w = 1.3, x = 2.62, z = 2.35 } :: Wheel

P.BLACK = "1C1530"
P.WHITE = "FFFFFF"
P.CHROME = "D9E2F2"
P.RED = "FF2A45"
local TIRE = "26212F"

local NEON = Enum.Material.Neon

-- ---------------------------------------------------------------- formas
--- bloque: centro, tamaño, color, giro en grados, material
function P.B(
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
	turn: Vector3?,
	material: Enum.Material?
): Piece
	return { z = Vector3.new(sx, sy, sz), p = Vector3.new(x, y, z), c = Color3.fromHex(color), r = turn, m = material }
end
local B = P.B

--- óvalo: capós, techos, aletas, ojos. Nunca Neon.
function P.E(x: number, y: number, z: number, sx: number, sy: number, sz: number, color: string, turn: Vector3?): Piece
	local piece = B(x, y, z, sx, sy, sz, color, turn)
	piece.s = "egg"
	return piece
end
local E = P.E

--- cuña: alta por detrás (+Z)
function P.W(x: number, y: number, z: number, sx: number, sy: number, sz: number, color: string, turn: Vector3?): Piece
	local piece = B(x, y, z, sx, sy, sz, color, turn)
	piece.s = "wedge"
	return piece
end

function P.ball(x: number, y: number, z: number, d: number, color: string, material: Enum.Material?): Piece
	local piece = B(x, y, z, d, d, d, color, nil, material)
	piece.s = "ball"
	return piece
end

local function cylinder(
	length: number,
	d: number,
	x: number,
	y: number,
	z: number,
	color: string,
	turn: Vector3?,
	material: Enum.Material?
): Piece
	local piece = B(x, y, z, length, d, d, color, turn, material)
	piece.s = "cyl"
	return piece
end

--- cilindro tumbado de lado a lado
function P.CX(length: number, d: number, x: number, y: number, z: number, color: string, m: Enum.Material?): Piece
	return cylinder(length, d, x, y, z, color, nil, m)
end
local CX = P.CX

--- cilindro de pie; `lean` lo vence hacia −X y `back` hacia atrás
function P.CY(
	length: number,
	d: number,
	x: number,
	y: number,
	z: number,
	color: string,
	m: Enum.Material?,
	lean: number?,
	back: number?
): Piece
	return cylinder(length, d, x, y, z, color, Vector3.new(back or 0, 0, 90 + (lean or 0)), m)
end

--- cilindro a lo largo del coche; `up` levanta el morro
function P.CZ(
	length: number,
	d: number,
	x: number,
	y: number,
	z: number,
	color: string,
	m: Enum.Material?,
	up: number?
): Piece
	return cylinder(length, d, x, y, z, color, Vector3.new(up or 0, 90, 0), m)
end
local CZ = P.CZ

--- barra de un punto a otro: huesos de ala, rabos, bigotes
function P.rod(from: Vector3, to: Vector3, width: number, color: string, material: Enum.Material?): Piece
	local mid = (from + to) / 2
	local piece = B(mid.X, mid.Y, mid.Z, width, width, (to - from).Magnitude, color, nil, material)
	local rx, ry, rz = CFrame.lookAt(from, to):ToEulerAnglesXYZ()
	piece.r = Vector3.new(math.deg(rx), math.deg(ry), math.deg(rz))
	return piece
end

-- ---------------------------------------------------------------- listas
function P.join(...: { Piece }): { Piece }
	local all: { Piece } = {}
	for i = 1, select("#", ...) do
		for _, piece in (select(i, ...)) do
			table.insert(all, piece)
		end
	end
	return all
end

function P.named(piece: Piece, name: string): Piece
	piece.n = name
	return piece
end

--- Marca como detalle: el modelo ligero no las lleva.
function P.detail(list: { Piece }): { Piece }
	for _, piece in list do
		piece.d = true
	end
	return list
end

--- Marca el grupo de unas piezas. Sin marcar cuentan como "body".
function P.group(name: Group, list: { Piece }): { Piece }
	for _, piece in list do
		piece.g = name
	end
	return list
end

--- La misma pieza en los dos costados: `make(-1)` y `make(1)`.
function P.both(make: (side: number) -> Piece): { Piece }
	return { make(-1), make(1) }
end

-- ---------------------------------------------------------------- cara
export type Eyes = {
	--- centro de cada ojo: (±x, y, z); z es el centro del blanco
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	--- color del párpado; sin él, ojo abierto
	lid: string?,
	--- cuánto tapa el párpado (0 a 0,6)
	shut: number?,
	--- giro en grados: positivo enfadado, negativo tierno
	tilt: number?,
	--- color de la ceja
	brow: string?,
	--- ojo de color que brilla (Mítico y Secreto) con pupila de gato
	iris: string?,
	--- destello en la pupila (coches caros)
	glint: boolean?,
	--- el blanco es detalle: en ligero quedan sólo las pupilas (ojos de botón)
	beady: boolean?,
}

--- Ojos-faro. El párpado, la ceja y el destello son detalle.
function P.eyes(e: Eyes): { Piece }
	local list: { Piece } = {}
	local depth = e.w * 0.6
	local front = e.z - depth / 2
	for side = -1, 1, 2 do
		local x = side * e.x
		local white: Piece
		if e.iris then
			white = CZ(depth, math.min(e.w, e.h), x, e.y, e.z, e.iris, NEON)
		else
			white = E(x, e.y, e.z, e.w, e.h, depth, P.WHITE)
		end
		white.d = e.beady
		table.insert(list, P.named(white, "Eye"))
		local pupil = if e.iris
			then B(x - side * e.w * 0.04, e.y, front - 0.03, e.w * 0.17, e.h * 0.72, 0.1, P.BLACK)
			else E(x - side * e.w * 0.07, e.y - e.h * 0.07, front + 0.04, e.w * 0.56, e.h * 0.62, 0.26, P.BLACK)
		table.insert(list, P.named(pupil, "Pupil"))
		if e.glint then
			local shine = P.ball(x - side * e.w * 0.07 - 0.12, e.y + e.h * 0.1, front - 0.11, e.w * 0.17, P.WHITE, NEON)
			shine.d = true
			table.insert(list, shine)
		end
		local turn = Vector3.new(0, 0, side * (e.tilt or 0))
		if e.lid then
			-- un óvalo algo mayor que el ojo, del que sólo asoma el borde de abajo
			local shut = e.shut or 0.28
			local lid = E(x, e.y + e.h * (0.56 - shut), e.z - 0.03, e.w * 1.08, e.h * 0.5, depth * 1.2, e.lid, turn)
			lid.d = true
			table.insert(list, lid)
		end
		if e.brow then
			local brow = B(x, e.y + e.h * 0.52, front + 0.05, e.w * 1.15, e.h * 0.2, 0.4, e.brow, turn)
			brow.d = true
			table.insert(list, brow)
		end
	end
	return P.group("face", list)
end

--- Dos pilotos rojos, redondos, mirando atrás.
function P.tails(x: number, y: number, z: number, d: number): { Piece }
	return P.group(
		"tail",
		P.detail(P.both(function(side)
			return P.named(CZ(0.24, d, side * x, y, z, P.RED, NEON), "Tail")
		end))
	)
end

-- ---------------------------------------------------------------- aletas
--- Arco sobre una rueda (`side` −1 o 1). `grow` lo engorda.
function P.fender(wheel: Wheel, side: number, color: string, grow: number?): Piece
	local g = grow or 1
	return E(
		side * (wheel.x - 0.05),
		wheel.d * 0.88,
		wheel.z,
		(wheel.w + 0.3) * g,
		wheel.d * 0.54 * g,
		wheel.d * 1.2 * g,
		color
	)
end

--- Un solo óvalo que hace los dos arcos de un eje: de lado a lado del coche. Gasta
--- la mitad que dos `fender`, pero la carrocería tiene que taparle el centro y
--- llegar hasta wheel.z ∓ 0,6·d, o asoma por el morro o la culata.
function P.arch(wheel: Wheel, color: string, grow: number?): Piece
	local g = grow or 1
	return E(0, wheel.d * 0.93, wheel.z, 2 * wheel.x + wheel.w + 0.34, wheel.d * 0.54 * g, wheel.d * 1.2 * g, color)
end

-- ---------------------------------------------------------------- ruedas
--- Goma, llanta y radio. El radio va cruzado, distinto en cada rueda. En el modelo
--- ligero quedan sólo las gomas.
function P.wheels(model: Model, shine: boolean): { Piece }
	local list: { Piece } = {}
	local tire, rim = model.tire or TIRE, model.rim or P.CHROME
	local lit = if shine then NEON else nil
	for i, wheel in { model.front or P.FRONT, model.rear or P.REAR } do
		local y, cap = wheel.d / 2, wheel.d * (if model.through then 0.48 else 0.56)
		for side = -1, 1, 2 do
			table.insert(list, P.named(CX(wheel.w, wheel.d, side * wheel.x, y, wheel.z, tire), "Wheel"))
			if not model.through then
				local disc = CX(wheel.w + 0.14, cap, side * wheel.x, y, wheel.z, rim, lit)
				disc.d = true
				table.insert(list, disc)
			end
			local face = side * (wheel.x + wheel.w / 2 + 0.11)
			local turn = Vector3.new(side * 25 + i * 40, 0, 0)
			local spoke = B(face, y, wheel.z, 0.1, cap * 0.9, cap * 0.26, model.spoke or P.BLACK, turn)
			spoke.d = true
			table.insert(list, spoke)
		end
		if model.through then
			local disc = CX(2 * wheel.x + wheel.w + 0.14, cap, 0, y, wheel.z, rim, lit)
			disc.d = true
			table.insert(list, disc)
		end
	end
	return P.group("wheel", list)
end

-- ---------------------------------------------------------------- modelos sin rehacer
--- Ojos de los modelos sin rehacer: dos bolas a `half` del centro. Se va con ellos.
function P.oldEyes(half: number, y: number, z: number, d: number, glint: boolean?): { Piece }
	local list: { Piece } = {}
	for side = -1, 1, 2 do
		table.insert(list, P.named(P.ball(side * half, y, z, d, P.WHITE), "Eye"))
		table.insert(list, P.named(P.ball(side * half * 0.94, y - d * 0.03, z - d * 0.34, d * 0.6, P.BLACK), "Pupil"))
		if glint then
			table.insert(
				list,
				P.ball(side * half * 0.94 - d * 0.12, y + d * 0.13, z - d * 0.62, d * 0.2, P.WHITE, NEON)
			)
		end
	end
	return P.group("face", list)
end

--- Para los modelos que aún no se han rehecho: ruedas como antes (unidas por el eje)
--- y versión ligera automática (la cara y las piezas más grandes). Se borra cuando no
--- quede ninguno.
function P.legacy(model: Model, axle: number?): Model
	local z = axle or 2.5
	model.front = { d = 2.1, w = 1.1, x = 2.2, z = -z }
	model.rear = { d = 2.5, w = 1.2, x = 2.25, z = z }
	model.through = true
	model.mount = {
		roof = Vector3.new(0, 4.3, 0),
		rear = Vector3.new(0, 2.5, 3.4),
		flank = Vector3.new(1.9, 2.6, 0),
		nose = Vector3.new(0, 2.5, -3.4),
		width = 3.8,
	}
	local face, rest = 0, {} :: { Piece }
	for _, piece in P.join(model.paint, model.trim) do
		if piece.n == "Eye" or piece.n == "Pupil" or piece.n == "Mouth" then
			face += 1
		else
			table.insert(rest, piece)
		end
	end
	table.sort(rest, function(a: Piece, b: Piece)
		return a.z.X * a.z.Y * a.z.Z > b.z.X * b.z.Y * b.z.Z
	end)
	for i = math.max(1, 11 - face), #rest do
		rest[i].d = true
	end
	return model
end

return P
