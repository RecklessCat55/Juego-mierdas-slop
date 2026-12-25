--!strict
--[[
	Servicios simulados. Los que hablan con la nube (datos, compras, mensajes) comparten
	una `nube` entre servidores, así se puede probar salir de uno y entrar en otro.
]]

local serde = require("@lune/serde")

local Espacio = require("./espacio")
local Instancia = require("./instancia")
local Reloj = require("./reloj")
local Tipos = require("./tipos")

local roblox = Instancia.roblox
local Enum = roblox.Enum
local M, L, W = Instancia.metodos, Instancia.leer, Instancia.escribir
local extra, emitir, esUn, forzar = Instancia.extra, Instancia.emitir, Instancia.esUn, Instancia.forzar
local esperar = Reloj.task.wait

local Servicios = {}

local function task_delay(self: any, segundos: number, fn: () -> ())
	Reloj.lanzar(self.__m, function()
		esperar(segundos)
		fn()
	end)
end

-- ---------------------------------------------------------------- nube
export type Nube = { [string]: any }

function Servicios.nube(): Nube
	return {
		--- almacenes[nombre][clave] = {json, version, meta, ids, creado, tocado}
		almacenes = {},
		ordenados = {},
		temas = {},
		eventos = {},
		--- pases[userId][id] = true
		pases = {},
		--- probabilidad de que falle una llamada (pruebas de resistencia)
		fallos = 0,
		--- fallan[método] = cuántas de sus próximas llamadas fallan
		fallan = {},
		--- fotos de ConfigService entregadas, para avisar de cambios
		fotosConfig = {},
		azar = Tipos.Random.new(7),
		latencia = 0.12,
		nombres = {},
		config = {},
		compras = 0,
	}
end

local function nubeDe(self: any): any
	return self.__m.nube
end

local function tramite(self: any, que: string)
	local nube = nubeDe(self)
	esperar(nube.latencia * (0.5 + nube.azar:NextNumber()))
	local pendientes = nube.fallan[que] or 0
	if pendientes > 0 then
		nube.fallan[que] = pendientes - 1
	end
	if pendientes > 0 or (nube.fallos > 0 and nube.azar:NextNumber() < nube.fallos) then
		error(`502: API Services rejected request with error ({que}, fallo simulado)`, 0)
	end
end

-- ---------------------------------------------------------------- DataModel
function M.ServiceProvider.GetService(self, nombre)
	local servicio = self.__m.servicios[nombre]
	if not servicio then
		error(`'{nombre}' is not a valid Service name`, 3)
	end
	return servicio
end
function M.ServiceProvider.FindService(self, nombre)
	return self.__m.servicios[nombre]
end
function M.DataModel.BindToClose(self, fn)
	assert(self.__m.esServidor, "BindToClose sólo en el servidor")
	table.insert(self.__m.alCerrar, fn)
end
function M.DataModel.IsLoaded()
	return true
end
L.DataModel.JobId = function(self)
	return self.__m.jobId
end
L.DataModel.PlaceId = function(self)
	return self.__m.opciones.placeId or 0
end
L.DataModel.GameId = function(self)
	return self.__m.opciones.gameId or 0
end
L.DataModel.CreatorId = function(self)
	return self.__m.opciones.creador or 0
end
L.DataModel.CreatorType = function()
	return Enum.CreatorType.User
end
L.DataModel.PrivateServerId = function(self)
	return self.__m.opciones.privado or ""
end
L.DataModel.PlaceVersion = function()
	return 1
end

-- ---------------------------------------------------------------- RunService
local function R(nombre: string, fn: (any) -> boolean)
	M.RunService[nombre] = fn
end
R("IsServer", function(self)
	return self.__m.esServidor
end)
R("IsClient", function(self)
	return not self.__m.esServidor
end)
R("IsStudio", function(self)
	return self.__m.opciones.studio == true
end)
R("IsRunning", function()
	return true
end)
R("IsRunMode", function()
	return false
end)
function M.RunService.BindToRenderStep(self, nombre, prioridad, fn)
	assert(not self.__m.esServidor, "BindToRenderStep sólo en el cliente")
	local pasos = self.__m.pasos
	for _, paso in pasos do
		if paso.nombre == nombre then
			error(`BindToRenderStep: «{nombre}» ya existe`, 3)
		end
	end
	table.insert(pasos, { nombre = nombre, prioridad = prioridad, fn = fn, orden = #pasos })
	table.sort(pasos, function(a, b)
		return a.prioridad < b.prioridad or (a.prioridad == b.prioridad and a.orden < b.orden)
	end)
end
function M.RunService.UnbindFromRenderStep(self, nombre)
	local pasos = self.__m.pasos
	for i, paso in pasos do
		if paso.nombre == nombre then
			table.remove(pasos, i)
			return
		end
	end
	error(`UnbindFromRenderStep: «{nombre}» no existe`, 3)
end

-- ---------------------------------------------------------------- Workspace
function M.Workspace.GetServerTimeNow(self)
	-- el cliente la estima: unos milisegundos de diferencia, como en la realidad
	return Reloj.epoca + Reloj.ahora + (self.__m.desfase or 0)
end
L.Workspace.DistributedGameTime = function()
	return Reloj.ahora
end

-- ---------------------------------------------------------------- tweens
function M.TweenService.Create(self, objeto, info, metas)
	local tween = Instancia.crear(self.__m, "Tween")
	local x = extra(tween)
	x.objeto, x.info, x.metas = objeto, info, metas
	for prop, meta in metas do
		local entrada = objeto.__c.busca[prop]
		if not entrada or entrada.k ~= "p" then
			error(`TweenService:Create no property named '{prop}' for object '{Instancia.ruta(objeto)}'`, 3)
		end
		if entrada.ro then
			error(`TweenService:Create property named '{prop}' is read only`, 3)
		end
		local tipo = Tipos.de((objeto :: any)[prop])
		if not Tipos.LERP[tipo] then
			error(`TweenService:Create property named '{prop}' cannot be tweened due to type mismatch ({tipo})`, 3)
		end
		if Tipos.de(meta) ~= tipo then
			error(`TweenService:Create property named '{prop}' cannot be tweened due to type mismatch`, 3)
		end
	end
	if self.__m.esServidor and esUn(objeto, "BasePart") then
		self.__m:aviso("tween de una pieza en el servidor: replica en cada paso")
	end
	forzar(tween, "PlaybackState", Enum.PlaybackState.Begin)
	return tween
end
function M.TweenService.GetValue(_, alfa, estilo, sentido)
	return Tipos.suaviza({ EasingStyle = estilo, EasingDirection = sentido }, alfa)
end

local function pararTween(tween: any, estado: any)
	local activos = tween.__m.tweens
	local at = table.find(activos, tween)
	if at then
		table.remove(activos, at)
	end
	forzar(tween, "PlaybackState", estado)
end
local function iguales(a: any, b: any): boolean
	for prop in a do
		if b[prop] ~= nil then
			return true
		end
	end
	return false
end
function M.TweenBase.Play(self)
	local x = extra(self)
	local activos = self.__m.tweens
	if table.find(activos, self) then
		return
	end
	-- un tween nuevo sobre la misma propiedad cancela al anterior
	for _, otro in table.clone(activos) do
		local o = extra(otro)
		if o.objeto == x.objeto and iguales(o.metas, x.metas) then
			pararTween(otro, Enum.PlaybackState.Cancelled)
			emitir(otro, "Completed", Enum.PlaybackState.Cancelled)
		end
	end
	x.desde = {}
	for prop in x.metas do
		x.desde[prop] = x.objeto[prop]
	end
	x.inicio = Reloj.ahora
	table.insert(activos, self)
	forzar(self, "PlaybackState", if x.info.DelayTime > 0 then Enum.PlaybackState.Delayed else Enum.PlaybackState.Playing)
end
function M.TweenBase.Cancel(self)
	if table.find(self.__m.tweens, self) then
		pararTween(self, Enum.PlaybackState.Cancelled)
		emitir(self, "Completed", Enum.PlaybackState.Cancelled)
	end
end
function M.TweenBase.Pause(self)
	pararTween(self, Enum.PlaybackState.Paused)
end

--- Un fotograma de todos los tweens de un mundo.
function Servicios.animar(mundo: any)
	local activos = mundo.tweens
	for i = #activos, 1, -1 do
		local tween = activos[i]
		if not tween then
			continue
		end
		local x = extra(tween)
		local info = x.info
		local t = Reloj.ahora - x.inicio - info.DelayTime
		if t < 0 then
			continue
		end
		if x.objeto.__muerta then
			table.remove(activos, i)
			continue
		end
		local dura = math.max(1e-6, info.Time)
		local vueltas = if info.RepeatCount < 0 then math.huge else info.RepeatCount + 1
		local ciclo = if info.Reverses then dura * 2 else dura
		local hecho = t >= ciclo * vueltas
		local fase = if hecho then (if info.Reverses then 0 else 1) else (t % ciclo) / dura
		if fase > 1 then
			fase = 2 - fase
		end
		local alfa = Tipos.suaviza(info, math.clamp(fase, 0, 1))
		if hecho and not info.Reverses then
			alfa = 1
		end
		for prop, meta in x.metas do
			local de = x.desde[prop]
			x.objeto[prop] = if alfa == 1 then meta else Tipos.LERP[Tipos.de(de)](de, meta, alfa)
		end
		if hecho then
			pararTween(tween, Enum.PlaybackState.Completed)
			emitir(tween, "Completed", Enum.PlaybackState.Completed)
		end
	end
end

-- ---------------------------------------------------------------- HttpService
local function apto(valor: any, donde: string)
	local tipo = Tipos.de(valor)
	if tipo == "table" then
		local textos, numeros = false, false
		local n = #valor
		for clave, dentro in valor do
			if type(clave) == "string" then
				textos = true
			elseif type(clave) == "number" then
				numeros = true
				if clave < 1 or clave > n or clave ~= math.floor(clave) then
					error(`{donde}[{clave}]: lista con huecos, no se puede guardar`, 0)
				end
			else
				error(`{donde}: clave {Tipos.de(clave)} no se puede guardar`, 0)
			end
			apto(dentro, `{donde}.{clave}`)
		end
		if textos and numeros then
			error(`{donde}: tabla mixta, no se puede guardar`, 0)
		end
	elseif tipo == "number" then
		if valor ~= valor or valor == math.huge or valor == -math.huge then
			error(`{donde}: {valor} no se puede guardar`, 0)
		end
	elseif tipo ~= "string" and tipo ~= "boolean" and tipo ~= "nil" then
		error(`{donde}: un {tipo} no se puede guardar en un DataStore`, 0)
	end
end
function M.HttpService.JSONEncode(_, valor)
	apto(valor, "JSON")
	return serde.encode("json", valor)
end
function M.HttpService.JSONDecode(_, texto)
	return serde.decode("json", texto)
end
function M.HttpService.GenerateGUID(self, llaves)
	local azar = nubeDe(self).azar
	local guid = string.gsub("xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx", "[xy]", function(c)
		return string.format("%x", if c == "x" then azar:NextInteger(0, 15) else azar:NextInteger(8, 11))
	end)
	return if llaves == false then guid else `\{{guid}\}`
end

-- ---------------------------------------------------------------- DataStores
local function copiaJson(valor: any, donde: string): any
	apto(valor, donde)
	if type(valor) == "table" then
		local copia: { [any]: any } = {}
		for clave, dentro in valor do
			copia[clave] = copiaJson(dentro, donde)
		end
		return copia
	end
	return valor
end

local function almacen(self: any, tabla: string, nombre: string, ambito: string?): any
	local nube = nubeDe(self)
	local clave = nombre .. "/" .. (ambito or "global")
	nube[tabla][clave] = nube[tabla][clave] or {}
	local clase = if tabla == "ordenados" then "OrderedDataStore" else "DataStore"
	local objeto = Instancia.crear(self.__m, clase, { Name = nombre })
	extra(objeto).datos = nube[tabla][clave]
	return objeto
end
function M.DataStoreService.GetDataStore(self, nombre, ambito, _opciones)
	assert(self.__m.esServidor, "DataStoreService sólo existe en el servidor")
	return almacen(self, "almacenes", nombre, ambito)
end
function M.DataStoreService.GetOrderedDataStore(self, nombre, ambito)
	assert(self.__m.esServidor, "DataStoreService sólo existe en el servidor")
	return almacen(self, "ordenados", nombre, ambito)
end
function M.DataStoreService.GetRequestBudgetForRequestType()
	return 100
end
function M.DataStoreOptions.SetExperimentalFeatures() end
function M.DataStoreSetOptions.SetMetadata() end

local function ficha(self: any, fila: any): any
	local info = Instancia.crear(self.__m, "DataStoreKeyInfo")
	forzar(info, "Version", tostring(fila.version))
	forzar(info, "CreatedTime", fila.creado)
	forzar(info, "UpdatedTime", fila.tocado)
	extra(info).fila = fila
	return info
end
function M.DataStoreKeyInfo.GetUserIds(self)
	return table.clone(extra(self).fila.ids)
end
function M.DataStoreKeyInfo.GetMetadata(self)
	return table.clone(extra(self).fila.meta)
end

local function escribirClave(self: any, clave: string, valor: any, ids: any, meta: any): any
	local datos = extra(self).datos
	local ahora = math.floor((Reloj.epoca + Reloj.ahora) * 1000)
	local fila = datos[clave]
	local copia = copiaJson(valor, `DataStore {self.__p.Name}/{clave}`)
	if string.len(clave) > 50 then
		error("la clave supera los 50 caracteres", 0)
	end
	fila = {
		valor = copia,
		version = (fila and fila.version or 0) + 1,
		creado = fila and fila.creado or ahora,
		tocado = ahora,
		ids = ids or {},
		meta = meta or {},
	}
	datos[clave] = fila
	local nube = nubeDe(self)
	nube.escrituras = (nube.escrituras or 0) + 1
	return fila
end
function M.GlobalDataStore.GetAsync(self, clave)
	tramite(self, "GetAsync")
	local fila = extra(self).datos[clave]
	if not fila then
		return nil
	end
	return copiaJson(fila.valor, "GetAsync"), ficha(self, fila)
end
function M.GlobalDataStore.SetAsync(self, clave, valor, ids)
	tramite(self, "SetAsync")
	if self.__c.nombre == "OrderedDataStore" and (type(valor) ~= "number" or valor ~= math.floor(valor)) then
		error("104: Cannot store non-integer in OrderedDataStore", 0)
	end
	return tostring(escribirClave(self, clave, valor, ids, nil).version)
end
function M.GlobalDataStore.UpdateAsync(self, clave, transforma)
	tramite(self, "UpdateAsync")
	local fila = extra(self).datos[clave]
	local previo = if fila then copiaJson(fila.valor, "UpdateAsync") else nil
	-- la función no puede ceder: se ejecuta como en Roblox, de un tirón
	local hilo = coroutine.create(transforma)
	local ok, nuevo, ids, meta = coroutine.resume(hilo, previo, if fila then ficha(self, fila) else nil)
	if not ok then
		error(nuevo, 0)
	end
	if coroutine.status(hilo) ~= "dead" then
		error("UpdateAsync: la función de transformación no puede ceder", 0)
	end
	if nuevo == nil then
		return nil
	end
	fila = escribirClave(self, clave, nuevo, ids, meta)
	return copiaJson(fila.valor, "UpdateAsync"), ficha(self, fila)
end
function M.GlobalDataStore.RemoveAsync(self, clave)
	tramite(self, "RemoveAsync")
	extra(self).datos[clave] = nil
	return nil
end
function M.OrderedDataStore.GetSortedAsync(self, asciende, cuantas)
	tramite(self, "GetSortedAsync")
	local filas: { any } = {}
	for clave, fila in extra(self).datos do
		table.insert(filas, { key = clave, value = fila.valor })
	end
	table.sort(filas, function(a, b)
		if asciende then
			return a.value < b.value
		end
		return a.value > b.value
	end)
	local pagina: { any } = {}
	for i = 1, math.min(cuantas, #filas) do
		pagina[i] = filas[i]
	end
	local paginas = Instancia.crear(self.__m, "DataStorePages")
	extra(paginas).pagina = pagina
	return paginas
end
function M.Pages.GetCurrentPage(self)
	return extra(self).pagina
end

-- ---------------------------------------------------------------- mensajes entre servidores
function M.MessagingService.SubscribeAsync(self, tema, fn)
	tramite(self, "SubscribeAsync")
	local nube = nubeDe(self)
	nube.temas[tema] = nube.temas[tema] or Reloj.senal(self.__m, "MessagingService." .. tema)
	return nube.temas[tema]:Connect(fn)
end
function M.MessagingService.PublishAsync(self, tema, mensaje)
	tramite(self, "PublishAsync")
	local nube = nubeDe(self)
	if nube.temas[tema] then
		Reloj.disparar(nube.temas[tema], { Data = copiaJson(mensaje, "PublishAsync"), Sent = Reloj.epoca + Reloj.ahora })
	end
end

-- ---------------------------------------------------------------- compras
function M.MarketplaceService.UserOwnsGamePassAsync(self, usuario, id)
	tramite(self, "UserOwnsGamePassAsync")
	local pases = nubeDe(self).pases[usuario]
	return pases ~= nil and pases[id] == true
end
function M.MarketplaceService.GetProductInfoAsync(self, id)
	tramite(self, "GetProductInfoAsync")
	return { AssetId = id, Name = "Producto " .. id, PriceInRobux = 99, IsForSale = true, Description = "" }
end
local function servidorDe(self: any): any
	return self.__m.servidor or self.__m
end
function M.MarketplaceService.PromptGamePassPurchase(self, jugador, id)
	local nube = nubeDe(self)
	table.insert(nube.eventos, { "PromptGamePassPurchase", jugador.UserId, id })
	local servidor = servidorDe(self)
	local decision = servidor.opciones.compra
	task_delay(self, 1.2, function()
		local si = decision == nil or decision(jugador.UserId, id, "pase")
		if si then
			nube.pases[jugador.UserId] = nube.pases[jugador.UserId] or {}
			nube.pases[jugador.UserId][id] = true
		end
		emitir(servidor.servicios.MarketplaceService, "PromptGamePassPurchaseFinished", jugador, id, si)
	end)
end
function M.MarketplaceService.PromptProductPurchase(self, jugador, id)
	local servidor = servidorDe(self)
	local decision = servidor.opciones.compra
	if decision and not decision(jugador.UserId, id, "producto") then
		return
	end
	Servicios.recibo(servidor, jugador.UserId, id)
end

--- Entrega un recibo como Roblox: pregunta una vez y, si no se confirma, no vuelve a
--- preguntar hasta que la persona entra de nuevo o compra otra cosa.
function Servicios.recibo(servidor: any, usuario: number, id: number)
	local nube = servidor.nube
	nube.compras += 1
	local recibo = {
		PlayerId = usuario,
		ProductId = id,
		PurchaseId = `compra-{nube.compras}`,
		CurrencySpent = 99,
		CurrencyType = Enum.CurrencyType.Robux,
		PlaceIdWherePurchased = 1,
	}
	local pendiente = { recibo = recibo, hecho = false }
	nube.pendientes = nube.pendientes or {}
	table.insert(nube.pendientes, pendiente)
	Servicios.pendientes(servidor, usuario, 1)
	return pendiente
end
--- Pregunta por todo lo que esa persona tiene sin confirmar.
function Servicios.pendientes(servidor: any, usuario: number, espera: number?)
	for _, pendiente in servidor.nube.pendientes or {} do
		if pendiente.recibo.PlayerId == usuario and not pendiente.hecho then
			Reloj.lanzar(servidor, function()
				esperar(espera or 0)
				if pendiente.hecho or not servidor.vivo then
					return
				end
				local fn = servidor.servicios.MarketplaceService.__p.ProcessReceipt
				assert(fn, "ProcessReceipt sin asignar")
				if fn(table.clone(pendiente.recibo)) == Enum.ProductPurchaseDecision.PurchaseGranted then
					pendiente.hecho = true
				end
			end)
		end
	end
end

-- ---------------------------------------------------------------- social y anuncios
function M.SocialService.CanSendGameInviteAsync(self)
	tramite(self, "CanSendGameInviteAsync")
	return true
end
function M.SocialService.PromptGameInvite(self, jugador)
	table.insert(nubeDe(self).eventos, { "PromptGameInvite", jugador.UserId })
end
function M.AdService.CreateAdRewardFromDevProductId(self, id)
	local premio = Tipos.dato("AdReward", { DevProductId = id })
	return premio
end
function M.AdService.ShowRewardedVideoAdAsync(self, jugador, premio)
	tramite(self, "ShowRewardedVideoAdAsync")
	esperar(5)
	Servicios.recibo(servidorDe(self), jugador.UserId, premio.DevProductId)
	return Enum.ShowAdResult.ShowCompleted
end

-- ---------------------------------------------------------------- analítica (se comprueban los límites)
local function anotar(self: any, tipo: string, ...: any)
	local nube = nubeDe(self)
	table.insert(nube.eventos, { tipo, ... })
end
local function texto(valor: any, que: string)
	if type(valor) ~= "string" or string.len(valor) == 0 or string.len(valor) > 50 then
		error(`AnalyticsService: {que} «{valor}» debe tener de 1 a 50 caracteres`, 0)
	end
end
function M.AnalyticsService.LogOnboardingFunnelStepEvent(self, jugador, paso, nombre)
	assert(paso >= 1 and paso <= 100, "paso de embudo fuera de 1..100")
	if nombre ~= nil then
		texto(nombre, "el paso")
	end
	anotar(self, "onboarding", jugador.UserId, paso, nombre)
end
function M.AnalyticsService.LogFunnelStepEvent(self, jugador, embudo, sesion, paso, nombre)
	texto(embudo, "el embudo")
	assert(paso >= 1 and paso <= 100, "paso de embudo fuera de 1..100")
	anotar(self, "embudo", jugador.UserId, embudo, sesion, paso, nombre)
end
function M.AnalyticsService.LogCustomEvent(self, jugador, nombre, valor)
	texto(nombre, "el evento")
	anotar(self, "propio", jugador.UserId, nombre, valor or 1)
end
function M.AnalyticsService.LogEconomyEvent(self, jugador, flujo, moneda, cantidad, saldo, tipo, producto)
	texto(moneda, "la moneda")
	texto(tipo, "el tipo de transacción")
	assert(cantidad >= 0, `cantidad negativa en la economía: {cantidad}`)
	assert(saldo >= 0, `saldo negativo en la economía: {saldo}`)
	anotar(self, "economia", jugador.UserId, flujo.Name, moneda, cantidad, saldo, tipo, producto)
end

function M.ConfigService.GetConfigAsync(self)
	tramite(self, "GetConfigAsync")
	local foto = Instancia.crear(self.__m, "ConfigSnapshot")
	table.insert(nubeDe(self).fotosConfig, foto)
	return foto
end
--- Cambia un ajuste desde el panel: los servidores abiertos reciben el aviso.
function Servicios.ajuste(nube: any, clave: string, valor: any)
	nube.config[clave] = valor
	for _, foto in nube.fotosConfig do
		emitir(foto, "UpdateAvailable")
	end
end
function M.ConfigSnapshot.GetValue(self, clave)
	return nubeDe(self).config[clave]
end
function M.ConfigSnapshot.Refresh() end

-- ---------------------------------------------------------------- jugadores
function M.Players.GetPlayers(self)
	local lista = {}
	for _, h in self.__h do
		if h.__c.nombre == "Player" then
			table.insert(lista, h)
		end
	end
	return lista
end
function M.Players.GetPlayerByUserId(self, id)
	for _, h in self.__h do
		if h.__c.nombre == "Player" and h.UserId == id then
			return h
		end
	end
	return nil
end
function M.Players.GetPlayerFromCharacter(self, personaje)
	for _, h in self.__h do
		if h.__c.nombre == "Player" and h.Character == personaje then
			return h
		end
	end
	return nil
end
function M.Players.GetNameFromUserIdAsync(self, id)
	tramite(self, "GetNameFromUserIdAsync")
	local nombre = nubeDe(self).nombres[id]
	if not nombre then
		error("Players:GetNameFromUserIdAsync() failed: Unknown user", 0)
	end
	return nombre
end
function M.Player.Kick(self, mensaje)
	local m = self.__m
	m = m.servidor or m
	m:expulsar(self.UserId, mensaje or "")
end
function M.Player.GetJoinData(self)
	return extra(self).entrada or {}
end
function M.Player.GetFriendsInServerAsync(self)
	tramite(self, "GetFriendsInServerAsync")
	local amigos = extra(self).amigos or {}
	local lista = {}
	for _, otro in M.Players.GetPlayers(self.__m.servicios.Players) do
		if amigos[otro.UserId] then
			table.insert(lista, { VisitorId = otro.UserId, UserName = otro.Name })
		end
	end
	return lista
end
function M.Player.IsFriendsWithAsync(self, id)
	tramite(self, "IsFriendsWithAsync")
	return (extra(self).amigos or {})[id] == true
end
function M.Player.GetMouse()
	error("GetMouse es antiguo: usa UserInputService", 0)
end
function M.Player.LoadCharacterAsync(self)
	esperar(0.1)
	self.__m:personaje(self)
end
function M.Player.GetNetworkPing()
	return 0.05
end

-- ---------------------------------------------------------------- cliente: entrada, sonido
function M.UserInputService.GetLastInputType(self)
	return if self.__m.dispositivo.tactil then Enum.UserInputType.Touch else Enum.UserInputType.MouseMovement
end
function M.UserInputService.IsKeyDown(self, tecla)
	return self.__m.teclas[tecla.Name] == true
end
function M.UserInputService.GetFocusedTextBox(_self)
	return nil
end
function M.UserInputService.GetGamepadState(_self, _mando)
	return {}
end
M.ContextActionService = M.ContextActionService or {}
-- las acciones se apuntan para poder dispararlas desde una partida
function M.ContextActionService.BindActionAtPriority(self, nombre, fn, _boton, _prioridad, ...)
	self.__m.acciones = self.__m.acciones or {}
	self.__m.acciones[nombre] = { fn = fn, teclas = { ... } }
end
function M.ContextActionService.UnbindAction(self, nombre)
	if self.__m.acciones then
		self.__m.acciones[nombre] = nil
	end
end
function M.UserInputService.GetMouseLocation(self)
	return self.__m.raton or roblox.Vector2.zero
end
L.UserInputService.TouchEnabled = function(self)
	return self.__m.dispositivo.tactil == true
end
L.UserInputService.KeyboardEnabled = function(self)
	return not self.__m.dispositivo.tactil
end
L.UserInputService.MouseEnabled = function(self)
	return not self.__m.dispositivo.tactil
end
L.UserInputService.GamepadEnabled = function(self)
	return self.__m.dispositivo.mando == true
end
L.UserInputService.PreferredInput = function(self)
	return if self.__m.dispositivo.tactil then Enum.PreferredInput.Touch else Enum.PreferredInput.KeyboardAndMouse
end
function M.GuiService.GetGuiInset(self)
	local m = self.__m.dispositivo.margen
	return roblox.Vector2.new(m.izquierda, m.arriba), roblox.Vector2.new(m.derecha, m.abajo)
end
function M.GuiService.IsTenFootInterface()
	return false
end
L.GuiService.ReducedMotionEnabled = function(self)
	return self.__m.dispositivo.calma == true
end
L.GuiService.PreferredTransparency = function()
	return 1
end

function M.Sound.Play(self)
	local m = self.__m
	assert(self.SoundId ~= "", `{Instancia.ruta(self)}: sonido sin SoundId`)
	m.sonidos[self.Name] = (m.sonidos[self.Name] or 0) + 1
	extra(self).suena = Reloj.ahora
	if self.Looped then
		m.musica = self
	end
end
function M.Sound.Stop(self)
	extra(self).suena = nil
end
M.Sound.Pause = M.Sound.Stop
M.Sound.Resume = M.Sound.Play
L.Sound.IsPlaying = function(self)
	local desde = extra(self).suena
	return desde ~= nil and (self.Looped or Reloj.ahora - desde < 1)
end
L.Sound.Playing = L.Sound.IsPlaying
L.Sound.TimeLength = function()
	return 1
end
L.Sound.IsLoaded = function()
	return true
end

function M.Debris.AddItem(self, objeto, segundos)
	Reloj.lanzar(self.__m, function()
		esperar(segundos or 10)
		Instancia.destruir(objeto)
	end)
end
function M.StarterGui.SetCoreGuiEnabled() end
function M.StarterGui.SetCore() end
function M.ContentProvider.PreloadAsync()
	esperar(0.2)
end
function M.LocalizationService.GetCountryRegionForPlayerAsync(self)
	tramite(self, "GetCountryRegionForPlayerAsync")
	return "ES"
end
L.LocalizationService.RobloxLocaleId = function(self)
	return self.__m.opciones.idioma or "en-us"
end

function M.Humanoid.MoveTo(self, punto)
	extra(self).destino = punto
end
function M.Humanoid.ChangeState() end
function M.CollectionService.GetTagged(self, etiqueta)
	local lista = {}
	for _, d in Instancia.descendientes(self.__m.juego, {}) do
		if d.__x and d.__x.tags and d.__x.tags[etiqueta] then
			table.insert(lista, d)
		end
	end
	return lista
end


Servicios.Espacio = Espacio
Servicios.escribir = W
return Servicios
