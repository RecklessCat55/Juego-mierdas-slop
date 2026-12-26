--!nocheck
--[[
	Partidas propias de Toy Car Loop. La primera sesión se juega pulsando los botones de
	verdad; las del servidor, mandando los remotos desde el `Net` del cliente simulado y
	mirando lo que el servidor guarda y publica.
]]
local Interfaz = require("../mundo/interfaz")
local Reloj = require("../mundo/reloj")

return function(t)
	-- ────────────────────────────── ayudas ────────────────────────────

	--- Un remoto de cliente a servidor, sin esperar.
	local function envia(p, c, nombre, ...)
		local Net = p:modulo(c, "Shared.Kit.Net")
		local args = table.pack(...)
		p:como(c, function()
			Net.fire(nombre, table.unpack(args, 1, args.n))
		end)
	end
	--- Manda y espera a que vaya y vuelva.
	local function pide(p, c, nombre, ...)
		envia(p, c, nombre, ...)
		p:corre(0.4)
	end
	--- Apunta lo que llegue a partir de ahora por un remoto.
	local function oye(p, c, nombre)
		local lista = {}
		local Net = p:modulo(c, "Shared.Kit.Net")
		p:como(c, function()
			Net.on(nombre, function(...)
				table.insert(lista, table.pack(...))
			end)
		end)
		return lista
	end
	local function parcela(c, i)
		return c.servicios.Workspace.Map.Plots[tostring(i)]
	end
	--- «d0|t0|velocidad|humor» de una parcela
	local function marcha(c, i)
		local partes = string.split(parcela(c, i):GetAttribute("Run"), "|")
		return {
			d0 = tonumber(partes[1]),
			t0 = tonumber(partes[2]),
			v = tonumber(partes[3]),
			humor = tonumber(partes[4]),
		}
	end
	local function reloj(p, mundo)
		local ahora
		p:como(mundo, function()
			ahora = mundo.servicios.Workspace:GetServerTimeNow()
		end)
		return ahora
	end
	local function modulo(p, camino)
		return p:modulo(p.servidores[1], camino)
	end
	--- El creador (1001) entra y deja la sala lista.
	local function sala(opciones)
		opciones = opciones or {}
		opciones.creador = 1001
		local p = t.nueva(opciones)
		p:corre(1)
		return p
	end
	local function entra(p, nombre, id, extra)
		local ficha = extra and table.clone(extra) or {}
		ficha.nombre, ficha.id = nombre, id
		local c = p:entra(ficha)
		t.vale(
			p:hasta(10, function()
				return t.datos(p, c) ~= nil and c.listo
			end),
			`{nombre} no carga`
		)
		p:corre(1)
		return c
	end
	--- Espera al próximo coche del desfile que sea ese (lo pone la orden de prueba).
	local function pon(p, c, ofertas, coche, tam, acabado)
		local antes = #ofertas
		t.orden(p, c, `offer {coche} {tam or 1} {acabado or 1}`)
		p:corre(0.3)
		local Cars = modulo(p, "Shared.Cars")
		for i = #ofertas, antes + 1, -1 do
			local fila = ofertas[i][1]
			if fila[2] == Cars.indexOf[coche] and fila[3] == (tam or 1) and fila[4] == (acabado or 1) then
				return fila[1], fila[5]
			end
		end
		t.vale(false, `no llega la oferta de {coche}`)
		return 0, 0
	end

	-- ───────────────────────── primera sesión ─────────────────────────

	--- Lo que dice ahora la mano del tutorial (nil = nada).
	local function consejo(c)
		-- el globo se quita a los pocos segundos y la mano se queda: mientras señale,
		-- el paso es el mismo aunque ya no se lea
		local guia = c.guiJugador:FindFirstChild("Guide")
		local texto, mano, leido = nil, false, false
		for _, d in if guia then guia:GetDescendants() else {} do
			if d:IsA("TextLabel") then
				if d.Text == "👆" then
					mano = Interfaz.seVe(d)
				else
					texto, leido = d.Text, Interfaz.seVe(d)
				end
			end
		end
		return if mano or leido then texto else nil
	end

	t.caso("primera sesión: siguiendo la mano, con los botones de verdad", function()
		local p = sala()
		local c = entra(p, "Ana", 1001, { idioma = "es-es", dispositivo = t.DISPOSITIVOS.movil })
		local Loc = p:modulo(c, "Shared.Kit.Loc")
		local Turbo = p:modulo(c, "Controllers.Turbo")
		local Hud = p:modulo(c, "Controllers.Hud")
		local Builder = p:modulo(c, "Controllers.Builder")
		local ParadeView = p:modulo(c, "Controllers.ParadeView")
		local Panels = p:modulo(c, "Kit.Panels")
		local LapSim = modulo(p, "Shared.Util.LapSim")
		local Economy = modulo(p, "Shared.Util.Economy")
		local datos = t.datos(p, c)
		local pasos = modulo(p, "Shared.Goals").steps
		t.vale(#c:botones() <= 8, `demasiados botones para empezar ({#c:botones()})`)

		local inicio, primera, momentos = p:ahora(), nil, {}
		local atascos, ultimo = {}, 0
		local function pulsa(boton, que)
			if boton and c:pulsa(boton) then
				return true
			end
			atascos[que] = (atascos[que] or 0) + 1
			return false
		end
		--- El botón de una ventana (o de la tarjeta) que lleva ese texto.
		local function conTexto(clave)
			return c:botones(Loc.t(clave))[1]
		end
		while datos.step < #pasos and p:ahora() - inicio < 420 do
			local dice = consejo(c)
			local function es(clave)
				return dice == Loc.t(clave)
			end
			if Panels.current() then
				local cobrar = conTexto("claim")
				if cobrar then
					pulsa(cobrar, "cobrar")
					p:corre(0.6)
				end
				p:como(c, Panels.close)
			elseif es("tuto_turbo") or es("tuto_green") or dice == nil then
				-- sin nada que señalar se sigue jugando: pisar y soltar en verde
				local x, y = c:centro(Turbo.button())
				c:baja(x, y)
				p:hasta(7, function()
					return Turbo.heat() >= 0.85
				end)
				c:sube()
				p:corre(0.3)
			elseif es("tuto_engine") then
				pulsa(Hud.upgradeButton("engine"), "motor")
			elseif es("tuto_builder") or es("tuto_fix") then
				pulsa(Hud.menuButton("builder"), "puertas")
			elseif es("tuto_add") then
				pulsa(Builder.addButton(), "añadir")
			elseif es("tuto_times") then
				pulsa(Builder.catalogButton("mult"), "comprar ×")
			elseif es("tuto_tap") or es("tuto_swap") then
				local a, b = LapSim.hint(Economy.carValue(datos.garage[1]), datos.gates, #datos.garage)
				if a and b then
					pulsa(Builder.slotButton(if Builder.selected() == a then b else a), "intercambiar")
				end
			elseif es("tuto_back") then
				pulsa(Builder.closeButton(), "volver")
			elseif es("tuto_car") then
				for _, d in ParadeView.card():GetDescendants() do
					if d:IsA("GuiButton") and Interfaz.seVe(d) then
						pulsa(d, "comprar coche")
						break
					end
				end
			elseif es("tuto_more") then
				for _, id in { "engine", "speed", "cars" } do
					local boton = Hud.upgradeButton(id)
					if boton.Visible and datos.cash >= Economy.upgradeCost(id, datos[id], 0) then
						pulsa(boton, "mejora " .. id)
						break
					end
				end
			elseif es("tuto_quest") then
				pulsa(Hud.menuButton("quests"), "misiones")
			end
			p:corre(0.5)
			if not primera and datos.engine + datos.speed + datos.cars > 0 then
				primera = p:ahora() - inicio
			end
			if datos.step > ultimo then
				ultimo = datos.step
				table.insert(momentos, string.format("%s %.0f s", pasos[ultimo], p:ahora() - inicio))
			end
		end
		local resumen = table.concat(momentos, ", ")
		t.igual(datos.step, #pasos, `el tutorial se queda a medias ({resumen}; consejo: {consejo(c)})`)
		t.vale(primera ~= nil and primera <= 18, `primera mejora a los {primera} s`)
		t.vale(p:ahora() - inicio < 300, `el tutorial dura {p:ahora() - inicio} s`)
		t.vale(datos.gates[1].k == "add", "acaba con las puertas al revés")
		for que, veces in atascos do
			t.vale(veces < 4, `no se puede pulsar «{que}» ({veces} veces)`)
		end
		print(`    {resumen} · primera mejora {string.format("%.0f", primera or -1)} s`)
	end)

	-- ────────────────────────── primeros minutos ──────────────────────

	t.caso("primeros minutos: cada vuelta completa paga y la primera compra llega pronto", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local Economy = modulo(p, "Shared.Util.Economy")
		local longitud = modulo(p, "Shared.Util.TrackPath").get(1).length
		local datos = t.datos(p, a)
		-- tronquimóvil (4) + puerta «+5»: 9 por vuelta (por el +2 % de tenerlo en el álbum),
		-- ni un céntimo más ni menos
		p:corre(20)
		local vueltas = datos.stats.laps or 0
		t.vale(vueltas >= 2, `sólo {vueltas} vueltas en 20 s`)
		t.cerca(datos.cash, vueltas * 9 * Economy.cashMultiplier(datos), 1e-6, "dinero = vueltas completas × 9")
		local run = marcha(a, 1)
		t.cerca(run.v, 38, 0.01, "velocidad publicada")
		local recorrido = run.d0 + (reloj(p, p.servidores[1]) - run.t0) * run.v
		t.cerca(recorrido / longitud, vueltas + 0.5, 0.6, "vueltas pagadas frente a las corridas")
		t.cerca(t.publico(p, a, "cps"), Economy.baseIncome(datos), 1e-3, "ingresos publicados")
		-- primera compra
		local coste = Economy.upgradeCost("engine", 0, 0)
		t.vale(datos.cash >= coste, "a los 20 s no llega para la primera mejora")
		pide(p, a, "Upgrade", "engine", false)
		t.igual(datos.engine, 1, "nivel de motor")
		pide(p, a, "Step", 3)
		pide(p, a, "Step", 1)
		t.igual(datos.step, 3, "el tutorial no retrocede")
		t.igual(t.publico(p, a, "up").engine, 1, "el cliente ve la mejora")
		t.vale(a.jugadorServidor:FindFirstChild("leaderstats") ~= nil, "sin lista de jugadores")
	end)

	-- ───────────────────────────── puertas ────────────────────────────

	t.caso("puertas: la primera × se pone delante y darle la vuelta paga más", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local datos = t.datos(p, a)
		t.orden(p, a, "cash 1000000")
		pide(p, a, "AddGate", "mult")
		t.igual(datos.gates[1].k, "mult", "la primera × entra en la posición 1")
		t.igual(datos.gates[2].k, "add", "la + queda detrás")
		local mal = t.publico(p, a, "cps")
		pide(p, a, "SwapGates", 1, 2)
		t.igual(datos.gates[1].k, "add", "intercambio")
		-- (4+5)·2 = 18 frente a 4·2+5 = 13
		t.cerca(t.publico(p, a, "cps") / mal, 18 / 13, 1e-3, "sumar antes de multiplicar")
		t.igual(parcela(a, 1):GetAttribute("Gates"), '[["add",1],["mult",1]]', "puertas en la parcela")
		local antes, vueltas = datos.cash, datos.stats.laps or 0
		p:corre(13)
		local vale = 18 * modulo(p, "Shared.Util.Economy").cashMultiplier(datos)
		t.cerca(datos.cash - antes, ((datos.stats.laps or 0) - vueltas) * vale, 1e-6, "cada vuelta paga 18")

		-- después, las puertas van al final
		pide(p, a, "AddGate", "mult")
		t.igual(datos.gates[3].k, "mult", "la segunda × va al final")
		pide(p, a, "UpGate", 1, false)
		t.igual(datos.gates[1].l, 2, "subir de nivel")
		pide(p, a, "UpGate", 2, true)
		t.vale(datos.gates[2].l > 2, "subir varios niveles")

		-- quitar devuelve parte, y siempre queda una
		local dinero = datos.cash
		pide(p, a, "SellGate", 3)
		t.igual(#datos.gates, 2, "puertas tras quitar")
		t.vale(datos.cash > dinero, "no devuelve dinero")
		pide(p, a, "SellGate", 2)
		pide(p, a, "SellGate", 1)
		t.igual(#datos.gates, 1, "nunca se queda sin puertas")
	end)

	t.caso("puertas y mejoras: nada se compra sin permiso ni sin dinero", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local datos = t.datos(p, a)
		local avisos = oye(p, a, "Toast")
		pide(p, a, "AddGate", "mult")
		t.igual(#datos.gates, 1, "puerta sin dinero")
		t.vale(avisos[1] ~= nil and avisos[1][1] == "no_cash", "sin aviso de falta de dinero")
		t.orden(p, a, "cash 1e12")
		for _, kind in { "jackpot", "pole", "chain", "boost" } do
			pide(p, a, "AddGate", kind)
		end
		t.igual(#datos.gates, 1, "puertas cerradas sin renacer")
		for _ = 1, 8 do
			pide(p, a, "AddGate", "add")
		end
		t.igual(#datos.gates, 5, "no caben más puertas que sitios")
		pide(p, a, "SwapGates", 1, 9)
		pide(p, a, "UpGate", 9, false)
		pide(p, a, "SellGate", 12)
		t.igual(#datos.gates, 5, "sitios que no existen")
		pide(p, a, "SetLayout", 6)
		t.igual(datos.layout, 1, "circuito sin abrir")
		pide(p, a, "Rebirth")
		t.igual(datos.rebirths, 1, "con 1e12 sí se puede renacer")
		pide(p, a, "Rebirth")
		t.igual(datos.rebirths, 1, "sin dinero no")
		t.orden(p, a, "rebirths 4")
		t.orden(p, a, "cash 1e18")
		for _ = 1, 2 do
			pide(p, a, "AddGate", "jackpot")
		end
		t.igual(#datos.gates, 2, "la de fiesta sólo una vez")
		pide(p, a, "BuyPerk", "cash")
		t.vale(datos.perks.cash == 0 or datos.gems >= 0, "ventaja sin gemas")
		local gemas = datos.gems
		t.orden(p, a, "gems 10")
		pide(p, a, "BuyPerk", "sale")
		t.igual(datos.perks.sale, 1, "ventaja con gemas")
		t.igual(datos.gems, gemas + 10 - 8, "gemas cobradas")
		-- al máximo no se compra ni se avisa de que falta dinero
		datos.cars = 7
		local n = #avisos
		pide(p, a, "Upgrade", "cars", true)
		t.igual(datos.cars, 7, "más sitios que el máximo")
		t.igual(#avisos, n, "avisa de falta de dinero estando al máximo")
	end)

	-- ────────────────────────────── turbo ─────────────────────────────

	t.caso("turbo: soltar en verde premia, pasarse derrapa y el automático no es perfecto", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local datos = t.datos(p, a)
		local turbo = oye(p, a, "Turbo")
		pide(p, a, "SetAuto", true)
		t.igual(datos.auto, false, "automático antes de tiempo")

		envia(p, a, "Pedal", true, 0)
		p:corre(0.5)
		t.cerca(marcha(a, 1).v, 38 * 2.1, 0.01, "velocidad con turbo")
		t.igual(marcha(a, 1).humor, 1, "humor con turbo")
		p:corre(3.8)
		envia(p, a, "Pedal", false, 0.86)
		p:corre(0.5)
		local ultimo = turbo[#turbo]
		t.igual(ultimo[2], "perfect", "soltar en verde")
		t.cerca(ultimo[3], 1.6, 1e-9, "premio")
		t.igual(marcha(a, 1).humor, 3, "humor de premio")
		t.igual(datos.stats.perfects, 1, "perfectos")
		-- con el premio, las vueltas pagan ×1,6
		local antes, vueltas = datos.cash, datos.stats.laps or 0
		p:corre(3.5)
		local vale = 9 * modulo(p, "Shared.Util.Economy").cashMultiplier(datos) * 1.6
		t.cerca(datos.cash - antes, ((datos.stats.laps or 0) - vueltas) * vale, 1e-6, "vueltas con premio")

		-- segundo perfecto seguido: racha y más premio
		envia(p, a, "Pedal", true, 0)
		p:corre(4.3)
		envia(p, a, "Pedal", false, 0.86)
		p:corre(0.5)
		t.cerca(turbo[#turbo][3], 1.75, 1e-9, "premio con racha")

		-- derrape
		p:corre(6)
		envia(p, a, "Pedal", true, 0)
		p:corre(5.6)
		t.igual(turbo[#turbo][2], "crash", "pasarse")
		t.cerca(marcha(a, 1).v, 38 * 0.2, 0.01, "velocidad derrapando")
		t.igual(marcha(a, 1).humor, 2, "humor de derrape")
		envia(p, a, "Pedal", true, 0)
		p:corre(0.3)
		t.cerca(marcha(a, 1).v, 38 * 0.2, 0.01, "no se acelera en pleno derrape")
		envia(p, a, "Pedal", false, 0)
		p:corre(3)
		t.cerca(marcha(a, 1).v, 38, 0.01, "vuelve a su velocidad")
		t.igual(datos.stats.crashes, 1, "derrapes")

		-- mentir a la baja no enfría la aguja gratis
		p:corre(5)
		envia(p, a, "Pedal", true, 0)
		p:corre(1)
		envia(p, a, "Pedal", false, 0.2 - 0.08)
		p:corre(0.3)
		t.cerca(turbo[#turbo][1][2], 0.2, 0.02, "calor tras mentir")

		-- automático tras diez turbos
		datos.stats.turbos = 10
		p:corre(3)
		pide(p, a, "SetAuto", true)
		t.igual(datos.auto, true, "automático")
		local perfectos, turbos = datos.stats.perfects, datos.stats.turbos
		p:corre(30)
		t.vale(datos.stats.turbos >= turbos + 4, `el automático no pisa ({datos.stats.turbos - turbos})`)
		t.igual(datos.stats.perfects, perfectos, "el automático nunca es perfecto")
		t.igual(datos.stats.crashes, 1, "el automático no derrapa")

		-- quien pisa a mano con el automático puesto suelta cuando quiere
		t.vale(
			p:hasta(20, function()
				return marcha(a, 1).v < 39 and t.publico(p, a, "auto")
			end),
			"el automático no descansa"
		)
		envia(p, a, "Pedal", true, 0)
		p:corre(0.3)
		local Turbo = modulo(p, "Shared.Util.Turbo")
		t.vale(
			p:hasta(8, function()
				return Turbo.heatAt(Turbo.unpack(turbo[#turbo][1]), reloj(p, p.servidores[1])) >= 0.84
			end),
			"no se calienta"
		)
		envia(p, a, "Pedal", false, 0.86)
		p:corre(0.3)
		t.igual(datos.stats.perfects, perfectos + 1, "perfecto a mano con el automático puesto")
	end)

	-- ───────────────────────────── desfile ────────────────────────────

	t.caso("desfile: dos pulsan el mismo coche y sólo uno paga", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local b = entra(p, "Leo", 1002)
		local ofertas = oye(p, a, "Offer")
		local vendidosA, vendidosB = oye(p, a, "Sold"), oye(p, b, "Sold")
		local compradoA, compradoB = oye(p, a, "Bought"), oye(p, b, "Bought")
		local gritos = oye(p, b, "Shout")
		local datosA, datosB = t.datos(p, a), t.datos(p, b)
		t.orden(p, a, "cash 100000")
		datosB.cash = 100000
		local id, precio = pon(p, a, ofertas, "duck")
		local antesA, antesB = datosA.cash, datosB.cash
		envia(p, a, "BuyCar", id)
		envia(p, b, "BuyCar", id)
		p:corre(0.5)
		t.igual(#compradoA + #compradoB, 1, "compradores del mismo coche")
		t.vale(#vendidosA >= 1 and #vendidosB >= 1, "no todos saben que se ha vendido")
		local gastado = (antesA - datosA.cash) + (antesB - datosB.cash)
		t.vale(gastado > precio - 200 and gastado <= precio, `se han cobrado {gastado} por un coche de {precio}`)

		-- un coche que mejora se queda; uno peor va sólo al álbum y se vende
		datosA.cars = 1
		local idBueno = pon(p, a, ofertas, "penguin")
		t.orden(p, a, "cash 1e14")
		pide(p, a, "BuyCar", idBueno)
		t.igual(datosA.garage[1].c, "penguin", "el mejor va delante")
		local idPeor, precioPeor = pon(p, a, ofertas, "brick")
		local antes = datosA.cash
		local n = #compradoA
		pide(p, a, "BuyCar", idPeor)
		local aviso = compradoA[n + 1]
		t.vale(aviso ~= nil and aviso[4] == false and aviso[6] == true, "«sólo para el álbum»")
		t.cerca(datosA.cash - antes, -precioPeor * 0.6, precioPeor * 0.1 + 500, "se vende al 40 %")
		t.vale(datosA.index.brick ~= nil, "no apunta en el álbum")

		-- un coche que ya se ha ido de la cinta no se puede comprar
		local idViejo = pon(p, a, ofertas, "frog")
		p:corre(336 / 9.5 + 0.8)
		local dinero = datosA.cash
		n = #compradoA
		pide(p, a, "BuyCar", idViejo)
		t.igual(#compradoA, n, "comprado fuera de la cinta")
		t.vale(datosA.cash >= dinero, "cobrado fuera de la cinta")

		-- uno gigante se anuncia a todo el mundo
		local idGordo = pon(p, a, ofertas, "duck", 4, 1)
		pide(p, a, "BuyCar", idGordo)
		t.vale(#gritos >= 1 and gritos[#gritos][1] == "Ana", "sin grito para la compra grande")

		-- sin dinero
		local avisos = oye(p, b, "Toast")
		datosB.cash = 0
		local idCaro = pon(p, a, ofertas, "blackhole")
		pide(p, b, "BuyCar", idCaro)
		t.vale(avisos[1] ~= nil and avisos[1][1] == "no_cash", "sin aviso al que no llega")
		pide(p, b, "BuyCar", 999999)
		t.igual(datosB.cash < 1000, true, "oferta inventada")
	end)

	-- ────────────────────────────── renacer ───────────────────────────

	t.caso("renacer con la pista en marcha: se conserva lo prometido", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local datos = t.datos(p, a)
		datos.cars = 5
		for _, coche in { "robot/2/1", "duck/1/1", "dino/1/1", "cat/1/1", "piano/1/1" } do
			t.orden(p, a, `car {coche}`)
		end
		datos.engine, datos.speed = 20, 10
		t.orden(p, a, "cash 1e9")
		pide(p, a, "AddGate", "mult")
		pide(p, a, "AddGate", "add")
		envia(p, a, "Pedal", true, 0)
		p:corre(2)
		local gemas, sitio = datos.gems, a.jugadorServidor.Character.HumanoidRootPart.Position
		a:ve(sitio + require("@lune/roblox").Vector3.new(30, 0, 30))
		envia(p, a, "Rebirth")
		p:corre(0.2)
		-- nada de lo cobrado con la pista vieja cae en la nueva
		t.vale(datos.cash < 200, `dinero justo después de renacer: {datos.cash}`)
		p:corre(1)
		t.igual(datos.rebirths, 1, "renaceres")
		t.vale(datos.engine == 0 and datos.speed == 0, "mejoras a cero")
		t.igual(datos.cars, 2, "«Coches», lo justo para los que conserva")
		t.igual(t.publico(p, a, "spots"), 3, "sitios")
		t.igual(#datos.gates, 1, "puertas")
		t.igual(#datos.garage, 3, "coches que conserva")
		t.igual(
			`{datos.garage[1].c} {datos.garage[2].c} {datos.garage[3].c}`,
			"dino robot piano",
			"conserva los mejores"
		)
		t.igual(datos.layout, 2, "estrena circuito")
		t.igual(parcela(a, 1):GetAttribute("Layout"), 2, "circuito en la parcela")
		t.igual(parcela(a, 1):GetAttribute("Slots"), 6, "un sitio de puerta más")
		t.igual(datos.gems, gemas + 25, "gemas por renacer")
		local raiz = a.jugadorServidor.Character.HumanoidRootPart.Position
		t.vale((raiz - sitio).Magnitude < 6, "no vuelve delante de su pista")
		-- la pista sigue corriendo y pagando en el circuito nuevo
		local antes = datos.cash
		p:corre(15)
		t.vale(datos.cash > antes, "la pista nueva no paga")
		t.vale(marcha(a, 1).v > 0, "la pista se ha parado")
		pide(p, a, "SetLayout", 1)
		t.igual(datos.layout, 1, "volver al óvalo")
		antes = datos.cash
		p:corre(15)
		t.vale(
			datos.cash > antes and datos.cash - antes < t.publico(p, a, "cps") * 40,
			"paga raro al cambiar de circuito"
		)
	end)

	-- ────────────────────────────── carrera ───────────────────────────

	--- Corre la carrera pisando y soltando en verde y buscando los impulsos.
	local function piloto(p, c, estado)
		local RaceSim = modulo(p, "Shared.Util.RaceSim")
		local Layout = modulo(p, "Shared.Util.Layout")
		local Turbo = modulo(p, "Shared.Util.Turbo")
		local Config = modulo(p, "Shared.Config")
		local Net = p:modulo(c, "Shared.Kit.Net")
		local ahora = reloj(p, p.servidores[1])
		local mio = estado.filas[c.jugadorServidor.UserId]
		if not mio or ahora < estado.salida then
			return
		end
		local d = mio[5] + math.max(0, ahora - mio[6]) * mio[7]
		local largo = Layout.ring().length
		local objetos = RaceSim.items(estado.semilla, largo)
		local mejor, cerca = mio[8], math.huge
		for _, objeto in objetos do
			local delante = (objeto.s - d) % largo
			if objeto.boost and delante < cerca then
				mejor, cerca = objeto.lane, delante
			end
		end
		local t_ = estado.turbo[c]
		if mejor ~= mio[8] and (not t_.carril or ahora - t_.carril > 0.3) then
			t_.carril = ahora
			p:como(c, function()
				Net.fire("Lane", math.sign(mejor - mio[8]))
			end)
		end
		if t_.espera and ahora < t_.espera then
			return
		end
		local fila = t_.lista[#t_.lista]
		if not fila then
			return
		end
		local s = Turbo.unpack(fila[1])
		if not s.on then
			t_.espera = ahora + 0.2
			p:como(c, function()
				Net.fire("Pedal", true, 0)
			end)
		elseif Turbo.heatAt(s, ahora) >= Config.Turbo.perfectMin + 0.02 then
			t_.espera = ahora + 0.2
			p:como(c, function()
				Net.fire("Pedal", false, Turbo.heatAt(s, ahora))
			end)
		end
	end

	local function escucha(p, c)
		local estado = { filas = {}, turbo = {}, fines = {}, golpes = 0, salida = math.huge, semilla = 0 }
		local Net = p:modulo(c, "Shared.Kit.Net")
		p:como(c, function()
			Net.on("Race", function(que, a, b)
				if que == "open" then
					estado.salida, estado.semilla = a, b
				else
					table.insert(estado.fines, { filas = a, nyx = b })
				end
			end)
			Net.on("Racer", function(fila)
				estado.filas[fila[1]] = if #fila > 1 then fila else nil
			end)
			Net.on("Hit", function()
				estado.golpes += 1
			end)
		end)
		estado.turbo[c] = { lista = oye(p, c, "Turbo") }
		return estado
	end

	t.caso("carrera completa: entrar tarde, irse a medias, premios y el coche de Nyx", function()
		local p = sala({ epoca = 1800000000 - 1800000000 % 600 + 10 })
		local a = entra(p, "Ana", 1001)
		local b = entra(p, "Leo", 1002)
		local c = entra(p, "Bia", 1003)
		local d = entra(p, "Teo", 1004)
		local ea, eb, ec, ed = escucha(p, a), escucha(p, b), escucha(p, c), escucha(p, d)
		local datos = t.datos(p, a)
		datos.nyxWins = 6
		t.orden(p, a, "race 6")
		p:corre(0.5)
		t.vale(ea.salida < math.huge and ea.filas[0] ~= nil, "no llega la parrilla")
		pide(p, a, "JoinRace", true)
		pide(p, b, "JoinRace", true)
		t.igual(t.publico(p, a, "racing"), true, "apuntada")
		-- antes de la salida el pedal no hace nada, pero el cliente se entera
		pide(p, a, "Pedal", true, 0)
		t.vale(ea.turbo[a].lista[#ea.turbo[a].lista][1][1] == false, "acelera en la parrilla")
		local carriles = { [ea.filas[1001][8]] = true, [ea.filas[1002][8]] = true }
		t.vale(next(carriles, next(carriles)) ~= nil, "los dos en el mismo carril")
		p:corre(6)

		local gemas = { datos.gems, t.datos(p, b).gems }
		local dineroCasa = t.datos(p, b).cash
		local entradaTarde, salida, vuelta = false, false, false
		for _ = 1, 700 do
			local paso = reloj(p, p.servidores[1]) - ea.salida
			if paso > 10 and not entradaTarde then
				entradaTarde = true
				envia(p, c, "JoinRace", true)
				p:corre(0.4)
				t.vale(ec.filas[1003] ~= nil, "no se puede entrar tarde")
				t.vale(ec.filas[1002] ~= nil and ec.filas[0] ~= nil, "quien llega tarde no ve a los demás")
			end
			if paso > 14 and not salida then
				salida = true
				envia(p, b, "JoinRace", false)
				p:corre(0.4)
				t.vale(ea.filas[1002] == nil, "quien se va sigue en la pista")
				envia(p, b, "JoinRace", true)
				p:corre(0.4)
				t.vale(ea.filas[1002] == nil, "vuelve a entrar tras irse")
				t.igual(t.publico(p, b, "racing"), false, "sigue marcado como corredor")
				-- su pedal vuelve a ser el de casa
				envia(p, b, "Pedal", true, 0)
				p:corre(0.3)
				t.cerca(marcha(a, 2).v, 38 * 2.1, 0.01, "el pedal no vuelve a casa")
				envia(p, b, "Pedal", false, 0)
			end
			if paso > 24 and not vuelta then
				vuelta = true
				envia(p, d, "JoinRace", true)
				p:corre(0.4)
				t.vale(ed.filas[1004] == nil, "entra cuando ya no se puede")
				p:sale(c)
			end
			piloto(p, a, ea)
			p:corre(0.1)
			if #ea.fines > 0 then
				break
			end
		end
		p:corre(1)
		t.igual(#ea.fines, 1, "la carrera no termina")
		local fin = ea.fines[1]
		t.igual(#fin.filas, 1, "en la meta sólo quien no se ha ido")
		t.vale(fin.filas[1][3] > fin.nyx, `un piloto que lo clava no gana a Nyx ({fin.filas[1][3]} / {fin.nyx})`)
		t.vale(ea.golpes > 0, "no pisa ningún objeto")
		t.igual(datos.nyxWins, 7, "victorias")
		t.igual(datos.gems >= gemas[1] + 12, true, "gemas por ganar")
		t.igual(t.datos(p, b).gems, gemas[2], "quien se fue no cobra")
		t.vale(t.datos(p, b).cash > dineroCasa, "la pista de casa no paga durante la carrera")
		t.igual(datos.garage[1].c, "nyx", "a la séptima victoria llega su coche")
		t.igual(#datos.garage, 2, "el de Nyx no quita el sitio a nadie")
		t.igual(t.publico(p, a, "spots"), 2, "sitios con su coche")
		t.igual(t.publico(p, a, "racing"), false, "sigue corriendo")
		-- el turbo vuelve a ser el de casa sin tocar nada
		t.igual(ea.turbo[a].lista[#ea.turbo[a].lista][1][1], false, "la aguja se queda como en la carrera")
		envia(p, a, "Pedal", true, 0)
		p:corre(0.3)
		t.igual(marcha(a, 1).humor, 1, "no puede acelerar en casa tras la carrera")
		envia(p, a, "Pedal", false, 0)

		local Cars = modulo(p, "Shared.Cars")
		local Economy = modulo(p, "Shared.Util.Economy")
		--- ¿Vale 1,5 veces el mejor de los demás, y caben todos justo?
		local function cuadra(sitios, coches, cuando)
			t.igual(datos.garage[1].c, "nyx", `{cuando}: el de Nyx, delante`)
			t.igual(#datos.garage, coches, `{cuando}: coches`)
			t.igual(t.publico(p, a, "spots"), sitios, `{cuando}: sitios`)
			local mejor = Cars.byId[datos.garage[2].c].value
			t.cerca(Economy.carValue(datos.garage[1], datos.garage), 1.5 * mejor, 1e-6, `{cuando}: su valor`)
			local puestos = parcela(a, 1):GetAttribute("Cars")
			t.igual(#string.split(puestos, "],["), coches, `{cuando}: coches en la pista`)
		end
		t.orden(p, a, "cash 1e12")
		for _ = 1, 3 do
			pide(p, a, "Upgrade", "cars", false)
		end
		for _, coche in { "duck", "piano", "dino", "penguin" } do
			t.orden(p, a, `car {coche}/1/1`)
		end
		p:corre(0.5)
		cuadra(5, 5, "antes de renacer")
		pide(p, a, "Rebirth")
		t.igual(datos.rebirths, 1, "no renace")
		t.igual(datos.cars, 2, "nivel de «Coches» al renacer")
		cuadra(4, 4, "al renacer")
		t.orden(p, a, "cash 1e12")
		pide(p, a, "Upgrade", "cars", false)
		t.igual(t.publico(p, a, "spots"), 5, "la compra no da un sitio")
		t.orden(p, a, "car robot/1/1")
		p:corre(0.5)
		cuadra(5, 5, "con un coche nuevo")
	end)

	t.caso("una partida guardada con más coches que sitios se arregla sola", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local datos = t.datos(p, a)
		datos.rebirths, datos.cars = 1, 0
		datos.garage = {
			{ c = "duck", z = 1, m = 1 },
			{ c = "piano", z = 1, m = 1 },
			{ c = "nyx", z = 1, m = 1 },
			{ c = "nyx", z = 1, m = 1 },
			{ c = "woody", z = 1, m = 1 },
		}
		p:sale(a)
		p:corre(2)
		a = entra(p, "Ana", 1001)
		datos = t.datos(p, a)
		t.igual(datos.cars, 2, "sitios para los que conservó")
		t.igual(#datos.garage, 4, "un solo coche de Nyx")
		t.igual(datos.garage[1].c, "nyx", "y delante")
		t.igual(t.publico(p, a, "spots"), 4, "sitios")
		t.orden(p, a, "cash 1e12")
		pide(p, a, "Upgrade", "cars", false)
		t.igual(t.publico(p, a, "spots"), 5, "cada compra da un sitio")
	end)

	t.caso("la carrera sale sola a su hora en todos los servidores", function()
		local base = 1800000000 - 1800000000 % 600
		local p = sala({ epoca = base + 250 })
		local a = entra(p, "Ana", 1001)
		local otro = p:abre()
		local b = entra(p, "Leo", 1002, { servidor = otro })
		local ea, eb = escucha(p, a), escucha(p, b)
		p:corre(30)
		t.igual(ea.salida, base + 300, "hora de salida")
		t.igual(eb.salida, ea.salida, "la misma en los dos")
		t.igual(eb.semilla, ea.semilla, "los mismos objetos")
		-- quien entra con la carrera en marcha también se entera
		p:corre(base + 305 - reloj(p, p.servidores[1]))
		local c = entra(p, "Bia", 1003)
		local ec = escucha(p, c)
		p:corre(2)
		t.vale(ec.filas[0] ~= nil, "no ve a Nyx correr")
		pide(p, c, "JoinRace", true)
		t.vale(ec.filas[1003] ~= nil, "recién llegada, no puede entrar")
		p:corre(70)
		t.igual(t.publico(p, c, "racing"), false, "atrapada en la carrera")
	end)

	-- ────────────────────────────── la sala ───────────────────────────

	t.caso("sala llena: seis pistas, todos compran y las parcelas se reutilizan", function()
		local p = sala()
		local gente, vistas = {}, {}
		for i = 1, 6 do
			gente[i] = entra(p, `J{i}`, 1000 + i, { dispositivo = if i % 2 == 0 then t.DISPOSITIVOS.movil else nil })
		end
		p:corre(20)
		for i, c in gente do
			local sitio = t.publico(p, c, "plot")
			t.vale(sitio ~= nil and not vistas[sitio], `parcela repetida o sin parcela para {c.nombre}`)
			vistas[sitio or 0] = true
			t.igual(parcela(gente[1], sitio):GetAttribute("Owner"), c.jugadorServidor.UserId, "dueño")
			t.vale(t.datos(p, c).cash > 0, `{c.nombre} no gana`)
			t.vale(marcha(gente[1], sitio).v > 0, `la pista {i} no se ve correr`)
			t.vale(p.trafico.Parade ~= nil and p.trafico.Parade.veces >= i, "no llega el desfile")
		end
		-- cada uno compra algo a la vez
		local ofertas = oye(p, gente[1], "Offer")
		local ids = {}
		for i, c in gente do
			t.datos(p, c).cash = 1e6
			ids[i] = pon(p, gente[1], ofertas, "duck")
		end
		for i, c in gente do
			envia(p, c, "BuyCar", ids[i])
		end
		p:corre(1)
		for _, c in gente do
			t.vale(t.datos(p, c).index.duck ~= nil, `{c.nombre} no ha comprado`)
		end
		-- se va uno y entra otro: hereda la parcela limpia
		local sitio = t.publico(p, gente[3], "plot")
		p:sale(gente[3])
		p:corre(1)
		t.igual(parcela(gente[1], sitio):GetAttribute("Owner"), 0, "la parcela no se libera")
		t.igual(parcela(gente[1], sitio):GetAttribute("Cars"), "[]", "quedan coches")
		local nuevo = entra(p, "Nuevo", 2000)
		t.igual(t.publico(p, nuevo, "plot"), sitio, "parcela del que se fue")
		t.igual(parcela(nuevo, t.publico(p, gente[1], "plot")):GetAttribute("Owner"), 1001, "ve las pistas ajenas")
		t.vale(string.find(parcela(nuevo, 1):GetAttribute("Cars"), "duck") ~= nil, "no ve los coches ajenos")
	end)

	t.caso("dos servidores: la pista viaja contigo y los desfiles no se mezclan", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local otro = p:abre()
		local b = entra(p, "Leo", 1002, { servidor = otro })
		local ofertas, ajenas = oye(p, a, "Offer"), oye(p, b, "Sold")
		t.orden(p, a, "cash 1e6")
		pide(p, a, "AddGate", "mult")
		pide(p, a, "SwapGates", 1, 2)
		local id = pon(p, a, ofertas, "duck")
		pide(p, a, "BuyCar", id)
		t.igual(#ajenas, 0, "la compra de un servidor llega al otro")
		local puertas = parcela(a, 1):GetAttribute("Gates")
		local coches = parcela(a, 1):GetAttribute("Cars")
		p:sale(a)
		p:corre(2)
		local c = entra(p, "Ana", 1001, { servidor = otro })
		local sitio = t.publico(p, c, "plot")
		t.igual(parcela(c, sitio):GetAttribute("Gates"), puertas, "las puertas, en su orden")
		t.igual(parcela(c, sitio):GetAttribute("Cars"), coches, "los coches")
		t.igual(parcela(b, sitio):GetAttribute("Owner"), 1001, "quien ya estaba ve llegar la pista")
		t.vale(marcha(b, sitio).v > 0, "no la ve correr")
	end)

	t.caso("lo ganado sin estar y un perfil con cosas que ya no existen", function()
		local p = sala()
		local a = entra(p, "Ana", 1001)
		local datos = t.datos(p, a)
		datos.engine, datos.cars = 10, 1
		t.orden(p, a, "car dino/1/1")
		table.insert(datos.garage, { c = "noexiste", z = 1, m = 1 })
		table.insert(datos.garage, { c = "duck", z = 9, m = 1 })
		table.insert(datos.gates, { k = "antigua", l = 3 })
		table.insert(datos.gates, { k = "mult", l = 999 })
		datos.layout = 6
		datos.index.noexiste = { ["1_1"] = true }
		table.insert(datos.quests.active, { id = "vieja", goal = 1, have = 0 })
		local porSegundo = t.publico(p, a, "cps")
		p:cierra(p.servidores[1])
		local q = t.nueva({ nube = p.nube, epoca = Reloj.epoca + 3600, creador = 1001 })
		local b = q:entra({ nombre = "Ana", id = 1001 })
		q:corre(5)
		local nuevos = t.datos(q, b)
		t.igual(#nuevos.garage, 2, "coches tras limpiar")
		t.igual(#nuevos.gates, 2, "puertas tras limpiar")
		t.igual(nuevos.gates[2].l, 40, "nivel dentro del tope")
		t.igual(nuevos.layout, 1, "circuito abierto")
		local offline = t.publico(q, b, "offline")
		t.vale(offline ~= nil, "no hay premio por la hora fuera")
		if offline then
			t.vale(offline.amount > porSegundo * 3600 * q:modulo(b, "Shared.Config").Offline.rate * 0.8, `poco por una hora fuera: {offline.amount}`)
			t.vale(nuevos.cash >= offline.amount, "no se suma")
		end
		q:sale(b)
		q:corre(3)
		local c = q:entra({ nombre = "Ana", id = 1001 })
		q:corre(5)
		t.igual(t.publico(q, c, "offline"), nil, "entrar otra vez enseguida no paga")
	end)

	-- ─────────────────────── trampas y red mala ───────────────────────

	t.caso("cliente tramposo: nada por remoto da lo que no toca", function()
		local p = sala()
		local a = entra(p, "Malo", 666)
		local datos = t.datos(p, a)
		p:corre(3)
		local antes = datos.cash
		local gemas = datos.gems
		envia(p, a, "Rebirth")
		envia(p, a, "BuyPerk", "cash")
		envia(p, a, "BuyPerk", "__index")
		envia(p, a, "Upgrade", "engine", "si")
		envia(p, a, "AddGate", "toString")
		envia(p, a, "SwapGates", 1, 1)
		envia(p, a, "SwapGates", 1.5, 2)
		envia(p, a, "SellGate", 1)
		envia(p, a, "SetAuto", true)
		envia(p, a, "Step", 12)
		envia(p, a, "JoinRace", true)
		envia(p, a, "Lane", 1)
		envia(p, a, "BuyCar", 0 / 0)
		envia(p, a, "Pedal", true, 0 / 0)
		envia(p, a, "Cheat", "cash 1e9")
		p:corre(1)
		t.vale(datos.cash - antes <= 27, "dinero regalado")
		t.igual(datos.gems, gemas, "gemas regaladas")
		t.vale(datos.rebirths == 0 and datos.step == 0 and datos.auto == false, "progreso regalado")
		t.igual(#datos.gates, 1, "puertas")
		t.igual(marcha(a, 1).humor, 0, "turbo con basura")
		-- machacar el pedal no da turbo infinito ni puntos de más
		for _ = 1, 200 do
			envia(p, a, "Pedal", true, 0)
			envia(p, a, "Pedal", false, 0)
		end
		p:corre(1)
		t.vale((datos.stats.turbos or 0) <= 12, `turbos a machaque: {datos.stats.turbos}`)
	end)

	t.caso("red mala: el turbo sigue siendo justo y las compras llegan una vez", function()
		local p = sala({ retraso = 0.3, perdida = 0.3 })
		local a = entra(p, "Ana", 1001)
		local datos = t.datos(p, a)
		local turbo = oye(p, a, "Turbo")
		envia(p, a, "Pedal", true, 0)
		p:corre(4.3)
		envia(p, a, "Pedal", false, 0.86)
		p:corre(1.5)
		t.igual(turbo[#turbo][2], "perfect", "con 300 ms de retraso")
		-- soltar casi al límite: el aviso viene de camino y no se castiga
		envia(p, a, "Pedal", true, 0)
		p:corre(4.95)
		envia(p, a, "Pedal", false, 0.99)
		p:corre(1.5)
		t.vale(turbo[#turbo][2] ~= "crash", "derrapa por el retardo")
		local ofertas = oye(p, a, "Offer")
		t.orden(p, a, "cash 1e6")
		t.orden(p, a, "offer duck 1 1")
		p:corre(1)
		local fila = ofertas[#ofertas][1]
		for _ = 1, 3 do
			envia(p, a, "BuyCar", fila[1])
		end
		p:corre(2)
		t.igual(datos.stats.bought, 1, "comprado una vez")
		t.igual(#t.publico(p, a, "garage"), #datos.garage, "el cliente ve su pista")
	end)
end
