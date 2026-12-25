--!strict
--[[
	Vuelca lo que ve un cliente (piezas, luces, carteles e interfaz ya maquetada) a un
	JSON que `foto.js` convierte en una imagen con three.js.
]]

local serde = require("@lune/serde")

local Espacio = require("./espacio")
local Instancia = require("./instancia")
local Interfaz = require("./interfaz")
local Reloj = require("./reloj")

local esUn, extra = Instancia.esUn, Instancia.extra

local Volcado = {}

local function hex(c: any): string
	return "#" .. string.format("%02x%02x%02x", math.round(math.clamp(c.R, 0, 1) * 255), math.round(math.clamp(c.G, 0, 1) * 255), math.round(math.clamp(c.B, 0, 1) * 255))
end

local function r(x: number): number
	return math.round(x * 1000) / 1000
end

local function marco(cf: any): { number }
	local lista = { cf:GetComponents() }
	for i, x in lista do
		lista[i] = r(x)
	end
	return lista
end

local FORMAS: { [string]: string } = {
	Block = "b",
	Ball = "o",
	Cylinder = "c",
	Wedge = "w",
	CornerWedge = "k",
}

local function ovalo(p: any): boolean
	local malla = Interfaz.hijo(p, "SpecialMesh")
	return malla ~= nil and malla.MeshType.Name == "Sphere"
end

local function pieza(p: any): any
	local t = p.Transparency
	local m = p.Material.Name
	return {
		f = if p.__c.nombre == "WedgePart" then "w" elseif ovalo(p) then "e" else FORMAS[p.Shape.Name],
		z = { r(p.Size.X), r(p.Size.Y), r(p.Size.Z) },
		m = marco(Espacio.marco(p)),
		c = hex(p.Color),
		t = if t > 0 then r(t) else nil,
		mat = if m ~= "SmoothPlastic" and m ~= "Plastic" then m else nil,
		s = if p.CastShadow == false then 0 else nil,
	}
end

local function secuencia(seq: any): any
	local lista = {}
	for _, k in seq.Keypoints do
		table.insert(lista, { r(k.Time), if typeof(k.Value) == "number" then r(k.Value) else hex(k.Value) })
	end
	return lista
end

local function particula(p: any): any
	local padre = p.__padre
	local en = if esUn(padre, "Attachment") then Espacio.marcoPunto(padre) else Espacio.marco(padre)
	local x = extra(p).ultima
	return {
		en = { r(en.X), r(en.Y), r(en.Z) },
		caja = if esUn(padre, "BasePart") then { r(padre.Size.X), r(padre.Size.Y), r(padre.Size.Z) } else nil,
		color = secuencia(p.Color),
		talla = secuencia(p.Size),
		trans = secuencia(p.Transparency),
		vida = { p.Lifetime.Min, p.Lifetime.Max },
		vel = { p.Speed.Min, p.Speed.Max },
		abre = { p.SpreadAngle.X, p.SpreadAngle.Y },
		acel = { p.Acceleration.X, p.Acceleration.Y, p.Acceleration.Z },
		ritmo = if p.Enabled then p.Rate else 0,
		rafaga = if x and Reloj.ahora - x.at < p.Lifetime.Max then { hace = r(Reloj.ahora - x.at), n = x.n } else nil,
		tex = p.Texture,
		luz = p.LightEmission,
	}
end

-- ---------------------------------------------------------------- interfaz
local nodo: (any) -> any

local function hijosDe(o: any): any
	local lista: { any } = {}
	for i, h in o.__h do
		if esUn(h, "GuiObject") and h.Visible then
			table.insert(lista, { h = h, i = i, z = h.ZIndex })
		end
	end
	table.sort(lista, function(a, b)
		if a.z ~= b.z then
			return a.z < b.z
		end
		return a.i < b.i
	end)
	local salida = {}
	for i, item in lista do
		salida[i] = nodo(item.h)
	end
	return if #salida > 0 then salida else nil
end

local function trazo(o: any, texto: boolean): any
	for _, h in o.__h do
		if h.__c.nombre == "UIStroke" and h.Enabled then
			local borde = h.ApplyStrokeMode.Name == "Border"
			if borde ~= texto then
				return { g = h.Thickness, c = hex(h.Color), t = h.Transparency }
			end
		end
	end
	return nil
end

nodo = function(o: any): any
	local c = Interfaz.caja(o)
	local n: { [string]: any } = {
		x = r(c.x),
		y = r(c.y),
		w = r(c.w),
		h = r(c.h),
		e = r(c.escala),
		n = o.Name,
	}
	if o.BackgroundTransparency < 1 then
		n.fondo = hex(o.BackgroundColor3)
		n.ft = o.BackgroundTransparency
	end
	if o.Rotation ~= 0 then
		n.giro = o.Rotation
	end
	if o.ClipsDescendants then
		n.corta = true
	end
	local esquina = Interfaz.hijo(o, "UICorner")
	if esquina then
		n.radio = math.min(c.w, c.h) * esquina.CornerRadius.Scale + esquina.CornerRadius.Offset
	end
	local degradado = Interfaz.hijo(o, "UIGradient")
	if degradado and degradado.Enabled then
		n.grad = {
			color = secuencia(degradado.Color),
			trans = secuencia(degradado.Transparency),
			giro = degradado.Rotation,
			dx = degradado.Offset.X,
			dy = degradado.Offset.Y,
		}
	end
	n.borde = trazo(o, false)
	if o.__c.nombre == "CanvasGroup" then
		n.grupo = o.GroupTransparency
		n.tinte = hex(o.GroupColor3)
	end
	if o.__c.busca.TextScaled then
		local texto = o.Text
		if texto == "" and o.__c.nombre == "TextBox" then
			texto = o.PlaceholderText
		end
		-- como en el motor, el contorno tiene SU transparencia: un texto invisible con el
		-- borde a la vista sigue saliendo en la foto (fantasma)
		local borde = trazo(o, true)
		if not borde and o.TextStrokeTransparency < 1 then
			borde = { g = 1, c = hex(o.TextStrokeColor3), t = o.TextStrokeTransparency }
		end
		if texto ~= "" and (o.TextTransparency < 1 or (borde ~= nil and borde.t < 1)) then
			local tope = Interfaz.hijo(o, "UITextSizeConstraint")
			n.texto = texto
			n.rico = o.RichText or nil
			n.tc = hex(o.TextColor3)
			n.tt = o.TextTransparency
			n.max = if o.TextScaled then (if tope then tope.MaxTextSize else 100) else o.TextSize
			n.min = if tope then tope.MinTextSize else 1
			n.fijo = not o.TextScaled or nil
			n.ajusta = o.TextWrapped or o.TextScaled
			n.fuente = string.match(o.FontFace.Family, "([^/]+)%.json$") or "FredokaOne"
			n.ax = o.TextXAlignment.Name
			n.ay = o.TextYAlignment.Name
			n.tz = borde
		end
	elseif o.__c.nombre == "ViewportFrame" then
		local camara = o.CurrentCamera
		if camara then
			local piezas = {}
			for _, p in Espacio.piezasDe(o) do
				if p.Transparency < 1 then
					table.insert(piezas, pieza(p))
				end
			end
			n.vista = {
				piezas = piezas,
				cam = marco(camara.CFrame),
				fov = camara.FieldOfView,
				amb = hex(o.Ambient),
				luz = hex(o.LightColor),
				dir = { o.LightDirection.X, o.LightDirection.Y, o.LightDirection.Z },
				tinte = hex(o.ImageColor3),
				t = o.ImageTransparency,
			}
		end
	elseif o.__c.nombre == "ScrollingFrame" and o.ScrollBarThickness > 0 then
		local contenido = Interfaz.contenido(o)
		if contenido.Y > c.h + 1 then
			n.barra = {
				g = o.ScrollBarThickness,
				c = hex(o.ScrollBarImageColor3),
				desde = o.CanvasPosition.Y / contenido.Y,
				alto = c.h / contenido.Y,
			}
		end
	end
	n.hijos = hijosDe(o)
	return n
end

local function pantallas(cliente: any): any
	local lista: { any } = {}
	for i, g in cliente.guiJugador.__h do
		if g.__c.nombre == "ScreenGui" and g.Enabled then
			table.insert(lista, { g = g, i = i })
		end
	end
	table.sort(lista, function(a, b)
		if a.g.DisplayOrder ~= b.g.DisplayOrder then
			return a.g.DisplayOrder < b.g.DisplayOrder
		end
		return a.i < b.i
	end)
	local salida = {}
	for i, item in lista do
		salida[i] = { n = item.g.Name, hijos = hijosDe(item.g) }
	end
	return salida
end

--- Fotografía completa de lo que ve un cliente. `sinInterfaz` = sólo el mundo.
function Volcado.foto(cliente: any, opciones: any?): string
	local o = opciones or {}
	local espacio = cliente.servicios.Workspace
	local camara = espacio.CurrentCamera
	local luz = cliente.servicios.Lighting
	local salida: { [string]: any } = {
		vista = { cliente.dispositivo.vista.X, cliente.dispositivo.vista.Y },
		margen = cliente.dispositivo.margen,
		cam = marco(o.camara or camara.CFrame),
		fov = o.fov or camara.FieldOfView,
		hora = luz.ClockTime,
		latitud = luz.GeographicLatitude,
		amb = hex(luz.Ambient),
		fuera = hex(luz.OutdoorAmbient),
		brillo = luz.Brightness,
		tiempo = r(Reloj.ahora),
		piezas = {},
		carteles = {},
		laminas = {},
		particulas = {},
	}
	for _, h in luz.__h do
		if h.__c.nombre == "Atmosphere" then
			salida.aire = {
				densidad = h.Density,
				color = hex(h.Color),
				decae = hex(h.Decay),
				bruma = h.Haze,
			}
		elseif h.__c.nombre == "ColorCorrectionEffect" and h.Enabled then
			salida.correccion = {
				brillo = h.Brightness,
				contraste = h.Contrast,
				saturacion = h.Saturation,
				tinte = hex(h.TintColor),
			}
		elseif h.__c.nombre == "BloomEffect" and h.Enabled then
			salida.resplandor = { h.Intensity, h.Size, h.Threshold }
		end
	end
	local function lamina(g: any)
		local p = g.Adornee or g.__padre
		if g.Enabled and p and esUn(p, "BasePart") then
			table.insert(salida.laminas, {
				m = marco(Espacio.marco(p)),
				z = { r(p.Size.X), r(p.Size.Y), r(p.Size.Z) },
				cara = g.Face.Name,
				lienzo = Interfaz.lienzo(g),
				hijos = hijosDe(g),
			})
		end
	end
	local function cartel(g: any)
		if not g.Enabled then
			return
		end
		local ancla = g.Adornee or g.__padre
		if not ancla or g.__c.nombre ~= "BillboardGui" then
			return
		end
		local en = if esUn(ancla, "Attachment")
			then Espacio.marcoPunto(ancla)
			elseif esUn(ancla, "Model") then Espacio.marco(ancla.PrimaryPart or Espacio.piezasDe(ancla)[1])
			elseif esUn(ancla, "BasePart") then Espacio.marco(ancla)
			else nil
		if not en then
			return
		end
		local t = g.Size
		table.insert(salida.carteles, {
			en = { r(en.X), r(en.Y), r(en.Z) },
			desvio = { g.StudsOffset.X, g.StudsOffset.Y, g.StudsOffset.Z },
			mundo = { g.StudsOffsetWorldSpace.X, g.StudsOffsetWorldSpace.Y, g.StudsOffsetWorldSpace.Z },
			talla = { t.X.Scale, t.X.Offset, t.Y.Scale, t.Y.Offset },
			lejos = g.MaxDistance,
			encima = g.AlwaysOnTop,
			lienzo = Interfaz.lienzo(g),
			hijos = hijosDe(g),
		})
	end
	for _, d in Instancia.descendientes(espacio, {}) do
		if esUn(d, "BasePart") then
			if d.Transparency < 1 and d.__c.nombre ~= "Terrain" then
				table.insert(salida.piezas, pieza(d))
			end
		elseif d.__c.nombre == "BillboardGui" then
			cartel(d)
		elseif d.__c.nombre == "SurfaceGui" then
			lamina(d)
		elseif d.__c.nombre == "ParticleEmitter" then
			local x = extra(d).ultima
			if d.Enabled or (x and Reloj.ahora - x.at < d.Lifetime.Max) then
				table.insert(salida.particulas, particula(d))
			end
		end
	end
	for _, d in Instancia.descendientes(cliente.guiJugador, {}) do
		if d.__c.nombre == "BillboardGui" then
			cartel(d)
		-- las pulsables cuelgan de PlayerGui con Adornee; sin él no están en el mundo
		elseif d.__c.nombre == "SurfaceGui" and d.Adornee then
			lamina(d)
		end
	end
	if not o.sinInterfaz then
		salida.pantallas = pantallas(cliente)
	end
	-- una tabla vacía de Luau se escribe como {}: quien lee el volcado espera una lista
	local json = serde.encode("json", salida)
	for _, lista in { "piezas", "carteles", "laminas", "particulas", "pantallas" } do
		json = string.gsub(json, `"{lista}":\{%}`, `"{lista}":[]`)
	end
	return json
end

return Volcado
