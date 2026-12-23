--!nocheck
--[[ Partidas propias de Spin Tops For Animals: se juegan pulsando los botones de verdad. ]]
local Interfaz = require("../mundo/interfaz")
local Reloj = require("../mundo/reloj")

return function(t)
	--- Texto del botón grande según el idioma de cada cual.
	local function boton(p, c, clave)
		return c:botones(p:modulo(c, "Shared.Kit.Loc").t(clave))[1]
	end
	local function aguja(c)
		for _, hijo in c.guiJugador.Launch.Meter:GetChildren() do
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
		return p:hasta(limite or 20, function()
			return boton(p, c, "launch") ~= nil and p:modulo(c, "Controllers.Launcher").isIdle()
		end)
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
		t.orden(p, a, "cash 2000000")
		p:corre(2)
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
			t.cerca(offline.amount, porSegundo * 3600 * 0.5, porSegundo * 120, "dinero por una hora fuera")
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

	t.caso("la pantalla no tapa los controles del móvil", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Leo", id = 1001, idioma = "es-es", dispositivo = t.DISPOSITIVOS.movilPequeno })
		p:corre(4)
		t.orden(p, a, "zone 6")
		t.orden(p, a, "gems 100")
		p:corre(2)
		-- botón de saltar de Roblox: esquina inferior derecha
		local vista = a.dispositivo.vista
		for _, b in a:botones() do
			local caja = Interfaz.caja(b)
			local derecha, abajo = caja.x + caja.w, caja.y + caja.h
			t.vale(
				not (derecha > vista.X - 75 and abajo > vista.Y - 44 - 75),
				`«{a:texto(b)}» cae encima del botón de saltar`
			)
		end
	end)
end
