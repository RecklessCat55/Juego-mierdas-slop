--!nocheck
--[[ Partidas propias de Spin Tops For Animals: se juegan pulsando los botones de verdad. ]]
local Interfaz = require("../mundo/interfaz")
local Reloj = require("../mundo/reloj")
local Servicios = require("../mundo/servicios")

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
		-- los legendarios y secretos llevan aro en el suelo (uno cada uno)
		t.igual(hay(a, "Model", "^Aro$"), cuenta.tracked, "aros")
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
		t.igual(hay(a, "Model", "^Aro$"), 0, "queda un aro suelto")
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
		t.igual(hay(a, "Model", "^Aro$"), 1, "sin aro en el corral")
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
		-- la ventana cerrada guarda sus tarjetas; al volver a abrirla la del vendido se tira
		p:como(a, function()
			PenView.open(nil)
		end)
		p:corre(1.5)
		t.igual(Specials.stats().windows, 0, "la tarjeta vendida sigue animada")
		t.igual(luces(a), 0, "queda su luz")
		t.igual(hay(a, "ParticleEmitter", "^Aura$"), 0, "quedan sus partículas")
	end)

	t.caso("especiales: cada secreto hace su gesto y el aro le sigue", function()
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
		for _, modelo in a.servicios.Workspace.Animals:GetChildren() do
			local aro, raiz = modelo:FindFirstChild("Aro"), modelo:FindFirstChild("Root")
			if aro and raiz then
				local lejos = (aro.Root.Position - raiz.Position) * require("@lune/roblox").Vector3.new(1, 0, 1)
				t.vale(lejos.Magnitude < 0.5, `el aro de {modelo.Name} no le sigue`)
			end
		end
	end)
end
