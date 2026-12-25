--!nocheck
--[[
	Juega de verdad a un proyecto, sin Studio: levanta servidores y clientes simulados
	(herramientas/mundo) y pasa las partidas de herramientas/partidas.

		cd roblox && lune run herramientas/jugar.luau spin-tops-for-animals [filtro | 1/3]

	El filtro es parte del nombre de una partida; «1/3» pasa el primer tercio (para
	repartirlas entre varios procesos).

	Sale con código 1 si alguna partida falla. Cualquier error, warn() o miembro
	obsoleto que aparezca durante una partida cuenta como fallo.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")

local Instancia = require("./mundo/instancia")
local Partida = require("./mundo/partida")

local proyecto, filtro = process.args[1], process.args[2]
assert(proyecto, "uso: lune run herramientas/jugar.luau <proyecto> [filtro]")

-- con los identificadores a 0 la tienda no vende nada: en las pruebas se inventan
local ids = { passes = {}, products = {} }
do
	local ruta = proyecto .. "/src/shared/ProductIds.luau"
	local n = 5000
	local grupo = nil
	local lineas = {}
	for linea in string.gmatch(fs.readFile(ruta), "[^\n]+") do
		grupo = string.match(linea, "(passes) =") or string.match(linea, "(products) =") or grupo
		linea = string.gsub(linea, "([%w_]+) = 0", function(clave)
			n += 1
			ids[grupo][clave] = n
			return `{clave} = {n}`
		end)
		table.insert(lineas, linea)
	end
	Partida.fuentes[ruta] = table.concat(lineas, "\n")
end

local t = { proyecto = proyecto, ids = ids, DISPOSITIVOS = Partida.DISPOSITIVOS }
local casos = {}
local partidas, problemas, tolerados = {}, {}, {}

function t.caso(nombre, fn)
	table.insert(casos, { nombre = nombre, fn = fn })
end
function t.nueva(opciones)
	local p = Partida.nueva(proyecto, opciones or {})
	table.insert(partidas, p)
	return p
end
--- Avisos o errores que esa partida provoca a propósito (patrón de Lua).
function t.tolera(patron)
	table.insert(tolerados, patron)
end
function t.vale(condicion, texto)
	if not condicion then
		table.insert(problemas, texto)
	end
	return condicion
end
function t.igual(a, b, texto)
	return t.vale(a == b, `{texto}: {a} en vez de {b}`)
end
function t.cerca(a, b, margen, texto)
	return t.vale(math.abs(a - b) <= margen, `{texto}: {a} en vez de {b} ± {margen}`)
end
--- Datos vivos de alguien en su servidor.
function t.datos(p, c)
	return p:modulo(c.servidor, "Kit.Data").get(c.jugadorServidor)
end
--- Orden de prueba (/gm …) por el mismo camino que usa quien desarrolla.
function t.orden(p, c, linea)
	local Cheats = p:modulo(c.servidor, "Kit.Cheats")
	p:como(c.servidor, function()
		Cheats.run(c.jugadorServidor, linea)
	end)
end
function t.publico(p, c, clave)
	return p:modulo(c, "Kit.Store").get(clave)
end

require("./partidas/comun")(t)
local propias = `./partidas/{proyecto}`
if fs.isFile(`herramientas/partidas/{proyecto}.luau`) then
	(require :: any)(propias)(t)
end

--- En Roblox el contorno de un texto tiene SU transparencia: texto fundido con el borde a
--- la vista es un fantasma que se queda en pantalla. Ninguna partida puede dejar uno.
local CON_TEXTO = { TextLabel = true, TextButton = true, TextBox = true }
local function fantasmas(p, problemas)
	for _, c in p.clientes do
		for _, o in Instancia.descendientes(c.guiJugador, {}) do
			if not CON_TEXTO[o.__c.nombre] or o.Text == "" or o.TextTransparency < 0.99 then
				continue
			end
			local borde = o.TextStrokeTransparency < 0.99
			for _, h in o.__h do
				if h.__c.nombre == "UIStroke" and h.Enabled and h.ApplyStrokeMode.Name == "Contextual" then
					borde = borde or h.Transparency < 0.99
				end
			end
			if borde then
				local ruta, actual = {}, o
				while actual and actual ~= c.guiJugador do
					table.insert(ruta, 1, actual.Name)
					actual = actual.__padre
				end
				table.insert(problemas, `texto fantasma (invisible con borde): {table.concat(ruta, ".")} «{o.Text}»`)
			end
		end
	end
end

local function tolerado(texto)
	for _, patron in tolerados do
		if string.find(texto, patron) then
			return true
		end
	end
	return false
end

local malos, hechos = 0, 0
local inicio = os.clock()
local parte, partes = string.match(filtro or "", "^(%d+)/(%d+)$")
for numero, caso in casos do
	if parte then
		if numero % tonumber(partes) ~= tonumber(parte) - 1 then
			continue
		end
	elseif filtro and not string.find(string.lower(caso.nombre), string.lower(filtro), 1, true) then
		continue
	end
	hechos += 1
	partidas, problemas, tolerados = {}, {}, {}
	table.clear(Instancia.obsoletos)
	local antes = os.clock()
	local ok, err = xpcall(caso.fn, function(e)
		return `{e}\n{debug.traceback()}`
	end)
	if not ok then
		table.insert(problemas, "la partida se ha roto: " .. tostring(err))
	end
	for _, p in partidas do
		for _, grupo in { p.fallos, p.avisos } do
			for _, texto in grupo do
				if not tolerado(texto) then
					table.insert(problemas, texto)
				end
			end
		end
	end
	for _, p in partidas do
		fantasmas(p, problemas)
	end
	for que, veces in Instancia.obsoletos do
		table.insert(problemas, `usa algo obsoleto: {que} ({veces} veces)`)
	end
	print(string.format("%s %s (%.1f s)", if #problemas == 0 then "✓" else "✗", caso.nombre, os.clock() - antes))
	for i = 1, math.min(#problemas, 12) do
		print("    " .. string.sub(problemas[i], 1, 700))
	end
	malos += if #problemas > 0 then 1 else 0
end
print(string.format("%s: %d partidas, %d con fallos (%.1f s)", proyecto, hechos, malos, os.clock() - inicio))
if malos > 0 or hechos == 0 then
	process.exit(1)
end
