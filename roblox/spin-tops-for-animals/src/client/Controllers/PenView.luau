--!strict
--[[
	La ventana «Mis animales» (docs/CORRAL.md): arriba el corral, abajo la casita, y la
	ficha del que se toca con sus tres botones. Sólo pide cosas: decide el servidor.
	Se dibuja únicamente mientras está abierta, y las tarjetas nuevas por tandas.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Aura = require(Shared.Util.Aura)
local Config = require(Shared.Config)
local DuelBook = require(Shared.Util.DuelBook)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Pen = require(Shared.Util.Pen)
local Species = require(Shared.Species)
local Types = require(Shared.Types)
local Zones = require(Shared.Zones)

local Kit = script.Parent.Parent.Kit
local Panels = require(Kit.Panels)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Specials = require(script.Parent.Specials)

local PenView = {}

local NAME = "pets"
local COLUMNS = 5
local GAP = 6
local NARROW = 400
--- dibujos 3D nuevos por fotograma: con la casita llena no se para el juego
local BATCH = 6
--- segundos para confirmar lo que no tiene vuelta
local SURE = 3

type Card = {
	root: TextButton,
	look: string,
	income: TextLabel,
	heart: TextLabel,
	sleep: TextLabel,
	medal: TextLabel,
}
type Detail = {
	root: Frame,
	preview: Frame,
	look: string,
	title: TextLabel,
	rarity: TextLabel,
	income: TextLabel,
	where: TextLabel,
	hint: TextLabel,
	wins: TextLabel,
	fav: Ui.Button,
	move: Ui.Button,
	sell: Ui.Button,
}

local cards: { [number]: Card } = {}
local list: ScrollingFrame
local penTitle: TextLabel
local lodgeTitle: TextLabel
local penGrid: Frame
local lodgeGrid: Frame
local empty: TextLabel
--- ajusta las tarjetas y el alto de las dos rejillas a la ventana y a lo que haya
local fit = function() end
local detail: Detail? = nil
--- el animal cuya ficha está a la vista
local selected: number? = nil
--- lo que espera un segundo toque: "sell" o "store"
local sure: string? = nil
local sureToken = 0
local queued = false

local function pets(): { Types.Pet }
	return Store.get("pets") or {}
end

local function lodge(): { Types.Pet }
	return Store.get("lodge") or {}
end

local function lookOf(pet: Types.Pet): string
	return `{pet.s}/{pet.z}/{pet.m}`
end

--- Lo que da cada uno del corral por segundo, tal como se cobra, y por cuánto hay que
--- multiplicar el ingreso propio de los de la casita.
local function earnings(): ({ number }, number)
	local own = Economy.penIncomes(pets())
	local total = 0
	for _, value in own do
		total += value
	end
	local mult = if total > 0
		then Store.number("cps") / total
		else Economy.cashMultiplier({
			index = Store.get("index") or {},
			rebirths = Store.number("rebirths"),
			perks = Store.get("perks") or { cash = 0 },
			top = Store.get("top") or "wood",
		} :: any)
	local shown: { number } = {}
	for index, value in own do
		shown[index] = value * mult
	end
	return shown, mult
end

local function paintDetail()
	local view = detail
	if not view then
		return
	end
	local id = selected
	local mine, sleeping = pets(), lodge()
	local at: number? = if id then Pen.find(mine, id) else nil
	local bed: number? = if id and not at then Pen.find(sleeping, id) else nil
	local pet: Types.Pet? = if at then mine[at] elseif bed then sleeping[bed] else nil
	if not pet then
		selected = nil
		view.root.Visible = false
		list.Visible = true
		return
	end
	list.Visible = false
	view.root.Visible = true
	local species = Species.byId[pet.s]
	local look = lookOf(pet)
	if view.look ~= look then
		view.look = look
		view.preview:ClearAllChildren()
		Specials.preview({
			parent = view.preview,
			size = UDim2.fromScale(1, 1),
			spin = true,
		}, species, pet.m)
	end
	view.title.Text = Names.pet(pet.s, pet.z, pet.m)
	local wins = pet.wins or 0
	view.wins.Visible = wins > 0
	view.wins.Text = `{Loc.t("duel_wins", { n = wins })} {DuelBook.MEDAL_ICONS[DuelBook.medal(wins)] or ""}`
	-- la insignia: aquí no se ven el aura, los anillos ni las alas
	view.rarity.Text = `{Loc.t("r_" .. species.rarity)} {Aura.badges(Aura.wear(species.rarity, pet.m, pet.z))}`
	view.rarity.TextColor3 = if species.rarity == "Secret" then Ui.PINK else Ui.RARITY[species.rarity]
	local shown, mult = earnings()
	view.income.Text = if at
		then Loc.t("pet_earns", { cash = Fmt.cash(shown[at]) })
		else Loc.t("pet_would", { cash = Fmt.cash(Economy.petIncome(pet) * mult) })

	local zone = math.max(1, Store.number("zone"))
	local awake = Pen.awake(pet, zone)
	local room = #mine < Store.number("slots")
	local free = Economy.worstFree(mine)
	local home = Zones[species.zone]
	local asleep = Loc.t("pet_asleep", { zone = `{home.icon} {Loc.t("zone_" .. home.id)}` })
	view.where.Text = if at then Loc.t("pet_in_pen") elseif awake then Loc.t("pet_in_lodge") else asleep

	local limit = Economy.favLimit(Store.number("rebirths"), Store.number("slots"))
	local full = not pet.fav and Pen.favCount(mine) >= limit
	local blocked = not at and (not awake or (not room and free == nil))
	local hint = ""
	view.fav.setText(Loc.t(if pet.fav then "pet_unfav" else "pet_fav"))
	view.fav.setColor(if pet.fav then Ui.GRAY else Ui.PINK)
	view.fav.setEnabled(pet.fav == true or (not full and not blocked))

	local storing = at ~= nil
	view.move.setText(
		Loc.t(if sure == "store" then "pet_sure_store" elseif storing then "pet_to_lodge" else "pet_to_pen")
	)
	local canMove = if storing then not pet.fav and #sleeping < Config.Pen.lodge else not blocked
	view.move.setEnabled(canMove)

	local price = Fmt.cash(math.floor(Economy.sellValue(Economy.petIncome(pet) * mult)))
	view.sell.setText(if sure == "sell" then Loc.t("pet_sure_sell") else Loc.t("pet_sell", { cash = price }))
	view.sell.setEnabled(not pet.fav)

	if pet.fav then
		hint = Loc.t("pet_hint_fav")
	elseif full then
		hint = Loc.t("pet_hint_limit", { n = limit })
	elseif storing and #sleeping >= Config.Pen.lodge then
		hint = Loc.t("pet_hint_full")
	elseif blocked and awake then
		hint = Loc.t("pet_hint_pen")
	end
	view.hint.Text = hint
end

--- El número y los adornos de una tarjeta.
local function dress(card: Card, pet: Types.Pet, income: number, zone: number, stored: boolean)
	card.income.Text = `+{Fmt.cash(income)}/s`
	card.income.TextTransparency = if stored then 0.35 else 0
	card.heart.Visible = pet.fav == true
	card.sleep.Visible = stored and not Pen.awake(pet, zone)
	local medal = DuelBook.medal(pet.wins)
	card.medal.Visible = medal > 0
	card.medal.Text = DuelBook.MEDAL_ICONS[medal] or ""
end

local function makeCard(pet: Types.Pet, id: number): Card
	local species = Species.byId[pet.s]
	local root: TextButton = Ui.new("TextButton", {
		Name = "Pet",
		Text = "",
		AutoButtonColor = true,
		BackgroundColor3 = Ui.lighter(Ui.RARITY[species.rarity], 0.55),
	}, { Ui.corner(0.12), Ui.stroke(2.5, if Pen.rare(pet) then Ui.YELLOW else Ui.INK) })
	Specials.preview({
		parent = root,
		size = UDim2.fromScale(0.96, 0.56),
		position = UDim2.fromScale(0.02, 0),
	}, species, pet.m)
	Ui.text({
		Text = Names.pet(pet.s, pet.z, pet.m),
		Size = UDim2.fromScale(0.94, 0.24),
		Position = UDim2.fromScale(0.03, 0.54),
		maxText = 18,
		ZIndex = 3,
		Parent = root,
	})
	local income = Ui.text({
		TextColor3 = Ui.GREEN,
		Size = UDim2.fromScale(0.94, 0.2),
		Position = UDim2.fromScale(0.03, 0.77),
		maxText = 18,
		ZIndex = 3,
		Parent = root,
	})
	local heart = Ui.text({
		Name = "Heart",
		Text = "❤️",
		stroke = false,
		Size = UDim2.fromScale(0.3, 0.24),
		Position = UDim2.fromScale(0.68, 0.02),
		ZIndex = 4,
		Parent = root,
	})
	local sleep = Ui.text({
		Name = "Sleep",
		Text = "💤",
		stroke = false,
		Size = UDim2.fromScale(0.3, 0.24),
		Position = UDim2.fromScale(0.02, 0.02),
		ZIndex = 4,
		Parent = root,
	})
	local medal = Ui.text({
		Name = "Medal",
		stroke = false,
		Size = UDim2.fromScale(0.3, 0.24),
		Position = UDim2.fromScale(0.68, 0.3),
		ZIndex = 4,
		Parent = root,
	})
	root.Activated:Connect(function()
		selected, sure = id, nil
		paintDetail()
	end)
	return { root = root, look = lookOf(pet), income = income, heart = heart, sleep = sleep, medal = medal }
end

--- Pone las tarjetas al día: sólo se crean las que faltan y por tandas.
local function paintList()
	local mine, sleeping = pets(), lodge()
	local shown, mult = earnings()
	local zone = math.max(1, Store.number("zone"))
	local slots = Store.number("slots")
	penTitle.Text = Loc.t("pets_pen", {
		a = #mine,
		b = slots,
		c = Pen.favCount(mine),
		d = Economy.favLimit(Store.number("rebirths"), slots),
	})
	lodgeTitle.Text = Loc.t("pets_lodge", { a = #sleeping, b = Config.Pen.lodge })
	empty.Visible = #sleeping == 0
	fit()

	local seen: { [number]: boolean } = {}
	local made = 0
	local more = false
	local function place(rows: { Types.Pet }, grid: Frame, stored: boolean)
		for index, pet in rows do
			local id = pet.id
			if not id or not Species.byId[pet.s] then
				continue
			end
			seen[id] = true
			local card: Card? = cards[id]
			if card and card.look ~= lookOf(pet) then
				card.root:Destroy()
				card = nil
			end
			if not card then
				if made >= BATCH then
					more = true
					continue
				end
				made += 1
				card = makeCard(pet, id)
				cards[id] = card
			end
			local found = card :: Card
			dress(found, pet, if stored then Economy.petIncome(pet) * mult else shown[index], zone, stored)
			found.root.LayoutOrder = index
			found.root.Parent = grid
		end
	end
	place(mine, penGrid, false)
	place(sleeping, lodgeGrid, true)
	for id, card in cards do
		if not seen[id] then
			card.root:Destroy()
			cards[id] = nil
		end
	end
	return more
end

--- Varios cambios a la vez se pintan una sola vez; cerrada, ninguna.
local function repaint()
	if queued or Panels.current() ~= NAME then
		return
	end
	queued = true
	-- al fotograma siguiente, ya con todos los cambios del mismo envío
	task.delay(0, function()
		queued = false
		if Panels.current() ~= NAME then
			return
		end
		paintDetail()
		if paintList() then
			task.delay(0.03, repaint)
		end
	end)
end

local function confirm(what: string)
	sure = what
	sureToken += 1
	local mine = sureToken
	paintDetail()
	task.delay(SURE, function()
		if sureToken == mine and sure == what then
			sure = nil
			repaint()
		end
	end)
end

local function buildDetail(body: Frame): Detail
	local root = Ui.frame({
		Name = "Detail",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 3,
		Parent = body,
	})
	local preview = Ui.frame({
		Size = UDim2.fromScale(0.4, 0.62),
		Position = UDim2.fromScale(0.02, 0.06),
		BackgroundColor3 = Ui.SOFT,
		Parent = root,
	}, { Ui.corner(0.08) })
	local function line(y: number, height: number, maxText: number, color: Color3?, stroke: boolean?): TextLabel
		return Ui.text({
			stroke = stroke,
			TextColor3 = color or Ui.WHITE,
			Size = UDim2.fromScale(0.54, height),
			Position = UDim2.fromScale(0.44, y),
			maxText = maxText,
			Parent = root,
		})
	end
	local function action(name: string, x: number, color: Color3, onClick: () -> ()): Ui.Button
		local button = Ui.button({
			parent = root,
			text = "",
			color = color,
			size = UDim2.fromScale(0.31, 0.22),
			position = UDim2.fromScale(x, 0.975),
			anchor = Vector2.new(0.5, 1),
			maxText = 28,
			onClick = onClick,
		})
		button.root.Name = name
		return button
	end
	local function current(): (Types.Pet?, boolean)
		local id = selected
		if not id then
			return nil, false
		end
		local mine = pets()
		local at = Pen.find(mine, id)
		if at then
			return mine[at], true
		end
		local bed = Pen.find(lodge(), id)
		return if bed then lodge()[bed] else nil, false
	end
	local fav = action("Fav", 0.17, Ui.PINK, function()
		local pet = current()
		if pet then
			sure = nil
			Net.fire("PetFav", pet.id, not pet.fav)
		end
	end)
	local move = action("Move", 0.5, Ui.BLUE, function()
		local pet, inPen = current()
		if not pet then
			return
		end
		-- guardar uno de una zona cerrada es no poder sacarlo en mucho rato
		if inPen and sure ~= "store" and not Pen.awake(pet, math.max(1, Store.number("zone"))) then
			confirm("store")
			return
		end
		sure = nil
		Net.fire("PetMove", pet.id, if inPen then "lodge" else "pen")
	end)
	local sell = action("Sell", 0.83, Ui.RED, function()
		local pet = current()
		if not pet then
			return
		end
		if sure ~= "sell" and Pen.rare(pet) then
			confirm("sell")
			return
		end
		sure = nil
		Net.fire("PetSell", pet.id)
	end)
	local back = Ui.button({
		parent = root,
		text = "◀",
		color = Ui.BLUE,
		size = UDim2.fromScale(0.11, 0.2),
		position = UDim2.fromScale(0.02, 0.02),
		z = 4,
		onClick = function()
			selected, sure = nil, nil
			paintDetail()
		end,
	})
	back.root.Name = "Back"
	Ui.new("UISizeConstraint", { MinSize = Vector2.new(44, 44), Parent = back.root })
	return {
		root = root,
		preview = preview,
		look = "",
		title = line(0.04, 0.17, 38),
		rarity = line(0.22, 0.1, 24),
		income = line(0.33, 0.12, 30, Ui.GREEN),
		where = line(0.47, 0.11, 24, Ui.INK, false),
		hint = line(0.6, 0.12, 22, Ui.INK, false),
		wins = Ui.text({
			Name = "Wins",
			stroke = false,
			TextColor3 = Ui.INK,
			Size = UDim2.fromScale(0.4, 0.07),
			Position = UDim2.fromScale(0.02, 0.69),
			maxText = 22,
			Parent = root,
		}),
		fav = fav,
		move = move,
		sell = sell,
	}
end

--- Una sección de la lista: título y rejilla.
local function section(order: number): (TextLabel, Frame, UIGridLayout)
	local title = Ui.text({
		Size = UDim2.new(0.98, 0, 0, 26),
		LayoutOrder = order,
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 28,
		ZIndex = 3,
		Parent = list,
	})
	local grid = Ui.frame({
		Size = UDim2.fromScale(0.98, 0),
		BackgroundTransparency = 1,
		LayoutOrder = order + 1,
		ZIndex = 2,
		Parent = list,
	})
	local layout: UIGridLayout = Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(80, 90),
		CellPadding = UDim2.fromOffset(GAP, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirectionMaxCells = COLUMNS,
		Parent = grid,
	})
	return title, grid, layout
end

local function build(body: Frame)
	list = Panels.scroller(body)
	local penLayout: UIGridLayout, lodgeLayout: UIGridLayout
	penTitle, penGrid, penLayout = section(1)
	lodgeTitle, lodgeGrid, lodgeLayout = section(3)
	empty = Ui.text({
		Text = Loc.t("pets_lodge_empty"),
		Size = UDim2.new(0.96, 0, 0, 22),
		LayoutOrder = 5,
		stroke = false,
		TextColor3 = Ui.INK,
		maxText = 20,
		ZIndex = 3,
		Parent = list,
	})
	-- el alto se calcula a mano: así es el mismo antes y después de dibujar las tandas
	fit = function()
		local width = list.AbsoluteSize.X
		if width <= 0 then
			return
		end
		-- en un móvil estrecho, una columna menos: los nombres se tienen que leer
		local columns = if width < NARROW then COLUMNS - 1 else COLUMNS
		local side = math.floor(width * 0.98 / columns) - GAP
		local tall = math.floor(side * 1.1)
		local function size(layout: UIGridLayout, grid: Frame, count: number)
			local rows = math.ceil(count / columns)
			layout.FillDirectionMaxCells = columns
			layout.CellSize = UDim2.fromOffset(side, tall)
			grid.Size = UDim2.new(0.98, 0, 0, math.max(0, rows * (tall + GAP) - GAP))
		end
		size(penLayout, penGrid, #pets())
		size(lodgeLayout, lodgeGrid, #lodge())
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	detail = buildDetail(body)
end

--- Abre la ventana; con `id`, directamente en su ficha.
function PenView.open(id: number?)
	selected, sure = id, nil
	if Panels.current() == NAME then
		repaint()
	else
		Panels.open(NAME)
	end
end

--- La primera vez que se ha quedado un raro sin fijar (para la ayuda).
function PenView.unpinned(): Types.Pet?
	for _, pet in pets() do
		if not pet.fav and Pen.rare(pet) then
			return pet
		end
	end
	return nil
end

function PenView.start()
	Panels.add({
		name = NAME,
		title = function()
			return Loc.t("pets_t")
		end,
		color = Ui.ORANGE,
		size = Vector2.new(0.66, 0.9),
		build = build,
		onOpen = function()
			list.CanvasPosition = Vector2.zero
			-- `current` ya es esta ventana: se pinta en cuanto acabe de abrirse
			repaint()
		end,
		onClose = function()
			selected, sure = nil, nil
		end,
	})
	for _, key in { "pets", "lodge", "slots", "cps", "zone", "rebirths" } do
		Store.on(key, repaint)
	end
end

return PenView
