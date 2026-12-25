--!nocheck
--[[ Partidas que valen para los dos juegos: todo lo que pone el kit. ]]
local roblox = require("@lune/roblox")

local Espacio = require("../mundo/espacio")
local Instancia = require("../mundo/instancia")
local Reloj = require("../mundo/reloj")
local Servicios = require("../mundo/servicios")

local Enum, Vector3 = roblox.Enum, roblox.Vector3

return function(t)
	local juego = require(`./{t.proyecto}.datos`)

	t.caso("arranque: tres personas, dos idiomas, móvil y PC", function()
		local p = t.nueva({})
		p:corre(2)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(1)
		local b = p:entra({ nombre = "Leo", id = 1002, idioma = "es-es", dispositivo = t.DISPOSITIVOS.movil })
		p:corre(6)
		local c = p:entra({ nombre = "Bia", id = 1003, idioma = "pt-br", dispositivo = t.DISPOSITIVOS.movilPequeno })
		p:corre(6)
		for _, quien in { a, b, c } do
			t.vale(p:modulo(quien, "Kit.Store").isLoaded(), `{quien.nombre} no ha recibido su estado`)
			t.vale(#quien:botones() >= 2, `{quien.nombre} no ve botones`)
		end
		for _, quien in { a, b, c } do
			t.vale(not quien.expulsado, `expulsa a {quien.nombre}: {quien.expulsado}`)
		end
		-- nada se cae: todo lo que hay en el mundo está anclado (o soldado a algo anclado)
		for _, mundo in { p.servidores[1], a, b } do
			local personas = {}
			for _, jugador in mundo.servicios.Players:GetPlayers() do
				if jugador.Character then
					table.insert(personas, jugador.Character)
				end
			end
			for _, d in Instancia.descendientes(mundo.servicios.Workspace, {}) do
				if
					Instancia.esUn(d, "BasePart")
					and d.ClassName ~= "Terrain"
					and not table.find(personas, d.Parent)
					and not Espacio.sujeta(d)
				then
					t.vale(false, `{mundo.nombre}: {Instancia.ruta(d)} se cae`)
				end
			end
		end
	end)

	t.caso("señales inmediatas en vez de diferidas", function()
		local p = t.nueva({ diferido = false })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(8)
		p:sale(a)
		p:corre(2)
	end)

	t.caso("Studio: usa datos de mentira y no registra analítica", function()
		local p = t.nueva({ studio = true, creador = 1 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		t.orden(p, a, "gems 77")
		p:corre(1)
		t.igual(t.datos(p, a).gems, 77, "gemas por orden de prueba")
		t.vale(next(p.nube.eventos) == nil, "en Studio se ha registrado analítica")
		p:cierra(p.servidores[1])
	end)

	t.caso("cada ventana se abre y se cierra en PC, móvil y tableta", function()
		local p = t.nueva({})
		p:corre(2)
		local gente = {
			p:entra({ nombre = "Ana", id = 1001 }),
			p:entra({ nombre = "Leo", id = 1002, idioma = "es-es", dispositivo = t.DISPOSITIVOS.movilPequeno }),
			p:entra({ nombre = "Bia", id = 1003, idioma = "pt-br", dispositivo = t.DISPOSITIVOS.tableta }),
		}
		p:corre(4)
		for _, nombre in juego.ventanas do
			for _, c in gente do
				local Panels = p:modulo(c, "Kit.Panels")
				p:como(c, function()
					Panels.open(nombre)
				end)
				t.igual(Panels.current(), nombre, `{c.nombre} no puede abrir {nombre}`)
			end
			p:corre(0.7)
			for _, c in gente do
				-- la equis siempre se puede pulsar
				local cerrada = false
				for _, boton in c:botones("X") do
					if c:texto(boton) == "X" and c:pulsa(boton) then
						cerrada = true
					end
				end
				p:corre(0.2)
				local Panels = p:modulo(c, "Kit.Panels")
				t.vale(cerrada and Panels.current() == nil, `{c.nombre} no puede cerrar {nombre}`)
				p:como(c, Panels.close)
			end
			p:corre(0.3)
		end
	end)

	t.caso("vuelve a otro servidor con todo lo suyo", function()
		local p = t.nueva({ creador = 1001 })
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		t.orden(p, a, "gems 500")
		p:corre(2)
		p:sale(a)
		local otro = p:abre()
		-- entra enseguida: el servidor viejo aún está soltando su sesión
		local b = p:entra({ nombre = "Ana", id = 1001, servidor = otro })
		t.vale(
			p:hasta(60, function()
				return t.datos(p, b) ~= nil
			end),
			"no carga en el segundo servidor"
		)
		p:corre(1)
		t.igual(t.datos(p, b).gems, 500, "gemas tras cambiar de servidor")
	end)

	t.caso("dos servidores a la vez: la sesión sólo vive en uno", function()
		local p = t.nueva({ creador = 1001 })
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		t.orden(p, a, "gems 40")
		local otro = p:abre()
		local b = p:entra({ nombre = "Ana", id = 1001, servidor = otro })
		p:corre(70)
		t.vale(a.expulsado ~= nil, "el primer servidor no ha soltado la sesión")
		t.vale(t.datos(p, b) ~= nil, "el segundo servidor no ha cargado")
		t.igual(t.datos(p, b).gems, 40, "gemas duplicadas o perdidas")
	end)

	t.caso("cerrar el servidor guarda a todo el mundo", function()
		local p = t.nueva({ creador = 1001 })
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:entra({ nombre = "Leo", id = 1002 })
		p:corre(4)
		t.orden(p, a, "gems 333")
		local tardo = p:cierra(p.servidores[1])
		t.vale(tardo < 25, `el cierre tarda {tardo} s`)
		p:abre()
		local b = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(6)
		t.igual(t.datos(p, b).gems, 333, "gemas tras el cierre")
	end)

	t.caso("cerrar con la gente dentro: lo pendiente se guarda antes de soltar la sesión", function()
		local p = t.nueva({ creador = 1001 })
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		t.orden(p, a, "gems 50")
		p:corre(1)
		local Data = p:modulo(p.servidores[1], "Kit.Data")
		p:como(p.servidores[1], function()
			Data.onLeave(function(_, data)
				data.gems += 7
			end)
		end)
		p:cierra(p.servidores[1], true)
		t.vale(a.expulsado == nil, `al cerrar se expulsa con «{a.expulsado}»`)
		p:abre()
		local b = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(6)
		t.igual(t.datos(p, b).gems, 57, "gemas pendientes tras un reinicio")
	end)

	t.caso("los DataStores fallan a ratos: se reintenta y no se pierde nada", function()
		t.tolera("ProfileStore")
		t.tolera("%[Boards%]")
		t.tolera("fallo simulado")
		local p = t.nueva({ creador = 1001 })
		p.nube.fallos = 0.35
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		t.vale(
			p:hasta(90, function()
				return t.datos(p, a) ~= nil
			end),
			"con un 35 % de fallos no llega a cargar"
		)
		t.orden(p, a, "gems 120")
		p:cierra(p.servidores[1])
		p.nube.fallos = 0
		p:abre()
		local b = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(40)
		t.vale(t.datos(p, b) ~= nil, "no vuelve a cargar")
		t.igual(t.datos(p, b).gems, 120, "gemas tras un cierre con fallos")
	end)

	t.caso("sin DataStores: nunca se juega con un perfil vacío", function()
		t.tolera("ProfileStore")
		t.tolera("%[Boards%]")
		t.tolera("fallo simulado")
		local p = t.nueva({})
		p.nube.fallos = 1
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(150)
		t.vale(t.datos(p, a) == nil, "ha cargado un perfil inventado")
	end)

	t.caso("pases: se compran una vez, hacen efecto y se recuerdan", function()
		local p = t.nueva({
			compra = function()
				return true
			end,
		})
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Market = p:modulo(p.servidores[1], "Kit.Market")
		for clave in t.ids.passes do
			t.vale(not Market.owns(a.jugadorServidor, clave), `ya tenía {clave}`)
			local Net = p:modulo(a, "Shared.Kit.Net")
			p:como(a, function()
				Net.fire("BuyPass", clave)
			end)
			p:corre(2.5)
			t.vale(Market.owns(a.jugadorServidor, clave), `{clave} no se entrega`)
			t.vale(t.publico(p, a, "passes")[clave] == true, `{clave} no llega al cliente`)
		end
		t.igual(a.jugadorServidor:GetAttribute("Vip"), true, "atributo Vip de quien lo compra")
		p:sale(a)
		p:corre(3)
		local b = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(6)
		for clave in t.ids.passes do
			t.vale(Market.owns(b.jugadorServidor, clave), `{clave} se olvida al volver`)
		end
		t.igual(b.jugadorServidor:GetAttribute("Vip"), true, "atributo Vip al volver")
	end)

	t.caso("pases: la señal de compra sola no regala nada", function()
		local p = t.nueva({})
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local servidor = p.servidores[1]
		local Market = p:modulo(servidor, "Kit.Market")
		local clave, id = next(t.ids.passes)
		local function senal()
			p:como(servidor, function()
				Instancia.emitir(
					servidor.servicios.MarketplaceService,
					"PromptGamePassPurchaseFinished",
					a.jugadorServidor,
					id,
					true
				)
			end)
		end
		-- un tramposo lanza la señal desde su móvil
		senal()
		senal()
		p:corre(5)
		t.vale(not Market.owns(a.jugadorServidor, clave), `{clave} regalado por una señal falsa`)
		-- compra de verdad que Roblox tarda en reconocer (caché)
		p.nube.pases[1001] = { [id] = true }
		p:corre(20)
		t.vale(Market.owns(a.jugadorServidor, clave), `{clave} comprado y nunca reconocido`)
	end)

	t.caso("pases: si la consulta falla al entrar se vuelve a preguntar", function()
		local p = t.nueva({})
		local mios = {}
		local cuantos = 0
		for _, id in t.ids.passes do
			mios[id] = true
			cuantos += 1
		end
		p.nube.pases[1001] = mios
		p.nube.fallan.UserOwnsGamePassAsync = cuantos * 2
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(15)
		local Market = p:modulo(p.servidores[1], "Kit.Market")
		for clave in t.ids.passes do
			t.vale(Market.owns(a.jugadorServidor, clave), `{clave} perdido por un error de Roblox`)
		end
	end)

	t.caso("una compra que llega antes que el perfil se entrega igual", function()
		local p = t.nueva({ creador = 1001 })
		p:corre(1)
		-- pagó y se fue: el recibo queda sin confirmar hasta que vuelva
		p:como(p.servidores[1], function()
			Servicios.recibo(p.servidores[1], 1001, t.ids.products[juego.gemas])
		end)
		p:corre(3)
		p.nube.latencia = 1.5
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(40)
		t.vale(t.datos(p, a) ~= nil, "no carga")
		t.igual(#t.datos(p, a).receipts, 1, "compras entregadas al volver")
		t.vale(t.datos(p, a).gems > 0, "la compra pagada no se entrega")
	end)

	t.caso("productos: un recibo, un premio (aunque Roblox lo repita)", function()
		local p = t.nueva({
			compra = function()
				return true
			end,
		})
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Net = p:modulo(a, "Shared.Kit.Net")
		local clave, id = juego.gemas, t.ids.products[juego.gemas]
		local antes = t.datos(p, a).gems
		p:como(a, function()
			Net.fire("BuyProduct", clave)
		end)
		p:corre(20)
		local uno = t.datos(p, a).gems - antes
		t.vale(uno > 0, "la compra no entrega gemas")
		t.igual(#t.datos(p, a).receipts, 1, "recibos guardados")
		-- el mismo recibo otra vez
		local MarketplaceService = p.servidores[1].servicios.MarketplaceService
		local repetido = {
			PlayerId = 1001,
			ProductId = id,
			PurchaseId = t.datos(p, a).receipts[1],
			CurrencySpent = 1,
			PlaceIdWherePurchased = 1,
		}
		local respuesta
		p:como(p.servidores[1], function()
			respuesta = MarketplaceService.__p.ProcessReceipt(repetido)
		end)
		p:corre(15)
		t.igual(respuesta, Enum.ProductPurchaseDecision.PurchaseGranted, "respuesta al recibo repetido")
		t.igual(t.datos(p, a).gems - antes, uno, "gemas tras repetir el recibo")
		-- alguien que ya no está
		p:como(p.servidores[1], function()
			respuesta = MarketplaceService.__p.ProcessReceipt({ PlayerId = 77, ProductId = id, PurchaseId = "x" })
		end)
		p:corre(1)
		t.igual(respuesta, Enum.ProductPurchaseDecision.NotProcessedYet, "recibo de quien no está")
		-- todos los demás productos entregan sin romper nada
		for otro in t.ids.products do
			if otro ~= clave then
				p:como(a, function()
					Net.fire("BuyProduct", otro)
				end)
				p:corre(14)
			end
		end
		t.vale(#t.datos(p, a).receipts >= 6, "faltan recibos por guardar")
	end)

	t.caso("la oferta única no se puede comprar dos veces", function()
		local p = t.nueva({
			compra = function()
				return true
			end,
		})
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Net = p:modulo(a, "Shared.Kit.Net")
		for _ = 1, 2 do
			p:como(a, function()
				Net.fire("BuyProduct", "starter")
			end)
			p:corre(16)
		end
		t.igual(#t.datos(p, a).receipts, 1, "compras del pack inicial")
		t.vale(t.publico(p, a, "once").starter == true, "la tienda sigue ofreciéndolo")
	end)

	t.caso("un cliente tramposo: basura e inundación en todos los remotos", function()
		local p = t.nueva({})
		p:corre(1)
		local malo = p:entra({ nombre = "Malo", id = 666 })
		local buena = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(5)
		local antes = t.datos(p, malo)
		local gemas, dinero = antes.gems, antes.cash
		local lista = p:modulo(malo, "Shared.Remotes")
		local Net = p:modulo(malo, "Shared.Kit.Net")
		local basura = {
			0 / 0,
			math.huge,
			-math.huge,
			-1,
			0.5,
			1e300,
			"",
			string.rep("A", 5000),
			"cash",
			true,
			{},
			{ { {} } },
			{ power = 1 },
			Vector3.new(1, 2, 3),
			malo.jugador,
			buena.jugador,
			malo.servicios.Workspace,
		}
		for nombre, def in lista do
			if def.dir == "C2S" and nombre ~= "Cheat" then
				for _, valor in basura do
					p:como(malo, function()
						Net.fire(nombre, valor)
						Net.fire(nombre, valor, valor)
						Net.fire(nombre)
					end)
				end
				p:corre(0.4)
			end
		end
		p:corre(3)
		t.igual(t.datos(p, malo).gems, gemas, "el tramposo ha ganado gemas")
		t.vale(t.datos(p, malo).cash - dinero < juego.dineroNormal, "el tramposo ha ganado dinero")
		-- órdenes de prueba: quien no es el dueño no puede
		p:como(malo, function()
			Net.fire("Cheat", "gems 9999")
		end)
		p:corre(1)
		t.igual(t.datos(p, malo).gems, gemas, "el tramposo ha usado una orden de prueba")
		-- inundación: miles de peticiones válidas en un instante
		for nombre, args in juego.validas do
			p:como(malo, function()
				for _ = 1, 400 do
					Net.fire(nombre, table.unpack(args))
				end
			end)
		end
		p:corre(2)
		local NetS = p:modulo(p.servidores[1], "Shared.Kit.Net")
		t.vale(NetS.droppedBy(malo.jugadorServidor) > 1000, "no se ha frenado la inundación")
		-- y la otra persona sigue jugando como si nada
		t.vale(t.publico(p, buena, "cash") ~= nil and t.datos(p, buena) ~= nil, "la inundación ha afectado a Ana")
	end)

	t.caso("códigos: valen una vez, sin importar mayúsculas", function()
		local p = t.nueva({})
		p:corre(1)
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Net = p:modulo(a, "Shared.Kit.Net")
		local antes = t.datos(p, a).gems
		for _, codigo in { "nope", string.lower(juego.codigo), juego.codigo } do
			p:como(a, function()
				Net.fire("Redeem", codigo)
			end)
			p:corre(3)
		end
		t.igual(t.datos(p, a).gems - antes, juego.codigoGemas, "gemas del código")
	end)

	t.caso("premio diario, racha y regalos por tiempo", function()
		local p = t.nueva({})
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local Net = p:modulo(a, "Shared.Kit.Net")
		t.igual(t.publico(p, a, "daily").ready, true, "diario listo el primer día")
		for _ = 1, 3 do
			p:como(a, function()
				Net.fire("ClaimDaily")
			end)
			p:corre(0.6)
		end
		t.igual(t.datos(p, a).daily.streak, 1, "racha tras cobrar tres veces el mismo día")
		t.igual(t.publico(p, a, "daily").ready, false, "diario ya cobrado")
		p:corre(125)
		p:como(a, function()
			Net.fire("ClaimGift")
			Net.fire("ClaimGift")
		end)
		p:corre(1)
		t.igual(t.datos(p, a).gifts.claimed, 1, "regalos cobrados a los dos minutos")
		p:cierra(p.servidores[1])
		-- al día siguiente
		local q = t.nueva({ nube = p.nube, epoca = Reloj.epoca + 86400 })
		local b = q:entra({ nombre = "Ana", id = 1001 })
		q:corre(4)
		local daily = t.publico(q, b, "daily")
		t.vale(daily.ready and daily.day == 2, `al día siguiente toca el día {daily.day}`)
		t.igual(t.datos(q, b).gifts.claimed, 0, "los regalos se reinician cada día")
	end)

	t.caso("el diario enseña el premio que va a dar, también tras faltar días", function()
		local p = t.nueva({})
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local daily = t.datos(p, a).daily
		-- racha de 6 y dos días sin entrar
		daily.streak = 6
		daily.last = math.floor(Reloj.epoca + Reloj.ahora) // 86400 - 3
		p:corre(6)
		t.igual(t.publico(p, a, "daily").day, 5, "día que enseña la ventana")
		local Net = p:modulo(a, "Shared.Kit.Net")
		p:como(a, function()
			Net.fire("ClaimDaily")
		end)
		p:corre(1)
		t.igual(t.datos(p, a).daily.streak, 5, "día que se cobra")
	end)

	t.caso("invitar: cobran quien llega y quien invitó", function()
		local p = t.nueva({})
		local a = p:entra({ nombre = "Ana", id = 1001 })
		p:corre(4)
		local antes = t.datos(p, a).gems
		local b = p:entra({ nombre = "Leo", id = 1002, invitadoPor = 1001, amigos = { [1001] = true } })
		p:corre(75)
		t.vale(t.datos(p, b).gems > 0, "quien llega invitado no cobra")
		t.vale(t.datos(p, a).gems > antes, "quien invita no cobra")
		t.igual(t.publico(p, b, "friends"), 1, "amigos en el servidor")
	end)

	t.caso("entrar y salir muchas veces no deja restos", function()
		local p = t.nueva({})
		p:corre(2)
		local servidor = p.servidores[1]
		local function medida()
			p:corre(20)
			return #Instancia.descendientes(servidor.juego, {}), Reloj.dormidos()
		end
		local function visita(id)
			local c = p:entra({ nombre = "V" .. id, id = id })
			p:corre(5)
			p:sale(c)
		end
		visita(2001)
		visita(2002)
		local piezas, hilos = medida()
		for i = 1, 10 do
			visita(2010 + i)
		end
		local piezas2, hilos2 = medida()
		t.vale(piezas2 <= piezas + 25, `quedan instancias: {piezas} → {piezas2}`)
		t.vale(hilos2 <= hilos + 4, `quedan hilos dormidos: {hilos} → {hilos2}`)
	end)

	t.caso("datos: migraciones y clasificaciones", function()
		local p = t.nueva({})
		p:corre(1)
		local Data = p:modulo(p.servidores[1], "Kit.Data")
		local datos = { version = 1, monedas = 7 }
		Data.migrate(datos, 3, {
			[1] = function(d)
				d.cash, d.monedas = d.monedas, nil
			end,
			[2] = function(d)
				d.gems = 1
			end,
		})
		t.igual(datos.version, 3, "versión tras migrar")
		t.vale(datos.cash == 7 and datos.monedas == nil and datos.gems == 1, "la migración pierde datos")
		t.vale(not pcall(Data.migrate, { version = 1 }, 2, {}), "falta una migración y no avisa")
		local Boards = p:modulo(p.servidores[1], "Kit.Boards")
		local anterior = -1
		for _, valor in { 0, 1, 999, 1.234567e9, 1.2345678e30, 9.9e200 } do
			local guardado = Boards.encode(valor)
			t.vale(guardado == math.floor(guardado) and guardado < 2 ^ 53, `{valor} no cabe en un entero`)
			t.vale(guardado > anterior, "la clasificación no conserva el orden")
			t.cerca(Boards.decode(guardado) / math.max(1, valor), valor / math.max(1, valor), 1e-5, `clasificación de {valor}`)
			anterior = guardado
		end
	end)

	t.caso("menos movimiento: ni sacudidas ni destellos", function()
		local p = t.nueva({})
		local calma = table.clone(t.DISPOSITIVOS.escritorio)
		calma.calma = true
		local a = p:entra({ nombre = "Ana", id = 1001, dispositivo = calma })
		p:corre(4)
		local Fx = p:modulo(a, "Kit.Fx")
		t.vale(Fx.isCalm(), "no respeta ReducedMotionEnabled")
		local antes = a.camara.CFrame
		p:como(a, function()
			Fx.shake(2)
		end)
		p:paso(p.dt)
		t.vale((a.camara.CFrame.Position - antes.Position).Magnitude < 0.01, "la cámara se sacude igual")
	end)
end
