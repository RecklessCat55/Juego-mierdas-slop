--!strict
--[[
	Maquetación de interfaces: calcula AbsoluteSize/AbsolutePosition como el motor
	(escala, anclas, UIScale, relación de aspecto, topes, listas, rejillas, márgenes y
	listas con desplazamiento) y sabe qué botón recibe un toque en un punto.
]]

local Instancia = require("./instancia")
local Reloj = require("./reloj")

local roblox = Instancia.roblox
local Vector2 = roblox.Vector2
local M, L = Instancia.metodos, Instancia.leer
local esUn, extra = Instancia.esUn, Instancia.extra

local Interfaz = {}

export type Caja = { x: number, y: number, w: number, h: number, escala: number }

local function hijo(self: any, clase: string): any
	for _, h in self.__h do
		if h.__c.nombre == clase then
			return h
		end
	end
	return nil
end
Interfaz.hijo = hijo

--- Cambia al tocar cualquier propiedad que pueda mover algo.
local NEUTRAS: { [string]: boolean } = {}
for _, prop in
	{
		"BackgroundColor3",
		"BackgroundTransparency",
		"TextColor3",
		"TextTransparency",
		"TextStrokeTransparency",
		"TextStrokeColor3",
		"ImageColor3",
		"ImageTransparency",
		"GroupTransparency",
		"GroupColor3",
		"Rotation",
		"Color",
		"Transparency",
		"Offset",
		"ZIndex",
		"Name",
		"Text",
		"Active",
		"Interactable",
		"StudsOffset",
		"StudsOffsetWorldSpace",
		"Adornee",
		"Thickness",
		"CurrentCamera",
		"Ambient",
		"LightColor",
		"LightDirection",
		"ScrollBarImageColor3",
		"FontFace",
	}
do
	NEUTRAS[prop] = true
end
function Interfaz.afecta(self: any, prop: string): boolean
	return not NEUTRAS[prop] and (self.__c.padres.GuiBase2d or self.__c.padres.UIBase) == true
end

local caja: (any) -> Caja

local function esVisible(o: any): boolean
	return o.Visible
end

--- Superficie disponible de una pantalla raíz, en su propio sistema de coordenadas.
local function lienzo(raiz: any): Caja
	local clase = raiz.__c.nombre
	if clase == "ScreenGui" then
		local d = raiz.__m.dispositivo
		local m = d.margen
		local vista = d.vista
		local modo = raiz.ScreenInsets.Name
		if raiz.IgnoreGuiInset or modo == "DeviceSafeInsets" or modo == "None" then
			local lado = if modo == "None" or raiz.IgnoreGuiInset then 0 else 1
			return {
				x = -m.izquierda + m.izquierda * lado,
				y = -m.arriba,
				w = vista.X - (m.izquierda + m.derecha) * lado,
				h = vista.Y - m.abajo * lado,
				escala = 1,
			}
		end
		return {
			x = 0,
			y = 0,
			w = vista.X - m.izquierda - m.derecha,
			h = vista.Y - m.arriba - m.abajo,
			escala = 1,
		}
	elseif clase == "BillboardGui" then
		local t = raiz.Size
		return { x = 0, y = 0, w = t.X.Scale * 50 + t.X.Offset, h = t.Y.Scale * 50 + t.Y.Offset, escala = 1 }
	elseif clase == "SurfaceGui" then
		local pieza = raiz.Adornee or raiz.__padre
		if raiz.SizingMode.Name == "PixelsPerStud" and pieza and esUn(pieza, "BasePart") then
			local t = pieza.Size
			local cara = raiz.Face.Name
			local ancho, alto = t.X, t.Y
			if cara == "Left" or cara == "Right" then
				ancho = t.Z
			elseif cara == "Top" or cara == "Bottom" then
				alto = t.Z
			end
			return { x = 0, y = 0, w = ancho * raiz.PixelsPerStud, h = alto * raiz.PixelsPerStud, escala = 1 }
		end
		local t = raiz.CanvasSize
		return { x = 0, y = 0, w = t.X, h = t.Y, escala = 1 }
	end
	return { x = 0, y = 0, w = 0, h = 0, escala = 1 }
end
Interfaz.lienzo = lienzo

--- Hueco interior de un objeto: donde se colocan sus hijos.
local function interior(o: any): Caja
	if esUn(o, "LayerCollector") then
		return lienzo(o)
	end
	local c = caja(o)
	local x, y, w, h = c.x, c.y, c.w, c.h
	if esUn(o, "ScrollingFrame") then
		local lienzoTam = o.CanvasSize
		local ancho = math.max(w, lienzoTam.X.Scale * w + lienzoTam.X.Offset * c.escala)
		local alto = math.max(h, lienzoTam.Y.Scale * h + lienzoTam.Y.Offset * c.escala)
		local p = o.CanvasPosition
		x, y, w, h = x - p.X, y - p.Y, ancho, alto
	end
	local margen = hijo(o, "UIPadding")
	if margen then
		local izq = margen.PaddingLeft.Scale * w + margen.PaddingLeft.Offset * c.escala
		local der = margen.PaddingRight.Scale * w + margen.PaddingRight.Offset * c.escala
		local arr = margen.PaddingTop.Scale * h + margen.PaddingTop.Offset * c.escala
		local aba = margen.PaddingBottom.Scale * h + margen.PaddingBottom.Offset * c.escala
		x, y, w, h = x + izq, y + arr, math.max(0, w - izq - der), math.max(0, h - arr - aba)
	end
	return { x = x, y = y, w = w, h = h, escala = c.escala }
end

local function restringe(o: any, w: number, h: number, escala: number): (number, number)
	local tope = hijo(o, "UISizeConstraint")
	if tope then
		local a, b = tope.MinSize, tope.MaxSize
		w = math.clamp(w, math.min(a.X, b.X) * escala, b.X * escala)
		h = math.clamp(h, math.min(a.Y, b.Y) * escala, b.Y * escala)
	end
	local aspecto = hijo(o, "UIAspectRatioConstraint")
	if aspecto then
		local r = aspecto.AspectRatio
		if aspecto.AspectType.Name == "FitWithinMaxSize" then
			if w > h * r then
				w = h * r
			else
				h = w / r
			end
		elseif aspecto.DominantAxis.Name == "Width" then
			h = w / r
		else
			w = h * r
		end
	end
	return w, h
end

local function medida(o: any, dentro: Caja): (number, number)
	local t = o.Size
	local bw, bh = dentro.w, dentro.h
	local modo = o.SizeConstraint.Name
	if modo == "RelativeXX" then
		bh = bw
	elseif modo == "RelativeYY" then
		bw = bh
	end
	local w = t.X.Scale * bw + t.X.Offset * dentro.escala
	local h = t.Y.Scale * bh + t.Y.Offset * dentro.escala
	return restringe(o, math.max(0, w), math.max(0, h), dentro.escala)
end

local function escalaPropia(o: any): number
	local s = hijo(o, "UIScale")
	return if s then s.Scale else 1
end

local function poner(o: any, version: number, x: number, y: number, w: number, h: number, escala: number)
	local e = extra(o)
	e.caja = { x = x, y = y, w = w, h = h, escala = escala }
	e.cajaV = version
end

--- Hijos que participan en una lista o rejilla, ya ordenados.
local function ordenados(padre: any, orden: any): { any }
	local lista: { any } = {}
	local at: { [any]: number } = {}
	for i, h in padre.__h do
		if esUn(h, "GuiObject") and esVisible(h) then
			table.insert(lista, h)
			at[h] = i
		end
	end
	local porNombre = orden.SortOrder.Name == "Name"
	table.sort(lista, function(a, b)
		if porNombre then
			if a.__p.Name ~= b.__p.Name then
				return a.__p.Name < b.__p.Name
			end
		elseif a.LayoutOrder ~= b.LayoutOrder then
			return a.LayoutOrder < b.LayoutOrder
		end
		return at[a] < at[b]
	end)
	return lista
end
Interfaz.ordenados = ordenados

local FRACCION: { [string]: number } = { Left = 0, Top = 0, Center = 0.5, Right = 1, Bottom = 1 }

local function repartirLista(padre: any, orden: any, version: number)
	local dentro = interior(padre)
	local lista = ordenados(padre, orden)
	local vertical = orden.FillDirection.Name == "Vertical"
	local hueco = orden.Padding.Scale * (if vertical then dentro.h else dentro.w)
		+ orden.Padding.Offset * dentro.escala
	local medidas: { { w: number, h: number, s: number } } = {}
	local largo, ancho = 0, 0
	for i, o in lista do
		local w, h = medida(o, dentro)
		local s = escalaPropia(o)
		medidas[i] = { w = w * s, h = h * s, s = s }
		largo += (if vertical then h else w) * s + (if i > 1 then hueco else 0)
		ancho = math.max(ancho, (if vertical then w else h) * s)
	end
	local fx = FRACCION[orden.HorizontalAlignment.Name]
	local fy = FRACCION[orden.VerticalAlignment.Name]
	local cursor = if vertical then dentro.y + (dentro.h - largo) * fy else dentro.x + (dentro.w - largo) * fx
	for i, o in lista do
		local m = medidas[i]
		if vertical then
			poner(o, version, dentro.x + (dentro.w - m.w) * fx, cursor, m.w, m.h, dentro.escala * m.s)
			cursor += m.h + hueco
		else
			poner(o, version, cursor, dentro.y + (dentro.h - m.h) * fy, m.w, m.h, dentro.escala * m.s)
			cursor += m.w + hueco
		end
	end
	extra(orden).contenido = if vertical then Vector2.new(ancho, largo) else Vector2.new(largo, ancho)
end

local function repartirRejilla(padre: any, orden: any, version: number)
	local dentro = interior(padre)
	local lista = ordenados(padre, orden)
	local e = dentro.escala
	local celda, entre = orden.CellSize, orden.CellPadding
	local cw = celda.X.Scale * dentro.w + celda.X.Offset * e
	local ch = celda.Y.Scale * dentro.h + celda.Y.Offset * e
	local px = entre.X.Scale * dentro.w + entre.X.Offset * e
	local py = entre.Y.Scale * dentro.h + entre.Y.Offset * e
	local horizontal = orden.FillDirection.Name == "Horizontal"
	local caben = if horizontal
		then math.floor((dentro.w + px + 0.01) / math.max(1, cw + px))
		else math.floor((dentro.h + py + 0.01) / math.max(1, ch + py))
	caben = math.max(1, caben)
	if orden.FillDirectionMaxCells > 0 then
		caben = math.min(caben, orden.FillDirectionMaxCells)
	end
	local n = #lista
	local usadas = math.min(n, caben)
	local lineas = math.ceil(n / caben)
	local columnas, filas = if horizontal then usadas else lineas, if horizontal then lineas else usadas
	local tw = columnas * cw + math.max(0, columnas - 1) * px
	local th = filas * ch + math.max(0, filas - 1) * py
	local x0 = dentro.x + (dentro.w - tw) * FRACCION[orden.HorizontalAlignment.Name]
	local y0 = dentro.y + (dentro.h - th) * FRACCION[orden.VerticalAlignment.Name]
	for i, o in lista do
		local a, b = (i - 1) % caben, (i - 1) // caben
		local col, fil = if horizontal then a else b, if horizontal then b else a
		local w, h = restringe(o, cw, ch, e)
		local s = escalaPropia(o)
		local cx, cy = x0 + col * (cw + px) + cw / 2, y0 + fil * (ch + py) + ch / 2
		poner(o, version, cx - w * s / 2, cy - h * s / 2, w * s, h * s, e * s)
	end
	extra(orden).contenido = Vector2.new(tw, th)
end

caja = function(o: any): Caja
	local e = extra(o)
	local version = o.__m.versionUi
	if e.cajaV == version then
		return e.caja
	end
	if esUn(o, "LayerCollector") then
		e.caja = lienzo(o)
		e.cajaV = version
		return e.caja
	end
	local padre = o.__padre
	if not padre or not (esUn(padre, "GuiObject") or esUn(padre, "LayerCollector")) then
		poner(o, version, 0, 0, 0, 0, 1)
		return e.caja
	end
	local lista = hijo(padre, "UIListLayout")
	local rejilla = hijo(padre, "UIGridLayout")
	if (lista or rejilla) and esVisible(o) then
		if lista then
			repartirLista(padre, lista, version)
		else
			repartirRejilla(padre, rejilla, version)
		end
		return e.caja
	end
	local dentro = interior(padre)
	local w, h = medida(o, dentro)
	local s = escalaPropia(o)
	w *= s
	h *= s
	local p, ancla = o.Position, o.AnchorPoint
	local x = dentro.x + p.X.Scale * dentro.w + p.X.Offset * dentro.escala - ancla.X * w
	local y = dentro.y + p.Y.Scale * dentro.h + p.Y.Offset * dentro.escala - ancla.Y * h
	poner(o, version, x, y, w, h, dentro.escala * s)
	return e.caja
end
Interfaz.caja = caja

L.GuiBase2d.AbsoluteSize = function(self)
	local c = caja(self)
	return Vector2.new(math.round(c.w), math.round(c.h))
end
L.GuiBase2d.AbsolutePosition = function(self)
	local c = caja(self)
	return Vector2.new(math.round(c.x), math.round(c.y))
end
L.UIGridStyleLayout.AbsoluteContentSize = function(self)
	local padre = self.__padre
	if not padre then
		return Vector2.zero
	end
	if self.__c.nombre == "UIListLayout" then
		repartirLista(padre, self, self.__m.versionUi)
	else
		repartirRejilla(padre, self, self.__m.versionUi)
	end
	return extra(self).contenido
end

--- Alto real del contenido de una lista con desplazamiento.
function Interfaz.contenido(o: any): any
	local c = caja(o)
	local w, h = 0, 0
	local p = o.CanvasPosition
	for _, x in o.__h do
		if esUn(x, "GuiObject") and esVisible(x) then
			local r = caja(x)
			w = math.max(w, r.x + r.w - c.x + p.X)
			h = math.max(h, r.y + r.h - c.y + p.Y)
		end
	end
	local t = o.CanvasSize
	return Vector2.new(math.max(t.X.Scale * c.w + t.X.Offset, w), math.max(t.Y.Scale * c.h + t.Y.Offset, h))
end
L.ScrollingFrame.AbsoluteCanvasSize = Interfaz.contenido
L.ScrollingFrame.AbsoluteWindowSize = L.GuiBase2d.AbsoluteSize

--- AbsoluteSize se avisa sólo a quien lo escucha (una vuelta por fotograma).
local function vigilar(clave: string)
	(Instancia.alConectar :: any)["@" .. clave] = function(self: any)
		local vigilados = self.__m.vigilados
		if vigilados and not table.find(vigilados, self) then
			table.insert(vigilados, self)
			extra(self).antes = L.GuiBase2d.AbsoluteSize(self)
			extra(self).antesP = L.GuiBase2d.AbsolutePosition(self)
		end
	end
end
rawset(Instancia.alConectar :: any, "@AbsoluteSize", nil)
vigilar("AbsoluteSize")
vigilar("AbsolutePosition")

function Interfaz.repasar(mundo: any)
	local vigilados = mundo.vigilados
	if mundo.versionVista == mundo.versionUi then
		return
	end
	mundo.versionVista = mundo.versionUi
	for i = #vigilados, 1, -1 do
		local o = vigilados[i]
		if o.__muerta then
			table.remove(vigilados, i)
		else
			local e = extra(o)
			local t, p = L.GuiBase2d.AbsoluteSize(o), L.GuiBase2d.AbsolutePosition(o)
			if t ~= e.antes then
				e.antes = t
				Instancia.avisarCambio(o, "AbsoluteSize")
			end
			if p ~= e.antesP then
				e.antesP = p
				Instancia.avisarCambio(o, "AbsolutePosition")
			end
		end
	end
end

-- ---------------------------------------------------------------- toques
--- Objetos bajo un punto (coordenadas de interfaz), del de más arriba al de más abajo.
function Interfaz.bajo(mundo: any, x: number, y: number): { any }
	local pantallas: { any } = {}
	for i, g in mundo.guiJugador.__h do
		if g.__c.nombre == "ScreenGui" and g.Enabled then
			table.insert(pantallas, { g = g, i = i })
		end
	end
	table.sort(pantallas, function(a, b)
		if a.g.DisplayOrder ~= b.g.DisplayOrder then
			return a.g.DisplayOrder < b.g.DisplayOrder
		end
		return a.i < b.i
	end)
	local salida: { any } = {}
	local function recorrer(o: any)
		local hijos: { any } = {}
		for i, h in o.__h do
			if esUn(h, "GuiObject") and esVisible(h) then
				table.insert(hijos, { h = h, i = i, z = h.ZIndex })
			end
		end
		table.sort(hijos, function(a, b)
			if a.z ~= b.z then
				return a.z < b.z
			end
			return a.i < b.i
		end)
		for _, item in hijos do
			local h = item.h
			local c = caja(h)
			local dentro = x >= c.x and x <= c.x + c.w and y >= c.y and y <= c.y + c.h
			if dentro then
				table.insert(salida, 1, h)
			end
			if dentro or not (h.ClipsDescendants or esUn(h, "ScrollingFrame")) then
				recorrer(h)
			end
		end
	end
	for _, item in pantallas do
		assert(item.g.ZIndexBehavior.Name == "Sibling", `{item.g.Name}: usa ZIndexBehavior.Sibling`)
		recorrer(item.g)
	end
	return salida
end

local function detiene(o: any): boolean
	return esUn(o, "GuiButton") and o.Active or o.Active == true
end

--- Quién se lleva el toque: el primer objeto activo bajo el dedo.
function Interfaz.objetivo(mundo: any, x: number, y: number): any
	for _, o in Interfaz.bajo(mundo, x, y) do
		if detiene(o) then
			return o
		end
	end
	return nil
end

--- ¿Se ve de verdad? (toda la cadena visible y dentro de la pantalla)
function Interfaz.seVe(o: any): boolean
	local c = caja(o)
	if c.w < 2 or c.h < 2 then
		return false
	end
	local actual = o
	while actual do
		if esUn(actual, "GuiObject") then
			if not esVisible(actual) then
				return false
			end
			if actual ~= o and (actual.ClipsDescendants or esUn(actual, "ScrollingFrame")) then
				local p = caja(actual)
				local cx, cy = c.x + c.w / 2, c.y + c.h / 2
				if cx < p.x or cx > p.x + p.w or cy < p.y or cy > p.y + p.h then
					return false
				end
			end
		elseif actual.__c.nombre == "ScreenGui" then
			return actual.Enabled and actual.__padre ~= false
		end
		actual = actual.__padre
	end
	return false
end

function M.GuiObject.TweenPosition()
	error("usa TweenService", 0)
end

Interfaz.reloj = Reloj
return Interfaz
