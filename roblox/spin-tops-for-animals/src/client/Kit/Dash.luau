--!strict
--[[
	Piezas de la pantalla de juego que comparten todos los juegos: dinero, rejilla de
	menús, mejoras con «mantener para comprar» y «TODO», y potenciadores activos. Cada
	cosa aparece (con un saltito) cuando `unlocked(id)` dice que ya sirve para algo.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bulk = require(Shared.Kit.Bulk)
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)

local Common = require(script.Parent.Common)
local Counter = require(script.Parent.Counter)
local Show = require(script.Parent.Show)
local Pop = require(script.Parent.Pop)
local Fx = require(script.Parent.Fx)
local Panels = require(script.Parent.Panels)
local Sfx = require(script.Parent.Sfx)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

export type Item = { id: string, icon: string, color: Color3 }
export type Unlocked = (id: string) -> boolean
export type Rules = {
	cost: (id: string, level: number) -> number,
	max: (id: string) -> number,
	--- valor actual, ya escrito («12», «x1.5»…)
	value: (id: string, level: number) -> string,
}
export type Menu = {
	root: (id: string) -> GuiObject,
	badge: (id: string, on: boolean) -> (),
	tick: () -> (),
}
export type Upgrades = {
	root: (id: string) -> GuiObject,
	tick: () -> (),
	--- las esconde (otra pantalla) o las vuelve a enseñar
	show: (on: boolean) -> (),
}
--- El botón «TODO»: `set` dice cuántos niveles compraría ahora.
export type All = { root: TextButton, set: (count: number) -> () }

local Dash = {}

--- alto de cada línea de potenciador
local BOOST_LINE = 0.042
--- lo más pequeño que se acierta con el dedo
local FINGER = 44
--- alto de cada mejora y hueco entre ellas, en partes de la columna
local ROW = 0.232
local GAP = 0.022
--- «TODO»: una columna pegada a su mejora (en anchos del botón de la mejora)
local BESIDE = UDim2.fromScale(-0.04, 0.5)

local boosts: TextLabel

--- Lo enseña con un saltito la primera vez que se abre (no al cargar la partida), y
--- nunca dos a la vez: si acaba de salir otra cosa, ésta espera a la siguiente vuelta.
local loadedAt, shownAt = 0, -math.huge
function Dash.reveal(object: GuiObject, open: boolean)
	local now = os.clock()
	-- la primera vuelta es la de cargar la partida, se enseñe algo o no
	if loadedAt == 0 then
		loadedAt = now
	end
	if object.Visible or not open then
		return
	end
	if now - loadedAt > 1 then
		if now - shownAt < 1.2 then
			return
		end
		shownAt = now
		object.Visible = true
		Ui.pop(object, 1.5)
		Sfx.play("open")
	else
		object.Visible = true
	end
end

local function pill(gui: Instance, position: UDim2, size: UDim2, icon: string, color: Color3): (Frame, TextLabel)
	local root = Ui.frame({
		Size = size,
		Position = position,
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.25,
		Parent = gui,
	}, { Ui.corner(0.45), Ui.stroke(2.5) })
	Ui.text({
		Text = icon,
		stroke = false,
		Size = UDim2.fromScale(0.2, 0.84),
		Position = UDim2.fromScale(0.02, 0.08),
		Parent = root,
	})
	local label = Ui.text({
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(0.74, 0.9),
		Position = UDim2.fromScale(0.235, 0.05),
		maxText = 46,
		Parent = root,
	})
	return root, label
end

local LETTERS = { Ui.YELLOW, Ui.TEAL, Ui.PINK, Ui.PURPLE, Ui.ORANGE }

--- Dinero, dinero por segundo (`cps`), gemas y potenciadores. Devuelve la caja del dinero.
function Dash.money(gui: Instance, celebrate: boolean?): GuiObject
	local cash, cashText = pill(gui, UDim2.fromScale(0.008, 0.01), UDim2.fromScale(0.215, 0.115), "💵", Ui.GREEN)
	local counter = Counter.new(function(value: number)
		cashText.Text = Fmt.cash(value)
	end)
	local first = true
	--- letra más alta vista (0 = sin letra, 1 = K, 2 = M…): cambiar de letra es enorme
	local letter = 0
	Store.on("cash", function(value: number)
		counter.set(value, first)
		local reached = math.max(0, math.floor(math.log10(math.max(1, value)) / 3 + 1e-9))
		if reached > letter then
			letter = reached
			cashText.TextColor3 = LETTERS[math.min(reached, #LETTERS)]
			if celebrate and not first then
				Show.big(5, 1.6, function(small: boolean)
					Show.mark(5, "letter")
					Pop.word(Fmt.cash(value), "giant", { quiet = small })
					Ui.pop(cash, 1.4)
					Sfx.play("jackpot")
					Fx.confetti(if small then 16 else 50)
				end)
			end
		end
		first = false
	end)
	local rate = Ui.text({
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(0.13, 0.055),
		Position = UDim2.fromScale(0.02, 0.13),
		TextColor3 = Ui.WHITE,
		maxText = 24,
		Parent = gui,
	})
	Store.on("cps", function(value: number)
		rate.Text = `+{Fmt.cash(value)}/s`
	end)
	local gemsPill, gems = pill(gui, UDim2.fromScale(0.232, 0.018), UDim2.fromScale(0.115, 0.09), "💎", Ui.TEAL)
	gemsPill.Name = "Gems"
	Store.on("gems", function(value: number)
		gems.Text = Fmt.short(value)
	end)
	-- sitio propio bajo las gemas, junto al menú: una línea por potenciador, sin chocar
	-- con la barra de la zona (que empieza en 0.35)
	boosts = Ui.text({
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.16, BOOST_LINE),
		Position = UDim2.fromScale(0.178, 0.195),
		maxText = 22,
		Parent = gui,
	})
	return cash
end

--- «⚡x2 dinero 4:12 · 🎉x2 9:58 · 👥+30%»
function Dash.paintBoosts(friends: { perFriend: number, maxFriends: number })
	local parts: { string } = {}
	for id, seconds in Store.get("boosts") or {} do
		table.insert(parts, `⚡{Loc.t("boost_" .. id)} {Fmt.clock(seconds)}`)
	end
	local party = workspace:GetAttribute("Boost_party")
	-- reloj del servidor: el del dispositivo puede estar mal puesto
	local now = workspace:GetServerTimeNow()
	if type(party) == "number" and party > now then
		table.insert(parts, `🎉x2 {Fmt.clock(party - now)}`)
	end
	local here = Store.number("friends")
	if here > 0 then
		table.insert(parts, `👥+{math.floor(math.min(here, friends.maxFriends) * friends.perFriend * 100)}%`)
	end
	boosts.Text = table.concat(parts, "\n")
	-- sólo el alto: quien lo recoloque (Toy Car Loop) conserva su anchura
	boosts.Size = UDim2.fromScale(boosts.Size.X.Scale, BOOST_LINE * math.max(1, #parts))
end

--- Ajustes e invitar, arriba a la derecha.
function Dash.corner(gui: Instance)
	local function round(icon: string, color: Color3, x: number, click: () -> ())
		Ui.button({
			parent = gui,
			icon = icon,
			color = color,
			size = UDim2.fromScale(0.05, 0.09),
			aspect = 1,
			position = UDim2.fromScale(x, 0.012),
			anchor = Vector2.new(1, 0),
			onClick = click,
		})
	end
	round("⚙️", Ui.GRAY, 0.992, function()
		Panels.toggle("settings")
	end)
	-- 👥 es azul oscuro: sobre azul no se veía
	round("👥", Ui.YELLOW, 0.94, Common.invite)
end

--- Rejilla de menús de la izquierda: cada botón abre la ventana con su mismo id y
--- lleva el texto con esa clave. Misiones, regalos y diario encienden solos su globo.
function Dash.menu(gui: Instance, items: { Item }, unlocked: Unlocked): Menu
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.16, 0.62),
		Position = UDim2.fromScale(0.008, 0.2),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromScale(0.45, 0.212),
		CellPadding = UDim2.fromScale(0.06, 0.04),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local views: { [string]: { button: Ui.Button, badge: Frame } } = {}
	for order, item in items do
		local button = Ui.button({
			parent = holder,
			icon = item.icon,
			color = item.color,
			order = order,
			onClick = function()
				Panels.toggle(item.id)
			end,
		})
		button.label.Size = UDim2.fromScale(0.8, 0.56)
		button.label.Position = UDim2.fromScale(0.5, 0.36)
		button.root.Visible = false
		Ui.text({
			Text = Loc.t(item.id),
			Size = UDim2.fromScale(0.92, 0.3),
			Position = UDim2.fromScale(0.5, 0.8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 4,
			maxText = 20,
			Parent = button.root,
		})
		local badge = Ui.frame({
			Size = UDim2.fromScale(0.34, 0.34),
			Position = UDim2.fromScale(0.95, 0.05),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ui.RED,
			Visible = false,
			ZIndex = 6,
			Parent = button.root,
		}, { Ui.corner(0.5), Ui.stroke(2, Ui.WHITE), Ui.aspect(1) })
		Ui.text({ Text = "!", ZIndex = 7, Parent = badge })
		views[item.id] = { button = button, badge = badge }
	end
	local function setBadge(id: string, on: boolean)
		if views[id] then
			views[id].badge.Visible = on
		end
	end
	return {
		-- pedir el botón no lo enseña: sólo sus reglas (`unlocked`) lo abren
		root = function(id: string): GuiObject
			return views[id].button.root
		end,
		badge = setBadge,
		tick = function()
			-- en el orden de la rejilla, para que salgan siempre igual
			for _, item in items do
				Dash.reveal(views[item.id].button.root, unlocked(item.id))
			end
			setBadge("quests", Common.questReady())
			setBadge("gifts", Common.giftReady())
			local daily = Store.get("daily")
			setBadge("daily", daily ~= nil and daily.ready == true)
		end,
	}
end

--- Salto del botón al comprar de golpe: más grande cuantos más niveles.
function Dash.jump(object: GuiObject, count: number)
	Ui.pop(object, 1.15 + math.min(count, 30) * 0.012)
end

--- Botón «TODO +12», sólo a la vista cuando hay 2 niveles o más que comprar. Si el mando
--- lo tenía elegido al esconderse, la selección vuelve a `back`.
function Dash.all(parent: GuiObject, back: GuiObject, onClick: () -> ()): All
	local button = Ui.button({
		parent = parent,
		text = Loc.t("all"),
		color = Ui.YELLOW,
		maxText = 22,
		z = 5,
		onClick = onClick,
	})
	button.label.Size = UDim2.fromScale(0.92, 0.4)
	button.label.Position = UDim2.fromScale(0.5, 0.27)
	local amount = Ui.text({
		Size = UDim2.fromScale(0.94, 0.52),
		Position = UDim2.fromScale(0.5, 0.71),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 4,
		maxText = 30,
		Parent = button.face,
	})
	Ui.new("UISizeConstraint", { MinSize = Vector2.new(FINGER, FINGER), Parent = button.root })
	button.root.Visible = false
	local shown = 0
	return {
		root = button.root,
		set = function(count: number)
			if count == shown then
				return
			end
			shown = count
			local on = count >= 2
			if not on and GuiService.SelectedObject == button.root then
				GuiService.SelectedObject = back
			end
			button.root.Visible = on
			if on then
				amount.Text = `+{count}`
			end
		end,
	}
end

--- Mantener pulsado compra sin parar.
local function holdToBuy(button: Ui.Button, id: string, rules: Rules)
	local token = 0
	local function buy(): boolean
		local levels = Store.get("up")
		if levels and levels[id] < rules.max(id) and Store.number("cash") >= rules.cost(id, levels[id]) then
			Net.fire("Upgrade", id, false)
			Sfx.play("upgrade", 0.9 + math.min(levels[id], 60) * 0.012)
			button.pop()
			return true
		end
		return false
	end
	button.root.MouseButton1Down:Connect(function()
		token += 1
		local mine = token
		if not buy() then
			Sfx.play("deny")
			return
		end
		task.wait(0.32)
		while token == mine and buy() do
			task.wait(0.13)
		end
	end)
	local function stop()
		token += 1
	end
	button.root.MouseButton1Up:Connect(stop)
	button.root.MouseLeave:Connect(stop)
	-- mando
	button.root.Activated:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			buy()
		end
	end)
end

--- Columna de mejoras de la derecha (lo que más se pulsa, al lado del pulgar). Los
--- niveles salen de `up` y los nombres de las claves `up_<id>`.
function Dash.upgrades(gui: Instance, items: { Item }, rules: Rules, unlocked: Unlocked): Upgrades
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.19, 0.5),
		Position = UDim2.fromScale(0.992, 0.2),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Ui.new("UIListLayout", {
		Padding = UDim.new(GAP, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	type View = {
		button: Ui.Button,
		level: TextLabel,
		cost: TextLabel,
		color: Color3,
		all: All,
		price: (level: number) -> number,
		following: (level: number) -> number,
		--- hasta cuándo no vuelve a salir «TODO»: la compra aún va de camino
		wait: number,
	}
	local views: { [string]: View } = {}
	for order, item in items do
		local button = Ui.button({
			parent = holder,
			color = item.color,
			order = order,
			size = UDim2.fromScale(1, ROW),
		})
		button.root.Visible = false
		Ui.text({
			Text = item.icon,
			stroke = false,
			Size = UDim2.fromScale(0.24, 0.72),
			Position = UDim2.fromScale(0.02, 0.12),
			ZIndex = 4,
			Parent = button.face,
		})
		local level = Ui.text({
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.7, 0.42),
			Position = UDim2.fromScale(0.28, 0.06),
			ZIndex = 4,
			maxText = 26,
			Parent = button.face,
		})
		local cost = Ui.text({
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.7, 0.46),
			Position = UDim2.fromScale(0.28, 0.47),
			ZIndex = 4,
			maxText = 30,
			Parent = button.face,
		})
		local id = item.id
		local function price(at: number): number
			return rules.cost(id, at)
		end
		-- hay compras que saltan varios niveles de una: el servidor dice hasta dónde
		local function following(at: number): number
			local jumps = Store.get("upNext")
			return math.max(at + 1, jumps and jumps[id] or 0)
		end
		local view: View
		local all = Dash.all(button.root, button.root, function()
			local levels = Store.get("up")
			if not levels then
				return
			end
			local at, count = Bulk.plan(levels[id], rules.max(id), Store.number("cash"), price, following)
			if count > 0 then
				Net.fire("Upgrade", id, true)
				Sfx.play("upgrade", 0.9 + math.min(at, 60) * 0.012)
				Dash.jump(button.root, count)
				view.wait = os.clock() + 0.6
				view.all.set(0)
			end
		end)
		-- fuera del botón y con hueco: no se toca uno queriendo el otro
		all.root.AnchorPoint = Vector2.new(1, 0.5)
		all.root.Position = BESIDE
		all.root.Size = UDim2.fromScale(0.42, 1)
		-- el mínimo de dedo sólo de ancho: de alto, lo que mida su mejora
		local least = all.root:FindFirstChildOfClass("UISizeConstraint")
		if least then
			least.MinSize = Vector2.new(FINGER, 0)
		end
		view = {
			button = button,
			level = level,
			cost = cost,
			color = item.color,
			all = all,
			price = price,
			following = following,
			wait = 0,
		}
		views[id] = view
		holdToBuy(button, id, rules)
	end
	local function paint()
		local levels = Store.get("up")
		if not levels then
			return
		end
		local cash = Store.number("cash")
		for id, view in views do
			local level = levels[id]
			view.level.Text = `{Loc.t("up_" .. id)} {rules.value(id, level)}`
			if level >= rules.max(id) then
				view.cost.Text = Loc.t("max")
				view.button.setColor(Ui.GRAY)
			else
				local cost = rules.cost(id, level)
				view.cost.Text = Fmt.cash(cost)
				view.button.setColor(if cash >= cost then view.color else Ui.GRAY)
				view.cost.TextColor3 = if cash >= cost then Ui.WHITE else Color3.fromRGB(255, 190, 190)
			end
		end
	end
	local function paintAll()
		local levels = Store.get("up")
		if not levels then
			return
		end
		local cash, now = Store.number("cash"), os.clock()
		for id, view in views do
			if view.button.root.Visible and now >= view.wait then
				local _, count = Bulk.plan(levels[id], rules.max(id), cash, view.price, view.following)
				view.all.set(count)
			end
		end
	end
	Store.on("up", paint)
	Store.on("up", function()
		for _, view in views do
			view.wait = 0
		end
		paintAll()
	end)
	Store.on("cash", paint)
	-- el dinero cambia sin parar: «TODO» se recalcula a su ritmo
	task.spawn(function()
		while true do
			task.wait(0.25)
			paintAll()
		end
	end)
	local shown = true
	return {
		root = function(id: string): GuiObject
			return views[id].button.root
		end,
		tick = function()
			if shown then
				for id, view in views do
					Dash.reveal(view.button.root, unlocked(id))
				end
			end
		end,
		show = function(on: boolean)
			shown = on
			for id, view in views do
				view.button.root.Visible = on and unlocked(id)
			end
		end,
	}
end

return Dash
