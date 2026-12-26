--!strict
--[[
	Una partida simulada: un servidor (o varios) y los clientes que haga falta, con el
	código REAL del juego. Réplica de instancias y atributos, remotos con retraso y
	pérdidas, entrada de jugadores a destiempo, salidas, compras y cierre.

	    local Partida = require("./mundo/partida")
	    local p = Partida.nueva("spin-tops-for-animals", { studio = false })
	    local ana = p:entra({ nombre = "Ana" })
	    p:corre(30)
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

local Espacio = require("./espacio")
local Instancia = require("./instancia")
local Interfaz = require("./interfaz")
local Reloj = require("./reloj")
local Servicios = require("./servicios")
local Tipos = require("./tipos")

local roblox = Instancia.roblox
local Enum, Vector2, Vector3, CFrame = roblox.Enum, roblox.Vector2, roblox.Vector3, roblox.CFrame
local M = Instancia.metodos
local crear, extra, emitir, forzar = Instancia.crear, Instancia.extra, Instancia.emitir, Instancia.forzar

local Partida = {}
Partida.__index = Partida

export type Dispositivo = {
	vista: any,
	margen: { arriba: number, abajo: number, izquierda: number, derecha: number },
	tactil: boolean?,
	calma: boolean?,
}

--- Tamaños de pantalla de referencia (píxeles lógicos y zonas que tapa el sistema).
Partida.DISPOSITIVOS = {
	escritorio = { vista = Vector2.new(1280, 720), margen = { arriba = 58, abajo = 0, izquierda = 0, derecha = 0 } },
	monitor = { vista = Vector2.new(1920, 1080), margen = { arriba = 58, abajo = 0, izquierda = 0, derecha = 0 } },
	movil = {
		vista = Vector2.new(844, 390),
		margen = { arriba = 48, abajo = 21, izquierda = 44, derecha = 44 },
		tactil = true,
	},
	movilPequeno = {
		vista = Vector2.new(568, 320),
		margen = { arriba = 44, abajo = 0, izquierda = 0, derecha = 0 },
		tactil = true,
	},
	tableta = {
		vista = Vector2.new(1024, 768),
		margen = { arriba = 58, abajo = 0, izquierda = 0, derecha = 0 },
		tactil = true,
	},
} :: { [string]: Dispositivo }

local REPLICAN = { "Workspace", "ReplicatedStorage", "Lighting", "Players", "SoundService", "StarterGui", "StarterPlayer" }
local SERVICIOS = {
	"Workspace",
	"Players",
	"Lighting",
	"ReplicatedFirst",
	"ReplicatedStorage",
	"ServerScriptService",
	"ServerStorage",
	"StarterGui",
	"StarterPack",
	"StarterPlayer",
	"SoundService",
	"TextChatService",
	"RunService",
	"TweenService",
	"HttpService",
	"DataStoreService",
	"MarketplaceService",
	"MessagingService",
	"SocialService",
	"AnalyticsService",
	"ConfigService",
	"AdService",
	"UserInputService",
	"GuiService",
	"ContextActionService",
	"CollectionService",
	"ContentProvider",
	"LocalizationService",
	"PolicyService",
	"Debris",
	"HapticService",
	"BadgeService",
	"TeleportService",
}

-- ---------------------------------------------------------------- mundos
local Mundo = {}
Mundo.__index = Mundo

function Mundo.fallo(self: any, texto: string)
	self.partida:anota("fallos", `[{self.nombre} {string.format("%.1f", Reloj.ahora)} s] {texto}`)
end
function Mundo.aviso(self: any, texto: string)
	self.partida:anota("avisos", `[{self.nombre}] {texto}`)
end

local function globales(mundo: any): { [string]: any }
	local function salida(clase: string)
		return function(...)
			local partes = {}
			for i = 1, select("#", ...) do
				partes[i] = tostring((select(i, ...)))
			end
			mundo.partida:anota(clase, `[{mundo.nombre} {string.format("%.1f", Reloj.ahora)} s] {table.concat(partes, " ")}`)
		end
	end
	local reloj = table.clone(os) :: any
	reloj.clock = function()
		return Reloj.ahora
	end
	reloj.time = function(tabla: any?)
		return if tabla then os.time(tabla) else math.floor(Reloj.epoca + Reloj.ahora)
	end
	reloj.date = function(formato: string?, cuando: number?)
		return os.date(formato, cuando or math.floor(Reloj.epoca + Reloj.ahora))
	end
	return {
		game = mundo.juego,
		workspace = mundo.servicios.Workspace,
		Instance = {
			new = function(clase: any, padre: any?)
				return Instancia.nueva(mundo, clase, padre)
			end,
		},
		Enum = Enum,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		BrickColor = roblox.BrickColor,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Rect = roblox.Rect,
		Ray = roblox.Ray,
		Region3 = roblox.Region3,
		Font = roblox.Font,
		NumberRange = roblox.NumberRange,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		PhysicalProperties = roblox.PhysicalProperties,
		TweenInfo = Tipos.TweenInfo,
		RaycastParams = Tipos.RaycastParams,
		Random = Tipos.Random,
		task = Reloj.task,
		os = reloj,
		tick = function()
			return Reloj.epoca + Reloj.ahora
		end,
		time = function()
			return Reloj.ahora
		end,
		typeof = Tipos.de,
		type = Tipos.basico,
		print = salida("textos"),
		warn = salida("alertas"),
		_G = {},
		shared = {},
	}
end

--- require de un ModuleScript: una vez por mundo, con detección de ciclos.
function Mundo.requiere(self: any, modulo: any): any
	if not Instancia.es(modulo) or not Instancia.esUn(modulo, "ModuleScript") then
		error("Attempted to call require with invalid argument(s).", 2)
	end
	local hecho = self.modulos[modulo]
	if hecho == nil then
		self.modulos[modulo] = "…"
		local valores = table.pack(self:ejecuta(modulo))
		if valores.n ~= 1 then
			error(`Module code did not return exactly one value ({Instancia.ruta(modulo)})`, 2)
		end
		self.modulos[modulo] = { valores[1] }
		hecho = self.modulos[modulo]
	elseif hecho == "…" then
		error(`Requested module was required recursively: {Instancia.ruta(modulo)}`, 2)
	end
	return hecho[1]
end

--- El código se lee y compila al montar el árbol: dentro de un hilo simulado no se
--- puede tocar el disco (Lune lo haría asíncrono y se perdería el control del reloj).
local compilados: { [string]: any } = {}
--- fuentes de quita y pon para las pruebas: «…/src/shared/ProductIds.luau» → código
Partida.fuentes = {} :: { [string]: string }
local function compilar(archivo: string)
	local cambiada = Partida.fuentes[archivo]
	if cambiada then
		compilados[archivo] = luau.compile(cambiada, { optimizationLevel = 1, debugLevel = 1 })
	elseif not compilados[archivo] then
		compilados[archivo] = luau.compile(fs.readFile(archivo), { optimizationLevel = 1, debugLevel = 1 })
	end
end

function Mundo.ejecuta(self: any, guion: any): any
	local archivo = extra(guion).archivo
	assert(archivo, `{Instancia.ruta(guion)} no tiene código`)
	local codigo = compilados[archivo]
	local entorno = table.clone(self.globales)
	entorno.script = guion
	entorno.require = function(modulo: any)
		return self:requiere(modulo)
	end
	local corto = string.gsub(archivo, "^.-/src/", "")
	return luau.load(codigo, {
		debugName = corto,
		environment = entorno,
		injectGlobals = true,
		codegenEnabled = true,
	} :: any)()
end

local function nuevoMundo(partida: any, nombre: string, esServidor: boolean, opciones: any): any
	local mundo = setmetatable({
		nombre = nombre,
		partida = partida,
		esServidor = esServidor,
		opciones = opciones,
		nube = partida.nube,
		reloj = Reloj,
		servicios = {},
		modulos = {},
		tweens = {},
		pasos = {},
		cola = {},
		alCerrar = {},
		vivo = true,
		versionUi = 0,
		vigilados = {},
		sonidos = {},
		teclas = {},
	}, Mundo) :: any
	mundo.juego = crear(mundo, "DataModel", { Name = "Game" })
	for _, servicio in SERVICIOS do
		mundo.servicios[servicio] = crear(mundo, servicio, nil, mundo.juego)
	end
	crear(mundo, "Terrain", nil, mundo.servicios.Workspace)
	forzar(mundo.servicios.Workspace, "Terrain", mundo.servicios.Workspace.__h[1])
	mundo.alCambiar = function(objeto: any, prop: string, _valor: any)
		if Interfaz.afecta(objeto, prop) then
			mundo.versionUi += 1
		end
	end
	mundo.alMover = function(objeto: any)
		if objeto.__c.padres.JointInstance then
			Espacio.soldar(objeto)
		elseif objeto.__c.padres.GuiBase2d or objeto.__c.padres.UIBase then
			mundo.versionUi += 1
		end
	end
	mundo.globales = globales(mundo)
	return mundo
end

--- Entrega ordenada (fiable) de algo a otro mundo tras el retraso de red.
local function enviar(destino: any, retraso: number, fn: () -> ())
	local cola = destino.cola
	local ultimo = cola[#cola]
	local at = Reloj.ahora + retraso
	table.insert(cola, { at = if ultimo then math.max(at, ultimo.at) else at, fn = fn })
end

local function repartir(mundo: any)
	local cola = mundo.cola
	local n = 0
	while cola[n + 1] and cola[n + 1].at <= Reloj.ahora + 1e-9 do
		n += 1
		Reloj.lanzar(mundo, cola[n].fn)
	end
	if n > 0 then
		mundo.cola = table.move(cola, n + 1, #cola, 1, {})
	end
end

-- ---------------------------------------------------------------- réplica servidor → cliente
local replican: { [string]: boolean } = {}
for _, nombre in REPLICAN do
	replican[nombre] = true
end

local function replicado(objeto: any): boolean
	while objeto do
		local padre = objeto.__padre
		if padre and padre.__c.nombre == "DataModel" then
			return replican[objeto.__c.nombre] == true
		end
		objeto = padre
	end
	return false
end

local function foto(objeto: any): any
	objeto.__espejos = objeto.__espejos or {}
	local hijos = {}
	for i, h in objeto.__h do
		hijos[i] = foto(h)
	end
	return {
		origen = objeto,
		props = table.clone(objeto.__p),
		atributos = if objeto.__a then table.clone(objeto.__a) else false,
		archivo = objeto.__x and objeto.__x.archivo,
		hijos = hijos,
	}
end

local function aplicarProp(cliente: any, espejo: any, prop: string, valor: any)
	if Instancia.es(valor) then
		valor = valor.__espejos and valor.__espejos[cliente] or nil
	end
	forzar(espejo, prop, valor)
end

local function construir(cliente: any, f: any, padre: any?): any
	local hechos: { any } = {}
	local function alta(nodo: any, enPadre: any?): any
		local origen = nodo.origen
		local espejo = origen.__espejos[cliente]
		if not espejo then
			espejo = crear(cliente, origen.__c.nombre)
			origen.__espejos[cliente] = espejo
			cliente.origen[espejo] = origen
		end
		espejo.__a = nodo.atributos
		if nodo.archivo then
			extra(espejo).archivo = nodo.archivo
		end
		table.insert(hechos, { espejo, nodo })
		for _, h in nodo.hijos do
			alta(h, espejo)
		end
		if enPadre and espejo.__padre ~= enPadre then
			Instancia.ponerPadre(espejo, enPadre)
		end
		return espejo
	end
	local raiz = alta(f, nil)
	-- las referencias entre instancias, cuando ya existen todas
	for _, par in hechos do
		local espejo, nodo = par[1], par[2]
		for prop, valor in nodo.props do
			if Instancia.es(valor) then
				valor = valor.__espejos and valor.__espejos[cliente]
			end
			espejo.__p[prop] = valor
		end
		if espejo.__c.padres.JointInstance then
			Espacio.soldar(espejo)
		end
	end
	if padre then
		Instancia.ponerPadre(raiz, padre)
	end
	return raiz
end

local function prepararServidor(mundo: any)
	local propioCambiar, propioMover = mundo.alCambiar, mundo.alMover
	mundo.alCambiar = function(objeto: any, prop: string, valor: any)
		propioCambiar(objeto, prop, valor)
		if not objeto.__espejos then
			return
		end
		mundo.replicas += 1
		for _, cliente in mundo.clientes do
			enviar(cliente, mundo.partida.retraso, function()
				local espejo = objeto.__espejos[cliente]
				if espejo and not espejo.__muerta then
					aplicarProp(cliente, espejo, prop, valor)
				end
			end)
		end
	end
	mundo.alAtributo = function(objeto: any, nombre: string, valor: any)
		if not objeto.__espejos then
			return
		end
		mundo.replicas += 1
		for _, cliente in mundo.clientes do
			enviar(cliente, mundo.partida.retraso, function()
				local espejo = objeto.__espejos[cliente]
				if espejo and not espejo.__muerta then
					Instancia.ponerAtributo(espejo, nombre, valor)
				end
			end)
		end
	end
	mundo.alMover = function(objeto: any, viejo: any, nuevo: any)
		propioMover(objeto, viejo, nuevo)
		if #mundo.clientes == 0 then
			return
		end
		local era = viejo ~= nil and replicado(viejo)
		local es = nuevo ~= nil and replicado(nuevo)
		if es and not era then
			local f = foto(objeto)
			for _, cliente in mundo.clientes do
				enviar(cliente, mundo.partida.retraso, function()
					local padre = nuevo.__espejos and nuevo.__espejos[cliente]
					if padre then
						construir(cliente, f, padre)
					end
				end)
			end
		elseif era then
			for _, cliente in mundo.clientes do
				enviar(cliente, mundo.partida.retraso, function()
					local espejo = objeto.__espejos and objeto.__espejos[cliente]
					if not espejo or espejo.__muerta then
						return
					end
					if es then
						Instancia.ponerPadre(espejo, nuevo.__espejos[cliente])
					else
						Instancia.destruir(espejo)
						objeto.__espejos[cliente] = nil
						cliente.origen[espejo] = nil
					end
				end)
			end
		end
	end
end

-- ---------------------------------------------------------------- remotos
local function contar(partida: any, nombre: string, sentido: string, bytes: number)
	local tabla = partida.trafico
	local fila = tabla[nombre]
	if not fila then
		fila = { sentido = sentido, veces = 0, bytes = 0, maximo = 0 }
		tabla[nombre] = fila
	end
	fila.veces += 1
	fila.bytes += bytes
	fila.maximo = math.max(fila.maximo, bytes)
end

local function mismo(valor: any): any
	return valor
end

local function empaquetar(remoto: any, ...: any): (any, number, boolean)
	local args = table.pack(...)
	local bytes = 0
	local instancias = false
	for i = 1, args.n do
		local copia, peso = Tipos.viajar(args[i], function(objeto)
			instancias = true
			return objeto
		end, `{remoto.__p.Name}#{i}`)
		args[i] = copia
		bytes += peso
	end
	return args, bytes, instancias
end

local function traducir(args: any, mapa: (any) -> any): any
	local salida = { n = args.n }
	for i = 1, args.n do
		salida[i] = Tipos.viajar(args[i], mapa, "")
	end
	return salida
end

local function entregar(remoto: any, evento: string, fiable: boolean, args: any)
	local senal = Instancia.senalDe(remoto, evento, remoto.__c.busca[evento])
	if #senal.conexiones == 0 then
		if fiable then
			local x = extra(remoto)
			x.espera = x.espera or {}
			table.insert(x.espera, args)
			if #x.espera == 200 then
				remoto.__m:aviso(`Remote event invocation queue exhausted for {remoto.__p.Name}`)
			end
		end
		return
	end
	Reloj.disparar(senal, table.unpack(args, 1, args.n))
end

local function alEscuchar(evento: string)
	return function(remoto: any, senal: any)
		local x = remoto.__x
		if x and x.espera then
			local espera = x.espera
			x.espera = nil
			for _, args in espera do
				Reloj.lanzar(senal.dueno, function()
					Reloj.disparar(senal, table.unpack(args, 1, args.n))
				end)
			end
		end
		local _ = evento
	end
end
for _, clase in { "RemoteEvent", "UnreliableRemoteEvent" } do
	Instancia.alConectar[clase].OnClientEvent = alEscuchar("OnClientEvent")
	Instancia.alConectar[clase].OnServerEvent = alEscuchar("OnServerEvent")
end

local function alCliente(remoto: any, cliente: any, args: any, bytes: number, instancias: boolean, fiable: boolean)
	local partida = remoto.__m.partida
	contar(partida, remoto.__p.Name, "S2C", bytes)
	if not fiable then
		if bytes > 1000 then
			remoto.__m:aviso(`{remoto.__p.Name}: {bytes} bytes en un remoto no fiable (máximo 1000): se pierde`)
			return
		end
		if partida.azar:NextNumber() < partida.perdida then
			return
		end
	end
	enviar(cliente, partida.retraso, function()
		local espejo = remoto.__espejos and remoto.__espejos[cliente]
		if espejo then
			local final = if instancias
				then traducir(args, function(objeto)
					return objeto.__espejos and objeto.__espejos[cliente] or nil
				end)
				else traducir(args, mismo)
			entregar(espejo, "OnClientEvent", fiable, final)
		end
	end)
end

for _, clase in { "RemoteEvent", "UnreliableRemoteEvent" } do
	local fiable = clase == "RemoteEvent"
	M[clase].FireClient = function(self, jugador, ...)
		assert(self.__m.esServidor, "FireClient can only be called from the server")
		local cliente = extra(jugador).cliente
		if not cliente or cliente.muerto then
			return
		end
		local args, bytes, instancias = empaquetar(self, ...)
		alCliente(self, cliente, args, bytes, instancias, fiable)
	end
	M[clase].FireAllClients = function(self, ...)
		assert(self.__m.esServidor, "FireAllClients can only be called from the server")
		local args, bytes, instancias = empaquetar(self, ...)
		for _, cliente in self.__m.clientes do
			alCliente(self, cliente, args, bytes, instancias, fiable)
		end
	end
	M[clase].FireServer = function(self, ...)
		local cliente = self.__m
		assert(not cliente.esServidor, "FireServer can only be called from the client")
		local args, bytes, instancias = empaquetar(self, ...)
		contar(cliente.partida, self.__p.Name, "C2S", bytes)
		local remoto = cliente.origen[self]
		assert(remoto, `{self.__p.Name}: el remoto no viene del servidor`)
		enviar(cliente.servidor, cliente.partida.retraso, function()
			if cliente.muerto then
				return
			end
			local final = if instancias
				then traducir(args, function(objeto)
					return cliente.origen[objeto]
				end)
				else args
			local todo = table.pack(cliente.jugadorServidor, table.unpack(final, 1, final.n))
			entregar(remoto, "OnServerEvent", fiable, todo)
		end)
	end
end

-- ---------------------------------------------------------------- árbol del proyecto (Rojo)
local function esGuion(nombre: string): (string?, string?)
	for _, par in { { ".server.luau", "Script" }, { ".client.luau", "LocalScript" }, { ".luau", "ModuleScript" } } do
		if string.sub(nombre, -#par[1]) == par[1] then
			return string.sub(nombre, 1, -#par[1] - 1), par[2]
		end
	end
	return nil, nil
end

local function montar(mundo: any, camino: string, nombre: string, padre: any): any
	local clase, archivo = "Folder", nil
	for _, inicio in { "init.server.luau", "init.client.luau", "init.luau" } do
		if fs.isFile(camino .. "/" .. inicio) then
			archivo = camino .. "/" .. inicio
			local _, c = esGuion(inicio)
			clase = c :: string
			break
		end
	end
	local nodo = crear(mundo, clase, { Name = nombre })
	if archivo then
		compilar(archivo)
		extra(nodo).archivo = archivo
	end
	local entradas = fs.readDir(camino)
	table.sort(entradas)
	for _, entrada in entradas do
		local entero = camino .. "/" .. entrada
		if fs.isDir(entero) then
			montar(mundo, entero, entrada, nodo)
		elseif string.sub(entrada, 1, 5) ~= "init." then
			local corto, tipo = esGuion(entrada)
			if corto and tipo then
				local guion = crear(mundo, tipo, { Name = corto }, nodo)
				compilar(entero)
				extra(guion).archivo = entero
			end
		end
	end
	Instancia.ponerPadre(nodo, padre)
	return nodo
end

local function valorDe(clase: string, prop: string, valor: any): any
	local entrada = Instancia.clase(clase).busca[prop]
	assert(entrada and entrada.k == "p", `default.project.json: {clase}.{prop} no existe`)
	if entrada.cat == "Enum" then
		return (Enum :: any)[entrada.tipo][valor]
	elseif type(valor) == "table" then
		return (roblox :: any)[entrada.tipo].new(table.unpack(valor))
	end
	return valor
end

local function plantar(mundo: any, base: string, nodo: any, objeto: any)
	for clave, valor in nodo do
		if clave == "$properties" then
			for prop, crudo in valor do
				objeto.__p[prop] = valorDe(objeto.__c.nombre, prop, crudo)
			end
		elseif string.sub(clave, 1, 1) ~= "$" then
			if valor["$path"] then
				montar(mundo, base .. "/" .. valor["$path"], clave, objeto)
			else
				local hijo = mundo.servicios[clave] or M.Instance.FindFirstChild(objeto, clave)
				if not hijo then
					hijo = crear(mundo, valor["$className"] or clave, { Name = clave }, objeto)
				end
				plantar(mundo, base, valor, hijo)
			end
		end
	end
end

-- ---------------------------------------------------------------- partida
function Partida.nueva(proyecto: string, opciones: any?): any
	local o = opciones or {}
	Reloj.reiniciar()
	Reloj.diferido = o.diferido ~= false
	Reloj.epoca = o.epoca or Reloj.epoca
	math.randomseed(o.semilla or 12345)
	local self = setmetatable({
		proyecto = proyecto,
		opciones = o,
		nube = o.nube or Servicios.nube(),
		servidores = {},
		clientes = {},
		retraso = o.retraso or 0.05,
		perdida = o.perdida or 0.03,
		azar = Tipos.Random.new(o.semilla or 99),
		trafico = {},
		fallos = {},
		avisos = {},
		alertas = {},
		textos = {},
		vistos = {},
		estropeados = 0,
		dt = o.dt or 1 / 30,
	}, Partida)
	self:abre()
	return self
end

function Partida.anota(self: any, donde: string, texto: string)
	local clave = donde .. texto
	if (donde == "avisos" or donde == "fallos") and self.vistos[clave] then
		return
	end
	self.vistos[clave] = true
	table.insert(self[donde], texto)
	if self.opciones.habla and donde ~= "textos" then
		print(donde, texto)
	end
end

--- Abre un servidor nuevo (con la misma nube: datos, compras y mensajes compartidos).
function Partida.abre(self: any): any
	local n = #self.servidores + 1
	local mundo = nuevoMundo(self, if n == 1 then "servidor" else `servidor{n}`, true, self.opciones)
	mundo.jobId = `trabajo-{n}`
	mundo.clientes = {}
	mundo.replicas = 0
	prepararServidor(mundo)
	table.insert(self.servidores, mundo)
	local proyecto = serde.decode("json", fs.readFile(self.proyecto .. "/default.project.json"))
	plantar(mundo, self.proyecto, proyecto.tree, mundo.juego)
	for _, d in Instancia.descendientes(mundo.servicios.ServerScriptService, {}) do
		if d.__c.nombre == "Script" and d.Enabled then
			Reloj.lanzar(mundo, function()
				mundo:ejecuta(d)
			end)
		end
	end
	Reloj.vaciar()
	return mundo
end

local AVATAR = {
	{ "Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), "#FFD7A8" },
	{ "UpperTorso", Vector3.new(2, 1.6, 1), Vector3.new(0, 0.2, 0), "#3B82F6" },
	{ "LeftUpperArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), "#FFD7A8" },
	{ "RightUpperArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), "#FFD7A8" },
	{ "LeftUpperLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), "#1F2A44" },
	{ "RightUpperLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), "#1F2A44" },
}

--- Crea (o recrea) el personaje de un jugador en su punto de aparición.
function Mundo.personaje(self: any, jugador: any)
	local viejo = jugador.Character
	if viejo then
		emitir(jugador, "CharacterRemoving", viejo)
		Instancia.destruir(viejo)
	end
	local salida = jugador.RespawnLocation
	if not salida then
		for _, d in Instancia.descendientes(self.servicios.Workspace, {}) do
			if d.__c.nombre == "SpawnLocation" and d.Enabled then
				salida = d
				break
			end
		end
	end
	local en = (if salida then Espacio.marco(salida) else CFrame.new(0, 5, 0)) * CFrame.new(0, 3.5, 0)
	local modelo = crear(self, "Model", { Name = jugador.Name })
	local raiz = crear(self, "Part", {
		Name = "HumanoidRootPart",
		Size = Vector3.new(2, 2, 1),
		CFrame = en,
		Transparency = 1,
		CanCollide = false,
	}, modelo)
	modelo.__p.PrimaryPart = raiz
	extra(raiz).personaje = true
	crear(self, "Humanoid", { WalkSpeed = self.servicios.StarterPlayer.CharacterWalkSpeed }, modelo)
	for _, pieza in AVATAR do
		local p = crear(self, "Part", {
			Name = pieza[1],
			Size = pieza[2],
			Color = roblox.Color3.fromHex(pieza[4] :: any),
			Material = Enum.Material.SmoothPlastic,
		}, modelo)
		crear(self, "Weld", { Part0 = raiz, Part1 = p, C0 = CFrame.new(pieza[3] :: any) }, p)
	end
	Instancia.ponerPadre(modelo, self.servicios.Workspace)
	jugador.Character = modelo
end
Instancia.tras.Player.Character = function(self, valor)
	if valor then
		emitir(self, "CharacterAdded", valor)
	end
end

--- Entra alguien. ficha = {nombre, id, idioma, dispositivo, amigos = {[id]=true}, invitadoPor, servidor}
function Partida.entra(self: any, ficha: any): any
	local servidor = ficha.servidor or self.servidores[#self.servidores]
	local id = ficha.id or 1000 + #self.clientes + 1
	self.nube.nombres[id] = ficha.nombre
	local cliente = nuevoMundo(self, ficha.nombre, false, self.opciones)
	cliente.servidor = servidor
	cliente.origen = {}
	cliente.desfase = 0.013
	cliente.dispositivo = ficha.dispositivo or Partida.DISPOSITIVOS.escritorio
	setmetatable(cliente, { __index = Mundo.Cliente })
	table.insert(self.clientes, cliente)

	-- 1) el servidor ve entrar a la persona
	local jugador = crear(servidor, "Player", {
		Name = ficha.nombre,
		DisplayName = ficha.nombre,
		UserId = id,
		LocaleId = ficha.idioma or "en-us",
		AccountAge = 400,
	})
	extra(jugador).amigos = ficha.amigos
	extra(jugador).entrada = { ReferredByPlayerId = ficha.invitadoPor or 0 }
	extra(jugador).cliente = cliente
	cliente.jugadorServidor = jugador

	-- 2) foto completa de lo que replica, y desde aquí los cambios van en orden
	Instancia.ponerPadre(jugador, servidor.servicios.Players)
	local fotos = {}
	for _, nombre in REPLICAN do
		local objeto = servidor.servicios[nombre]
		objeto.__espejos = objeto.__espejos or {}
		objeto.__espejos[cliente] = cliente.servicios[nombre]
		cliente.origen[cliente.servicios[nombre]] = objeto
		local terreno = if nombre == "Workspace" then objeto.Terrain else nil
		if terreno then
			terreno.__espejos = terreno.__espejos or {}
			terreno.__espejos[cliente] = cliente.servicios.Workspace.Terrain
			cliente.origen[cliente.servicios.Workspace.Terrain] = terreno
		end
		table.insert(fotos, foto(objeto))
	end
	table.insert(servidor.clientes, cliente)
	enviar(cliente, ficha.carga or 0.4, function()
		for _, f in fotos do
			construir(cliente, f)
		end
		local yo = jugador.__espejos[cliente]
		cliente.jugador = yo
		forzar(cliente.servicios.Players, "LocalPlayer", yo)
		cliente.camara = crear(
			cliente,
			"Camera",
			{ Name = "Camera", CameraType = Enum.CameraType.Custom },
			cliente.servicios.Workspace
		)
		forzar(cliente.servicios.Workspace, "CurrentCamera", cliente.camara)
		cliente.guiJugador = crear(cliente, "PlayerGui", nil, yo)
		local guiones = crear(cliente, "PlayerScripts", nil, yo)
		for _, h in cliente.servicios.StarterPlayer.StarterPlayerScripts.__h do
			local copia = M.Instance.Clone(h)
			local originales, copias = Instancia.descendientes(h, { h }), Instancia.descendientes(copia, { copia })
			for i, d in originales do
				if d.__x and d.__x.archivo then
					extra(copias[i]).archivo = d.__x.archivo
				end
			end
			Instancia.ponerPadre(copia, guiones)
		end
		cliente.listo = true
		for _, d in Instancia.descendientes(guiones, {}) do
			if d.__c.nombre == "LocalScript" and d.Enabled then
				Reloj.lanzar(cliente, function()
					cliente:ejecuta(d)
				end)
			end
		end
	end)
	emitir(servidor.servicios.Players, "PlayerAdded", jugador)
	Reloj.vaciar()
	-- las compras sin confirmar llegan al entrar, antes incluso que el perfil
	Servicios.pendientes(servidor, id)
	if servidor.servicios.Players.CharacterAutoLoads then
		Reloj.lanzar(servidor, function()
			Reloj.task.wait(0.2)
			if jugador.__padre then
				servidor:personaje(jugador)
			end
		end)
	end
	return cliente
end

--- Sale alguien (cierra el juego, se cae la conexión o lo expulsan).
function Partida.sale(self: any, cliente: any)
	if cliente.muerto then
		return
	end
	local servidor, jugador = cliente.servidor, cliente.jugadorServidor
	cliente.muerto = true
	cliente.vivo = false
	local at = table.find(servidor.clientes, cliente)
	if at then
		table.remove(servidor.clientes, at)
	end
	at = table.find(self.clientes, cliente)
	if at then
		table.remove(self.clientes, at)
	end
	emitir(servidor.servicios.Players, "PlayerRemoving", jugador, Enum.PlayerExitReason and Enum.PlayerExitReason.Unknown)
	-- Roblox también avisa a los demás clientes
	for _, otro in servidor.clientes do
		local visto = jugador.__espejos and jugador.__espejos[otro]
		if visto then
			emitir(otro.servicios.Players, "PlayerRemoving", visto)
		end
	end
	-- con señales diferidas los manejadores ya encuentran al jugador fuera
	if not Reloj.diferido then
		Reloj.vaciar()
	end
	local personaje = jugador.Character
	Instancia.ponerPadre(jugador, nil)
	Reloj.vaciar()
	if personaje then
		Instancia.destruir(personaje)
	end
	for _, d in Instancia.descendientes(jugador, { jugador }) do
		if d.__espejos then
			d.__espejos[cliente] = nil
		end
	end
	Reloj.vaciar()
end

function Mundo.expulsar(self: any, id: number, motivo: string)
	for _, cliente in self.clientes do
		if cliente.jugadorServidor.UserId == id then
			self.partida:anota("textos", `[{self.nombre}] expulsa a {cliente.nombre}: {motivo}`)
			cliente.expulsado = motivo
			Reloj.lanzar(self, function()
				self.partida:sale(cliente)
			end)
			return
		end
	end
end

--- Cierra un servidor como Roblox y espera a BindToClose (30 s como mucho). Por defecto
--- la gente ya se ha ido; con `conGente` sigue dentro (reinicio o actualización).
function Partida.cierra(self: any, servidor: any, conGente: boolean?): number
	if not conGente then
		for _, cliente in table.clone(servidor.clientes) do
			self:sale(cliente)
		end
	end
	local quedan = #servidor.alCerrar
	for _, fn in servidor.alCerrar do
		Reloj.lanzar(servidor, function()
			fn(Enum.CloseReason and Enum.CloseReason.ServerEmpty)
			quedan -= 1
		end)
	end
	local desde = Reloj.ahora
	while quedan > 0 and Reloj.ahora - desde < 30 do
		self:paso(self.dt)
	end
	for _, cliente in table.clone(servidor.clientes) do
		self:sale(cliente)
	end
	servidor.vivo = false
	servidor.muerto = true
	table.remove(self.servidores, table.find(self.servidores, servidor))
	return Reloj.ahora - desde
end

local function camaraLibre(cliente: any)
	local camara = cliente.camara
	if not camara or camara.CameraType.Name ~= "Custom" then
		return
	end
	local personaje = cliente.jugador.Character
	local raiz = personaje and M.Instance.FindFirstChild(personaje, "HumanoidRootPart")
	if raiz then
		local en = Espacio.marco(raiz)
		-- al aparecer, la cámara de Roblox se pone detrás del personaje
		if cliente.camaraDe ~= personaje then
			cliente.camaraDe = personaje
			local _, y = en:ToOrientation()
			cliente.giro = y
		end
		local giro = cliente.giro
		local detras = CFrame.new(en.Position + Vector3.new(0, 1.5, 0))
			* CFrame.fromOrientation(math.rad(-20), giro, 0)
			* CFrame.new(0, 0, cliente.zoom or 12.5)
		camara.CFrame = detras
	end
end

--- Un fotograma de todo.
function Partida.paso(self: any, dt: number)
	Reloj.avanzar(dt)
	Reloj.vaciar()
	local mundos: { any } = {}
	for _, s in self.servidores do
		table.insert(mundos, s)
	end
	for _, c in self.clientes do
		table.insert(mundos, c)
	end
	for _, mundo in mundos do
		repartir(mundo)
		Reloj.vaciar()
	end
	for _, c in self.clientes do
		if c.listo then
			camaraLibre(c)
			local run = c.servicios.RunService
			emitir(run, "PreRender", dt)
			emitir(run, "RenderStepped", dt)
			for _, paso in table.clone(c.pasos) do
				Reloj.lanzar(c, paso.fn, dt)
			end
			Reloj.vaciar()
		end
	end
	for _, mundo in mundos do
		if #mundo.tweens > 0 then
			Reloj.lanzar(mundo, Servicios.animar, mundo)
			Reloj.vaciar()
		end
		local run = mundo.servicios.RunService
		if run.__s then
			emitir(run, "PreSimulation", dt)
			emitir(run, "Stepped", Reloj.ahora, dt)
			emitir(run, "PostSimulation", dt)
			emitir(run, "Heartbeat", dt)
			Reloj.vaciar()
		end
	end
	for _, c in self.clientes do
		if c.listo then
			Interfaz.repasar(c)
			Reloj.vaciar()
		end
	end
end

function Partida.corre(self: any, segundos: number, dt: number?)
	local paso = dt or self.dt
	local hasta = Reloj.ahora + segundos
	while Reloj.ahora < hasta - 1e-6 do
		self:paso(paso)
	end
end

--- Avanza hasta que se cumpla algo; devuelve si ocurrió a tiempo.
function Partida.hasta(self: any, limite: number, fn: () -> any): boolean
	local tope = Reloj.ahora + limite
	while not fn() do
		if Reloj.ahora >= tope then
			return false
		end
		self:paso(self.dt)
	end
	return true
end

function Partida.ahora(_: any): number
	return Reloj.ahora
end

--- Módulo del servidor o de un cliente, tal como lo ve el juego en marcha.
function Partida.modulo(_: any, mundo: any, camino: string): any
	local nodo = if mundo.esServidor
		then mundo.servicios.ServerScriptService.Server
		else mundo.jugador.PlayerScripts.Client
	for parte in string.gmatch(camino, "[^%.]+") do
		if parte == "Shared" then
			nodo = mundo.servicios.ReplicatedStorage.Shared
		else
			nodo = nodo[parte]
		end
	end
	local dueno = Reloj.dueno
	Reloj.dueno = mundo
	local ok, valor = pcall(mundo.requiere, mundo, nodo)
	Reloj.dueno = dueno
	if not ok then
		error(valor)
	end
	return valor
end

--- Ejecuta algo como si fuera código de ese mundo.
function Partida.como(_: any, mundo: any, fn: () -> ())
	Reloj.lanzar(mundo, fn)
	Reloj.vaciar()
end

Partida.Mundo = Mundo

-- ---------------------------------------------------------------- mando a distancia de un cliente
local Cliente = {}
for clave, valor in Mundo :: any do
	Cliente[clave] = valor
end
Mundo.Cliente = Cliente

local function entrada(cliente: any, tipo: any, tecla: any?, x: number?, y: number?): any
	local objeto = crear(cliente, "InputObject")
	objeto.__p.UserInputType = tipo
	-- (Lune no trae Enum.KeyCode.Unknown: vale cualquier tecla que nadie use)
	objeto.__p.KeyCode = tecla or Enum.KeyCode.World95
	objeto.__p.UserInputState = Enum.UserInputState.Begin
	objeto.__p.Position = Vector3.new(x or 0, y or 0, 0)
	objeto.__p.Delta = Vector3.zero
	return objeto
end

--- Centro de un objeto en coordenadas de interfaz.
function Cliente.centro(_: any, objeto: any): (number, number)
	local c = Interfaz.caja(objeto)
	return c.x + c.w / 2, c.y + c.h / 2
end

--- Pulsa donde está un botón, como un dedo: si otro objeto lo tapa, no llega.
--- Devuelve true si el botón recibió la pulsación.
function Cliente.pulsa(self: any, boton: any, segundos: number?): boolean
	if not Interfaz.seVe(boton) then
		return false
	end
	local x, y = self:centro(boton)
	local lienzo = Interfaz.lienzo(M.Instance.FindFirstAncestorOfClass(boton, "ScreenGui"))
	if x < lienzo.x or y < lienzo.y or x > lienzo.x + lienzo.w or y > lienzo.y + lienzo.h then
		return false
	end
	local quien = Interfaz.objetivo(self, x, y)
	if quien ~= boton then
		self.tapado = quien
		return false
	end
	self:baja(x, y, quien)
	if segundos then
		self.partida:corre(segundos)
	end
	self:sube()
	return true
end

--- Baja el dedo en un punto de la pantalla (interfaz o mundo).
function Cliente.baja(self: any, x: number, y: number, quien: any?)
	local objetivo = quien or Interfaz.objetivo(self, x, y)
	local tactil = self.dispositivo.tactil
	local objeto = entrada(self, if tactil then Enum.UserInputType.Touch else Enum.UserInputType.MouseButton1, nil, x, y)
	self.dedo = { objeto = objeto, quien = objetivo, x = x, y = y }
	local uis = self.servicios.UserInputService
	if objetivo then
		emitir(objetivo, "InputBegan", objeto)
		emitir(objetivo, "MouseButton1Down", x, y)
	end
	emitir(uis, "InputBegan", objeto, objetivo ~= nil)
	Reloj.vaciar()
end

function Cliente.sube(self: any)
	local dedo = self.dedo
	if not dedo then
		return
	end
	self.dedo = nil
	dedo.objeto.__p.UserInputState = Enum.UserInputState.End
	local quien = dedo.quien
	if quien and not quien.__muerta then
		emitir(quien, "InputEnded", dedo.objeto)
		if Instancia.esUn(quien, "GuiButton") then
			emitir(quien, "MouseButton1Up", dedo.x, dedo.y)
			emitir(quien, "MouseButton1Click")
			emitir(quien, "Activated", dedo.objeto, 1)
		end
	end
	emitir(self.servicios.UserInputService, "InputEnded", dedo.objeto, quien ~= nil)
	Reloj.vaciar()
end

--- Toca un punto del mundo (si no hay interfaz delante). Devuelve false si no se ve.
function Cliente.tocaMundo(self: any, punto: any): boolean
	local p, visible = Espacio.proyectar(self.camara, punto)
	if not visible then
		return false
	end
	local m = self.dispositivo.margen
	local x, y = p.X - m.izquierda, p.Y - m.arriba
	if Interfaz.objetivo(self, x, y) then
		return false
	end
	self:baja(x, y)
	self:sube()
	return true
end

function Cliente.tecla(self: any, nombre: string, segundos: number?)
	local tecla = (Enum.KeyCode :: any)[nombre]
	local objeto = entrada(self, Enum.UserInputType.Keyboard, tecla)
	self.teclas[nombre] = true
	emitir(self.servicios.UserInputService, "InputBegan", objeto, false)
	Reloj.vaciar()
	if segundos then
		self.partida:corre(segundos)
	end
	self.teclas[nombre] = nil
	emitir(self.servicios.UserInputService, "InputEnded", objeto, false)
	Reloj.vaciar()
end

--- Botones visibles cuyo texto (propio o de sus etiquetas) contiene algo.
function Cliente.botones(self: any, filtro: string?): { any }
	local lista = {}
	for _, d in Instancia.descendientes(self.guiJugador, {}) do
		if Instancia.esUn(d, "GuiButton") and Interfaz.seVe(d) then
			local texto = self:texto(d)
			if not filtro or string.find(string.lower(texto), string.lower(filtro), 1, true) then
				table.insert(lista, d)
			end
		end
	end
	return lista
end

function Cliente.texto(_: any, objeto: any): string
	local partes = {}
	for _, d in Instancia.descendientes(objeto, { objeto }) do
		local t = d.__p.Text
		if t and t ~= "" and d.__c.padres.GuiObject and d.Visible then
			table.insert(partes, t)
		end
	end
	return table.concat(partes, " ")
end

--- Mueve al personaje (como si anduviera hasta allí).
function Cliente.ve(self: any, punto: any)
	local raiz = self.jugadorServidor.Character.HumanoidRootPart
	Espacio.mover(raiz, CFrame.new(punto))
end

return Partida
