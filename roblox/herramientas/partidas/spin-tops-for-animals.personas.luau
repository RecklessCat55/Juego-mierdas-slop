--!nocheck
--[[ Las personas de la prueba de diversión (docs/PRUEBA.md) para Spin Tops For Animals: cómo
juegan y qué se mide. El motor es herramientas/partida.luau; otro juego = otro fichero así. ]]
local Instancia = require("../mundo/instancia")
local Interfaz = require("../mundo/interfaz")
local Espacio = require("../mundo/espacio")
local Reloj = require("../mundo/reloj")
local roblox = require("@lune/roblox")
local Enum, Vector3 = roblox.Enum, roblox.Vector3

local UP = { "power", "spin", "magnet", "pen" }
local RAROS = { rare = true, record = true, new = true, letter = true, wall = true }
local NOMBRE = {
	knock = "primer golpe", new = "animal nuevo", rare = "bicho raro", wall = "muro roto",
	tally = "recuento de tirada", record = "récord", letter = "cambio de letra del dinero",
}

local J = {}

local function L(P, clave)
	return P.modulo("Shared.Kit.Loc").t(clave)
end
local function boton(P, clave)
	return P.c:botones(L(P, clave))[1]
end
local function jugando(P)
	return P.modulo("Controllers.RunView").isPlaying()
end
local function ventana(P)
	return P.modulo("Kit.Panels").current()
end
local function suma(up)
	local n = 0
	for _, id in UP do
		n += up and up[id] or 0
	end
	return n
end
local function cuenta(t)
	local n = 0
	for _ in t or {} do
		n += 1
	end
	return n
end
local function ganado(P)
	local d = P.datos()
	return d and d.stats.earned or 0
end
local function corto(P, n)
	return P.modulo("Shared.Kit.Fmt").cash(math.floor(n))
end

--- Lo que de verdad cambia la partida (abrir y cerrar ventanas no).
function J.resultado(P)
	local d = P.datos()
	return `{suma(P.publico("up"))}|{P.publico("top")}|{cuenta(P.publico("tops"))}|{P.publico("auto")}|{P.publico("gems")}|{d.rebirths}|{P.modulo("Controllers.Field").focus}`
end

function J.firma(P)
	local up = P.publico("up")
	return table.concat({
		suma(up), tostring(P.publico("top")), cuenta(P.publico("tops")), tostring(P.publico("auto")),
		tostring(ventana(P)), tostring(jugando(P)), tostring(P.publico("gems")),
		tostring(P.datos().rebirths), tostring(P.modulo("Controllers.Launcher").isCharging()),
		tostring(P.modulo("Controllers.Field").focus),
	}, "|")
end

function J.linea(P)
	local que = if jugando(P) then "tirada en marcha" elseif ventana(P) then "ventana " .. ventana(P) else "entre tiradas"
	return `zona {P.publico("zone") or 1} · {corto(P, P.publico("cash") or 0)} · {que}`
end

function J.engancha(P)
	P.juego = { tirada = nil, carteles = {}, fiebre = 0, parado = 0, especies = {}, previo = {} }
	local e = P.juego
	P.modulo("Kit.Show").probe = function(tam, que)
		P.evento(que, tam)
		if e.tirada and RAROS[que] then
			e.tirada.raros += 1
		end
	end
	local Guide = P.modulo("Kit.Guide")
	local point, clear = Guide.point, Guide.clear
	Guide.point = function(objetivo, ...)
		P.mano = objetivo
		return point(objetivo, ...)
	end
	Guide.clear = function(...)
		P.mano = nil
		return clear(...)
	end
	P.como(function()
		P.modulo("Controllers.RunView").Combo:Connect(function(n)
			if e.tirada then
				e.tirada.combo = math.max(e.tirada.combo, n)
			end
		end)
	end)
end

local function cierraTirada(P)
	local e = P.juego
	local r = e.porCerrar
	if not r then
		return
	end
	e.porCerrar = nil
	local s = P.datos().stats
	r.bichos = (s.knocks or 0) - r.k0
	r.muros = (s.walls or 0) - r.m0
	r.dinero = ganado(P) - r.g0
	r.k0, r.m0, r.g0 = nil, nil, nil
	table.insert(P.tiradas, r)
end

--- Cada fotograma: tiradas, Fiebre y tiempo esperando.
function J.paso(P, dt)
	local e = P.juego
	local RunView = P.modulo("Controllers.RunView")
	local en = RunView.isPlaying()
	local fiebre = P.modulo("Controllers.FeverView").isFever()
	if en and not e.tirada then
		cierraTirada(P)
		local s = P.datos().stats
		e.tirada = {
			t = P.t(), combo = 0, embestidas = 0, raros = 0, fiebre = 0, zona = P.publico("zone") or 1,
			k0 = s.knocks or 0, m0 = s.walls or 0, g0 = ganado(P), cargas = RunView.charges(),
		}
	end
	local r = e.tirada
	if en then
		local c = RunView.charges()
		if c < r.cargas then
			r.embestidas += r.cargas - c
		end
		r.cargas = c
		if fiebre then
			r.fiebre = 1
		end
	elseif r then
		r.cargas = nil
		r.fin = P.t()
		e.tirada, e.porCerrar = nil, r
	end
	if e.porCerrar and P.t() - e.porCerrar.fin > 1 then
		cierraTirada(P)
	end
	local v = P.enVentana(P.t())
	if v then
		e.medido = e.medido or {}
		local m = e.medido[v] or { fiebre = 0, parado = 0 }
		e.medido[v] = m
		if fiebre then
			m.fiebre += dt
		end
		local Launcher = P.modulo("Controllers.Launcher")
		if not en and not ventana(P) and not Launcher.isCharging() then
			local b = Launcher.button()
			if not (Interfaz.seVe(b) and Launcher.isIdle()) then
				m.parado += dt
			end
		end
	end
end

--- ¿Hay alguna compra a la vista que se alcance en 3 minutos al ritmo del último minuto?
local function hayMeta(P, ritmo)
	local Economy = P.modulo("Shared.Util.Economy")
	local Hud = P.modulo("Controllers.Hud")
	local cash, zona = P.publico("cash") or 0, P.publico("zone") or 1
	local alcance = cash + ritmo * 180
	local up = P.publico("up")
	for _, id in UP do
		if up and Hud.upgradeButton(id).Visible and up[id] < Economy.upgradeMax(id) then
			if Economy.upgradeCost(id, up[id]) <= alcance then
				return true
			end
		end
	end
	local mias = P.publico("tops") or {}
	for _, top in P.modulo("Shared.Tops").list do
		if not top.how and not mias[top.id] and top.zone <= zona and top.price <= alcance then
			return Hud.menuButton("tops").Visible
		end
	end
	return Hud.menuButton("rebirth").Visible and Economy.rebirthCost(P.datos().rebirths) <= alcance
end

function J.muestra(P)
	local e, t = P.juego, P.t()
	local total = ganado(P)
	local antes = P.segundos[math.max(1, #P.segundos - 59)]
	local ritmo = if antes then (total - antes.ganado) / math.max(1, t - antes.t) else total / math.max(1, t)
	local zona, up, mias = P.publico("zone") or 1, P.publico("up"), cuenta(P.publico("tops"))
	local p = e.previo
	if p.zona and zona > p.zona then
		P.evento("zona " .. zona)
	end
	if p.up and suma(up) > p.up then
		P.evento("primera compra")
	end
	if p.mias and mias > p.mias then
		P.evento("peonza nueva")
	end
	if p.renace and P.datos().rebirths > p.renace then
		P.evento("renace")
	end
	if P.publico("auto") and not p.auto then
		P.evento("automático")
	end
	if P.modulo("Controllers.FeverView").isFever() then
		P.evento("Fiebre", 4)
		table.remove(P.eventos)
	end
	e.previo = { zona = zona, up = suma(up), mias = mias, renace = P.datos().rebirths, auto = P.publico("auto") }
	-- «algo nuevo»: bicho, mutación, sitio, peonza, botón, ventana o regla vistos por primera vez
	local Field = P.modulo("Controllers.Field")
	local Species = P.modulo("Shared.Species")
	for _, a in Field.animals do
		local sp = Species.list[a.species]
		P.nuevo("bicho " .. sp.id)
		if a.mutation > 1 then
			P.nuevo("mutación " .. a.mutation)
		end
	end
	P.nuevo("zona " .. zona)
	P.nuevo("peonza " .. tostring(P.publico("top")))
	local Hud = P.modulo("Controllers.Hud")
	for _, id in { "shop", "tops", "quests", "gifts", "index", "rebirth", "perks", "daily" } do
		if Interfaz.seVe(Hud.menuButton(id)) then
			P.nuevo("botón " .. id)
		end
	end
	for _, id in UP do
		if Hud.upgradeButton(id).Visible then
			P.nuevo("mejora " .. id)
		end
	end
	if ventana(P) then
		P.nuevo("ventana " .. ventana(P))
	end
	for _, ev in P.eventos do
		P.nuevo("suceso " .. ev.que)
	end
	return {
		cash = math.floor(P.publico("cash") or 0), ganado = math.floor(total), zona = zona,
		jugando = jugando(P), fiebre = P.modulo("Controllers.FeverView").isFever(),
		ventana = ventana(P), mejoras = suma(up), meta = hayMeta(P, ritmo),
	}
end

local CON_TEXTO = { TextLabel = true, TextButton = true }
local function seLee(o)
	for _, d in Instancia.descendientes(o, { o }) do
		if CON_TEXTO[d.ClassName] and d.Visible and d.Text ~= "" and d.TextTransparency < 0.9 then
			return true
		end
	end
	return false
end

--- Letreros en pantalla (carteles del mundo, palabras, avisos, recuento, tarjeta) y centro tapado.
function J.carteles(P)
	local c = P.c
	local cam = c.camara
	local vista = c.dispositivo.vista
	local margen = c.dispositivo.margen
	local cajas, n = {}, 0
	local ppx = vista.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2))
	local function mete(x, y, w, h)
		if x + w / 2 > 0 and x - w / 2 < vista.X and y + h / 2 > 0 and y - h / 2 < vista.Y then
			n += 1
			table.insert(cajas, { x - w / 2, y - h / 2, x + w / 2, y + h / 2 })
		end
	end
	local lista = Instancia.descendientes(c.servicios.Workspace, {})
	Instancia.descendientes(c.guiJugador, lista)
	for _, g in lista do
		if g.ClassName == "BillboardGui" and g.Enabled then
			local ancla = g.Adornee or g.Parent
			if ancla and (ancla:IsA("BasePart") or ancla:IsA("Attachment")) and seLee(g) then
				local en = if ancla:IsA("Attachment") then ancla.WorldPosition else ancla.Position
				en += g.StudsOffsetWorldSpace
				local d = (en - cam.CFrame.Position).Magnitude
				if g.MaxDistance <= 0 or d <= g.MaxDistance then
					local p, visible = Espacio.proyectar(cam, en)
					if visible then
						local s, k = g.Size, ppx / math.max(1, d)
						mete(p.X, p.Y, s.X.Scale * k + s.X.Offset, s.Y.Scale * k + s.Y.Offset)
					end
				end
			end
		end
	end
	P.como(function()
		for _, caja in P.modulo("Kit.Pop").boxes() do
			mete(caja.x, caja.y, caja.hw * 2, caja.hh * 2)
		end
	end)
	for _, nombre in { "Toast", "Tally", "Feed", "Drive" } do
		local gui = c.guiJugador:FindFirstChild(nombre)
		if gui then
			for _, o in gui:GetDescendants() do
				local bloque = (nombre == "Tally" and o.Parent == gui)
					or (nombre == "Feed" and o.ClassName == "CanvasGroup")
					or (nombre ~= "Tally" and CON_TEXTO[o.ClassName] and o.TextTransparency < 0.9 and o.Text ~= ""
						and not o:FindFirstAncestorOfClass("CanvasGroup"))
				if bloque and Interfaz.seVe(o) then
					local k = Interfaz.caja(o)
					mete(k.x + margen.izquierda + k.w / 2, k.y + margen.arriba + k.h / 2, k.w, k.h)
				end
			end
		end
	end
	local dentro = 0
	for i = 0, 19 do
		for j = 0, 19 do
			local x, y = vista.X * (0.3 + 0.4 * (i + 0.5) / 20), vista.Y * (0.3 + 0.4 * (j + 0.5) / 20)
			for _, k in cajas do
				if x >= k[1] and x <= k[3] and y >= k[2] and y <= k[4] then
					dentro += 1
					break
				end
			end
		end
	end
	table.insert(P.juego.carteles, { t = P.t(), n = n, centro = dentro / 4 })
end

-- ---------------------------------------------------------------- cómo juegan
local function cerrarVentana(P)
	-- como una persona: si falla el toque a la equis, insiste
	for _ = 1, 3 do
		if not ventana(P) then
			return true
		end
		for _, b in P.c:botones("X") do
			if P.c:texto(b) == "X" then
				P.toca(b)
				break
			end
		end
	end
	if ventana(P) then
		P.como(P.modulo("Kit.Panels").close)
	end
	return false
end
local function aguja(c)
	for _, hijo in c.guiJugador.Aim.Meter:GetChildren() do
		if hijo.Name == "Frame" and hijo.ZIndex == 4 then
			return hijo.Position.X.Scale
		end
	end
	return 0
end
local function gauss(P, sigma)
	return sigma * math.sqrt(-2 * math.log(math.max(1e-9, P.rng:NextNumber()))) * math.cos(6.283 * P.rng:NextNumber())
end
--- Lanza. Con `objetivo` intenta parar la aguja ahí; sin él, da al botón cuando le parece.
local function lanza(P, objetivo, ruido)
	-- si una ventana dejó la aguja a medias, el botón sigue en «¡YA!»
	if not boton(P, "stop") then
		local grande = boton(P, "launch")
		if not grande or not P.toca(grande) then
			return false
		end
	end
	if objetivo then
		local v = math.clamp(objetivo + gauss(P, ruido), 0, 1)
		P.hasta(3, function()
			return math.abs(aguja(P.c) - v) < 0.05
		end)
	else
		P.corre(P.azar(0.2, 1.8))
	end
	local para = boton(P, "stop")
	if para and P.c:pulsa(para) then
		P.decide("lanzamiento")
		return true
	end
	return false
end

local function mueve(P, x, y)
	local c = P.c
	if not c.dedo then
		return
	end
	c.dedo.x, c.dedo.y = x, y
	c.dedo.objeto.__p.Position = Vector3.new(x, y, 0)
	Instancia.emitir(c.servicios.UserInputService, "InputChanged", c.dedo.objeto, false)
	Reloj.vaciar()
end
local function apoya(P)
	local vista = P.c.dispositivo.vista
	for _, f in { { 0.5, 0.6 }, { 0.42, 0.5 }, { 0.6, 0.45 }, { 0.5, 0.35 } } do
		local x, y = vista.X * f[1], vista.Y * f[2]
		if not Interfaz.objetivo(P.c, x, y) then
			P.c:baja(x, y)
			return { x = x, y = y }
		end
	end
	return nil
end

--- El animal o muro al que iría alguien que piensa: el grupo más jugoso que tiene delante.
local function grupo(P, en)
	local Config = P.modulo("Shared.Config")
	local Field = P.modulo("Controllers.Field")
	local Species = P.modulo("Shared.Species")
	local cono = math.rad(Config.Run.cone)
	local vivos = {}
	for id in Field.animals do
		local p = Field.positionOf(id)
		if p and p.Z > en.Z + 4 and p.Z < en.Z + 90 and math.abs(math.atan2(p.X - en.X, p.Z - en.Z)) < cono then
			local r = Species.list[Field.animals[id].species].rarity
			table.insert(vivos, { id = id, p = p, v = if r == "Common" then 1 else 3 })
		end
	end
	local mejor, puntos, juntos = nil, 0, 0
	for _, a in vivos do
		local s, n = 0, 0
		for _, b in vivos do
			if (a.p - b.p).Magnitude < 10 then
				s += b.v
				n += 1
			end
		end
		s /= 1 + (a.p - en).Magnitude / 60
		if s > puntos then
			mejor, puntos, juntos = a, s, n
		end
	end
	if mejor then
		return mejor.id, mejor.p, juntos >= 2 or mejor.v > 1
	end
	return -1, Vector3.new(0, en.Y, en.Z + 40), true
end

--- Metida: conduce con ratón hacia grupos y muros y embiste cuando merece la pena.
local function conduce(P)
	local RunView = P.modulo("Controllers.RunView")
	local cam = P.c.camara
	local w = P.c.dispositivo.vista.X
	local quien, donde, vale, pensar, angulo, ultimaCarga = nil, nil, false, 0, 0, -9
	while jugando(P) do
		if ventana(P) then
			P.c:sube()
			cerrarVentana(P)
		end
		local en = RunView.pose()
		-- el aro del último tirón: lo pulsa en cuanto lo ve, unas veces tarde
		if RunView.pulling() then
			P.corre(P.azar(0.25, 0.8))
			local tiron = boton(P, "pull")
			if tiron and P.c:pulsa(tiron, 0.05) then
				P.decide("tiron")
			end
		end
		if en and P.t() >= pensar then
			pensar = P.t() + P.azar(0.25, 0.6)
			local id, p, merece = grupo(P, en)
			local a = math.atan2(p.X - en.X, math.max(1, p.Z - en.Z))
			-- especial cargado y algo a lo que darle
			local especial = P.modulo("Controllers.Launcher").specialButton()
			if merece and (RunView.power() or 0) >= P.modulo("Shared.Config").Special.combo then
				P.c:sube()
				if P.c:pulsa(especial, 0.05) then
					P.decide("especial")
				end
			end
			if id ~= quien and math.abs(a - angulo) > math.rad(15) then
				P.decide("rumbo")
			end
			quien, donde, vale, angulo = id, p, merece, a
			if vale and RunView.charges() > 0 and P.t() - ultimaCarga > 1.2 and (p - en).Magnitude < 45 then
				P.c:sube()
				if P.c:tocaMundo(donde + Vector3.new(0, 1.5, 0)) then
					ultimaCarga = P.t()
					P.decide("embestida")
				end
			end
		end
		if en and donde then
			if not P.c.dedo then
				apoya(P)
			end
			local v = math.clamp(angulo / math.rad(P.modulo("Shared.Config").Run.cone) + gauss(P, 0.05), -1, 1)
			local p = cam:WorldToScreenPoint(en)
			if P.c.dedo then
				mueve(P, p.X - v * w * 0.14, P.c.dedo.y)
			end
		end
		P.corre(0.1)
	end
	P.c:sube()
end

local function pulsaMejoras(P, soloUna)
	local hizo = false
	local todo = L(P, "all")
	for _, b in P.c:botones(todo) do
		-- sólo el botón TODO: la mejora de debajo también lo lleva en su texto
		if string.sub(P.c:texto(b), 1, #todo) == todo and P.toca(b, "compra") then
			hizo = true
			if soloUna then
				return true
			end
		end
	end
	local Economy = P.modulo("Shared.Util.Economy")
	for _, id in UP do
		local up = P.publico("up")
		local b = boton(P, "up_" .. id)
		if b and up[id] < Economy.upgradeMax(id) and Economy.upgradeCost(id, up[id]) <= P.publico("cash") then
			if P.toca(b, "compra") then
				hizo = true
				if soloUna then
					return true
				end
			end
		end
	end
	return hizo
end

local function menu(P, id)
	local m = P.modulo("Controllers.Hud").menuButton(id)
	if not m:IsA("GuiButton") then
		m = m:FindFirstChildWhichIsA("GuiButton", true)
	end
	return m and Interfaz.seVe(m) and P.toca(m) and m
end

local function cobra(P)
	for _ = 1, 4 do
		local b = boton(P, "claim")
		if not b or not P.toca(b, "cobro") then
			return
		end
	end
end

local function gasta(P, e)
	local Hud = P.modulo("Controllers.Hud")
	local Economy = P.modulo("Shared.Util.Economy")
	local mejor = Hud.affordableTop()
	if mejor and menu(P, "tops") then
		local top = P.modulo("Shared.Tops").byId[mejor]
		local b = P.c:botones(P.modulo("Shared.Kit.Fmt").cash(top.price))[1]
		if not (b and (P.toca(b, "compra") or P.toca(b, "compra"))) then
			P.evento("peonza que no se puede tocar en su ventana")
			P.como(function()
				P.modulo("Shared.Kit.Net").fire("BuyTop", mejor)
			end)
		end
		cerrarVentana(P)
	end
	-- ahorra para la peonza siguiente si ya tiene más de la mitad
	local cash, mias = P.publico("cash"), P.publico("tops") or {}
	local ahorra = false
	for _, top in P.modulo("Shared.Tops").list do
		if not top.how and not mias[top.id] and top.zone <= P.publico("zone") and Hud.menuButton("tops").Visible then
			ahorra = cash >= top.price * 0.6 and cash < top.price
			break
		end
	end
	if not ahorra then
		pulsaMejoras(P)
	end
	if P.publico("cash") >= Economy.rebirthCost(P.datos().rebirths) then
		local m = menu(P, "rebirth")
		if m then
			for _, b in P.c:botones(L(P, "rebirth")) do
				if b ~= m then
					P.toca(b, "renacer")
				end
			end
			if ventana(P) then
				cerrarVentana(P)
			end
		end
	end
	if P.t() > e.cobro then
		e.cobro = P.t() + 150
		for _, id in { "quests", "gifts" } do
			if menu(P, id) then
				cobra(P)
				cerrarVentana(P)
			end
		end
	end
end

local function metida(P, hasta)
	local e = { cobro = 100 }
	while P.t() < hasta do
		if ventana(P) then
			P.corre(P.azar(0.6, 2))
			cobra(P)
			cerrarVentana(P)
		elseif jugando(P) then
			conduce(P)
		else
			if P.rng:NextNumber() < 0.04 then
				P.corre(P.azar(3, 8))
			end
			gasta(P, e)
			if lanza(P, 0.87, 0.07) then
				P.hasta(3, function()
					return jugando(P)
				end)
			end
		end
		P.corre(0.1)
	end
end

--- Cuánto llama la atención un botón: tamaño por color vivo.
local function brillo(b)
	local vivo = 0.1
	for _, d in Instancia.descendientes(b, { b }) do
		if d:IsA("GuiObject") and d.Visible and d.BackgroundTransparency < 0.5 then
			local _, s, v = d.BackgroundColor3:ToHSV()
			vivo = math.max(vivo, s * v)
		end
	end
	local k = Interfaz.caja(b)
	return math.sqrt(k.w * k.h) * vivo * vivo
end

local function tocaLoQueBrilla(P)
	local lista, total = {}, 0
	for _, b in P.c:botones() do
		-- el botón verde grande de lanzar es lo que más llama
		local p = brillo(b) * (if P.c:texto(b) == L(P, "launch") then 4 else 1)
		total += p
		table.insert(lista, { b = b, p = p })
	end
	local r = P.rng:NextNumber() * total
	for _, x in lista do
		r -= x.p
		if r <= 0 then
			return P.toca(x.b, "toque")
		end
	end
end

local function nueva(P, hasta)
	local enVentana = 0
	while P.t() < hasta do
		if P.rng:NextNumber() < 0.04 then
			P.corre(P.azar(3, 8))
		end
		if jugando(P) then
			local modo = P.rng:NextNumber()
			local siguiente, v, x0 = 0, 0, nil
			while jugando(P) do
				if P.t() >= siguiente then
					siguiente = P.t() + P.azar(0.5, 1.8)
					if ventana(P) then
						P.c:sube()
						cerrarVentana(P)
					elseif modo < 0.45 then
						v = P.azar(-1, 1)
						if not P.c.dedo then
							x0 = apoya(P)
						end
						if x0 then
							mueve(P, x0.x - v * P.c.dispositivo.vista.X * 0.13, x0.y)
						end
					elseif modo < 0.75 then
						local vista = P.c.dispositivo.vista
						local x, y = vista.X * P.azar(0.25, 0.75), vista.Y * P.azar(0.3, 0.65)
						if not Interfaz.objetivo(P.c, x, y) then
							local antes = P.modulo("Controllers.RunView").charges()
							P.c:baja(x, y)
							P.c:sube()
							P.corre(0.1)
							if P.modulo("Controllers.RunView").charges() < antes then
								P.decide("embestida")
							end
						end
					end
				end
				P.corre(0.1)
			end
			P.c:sube()
		elseif ventana(P) then
			enVentana += 1
			P.corre(P.azar(0.5, 2))
			if enVentana > 2 or P.rng:NextNumber() < 0.4 then
				cerrarVentana(P)
				enVentana = 0
			else
				tocaLoQueBrilla(P)
			end
		elseif boton(P, "stop") then
			P.corre(P.azar(0.3, 2))
			local para = boton(P, "stop")
			if para and P.c:pulsa(para) then
				P.decide("lanzamiento")
			end
		elseif P.mano and Interfaz.seVe(P.mano) and P.rng:NextNumber() < 0.8 then
			local b = P.mano
			if not b:IsA("GuiButton") then
				b = b:FindFirstChildWhichIsA("GuiButton", true) or b
			end
			P.toca(b, "toque")
		else
			tocaLoQueBrilla(P)
		end
		P.corre(P.azar(0.1, 1.2))
	end
end

local function fondo(P, hasta)
	local mirar = 0
	while P.t() < hasta do
		if not P.publico("auto") then
			-- hasta que sale AUTO lanza a mano, sin prisa y sin conducir
			local auto = P.modulo("Controllers.Launcher").autoButton()
			if ventana(P) then
				cerrarVentana(P)
			elseif auto.Visible and Interfaz.seVe(auto) then
				P.toca(auto, "automático")
			elseif not jugando(P) then
				lanza(P, nil)
			end
			P.corre(P.azar(0.5, 3))
		else
			if P.t() >= mirar then
				mirar = P.t() + P.azar(60, 120)
				if ventana(P) then
					cerrarVentana(P)
				elseif not pulsaMejoras(P, true) then
					tocaLoQueBrilla(P)
					if ventana(P) then
						P.corre(P.azar(3, 6))
						cerrarVentana(P)
					end
				end
			end
			P.corre(1)
		end
	end
end

local function empieza(P, juega, hasta, opciones)
	P.entra(opciones or {})
	P.corre(2)
	juega(P, hasta)
end

J.personas = {
	nueva = {
		dispositivo = "movil", ventanas = { { 0, 8 } }, semilla = 11, fallo = 0.08,
		juega = function(P)
			empieza(P, nueva, P.final)
		end,
	},
	metida = {
		dispositivo = "escritorio", ventanas = { { 0, 10 }, { 25, 33 } }, semilla = 22, fallo = 0.03,
		juega = function(P)
			empieza(P, metida, P.final)
		end,
	},
	fondo = {
		dispositivo = "movil", ventanas = { { 0, 10 } }, total = 33, semilla = 33, fallo = 0.05,
		juega = function(P)
			empieza(P, fondo, P.final)
		end,
	},
	vuelve = {
		dispositivo = "escritorio", ventanas = { { 0, 2 } }, semilla = 22, fallo = 0.03,
		juega = function(P)
			-- primero la tarde de la metida, sin grabar; luego vuelve al día siguiente
			local propias, final = P.ventanas, P.final
			P.ventanas = {}
			empieza(P, metida, 33 * 60)
			local nube, epoca = P.p.nube, Reloj.epoca + Reloj.ahora
			P.p:sale(P.c)
			P.p:corre(20)
			P.p:cierra(P.p.servidores[1])
			P.ventanas = propias
			for _, t in { P.segundos, P.eventos, P.decisiones, P.tiradas, P.toques, P.porMinuto, P.marcos, P.novedades } do
				table.clear(t)
			end
			P.entra({ nube = nube, epoca = epoca + 86400 })
			P.corre(P.azar(2, 4))
			if ventana(P) then
				P.corre(P.azar(2, 4))
				cobra(P)
				if ventana(P) then
					cerrarVentana(P)
				end
			end
			metida(P, final)
		end,
	},
}

-- ---------------------------------------------------------------- medidas
local function peorRacha(lista, desde, hasta, mala)
	local peor, n = 0, 0
	for _, x in lista do
		if x.t >= desde and x.t < hasta then
			n = if mala(x) then n + 1 else 0
			peor = math.max(peor, n)
		end
	end
	return peor
end
local function percentil(t, q)
	table.sort(t)
	return t[math.clamp(math.ceil(#t * q), 1, math.max(1, #t))] or 0
end
local function huecoMax(tiempos, desde, hasta)
	table.sort(tiempos)
	local peor, antes = 0, desde
	for _, t in tiempos do
		if t >= desde and t < hasta then
			peor = math.max(peor, t - antes)
			antes = t
		end
	end
	return math.max(peor, hasta - antes), antes
end
local CAMPOS = { "bichos", "combo", "muros", "embestidas", "zona", "raros", "fiebre" }
local function parecido(tiradas)
	local total, n = 0, 0
	for i = 2, #tiradas do
		for j = math.max(1, i - 5), i - 1 do
			local d = 0
			for _, k in CAMPOS do
				local a, b = tiradas[i][k] or 0, tiradas[j][k] or 0
				d += math.abs(a - b) / math.max(1, math.abs(a), math.abs(b))
			end
			total += 1 - d / #CAMPOS
			n += 1
		end
	end
	return if n > 0 then `{math.floor(100 * total / n + 0.5)} % ({#tiradas} tiradas)` else "no medible (menos de 2 tiradas)"
end

function J.medidas(P)
	local lista = {}
	for v, tramo in P.ventanas do
		local de, a = tramo[1] * 60, math.min(tramo[2] * 60, P.t())
		local min = (a - de) / 60
		local function dentro(x)
			return x.t >= de and x.t < a
		end
		local tipos, nd = {}, 0
		for _, d in P.decisiones do
			-- «toque» es la nueva probando: sólo cuenta si hizo algo (ya filtrado)
			if dentro(d) then
				tipos[d.tipo] = (tipos[d.tipo] or 0) + 1
				nd += 1
			end
		end
		local desglose = {}
		for tipo, n in tipos do
			table.insert(desglose, `{tipo} {n}`)
		end
		table.sort(desglose)
		local porTam, huecos = {}, {}
		for tam = 1, 5 do
			local n, ts = 0, {}
			for _, ev in P.eventos do
				if ev.tam and dentro(ev) then
					n += if ev.tam == tam then 1 else 0
					if ev.tam >= tam then
						table.insert(ts, ev.t)
					end
				end
			end
			porTam[tam] = string.format("%.1f", n / min)
			huecos[tam] = string.format("%.0f", (huecoMax(ts, de, a)))
		end
		local sinMeta, g0, g1 = 0, nil, 0
		for _, s in P.segundos do
			if s.t >= de and s.t < a then
				g0, g1 = g0 or s.ganado, s.ganado
				sinMeta += if s.meta then 0 else 1
			end
		end
		local nuevos = {}
		for _, t in P.novedades do
			table.insert(nuevos, t)
		end
		local sinNada, desdeNada = huecoMax(nuevos, de, a)
		local tiradas = {}
		for _, r in P.tiradas do
			if dentro(r) then
				table.insert(tiradas, r)
			end
		end
		local ns, centros = {}, {}
		local suma_c = 0
		for _, c in P.juego.carteles do
			if dentro(c) then
				table.insert(ns, c.n)
				table.insert(centros, c.centro)
				suma_c += c.centro
			end
		end
		local toques, vanos = 0, 0
		for _, x in P.toques do
			if dentro(x) then
				toques += 1
				vanos += if x.efecto then 0 else 1
			end
		end
		local m = P.juego.medido and P.juego.medido[v] or { fiebre = 0, parado = 0 }
		local dineroMin = ((g1 or 0) - (g0 or 0)) / min
		local nombres = #ns
		table.insert(lista, {
			de = tramo[1], a = tramo[2], dineroMin = dineroMin, sinNadaDesde = desdeNada,
			filas = {
				{ "decisiones/min", `{string.format("%.1f", nd / min)} ({table.concat(desglose, ", ")})` },
				{ "$/min", corto(P, dineroMin) },
				{ "$/min jugando vs automático", "" },
				{ "parecido entre tiradas", parecido(tiradas) },
				{ "estímulos/min tamaño 1·2·3·4·5", table.concat(porTam, " · ") },
				{ "hueco máx s (tamaño ≥1·≥2·≥3·≥4·≥5)", table.concat(huecos, " · ") },
				{ "s sin meta a <3 min", sinMeta },
				{ "s máx sin nada nuevo", math.floor(sinNada) },
				{ "tiradas sin premio seguidas", peorRacha(tiradas, de, a, function(r)
					return r.bichos == 0 and r.muros == 0
				end) },
				{ "toques sin efecto: seguidos / total", `{peorRacha(P.toques, de, a, function(x)
					return not x.efecto
				end)} / {vanos} de {toques}` },
				{ "carteles a la vez p95 / máx", `{percentil(ns, 0.95)} / {percentil(ns, 1)}` },
				{ "% centro tapado media / p95", `{string.format("%.0f", suma_c / math.max(1, nombres))} / {string.format("%.0f", percentil(centros, 0.95))}` },
				{ "s en Fiebre", math.floor(m.fiebre) },
				{ "s parado esperando", math.floor(m.parado) },
			},
		})
	end
	P.medidasHechas = lista
	return lista
end

--- Las 12 viñetas: momentos elegidos, y lo que falte, en los huecos más largos.
function J.elige(P)
	local elegidos, usados = {}, {}
	local function cerca(t, motivo)
		local mejor, d = nil, math.huge
		for _, m in P.marcos do
			local dist = math.abs(m.t - t) - (if motivo and m.motivo == motivo then 3 else 0)
			if dist < d then
				mejor, d = m, dist
			end
		end
		return mejor, d
	end
	local function pon(t, pie, motivo)
		local m, d = cerca(t, motivo)
		if not m or d > 4 or #elegidos >= 12 then
			return
		end
		for _, x in elegidos do
			if x.archivo == m.archivo or math.abs(x.t - m.t) < 2.5 then
				return
			end
		end
		table.insert(elegidos, { t = m.t, archivo = m.archivo, linea = m.linea, pie = pie })
	end
	local function primero(que, pie)
		for _, ev in P.eventos do
			if ev.que == que and P.enVentana(ev.t) and not usados[que] then
				usados[que] = true
				pon(ev.t + 0.7, pie or NOMBRE[que] or que, que)
				return
			end
		end
	end
	if not P.marcos[1] then
		return elegidos
	end
	pon(P.marcos[1].t, "primera pantalla")
	pon(P.marcos[#P.marcos].t, "final")
	primero("knock")
	primero("primera compra")
	primero("Fiebre")
	local peor = nil
	for _, m in P.medidasHechas do
		if not peor or m.filas[8][2] > peor.filas[8][2] then
			peor = m
		end
	end
	pon(peor.sinNadaDesde + peor.filas[8][2] / 2, `rato muerto más largo: {peor.filas[8][2]} s sin nada nuevo`)
	for _, v in P.ventanas do
		if v[1] > 0 then
			pon(v[1] * 60 + 2, `minuto {v[1]}`)
		end
	end
	primero("renace")
	primero("tally")
	primero("wall")
	primero("new")
	primero("peonza nueva")
	primero("zona 2")
	primero("rare")
	primero("record")
	primero("automático")
	primero("letter")
	local vueltas = 0
	while #elegidos < 12 and vueltas < 40 do
		vueltas += 1
		table.sort(elegidos, function(a, b)
			return a.t < b.t
		end)
		local mejor, medio = 0, nil
		for i = 2, #elegidos do
			local a, b = elegidos[i - 1].t, elegidos[i].t
			if b - a > mejor and P.enVentana((a + b) / 2) then
				mejor, medio = b - a, (a + b) / 2
			end
		end
		if not medio then
			break
		end
		pon(medio, "entre medias")
	end
	table.sort(elegidos, function(a, b)
		return a.t < b.t
	end)
	return elegidos
end

return J
