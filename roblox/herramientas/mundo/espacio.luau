--!strict
--[[ El mundo 3D: piezas, soldaduras, modelos, cámara, rayos y emisores. ]]

local Instancia = require("./instancia")
local Tipos = require("./tipos")

local roblox = Instancia.roblox
local CFrame, Vector3, Vector2 = roblox.CFrame, roblox.Vector3, roblox.Vector2
local M, L, W, T = Instancia.metodos, Instancia.leer, Instancia.escribir, Instancia.tras
local extra, forzar, esUn = Instancia.extra, Instancia.forzar, Instancia.esUn

local Espacio = {}

local IDENTIDAD = CFrame.identity

-- ---------------------------------------------------------------- piezas
local function marco(pieza: any): any
	local x = pieza.__x
	local weld = x and x.weld
	if weld then
		local p = weld.__p
		local frame = marco(p.Part0) * (p.C0 or IDENTIDAD)
		return if p.C1 then frame * p.C1:Inverse() else frame
	end
	return pieza.__p.CFrame or IDENTIDAD
end
Espacio.marco = marco

local function tamano(pieza: any): any
	return pieza.__p.Size or pieza.Size
end
Espacio.tamano = tamano

local function finito(v: any): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function mover(pieza: any, frame: any)
	if not finito(frame.Position) or not finito(frame.LookVector) then
		error(`CFrame no finito en {Instancia.ruta(pieza)}: {frame}`, 0)
	end
	local x = pieza.__x
	local weld = x and x.weld
	if weld then
		local p = weld.__p
		mover(p.Part0, frame * (p.C1 or IDENTIDAD) * (p.C0 or IDENTIDAD):Inverse())
		return
	end
	forzar(pieza, "CFrame", frame)
end
Espacio.mover = mover

L.BasePart.CFrame = marco
W.BasePart.CFrame = mover
L.BasePart.Position = function(self)
	return marco(self).Position
end
W.BasePart.Position = function(self, valor)
	local frame = marco(self)
	mover(self, frame - frame.Position + valor)
end
L.BasePart.Orientation = function(self)
	local x, y, z = marco(self):ToOrientation()
	return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
end
W.BasePart.Orientation = function(self, valor)
	mover(
		self,
		CFrame.new(marco(self).Position)
			* CFrame.fromOrientation(math.rad(valor.X), math.rad(valor.Y), math.rad(valor.Z))
	)
end
W.BasePart.Size = function(self, valor)
	if not finito(valor) or valor.X < 0.001 or valor.Y < 0.001 or valor.Z < 0.001 then
		self.__m:aviso(`Size {valor} se recorta al mínimo en {Instancia.ruta(self)}`)
		valor = valor:Max(Vector3.one * 0.001)
	elseif valor.X > 2048 or valor.Y > 2048 or valor.Z > 2048 then
		self.__m:aviso(`Size {valor} supera los 2048 studs en {Instancia.ruta(self)}`)
		valor = valor:Min(Vector3.one * 2048)
	end
	forzar(self, "Size", valor)
end

-- ---------------------------------------------------------------- soldaduras
local function soldar(weld: any)
	local x = extra(weld)
	local p = weld.__p
	local uno = p.Part1
	if x.soldada then
		extra(x.soldada).weld = nil
		x.soldada = nil
	end
	if weld.__padre and p.Part0 and uno and not weld.__muerta then
		assert(p.Part0 ~= uno, "Weld de una pieza consigo misma")
		extra(uno).weld = weld
		x.soldada = uno
	end
end
Espacio.soldar = soldar
T.JointInstance.Part0 = soldar
T.JointInstance.Part1 = soldar
Instancia.alClonar.Weld = soldar

--- ¿Está sujeta? Sigue las soldaduras hasta una pieza anclada.
function Espacio.sujeta(pieza: any): boolean
	local vueltas = 0
	while true do
		if pieza.Anchored then
			return true
		end
		local weld = pieza.__x and pieza.__x.weld
		if not weld or vueltas > 50 then
			return false
		end
		pieza = weld.__p.Part0
		vueltas += 1
	end
end

-- ---------------------------------------------------------------- modelos
local function piezasDe(modelo: any): { any }
	local lista = {}
	for _, d in Instancia.descendientes(modelo, {}) do
		if esUn(d, "BasePart") then
			table.insert(lista, d)
		end
	end
	return lista
end
Espacio.piezasDe = piezasDe

local function caja(piezas: { any }): (any, any)
	local menor, mayor = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, pieza in piezas do
		local frame, medio = marco(pieza), tamano(pieza) / 2
		local r, u, b = frame.RightVector, frame.UpVector, frame.LookVector
		local dx = math.abs(r.X) * medio.X + math.abs(u.X) * medio.Y + math.abs(b.X) * medio.Z
		local dy = math.abs(r.Y) * medio.X + math.abs(u.Y) * medio.Y + math.abs(b.Y) * medio.Z
		local dz = math.abs(r.Z) * medio.X + math.abs(u.Z) * medio.Y + math.abs(b.Z) * medio.Z
		local d = Vector3.new(dx, dy, dz)
		menor = menor:Min(frame.Position - d)
		mayor = mayor:Max(frame.Position + d)
	end
	return menor, mayor
end
Espacio.caja = caja

local function pivote(modelo: any): any
	local principal = modelo.__p.PrimaryPart
	if principal then
		return marco(principal)
	end
	local piezas = piezasDe(modelo)
	if #piezas == 0 then
		return IDENTIDAD
	end
	local a, b = caja(piezas)
	return CFrame.new((a + b) / 2)
end

function M.PVInstance.GetPivot(self)
	return if esUn(self, "BasePart") then marco(self) else pivote(self)
end
function M.PVInstance.PivotTo(self, destino)
	if esUn(self, "BasePart") then
		mover(self, destino)
		return
	end
	local origen = pivote(self):Inverse()
	local nuevos = {}
	for _, pieza in piezasDe(self) do
		if not (pieza.__x and pieza.__x.weld) then
			nuevos[pieza] = destino * (origen * marco(pieza))
		end
	end
	for pieza, frame in nuevos do
		mover(pieza, frame)
	end
end
function M.Model.GetBoundingBox(self)
	local a, b = caja(piezasDe(self))
	return CFrame.new((a + b) / 2), b - a
end
function M.Model.GetExtentsSize(self)
	local a, b = caja(piezasDe(self))
	return b - a
end

-- ---------------------------------------------------------------- puntos de anclaje
local function marcoPunto(punto: any): any
	local padre = punto.__padre
	local propio = punto.__p.CFrame or IDENTIDAD
	if padre and esUn(padre, "BasePart") and padre.__c.nombre ~= "Terrain" then
		return marco(padre) * propio
	end
	return propio
end
Espacio.marcoPunto = marcoPunto
L.Attachment.WorldCFrame = marcoPunto
L.Attachment.WorldPosition = function(self)
	return marcoPunto(self).Position
end
W.Attachment.WorldPosition = function(self, valor)
	assert(finito(valor), "WorldPosition no finita")
	local padre = self.__padre
	local base = if padre and esUn(padre, "BasePart") and padre.__c.nombre ~= "Terrain" then marco(padre) else IDENTIDAD
	forzar(self, "CFrame", CFrame.new(base:PointToObjectSpace(valor)))
end
L.Attachment.Position = function(self)
	return (self.__p.CFrame or IDENTIDAD).Position
end
W.Attachment.Position = function(self, valor)
	forzar(self, "CFrame", CFrame.new(valor))
end

function M.ParticleEmitter.Emit(self, cuantas)
	local m = self.__m
	m.particulas = (m.particulas or 0) + (cuantas or 16)
	local x = extra(self)
	x.ultima = { at = m.reloj.ahora, n = cuantas or 16 }
end
function M.ParticleEmitter.Clear() end
function M.Trail.Clear() end

-- ---------------------------------------------------------------- espacio de trabajo
function M.WorldRoot.BulkMoveTo(self, piezas, marcos, _modo)
	if #piezas ~= #marcos then
		error(`BulkMoveTo: {#piezas} piezas y {#marcos} marcos`, 0)
	end
	for i, pieza in piezas do
		if Tipos.de(pieza) ~= "Instance" or not esUn(pieza, "BasePart") then
			error(`BulkMoveTo: el elemento {i} no es una pieza`, 0)
		end
		if Tipos.de(marcos[i]) ~= "CFrame" then
			error(`BulkMoveTo: el marco {i} es {Tipos.de(marcos[i])}`, 0)
		end
		if pieza.__muerta then
			self.__m:aviso("BulkMoveTo sobre una pieza destruida")
		end
		mover(pieza, marcos[i])
	end
end

local function rayoCaja(origen: any, direccion: any, pieza: any): (number?, any?)
	local frame = marco(pieza)
	local o, d = frame:PointToObjectSpace(origen), frame:VectorToObjectSpace(direccion)
	local medio = tamano(pieza) / 2
	local entra, sale = 0, 1
	local normal = Vector3.zero
	for _, eje in { "X", "Y", "Z" } do
		local p, v, h = (o :: any)[eje], (d :: any)[eje], (medio :: any)[eje]
		if math.abs(v) < 1e-9 then
			if math.abs(p) > h then
				return nil
			end
		else
			local a, b = (-h - p) / v, (h - p) / v
			local signo = -1
			if a > b then
				a, b = b, a
				signo = 1
			end
			if a > entra then
				entra = a
				normal = Vector3.new(
					if eje == "X" then signo else 0,
					if eje == "Y" then signo else 0,
					if eje == "Z" then signo else 0
				)
			end
			sale = math.min(sale, b)
			if entra > sale then
				return nil
			end
		end
	end
	if entra <= 0 then
		return nil -- empieza dentro: Roblox no lo cuenta
	end
	return entra, frame:VectorToWorldSpace(normal)
end

function Espacio.rayo(espacio: any, origen: any, direccion: any, params: any?): any
	local mejor, donde, normal = math.huge, nil, nil
	local filtro = if params then params.FilterDescendantsInstances else {}
	local excluir = not params or params.FilterType.Name == "Exclude"
	for _, pieza in piezasDe(espacio) do
		if pieza.CanQuery == false or pieza.__c.nombre == "Terrain" then
			continue
		end
		local dentro = false
		for _, raiz in filtro do
			if raiz == pieza or M.Instance.IsDescendantOf(pieza, raiz) then
				dentro = true
				break
			end
		end
		if dentro == excluir and #filtro > 0 then
			continue
		end
		local t, n = rayoCaja(origen, direccion, pieza)
		if t and t < mejor then
			mejor, donde, normal = t, pieza, n
		end
	end
	if not donde then
		return nil
	end
	return Tipos.dato("RaycastResult", {
		Instance = donde,
		Position = origen + direccion * mejor,
		Normal = normal,
		Distance = direccion.Magnitude * mejor,
		Material = (donde :: any).Material,
	})
end
function M.WorldRoot.Raycast(self, origen, direccion, params)
	return Espacio.rayo(self, origen, direccion, params)
end

-- ---------------------------------------------------------------- cámara
local function lente(camara: any): (number, number, any)
	local vista = camara.ViewportSize
	return math.tan(math.rad(camara.FieldOfView) / 2), vista.X / vista.Y, vista
end

--- Punto del mundo → píxel de la ventana (z = distancia hacia delante).
function Espacio.proyectar(camara: any, punto: any): (any, boolean)
	local dentro = camara.CFrame:PointToObjectSpace(punto)
	local fondo = -dentro.Z
	local alto, forma, vista = lente(camara)
	local z = if math.abs(fondo) < 1e-6 then 1e-6 else fondo
	local x = dentro.X / (z * alto * forma)
	local y = dentro.Y / (z * alto)
	return Vector3.new((x + 1) / 2 * vista.X, (1 - y) / 2 * vista.Y, fondo),
		fondo > 0 and math.abs(x) <= 1 and math.abs(y) <= 1
end

local function rayoDe(camara: any, x: number, y: number, lejos: number): any
	local alto, forma, vista = lente(camara)
	local dx = (x / vista.X * 2 - 1) * alto * forma
	local dy = (1 - y / vista.Y * 2) * alto
	local direccion = camara.CFrame:VectorToWorldSpace(Vector3.new(dx, dy, -1).Unit)
	return roblox.Ray.new(camara.CFrame.Position + direccion * lejos, direccion)
end

function M.Camera.WorldToViewportPoint(self, punto)
	return Espacio.proyectar(self, punto)
end
function M.Camera.WorldToScreenPoint(self, punto)
	local p, visible = Espacio.proyectar(self, punto)
	local margen = self.__m.dispositivo.margen
	return Vector3.new(p.X - margen.izquierda, p.Y - margen.arriba, p.Z), visible
end
function M.Camera.ViewportPointToRay(self, x, y, lejos)
	return rayoDe(self, x, y, lejos or 0)
end
function M.Camera.ScreenPointToRay(self, x, y, lejos)
	local margen = self.__m.dispositivo.margen
	return rayoDe(self, x + margen.izquierda, y + margen.arriba, lejos or 0)
end
L.Camera.ViewportSize = function(self)
	local dispositivo = self.__m.dispositivo
	return if dispositivo then dispositivo.vista else Vector2.new(1, 1)
end

return Espacio
