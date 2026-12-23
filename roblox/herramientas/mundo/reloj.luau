--!strict
--[[
	Tiempo virtual, hilos y señales del simulador. El reloj sólo avanza cuando lo pide
	la prueba, así que diez minutos de partida se ejecutan en segundos y siempre igual.

	Las señales pueden ser inmediatas o DIFERIDAS (Workspace.SignalBehavior): el juego
	tiene que funcionar con las dos.
]]

local Reloj = {}

--- Quien ejecuta código ahora mismo (servidor o un cliente): para señalar errores.
export type Dueno = { nombre: string, fallo: (Dueno, string) -> (), [string]: any }

type Dormido = { at: number, orden: number, hilo: thread, desde: number, dueno: Dueno, args: any? }
export type Conexion = { Connected: boolean, [string]: any }

Reloj.ahora = 0
Reloj.epoca = 1798020000 -- 23 dic 2026, 10:00 UTC
Reloj.diferido = true
Reloj.dueno = nil :: Dueno?

local monton: { Dormido } = {}
local orden = 0
local duenos: { [thread]: Dueno } = setmetatable({}, { __mode = "k" }) :: any
local cancelados: { [thread]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function subir(i: number)
	while i > 1 do
		local padre = i // 2
		local a, b = monton[i], monton[padre]
		if a.at < b.at or (a.at == b.at and a.orden < b.orden) then
			monton[i], monton[padre] = b, a
			i = padre
		else
			return
		end
	end
end

local function bajar()
	local i, n = 1, #monton
	while true do
		local mejor = i
		for hijo = i * 2, i * 2 + 1 do
			if hijo <= n then
				local a, b = monton[hijo], monton[mejor]
				if a.at < b.at or (a.at == b.at and a.orden < b.orden) then
					mejor = hijo
				end
			end
		end
		if mejor == i then
			return
		end
		monton[i], monton[mejor] = monton[mejor], monton[i]
		i = mejor
	end
end

local function dormir(segundos: number, hilo: thread, dueno: Dueno, args: any?)
	orden += 1
	table.insert(monton, {
		at = Reloj.ahora + math.max(0, segundos),
		orden = orden,
		hilo = hilo,
		desde = Reloj.ahora,
		dueno = dueno,
		args = args,
	})
	subir(#monton)
end

local function actual(): Dueno
	local dueno = duenos[coroutine.running()] or Reloj.dueno
	assert(dueno, "hilo sin dueño: usa Reloj.lanzar")
	return dueno
end
Reloj.actual = actual

--- Reanuda un hilo y convierte cualquier error en un fallo de su dueño.
local function reanudar(dueno: Dueno, hilo: thread, ...: any)
	if dueno.muerto or cancelados[hilo] or coroutine.status(hilo) == "dead" then
		return
	end
	local antes = Reloj.dueno
	Reloj.dueno = dueno
	local ok, err = coroutine.resume(hilo, ...)
	Reloj.dueno = antes
	if not ok then
		dueno:fallo(`{err}\n{debug.traceback(hilo)}`)
	end
end

function Reloj.lanzar(dueno: Dueno, fn: any, ...: any): thread
	if type(fn) == "thread" then
		reanudar(duenos[fn] or dueno, fn, ...)
		return fn
	end
	local hilo = coroutine.create(fn)
	duenos[hilo] = dueno
	reanudar(dueno, hilo, ...)
	return hilo
end

-- ---------------------------------------------------------------- diferidos
type Diferido = { dueno: Dueno, fn: any, args: any, conexion: Conexion?, nivel: number }
local cola: { Diferido } = {}
local nivel = 0
local vaciando = false

local function aplazar(dueno: Dueno, fn: any, args: any, conexion: Conexion?)
	table.insert(cola, { dueno = dueno, fn = fn, args = args, conexion = conexion, nivel = nivel + 1 })
end

--- Punto de invocación: ejecuta lo aplazado hasta que no quede nada.
function Reloj.vaciar()
	if vaciando then
		return
	end
	vaciando = true
	local i = 1
	while i <= #cola do
		local item = cola[i]
		cola[i] = nil :: any
		if item.nivel > 80 then
			item.dueno:fallo("Maximum event re-entrancy depth exceeded (80)")
		elseif not item.conexion or item.conexion.Connected then
			nivel = item.nivel
			Reloj.lanzar(item.dueno, item.fn, table.unpack(item.args, 1, item.args.n))
		end
		i += 1
	end
	table.clear(cola)
	nivel = 0
	vaciando = false
end

--- Avanza el reloj y despierta a quien toque. Lo que se vuelva a dormir espera al
--- siguiente fotograma.
function Reloj.avanzar(dt: number)
	Reloj.ahora += dt
	local toca: { Dormido } = {}
	while monton[1] and monton[1].at <= Reloj.ahora + 1e-9 do
		table.insert(toca, monton[1])
		monton[1] = monton[#monton]
		monton[#monton] = nil
		bajar()
	end
	for _, item in toca do
		if item.args then
			reanudar(item.dueno, item.hilo, table.unpack(item.args, 1, item.args.n))
		else
			reanudar(item.dueno, item.hilo, Reloj.ahora - item.desde)
		end
	end
end

--- Olvida todo (entre escenarios).
function Reloj.reiniciar()
	table.clear(monton)
	table.clear(cola)
	Reloj.ahora = 0
	nivel = 0
	vaciando = false
end

function Reloj.dormidos(): number
	return #monton
end

-- ---------------------------------------------------------------- biblioteca task
local task_ = {}

function task_.spawn(fn: any, ...: any): thread
	return Reloj.lanzar(actual(), fn, ...)
end

function task_.defer(fn: any, ...: any): thread
	local dueno = actual()
	local hilo = if type(fn) == "thread" then fn else coroutine.create(fn)
	duenos[hilo] = duenos[hilo] or dueno
	aplazar(dueno, hilo, table.pack(...))
	return hilo
end

function task_.delay(segundos: number?, fn: any, ...: any): thread
	local dueno = actual()
	local hilo = if type(fn) == "thread" then fn else coroutine.create(fn)
	duenos[hilo] = duenos[hilo] or dueno
	dormir(segundos or 0, hilo, dueno, table.pack(...))
	return hilo
end

function task_.wait(segundos: number?): number
	assert(segundos == nil or type(segundos) == "number", "task.wait: se esperaba un número")
	local hilo = coroutine.running()
	assert(coroutine.isyieldable(), "attempt to yield across metamethod/C-call boundary")
	dormir(segundos or 0, hilo, actual())
	return coroutine.yield()
end

function task_.cancel(hilo: thread)
	assert(type(hilo) == "thread", "task.cancel: se esperaba un hilo")
	cancelados[hilo] = true
	if coroutine.status(hilo) == "suspended" then
		coroutine.close(hilo)
	end
end

function task_.synchronize() end
function task_.desynchronize() end
Reloj.task = task_

-- ---------------------------------------------------------------- señales
local Conexion = { __tipo = "RBXScriptConnection" }
Conexion.__index = Conexion
Conexion.__tostring = function()
	return "Connection"
end

function Conexion.Disconnect(self: any)
	if not self.Connected then
		return
	end
	self.Connected = false
	local lista = self.__senal.conexiones
	local at = table.find(lista, self)
	if at then
		table.remove(lista, at)
	end
end

local Senal = { __tipo = "RBXScriptSignal" }
Senal.__index = Senal
Senal.__tostring = function(self: any)
	return "Signal " .. self.nombre
end

--- `alConectar` permite saber que alguien escucha (AbsoluteSize, remotos en espera…).
function Reloj.senal(dueno: Dueno, nombre: string, alConectar: ((any) -> ())?): any
	return setmetatable({ dueno = dueno, nombre = nombre, conexiones = {}, alConectar = alConectar }, Senal)
end

function Senal.Connect(self: any, fn: any): any
	assert(type(fn) == "function", `{self.nombre}:Connect espera una función`)
	local conexion = setmetatable({ Connected = true, __senal = self, __fn = fn }, Conexion)
	table.insert(self.conexiones, conexion)
	if self.alConectar then
		self.alConectar(self)
	end
	return conexion
end

function Senal.Once(self: any, fn: any): any
	local conexion: any
	conexion = self:Connect(function(...)
		if conexion.Connected then
			conexion:Disconnect()
			fn(...)
		end
	end)
	return conexion
end

function Senal.Wait(self: any): ...any
	local hilo = coroutine.running()
	local dueno = actual()
	self:Once(function(...)
		reanudar(dueno, hilo, ...)
	end)
	return coroutine.yield()
end

--- Dispara la señal: en modo diferido, los manejadores corren en el siguiente punto
--- de invocación; en modo inmediato, aquí mismo y del más nuevo al más viejo.
function Reloj.disparar(senal: any, ...: any)
	local lista = senal.conexiones
	if #lista == 0 then
		return
	end
	if Reloj.diferido then
		local args = table.pack(...)
		for i = #lista, 1, -1 do
			aplazar(senal.dueno, lista[i].__fn, args, lista[i])
		end
	else
		local copia = table.clone(lista)
		for i = #copia, 1, -1 do
			if copia[i].Connected then
				Reloj.lanzar(senal.dueno, copia[i].__fn, ...)
			end
		end
	end
end

return Reloj
