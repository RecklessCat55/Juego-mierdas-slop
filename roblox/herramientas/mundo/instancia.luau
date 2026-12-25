--!strict
--[[
	Instancias simuladas. Cada lectura, escritura y llamada se comprueba contra el
	recorte de la API oficial (api.json): lo que en Roblox daría error, aquí también.

	Los módulos de servicios registran el comportamiento en `metodos`, `leer`,
	`escribir` y `tras`; lo que nadie ha registrado falla con «no está simulado».
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Reloj = require("./reloj")
local Tipos = require("./tipos")

local Instancia = {}

local API: any = nil
do
	local raiz = process.env.MUNDO_API or "herramientas/mundo/api.json"
	API = serde.decode("json", fs.readFile(raiz))
end

type Entrada = { [string]: any }
export type Clase = { nombre: string, busca: { [string]: Entrada }, creable: boolean, padres: { [string]: boolean }, defectos: { [string]: any } }

type Registro = { [string]: { [string]: any } }
local function registro(): Registro
	return setmetatable({}, {
		__index = function(self, clave)
			local nuevo = {}
			rawset(self, clave, nuevo)
			return nuevo
		end,
	}) :: any
end
--- metodos.Clase.Nombre = function(self, …)
Instancia.metodos = registro()
--- leer.Clase.Propiedad = function(self) → valor
Instancia.leer = registro()
--- escribir.Clase.Propiedad = function(self, valor): sustituye a guardar el valor
Instancia.escribir = registro()
--- tras.Clase.Propiedad = function(self, valor, anterior): efecto después de guardar
Instancia.tras = registro()
--- alConectar.Clase.Evento = function(self, senal)
Instancia.alConectar = registro()
Instancia.obsoletos = {} :: { [string]: number }

local clases: { [string]: Clase } = {}

local function esInstancia(valor: any): boolean
	return type(valor) == "table" and Tipos.de(valor) == "Instance"
end
Instancia.es = esInstancia

local function esUn(self: any, nombre: string): boolean
	return self.__c.padres[nombre] == true
end
Instancia.esUn = esUn

local function ruta(self: any): string
	local partes = { self.__p.Name or self.__c.nombre }
	local padre = self.__padre
	while padre do
		if padre.__c.nombre == "DataModel" then
			break
		end
		table.insert(partes, 1, padre.__p.Name or padre.__c.nombre)
		padre = padre.__padre
	end
	return table.concat(partes, ".")
end
Instancia.ruta = ruta

local function obsoleto(que: string)
	Instancia.obsoletos[que] = (Instancia.obsoletos[que] or 0) + 1
end

local function envolver(clase: string, nombre: string, definicion: any, fn: any): any
	local params, banderas = definicion[1], definicion[2]
	local etiqueta = `{clase}:{nombre}`
	if string.find(banderas, "x", 1, true) then
		return function()
			error(`The current thread cannot call '{nombre}' ({etiqueta} no es para scripts del juego)`, 2)
		end
	end
	if not fn then
		return function()
			error(`{etiqueta} no está simulado (herramientas/mundo)`, 2)
		end
	end
	local viejo = string.find(banderas, "d", 1, true) ~= nil
	local cede = string.find(banderas, "y", 1, true) ~= nil
	return function(self: any, ...: any): ...any
		if not esInstancia(self) then
			error(`Expected ':' not '.' calling member function {nombre}`, 2)
		end
		if viejo then
			obsoleto(etiqueta)
		end
		if cede and not coroutine.isyieldable() then
			error(`{etiqueta}: attempt to yield across metamethod/C-call boundary`, 2)
		end
		for i, param in params do
			local valor = (select(i, ...))
			if valor == nil then
				if param[4] == 0 and param[3] ~= "Tuple" and param[3] ~= "Variant" then
					error(`Argument {i} missing or nil ({etiqueta}, «{param[1]}»)`, 2)
				end
			else
				local falla = Tipos.falla(param[2], param[3], valor, esUn)
				if falla then
					error(
						`Unable to cast {Tipos.de(valor)} to {falla} ({etiqueta}, argumento {i} «{param[1]}»)`,
						2
					)
				end
			end
		end
		return fn(self, ...)
	end
end

local function clase(nombre: string): Clase
	local hecha = clases[nombre]
	if hecha then
		return hecha
	end
	local crudo = API[nombre]
	if not crudo then
		error(`La clase «{nombre}» no está en api.json: ejecuta herramientas/api.py`, 0)
	end
	local arriba: Clase? = if API[crudo.s] then clase(crudo.s) else nil
	local busca: { [string]: Entrada } = if arriba then table.clone(arriba.busca) else {}
	local padres: { [string]: boolean } = if arriba then table.clone(arriba.padres) else {}
	padres[nombre] = true
	local function tiene(banderas: string, letra: string): boolean
		return string.find(banderas, letra, 1, true) ~= nil
	end
	for prop, dato in crudo.p or {} do
		busca[prop] = {
			k = "p",
			cat = dato[1],
			tipo = dato[2],
			ro = tiene(dato[3], "r") or tiene(dato[3], "w"),
			prohibida = tiene(dato[3], "n") or tiene(dato[3], "x"),
			vieja = tiene(dato[3], "d"),
		}
	end
	for evento, banderas in crudo.e or {} do
		busca[evento] = { k = "e", prohibida = tiene(banderas, "x"), vieja = tiene(banderas, "d") }
	end
	for llamada in crudo.c or {} do
		busca[llamada] = { k = "c" }
	end
	-- lo registrado para esta clase (también puede refinar algo heredado)
	for metodo, definicion in crudo.m or {} do
		busca[metodo] = {
			k = "m",
			def = definicion,
			fn = envolver(nombre, metodo, definicion, rawget(Instancia.metodos[nombre], metodo)),
		}
	end
	for metodo, fn in Instancia.metodos[nombre] do
		local entrada = busca[metodo]
		assert(entrada and entrada.k == "m", `{nombre}:{metodo} no existe en la API`)
		if not (crudo.m and crudo.m[metodo]) then
			busca[metodo] = { k = "m", def = entrada.def, fn = envolver(nombre, metodo, entrada.def, fn) }
		end
	end
	for _, campo in { "leer", "escribir", "tras" } do
		for prop, fn in (Instancia :: any)[campo][nombre] do
			local entrada = busca[prop]
			assert(entrada and entrada.k == "p", `{nombre}.{prop} no existe en la API`)
			entrada = table.clone(entrada)
			entrada[campo] = fn
			busca[prop] = entrada
		end
	end
	for evento, fn in Instancia.alConectar[nombre] do
		local entrada = busca[evento]
		assert(entrada and entrada.k == "e", `{nombre}.{evento} no existe en la API`)
		busca[evento] = { k = "e", alConectar = fn }
	end
	hecha = {
		nombre = nombre,
		busca = busca,
		padres = padres,
		creable = not table.find(crudo.t, "NotCreatable"),
		defectos = {},
	}
	clases[nombre] = hecha :: any
	return hecha :: any
end
Instancia.clase = clase

local SIN = newproxy()

local function defecto(c: Clase, prop: string, entrada: Entrada): any
	local valor = c.defectos[prop]
	if valor == nil then
		valor = Tipos.porDefecto(c.nombre, prop)
		if valor == nil then
			-- de la clase más concreta a la más general
			local actual = c.nombre
			while valor == nil and API[actual] do
				local tabla = Tipos.FALTAN[actual]
				valor = tabla and tabla[prop]
				actual = API[actual].s
			end
		end
		if valor == nil then
			if entrada.cat == "Class" then
				valor = SIN
			else
				error(`sin valor por defecto conocido: {c.nombre}.{prop} (añádelo a tipos.luau)`, 0)
			end
		end
		c.defectos[prop] = valor
	end
	return if valor == SIN then nil else valor
end

-- ---------------------------------------------------------------- señales
local function senalDe(self: any, nombre: string, entrada: Entrada?): any
	local senales = self.__s
	if not senales then
		senales = {}
		self.__s = senales
	end
	local senal = senales[nombre]
	if not senal then
		local gancho = entrada and entrada.alConectar
		senal = Reloj.senal(self.__m, `{self.__c.nombre}.{nombre}`, if gancho
			then function(s: any)
				gancho(self, s)
			end
			else nil)
		senales[nombre] = senal
	end
	return senal
end
Instancia.senalDe = senalDe

--- Dispara un evento sólo si alguien lo escucha.
local function emitir(self: any, nombre: string, ...: any)
	local senal = self.__s and self.__s[nombre]
	if senal then
		Reloj.disparar(senal, ...)
	end
end
Instancia.emitir = emitir

local function avisarCambio(self: any, prop: string)
	local senales = self.__s
	if senales then
		local propia = senales["@" .. prop]
		if propia then
			Reloj.disparar(propia)
		end
		if senales.Changed then
			Reloj.disparar(senales.Changed, prop)
		end
	end
end
Instancia.avisarCambio = avisarCambio

-- ---------------------------------------------------------------- jerarquía
local function descendientes(self: any, salida: { any }): { any }
	for _, hijo in self.__h do
		table.insert(salida, hijo)
		descendientes(hijo, salida)
	end
	return salida
end
Instancia.descendientes = descendientes

local function ponerPadre(self: any, nuevo: any)
	local viejo = self.__padre or nil
	if viejo == nuevo then
		return
	end
	if self.__muerta then
		error(
			`The Parent property of {self.__p.Name} is locked, current parent: NULL, new parent {nuevo and nuevo.__p.Name}`,
			0
		)
	end
	if nuevo then
		if nuevo.__m ~= self.__m then
			error(`{ruta(self)}: mezcla de mundos (servidor y cliente) al emparentar en {ruta(nuevo)}`, 0)
		end
		local arriba = nuevo
		while arriba do
			if arriba == self then
				error(`Attempt to set parent of {ruta(self)} would result in circular reference`, 0)
			end
			arriba = arriba.__padre
		end
	end
	if viejo then
		local ancestro = viejo
		while ancestro do
			if ancestro.__s and ancestro.__s.DescendantRemoving then
				emitir(ancestro, "DescendantRemoving", self)
				for _, d in descendientes(self, {}) do
					emitir(ancestro, "DescendantRemoving", d)
				end
			end
			ancestro = ancestro.__padre
		end
		local lista = viejo.__h
		local at = table.find(lista, self)
		if at then
			table.remove(lista, at)
		end
	end
	self.__padre = nuevo or false
	if nuevo then
		table.insert(nuevo.__h, self)
	end
	local alMover = self.__m.alMover
	if alMover then
		alMover(self, viejo, nuevo)
	end
	if viejo then
		emitir(viejo, "ChildRemoved", self)
	end
	if nuevo then
		emitir(nuevo, "ChildAdded", self)
		local ancestro = nuevo
		while ancestro do
			if ancestro.__s and ancestro.__s.DescendantAdded then
				emitir(ancestro, "DescendantAdded", self)
				for _, d in descendientes(self, {}) do
					emitir(ancestro, "DescendantAdded", d)
				end
			end
			ancestro = ancestro.__padre
		end
	end
	avisarCambio(self, "Parent")
	emitir(self, "AncestryChanged", self, nuevo)
end
Instancia.ponerPadre = ponerPadre

--- Guarda una propiedad sin comprobar si los scripts pueden escribirla (uso interno).
local function guardar(self: any, prop: string, valor: any, entrada: Entrada)
	local antes = self.__p[prop]
	if antes == valor then
		return
	end
	self.__p[prop] = valor
	if entrada.tras then
		entrada.tras(self, valor, antes)
	end
	local alCambiar = self.__m.alCambiar
	if alCambiar then
		alCambiar(self, prop, valor)
	end
	if self.__s then
		avisarCambio(self, prop)
	end
end

--- El motor (no un script) cambia una propiedad de sólo lectura.
function Instancia.forzar(self: any, prop: string, valor: any)
	guardar(self, prop, valor, self.__c.busca[prop])
end

local meta: any = { __tipo = "Instance" }

meta.__index = function(self: any, clave: any): any
	local entrada = self.__c.busca[clave]
	if entrada then
		local k = entrada.k
		if k == "p" then
			if entrada.prohibida then
				error(`The current thread cannot read '{clave}' ({self.__c.nombre}.{clave})`, 2)
			end
			if entrada.vieja then
				obsoleto(`{self.__c.nombre}.{clave}`)
			end
			if entrada.leer then
				return entrada.leer(self)
			end
			local valor = self.__p[clave]
			if valor == nil then
				if clave == "Parent" then
					return self.__padre or nil
				end
				return defecto(self.__c, clave, entrada)
			end
			return valor
		elseif k == "m" then
			return entrada.fn
		elseif k == "e" then
			if entrada.prohibida then
				error(`The current thread cannot access '{clave}' ({self.__c.nombre})`, 2)
			end
			return senalDe(self, clave, entrada)
		end
		error(`{clave} is a callback member of {self.__c.nombre}; you can only set the callback value`, 2)
	end
	for _, hijo in self.__h do
		if hijo.__p.Name == clave then
			return hijo
		end
	end
	error(`{tostring(clave)} is not a valid member of {self.__c.nombre} "{ruta(self)}"`, 2)
end

meta.__newindex = function(self: any, clave: any, valor: any)
	local entrada = self.__c.busca[clave]
	if not entrada then
		error(`{tostring(clave)} is not a valid member of {self.__c.nombre} "{ruta(self)}"`, 2)
	end
	if entrada.k == "c" then
		rawset(self.__p, clave, valor)
		return
	elseif entrada.k ~= "p" then
		error(`{clave} is not a valid member of {self.__c.nombre} (no se puede asignar)`, 2)
	end
	if entrada.ro or entrada.prohibida then
		error(`Unable to assign property {clave}. Property is read only ({self.__c.nombre})`, 2)
	end
	if entrada.vieja then
		obsoleto(`{self.__c.nombre}.{clave}`)
	end
	local falla = Tipos.falla(entrada.cat, entrada.tipo, valor, esUn)
	if falla then
		error(
			`Unable to assign property {clave}. {falla} expected, got {Tipos.de(valor)} ({ruta(self)}: {self.__c.nombre})`,
			2
		)
	end
	if clave == "Parent" then
		ponerPadre(self, valor)
		return
	end
	if entrada.tipo == "string" or entrada.tipo == "ContentId" then
		valor = tostring(valor)
	elseif entrada.tipo == "int" or entrada.tipo == "int64" then
		valor = if valor >= 0 then math.floor(valor) else math.ceil(valor)
	end
	if entrada.escribir then
		entrada.escribir(self, valor)
		return
	end
	guardar(self, clave, valor, entrada)
end

meta.__tostring = function(self: any): string
	return self.__p.Name or self.__c.nombre
end
meta.__iter = function()
	error("attempt to iterate over a Instance value")
end
meta.__len = function()
	error("attempt to get length of a Instance value")
end

--- Crea sin pasar por Instance.new (servicios, jugadores…).
function Instancia.crear(mundo: any, nombre: string, props: { [string]: any }?, padre: any?): any
	local c = clase(nombre)
	mundo.creadas = (mundo.creadas or 0) + 1
	local self = setmetatable({
		__c = c,
		__p = { Name = nombre },
		__h = {},
		__padre = false,
		__a = false,
		__s = false,
		__m = mundo,
		__x = false,
		__muerta = false,
		__espejos = false,
	}, meta)
	if props then
		for clave, valor in props do
			self.__p[clave] = valor
		end
	end
	if padre then
		ponerPadre(self, padre)
	end
	return self
end

--- Instance.new de los scripts.
function Instancia.nueva(mundo: any, nombre: any, padre: any?): any
	if type(nombre) ~= "string" or not API[nombre] then
		error(`Unable to create an Instance of type "{tostring(nombre)}"`, 2)
	end
	local c = clase(nombre)
	if not c.creable then
		error(`Unable to create an Instance of type "{nombre}" (no se puede crear desde un script)`, 2)
	end
	local self = Instancia.crear(mundo, nombre)
	if padre then
		obsoleto("Instance.new(clase, padre)")
		ponerPadre(self, padre)
	end
	return self
end

local function destruir(self: any)
	if self.__muerta then
		return
	end
	emitir(self, "Destroying")
	-- los hijos avisan antes de que el árbol se desmonte
	for _, hijo in table.clone(self.__h) do
		destruir(hijo)
	end
	ponerPadre(self, nil)
	self.__muerta = true
	local senales = self.__s
	if senales then
		-- lo ya disparado (Destroying incluido) llega; lo nuevo, no
		local function soltar()
			for _, senal in senales do
				for _, conexion in table.clone(senal.conexiones) do
					conexion:Disconnect()
				end
			end
		end
		if Reloj.diferido then
			Reloj.task.defer(soltar)
		else
			soltar()
		end
	end
end
Instancia.destruir = destruir

-- ---------------------------------------------------------------- métodos comunes
local I = Instancia.metodos.Instance
local O = Instancia.metodos.Object

function O.IsA(self, nombre)
	return esUn(self, nombre)
end
function O.GetPropertyChangedSignal(self, prop)
	local entrada = self.__c.busca[prop]
	if not entrada or entrada.k ~= "p" then
		error(`{prop} is not a valid property name.`, 3)
	end
	local gancho = rawget(Instancia.alConectar :: any, "@" .. prop)
	return senalDe(self, "@" .. prop, if gancho then { alConectar = gancho } else nil)
end
function I.GetChildren(self)
	return table.clone(self.__h)
end
function I.GetDescendants(self)
	return descendientes(self, {})
end
function I.GetFullName(self)
	return ruta(self)
end
function I.FindFirstChild(self, nombre, hondo)
	for _, hijo in self.__h do
		if hijo.__p.Name == nombre then
			return hijo
		end
	end
	if hondo then
		for _, d in descendientes(self, {}) do
			if d.__p.Name == nombre then
				return d
			end
		end
	end
	return nil
end
function I.FindFirstChildOfClass(self, nombre)
	for _, hijo in self.__h do
		if hijo.__c.nombre == nombre then
			return hijo
		end
	end
	return nil
end
function I.FindFirstChildWhichIsA(self, nombre, hondo)
	for _, hijo in if hondo then descendientes(self, {}) else self.__h do
		if esUn(hijo, nombre) then
			return hijo
		end
	end
	return nil
end
function I.FindFirstAncestor(self, nombre)
	local padre = self.__padre
	while padre do
		if padre.__p.Name == nombre then
			return padre
		end
		padre = padre.__padre
	end
	return nil
end
function I.FindFirstAncestorOfClass(self, nombre)
	local padre = self.__padre
	while padre do
		if padre.__c.nombre == nombre then
			return padre
		end
		padre = padre.__padre
	end
	return nil
end
function I.FindFirstAncestorWhichIsA(self, nombre)
	local padre = self.__padre
	while padre do
		if esUn(padre, nombre) then
			return padre
		end
		padre = padre.__padre
	end
	return nil
end
function I.IsDescendantOf(self, otro)
	local padre = self.__padre
	while padre do
		if padre == otro then
			return true
		end
		padre = padre.__padre
	end
	return false
end
function I.IsAncestorOf(self, otro)
	return I.IsDescendantOf(otro, self)
end
function I.WaitForChild(self, nombre, limite)
	local desde = Reloj.ahora
	local avisado = false
	while true do
		for _, hijo in self.__h do
			if hijo.__p.Name == nombre then
				return hijo
			end
		end
		if limite and Reloj.ahora - desde >= limite then
			return nil
		end
		if not avisado and not limite and Reloj.ahora - desde > 5 then
			avisado = true
			self.__m:fallo(`Infinite yield possible on '{ruta(self)}:WaitForChild("{nombre}")'`)
		end
		Reloj.task.wait()
	end
end
function I.Destroy(self)
	destruir(self)
end
function I.ClearAllChildren(self)
	for _, hijo in table.clone(self.__h) do
		destruir(hijo)
	end
end
function I.Clone(self)
	local pares: { [any]: any } = {}
	local function copiar(origen: any): any
		local copia = Instancia.crear(origen.__m, origen.__c.nombre)
		copia.__p = table.clone(origen.__p)
		copia.__a = if origen.__a then table.clone(origen.__a) else false
		pares[origen] = copia
		for _, hijo in origen.__h do
			ponerPadre(copiar(hijo), copia)
		end
		return copia
	end
	local raiz = copiar(self)
	for origen, copia in pares do
		for prop, valor in copia.__p do
			if esInstancia(valor) and pares[valor] then
				copia.__p[prop] = pares[valor]
			end
		end
		local alClonar = Instancia.alClonar[origen.__c.nombre]
		if alClonar then
			alClonar(copia)
		end
	end
	return raiz
end
Instancia.alClonar = {} :: { [string]: (any) -> () }

local ATRIBUTOS = {
	string = true,
	boolean = true,
	number = true,
	UDim = true,
	UDim2 = true,
	BrickColor = true,
	Color3 = true,
	Vector2 = true,
	Vector3 = true,
	CFrame = true,
	NumberSequence = true,
	ColorSequence = true,
	NumberRange = true,
	Rect = true,
	Font = true,
	EnumItem = true,
}

function Instancia.ponerAtributo(self: any, nombre: string, valor: any)
	local tabla = self.__a
	if not tabla then
		tabla = {}
		self.__a = tabla
	end
	if tabla[nombre] == valor then
		return
	end
	tabla[nombre] = valor
	local alAtributo = self.__m.alAtributo
	if alAtributo then
		alAtributo(self, nombre, valor)
	end
	emitir(self, "AttributeChanged", nombre)
	emitir(self, "#" .. nombre)
end
function I.SetAttribute(self, nombre, valor)
	if not string.match(nombre, "^[%w_%-%./]+$") or string.len(nombre) > 100 or string.sub(nombre, 1, 3) == "RBX" then
		error(`Attribute name «{nombre}» no es válido`, 3)
	end
	if valor ~= nil and not ATRIBUTOS[Tipos.de(valor)] then
		error(`{Tipos.de(valor)} is not a supported attribute type`, 3)
	end
	Instancia.ponerAtributo(self, nombre, valor)
end
function I.GetAttribute(self, nombre)
	local tabla = self.__a
	return if tabla then tabla[nombre] else nil
end
function I.GetAttributes(self)
	return if self.__a then table.clone(self.__a) else {}
end
function I.GetAttributeChangedSignal(self, nombre)
	return senalDe(self, "#" .. nombre)
end
function I.AddTag(self, etiqueta)
	local x = self.__x or {}
	self.__x = x
	x.tags = x.tags or {}
	x.tags[etiqueta] = true
end
function I.HasTag(self, etiqueta)
	return self.__x and self.__x.tags and self.__x.tags[etiqueta] == true or false
end
function I.IsPropertyModified(self, prop)
	return self.__p[prop] ~= nil
end

Instancia.leer.Object.ClassName = function(self)
	return self.__c.nombre
end

--- Datos privados del simulador para una instancia.
function Instancia.extra(self: any): any
	local x = self.__x
	if not x then
		x = {}
		self.__x = x
	end
	return x
end

Instancia.roblox = roblox
return Instancia
