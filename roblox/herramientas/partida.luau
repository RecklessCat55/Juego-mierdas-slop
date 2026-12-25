--!nocheck
--[[
	La prueba de diversión (docs/PRUEBA.md): juega una persona de partidas/<proyecto>.personas
	y guarda la partida segundo a segundo, las medidas y los fotogramas. La lanza partida.sh:
		lune run herramientas/partida.luau <proyecto> <persona> <minutos|a-b,c-d|-> <desde> <salida>
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Instancia = require("./mundo/instancia")
local Partida = require("./mundo/partida")
local Reloj = require("./mundo/reloj")
local Tipos = require("./mundo/tipos")
local Volcado = require("./mundo/volcado")

local proyecto, quien, minutos, desde, salida = table.unpack(process.args)

-- con los identificadores a 0 la tienda no vende nada: se inventan (como en jugar.luau)
do
	local ruta = proyecto .. "/src/shared/ProductIds.luau"
	local n, lineas = 5000, {}
	for linea in string.gmatch(fs.readFile(ruta), "[^\n]+") do
		linea = string.gsub(linea, "([%w_]+) = 0", function(clave)
			n += 1
			return `{clave} = {n}`
		end)
		table.insert(lineas, linea)
	end
	Partida.fuentes[ruta] = table.concat(lineas, "\n")
end

local juego = (require :: any)(`./partidas/{proyecto}.personas`)
local persona = assert(juego.personas[quien], "persona desconocida: " .. tostring(quien))

local ventanas = persona.ventanas
if minutos and minutos ~= "-" then
	ventanas = {}
	if string.find(minutos, "-") then
		for a, b in string.gmatch(minutos, "([%d%.]+)-([%d%.]+)") do
			table.insert(ventanas, { tonumber(a), tonumber(b) })
		end
	else
		local de = tonumber(desde) or 0
		ventanas = { { de, de + tonumber(minutos) } }
	end
end
local final = persona.total or 0
for _, v in ventanas do
	final = math.max(final, v[2])
end

local marcosDir = `{salida}/{quien}_marcos`
if fs.isDir(marcosDir) then
	fs.removeDir(marcosDir)
end
fs.writeDir(marcosDir)

local P = {
	quien = quien,
	ventanas = ventanas,
	final = final * 60,
	rng = Tipos.Random.new(persona.semilla),
	segundos = {},
	eventos = {},
	decisiones = {},
	tiradas = {},
	toques = {},
	novedades = {},
	porMinuto = {},
	marcos = {},
	grabando = false,
}
local conocidas = {}

function P.entra(opciones)
	-- nadie paga con Robux en la prueba: los avisos de compra se cancelan
	P.p = Partida.nueva(proyecto, {
		creador = 1001,
		semilla = persona.semilla,
		nube = opciones.nube,
		epoca = opciones.epoca,
		compra = function()
			return false
		end,
	})
	P.p:corre(2)
	P.c = P.p:entra({ nombre = "Ana", id = 1001, idioma = "es-es", dispositivo = Partida.DISPOSITIVOS[persona.dispositivo] })
	P.p:hasta(10, function()
		return P.c.listo and P.p:modulo(P.c, "Kit.Store").isLoaded()
	end)
	P.t0 = P.p:ahora()
	P.acc = { seg = 0, cartel = 0, marco = 0 }
	P.reloj = 0
	juego.engancha(P)
end

function P.t()
	return P.p:ahora() - P.t0
end
function P.publico(clave)
	return P.p:modulo(P.c, "Kit.Store").get(clave)
end
function P.datos()
	return P.p:modulo(P.c.servidor, "Kit.Data").get(P.c.jugadorServidor)
end
function P.modulo(camino)
	return P.p:modulo(P.c, camino)
end
function P.como(fn)
	P.p:como(P.c, fn)
end
function P.enVentana(t)
	for i, v in P.ventanas do
		if t >= v[1] * 60 and t < v[2] * 60 then
			return i
		end
	end
	return nil
end
function P.decide(tipo)
	table.insert(P.decisiones, { t = P.t(), tipo = tipo })
end
function P.evento(tipo, tam)
	table.insert(P.eventos, { t = P.t(), que = tipo, tam = tam })
	if P.grabando and not conocidas[tipo] then
		conocidas[tipo] = true
		P.fotoEn(0.7, tipo)
	end
end
function P.nuevo(clave)
	if not P.novedades[clave] then
		P.novedades[clave] = P.t()
	end
end
local pendientes = {}
function P.fotoEn(dentro, motivo)
	table.insert(pendientes, { at = P.t() + dentro, motivo = motivo })
end
local function fotografia(motivo)
	local t = P.t()
	local archivo = `{marcosDir}/{string.format("%06d", math.floor(t * 10))}.json`
	fs.writeFile(archivo, Volcado.foto(P.c))
	table.insert(P.marcos, { t = t, archivo = archivo, motivo = motivo, linea = juego.linea(P) })
end

local function tick(dt)
	local t = P.t()
	P.grabando = P.enVentana(t) ~= nil
	juego.paso(P, dt)
	P.acc.seg += dt
	P.acc.cartel += dt
	P.acc.marco += dt
	if P.acc.seg >= 1 then
		P.acc.seg -= 1
		local s = juego.muestra(P)
		s.t = math.floor(t)
		table.insert(P.segundos, s)
		P.porMinuto[tostring(math.floor(t / 60))] = s.ganado
	end
	if P.grabando then
		if P.acc.cartel >= 0.5 then
			P.acc.cartel = 0
			juego.carteles(P)
		end
		if P.acc.marco >= 2 then
			P.acc.marco = 0
			fotografia()
		end
		for i = #pendientes, 1, -1 do
			if t >= pendientes[i].at then
				fotografia(pendientes[i].motivo)
				table.remove(pendientes, i)
			end
		end
	end
end

function P.corre(segundos)
	local hasta = P.p:ahora() + segundos
	while P.p:ahora() < hasta - 1e-6 do
		P.p:paso(P.p.dt)
		tick(P.p.dt)
	end
end
function P.hasta(limite, fn)
	local tope = P.p:ahora() + limite
	while not fn() do
		if P.p:ahora() >= tope then
			return false
		end
		P.corre(P.p.dt)
	end
	return true
end
function P.azar(a, b)
	return a + (b - a) * P.rng:NextNumber()
end
--- Lo que tarda una persona en reaccionar.
function P.reacciona()
	P.corre(P.azar(0.25, 0.6))
end
--- Toca un botón como un dedo: tarda, a veces falla el blanco, y se apunta si hizo algo.
function P.toca(boton, tipo)
	P.reacciona()
	if not boton then
		return false
	end
	local antes, resultado = juego.firma(P), juego.resultado(P)
	local dio = false
	if P.rng:NextNumber() >= persona.fallo then
		dio = P.c:pulsa(boton)
	end
	P.corre(0.4)
	local efecto = dio and juego.firma(P) ~= antes
	table.insert(P.toques, { t = P.t(), efecto = efecto, tipo = tipo, que = P.c:texto(boton), dio = dio })
	-- un toque a ciegas sólo es decisión si cambia algo más que la ventana abierta
	if efecto and tipo and (tipo ~= "toque" or juego.resultado(P) ~= resultado) then
		P.decide(tipo)
	end
	return efecto
end

persona.juega(P)

local medidas = juego.medidas(P)
local elegidos = juego.elige(P)
local problemas = {}
for _, grupo in { P.p.fallos, P.p.avisos } do
	for _, texto in grupo do
		table.insert(problemas, string.sub(texto, 1, 300))
	end
end
fs.writeFile(
	`{salida}/{quien}.json`,
	serde.encode("json", {
		persona = quien,
		semilla = persona.semilla,
		dispositivo = persona.dispositivo,
		ventanas = ventanas,
		medidas = medidas,
		problemas = problemas,
		marcos = elegidos,
		porMinuto = P.porMinuto,
		segundos = P.segundos,
		eventos = P.eventos,
		tiradas = P.tiradas,
		decisiones = P.decisiones,
		toques = P.toques,
	})
)
print(`{quien}: {math.floor(P.t())} s jugados, {#P.tiradas} tiradas, {#P.marcos} fotogramas, {#problemas} errores`)
