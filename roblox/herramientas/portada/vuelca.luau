--!nocheck
--[[
	Saca de un juego en marcha (simulado, con su código real) las piezas de los modelos
	que usan sus portadas y las guarda en un JSON.

		cd roblox && lune run herramientas/portada/vuelca.luau <proyecto> <salida.json>

	Qué modelos se sacan lo dice `juegos/<proyecto>/modelos.luau`: una función que recibe
	la partida y devuelve { [nombre] = instancia | lista de instancias } y, si quiere, una
	tabla de datos sueltos (paletas, posiciones…) para las escenas.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Espacio = require("../mundo/espacio")
local Instancia = require("../mundo/instancia")
local Partida = require("../mundo/partida")

local proyecto, salida = process.args[1], process.args[2]
assert(proyecto and salida, "uso: lune run herramientas/portada/vuelca.luau <proyecto> <salida.json>")

local FORMAS = { Block = "b", Ball = "o", Cylinder = "c", Wedge = "w", CornerWedge = "k" }

local function r(x)
	return math.round(x * 1000) / 1000
end
local function hex(c)
	local function canal(x)
		return math.round(math.clamp(x, 0, 1) * 255)
	end
	return string.format("#%02x%02x%02x", canal(c.R), canal(c.G), canal(c.B))
end

--- Una pieza con el mismo formato que mundo/volcado.luau (sirven también sus volcados).
local function pieza(p)
	local marco = { Espacio.marco(p):GetComponents() }
	for i, x in marco do
		marco[i] = r(x)
	end
	local material = p.Material.Name
	return {
		f = if p.__c.nombre == "WedgePart" then "w" else FORMAS[p.Shape.Name],
		z = { r(p.Size.X), r(p.Size.Y), r(p.Size.Z) },
		m = marco,
		c = hex(p.Color),
		t = if p.Transparency > 0 then r(p.Transparency) else nil,
		mat = if material ~= "SmoothPlastic" and material ~= "Plastic" then material else nil,
		n = if p.Name ~= "Part" then p.Name else nil,
	}
end

local function piezasDe(cosa)
	local lista = {}
	for _, origen in if cosa.__c then { cosa } else cosa do
		for _, d in Instancia.descendientes(origen, { origen }) do
			if Instancia.esUn(d, "BasePart") and d.Transparency < 1 and d.__c.nombre ~= "Terrain" then
				table.insert(lista, pieza(d))
			end
		end
	end
	return lista
end

local partida = Partida.nueva(proyecto, { creador = 1001 })
partida:corre(1)
local modelos, datos = (require :: any)(`./juegos/{proyecto}/modelos`)(partida, { hex = hex })

local final, total = {}, 0
for nombre, cosa in modelos do
	final[nombre] = piezasDe(cosa)
	total += #final[nombre]
end
for _, texto in partida.fallos do
	print("aviso del juego:", texto)
end
fs.writeFile(salida, serde.encode("json", { modelos = final, datos = datos or {} }))
print(`{proyecto}: {total} piezas`)
