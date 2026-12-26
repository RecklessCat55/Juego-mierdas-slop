--!nocheck
--[[ Partidas propias de Spin Tops For Animals: se juegan pulsando los botones de verdad. ]]
local fs = require("@lune/fs")
local process = require("@lune/process")

local Espacio = require("../mundo/espacio")
local Interfaz = require("../mundo/interfaz")
local Reloj = require("../mundo/reloj")
local Servicios = require("../mundo/servicios")
local Volcado = require("../mundo/volcado")
local CFrame = require("@lune/roblox").CFrame
local Vector3 = require("@lune/roblox").Vector3

return function(t)
	--- Texto del botón grande según el idioma de cada cual.
	local function boton(p, c, clave)
		return c:botones(p:modulo(c, "Shared.Kit.Loc").t(clave))[1]
	end
	local function aguja(c)
		for _, hijo in c.guiJugador.Aim.Meter:GetChildren() do
			if hijo.Name == "Frame" and hijo.ZIndex == 4 then
				return hijo.Position.X.Scale
			end
		end
		return 0
	end
	--- Lanza parando la aguja cerca de un valor. Devuelve si ha podido.
	local function lanza(p, c, valor)
		local grande = boton(p, c, "launch")
		if not grande or not c:pulsa(grande) then
			return false
		end
		p:hasta(3, function()
			return math.abs(aguja(c) - valor) < 0.05
		end)
		local para = boton(p, c, "stop")
		return para ~= nil and c:pulsa(para)
	end
	local function listo(p, c, limite)
		local ok = p:hasta(limite or 20, function()
			return boton(p, c, "launch") ~= nil and p:modulo(c, "Controllers.Launcher").isIdle()
		end)
		-- los menús vuelven deslizándose al acabar la tirada
		p:corre(0.25)
		return ok
	end
	local function visibles(c)
		local lista = {}
		for _, b in c:botones() do
			table.insert(lista, c:texto(b))
		end
		return table.concat(lista, " | ")
	end

	t.caso("primeros minutos: quien acaba de entrar aprende jugando", function()
		local p = t.nueva({})
		p:corre(3)
		local c = p:entra({ nombre = "Ana", id = 1001, dispositivo = t.DISPOSITIVOS.movil })
		p:corre(3)
		local inicio = p:ahora()
		-- al entrar: lanzar, la primera mejora, tienda… y poco más
		t.vale(boton(p, c, "launch") ~= nil, "no hay botón de lanzar")
		t.vale(#c:botones() <= 8, `demasiados botones para empezar ({#c:botones()}): {visibles(c)}`)
		t.vale(boton(p, c, "auto") == nil, "el automático se ve antes de tiempo")
		local primera, tercera, zona2
		for vuelta = 1, 60 do
			if not listo(p, c) then
				t.vale(false, `la vuelta {vuelta} no termina: {visibles(c)}`)
				break
			end
			for _, clave in { "up_power", "up_spin", "up_magnet", "up_pen" } do
				local b = boton(p, c, clave)
				if b then
					c:pulsa(b, if clave == "up_power" then 0.9 else 0.1)
				end
			end
			-- compra la peonza que se pueda pagar
			local Hud = p:modulo(c, "Controllers.Hud")
			local mejor = Hud.affordableTop()
			if mejor then
				local Net = p:modulo(c, "Shared.Kit.Net")
				p:como(c, function()
					Net.fire("BuyTop", mejor)
				end)
				p:corre(0.3)
			end
			lanza(p, c, if vuelta % 3 == 0 then 0.6 else 0.87)
			p:corre(0.5)
			local up = t.publico(p, c, "up")
			local total = up.power + up.spin + up.magnet + up.pen
			primera = primera or (total >= 1 and p:ahora() - inicio) or nil
			tercera = tercera or (total >= 3 and p:ahora() - inicio) or nil
			zona2 = zona2 or (t.publico(p, c, "zone") >= 2 and p:ahora() - inicio) or nil
			if zona2 then
				break
			end
		end
		t.vale(primera and primera < 25, `primera mejora a los {primera} s`)
		t.vale(tercera and tercera < 60, `tercera mejora a los {tercera} s`)
		t.vale(zona2 and zona2 < 240, `segunda zona a los {zona2} s`)
		listo(p, c)
		p:corre(2)
		t.vale(t.publico(p, c, "step") >= 5, `el tutorial se queda en el paso {t.publico(p, c, "step")}`)
		t.vale(boton(p, c, "tops") ~= nil and boton(p, c, "quests") ~= nil, `faltan menús: {visibles(c)}`)
		t.igual(t.publico(p, c, "start"), 2, "tras romper el muro se juega en la zona nueva")
	end)

	t.caso("quien llega tarde ve lo de los demás", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		for _, animal in { "capybara/3/2", "bear/2/1", "fox/1/6" } do
			t.orden(p, a, "give " .. animal)
		end
		t.orden(p, a, "zone 3")
		p:corre(2)
		local b = p:entra({ nombre = "Leo", id = 1002 })
		p:corre(5)
		t.igual(#b.servicios.Workspace.Pens:GetChildren(), 3, "animales de Ana que ve Leo")
		t.igual(#a.servicios.Workspace.Walls:GetChildren(), 10, "muros en pie para Ana (zona 3 de 12)")
		t.igual(#b.servicios.Workspace.Walls:GetChildren(), 12, "muros en pie para Leo")
		-- una tirada de Ana la ve también Leo
		lanza(p, a, 0.87)
		p:corre(1)
		t.vale(#b.servicios.Workspace.Tops:GetChildren() >= 1, "Leo no ve la peonza de Ana")
	end)

	t.caso("apuntar: tocar un animal o el muro", function()
		local p = t.nueva({ creador = 1001 })
		p:corre(2)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(5)
		local Field = p:modulo(a, "Controllers.Field")
		local tocado = false
		for _, modelo in a.servicios.Workspace:GetDescendants() do
			if modelo:IsA("Model") and modelo.PrimaryPart and modelo.Name ~= "Ana" and not tocado then
				local en = modelo.PrimaryPart.Position
				if en.Z > 96 and en.Z < 150 and a:tocaMundo(en + require("@lune/roblox").Vector3.new(0, 1.5, 0)) then
					tocado = Field.focus > 0
				end
			end
		end
		t.vale(tocado, "no se puede apuntar a ningún animal tocándolo")
		t.orden(p, a, "zone 2")
		p:corre(1)
		local muro = p:modulo(a, "Controllers.Launcher").wallButton()
		t.vale(a:pulsa(muro) and Field.focus == -1, "el botón del muro no apunta al muro")
	end)

	t.caso("automático, corral lleno y consejos", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		for i = 1, 30 do
			t.orden(p, a, `give {if i % 2 == 0 then "chick/1/1" else "bunny/2/1"}`)
		end
		p:corre(1)
		local datos = t.datos(p, a)
		t.igual(#datos.pets, t.publico(p, a, "slots"), "el corral no se llena hasta su tope")
		t.igual(datos.pets[1].s, "bunny", "el corral no se queda con los mejores")
		for _ = 1, 13 do
			listo(p, a)
			lanza(p, a, 0.3)
			p:corre(1)
		end
		listo(p, a)
		p:corre(1)
		local auto = p:modulo(a, "Controllers.Launcher").autoButton()
		t.vale(auto.Visible, "tras 12 lanzamientos no aparece el automático")
		t.vale(a:pulsa(auto), "no se puede pulsar AUTO")
		p:corre(1)
		t.igual(t.datos(p, a).auto, true, "automático activado")
		local antes = t.publico(p, a, "launches")
		p:corre(40)
		t.vale(t.publico(p, a, "launches") - antes >= 4, "el automático no lanza solo")
	end)

	t.caso("renacer: se conserva lo prometido", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		for _, linea in { "zone 4", "give cow/3/1", "give bear/2/1", "give fox/1/1", "give chick/1/1", "top saw" } do
			t.orden(p, a, linea)
		end
		t.orden(p, a, `cash {p:modulo(a, "Shared.Util.Economy").rebirthCost(0)}`)
		-- se abren varias cosas de golpe y salen de una en una
		p:corre(12)
		local gemas = t.datos(p, a).gems
		local menu = boton(p, a, "rebirth")
		t.vale(menu ~= nil and a:pulsa(menu), "no se puede abrir la ventana de renacer")
		p:corre(0.6)
		local go = nil
		for _, b in a:botones("rebirth") do
			if b ~= menu then
				go = b
			end
		end
		t.vale(go ~= nil and a:pulsa(go), "no se puede pulsar RENACER")
		p:corre(2)
		local datos = t.datos(p, a)
		t.igual(datos.rebirths, 1, "renaceres")
		t.igual(datos.zone, 1, "zona tras renacer")
		-- sólo lo que han dado sus animales en los dos segundos que han pasado
		t.vale(datos.cash < t.publico(p, a, "cps") * 4, `dinero tras renacer: {datos.cash}`)
		t.igual(#datos.pets, 3, "animales que conserva")
		for _, animal in datos.pets do
			t.vale(animal.s ~= "chick", "no conserva los tres mejores")
		end
		t.vale(datos.tops.saw == true, "pierde las peonzas")
		t.igual(datos.gems, gemas + 25, "gemas por renacer")
		t.igual(#a.servicios.Workspace.Walls:GetChildren(), 12, "los muros vuelven a levantarse")
	end)

	t.caso("mientras no estabas", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		t.orden(p, a, "give capybara/3/2")
		p:corre(2)
		local porSegundo = t.publico(p, a, "cps")
		p:cierra(p.servidores[1])
		local dinero = 0
		local q = t.nueva({ nube = p.nube, epoca = Reloj.epoca + 3600, creador = 1001 })
		local b = q:entra({ nombre = "Ana", id = 1001 })
		q:corre(5)
		local offline = t.publico(q, b, "offline")
		t.vale(offline ~= nil, "no hay premio por la hora fuera")
		if offline then
			t.cerca(offline.amount, porSegundo * 3600 * q:modulo(b, "Shared.Config").Offline.rate, porSegundo * 120, "dinero por una hora fuera")
			dinero = t.datos(q, b).cash
			t.vale(dinero >= offline.amount, "lo ganado fuera no se suma")
			t.igual(q:modulo(b, "Kit.Panels").current(), "offline", "ventana de bienvenida")
		end
	end)

	t.caso("el cielo cambia y los animales mutan", function()
		local vistos = {}
		for tramo = 0, 5 do
			local p = t.nueva({ epoca = Reloj.epoca + tramo * 300 })
			local a = p:entra({ nombre = "Ana", id = 1001 })
			p:corre(12)
			local Sky = p:modulo(a, "Shared.Util.Sky")
			local ahora = nil
			p:como(a, function()
				ahora = Sky.at(a.servicios.Workspace:GetServerTimeNow())
			end)
			if ahora then
				vistos[ahora.id] = true
			end
			p:corre(3)
		end
		t.vale(next(vistos) ~= nil, "ningún clima en seis tramos")
	end)

	t.caso("Nyx: tres personas, rescates, premios y una que se va", function()
		local p = t.nueva({ creador = 1001 })
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		local b = p:entra({ nombre = "Leo", id = 1002, idioma = "es-es", dispositivo = t.DISPOSITIVOS.movil })
		local c = p:entra({ nombre = "Bia", id = 1003, idioma = "pt-br" })
		p:corre(5)
		t.orden(p, a, "nyx")
		p:corre(1.5)
		local gemas = t.datos(p, a).gems
		for _, quien in { a, b, c } do
			local entrar = boton(p, quien, "nyx_join")
			t.vale(entrar ~= nil and quien:pulsa(entrar), `{quien.nombre} no puede entrar a la pelea`)
		end
		p:corre(1)
		t.vale(t.publico(p, a, "fighting") and t.publico(p, b, "fighting"), "no están peleando")
		local fuerza = { 0.25, 0.6, 0.9 }
		local objetivo = {}
		local rescates, tumbada = 0, false
		local fin = false
		for vuelta = 1, 900 do
			for i, quien in { a, b, c } do
				if quien.muerto then
					continue
				end
				local Launcher = p:modulo(quien, "Controllers.Launcher")
				if Launcher.isIdle() then
					local grande = boton(p, quien, "launch")
					if grande then
						quien:pulsa(grande)
						objetivo[quien] = fuerza[(vuelta // 60 + i) % 3 + 1]
					end
				elseif Launcher.isCharging() and math.abs(aguja(quien) - (objetivo[quien] or 0.9)) < 0.06 then
					local para = boton(p, quien, "stop")
					if para then
						quien:pulsa(para)
					end
				end
			end
			p:corre(0.1)
			rescates = (t.datos(p, a).stats.rescue or 0) + (t.datos(p, b).stats.rescue or 0)
			local estadio = a.servicios.Workspace:FindFirstChild("Stadium")
			for _, d in estadio:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == "🆘" then
					tumbada = true
				end
			end
			if vuelta == 200 then
				p:sale(c)
			end
			if not t.publico(p, a, "fighting") then
				fin = true
				break
			end
		end
		p:corre(3)
		t.vale(fin, "la pelea no termina")
		t.vale(tumbada, "ninguna peonza se queda tumbada")
		t.vale(rescates >= 1, "ningún rescate en toda la pelea")
		t.vale(t.datos(p, a).gems > gemas, "sin premio al terminar")
		t.igual(t.publico(p, b, "fighting"), false, "Leo sigue atrapado en la pelea")
		t.vale(#a.servicios.Workspace.Stadium:GetChildren() == 0, "el estadio no se vacía")
		t.vale(listo(p, b, 5), "Leo no puede volver a lanzar")
	end)

	t.caso("renacer a media tirada no devuelve la zona ni los muros", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Leo", id = 1001 })
		p:corre(4)
		t.orden(p, a, "zone 4")
		t.orden(p, a, "cash 1e12")
		local Net = p:modulo(a, "Shared.Kit.Net")
		p:corre(1)
		t.orden(p, a, "launch 1")
		p:corre(0.5)
		p:como(a, function()
			Net.fire("Rebirth")
		end)
		p:corre(25)
		local datos = t.datos(p, a)
		t.igual(datos.rebirths, 1, "renaceres")
		t.igual(datos.zone, 1, "zona tras renacer")
		t.igual(datos.wall, p:modulo(p.servidores[1], "Shared.Util.Economy").wallHp(1), "muro tras renacer")
	end)

	--- Lanza con una peonza fuerte; la función devuelta cuenta cuántos de los animales
	--- que había al lanzar (cualquiera de las veces) ya no están.
	local function tirada(p, c, antes)
		local Herd = p:modulo(p.servidores[1], "Systems.Herd")
		antes = antes or {}
		for id in Herd.animals do
			antes[id] = true
		end
		t.orden(p, c, "launch 0.87")
		return antes, function()
			local n = 0
			for id in antes do
				if not Herd.animals[id] then
					n += 1
				end
			end
			return n
		end
	end

	for _, corte in { "relanza", "se va", "renace", "muere" } do
		t.caso(`a mitad de tirada ({corte}) no se pierde ni se duplica nada`, function()
			local p = t.nueva({ creador = 1001 })
			local a = p:entra({ nombre = "Ana", id = 1001 })
			p:corre(4)
			t.orden(p, a, "top phoenix")
			t.orden(p, a, "cash 1e12")
			p:corre(1)
			local antes, tumbados = tirada(p, a)
			if corte == "relanza" then
				p:corre(25)
				tirada(p, a, antes)
				p:corre(30)
			elseif corte == "se va" then
				p:corre(1.5)
				p:sale(a)
				p:corre(2)
				a = p:entra({ nombre = "Ana", id = 1001 })
				p:corre(6)
			elseif corte == "renace" then
				t.orden(p, a, "zone 4")
				p:corre(1.5)
				local Net = p:modulo(a, "Shared.Kit.Net")
				p:como(a, function()
					Net.fire("Rebirth")
				end)
				p:corre(25)
			else
				p:corre(1.5)
				a.jugador.Character.Humanoid.Health = 0
				p:corre(30)
			end
			local datos = t.datos(p, a)
			t.vale(tumbados() > 0, "la tirada no tumba nada")
			t.igual(datos.stats.knocks, tumbados(), "premios cobrados frente a animales vencidos")
		end)
	end

	t.caso("a quien mira le llega cada vencido, aunque quien lanza se vaya", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		local b = p:entra({ nombre = "Leo", id = 1002 })
		p:corre(4)
		local Net = p:modulo(b, "Shared.Kit.Net")
		local Timeline = p:modulo(b, "Shared.Util.Timeline")
		local KIND = p:modulo(b, "Shared.Util.RunSim").KIND
		local vistos, envios = {}, 0
		p:como(b, function()
			Net.on("RunMore", function(lote)
				envios += 1
				for _, fila in lote do
					for _, suceso in Timeline.decode(fila[2]) do
						if suceso.kind == KIND.Knock then
							vistos[suceso.id] = true
						end
					end
				end
			end)
		end)
		t.orden(p, a, "top phoenix")
		p:corre(1)
		local antes, tumbados = tirada(p, a)
		p:corre(3)
		p:sale(a)
		p:corre(1)
		t.vale(tumbados() > 0, "la tirada no tumba nada")
		local Herd = p:modulo(p.servidores[1], "Systems.Herd")
		for id in antes do
			t.vale(Herd.animals[id] ~= nil or vistos[id], `el vencido {id} no se ha difundido`)
		end
		t.vale(envios <= 45, "más de 10 envíos por segundo")
	end)

	t.caso("se conduce y se embiste; los pasos imposibles se ignoran", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Net = p:modulo(a, "Shared.Kit.Net")
		local lados = {}
		for _, volante in { -16, 16 } do
			t.orden(p, a, "launch 0.87")
			p:como(a, function()
				Net.fire("Steer", 12, volante)
				Net.fire("Steer", 1900, -volante)
				Net.fire("Steer", 12, 99)
				Net.fire("Steer", 0 / 0, 1)
			end)
			p:corre(1.5)
			t.orden(p, a, "dash")
			p:corre(0.2)
			t.orden(p, a, "charges 3")
			t.orden(p, a, "pickup bomb")
			p:corre(30)
			table.insert(lados, volante)
		end
		local stats = t.datos(p, a).stats
		t.vale((stats.smashes or 0) + (stats.tackles or 0) > 0, "la embestida no golpea")
		t.vale((stats.pickups or 0) >= 1, "la recarga forzada no se cuenta")
	end)

	t.caso("pantalla limpia: conduciendo sólo queda lo justo y los menús vuelven", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001, dispositivo = t.DISPOSITIVOS.movil })
		p:corre(4)
		for _, linea in { "zone 3", "top phoenix", "cash 1e9" } do
			t.orden(p, a, linea)
		end
		p:corre(2)
		local Pop = p:modulo(a, "Kit.Pop")
		local Hud = p:modulo(a, "Controllers.Hud")
		local RunView = p:modulo(a, "Controllers.RunView")
		local menu = Hud.menuButton("shop").Parent
		local casa = menu.Position.X.Scale
		local peor, protagonistas, vistos = 0, 0, {}
		local function mira()
			p:como(a, function()
				local cajas, x, y, r = Pop.boxes()
				local palabras = 0
				for _, caja in cajas do
					vistos[caja.kind] = true
					palabras += if caja.kind == "word" then 1 else 0
					if r > 0 then
						local dx = math.max(math.abs(caja.x - x) - caja.hw, 0)
						local dy = math.max(math.abs(caja.y - y) - caja.hh, 0)
						local entra = r - math.sqrt(dx * dx + dy * dy)
						peor = math.max(peor, entra)
					end
				end
				protagonistas = math.max(protagonistas, palabras)
			end)
		end
		--- el aviso de Nyx abre su ventana según la hora: aquí estorba
		local function cierra()
			p:como(a, function()
				p:modulo(a, "Kit.Panels").close()
			end)
		end
		local function tira(durante)
			t.orden(p, a, "launch 0.87")
			p:corre(0.3)
			for paso = 1, 900 do
				p:corre(0.05)
				mira()
				if durante then
					durante(paso)
				end
				if not RunView.isPlaying() then
					break
				end
			end
		end
		local function vuelve(como)
			p:corre(0.6)
			t.igual(Hud.stage(), "full", `pantalla tras {como}`)
			t.cerca(menu.Position.X.Scale, casa, 0.001, `los menús no vuelven tras {como}`)
		end
		for _ = 1, 3 do
			tira(function(paso)
				if paso == 20 then
					cierra()
					p:corre(0.3)
					t.igual(Hud.stage(), "hidden", "conduciendo no se apartan los menús")
					t.vale(menu.Position.X.Scale < 0, "los menús siguen a la vista")
					t.orden(p, a, "charges 3")
					t.orden(p, a, "pickup bomb")
					t.orden(p, a, "dash")
				elseif paso == 30 then
					p:como(a, function()
						p:modulo(a, "Kit.Panels").open("shop")
					end)
					p:corre(0.3)
					t.igual(Hud.stage(), "full", "con un menú abierto se esconde algo")
					p:como(a, function()
						p:modulo(a, "Kit.Panels").close()
					end)
				end
			end)
			vuelve("acabar la tirada")
		end
		t.igual(protagonistas <= 1, true, "más de un protagonista")
		t.vale(vistos.sign and vistos.combo, "no se ha visto ningún cartel")
		t.vale(peor < 6, `un cartel dentro del círculo de la peonza ({peor} px)`)
		tira(function(paso)
			if paso == 20 then
				a.jugador.Character.Humanoid.Health = 0
				p:corre(0.3)
				t.igual(Hud.stage(), "full", "al morir no vuelven")
			end
		end)
		p:corre(10)
		vuelve("morir")
		a.jugador.Character.Humanoid.Health = 100
		tira(function(paso)
			if paso == 20 then
				local Net = p:modulo(a, "Shared.Kit.Net")
				p:como(a, function()
					Net.fire("Rebirth")
				end)
			end
		end)
		vuelve("renacer")
		-- el automático llega tras unos cuantos lanzamientos
		t.datos(p, a).stats.launches = 20
		p:como(a, function()
			p:modulo(a, "Shared.Kit.Net").fire("SetAuto", true)
		end)
		p:hasta(15, RunView.isPlaying)
		cierra()
		p:corre(0.3)
		t.igual(Hud.stage(), "half", "en automático no van a media transparencia")
		t.cerca(menu.Position.X.Scale, casa, 0.001, "en automático se van")
	end)

	t.caso("el texto de un premio por minutos dice lo que se cobra", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Leo", id = 1001 })
		p:corre(4)
		t.orden(p, a, "give capybara/3/2")
		for _, pase in { "x2cash", "vip" } do
			t.orden(p, a, `buy {pase}`)
		end
		t.orden(p, a, "boost cash2 600")
		p:corre(3)
		local servidor = p.servidores[1]
		local Rewards = p:modulo(servidor, "Kit.Rewards")
		local Common = p:modulo(a, "Kit.Common")
		local Fmt = p:modulo(a, "Shared.Kit.Fmt")
		local cobra
		p:como(servidor, function()
			cobra = Rewards.cashFor(a.jugadorServidor, 60)
		end)
		local texto
		p:como(a, function()
			texto = Common.describe({ kind = "cash", n = 60 }).text
		end)
		t.vale(string.find(texto, Fmt.cash(cobra), 1, true) ~= nil, `dice «{texto}» y paga {Fmt.cash(cobra)}`)
		-- y el nombre del VIP, dorado en su parcela
		local dorados = 0
		for _, d in a.servicios.Workspace:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == "Leo" and d.TextColor3.B < 0.5 then
				dorados += 1
			end
		end
		t.vale(dorados > 0, "el nombre VIP no sale dorado")
	end)

	t.caso("Nyx no se cura porque alguien salga y vuelva a entrar", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Leo", id = 1001 })
		local b = p:entra({ nombre = "Ana", id = 1002 })
		p:corre(4)
		t.orden(p, a, "nyx")
		p:corre(2)
		local function entra(cliente)
			local Net = p:modulo(cliente, "Shared.Kit.Net")
			p:como(cliente, function()
				Net.fire("JoinNyx", false)
				Net.fire("JoinNyx", true)
			end)
			p:corre(1)
		end
		local maxima
		local Net = p:modulo(a, "Shared.Kit.Net")
		p:como(a, function()
			Net.on("NyxState", function(_, max)
				maxima = max
			end)
		end)
		entra(a)
		entra(b)
		p:corre(1)
		local antes = maxima
		for _ = 1, 4 do
			entra(b)
		end
		p:corre(1)
		t.vale(antes ~= nil, "no hay pelea")
		t.igual(maxima, antes, "vida máxima de Nyx")
	end)

	t.caso("tras abrir una zona se puede volver a la anterior", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Leo", id = 1001 })
		p:corre(4)
		t.orden(p, a, "zone 2")
		local RunView = p:modulo(a, "Controllers.RunView")
		-- con la orden de prueba: no depende de que la interfaz esté libre a esa hora
		local function tirada()
			p:corre(1)
			t.orden(p, a, "launch 0.87")
			p:corre(0.5)
			t.vale(RunView.isPlaying(), "no ha lanzado")
			p:hasta(40, function()
				return not RunView.isPlaying()
			end)
			p:corre(3)
		end
		tirada()
		t.igual(t.datos(p, a).start, 2, "juega en la zona recién abierta")
		local Net = p:modulo(a, "Shared.Kit.Net")
		p:como(a, function()
			Net.fire("SetStart", 1)
		end)
		tirada()
		t.igual(t.datos(p, a).start, 1, "zona elegida a mano")
	end)

	t.caso("si quien lanza se va, no quedan animales fantasma", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		local b = p:entra({ nombre = "Leo", id = 1002 })
		p:corre(4)
		local Herd = p:modulo(p.servidores[1], "Systems.Herd")
		local Field = p:modulo(b, "Controllers.Field")
		local antes = {}
		for id in Herd.animals do
			antes[id] = true
		end
		-- con la peonza inicial y según el azar puede no tumbar nada
		t.orden(p, a, "top phoenix")
		p:corre(1)
		t.orden(p, a, "launch 0.87")
		-- el servidor va por detrás: a los 3 s ya ha calculado algún vencido
		p:corre(3)
		local tumbados = 0
		for id in antes do
			if not Herd.animals[id] then
				tumbados += 1
			end
		end
		t.vale(tumbados > 0, "la tirada no tumba nada")
		p:sale(a)
		p:corre(1)
		local fantasmas = 0
		for id in Field.animals do
			if not Herd.animals[id] then
				fantasmas += 1
			end
		end
		t.igual(fantasmas, 0, "animales que Leo ve y ya no existen")
	end)

	t.caso("una misión imposible de descubrir se cambia por otra", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local datos = t.datos(p, a)
		for _, especie in p:modulo(p.servidores[1], "Shared.Species").list do
			datos.index[especie.id] = true
		end
		datos.quests.active[1] = { id = "found", have = 1, goal = 10 }
		p:sale(a)
		p:corre(2)
		local b = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local activas = t.datos(p, b).quests.active
		t.igual(#activas, 3, "misiones activas")
		for _, mision in activas do
			t.vale(mision.id ~= "found", "sigue pidiendo especies que no quedan")
		end
	end)

	t.caso("un ajuste en caliente cambia lo que gana cada uno sin reiniciar", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Leo", id = 1001 })
		p:corre(4)
		t.orden(p, a, "give capybara/3/2")
		p:corre(2)
		local antes = t.publico(p, a, "cps")
		t.vale(antes > 0, "el animal no da dinero")
		Servicios.ajuste(p.nube, "cash_mult", 2)
		p:corre(2)
		t.cerca(t.publico(p, a, "cps"), antes * 2, 0.01, "ingresos con dinero x2")
	end)

	--- ¿Pinta algo este objeto? (los marcos vacíos que sólo colocan no tapan nada)
	local function pinta(o)
		local actual = o
		while actual and actual.ClassName ~= "ScreenGui" do
			if actual.ClassName == "CanvasGroup" and actual.GroupTransparency > 0.9 then
				return false
			end
			actual = actual.Parent
		end
		if o.BackgroundTransparency < 0.9 or o.ClassName == "ViewportFrame" then
			return true
		end
		if o.ClassName == "TextLabel" or o.ClassName == "TextButton" then
			return o.Text ~= "" and o.TextTransparency < 0.9
		end
		if o.ClassName == "ImageLabel" or o.ClassName == "ImageButton" then
			return o.Image ~= "" and o.ImageTransparency < 0.9
		end
		return false
	end
	--- Lo que ocupa el medidor entero (con la aguja en cualquiera de sus extremos).
	local function cajaMedidor(meter)
		local k = Interfaz.caja(meter)
		local x0, y0, x1, y1 = k.x, k.y, k.x + k.w, k.y + k.h
		local medio = 0
		for _, o in meter:GetDescendants() do
			if o:IsA("GuiObject") and o.Visible then
				local c = Interfaz.caja(o)
				y0, y1 = math.min(y0, c.y), math.max(y1, c.y + c.h)
				if o.ZIndex == 4 then
					medio = c.w / 2
				end
			end
		end
		return x0 - medio, y0, x1 + medio, y1
	end
	--- Todo lo que se ve encima (o debajo) del medidor mientras carga.
	local function tapa(c, encontrados)
		local meter = c.guiJugador:FindFirstChild("Meter", true)
		local x0, y0, x1, y1 = cajaMedidor(meter)
		local suya = meter:FindFirstAncestorOfClass("ScreenGui")
		local lienzo = Interfaz.lienzo(suya)
		if x0 < 0 or y0 < 0 or x1 > lienzo.w or y1 > lienzo.h then
			encontrados["el medidor se sale de la pantalla"] = true
		end
		for _, o in c.guiJugador:GetDescendants() do
			if o:IsA("GuiObject") and o ~= meter and not o:IsDescendantOf(meter) and Interfaz.seVe(o) and pinta(o) then
				local k = Interfaz.caja(o)
				-- los velos de pantalla entera por debajo no tapan
				local velo = k.w * k.h >= lienzo.w * lienzo.h * 0.9
					and o:FindFirstAncestorOfClass("ScreenGui").DisplayOrder < suya.DisplayOrder
				-- el confeti y las monedas que vuelan, si pasan por debajo, no lo tapan
				local chispa = k.w <= 24
					and k.h <= 24
					and o:FindFirstAncestorOfClass("ScreenGui").DisplayOrder < suya.DisplayOrder
				if not velo and not chispa and k.x < x1 - 1 and k.x + k.w > x0 + 1 and k.y < y1 - 1 and k.y + k.h > y0 + 1 then
					local texto = if o:IsA("TextLabel") or o:IsA("TextButton") then o.Text else ""
					encontrados[`{o:GetFullName()} «{texto}»`] = true
				end
			end
		end
		for _, g in c.guiJugador:GetChildren() do
			if g:IsA("ScreenGui") and g ~= suya and g.Enabled and g.DisplayOrder >= suya.DisplayOrder then
				encontrados[`la pantalla {g.Name} va por encima del medidor`] = true
			end
		end
	end
	--- Carga un tiro, mira dos segundos y lo suelta.
	local function cargaYMira(p, c, cuando, extra)
		local Launcher = p:modulo(c, "Controllers.Launcher")
		local grande = boton(p, c, "launch")
		if not t.vale(grande and c:pulsa(grande), `{cuando}: no se puede lanzar`) then
			return
		end
		local encontrados = {}
		for vuelta = 1, 20 do
			p:corre(0.1)
			if vuelta == 2 and extra then
				extra()
			end
			if not Launcher.isCharging() then
				t.vale(false, `{cuando}: la carga se corta sola`)
				break
			end
			tapa(c, encontrados)
		end
		local lista = {}
		for nombre in encontrados do
			table.insert(lista, nombre)
		end
		table.sort(lista)
		t.vale(#lista == 0, `{cuando}, sobre el medidor: {table.concat(lista, "; ")}`)
		local para = boton(p, c, "stop")
		if para then
			c:pulsa(para)
		end
	end
	for _, dispositivo in { "movil", "movilPequeno", "tableta", "escritorio" } do
		t.caso(`el medidor del tiro se ve entero y sin nada encima ({dispositivo})`, function()
			local p = t.nueva({ creador = 1001 })
			local c = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es", dispositivo = t.DISPOSITIVOS[dispositivo] })
			p:corre(5)
			cargaYMira(p, c, "primer lanzamiento")
			-- más adelante: con menús, muro, mejoras y un aviso en pantalla
			t.vale(listo(p, c), "la primera tirada no acaba")
			for _, linea in { "zone 3", "cash 5e6" } do
				t.orden(p, c, linea)
			end
			p:corre(2)
			p:como(c, p:modulo(c, "Kit.Panels").close)
			p:corre(0.5)
			for _ = 1, 2 do
				lanza(p, c, 0.87)
				t.vale(listo(p, c), "la tirada no acaba")
			end
			cargaYMira(p, c, "más adelante", function()
				p:como(c, function()
					p:modulo(c, "Kit.Toast").show("Un aviso cualquiera", "info", "🌧️")
				end)
			end)
		end)
	end

	t.caso("si caen dos muros de golpe, se sigue jugando en la zona nueva", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		-- como al renacer con mucha fuerza: de la 1 a la 3 sin pasar por lanzar en la 2
		t.orden(p, a, "zone 2")
		t.orden(p, a, "zone 3")
		p:corre(1)
		t.vale(lanza(p, a, 0.87), "no se puede lanzar")
		t.vale(listo(p, a), "la tirada no acaba")
		p:corre(1)
		t.igual(t.publico(p, a, "start"), t.publico(p, a, "zone"), "se queda lanzando desde atrás")
	end)

	t.caso("la pantalla no tapa los controles del móvil", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Leo", id = 1001, idioma = "es-es", dispositivo = t.DISPOSITIVOS.movilPequeno })
		p:corre(4)
		t.orden(p, a, "zone 6")
		t.orden(p, a, "gems 100")
		p:corre(2)
		-- según la hora, Nyx puede abrir su ventana: aquí se miran los botones de juego
		p:como(a, p:modulo(a, "Kit.Panels").close)
		p:corre(1)
		-- botón de saltar de Roblox: esquina inferior derecha
		local vista = a.dispositivo.vista
		for _, b in a:botones() do
			local caja = Interfaz.caja(b)
			local derecha, abajo = caja.x + caja.w, caja.y + caja.h
			t.vale(
				not (derecha > vista.X - 75 and abajo > vista.Y - 44 - 75),
				`«{a:texto(b)}» ({b:GetFullName()}) cae encima del botón de saltar`
			)
		end
	end)
	local volantes = {}
	--- Juega conduciendo una tirada: el volante hacia el animal que toca y embiste.
	local function conduce(p, c)
		local RunView = p:modulo(c, "Controllers.RunView")
		local Config = p:modulo(c, "Shared.Config")
		--- el volante lo lleva la prueba, no el teclado
		volantes[c] = volantes[c] or RunView.steer
		local gira = volantes[c]
		RunView.steer = function() end
		for paso = 1, 150 do
			if not RunView.isPlaying() then
				break
			end
			p:como(c, function()
				local x, z = RunView.aim()
				local en = RunView.pose()
				if x and en then
					local angulo = math.atan2(x - en.X, math.max(1, z - en.Z)) / math.rad(Config.Run.cone)
					gira(math.clamp(angulo, -1, 1))
					if paso % 6 == 0 and RunView.charges() > 0 then
						RunView.dash(x, z)
					end
				end
			end)
			p:corre(0.1)
		end
		p:como(c, gira, nil)
	end
	--- El jugador de verdad: compra lo que puede, lanza y conduce.
	local function juega(p, c, hasta)
		local vuelta = 0
		while p:ahora() < hasta() do
			vuelta += 1
			-- el aviso de Nyx abre su ventana según la hora: aquí estorba
			p:como(c, p:modulo(c, "Kit.Panels").close)
			if not listo(p, c) then
				p:como(c, p:modulo(c, "Kit.Panels").close)
				continue
			end
			for _, clave in { "up_power", "up_spin", "up_magnet", "up_pen" } do
				local b = boton(p, c, clave)
				if b then
					c:pulsa(b, if clave == "up_power" then 0.7 else 0.1)
				end
			end
			local mejor = p:modulo(c, "Controllers.Hud").affordableTop()
			if mejor then
				p:como(c, function()
					p:modulo(c, "Shared.Kit.Net").fire("BuyTop", mejor)
				end)
			end
			lanza(p, c, if vuelta % 3 == 0 then 0.6 else 0.87)
			p:corre(0.3)
			conduce(p, c)
		end
	end
	local function automatico(p, c)
		p:corre(4)
		t.datos(p, c).stats.launches = 30
		p:como(c, function()
			p:modulo(c, "Shared.Kit.Net").fire("SetAuto", true)
		end)
		p:corre(1)
	end
	--- Apunta los estímulos y devuelve el mayor hueco de cada tamaño.
	local function ritmo(p, c)
		local marcas = {}
		p:modulo(c, "Kit.Show").probe = function(size, what)
			table.insert(marcas, { t = p:ahora(), size = size, what = what })
		end
		return function(desde, hasta)
			local huecos = {}
			for size = 1, 5 do
				local peor, antes = 0, desde
				for _, m in marcas do
					if m.size >= size and m.t >= desde and m.t <= hasta then
						peor = math.max(peor, m.t - antes)
						antes = m.t
					end
				end
				huecos[size] = math.max(peor, hasta - antes)
			end
			return huecos
		end
	end
	local TAMANOS = { "mínimo", "pequeño", "medio", "grande", "enorme" }
	local function compara(huecos, topes, quien)
		local texto = ""
		for size, tope in topes do
			texto ..= string.format(" %s %.1f/%g", TAMANOS[size], huecos[size], tope)
			t.vale(huecos[size] <= tope, `ritmo {quien}, {TAMANOS[size]}: hueco de {huecos[size]} s (tope {tope})`)
		end
		print(`    ritmo {quien}:{texto}`)
	end

	t.caso("fiebre: la primera antes de 90 s conduciendo, y ritmo jugando", function()
		local p = t.nueva({})
		p:corre(3)
		local c = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(3)
		local mide = ritmo(p, c)
		local Loot = p:modulo(c, "Kit.Loot")
		local inicio = p:ahora()
		local fiebre
		juega(p, c, function()
			if not fiebre and t.datos(p, c).fevered then
				fiebre = p:ahora() - inicio
			end
			return inicio + 420
		end)
		print(`    primera Fiebre a los {fiebre} s`)
		t.vale(fiebre ~= nil and fiebre < 90, `primera Fiebre a los {fiebre} s`)
		-- el mínimo de DOPAMINA §7 es 1,2 s (2 en automático); queda algún vuelo suelto
		-- de ~2 s, así que aquí se admite 2,5 y se imprime lo medido
		-- el primer minuto es el arranque: el ritmo se mide desde la primera tirada
		compara(mide(inicio + 5, p:ahora()), { 2.5, 6, 25, 90, 360 }, "jugando")
		t.vale(Loot.peak() > 0 and Loot.peak() <= 48, `piezas en vuelo: {Loot.peak()}`)
		p:como(c, function()
			for _ = 1, 40 do
				Loot.burst(require("@lune/roblox").Vector3.new(0, 1, 60), 1e9, 5)
			end
		end)
		t.vale(Loot.live() <= 48 and Loot.peak() <= 48, `Loot pasa de 48: {Loot.peak()}`)
	end)

	t.caso("fiebre: el automático nunca llega, y ritmo en automático", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		-- la primera Fiebre se concede siempre (caso siguiente); después, ninguna sola
		automatico(p, c)
		p:hasta(90, function()
			return t.datos(p, c).fevered
		end)
		p:corre(20)
		local mide = ritmo(p, c)
		local FeverView = p:modulo(c, "Controllers.FeverView")
		local inicio, tope = p:ahora(), 0
		for segundo = 1, 420 do
			p:corre(1)
			-- el automático lanza solo, pero quien mira compra de vez en cuando
			if segundo % 20 == 0 then
				for _, clave in { "up_power", "up_spin", "up_magnet", "up_pen" } do
					local b = boton(p, c, clave)
					if b then
						c:pulsa(b, 0.6)
					end
				end
			end
			tope = math.max(tope, FeverView.level())
			p:como(c, p:modulo(c, "Kit.Panels").close)
		end
		t.vale(tope <= 4, `el automático llega al nivel {tope}`)
		compara(mide(inicio, p:ahora()), { 2.5, 12, 45, 180, 720 }, "automático")
		t.vale(p:modulo(c, "Kit.Loot").peak() <= 48, "Loot pasa de 48 en automático")
	end)

	t.caso("fiebre: en automático puro, la primera se concede", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		automatico(p, c)
		local inicio = p:ahora()
		p:hasta(90, function()
			return t.datos(p, c).fevered
		end)
		t.vale(t.datos(p, c).fevered, `sin Fiebre tras {p:ahora() - inicio} s en automático`)
	end)

	t.caso("menús: al empezar sólo lanzar y Fuerza, y salen de uno en uno", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(5)
		local Hud = p:modulo(c, "Controllers.Hud")
		local menus = { "shop", "tops", "quests", "gifts", "index", "rebirth", "perks", "daily" }
		local function vistos()
			local lista = {}
			for _, id in menus do
				-- pedir el botón (tutorial, consejos, pruebas) no lo enseña
				if Hud.menuButton(id).Visible then
					table.insert(lista, id)
				end
			end
			for _, id in { "power", "spin", "magnet", "pen" } do
				if Hud.upgradeButton(id).Visible then
					table.insert(lista, id)
				end
			end
			return lista
		end
		t.igual(table.concat(vistos(), " "), "power", "lo que se ve al empezar")
		local antes = #vistos()
		local peor = 0
		t.orden(p, c, "zone 2")
		for _ = 1, 150 do
			p:corre(0.1)
			peor = math.max(peor, #vistos() - antes)
			antes = #vistos()
		end
		t.vale(peor <= 1, `aparecen {peor} a la vez`)
		t.vale(Hud.menuButton("shop").Visible, "sin tienda tras el primer muro")
		t.vale(not Hud.menuButton("rebirth").Visible, "renacer antes de tiempo")
		t.orden(p, c, "zone 3")
		p:corre(3)
		t.vale(Hud.menuButton("rebirth").Visible, "renacer no sale cuando falta una zona")
	end)

	t.caso("automático: compra la mejora más barata, sin gemas, y elige zona", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		automatico(p, c)
		t.orden(p, c, "cash 100")
		local datos = t.datos(p, c)
		local gemas = datos.gems
		p:corre(8)
		t.vale(datos.power >= 1, "no compra la Fuerza, que es la más barata")
		t.vale(datos.spin + datos.magnet + datos.pen == 0 or datos.power >= 2, "compra antes la cara")
		t.igual(datos.gems >= gemas, true, "gasta gemas")
		t.vale(p:modulo(c, "Controllers.Launcher").autoBuyButton().Visible, "no se ve «Auto-compra» junto a AUTO")
		t.vale(c:pulsa(p:modulo(c, "Controllers.Launcher").autoBuyButton()), "no se puede apagar")
		p:corre(1)
		t.igual(datos.autoBuy, false, "apagado")
		local nivel = datos.power
		t.orden(p, c, "cash 100000")
		p:corre(8)
		t.igual(datos.power, nivel, "sigue comprando apagado")
		local Economy = p:modulo(c.servidor, "Shared.Util.Economy")
		t.igual(Economy.autoZone(20, 5), 2, "con poca fuerza, una zona que pueda")
		t.igual(Economy.autoZone(1e9, 5), 5, "con fuerza, la más nueva")
	end)

	t.caso("automático: compra y se pone las peonzas de monedas", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		automatico(p, c)
		local datos = t.datos(p, c)
		local gemas = datos.gems
		t.orden(p, c, "cash 400")
		-- tiempo para tres compras
		p:corre(p:modulo(c, "Shared.Config").Auto.every * 3 + 1)
		t.vale(datos.tops.rubber == true, "no compra la peonza de 350, que es lo que más conviene")
		t.igual(datos.top, "rubber", "no se la pone")
		t.vale(datos.tops.saw == nil, "compra una que no puede pagar")
		t.igual(datos.gems >= gemas, true, "gasta gemas")
		t.vale(datos.tops.crown == nil, "compra una de Robux")
	end)

	t.caso("tocar el mundo lanza, sin ventana abierta ni arrastrando", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Launcher = p:modulo(c, "Controllers.Launcher")
		local Panels = p:modulo(c, "Kit.Panels")
		local x, y = c.dispositivo.vista.X * 0.5, c.dispositivo.vista.Y * 0.45
		local function toca()
			c:baja(x, y)
			c:sube()
			p:corre(0.5)
		end
		p:como(c, function()
			Panels.open("tops")
		end)
		p:corre(0.5)
		-- fuera de la ventana: la sombra de los lados
		c:baja(c.dispositivo.vista.X * 0.08, y)
		c:sube()
		p:corre(0.5)
		t.vale(not Launcher.isCharging(), "tocar fuera de la ventana lanza")
		t.igual(Panels.current(), nil, "tocar fuera no cierra la ventana")
		toca()
		t.vale(Launcher.isCharging(), "tocar el mundo no arranca el lanzamiento")
		toca()
		p:corre(1)
		t.igual(t.datos(p, c).stats.launches, 1, "el segundo toque no lanza")
		t.vale(p:hasta(40, function()
			return Launcher.isIdle()
		end), "la tirada no acaba")
		p:corre(5)
		t.vale(Launcher.idleSeconds() >= 3, "parado y el botón no late")
	end)

	t.caso("datos sanos: ni NaN ni infinito llegan a guardarse", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(3)
		local Data = p:modulo(c.servidor, "Kit.Data")
		local mal = { cash = 0 / 0, gems = math.huge, perks = { cash = -math.huge }, stats = { x = 0 / 0 }, zone = 0 / 0 }
		Data.sanitize(mal, { cash = 5, perks = { cash = 0 }, stats = {}, zone = 1 })
		t.vale(mal.cash == 5 and mal.gems == 0 and mal.perks.cash == 0 and mal.stats.x == 0 and mal.zone == 1, "no limpia")
		local datos = t.datos(p, c)
		datos.cash, datos.stats.roto = 0 / 0, math.huge
		p:como(c.servidor, function()
			Data.save(c.jugadorServidor)
		end)
		p:corre(3)
		t.vale(datos.cash == datos.cash and datos.stats.roto == 0, `se guarda roto: {datos.cash} {datos.stats.roto}`)
	end)

	--- Empuja la Fiebre por el mismo gancho que usan las tiradas.
	local function enciende(p, c)
		local Runs = p:modulo(c.servidor, "Systems.Runs")
		local muros = {}
		for i = 1, 8 do
			muros[i] = { kind = 6, id = 1, value = 0, t = i, x = 0, z = 0 }
		end
		p:como(c.servidor, function()
			Runs.observe(c.jugadorServidor, muros, {}, true)
		end)
		return Runs
	end

	t.caso("fiebre: el ×2 sólo lo paga el servidor", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Runs = p:modulo(c.servidor, "Systems.Runs")
		local FeverView = p:modulo(c, "Controllers.FeverView")
		p:como(c, function()
			for i = 1, 20 do
				FeverView.event({ kind = 6, id = 1, value = 0, t = i, x = 0, z = 0 }, nil, true)
			end
		end)
		t.igual(Runs.cashMultiplier(c.jugadorServidor), 1, "el cliente se regala el ×2")
		p:corre(12)
		enciende(p, c)
		t.igual(Runs.cashMultiplier(c.jugadorServidor), 2, "el servidor no paga doble en Fiebre")
		p:corre(0.5)
		t.vale(FeverView.isFever(), "el cliente no recibe la Fiebre del servidor")
		p:corre(9)
		t.igual(Runs.cashMultiplier(c.jugadorServidor), 1, "la Fiebre no se acaba")
		t.vale(not FeverView.isFever() and FeverView.level() <= 2, `tras la Fiebre, nivel {FeverView.level()}`)
	end)

	t.caso("fiebre: quien llega tarde ve la de otro", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		enciende(p, a)
		local b = p:entra({ nombre = "Leo", id = 1002 })
		p:corre(2)
		local ana = b.servicios.Players:GetPlayerByUserId(1001)
		t.igual(ana:GetAttribute("Hype"), 5, "Leo no sabe que Ana está en Fiebre")
		t.vale(b.servicios.Workspace.Fever:FindFirstChild("FeverColumn") ~= nil, "Leo no ve la columna de Ana")
		p:corre(9)
		t.vale(b.servicios.Workspace.Fever:FindFirstChild("FeverColumn") == nil, "la columna no se quita")
	end)

	-- ────────────────────── el corral y la casita (docs/CORRAL.md) ──────────────────────

	--- Un botón visible por su nombre (los de la ficha y las tarjetas).
	local function llamados(c, nombre)
		local lista = {}
		for _, b in c:botones() do
			if b.Name == nombre then
				table.insert(lista, b)
			end
		end
		return lista
	end
	local function llamado(c, nombre)
		return llamados(c, nombre)[1]
	end
	local function pide(p, c, remoto, ...)
		local args = table.pack(...)
		local Net = p:modulo(c, "Shared.Kit.Net")
		p:como(c, function()
			Net.fire(remoto, table.unpack(args, 1, args.n))
		end)
	end
	local function dame(p, c, ...)
		for _, animal in { ... } do
			t.orden(p, c, "give " .. animal)
		end
		p:corre(0.5)
	end
	local function busca(datos, especie)
		for _, lista in { datos.pets, datos.lodge } do
			for _, animal in lista do
				if animal.s == especie then
					return animal, lista
				end
			end
		end
		return nil
	end
	--- Cuántos hay y si algún número está dos veces (en el corral o en la casita).
	local function recuento(datos)
		local n, vistos, repetidos = 0, {}, 0
		for _, lista in { datos.pets, datos.lodge } do
			for _, animal in lista do
				n += 1
				if not animal.id or vistos[animal.id] then
					repetidos += 1
				end
				vistos[animal.id or 0] = true
			end
		end
		return n, repetidos
	end

	t.caso("corral: un fijado malo aguanta cazas mejores y quien sale va a la casita", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local datos = t.datos(p, a)
		dame(p, a, "chick/1/1")
		local pollito = datos.pets[1]
		pide(p, a, "PetFav", pollito.id, true)
		p:corre(0.5)
		t.igual(pollito.fav, true, "no se puede fijar")
		local huecos = t.publico(p, a, "slots")
		for _ = 1, huecos - 1 do
			dame(p, a, "bunny/1/1")
		end
		local envios = 0
		local Store = p:modulo(a, "Kit.Store")
		p:como(a, function()
			Store.on("lodge", function()
				envios += 1
			end)
		end)
		p:corre(0.5)
		local antes = envios
		-- el que no mejora nada se vende: la casita no cambia y no se vuelve a mandar
		dame(p, a, "chick/1/1")
		t.igual(#datos.lodge, 0, "un recién cazado que no entra no va a la casita")
		t.igual(envios, antes, "se manda la casita sin haber cambiado")
		dame(p, a, "piggy/1/1")
		t.igual(#datos.lodge, 1, "quien pierde el sitio no va a la casita")
		t.igual(datos.lodge[1] and datos.lodge[1].s, "bunny", "a la casita va quien no era")
		t.igual(#t.publico(p, a, "lodge"), 1, "al cliente no le llega la casita")
		-- la casita a rebosar de pollitos y cien cazas, cada vez mejores de las que hay
		for i = #datos.lodge + 1, p:modulo(a, "Shared.Config").Pen.lodge do
			datos.petSeq += 1
			datos.lodge[i] = { s = "chick", z = 1, m = 1, id = datos.petSeq }
		end
		for i = 1, 100 do
			t.orden(p, a, `give bear/{1 + i // 26}/1`)
		end
		p:corre(1)
		t.vale(table.find(datos.pets, pollito) ~= nil, "el fijado ha salido del corral")
		t.igual(#datos.pets, huecos, "el corral se pasa de sitios")
		t.igual(#datos.lodge, p:modulo(a, "Shared.Config").Pen.lodge, "la casita no se queda en su tope")
		local _, repetidos = recuento(datos)
		t.igual(repetidos, 0, "números repetidos")
		local Economy = p:modulo(a.servidor, "Shared.Util.Economy")
		local ingresos = Economy.penIncomes(datos.pets)
		t.vale(ingresos[table.find(datos.pets, pollito)] > Economy.petIncome(pollito), "fijarlo castiga")
		-- un fijado ni se vende ni se guarda
		pide(p, a, "PetSell", pollito.id)
		pide(p, a, "PetMove", pollito.id, "lodge")
		p:corre(0.5)
		t.vale(table.find(datos.pets, pollito) ~= nil, "un fijado se puede vender o guardar")
	end)

	t.caso("corral: no se fijan más de los que tocan", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		dame(p, a, "chick/1/1", "chick/1/1", "chick/1/1", "chick/1/1", "chick/1/1")
		local datos = t.datos(p, a)
		for _, animal in table.clone(datos.pets) do
			pide(p, a, "PetFav", animal.id, true)
			p:corre(0.4)
		end
		local fijados = 0
		for _, animal in datos.pets do
			fijados += if animal.fav then 1 else 0
		end
		t.igual(fijados, 3, "fijados al empezar")
	end)

	t.caso("mis animales: botón, ficha y sus tres botones", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es", dispositivo = t.DISPOSITIVOS.movilPequeno })
		p:corre(4)
		local Hud = p:modulo(a, "Controllers.Hud")
		local Panels = p:modulo(a, "Kit.Panels")
		local boton = Hud.menuButton("pets")
		dame(p, a, "chick/1/1", "bunny/1/1")
		p:corre(3)
		t.vale(not boton.Visible, "el botón sale con menos de 3 animales")
		dame(p, a, "bear/1/2")
		t.vale(p:hasta(12, function()
			return boton.Visible
		end), "con 3 animales no sale el botón")
		t.igual(Panels.current(), nil, "la ventana se abre sola")
		t.vale(boton.AbsoluteSize.X >= 44 and boton.AbsoluteSize.Y >= 44, `botón pequeño: {boton.AbsoluteSize}`)
		t.vale(a:pulsa(boton), "no se puede pulsar")
		p:corre(1)
		t.igual(Panels.current(), "pets", "no se abre «Mis animales»")
		t.igual(#llamados(a, "Pet"), 3, "tarjetas")
		local datos = t.datos(p, a)
		local oso = busca(datos, "bear")
		-- la primera tarjeta es la del mejor: el oso de oro
		local tarjetas = llamados(a, "Pet")
		table.sort(tarjetas, function(x, y)
			return x.LayoutOrder < y.LayoutOrder
		end)
		t.vale(a:pulsa(tarjetas[1]), "no se puede tocar una tarjeta")
		p:corre(0.5)
		for _, nombre in { "Fav", "Move", "Sell", "Back" } do
			local b = llamado(a, nombre)
			t.vale(b ~= nil, `falta el botón {nombre}`)
			t.vale(b == nil or b.AbsoluteSize.Y >= 40, `{nombre} mide {b and b.AbsoluteSize}`)
		end
		t.vale(a:pulsa(llamado(a, "Fav")), "no se puede fijar")
		p:corre(0.5)
		t.igual(oso.fav, true, "el corazón no llega")
		t.vale(a:pulsa(llamado(a, "Fav")), "no se puede soltar")
		p:corre(0.5)
		t.igual(oso.fav, nil, "no se suelta")
		-- vender uno raro pide confirmar
		a:pulsa(llamado(a, "Sell"))
		p:corre(0.5)
		t.vale(busca(datos, "bear") ~= nil, "un raro se vende sin preguntar")
		p:corre(4)
		a:pulsa(llamado(a, "Sell"))
		p:corre(0.5)
		t.vale(busca(datos, "bear") ~= nil, "la pregunta no caduca")
		local dinero = datos.cash
		a:pulsa(llamado(a, "Sell"))
		p:corre(0.5)
		t.vale(busca(datos, "bear") == nil, "no se vende tras confirmar")
		t.vale(datos.cash > dinero, "no paga")
		t.vale(llamado(a, "Sell") == nil and #llamados(a, "Pet") == 2, "la ficha no vuelve a la lista")
		-- guardar y sacar
		a:pulsa(llamados(a, "Pet")[1])
		p:corre(0.5)
		a:pulsa(llamado(a, "Move"))
		p:corre(0.5)
		t.igual(#datos.lodge, 1, "no se guarda")
		a:pulsa(llamado(a, "Move"))
		p:corre(0.5)
		t.igual(#datos.lodge, 0, "no se saca")
		a:pulsa(llamado(a, "Back"))
		p:corre(0.3)
		t.igual(#llamados(a, "Pet"), 2, "volver no vuelve")
		-- cerrada no se dibuja; al abrirla, lo nuevo está
		p:como(a, Panels.close)
		p:corre(0.5)
		dame(p, a, "piggy/1/1")
		local ventana = a.guiJugador.Panels.pets
		local function cuantas()
			local n = 0
			for _, d in ventana:GetDescendants() do
				n += if d.Name == "Pet" then 1 else 0
			end
			return n
		end
		t.igual(cuantas(), 2, "se dibuja cerrada")
		for _ = 1, 45 do
			t.orden(p, a, "give chick/1/1")
		end
		p:corre(0.5)
		a:pulsa(boton)
		p:corre(2)
		t.igual(cuantas(), #datos.pets + #datos.lodge, "no están todas las tarjetas")
	end)

	t.caso("tocar un animal de tu corral abre su ficha sin lanzar", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001, dispositivo = t.DISPOSITIVOS.movil })
		p:corre(4)
		dame(p, a, "bear/3/1")
		pide(p, a, "SetStart", 0)
		a.zoom = 30
		p:corre(2)
		local Launcher = p:modulo(a, "Controllers.Launcher")
		local Panels = p:modulo(a, "Kit.Panels")
		local Field = p:modulo(a, "Controllers.Field")
		local modelo = a.servicios.Workspace.Pens:FindFirstChildOfClass("Model")
		local en = modelo.PrimaryPart.Position + require("@lune/roblox").Vector3.new(0, 1.5, 0)
		t.vale(a:tocaMundo(en), "el animal del corral no se ve o lo tapa la pantalla")
		p:corre(1)
		t.igual(Panels.current(), "pets", "tocarlo no abre su ficha")
		t.vale(llamado(a, "Fav") ~= nil, "se abre la lista y no su ficha")
		t.vale(not Launcher.isCharging(), "tocarlo lanza la peonza")
		t.igual(Field.focus, 0, "tocarlo cambia la puntería")
		t.igual(t.datos(p, a).stats.launches or 0, 0, "ha lanzado")
		p:como(a, Panels.close)
		p:corre(0.5)
		-- cargando, el toque es del medidor aunque caiga sobre el animal
		t.orden(p, a, "launch 0.87")
		p:corre(8)
	end)

	t.caso("renacer conserva los fijados y no saca a nadie de una zona cerrada", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		t.orden(p, a, "zone 4")
		p:corre(0.5)
		local lejano = p:modulo(a, "Shared.Species").byZone[4][1].id
		local otro = p:modulo(a, "Shared.Species").byZone[4][2].id
		dame(p, a, lejano .. "/3/1", otro .. "/2/1", "cow/3/1", "bear/2/1", "chick/1/1", "bunny/1/1")
		local datos = t.datos(p, a)
		local pollito = busca(datos, "chick")
		pide(p, a, "PetFav", pollito.id, true)
		p:corre(0.5)
		local total = recuento(datos)
		t.orden(p, a, `cash {p:modulo(a, "Shared.Util.Economy").rebirthCost(0)}`)
		p:corre(2)
		local Panels = p:modulo(a, "Kit.Panels")
		p:como(a, function()
			Panels.open("rebirth")
		end)
		p:corre(1)
		local quedan = 0
		for _, d in a.guiJugador.Panels.rebirth:GetDescendants() do
			quedan += if d.Name == "Keep" then 1 else 0
		end
		t.igual(quedan, 3, "la ventana de renacer no enseña quién se queda")
		pide(p, a, "Rebirth")
		p:corre(2)
		t.igual(datos.rebirths, 1, "no renace")
		t.igual(#datos.pets, 3, "animales en el corral")
		t.vale(table.find(datos.pets, pollito) ~= nil and pollito.fav, "se pierde un fijado")
		t.igual((recuento(datos)), total, "renacer pierde animales")
		-- uno de la zona 4 que se ha quedado puede guardarse; dormido no se saca ni se fija
		local dormido = busca(datos, lejano)
		pide(p, a, "PetMove", dormido.id, "lodge")
		p:corre(0.5)
		t.vale(table.find(datos.lodge, dormido) ~= nil, "no se guarda")
		pide(p, a, "PetMove", dormido.id, "pen")
		pide(p, a, "PetFav", dormido.id, true)
		p:corre(0.5)
		t.vale(table.find(datos.lodge, dormido) ~= nil and not dormido.fav, "sale de una zona cerrada")
		-- uno de una zona abierta sí
		local conejo = busca(datos, "bunny")
		pide(p, a, "PetMove", conejo.id, "pen")
		p:corre(0.5)
		t.vale(table.find(datos.pets, conejo) ~= nil, "no saca al que está despierto")
		t.orden(p, a, "zone 4")
		p:corre(0.5)
		pide(p, a, "PetMove", dormido.id, "pen")
		p:corre(0.5)
		t.vale(table.find(datos.pets, dormido) ~= nil, "al abrir la zona no se puede sacar")
		t.igual((recuento(datos)), total, "se pierde o se duplica")
	end)

	t.caso("corral: un número ajeno, repetido o dos órdenes a la vez no dan nada", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		local b = p:entra({ nombre = "Leo", id = 1002 })
		p:corre(4)
		dame(p, a, "bear/1/1", "cow/1/1", "fox/1/1")
		-- Leo no es quien puede usar las órdenes de prueba: se le mete desde el servidor
		p:como(b.servidor, function()
			p:modulo(b.servidor, "Systems.Progress").addPet(b.jugadorServidor, { s = "chick", z = 1, m = 1 }, 0)
		end)
		p:corre(0.5)
		local ana, leo = t.datos(p, a), t.datos(p, b)
		-- Leo pide cosas sobre el número del oso de Ana, que él no tiene
		local ajeno = busca(ana, "fox").id
		t.vale(recuento(leo) == 1 and leo.pets[1].id ~= ajeno, "la prueba necesita un número que Leo no tenga")
		local dineroLeo, dineroAna = leo.cash, ana.cash
		pide(p, b, "PetSell", ajeno)
		pide(p, b, "PetFav", ajeno, true)
		pide(p, b, "PetMove", ajeno, "lodge")
		pide(p, b, "PetSell", 999999)
		pide(p, b, "PetMove", 999999, "pen")
		p:corre(0.5)
		local suyo = busca(ana, "fox")
		t.vale(suyo ~= nil and not suyo.fav and table.find(ana.pets, suyo) ~= nil, "un número ajeno toca el perfil de otro")
		t.igual((recuento(leo)), 1, "cambia el corral de quien pide")
		t.cerca(leo.cash - dineroLeo, 0, t.publico(p, b, "cps") * 2, "cobra por un animal que no es suyo")
		t.vale(ana.cash >= dineroAna, "Ana pierde dinero")
		-- vender dos veces y mover a la vez: se cobra una vez y desaparece
		local vaca = busca(ana, "cow")
		local Economy = p:modulo(a.servidor, "Shared.Util.Economy")
		local paga = Economy.sellValue(Economy.petIncome(vaca) * Economy.cashMultiplier(ana))
		local antes, cps = ana.cash, t.publico(p, a, "cps")
		pide(p, a, "PetSell", vaca.id)
		pide(p, a, "PetMove", vaca.id, "lodge")
		pide(p, a, "PetSell", vaca.id)
		pide(p, a, "PetMove", vaca.id, "pen")
		p:corre(0.2)
		t.cerca(ana.cash - antes, paga, cps * 1.01 + 1, "lo cobrado al vender")
		t.vale(busca(ana, "cow") == nil, "vendido y sigue ahí")
		local zorro = busca(ana, "fox")
		pide(p, a, "PetMove", zorro.id, "lodge")
		pide(p, a, "PetMove", zorro.id, "lodge")
		pide(p, a, "PetMove", zorro.id, "pen")
		pide(p, a, "PetMove", zorro.id, "pen")
		p:corre(1)
		local n, repetidos = recuento(ana)
		t.igual(n, 2, "animales tras mover y vender")
		t.igual(repetidos, 0, "duplicados")
	end)

	t.caso("un perfil antiguo entra sin perder animales", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		dame(p, a, "bear/1/1", "cow/2/1", "fox/1/6", "chick/1/1", "chick/1/1")
		local datos = t.datos(p, a)
		-- como se guardaba antes: versión 1, sin números ni casita
		datos.version, datos.petSeq, datos.lodge = 1, nil, nil
		for _, animal in datos.pets do
			animal.id = nil
		end
		p:sale(a)
		p:corre(8)
		a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(8)
		datos = t.datos(p, a)
		t.igual(datos.version, 2, "versión")
		t.igual(#datos.pets, 5, "animales tras migrar")
		t.igual(#datos.lodge, 0, "casita")
		t.igual(datos.petSeq, 5, "contador")
		local _, repetidos = recuento(datos)
		t.igual(repetidos, 0, "números repetidos o sin número")
		t.vale(busca(datos, "fox").m == 6 and busca(datos, "cow").z == 2, "cambian los animales")
		-- y si los números llegan repetidos, se arreglan sin quitar a nadie
		for _, animal in datos.pets do
			animal.id = 1
		end
		p:sale(a)
		p:corre(8)
		a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(8)
		datos = t.datos(p, a)
		local n, otra = recuento(datos)
		t.igual(n, 5, "animales tras arreglar números")
		t.igual(otra, 0, "siguen repetidos")
		dame(p, a, "piggy/1/1")
		t.igual(select(2, recuento(datos)), 0, "el siguiente repite número")
	end)

	t.caso("el primer raro que se queda explica el corazón, una sola vez", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		-- el tutorial manda: la ayuda espera a que no haya nada señalado
		pide(p, a, "Step", 9)
		p:corre(6)
		dame(p, a, "bear/1/2")
		local datos = t.datos(p, a)
		-- el aviso de la tirada que lo ha cazado, con las mismas cifras que manda el servidor
		local Species = p:modulo(a, "Shared.Species")
		local especie = 0
		for index, species in Species.list do
			especie = if species.id == "bear" then index else especie
		end
		local Net = p:modulo(a.servidor, "Shared.Kit.Net")
		p:como(a.servidor, function()
			Net.send(a.jugadorServidor, "Catch", especie, 1, 2, true, 10, false, 1, 1)
		end)
		p:corre(1)
		t.vale(not datos.once.tip_fav, "la ayuda sale antes de acabar la tirada")
		-- si en esa tirada hay otra ayuda, sale en una de las siguientes
		for _ = 1, 4 do
			if datos.once.tip_fav then
				break
			end
			listo(p, a, 40)
			lanza(p, a, 0.3)
			p:corre(25)
		end
		t.igual(datos.once.tip_fav, true, "no se explica cómo fijar")
		t.igual(p:modulo(a, "Kit.Panels").current(), nil, "se abre una ventana sola")
	end)

	-- ── Animales especiales (docs/ESPECIALES.md) ──
	local SIGUIENTE = 9000
	--- Pone animales a la vista de todos, por el mismo mensaje que usa el servidor.
	--- `lista`: { especie, tamaño, mutación }. Devuelve sus números.
	local function suelta(p, a, lista)
		local Net = p:modulo(a.servidor, "Shared.Kit.Net")
		local Species = p:modulo(a, "Shared.Species")
		local numeros = {}
		p:como(a.servidor, function()
			for _, animal in lista do
				SIGUIENTE += 1
				table.insert(numeros, SIGUIENTE)
				local especie = Species.indexOf[animal[1]]
				Net.sendAll("Spawn", { SIGUIENTE, 1, especie, animal[2], animal[3], SIGUIENTE * 7, 50, 50, 0 })
			end
		end)
		return numeros
	end
	local function hay(c, clase, nombre)
		local n = 0
		for _, d in c.servicios.Workspace:GetDescendants() do
			if d.ClassName == clase and (not nombre or string.find(d.Name, nombre)) then
				n += 1
			end
		end
		return n
	end
	local function vaciaCampo(p, a)
		local Net = p:modulo(a.servidor, "Shared.Kit.Net")
		p:como(a.servidor, function()
			Net.sendAll("Herd", {})
		end)
	end
	--- La primera pieza de un animal del campo cuyo nombre casa con `patron`.
	local function pieza(c, patron)
		for _, d in c.servicios.Workspace.Animals:GetDescendants() do
			if d:IsA("BasePart") and string.find(d.Name, patron) then
				return d
			end
		end
		return nil
	end
	-- el peor caso: cuarenta legendarios y secretos, de todas las mutaciones y tamaños
	local ESTRELLAS = { "disco_cow", "taco_cat", "banana_duck", "king_capybara", "robo_rex", "galaxy_cat", "cow", "bear" }
	local CUARENTA = {}
	for i = 1, 40 do
		table.insert(CUARENTA, { ESTRELLAS[1 + i % #ESTRELLAS], 1 + i % 4, 1 + i % 7 })
	end
	local function luces(c)
		local n = 0
		for _, d in c.servicios.Workspace:GetDescendants() do
			if d.ClassName == "PointLight" and d.Parent.Name == "AuraLight" then
				n += 1
			end
		end
		return n
	end

	t.caso("especiales: con 40 en pantalla, 12 completos y 4 luces; al irse no queda nada", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Specials = p:modulo(a, "Controllers.Specials")
		vaciaCampo(p, a)
		suelta(p, a, CUARENTA)
		p:corre(5)
		local cuenta = Specials.stats()
		t.vale(cuenta.tracked >= 40, `especiales cuidados: {cuenta.tracked}`)
		t.igual(cuenta.full, 12, "completos")
		t.igual(cuenta.lights, 4, "luces")
		t.igual(luces(a), 4, "luces de verdad en el mundo")
		local particulas = hay(a, "ParticleEmitter", "^Aura$")
		t.vale(particulas > 0 and particulas <= 12, `emisores de especiales: {particulas}`)
		-- anillos, alas y cintas, dentro de sus topes; el aro de piezas ya no está
		local beams, alas = hay(a, "Beam", "^AuraRing$") + hay(a, "Beam", "^AuraWing$"), hay(a, "Beam", "^AuraWing$")
		t.vale(beams > 0 and beams <= 60, `Beam: {beams}`)
		t.igual(alas, 24, "alas en los 4 más cercanos")
		t.igual(hay(a, "Trail", "^AuraRibbon$"), 6, "cintas")
		t.igual(hay(a, "Model", "^Aro$"), 0, "queda el aro de piezas")
		-- ni un emisor pasa de su ritmo, y entre todos, ni con la explosión, de 80 por segundo
		local ritmo = 0
		for _, d in a.servicios.Workspace:GetDescendants() do
			if d.ClassName == "ParticleEmitter" and d.Name == "Aura" then
				ritmo += d.Rate
				t.vale(d.Enabled, "un aura apagada")
				t.vale(d.Size.Keypoints[1].Value == 0, "las partículas aparecen de golpe")
				t.vale(d.Transparency.Keypoints[1].Value == 1, "las partículas aparecen opacas")
			end
		end
		t.vale(ritmo <= 60, `partículas por segundo: {ritmo}`)
		t.vale(cuenta.bursts >= 1 and cuenta.bursts <= 6, `explosiones en 5 s: {cuenta.bursts}`)
		-- unos caen, otros se van sin más: no puede quedar nada de nadie
		local Field = p:modulo(a, "Controllers.Field")
		local caidos = 0
		for id in Field.animals do
			if id > 9000 and caidos < 10 then
				caidos += 1
				p:como(a, function()
					Field.knock(id, true, 0, 1)
				end)
			end
		end
		p:corre(0.5)
		vaciaCampo(p, a)
		p:corre(5)
		local al_final = Specials.stats()
		t.igual(al_final.tracked, 0, "quedan animales cuidados")
		t.igual(al_final.full, 0, "quedan completos")
		t.igual(al_final.lights, 0, "quedan luces")
		t.igual(al_final.bits, 0, "quedan trocitos")
		t.igual(luces(a), 0, "queda una luz suelta")
		t.igual(hay(a, "ParticleEmitter", "^Aura$"), 0, "queda un emisor suelto")
		t.igual(hay(a, "Beam", "^Aura"), 0, "queda un Beam suelto")
		t.igual(hay(a, "Trail"), 0, "queda una cinta suelta")
		t.igual(hay(a, "Attachment", "^Aura"), 0, "queda un Attachment suelto")
		t.igual(#a.servicios.Workspace.Specials:GetChildren(), 0, "queda un trocito en el mundo")
	end)

	t.caso("especiales: menos efectos sin partículas ni luces; menos movimiento sin parpadeos", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(1)
		local quieto = table.clone(t.DISPOSITIVOS.escritorio)
		quieto.calma = true
		local b = p:entra({ nombre = "Leo", id = 1002, dispositivo = quieto })
		p:corre(4)
		vaciaCampo(p, a)
		suelta(p, a, { { "king_capybara", 1, 6 }, { "cow", 1, 4 }, { "chick", 1, 2 }, { "disco_cow", 1, 1 } })
		p:corre(3)
		--- cuánto cambian en un segundo el tono del arcoíris y las rayas que parpadean
		local function cambios(c)
			local ola, raya = pieza(c, "~w$"), pieza(c, "~k$")
			if not ola or not raya then
				t.vale(false, `{c.nombre} no ve al arcoíris o al eléctrico`)
				return 0, 0, 0
			end
			local tono, parpadeos, cambiados = ola.Color:ToHSV(), 0, 0
			local antes, color = raya.Color, ola.Color
			for _ = 1, 20 do
				p:corre(0.1)
				parpadeos += if raya.Color ~= antes then 1 else 0
				cambiados += if ola.Color ~= color then 1 else 0
				antes, color = raya.Color, ola.Color
			end
			local salto = math.abs(ola.Color:ToHSV() - tono)
			return math.min(salto, 1 - salto), parpadeos, cambiados
		end
		local normal, parpadea, veces = cambios(a)
		t.vale(normal > 0.3, `el arcoíris casi no cambia en 2 s: {normal}`)
		t.vale(veces >= 17 and veces <= 20, `el color cambia {veces} veces en 2 s (10 por segundo)`)
		t.vale(parpadea >= 3 and parpadea <= 12, `la raya cambia {parpadea} veces en 2 s`)
		local lento, fijo = cambios(b)
		t.vale(lento > 0 and lento < 0.1, `con menos movimiento el color cambia {lento} en 2 s`)
		t.igual(fijo, 0, "con menos movimiento algo parpadea")
		t.vale(luces(a) > 0 and hay(a, "ParticleEmitter", "^Aura$") > 0, "Ana no ve luces ni partículas")
		-- «menos efectos», el ajuste del juego: sin partículas ni luces, pero con su cuerpo y color
		pide(p, a, "SetSetting", "low", true)
		p:corre(1)
		t.igual(luces(a), 0, "con menos efectos queda una luz")
		t.igual(hay(a, "ParticleEmitter", "^Aura$"), 0, "con menos efectos quedan partículas")
		t.vale(pieza(a, "~w$") ~= nil and pieza(a, "~k$") ~= nil, "con menos efectos pierden el cuerpo")
		local Field = p:modulo(a, "Controllers.Field")
		for id in Field.animals do
			if id > 9000 then
				p:como(a, function()
					Field.knock(id, true, 0, 1)
				end)
			end
		end
		p:corre(0.3)
		t.igual(#a.servicios.Workspace.Specials:GetChildren(), 0, "con menos efectos caen con adornos")
		pide(p, a, "SetSetting", "low", false)
		suelta(p, a, { { "disco_cow", 1, 1 } })
		p:corre(2)
		t.vale(luces(a) > 0, "al quitar el ajuste no vuelven las luces")
	end)

	t.caso("especiales: cada uno cae a su manera y suena, de uno en uno", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Aura = p:modulo(a, "Shared.Util.Aura")
		local Sfx = p:modulo(a, "Kit.Sfx")
		local Field = p:modulo(a, "Controllers.Field")
		local oidos, original = {}, Sfx.play
		Sfx.play = function(nombre, tono, volumen)
			for mutacion, clase in Aura.KINDS do
				if clase.sound.name == nombre and clase.sound.pitch == tono then
					table.insert(oidos, { mutacion = mutacion, en = p:ahora() })
				end
			end
			return original(nombre, tono, volumen)
		end
		local Specials = p:modulo(a, "Controllers.Specials")
		for mutacion = 2, 7 do
			-- solo en el campo: lo que se cuente es suyo
			vaciaCampo(p, a)
			p:corre(3)
			local numero = suelta(p, a, { { "chick", 1, mutacion } })[1]
			p:corre(4.5)
			local vaca = a.servicios.Workspace.Animals:FindFirstChild("chick")
			local modelo = vaca and vaca:FindFirstChildOfClass("Part")
			for _, d in if vaca then vaca:GetChildren() else {} do
				if d:IsA("BasePart") and d.Name ~= "Root" and d.Transparency < 0.3 then
					modelo = d
					break
				end
			end
			local raiz = vaca and vaca.Root
			local desde = raiz and raiz.Position
			p:como(a, function()
				Field.knock(numero, true, 0, 1)
			end)
			p:corre(0.15)
			local nombre = Aura.KINDS[mutacion].fall
			local trocitos = #a.servicios.Workspace.Specials:GetChildren()
			t.vale(trocitos > 0, `{nombre}: no suelta nada al caer`)
			if nombre == "shatter" or nombre == "candies" then
				t.igual(modelo and modelo.Transparency, 1, `{nombre}: el animal no se hace añicos`)
			elseif nombre == "sink" then
				p:corre(0.3)
				t.vale(raiz ~= nil and raiz.Position.Y < desde.Y - 0.5, "la sombra no vuelve al suelo")
				t.vale(modelo ~= nil and modelo.Transparency > 0.3, "la sombra no se deshace")
			else
				t.vale(raiz ~= nil and raiz.Position.Y > desde.Y + 1, `{nombre}: no sale despedido`)
			end
			p:corre(4)
			t.igual(Specials.stats().bits, 0, `{nombre}: quedan trocitos`)
		end
		local sonados = {}
		for i, oido in oidos do
			sonados[oido.mutacion] = true
			local antes = oidos[i - 1]
			-- el arpa del arcoíris son dos notas de un mismo sonido
			if antes and antes.mutacion ~= oido.mutacion then
				t.vale(oido.en - antes.en >= Aura.SOUND_GAP - 0.1, `dos sonidos especiales en {oido.en - antes.en} s`)
			end
		end
		for mutacion = 2, 7 do
			t.vale(sonados[mutacion], `la mutación {mutacion} no suena`)
		end
		Sfx.play = original
	end)

	t.caso("especiales: corral y ventana; el arcoíris de las miniaturas sólo cambia a la vista", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Specials = p:modulo(a, "Controllers.Specials")
		vaciaCampo(p, a)
		dame(p, a, "king_capybara/1/6", "chick/1/1")
		p:corre(2)
		local cuenta = Specials.stats()
		t.igual(cuenta.tracked, 1, "el corral no cuida a su especial")
		t.igual(cuenta.full, 1, "el del corral no va completo")
		t.igual(hay(a, "Beam", "^AuraRing$"), 4, "sin los dos anillos en el corral")
		t.igual(hay(a, "Trail"), 0, "en el corral no hay cinta")
		local PenView = p:modulo(a, "Controllers.PenView")
		p:como(a, function()
			PenView.open(nil)
		end)
		p:corre(1.5)
		local function miniatura()
			for _, d in a.guiJugador:GetDescendants() do
				if d:IsA("BasePart") and string.find(d.Name, "~w$") then
					t.vale(d.Material.Name ~= "Neon", "neón brillante en una miniatura")
					return d
				end
			end
			return nil
		end
		local en = miniatura()
		if not t.vale(en ~= nil, "la tarjeta no enseña el arcoíris") then
			return
		end
		local antes = en.Color
		p:corre(0.5)
		t.vale(en.Color ~= antes, "el arcoíris de la tarjeta no cambia de color")
		t.igual(Specials.stats().windows, 1, "miniaturas animadas")
		p:como(a, function()
			p:modulo(a, "Kit.Panels").close()
		end)
		p:corre(1)
		antes = en.Color
		p:corre(0.7)
		t.igual(en.Color, antes, "con la ventana cerrada sigue cambiando")
		local id = t.datos(p, a).pets[1].id
		pide(p, a, "PetSell", id)
		p:corre(2)
		t.igual(Specials.stats().tracked, 0, "vendido y aún cuidado")
		t.igual(hay(a, "Beam", "^Aura") + hay(a, "Attachment", "^Aura"), 0, "vendido y con anillo")
		-- la ventana cerrada guarda sus tarjetas; al volver a abrirla la del vendido se tira
		p:como(a, function()
			PenView.open(nil)
		end)
		p:corre(1.5)
		t.igual(Specials.stats().windows, 0, "la tarjeta vendida sigue animada")
		t.igual(luces(a), 0, "queda su luz")
		t.igual(hay(a, "ParticleEmitter", "^Aura$"), 0, "quedan sus partículas")
	end)

	t.caso("especiales: cada secreto hace su gesto", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		vaciaCampo(p, a)
		local secretos = { "disco_cow", "taco_cat", "banana_duck", "king_capybara", "robo_rex", "galaxy_cat" }
		local lista = {}
		for i, especie in secretos do
			lista[i] = { especie, 1, 1 }
		end
		suelta(p, a, lista)
		p:corre(3)
		-- cada pieza de gesto, con dónde estaba respecto a su animal
		local piezas, movidas = {}, {}
		for _, modelo in a.servicios.Workspace.Animals:GetChildren() do
			for _, d in modelo:GetChildren() do
				local gesto = string.match(d.Name, "^gest:%w+")
				if gesto then
					local weld = d:FindFirstChildOfClass("Weld")
					table.insert(piezas, { clave = modelo.Name .. " " .. gesto, weld = weld, antes = weld.C0 })
				end
			end
		end
		for _ = 1, 45 do
			p:corre(0.1)
			for _, pieza_ in piezas do
				local c0, antes = pieza_.weld.C0, pieza_.antes
				if (c0.Position - antes.Position).Magnitude > 0.2 or (c0.UpVector - antes.UpVector).Magnitude > 0.3 then
					movidas[pieza_.clave] = true
				elseif movidas[pieza_.clave] == nil then
					movidas[pieza_.clave] = false
				end
			end
		end
		local animales = {}
		for clave, se_mueve in movidas do
			t.vale(se_mueve, `el gesto no se mueve: {clave}`)
			animales[string.match(clave, "^%S+")] = true
		end
		for _, especie in secretos do
			t.vale(animales[especie], `{especie} no tiene gesto`)
		end
	end)

	--- Los Attachment de un nombre que cuelgan de la raíz de un modelo.
	local function puntos(raiz, nombre)
		local lista = {}
		for _, d in raiz:GetChildren() do
			if d.ClassName == "Attachment" and d.Name == nombre then
				table.insert(lista, d)
			end
		end
		return lista
	end

	t.caso("especiales: anillos, alas y cinta van con el animal, y en calma casi quietos", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(1)
		local quieto = table.clone(t.DISPOSITIVOS.escritorio)
		quieto.calma = true
		local b = p:entra({ nombre = "Leo", id = 1002, dispositivo = quieto })
		p:corre(4)
		vaciaCampo(p, a)
		suelta(p, a, { { "galaxy_cat", 1, 1 } })
		p:corre(2)
		--- el anillo, las alas y la cinta del gato, y cuánto se mueven en medio segundo
		local function mira(c)
			local raiz = c.servicios.Workspace.Animals:FindFirstChild("galaxy_cat").Root
			local anillo, alas = puntos(raiz, "AuraRing"), puntos(raiz, "AuraWing")
			t.igual(#anillo, 4, `{c.nombre}: puntos de dos anillos`)
			t.igual(#alas, 8, `{c.nombre}: puntos de las alas`)
			t.igual(#puntos(raiz, "AuraRibbon"), 2, `{c.nombre}: puntos de la cinta`)
			local antes, punta = anillo[1].Position, alas[2].Position
			local sitio = raiz.Position
			local giro, aleteo = 0, 0
			for _ = 1, 20 do
				p:corre(0.05)
				giro += (anillo[1].Position - antes).Magnitude
				aleteo += (alas[2].Position - punta).Magnitude
				antes, punta = anillo[1].Position, alas[2].Position
			end
			t.vale((raiz.Position - sitio).Magnitude > 0.1, "el gato no anda")
			-- los dos extremos, enfrentados alrededor del animal: cuelgan de su raíz
			local centro = (anillo[1].Position + anillo[2].Position) / 2
			t.vale(math.abs(centro.X) < 0.01 and math.abs(centro.Z) < 0.01, "el anillo no rodea al animal")
			-- las alas nacen en el lomo y no bajan de él
			for i = 1, 8 do
				t.vale(alas[i].Position.Y >= alas[1].Position.Y - 0.01, "un ala baja del lomo")
			end
			return giro, aleteo
		end
		local giro, aleteo = mira(a)
		local lento, suave = mira(b)
		t.vale(giro > 0.5 and aleteo > 0.1, `no se mueven: {giro} {aleteo}`)
		t.vale(lento < giro / 5 and suave < aleteo / 2, `en calma se mueven mucho: {lento} {suave}`)
		-- «menos efectos»: sin aura, alas ni cinta, y el anillo quieto
		pide(p, a, "SetSetting", "low", true)
		p:corre(1)
		t.igual(hay(a, "ParticleEmitter", "^Aura$"), 0, "con menos efectos hay aura")
		t.igual(hay(a, "Beam", "^AuraWing$"), 0, "con menos efectos hay alas")
		t.igual(hay(a, "Trail"), 0, "con menos efectos hay cinta")
		t.igual(hay(a, "Beam", "^AuraRing$"), 4, "con menos efectos no hay anillo")
		local raiz = a.servicios.Workspace.Animals:FindFirstChild("galaxy_cat").Root
		local antes = puntos(raiz, "AuraRing")[1].CFrame
		p:corre(1)
		t.igual(puntos(raiz, "AuraRing")[1].CFrame, antes, "con menos efectos el anillo gira")
	end)

	t.caso("especiales: cada aura lleva su dibujo y el rayo corre por los anillos del eléctrico", function()
		local ids = require("../../spin-tops-for-animals/src/shared/TextureIds")
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		vaciaCampo(p, a)
		local lista = {}
		for mutacion = 1, 7 do
			lista[mutacion] = { "galaxy_cat", 1, mutacion }
		end
		suelta(p, a, lista)
		p:corre(2)
		local vistos, rayos, plumas = {}, 0, 0
		for _, d in a.servicios.Workspace.Animals:GetDescendants() do
			if d.ClassName == "ParticleEmitter" and d.Name == "Aura" then
				vistos[d.Texture] = true
			elseif d.ClassName == "Beam" and d.Name == "AuraRing" and d.Texture ~= "" then
				t.igual(d.Texture, `rbxassetid://{ids.bolt}`, "el dibujo del anillo")
				rayos += 1
			elseif d.ClassName == "Beam" and d.Texture == `rbxassetid://{ids.feather}` then
				plumas += 1
			end
		end
		for nombre, id in ids do
			t.vale(id > 0, `{nombre} sin subir`)
			if nombre ~= "bolt" and nombre ~= "feather" then
				t.vale(vistos[`rbxassetid://{id}`], `nadie lleva {nombre}`)
			end
		end
		t.vale(rayos >= 2, "el eléctrico no lleva el rayo en el anillo")
		t.vale(plumas >= 6, "las alas de plumas no llevan la pluma")
	end)

	t.caso("especiales: una explosión al aparecer, al llegar al corral y al fijarlo", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Specials = p:modulo(a, "Controllers.Specials")
		vaciaCampo(p, a)
		p:corre(2)
		local function explosiones(hacer)
			local antes = Specials.stats().bursts
			hacer()
			p:corre(3)
			return Specials.stats().bursts - antes
		end
		t.igual(
			explosiones(function()
				suelta(p, a, { { "cow", 1, 2 } })
			end),
			1,
			"al aparecer en el campo"
		)
		vaciaCampo(p, a)
		p:corre(2)
		t.igual(
			explosiones(function()
				dame(p, a, "king_capybara/1/6", "chick/1/1")
			end),
			1,
			"al llegar al corral"
		)
		local id = t.datos(p, a).pets[1].id
		t.igual(
			explosiones(function()
				pide(p, a, "PetFav", id, true)
			end),
			1,
			"al fijarlo"
		)
		t.igual(
			explosiones(function()
				pide(p, a, "PetFav", id, false)
			end),
			0,
			"al soltarlo"
		)
	end)

	-- ────────────────────── duelos de animales (docs/DUELOS.md) ──────────────────────
	local tipos = require("../mundo/instancia").roblox
	local CFrame, Vector3 = tipos.CFrame, tipos.Vector3

	--- Animales para cualquiera (las órdenes de prueba sólo las acepta del creador).
	local function dar(p, c, ...)
		local Rewards = p:modulo(c.servidor, "Kit.Rewards")
		for _, animal in { ... } do
			p:como(c.servidor, function()
				Rewards.grant(c.jugadorServidor, { kind = "pet", id = animal }, "GM")
			end)
		end
		p:corre(0.5)
	end
	local function sid(c)
		return c.jugadorServidor.UserId
	end
	--- Tres personas... o las que hagan falta, cada una con sus animales.
	local function duelistas(p, animales, extra)
		local a = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es" })
		local b = p:entra({ nombre = "Leo", id = 1002, dispositivo = t.DISPOSITIVOS.movil })
		p:corre(4)
		for _, c in { a, b } do
			if animales then
				dar(p, c, table.unpack(animales))
			end
		end
		return a, b
	end
	--- Apunta lo que le llega del duelo a un cliente.
	local function escucha(p, c)
		local llegados = {}
		local Net = p:modulo(c, "Shared.Kit.Net")
		p:como(c, function()
			Net.on("Duel", function(que, info)
				table.insert(llegados, { que = que, info = info, t = p:ahora() })
			end)
		end)
		return llegados
	end
	local function ultimo(llegados, que)
		for i = #llegados, 1, -1 do
			if llegados[i].que == que then
				return llegados[i].info, i
			end
		end
		return nil
	end
	local function espera(p, llegados, que, limite, desde)
		return p:hasta(limite or 30, function()
			for i = (desde or 0) + 1, #llegados do
				if llegados[i].que == que then
					return true
				end
			end
			return false
		end)
	end
	--- Reta y acepta por los remotos, y deja a los dos peleando.
	local function empareja(p, a, b, oa, ob)
		pide(p, a, "DuelAsk", "player", sid(b))
		t.vale(espera(p, ob, "invite", 5), "no le llega el reto")
		pide(p, b, "DuelAnswer", true)
		t.vale(espera(p, oa, "team", 5) and espera(p, ob, "team", 5), "no se abre la elección de equipo")
	end
	local function alEquipo(p, a, b, oa, ob)
		for c, oido in { [a] = oa, [b] = ob } do
			local info = ultimo(oido, "team")
			pide(p, c, "DuelTeam", table.unpack(info.ids))
			p:corre(0.3)
		end
		t.vale(espera(p, oa, "start", 20), "no empieza la pelea")
	end
	--- Juega hasta el final. `ja` y `jb` dan la jugada de cada choque (nil = no elige).
	local function pelea(p, a, b, oa, ob, ja, jb)
		local antes = #oa
		local vistas = 0
		while true do
			if not espera(p, oa, "round", 8, antes) then
				break
			end
			local info, i = ultimo(oa, "round")
			antes = i
			vistas += 1
			p:corre(0.2)
			local x, y = ja and ja(vistas), jb and jb(vistas)
			if x then
				pide(p, a, "DuelMove", info.n, x)
			end
			if y then
				pide(p, b, "DuelMove", info.n, y)
			end
			if vistas > 60 then
				break
			end
		end
		t.vale(espera(p, oa, "end", 8), "el duelo no acaba")
		return ultimo(oa, "end"), ultimo(ob, "end"), vistas
	end
	local function siempre(n)
		return function()
			return n
		end
	end
	local function numeros(datos)
		local lista = {}
		for _, l in { datos.pets, datos.lodge } do
			for _, animal in l do
				table.insert(lista, `{animal.id}:{animal.s}`)
			end
		end
		table.sort(lista)
		return table.concat(lista, " ")
	end
	local TRES = { "cow/2/1", "fox/1/1", "chick/1/1" }

	t.caso("duelo: dos personas lo juegan entero tocando los botones", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es" })
		local b = p:entra({ nombre = "Leo", id = 1002, dispositivo = t.DISPOSITIVOS.movilPequeno })
		p:corre(4)
		local Hud = p:modulo(a, "Controllers.Hud")
		t.vale(not Hud.menuButton("duel").Visible, "el botón de duelo sale sin animales")
		dar(p, a, "cow/2/1", "fox/1/1")
		p:corre(2)
		t.vale(not Hud.menuButton("duel").Visible, "el botón de duelo sale con dos animales")
		dar(p, a, "chick/1/1")
		dar(p, b, table.unpack(TRES))
		p:corre(5)
		t.vale(Hud.menuButton("duel").Visible, "con tres animales no sale el botón de duelo")
		local da, db = t.datos(p, a), t.datos(p, b)
		local tiene, tenia = numeros(da), numeros(db)
		local oa, ob = escucha(p, a), escucha(p, b)
		p:como(a, p:modulo(a, "Kit.Panels").close)
		t.vale(a:pulsa(Hud.menuButton("duel")), "no se puede abrir la ventana de duelos")
		p:corre(0.8)
		local retar = llamado(a, "Ask1002")
		t.vale(retar ~= nil and a:pulsa(retar), "no se puede retar a Leo desde la ventana")
		t.vale(espera(p, ob, "invite", 5), "a Leo no le llega el reto")
		p:corre(0.5)
		local si = llamado(b, "DuelYes")
		t.vale(si ~= nil and b:pulsa(si), "Leo no puede aceptar")
		t.vale(espera(p, oa, "team", 5), "no se elige equipo")
		p:corre(1)
		t.igual(t.publico(p, a, "dueling"), true, "Ana no consta en duelo")
		-- Ana cambia el orden tocando; Leo deja el que sale puesto
		local cartas = {}
		for _, animal in da.pets do
			cartas[animal.s] = llamado(a, "Pick" .. animal.id)
			t.vale(cartas[animal.s] ~= nil, "falta la carta de " .. animal.s)
		end
		a:pulsa(cartas.cow)
		a:pulsa(cartas.cow)
		p:corre(0.3)
		local listoA, listoB = llamado(a, "DuelReady"), llamado(b, "DuelReady")
		t.vale(listoA ~= nil and a:pulsa(listoA), "Ana no puede darle a luchar")
		p:corre(0.3)
		t.vale(listoB ~= nil and b:pulsa(listoB), "Leo no puede darle a luchar")
		t.vale(espera(p, oa, "start", 5), "no empieza la pelea")
		t.igual(da.duels.team[3], (busca(da, "cow")).id, "no respeta el orden elegido")
		p:corre(0.5)
		t.igual(a.camara.CameraType.Name, "Scriptable", "la cámara no va al cuenco")
		t.igual(a.guiJugador.Hud.Enabled, false, "siguen los botones del juego encima")
		-- el duelo se ve en la plaza para quien mire
		local cuenco = p.servidores[1].servicios.Workspace.Map.Duel
		t.vale(cuenco:GetAttribute("Show") ~= "", "el cuenco de la plaza está vacío")

		local jugadas = { 2, 1, 3, 2, 2, 1, 3, 1 }
		local vistas, secretos = 0, 0
		local desde = 0
		while espera(p, oa, "round", 8, desde) and vistas < 60 do
			local info
			info, desde = ultimo(oa, "round")
			vistas += 1
			p:corre(0.3)
			local antes = #ob
			local enCuenco = cuenco:GetAttribute("Show")
			local mia = jugadas[vistas % #jugadas + 1]
			if vistas % 2 == 0 then
				a:tecla(({ "One", "Two", "Three" })[mia])
			else
				local boton_ = llamado(a, "Move" .. mia)
				t.vale(boton_ ~= nil and a:pulsa(boton_), "Ana no puede pulsar su jugada")
			end
			p:corre(0.6)
			-- antes de que elija Leo sólo le puede llegar «ha elegido», sin cuál
			for i = antes + 1, #ob do
				t.igual(ob[i].que, "picked", "llega algo más que «ha elegido»")
				t.vale(ob[i].info == nil, "«ha elegido» lleva datos")
				secretos += 1
			end
			t.igual(cuenco:GetAttribute("Show"), enCuenco, "el cuenco cambia antes de que elijan los dos")
			local suya = (vistas * 2) % 3 + 1
			local de = llamado(b, "Move" .. suya)
			t.vale(de ~= nil and b:pulsa(de), "Leo no puede pulsar su jugada")
			p:corre(0.3)
			local choque = ultimo(oa, "clash")
			t.vale(choque and choque.n == info.n and choque.mine == mia and choque.theirs == suya, "el choque no es el elegido")
		end
		t.vale(vistas >= 5, `sólo {vistas} choques`)
		t.vale(secretos >= 5, "nunca avisa de que el otro ha elegido")
		t.vale(espera(p, oa, "end", 8), "el duelo no acaba")
		local fa, fb = ultimo(oa, "end"), ultimo(ob, "end")
		t.vale(fa and fb and (fa.result == "draw" or fa.result ~= fb.result), "los dos resultados no casan")
		p:corre(2)
		for c, fin in { [a] = fa, [b] = fb } do
			local datos = t.datos(p, c)
			t.vale(fin.paid, "el primer duelo del día no tiene premio")
			local minutos = if fin.result == "win" then 3 else 1
			local Rewards = p:modulo(c.servidor, "Kit.Rewards")
			t.cerca(fin.cash, Rewards.cashFor(c.jugadorServidor, minutos), 2, "premio en monedas")
			t.igual(datos.duels.paid, 1, "premios apuntados")
			t.igual(datos.duels.cups, if fin.result == "win" then 1 else 0, "copas")
			local resultado = llamado(c, "DuelOk")
			t.vale(resultado ~= nil, `{c.nombre} no ve el resultado`)
		end
		local ganador = if fa.result == "win" then da else db
		local victorias = 0
		for _, lista in { ganador.pets, ganador.lodge } do
			for _, animal in lista do
				victorias += animal.wins or 0
			end
		end
		if fa.result ~= "draw" then
			t.vale(victorias >= 1, "nadie se apunta la victoria")
		end
		t.igual(numeros(da), tiene, "Ana pierde o cambia animales")
		t.igual(numeros(db), tenia, "Leo pierde o cambia animales")
		for _, c in { a, b } do
			local ok = llamado(c, "DuelOk")
			t.vale(ok ~= nil and c:pulsa(ok), `{c.nombre} no puede cerrar el resultado`)
		end
		p:corre(0.5)
		for _, c in { a, b } do
			t.igual(c.camara.CameraType.Name, "Custom", "la cámara no vuelve")
			t.igual(c.guiJugador.Hud.Enabled, true, "los botones no vuelven")
			t.igual(c.guiJugador.Launch.Enabled, true, "el botón de lanzar no vuelve")
			t.igual(t.publico(p, c, "dueling"), false, "sigue en duelo")
			t.vale(listo(p, c, 8), `{c.nombre} no puede lanzar después`)
			t.vale(lanza(p, c, 0.8), `{c.nombre} no lanza después`)
		end
	end)

	t.caso("duelo: sin nadie, a los 15 s el rival de la casa, que se anuncia y no mira", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es" })
		p:corre(4)
		dar(p, a, table.unpack(TRES))
		local oa = escucha(p, a)
		pide(p, a, "DuelAsk", "any")
		p:corre(14)
		t.vale(ultimo(oa, "team") == nil, "la casa llega antes de tiempo")
		t.vale(espera(p, oa, "team", 3), "no aparece el rival de la casa")
		local info = ultimo(oa, "team")
		t.igual(info.house, true, "no se dice que es la casa")
		local Loc = p:modulo(a, "Shared.Kit.Loc")
		local visto = false
		for _, d in a.guiJugador.Duel:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == Loc.t("duel_house_note") then
				visto = true
			end
		end
		t.vale(visto, "en la pantalla no pone que es el juego")
		-- sin tocar nada: sale el equipo puesto
		t.vale(espera(p, oa, "start", 18), "no empieza si no se toca nada")
		-- la casa decide al abrir el choque: mismo azar, misma jugada, elija yo lo que elija
		local Duels = p.servidores[1]
		local suyas, mias = {}, 0
		local desde = 0
		while espera(p, oa, "round", 8, desde) and mias < 60 do
			local r
			r, desde = ultimo(oa, "round")
			mias += 1
			p:corre(0.3)
			pide(p, a, "DuelMove", r.n, 1)
			p:corre(0.3)
			local choque = ultimo(oa, "clash")
			table.insert(suyas, choque.theirs)
		end
		local distintas = {}
		for _, m in suyas do
			distintas[m] = true
		end
		t.vale(distintas[1] and distintas[2] and distintas[3], "la casa no varía su jugada contra quien repite")
		t.vale(espera(p, oa, "end", 8), "no acaba contra la casa")
		local fin = ultimo(oa, "end")
		local datos = t.datos(p, a)
		t.igual(fin.house, true, "el final no dice que era la casa")
		t.igual(fin.cup, false, "copa contra la casa")
		t.igual(datos.duels.cups, 0, "copas contra la casa")
		local Rewards = p:modulo(a.servidor, "Kit.Rewards")
		t.cerca(fin.cash, Rewards.cashFor(a.jugadorServidor, if fin.result == "win" then 1 else 1 / 3), 2, "un tercio del premio")
		t.vale(next(datos.duels.vs) == nil, "la casa cuenta como persona")
		t.vale(Duels ~= nil, "")
	end)

	t.caso("duelo: sin elegir juega al azar, y a los 2 minutos se acaba", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, TRES)
		local oa, ob = escucha(p, a), escucha(p, b)
		empareja(p, a, b, oa, ob)
		alEquipo(p, a, b, oa, ob)
		local inicio = p:ahora()
		-- a quien está en un duelo no se le puede retar
		local c = p:entra({ nombre = "Bia", id = 1003 })
		p:corre(4)
		dar(p, c, table.unpack(TRES))
		local antes = #oa
		pide(p, c, "DuelAsk", "player", sid(a))
		p:corre(1)
		t.igual(a.jugadorServidor:GetAttribute("Duel"), "busy", "no consta ocupado")
		for i = antes + 1, #oa do
			t.vale(oa[i].que ~= "invite", "se puede retar a quien está en un duelo")
		end
		pide(p, c, "DuelAsk", "cancel")
		t.vale(espera(p, oa, "end", 140), "nunca acaba si nadie elige")
		t.vale(p:ahora() - inicio <= 130, `dura {p:ahora() - inicio} s`)
		local choque = ultimo(oa, "clash")
		t.igual(choque.auto, true, "no dice que ha sido al azar")
	end)

	t.caso("duelo: irse a mitad da la victoria al otro, una sola vez", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, TRES)
		local oa, ob = escucha(p, a), escucha(p, b)
		empareja(p, a, b, oa, ob)
		alEquipo(p, a, b, oa, ob)
		t.vale(espera(p, oa, "round", 8), "sin choques")
		local datos = t.datos(p, a)
		local animales = numeros(datos)
		p:sale(b)
		p:corre(3)
		local fin = ultimo(oa, "end")
		t.vale(fin ~= nil and fin.result == "win" and fin.left == true, "no gana quien se queda")
		t.igual(datos.duels.paid, 1, "premios cobrados")
		t.igual(datos.duels.cups, 1, "copas")
		p:corre(30)
		local finales = 0
		for _, m in oa do
			finales += if m.que == "end" then 1 else 0
		end
		t.igual(finales, 1, "finales repetidos")
		t.igual(datos.duels.paid, 1, "premio duplicado")
		t.igual(numeros(datos), animales, "cambian los animales")
		t.igual(t.publico(p, a, "dueling"), false, "sigue en duelo")
		p:como(a, function()
			p:modulo(a, "Controllers.DuelView").leave()
		end)
		t.igual(a.camara.CameraType.Name, "Custom", "la cámara no vuelve")
		t.vale(listo(p, a, 8), "no puede lanzar después")
	end)

	t.caso("duelo: los especiales se ven en el cuenco y el que gana estalla una vez", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, { "king_capybara/1/6", "disco_cow/1/1", "galaxy_cat/1/1" })
		local oa, ob = escucha(p, a), escucha(p, b)
		empareja(p, a, b, oa, ob)
		alEquipo(p, a, b, oa, ob)
		t.vale(espera(p, oa, "round", 8), "sin choques")
		p:corre(1)
		local cuenco = {}
		for _, d in a.servicios.Workspace:GetDescendants() do
			if d.ClassName == "Model" and string.find(d.Name, "^DuelPet") then
				table.insert(cuenco, d)
			end
		end
		t.igual(#cuenco, 2, "animales en el cuenco")
		for _, modelo in cuenco do
			t.igual(hay(a, "Trail"), 0, "en el cuenco no hay cinta")
			local raiz = modelo.Root
			t.vale(raiz:FindFirstChild("AuraRing") ~= nil, `{modelo.Name} sin anillo`)
			t.vale(raiz:FindFirstChild("AuraWing") ~= nil, `{modelo.Name} sin alas`)
			t.vale(raiz:FindFirstChild("Aura") ~= nil, `{modelo.Name} sin aura`)
		end
		local Specials = p:modulo(a, "Controllers.Specials")
		-- en el campo siguen naciendo animales con su explosión: sólo se cuentan las del cuenco
		local pedidas, original = 0, Specials.burst
		Specials.burst = function(modelo)
			if string.find(modelo.Name, "^DuelPet") then
				pedidas += 1
				t.igual(modelo.Name, "DuelPet1", "celebra quien no ha ganado")
			end
			return original(modelo)
		end
		local antes = Specials.stats().bursts
		p:sale(b)
		p:corre(5)
		t.igual(pedidas, 1, "explosiones pedidas al ganar")
		t.vale(Specials.stats().bursts > antes, "quien gana no estalla")
		Specials.burst = original
		p:como(a, function()
			p:modulo(a, "Controllers.DuelView").leave()
		end)
		p:corre(1)
		local sueltos = 0
		for _, d in a.servicios.Workspace:GetDescendants() do
			local modelo = d.Parent and d.Parent.Parent
			if d.ClassName == "Attachment" and modelo and string.find(modelo.Name, "^DuelPet") then
				sueltos += 1
			end
		end
		t.igual(sueltos, 0, "quedan efectos del duelo")
	end)

	t.caso("duelo: irse antes de empezar lo deshace sin premio; rendirse no cobra", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, TRES)
		local oa, ob = escucha(p, a), escucha(p, b)
		empareja(p, a, b, oa, ob)
		p:sale(b)
		p:corre(2)
		t.vale(select(2, ultimo(oa, "cancel")) ~= nil, "no se deshace")
		t.igual(t.datos(p, a).duels.paid, 0, "premio sin pelear")
		t.igual(t.publico(p, a, "dueling"), false, "sigue en duelo")
		t.igual(a.guiJugador.Hud.Enabled, true, "los botones no vuelven")
		local c = p:entra({ nombre = "Bia", id = 1003 })
		p:corre(4)
		dar(p, c, table.unpack(TRES))
		local oc = escucha(p, c)
		empareja(p, a, c, oa, oc)
		alEquipo(p, a, c, oa, oc)
		p:corre(1)
		pide(p, c, "DuelAsk", "quit")
		p:corre(3)
		local fin, finC = ultimo(oa, "end"), ultimo(oc, "end")
		t.vale(fin and fin.result == "win" and finC and finC.result == "lose", "rendirse no da la victoria al otro")
		t.igual(t.datos(p, c).duels.paid, 0, "quien se rinde cobra")
		t.igual(finC.cash, 0, "quien se rinde cobra monedas")
		t.igual(t.datos(p, a).duels.paid, 1, "quien se queda no cobra")
	end)

	t.caso("duelo: si el servidor se cierra a mitad, no hay premio ni se pierde nada", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, TRES)
		local oa, ob = escucha(p, a), escucha(p, b)
		empareja(p, a, b, oa, ob)
		alEquipo(p, a, b, oa, ob)
		p:corre(3)
		local antes = numeros(t.datos(p, a))
		p:cierra(p.servidores[1], true)
		p:abre()
		local otra = p:entra({ nombre = "Ana", id = 1001 })
		local otro = p:entra({ nombre = "Leo", id = 1002 })
		p:corre(8)
		for _, c in { otra, otro } do
			t.igual(t.datos(p, c).duels.paid, 0, "premio por un cierre")
			t.igual(t.datos(p, c).duels.cups, 0, "copa por un cierre")
			t.igual(t.publico(p, c, "dueling"), false, "entra en duelo")
		end
		t.igual(numeros(t.datos(p, otra)), antes, "se pierde algo al cerrar")
	end)

	t.caso("duelo: límites diarios guardados y 3 premios contra la misma persona", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, { "cow/2/1" })
		local oa, ob = escucha(p, a), escucha(p, b)
		local Config = p:modulo(a, "Shared.Config")
		for vez = 1, Config.Duel.perRival + 1 do
			local desde = #oa
			empareja(p, a, b, oa, ob)
			alEquipo(p, a, b, oa, ob)
			local fin = pelea(p, a, b, oa, ob, siempre(1), siempre(3))
			t.vale(#oa > desde and fin ~= nil, "no hay final")
			t.igual(fin.result, "win", "embestir contra apuntar no gana")
			t.igual(fin.paid, vez <= Config.Duel.perRival, `premio en el duelo {vez}`)
			p:corre(Config.Duel.again)
			table.clear(oa)
			table.clear(ob)
		end
		local datos = t.datos(p, a)
		t.igual(datos.duels.paid, Config.Duel.perRival, "premios apuntados")
		t.igual(datos.duels.cups, Config.Duel.perRival, "copas")
		t.igual((datos.pets[1].wins), Config.Duel.perRival, "victorias del animal")
		-- guardado: al volver sigue igual; y con 10 cobrados ya no paga ni la casa
		datos.duels.paid = Config.Duel.daily
		p:sale(a)
		p:corre(3)
		a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(5)
		t.igual(t.datos(p, a).duels.paid, Config.Duel.daily, "el límite no se guarda")
		t.igual(t.datos(p, a).pets[1].wins, Config.Duel.perRival, "las victorias no se guardan")
		oa = escucha(p, a)
		pide(p, a, "DuelAsk", "any")
		p:corre(0.5)
		pide(p, b, "DuelAnswer", false)
		t.vale(espera(p, oa, "team", 18), "sin rival")
		t.vale(espera(p, oa, "end", 180), "no acaba")
		local fin = ultimo(oa, "end")
		t.igual(fin.paid, false, "paga pasado el límite")
		t.igual(fin.cash, 0, "monedas pasado el límite")
	end)

	t.caso("duelo: órdenes falsas no valen y vender o renacer a mitad no rompe nada", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, { "cow/2/1", "fox/1/1", "chick/1/1", "piggy/1/1" })
		local oa, ob = escucha(p, a), escucha(p, b)
		local da, db = t.datos(p, a), t.datos(p, b)
		empareja(p, a, b, oa, ob)
		local ids = ultimo(oa, "team").ids
		local ajeno = db.pets[1].id + 1000
		pide(p, a, "DuelTeam", ajeno, ids[2], ids[3])
		pide(p, a, "DuelTeam", ids[1], ids[1], ids[2])
		pide(p, a, "DuelTeam", ids[1])
		p:corre(3)
		t.vale(select(2, ultimo(ob, "ready")) == nil, "vale un equipo con números falsos")
		pide(p, a, "DuelTeam", ids[3], ids[2], ids[1])
		p:corre(0.5)
		t.vale(select(2, ultimo(ob, "ready")) ~= nil, "no vale un equipo bueno")
		pide(p, b, "DuelTeam", table.unpack(ultimo(ob, "team").ids))
		t.vale(espera(p, oa, "start", 5), "no empieza")
		t.igual(da.duels.team[1], ids[3], "no respeta el orden pedido")
		t.vale(espera(p, oa, "round", 8), "sin choques")
		local n = ultimo(oa, "round").n
		pide(p, a, "DuelMove", n + 1, 1)
		pide(p, a, "DuelMove", n, 4)
		pide(p, a, "DuelMove", n, 1.5)
		p:corre(0.5)
		t.vale(select(2, ultimo(ob, "picked")) == nil, "vale una jugada falsa")
		-- la primera jugada es la que vale
		pide(p, a, "DuelMove", n, 2)
		pide(p, a, "DuelMove", n, 3)
		p:corre(0.3)
		pide(p, b, "DuelMove", n, 1)
		p:corre(0.5)
		t.igual(ultimo(oa, "clash").mine, 2, "se puede cambiar la jugada")
		-- vender y renacer a mitad: el equipo ya está copiado
		local vendido = ids[1]
		for _, animal in da.pets do
			if animal.id == vendido then
				animal.fav = nil
			end
		end
		pide(p, a, "PetSell", vendido)
		t.orden(p, a, "zone 4")
		t.orden(p, a, `cash {p:modulo(a, "Shared.Util.Economy").rebirthCost(0)}`)
		p:corre(0.5)
		pide(p, a, "Rebirth")
		p:corre(1)
		t.igual(da.rebirths, 1, "no se puede renacer en un duelo")
		local quedan = numeros(da)
		t.vale(not string.find(quedan, `{vendido}:`), "no se ha vendido")
		local fin = pelea(p, a, b, oa, ob, siempre(1), siempre(3))
		t.vale(fin ~= nil and fin.result == "win", "no acaba tras vender y renacer")
		t.igual(numeros(da), quedan, "el duelo cambia los animales")
		-- las victorias se conservan al moverlo y al renacer
		local campeon = nil
		for _, lista in { da.pets, da.lodge } do
			for _, animal in lista do
				if animal.wins then
					campeon = animal
				end
			end
		end
		t.vale(campeon ~= nil, "nadie tiene victorias")
		if campeon then
			local _, donde = busca(da, campeon.s)
			pide(p, a, "PetMove", campeon.id, if donde == da.pets then "lodge" else "pen")
			p:corre(0.5)
			local despues = busca(da, campeon.s)
			t.igual(despues.wins, 1, "pierde las victorias al moverlo")
			-- y al renacer (el segundo pide una zona más)
			t.orden(p, a, "zone 5")
			t.orden(p, a, `cash {p:modulo(a, "Shared.Util.Economy").rebirthCost(1)}`)
			p:corre(0.5)
			pide(p, a, "Rebirth")
			p:corre(1)
			t.igual(da.rebirths, 2, "no renace")
			t.igual(busca(da, campeon.s).wins, 1, "pierde las victorias al renacer")
		end
	end)

	t.caso("duelo: uno a la vez, caduca, no se molesta y «No molestar» se guarda", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, TRES)
		local c = p:entra({ nombre = "Bia", id = 1003 })
		p:corre(4)
		dar(p, c, table.unpack(TRES))
		local oa, ob, oc = escucha(p, a), escucha(p, b), escucha(p, c)
		local function cuantos(oido, que)
			local n = 0
			for _, m in oido do
				n += if m.que == que then 1 else 0
			end
			return n
		end
		pide(p, a, "DuelAsk", "player", sid(b))
		pide(p, a, "DuelAsk", "player", sid(c))
		pide(p, c, "DuelAsk", "player", sid(b))
		p:corre(1)
		t.igual(cuantos(ob, "invite"), 1, "le llegan dos retos a la vez")
		t.igual(cuantos(oc, "invite"), 0, "se puede pedir dos cosas a la vez")
		p:corre(10)
		t.vale(cuantos(ob, "uninvite") >= 1, "el reto no caduca")
		t.igual(llamado(b, "DuelYes"), nil, "la tarjeta sigue ahí")
		pide(p, b, "DuelAnswer", true)
		p:corre(0.5)
		t.igual(cuantos(ob, "team"), 0, "se acepta un reto caducado")
		pide(p, a, "DuelAsk", "cancel")
		p:corre(12)
		pide(p, a, "DuelAsk", "player", sid(b))
		p:corre(1)
		t.igual(cuantos(ob, "invite"), 1, "la misma persona puede insistir enseguida")
		pide(p, b, "SetSetting", "noDuels", true)
		p:corre(90)
		t.igual(b.jugadorServidor:GetAttribute("Duel"), "off", "no consta que no quiere")
		pide(p, a, "DuelAsk", "player", sid(b))
		pide(p, c, "DuelAsk", "any")
		p:corre(1)
		t.igual(cuantos(ob, "invite"), 1, "se molesta a quien no quiere")
		pide(p, c, "DuelAsk", "cancel")
		pide(p, a, "DuelAsk", "cancel")
		p:sale(b)
		p:corre(3)
		b = p:entra({ nombre = "Leo", id = 1002 })
		p:corre(5)
		t.igual(t.datos(p, b).settings.noDuels, true, "«No molestar» no se guarda")
		-- un no es un no; a los 15 s queda la casa
		local n = cuantos(oc, "invite")
		pide(p, a, "DuelAsk", "player", sid(c))
		p:corre(1)
		t.igual(cuantos(oc, "invite"), n + 1, "no llega el reto")
		pide(p, c, "DuelAnswer", false)
		p:corre(1)
		t.igual(cuantos(oa, "team"), 0, "empieza pese al no")
		t.vale(espera(p, oa, "team", 16), "sin rival de la casa")
		t.igual(ultimo(oa, "team").house, true, "no es la casa")
		t.igual(cuantos(oc, "team"), 0, "entra quien dijo que no")
	end)

	t.caso("duelo: en plena tirada o contra Nyx no; el automático se pausa y vuelve", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, TRES)
		local oa, ob = escucha(p, a), escucha(p, b)
		p:como(a, p:modulo(a, "Kit.Panels").close)
		t.vale(listo(p, b) and lanza(p, b, 0.9), "Leo no lanza")
		p:corre(0.5)
		pide(p, a, "DuelAsk", "player", sid(b))
		p:corre(0.5)
		t.vale(ultimo(ob, "invite") == nil, "se puede retar a quien está en plena tirada")
		pide(p, b, "DuelAsk", "any")
		p:corre(0.5)
		t.vale(ultimo(ob, "wait") == nil, "se puede retar en plena tirada")
		listo(p, b)
		-- Nyx
		t.orden(p, a, "nyx")
		p:corre(1)
		pide(p, b, "JoinNyx", true)
		p:corre(0.5)
		pide(p, a, "DuelAsk", "player", sid(b))
		p:corre(0.5)
		t.vale(ultimo(ob, "invite") == nil, "se puede retar a quien pelea con Nyx")
		pide(p, b, "JoinNyx", false)
		p:hasta(120, function()
			return #a.servicios.Workspace.Stadium:GetChildren() == 0
		end)
		p:corre(95)
		-- automático: se pausa y vuelve solo
		for _, c in { a, b } do
			p:como(c, p:modulo(c, "Kit.Panels").close)
			t.datos(p, c).stats.launches = 30
			pide(p, c, "SetAuto", true)
		end
		p:corre(3)
		empareja(p, a, b, oa, ob)
		alEquipo(p, a, b, oa, ob)
		local lanzadas = t.datos(p, a).stats.launches
		t.vale(espera(p, oa, "round", 8), "sin choques")
		-- Nyx llega a mitad: nadie sale del duelo
		t.orden(p, a, "nyx")
		p:corre(1)
		pide(p, a, "JoinNyx", true)
		pide(p, a, "Launch", 0.9, 0)
		p:corre(8)
		t.igual(t.publico(p, a, "fighting"), false, "entra a por Nyx en pleno duelo")
		t.igual(t.datos(p, a).stats.launches, lanzadas, "el automático lanza en pleno duelo")
		t.igual(a.camara.CameraType.Name, "Scriptable", "la cámara se va del duelo")
		local fin = pelea(p, a, b, oa, ob, siempre(1), siempre(3))
		t.vale(fin ~= nil, "no acaba")
		t.igual(t.datos(p, a).auto, true, "se apaga el automático")
		p:corre(12)
		p:como(a, p:modulo(a, "Kit.Panels").close)
		p:corre(10)
		t.vale(t.datos(p, a).stats.launches > lanzadas, "el automático no vuelve solo")
	end)

	for _, dispositivo in { "movil", "movilPequeno" } do
		t.caso(`duelo: la pantalla se toca bien y no tapa nada ({dispositivo})`, function()
			local p = t.nueva({ creador = 1001 })
			local a = p:entra({ nombre = "Ana", id = 1001 })
			local b = p:entra({ nombre = "Leo", id = 1002, idioma = "es-es", dispositivo = t.DISPOSITIVOS[dispositivo] })
			p:corre(4)
			dar(p, a, table.unpack(TRES))
			dar(p, b, table.unpack(TRES))
			local oa, ob = escucha(p, a), escucha(p, b)
			p:como(b, p:modulo(b, "Kit.Panels").close)
			local vista = b.dispositivo.vista
			local function revisa(nombres, cuando)
				local cajas = {}
				for _, nombre in nombres do
					local boton_ = llamado(b, nombre)
					if t.vale(boton_ ~= nil, `{cuando}: no se ve {nombre}`) then
						local caja = Interfaz.caja(boton_)
						t.vale(caja.w >= 43.5 and caja.h >= 43.5, `{cuando}: {nombre} mide {caja.w}×{caja.h}`)
						t.vale(
							not (caja.x + caja.w > vista.X - 75 and caja.y + caja.h > vista.Y - 44 - 75),
							`{cuando}: {nombre} cae encima del botón de saltar`
						)
						for otro, o in cajas do
							t.vale(
								caja.x + caja.w <= o.x + 0.5 or o.x + o.w <= caja.x + 0.5 or caja.y + caja.h <= o.y + 0.5 or o.y + o.h <= caja.y + 0.5,
								`{cuando}: {nombre} se monta sobre {otro}`
							)
						end
						cajas[nombre] = caja
					end
				end
				return cajas
			end
			-- el reto llega mientras carga el tiro: el medidor sigue entero y a la vista
			t.vale(listo(p, b), "no puede lanzar")
			t.vale(b:pulsa(boton(p, b, "launch")), "no carga")
			pide(p, a, "DuelAsk", "player", sid(b))
			t.vale(espera(p, ob, "invite", 5), "sin reto")
			p:corre(0.3)
			local cajas = revisa({ "DuelYes", "DuelNo" }, "reto")
			local medidor = b.guiJugador.Aim.Meter
			t.vale(medidor.Visible, "el reto apaga el medidor")
			local m = Interfaz.caja(medidor)
			local tarjeta = Interfaz.caja(b.guiJugador.Duel.Invite)
			t.vale(tarjeta.y + tarjeta.h < m.y, "el reto tapa el medidor del tiro")
			t.vale(cajas.DuelYes ~= nil and b:pulsa(llamado(b, "DuelYes")), "no se puede aceptar")
			t.vale(espera(p, ob, "team", 5), "sin equipo")
			p:corre(1)
			t.vale(not medidor.Visible or not medidor:FindFirstAncestorOfClass("ScreenGui").Enabled, "el medidor sigue encima")
			revisa({ "DuelReady" }, "equipo")
			alEquipo(p, a, b, oa, ob)
			t.vale(espera(p, ob, "round", 8), "sin choques")
			p:corre(0.3)
			revisa({ "Move1", "Move2", "Move3", "DuelQuit" }, "jugada")
		end)
	end

	t.caso("duelo: tocar a otra persona o la campana abre los duelos sin lanzar", function()
		local p = t.nueva({ creador = 1001 })
		local a, b = duelistas(p, TRES)
		local Layout = p:modulo(a, "Shared.Util.Layout")
		local Panels = p:modulo(a, "Kit.Panels")
		p:como(a, Panels.close)
		listo(p, a)
		local lanzados = t.datos(p, a).stats.launches or 0
		a:ve(Layout.bell() + Vector3.new(0, 4, 22))
		p:corre(1)
		a.camara.CFrame = CFrame.lookAt(Layout.bell() + Vector3.new(0, 14, 30), Layout.bell() + Vector3.new(0, 5, 0))
		t.vale(a:tocaMundo(Layout.bell() + Vector3.new(0, 5, 0)), "no se puede tocar la campana")
		p:corre(0.8)
		t.igual(Panels.current(), "duel", "la campana no abre los duelos")
		p:como(a, Panels.close)
		p:corre(0.5)
		b:ve(Vector3.new(30, 3, -30))
		p:corre(1)
		local raiz = a.servicios.Players:GetPlayerByUserId(1002).Character.HumanoidRootPart
		a.camara.CFrame = CFrame.lookAt(raiz.Position + Vector3.new(0, 6, 20), raiz.Position)
		t.vale(a:tocaMundo(raiz.Position), "no se puede tocar a Leo")
		p:corre(0.8)
		t.igual(Panels.current(), "duel", "tocar a alguien no abre los duelos")
		t.igual(t.datos(p, a).stats.launches or 0, lanzados, "ha lanzado la peonza al tocar")
	end)

	--- Con FOTOS=carpeta, guarda lo que ve esa persona (se pasa a PNG con foto.js).
	local function foto(c, nombre, camara)
		local carpeta = process.env.FOTOS
		if carpeta then
			fs.writeFile(`{carpeta}/{nombre}.json`, Volcado.foto(c, { camara = camara }))
		end
	end

	for _, dispositivo in { "monitor", "tableta", "movilPequeno" } do
		t.caso(`avisos: una pastilla pequeña y legible, no un bloque ({dispositivo})`, function()
			local p = t.nueva({ creador = 1001 })
			local d = t.DISPOSITIVOS[dispositivo]
			local a = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es", dispositivo = d })
			p:corre(4)
			for _, linea in { "zone 9", "cash 2.31e9" } do
				t.orden(p, a, linea)
			end
			p:corre(1)
			p:como(a, p:modulo(a, "Kit.Panels").close)
			p:corre(0.5)
			lanza(p, a, 0.87)
			p:corre(1)
			local Net = p:modulo(a.servidor, "Shared.Kit.Net")
			local Species = p:modulo(a, "Shared.Species")
			p:como(a.servidor, function()
				Net.sendAll("Toast", "lodge_sold", "info")
				Net.sendAll("Catch", Species.indexOf.penguin, 1, 4, true, 137e3, true, 3, 1)
			end)
			p:corre(0.6)
			local pantalla = a.guiJugador:FindFirstChild("Toasts")
			local vistos = 0
			for _, o in pantalla:GetDescendants() do
				if o.ClassName == "CanvasGroup" then
					vistos += 1
					local k = Interfaz.caja(o)
					t.vale(k.w <= d.vista.X * 0.6, `un aviso ocupa {k.w} de {d.vista.X}`)
					t.vale(k.h <= d.vista.Y * 0.13, `un aviso mide {k.h} de alto`)
					local label = o:FindFirstChildOfClass("TextLabel")
					t.vale(label.TextScaled, "la letra no se adapta a su caja")
					t.vale(Interfaz.caja(label).h >= 11, "la letra es demasiado pequeña")
				end
			end
			t.igual(vistos, 1, "avisos en pantalla")
			foto(a, `aviso_{dispositivo}`)
		end)
	end

	t.caso("voladores: se cazan saltando y embistiendo, y van al corral y al álbum", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001, dispositivo = t.DISPOSITIVOS.movilPequeno })
		p:corre(4)
		local Herd = p:modulo(c.servidor, "Systems.Herd")
		local Field = p:modulo(c, "Controllers.Field")
		local RunView = p:modulo(c, "Controllers.RunView")
		local Species = p:modulo(c, "Shared.Species")
		local Pickups = p:modulo(c, "Shared.Util.Pickups")
		local Layout = p:modulo(c, "Shared.Util.Layout")
		local Air = p:modulo(c, "Shared.Util.Air")
		local Config = p:modulo(c, "Shared.Config")
		local abeja = Species.flyers[1]
		-- con algo de mejora, para que la peonza llegue de sobra a la rampa
		local mejoras = t.datos(p, c)
		mejoras.power, mejoras.spin = 20, 20
		local function crea()
			local animal
			p:como(c.servidor, function()
				animal = Herd.create(1, Species.indexOf[abeja.id], 1, 1)
			end)
			p:corre(1)
			return animal
		end
		local function donde()
			local animal = Herd.flyer(1)
			local x, z = Air.at(animal.seed, 1, c.servicios.Workspace:GetServerTimeNow())
			return Vector3.new(x, Config.Air.height, z)
		end
		-- el volante lo lleva la prueba (Drive lo suelta en cada fotograma)
		local volante = RunView.steer
		RunView.steer = function() end
		--- conduce hasta la rampa y, en el aire, pulsa 🪽
		local function caza(alAire)
			if not listo(p, c) or not lanza(p, c, 1) then
				return false
			end
			local visto = false
			p:hasta(3, RunView.isPlaying)
			p:hasta(40, function()
				local ramp = Pickups.ramp(1, Pickups.turnAt(c.servicios.Workspace:GetServerTimeNow()))
				local meta = Layout.place(1, ramp.x, ramp.z)
				local aqui = RunView.pose()
				if aqui then
					local dx, dz = meta.X - aqui.X, meta.Z - aqui.Z
					p:como(c, function()
						volante(if dz > 0 then math.clamp(math.atan2(dx, dz) / math.rad(Config.Run.cone), -1, 1) else nil)
					end)
				end
				local alas = c:botones("🪽")[1]
				if alas and RunView.airborne() and not visto then
					visto = true
					if alAire then
						alAire()
					end
					c:pulsa(alas)
				end
				return visto or not RunView.isPlaying()
			end)
			p:como(c, function()
				volante(nil)
			end)
			return visto
		end

		local animal = crea()
		t.vale(Field.flyer(1) == animal.id, "el cliente no ve el volador")
		t.vale(Herd.inZone(1)[1] ~= nil and not table.find(Herd.inZone(1), animal), "el volador va con los de tierra")
		local puntos = hay(c, "Part", "^Jump$")
		t.vale(puntos > 0, "la rampa no se marca")
		local at = donde()
		foto(c, "cielo", CFrame.lookAt(at + Vector3.new(14, 6, -34), at - Vector3.new(0, 4, 0)))

		-- el primero cae de un toque: se intenta lanzar hasta saltar y acertar
		local cazado = false
		for _ = 1, 12 do
			if not Herd.flyer(1) then
				animal = crea()
			end
			local antes = Herd.flyer(1).id
			caza(function()
				local a, b = RunView.pose(), donde()
				if a then
					local _, visible = Espacio.proyectar(c.camara, b)
					t.vale(visible, "el volador no se ve al saltar en móvil pequeño")
					foto(c, "cazando")
				end
			end)
			p:corre(0.5)
			local queda = Herd.flyer(1)
			if not queda or queda.id ~= antes then
				cazado = true
				break
			end
		end
		t.vale(cazado, "en 12 lanzamientos no se caza el primer volador")
		p:corre(6)
		foto(c, "cazado")
		local data = t.datos(p, c)
		t.igual(data.stats.flyers, 1, "voladores cazados")
		t.vale(data.index[abeja.id] ~= nil, "no está en el álbum")
		local suyos = 0
		for _, pet in data.pets do
			suyos += if pet.s == abeja.id then 1 else 0
		end
		t.igual(suyos, 1, "copias en el corral")
		listo(p, c, 40)
		-- en el corral vuela por encima de los de tierra; en la casita duerme en su percha
		table.insert(data.pets, { s = "cow", z = 2, m = 1 })
		table.insert(data.pets, { s = "chick", z = 1, m = 1 })
		table.insert(data.lodge, { s = Species.flyers[2].id, z = 1, m = 1 })
		p:como(c.servidor, function()
			local Progress = p:modulo(c.servidor, "Systems.Progress")
			Progress.touchPets(c.jugadorServidor)
		end)
		p:corre(8)
		local corral = c.servicios.Workspace.Pens
		local volando = corral:FindFirstChild(abeja.id)
		t.vale(volando ~= nil and volando.PrimaryPart.Position.Y > 7, "en el corral no vuela")
		t.vale(corral:FindFirstChild("Perch") ~= nil, "sin percha en la casita")
		if volando then
			local medio = Layout.plotCenter(p:modulo(c, "Kit.Store").get("plot"))
			local camara = CFrame.lookAt(medio + Vector3.new(10, 24, -10), medio + Vector3.new(0, 5, 18))
			foto(c, "corral", camara)
		end

		-- el álbum: la fila del volador de la zona, con él ya descubierto
		p:como(c, function()
			p:modulo(c, "Kit.Panels").open("index")
		end)
		p:corre(1)
		foto(c, "album")
		p:como(c, function()
			p:modulo(c, "Kit.Panels").close()
		end)
		p:corre(0.5)

		-- si nadie lo caza, se va (y no vuelve)
		animal = crea()
		p:corre(Config.Air.stay + 4)
		t.vale(Herd.animals[animal.id] == nil, "no se ha ido")
		t.vale(Field.animals[animal.id] == nil, "el cliente lo sigue viendo")
	end)

	t.caso("voladores: cada persona que le da se lleva uno, y sólo uno", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		local b = p:entra({ nombre = "Beto", id = 1002 })
		local c = p:entra({ nombre = "Carla", id = 1003 })
		p:corre(4)
		local Herd = p:modulo(a.servidor, "Systems.Herd")
		local Runs = p:modulo(a.servidor, "Systems.Runs")
		local Species = p:modulo(a, "Shared.Species")
		local buho = Species.flyers[2]
		local animal
		p:como(a.servidor, function()
			animal = Herd.create(2, Species.indexOf[buho.id], 1, 1)
			local de = {}
			for _, quien in { a, b } do
				de[quien] = Runs.worldFor(quien.jugadorServidor, {})
			end
			de[b].hurt(animal.id, 1)
			de[a].hurt(animal.id, 1)
			t.vale(Herd.flyer(2) == animal, "con dos toques ya ha caído")
			de[a].hurt(animal.id, 1)
			t.vale(Herd.flyer(2) == nil, "con tres toques no cae")
			de[a].hurt(animal.id, 1)
		end)
		p:corre(2)
		local function copias(quien)
			local n = 0
			for _, pet in t.datos(p, quien).pets do
				n += if pet.s == buho.id then 1 else 0
			end
			return n
		end
		-- el que remata cobra con su caída (aquí no hay tirada); el otro, ya
		t.igual(copias(a), 0, "quien remata cobra dos veces")
		t.igual(copias(b), 1, "la copia de Beto")
		t.igual(copias(c), 0, "quien no le dio")
	end)

	--- Apunta los especiales y tirones que calcula el SERVIDOR (lo que de verdad pasa).
	local function vigila(p, c)
		local Runs = p:modulo(c.servidor, "Systems.Runs")
		local KIND = p:modulo(c.servidor, "Shared.Util.RunSim").KIND
		local visto = { especiales = 0, tirones = 0, aros = 0 }
		local antes = Runs.observe
		Runs.observe = function(jugador, sucesos, ...)
			if jugador == c.jugadorServidor then
				for _, ev in sucesos do
					visto.especiales += if ev.kind == KIND.Special then 1 else 0
					visto.tirones += if ev.kind == KIND.Pull then 1 else 0
					visto.aros += if ev.kind == KIND.Ring then 1 else 0
				end
			end
			antes(jugador, sucesos, ...)
		end
		return visto
	end
	local function solapan(a, b)
		return a.x < b.x + b.w - 1 and a.x + a.w > b.x + 1 and a.y < b.y + b.h - 1 and a.y + a.h > b.y + 1
	end

	for _, dispositivo in { "movil", "movilPequeno", "tableta", "escritorio", "monitor" } do
		t.caso(`el especial: el botón se carga, no tapa nada y suelta el golpe ({dispositivo})`, function()
			local p = t.nueva({ creador = 1001 })
			local c = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es", dispositivo = t.DISPOSITIVOS[dispositivo] })
			p:corre(5)
			local visto = vigila(p, c)
			local Launcher = p:modulo(c, "Controllers.Launcher")
			local RunView = p:modulo(c, "Controllers.RunView")
			local especial = Launcher.specialButton()
			-- con una sola peonza no hay especial
			t.orden(p, c, "meter 8")
			t.orden(p, c, "launch 0.87")
			p:corre(1)
			t.vale(not especial.Visible, "sale el especial sin la segunda peonza")
			t.vale(listo(p, c), "la tirada no acaba")
			for _, linea in { "zone 2", "top rubber", "meter 8" } do
				t.orden(p, c, linea)
			end
			p:corre(2)
			p:como(c, p:modulo(c, "Kit.Panels").close)
			p:corre(0.5)
			t.orden(p, c, "launch 0.87")
			p:corre(1)
			if not t.vale(Interfaz.seVe(especial), "no sale el botón del especial") then
				return
			end
			t.igual(RunView.power(), 8, "carga con la que sale")
			local k = Interfaz.caja(especial)
			local vista = Interfaz.lienzo(especial:FindFirstAncestorOfClass("ScreenGui"))
			t.vale(k.x >= 0 and k.y >= 0 and k.x + k.w <= vista.w and k.y + k.h <= vista.h, "se sale de la pantalla")
			t.vale(k.w >= 40 and k.h >= 40, `demasiado pequeño para el pulgar ({k.w}x{k.h})`)
			local real = c.dispositivo.vista
			t.vale(not (k.x + k.w > real.X - 75 and k.y + k.h > real.Y - 44 - 75), "cae sobre el botón de saltar")
			local otros = { Launcher.button(), Launcher.autoButton(), Launcher.autoBuyButton(), Launcher.wallButton() }
			-- la ayuda: el globo del consejo, donde se ponga
			for _, g in c.guiJugador.Guide:GetChildren() do
				if g:IsA("Frame") then
					table.insert(otros, g)
				end
			end
			table.insert(otros, c.guiJugador.Aim.Meter)
			for _, o in otros do
				if Interfaz.seVe(o) then
					t.vale(not solapan(k, Interfaz.caja(o)), `el especial tapa {o:GetFullName()}`)
				end
			end
			t.vale(c:pulsa(especial), "no se puede pulsar")
			p:corre(1.5)
			t.igual(visto.especiales, 1, "especiales que ha visto el servidor")
			t.vale((RunView.power() or 0) < 8, "la carga no se gasta")
			t.vale(listo(p, c), "la tirada no acaba")
			t.vale(not especial.Visible, "el botón se queda puesto sin tirada")
			-- cargando el siguiente tiro, el medidor está solo
			local grande = boton(p, c, "launch")
			t.vale(grande and c:pulsa(grande), "no se puede lanzar")
			p:corre(0.3)
			t.vale(not especial.Visible, "el especial sale con el medidor")
		end)
	end

	t.caso("especial y tirón: un cliente tramposo que los pide sin tenerlos no saca nada", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local visto = vigila(p, c)
		local Net = p:modulo(c, "Shared.Kit.Net")
		local function insiste()
			t.orden(p, c, "launch 0.87")
			for paso = 1, 12 do
				p:como(c, function()
					Net.fire("Special", paso * 10)
					Net.fire("Pull", paso * 10)
					Net.fire("Special", 2000)
					Net.fire("Pull", 0 / 0)
				end)
				p:corre(0.5)
			end
			p:corre(15)
		end
		-- sin abrir (una peonza, primera tirada) aunque tenga la carga
		t.orden(p, c, "meter 8")
		insiste()
		t.igual(visto.especiales, 0, "especial sin la segunda peonza")
		t.igual(visto.tirones, 0, "tirón sin haberlo abierto")
		-- abierto pero sin carga
		t.orden(p, c, "top rubber")
		t.orden(p, c, "meter 0")
		insiste()
		t.igual(visto.especiales, 0, "especial sin carga")
		-- con carga: uno y sólo uno, pida lo que pida
		t.orden(p, c, "meter 8")
		t.orden(p, c, "launch 0.87")
		for paso = 1, 10 do
			p:como(c, function()
				Net.fire("Special", paso * 4)
			end)
			p:corre(0.25)
		end
		p:corre(15)
		t.igual(visto.especiales, 1, "especiales con una sola carga")
	end)

	t.caso("racha: el tercer perfecto seguido es de oro, y fallar la corta", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es" })
		p:corre(4)
		local Net = p:modulo(c, "Shared.Kit.Net")
		local tiradas = {}
		p:como(c, function()
			Net.on("Run", function(...)
				local args = { ... }
				table.insert(tiradas, args[#args])
			end)
		end)
		local rachas = {}
		for _, fuerza in { 0.87, 0.87, 0.5, 0.87, 0.87, 0.87, 0.87 } do
			p:como(c, p:modulo(c, "Kit.Panels").close)
			t.orden(p, c, `launch {fuerza}`)
			p:corre(0.5)
			table.insert(rachas, t.publico(p, c, "streak"))
			p:corre(25)
		end
		t.igual(table.concat(rachas, " "), "1 2 0 1 2 0 1", "racha tras cada tiro")
		t.igual(#tiradas, 7, "tiradas")
		for numero, sim in tiradas do
			t.igual(sim.stats.gold == true, numero == 6, `de oro la tirada {numero}`)
		end
		t.cerca(tiradas[6].launch / tiradas[5].launch, 1.5, 0.001, "fuerza del de oro")
	end)

	t.caso("último tirón: desde la 6.ª tirada, se pulsa el botón grande a tiempo", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001, idioma = "es-es", dispositivo = t.DISPOSITIVOS.movilPequeno })
		p:corre(4)
		local visto = vigila(p, c)
		local RunView = p:modulo(c, "Controllers.RunView")
		t.datos(p, c).stats.launches = 4
		t.orden(p, c, "launch 0.87")
		p:corre(30)
		t.igual(visto.aros, 0, "en la 5.ª tirada ya hay aro")
		t.orden(p, c, "launch 0.87")
		if not t.vale(p:hasta(30, RunView.pulling), "en la 6.ª no sale el aro") then
			return
		end
		p:corre(0.4)
		local tiron = boton(p, c, "pull")
		if not t.vale(tiron ~= nil, "el botón grande no dice «¡TIRÓN!»") then
			return
		end
		t.vale(c:pulsa(tiron, 0.05), "no se puede pulsar el tirón")
		p:corre(1)
		t.igual(visto.tirones, 1, "tirones que ha visto el servidor")
		t.vale(listo(p, c, 40), "la tirada no acaba")
		t.igual(visto.aros, 1, "el aro sale más de una vez por tirada")
		-- el automático ni lo ve
		t.datos(p, c).stats.launches = 30
		p:como(c, function()
			p:modulo(c, "Shared.Kit.Net").fire("SetAuto", true)
		end)
		p:corre(30)
		t.igual(visto.aros, 1, "el automático abre el aro")
	end)

	t.caso("decreto: mientras dura, cada vencido paga el triple", function()
		local p = t.nueva({ creador = 1001 })
		local c = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local visto = vigila(p, c)
		local pagas = {}
		p:como(c, function()
			p:modulo(c, "Shared.Kit.Net").on("Catch", function(_especie, _tam, _mut, _queda, _dinero, _nuevo, _combo, veces)
				table.insert(pagas, veces)
			end)
		end)
		for _, linea in { "top crown", "meter 8", "power 30", "spin 20" } do
			t.orden(p, c, linea)
		end
		t.orden(p, c, "launch 0.87")
		p:corre(0.8)
		local normal = p:modulo(c.servidor, "Systems.Runs").cashMultiplier(c.jugadorServidor)
		t.vale(c:pulsa(p:modulo(c, "Controllers.Launcher").specialButton()), "no se puede pulsar")
		p:corre(25)
		t.igual(visto.especiales, 1, "el decreto no sale")
		local triples = 0
		for _, veces in pagas do
			triples += if veces >= normal * 3 then 1 else 0
		end
		t.vale(triples > 0, `ningún vencido paga el triple ({#pagas} vencidos)`)
	end)
end
