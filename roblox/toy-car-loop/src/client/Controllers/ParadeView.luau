--!strict
--[[
	El desfile visto por el jugador: los coches que recorren la cinta, con su precio, y la
	tarjeta del que más le conviene. Las posiciones salen de la hora de salida de cada
	coche (no viajan por la red). Los modelos se reciclan y se mueven de golpe.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.Shared
local CarArt = require(Shared.Art.CarArt)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Layout = require(Shared.Util.Layout)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local ParadeRules = require(Shared.Util.Parade)
local Signal = require(Shared.Kit.Signal)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Panels = require(Kit.Panels)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)

--- Un coche dibujado en la cinta: modelo y cartel, que se reciclan juntos.
type View = {
	key: string,
	model: Model,
	root: BasePart,
	gui: BillboardGui,
	pill: Frame,
	price: TextLabel,
	edge: UIStroke,
	title: TextLabel,
	spark: ParticleEmitter?,
	height: number,
	--- lo último pintado, para no tocar la interfaz sin necesidad
	painted: string,
}

--- Un coche comprado que vuela hacia la parcela de quien se lo lleva.
type Flyer = { view: View, from: Vector3, to: Vector3, at: number }

--- Cómo le viene a este jugador un coche de la cinta.
type Verdict = { price: number, affordable: boolean, improves: boolean }

local ParadeView = {}

--- Has comprado: (índice del coche, tamaño, acabado, se queda en la pista, dinero, es nuevo)
ParadeView.Bought = Signal.new() :: Signal.Signal<number, number, number, boolean, number, boolean>

local SPEED = Config.Parade.speed
local LENGTH = Config.World.beltLength
local POOL_MAX = 24
local SPARKS_MAX = 6
local FLIGHT = 0.9
--- cartel de precio: en studs, con unos píxeles de más para que de lejos se lea
local TAG = UDim2.new(11, 24, 4.6, 10)
--- el de lo que aún no puedes pagar: pequeño y apagado, para que no haga ruido
local FAR_TAG = UDim2.new(8, 18, 3.4, 8)

local offers: { [number]: Types.Offer } = {}
local views: { [number]: View } = {}
local pool: { View } = {}
local flyers: { Flyer } = {}
local roots: { BasePart } = {}
local frames: { CFrame } = {}
local sparks = 0

local folder: Folder
local gui: ScreenGui
local card: Frame
local thumb: Frame
local nameText: TextLabel
local rarityText: TextLabel
local rarityPill: Frame
local lineText: TextLabel
local priceText: TextLabel
local priceStrike: Frame
local keyHint: Frame
local newText: TextLabel
local button: Ui.Button

local shown = true
--- con la cámara de carrera, los precios se verían a través del circuito
local tagsHidden = false
local chosen: number? = nil
local chosenAt = 0
local betterSince = 0
local pinnedUntil = 0
local hovering = false
--- compra pedida y aún sin respuesta del servidor
local pending: number? = nil
local pendingAt = 0
local shoutAt = -60
local previewKey = ""
--- el coche de la tarjeta se puede comprar y mejora la pista
local ready = false

local function now(): number
	return workspace:GetServerTimeNow()
end

local function travelled(offer: Types.Offer, clock: number): number?
	return ParadeRules.travelled(offer.born, math.max(clock, offer.born))
end

local function rarityOf(offer: Types.Offer): number
	return table.find(Cars.RARITIES, Cars.list[offer.car].rarity) or 1
end

local function carName(offer: Types.Offer): string
	return Names.car(Cars.list[offer.car].id, offer.size, offer.mutation)
end

local function isRare(offer: Types.Offer): boolean
	return rarityOf(offer) >= 4 or offer.size >= 3 or offer.mutation > 1
end

-- ───────────────────────────── Cuentas ────────────────────────────

local function priceOf(offer: Types.Offer): number
	local perks = Store.get("perks")
	return Economy.salePrice(offer.price, if perks then perks.sale else 0)
end

local function carOf(offer: Types.Offer): Types.Car
	return { c = Cars.list[offer.car].id, z = offer.size, m = offer.mutation }
end

local function judge(offer: Types.Offer): Verdict
	local price = priceOf(offer)
	local garage: { Types.Car } = Store.get("garage") or {}
	local spots = math.max(1, Store.number("spots"))
	local worst = garage[#garage]
	-- con el garaje: el de Nyx vale según los coches que tiene al lado
	local improves = #garage < spots
		or (worst ~= nil and Economy.carValue(carOf(offer)) > Economy.carValue(worst, garage))
	return { price = price, affordable = Store.number("cash") >= price, improves = improves }
end

--- Cuánto más paga una vuelta de la pista con este coche dentro (lo que se ve en las
--- burbujas: sin potenciadores).
local function gainOf(offer: Types.Offer): number
	local up, gates = Store.get("up"), Store.get("gates")
	local garage: { Types.Car } = Store.get("garage") or {}
	if not up or not gates then
		return 0
	end
	local profile: any = {
		engine = up.engine,
		index = Store.get("index") or {},
		rebirths = Store.number("rebirths"),
		perks = Store.get("perks") or { cash = 0 },
		layout = math.max(1, Store.number("layout")),
		gates = gates,
		garage = garage,
	}
	local before = Economy.lapValue(profile)
	profile.garage = table.clone(garage)
	Economy.placeCar(profile.garage, carOf(offer), math.max(1, Store.number("spots")))
	return math.max(0, Economy.lapValue(profile) - before)
end

local function isNewVariant(offer: Types.Offer): boolean
	local index = Store.get("index") or {}
	local seen = index[Cars.list[offer.car].id]
	return seen == nil or not seen[Economy.variantKey(offer.size, offer.mutation)]
end

-- ──────────────────────────── La cinta ────────────────────────────

local function buildView(offer: Types.Offer): View
	local def = Cars.list[offer.car]
	local scale = Cars.SIZES[offer.size].scale
	local pieces = CarArt.pieces(def.id, offer.mutation)
	local height = 0
	for _, piece in pieces do
		height = math.max(height, (piece.p.Y + piece.z.Y / 2) * scale)
	end
	if isRare(offer) then
		-- plato de luz bajo los coches especiales
		local disc: Make.Piece = {
			s = "cyl",
			z = Vector3.new(0.2, 9, 9),
			p = Vector3.new(0, 0.12, 0),
			r = Vector3.new(0, 0, 90),
			c = Cars.MUTATIONS[offer.mutation].color or Ui.RARITY[def.rarity],
			m = Enum.Material.Neon,
			t = 0.45,
			shadow = false,
		}
		table.insert(pieces, disc)
	end
	local model, root = Make.rig("Offer", pieces, scale)
	local board: BillboardGui = Ui.new("BillboardGui", {
		Size = TAG,
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 210,
		Adornee = root,
		Parent = model,
	})
	local title = Ui.text({
		Size = UDim2.fromScale(1, 0.4),
		maxText = 100,
		stroke = 2,
		Parent = board,
	})
	local pill = Ui.frame({
		Size = UDim2.fromScale(0.76, 0.56),
		Position = UDim2.fromScale(0.5, 0.42),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = board,
	}, { Ui.corner(0.45) })
	local edge: UIStroke = Ui.new("UIStroke", { Thickness = 2.5, Parent = pill })
	local price = Ui.text({
		Size = UDim2.fromScale(0.92, 0.9),
		Position = UDim2.fromScale(0.04, 0.05),
		maxText = 100,
		stroke = 2,
		ZIndex = 2,
		Parent = pill,
	})
	return {
		key = `{offer.car}:{offer.size}:{offer.mutation}`,
		model = model,
		root = root,
		gui = board,
		pill = pill,
		price = price,
		edge = edge,
		title = title,
		spark = nil,
		height = height,
		painted = "",
	}
end

local function paintView(offer: Types.Offer, view: View)
	local verdict = judge(offer)
	local waiting = pending == offer.id
	local state = `{verdict.price}:{verdict.affordable}:{waiting}`
	if view.painted == state then
		return
	end
	view.painted = state
	local color = Ui.RARITY[Cars.list[offer.car].rarity]
	view.gui.Size = if verdict.affordable then TAG else FAR_TAG
	view.price.Text = if waiting then "⏳" else Fmt.cash(verdict.price)
	view.price.TextColor3 = if verdict.affordable then Ui.WHITE else Color3.fromRGB(215, 212, 225)
	view.price.TextTransparency = if verdict.affordable then 0 else 0.15
	view.pill.BackgroundColor3 = if verdict.affordable then color else Color3.fromRGB(105, 100, 122)
	view.pill.BackgroundTransparency = if verdict.affordable then 0 else 0.5
	view.edge.Color = if verdict.affordable then Ui.WHITE else color
	view.edge.Transparency = if verdict.affordable then 0 else 0.6
end

local function release(view: View)
	if view.spark then
		view.spark:Destroy()
		view.spark = nil
		sparks -= 1
	end
	if #pool >= POOL_MAX then
		(table.remove(pool, 1) :: View).model:Destroy()
	end
	view.model.Parent = nil
	table.insert(pool, view)
end

local function acquire(offer: Types.Offer): View
	local key = `{offer.car}:{offer.size}:{offer.mutation}`
	local view: View? = nil
	for index, spare in pool do
		if spare.key == key then
			view = table.remove(pool, index) :: View
			break
		end
	end
	local made = view or buildView(offer)
	local rare = isRare(offer)
	made.painted = ""
	made.title.Visible = rare
	if rare then
		made.title.Text = "✨ " .. carName(offer)
		made.title.TextColor3 =
			Ui.lighter(Cars.MUTATIONS[offer.mutation].color or Ui.RARITY[Cars.list[offer.car].rarity], 0.35)
		if sparks < SPARKS_MAX and not Fx.isCalm() then
			local color = Cars.MUTATIONS[offer.mutation].color or Ui.RARITY[Cars.list[offer.car].rarity]
			made.spark = Ui.new("ParticleEmitter", {
				Rate = 7,
				Lifetime = NumberRange.new(0.7, 1.2),
				Speed = NumberRange.new(3, 7),
				SpreadAngle = Vector2.new(180, 180),
				LightEmission = 0.9,
				LightInfluence = 0,
				LockedToPart = true,
				Size = NumberSequence.new(1.2, 0),
				Color = ColorSequence.new(Ui.lighter(color, 0.3), color),
				Parent = made.root,
			})
			sparks += 1
		end
	end
	made.gui.Enabled = not tagsHidden
	made.gui.StudsOffsetWorldSpace = Vector3.new(0, made.height + 2.8, 0)
	paintView(offer, made)
	made.model.Parent = folder
	return made
end

local function drop(id: number)
	offers[id] = nil
	local view = views[id]
	if view then
		views[id] = nil
		release(view)
	end
	if pending == id then
		pending = nil
	end
end

local function moveBelt(clock: number)
	table.clear(roots)
	table.clear(frames)
	local built = 0
	for id, offer in offers do
		local at = travelled(offer, clock)
		if not at then
			drop(id)
			continue
		end
		local view = views[id]
		if not view then
			-- unos pocos por fotograma: la foto inicial no da un tirón
			if built >= 3 then
				continue
			end
			built += 1
			view = acquire(offer)
			views[id] = view
		end
		local frame = Layout.belt(at)
		-- cae a la cinta al entrar y se va por el hueco al final
		if at < 7 then
			frame += Vector3.new(0, (1 - at / 7) ^ 2 * 7, 0)
		elseif at > LENGTH - 6 then
			local out = (at - LENGTH + 6) / 6
			frame = (frame + Vector3.new(0, -out * out * 5, 0)) * CFrame.Angles(-out * 0.9, 0, 0)
		end
		table.insert(roots, view.root)
		table.insert(frames, frame)
	end
	local clockNow = os.clock()
	for index = #flyers, 1, -1 do
		local flyer = flyers[index]
		local t = (clockNow - flyer.at) / FLIGHT
		if t >= 1 then
			Fx.burst(flyer.to, Ui.YELLOW, 14, 1.2)
			release((table.remove(flyers, index) :: Flyer).view)
			continue
		end
		local ease = t * t * (3 - 2 * t)
		local position = flyer.from:Lerp(flyer.to, ease) + Vector3.new(0, math.sin(t * math.pi) * 24, 0)
		table.insert(roots, flyer.view.root)
		table.insert(frames, CFrame.new(position) * CFrame.Angles(0, t * math.pi * 4, 0))
	end
	Make.move(roots, frames)

	local racing = CameraRig.mode() == "race"
	if racing ~= tagsHidden then
		tagsHidden = racing
		for _, view in views do
			view.gui.Enabled = not racing
		end
	end
end

-- ──────────────────────────── La tarjeta ──────────────────────────

local function paintCard()
	local offer = if chosen then offers[chosen] else nil
	card.Visible = shown and offer ~= nil
	ready = false
	if not offer then
		return
	end
	local def = Cars.list[offer.car]
	local verdict = judge(offer)
	local color = Ui.RARITY[def.rarity]
	local key = `{offer.car}:{offer.size}:{offer.mutation}`
	if key ~= previewKey then
		previewKey = key
		local old = thumb:FindFirstChildOfClass("ViewportFrame")
		if old then
			old:Destroy()
		end
		Preview.new(CarArt.pieces(def.id, offer.mutation), {
			parent = thumb,
			size = UDim2.fromScale(1, 1),
			yaw = 38,
		})
	end
	thumb.BackgroundColor3 = Ui.lighter(color, 0.5)
	nameText.Text = carName(offer)
	rarityText.Text = Loc.t("parade_r_" .. def.rarity)
	rarityPill.BackgroundColor3 = color

	local tint = Ui.GREEN
	if not verdict.affordable then
		lineText.Text = Loc.t("parade_short", { cash = Fmt.cash(verdict.price - Store.number("cash")) })
		lineText.TextColor3 = Color3.fromRGB(196, 40, 60)
		tint = Ui.GRAY
	elseif verdict.improves then
		lineText.Text = Loc.t("parade_gain", { cash = Fmt.cash(gainOf(offer)) })
		lineText.TextColor3 = Color3.fromRGB(24, 135, 50)
	else
		lineText.Text = Loc.t(if isNewVariant(offer) then "parade_album" else "parade_no_gain")
		lineText.TextColor3 = Color3.fromRGB(30, 100, 190)
		tint = Ui.BLUE
	end
	ready = verdict.affordable and verdict.improves and pending ~= offer.id
	priceText.Text = Fmt.cash(verdict.price)
	priceStrike.Visible = not verdict.affordable
	button.setColor(tint)
	button.setText(if pending == offer.id then "…" else Loc.t("parade_buy"))
end

local function choose(id: number?, clock: number)
	if id ~= chosen then
		chosen = id
		chosenAt = clock
		betterSince = 0
		if card.Visible and id then
			Ui.pop(card, 1.05)
		end
	end
end

--- El que más conviene; si ninguno mejora la pista y se puede pagar, el más cercano.
--- No salta de uno a otro: el nuevo tiene que ser claramente mejor durante un rato.
local function consider()
	local clock = os.clock()
	local server = now()
	local player = Players.LocalPlayer :: Player
	local character = player.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	local plot = Store.number("plot")
	local reference = if body and body:IsA("BasePart")
		then body.Position.Z
		elseif plot > 0 then Layout.plot(plot).Position.Z
		else 0

	local best: number? = nil
	local bestValue = 0
	local near: number? = nil
	local nearGap = math.huge
	for id, offer in offers do
		local at = travelled(offer, server)
		-- a punto de salirse: ya no da tiempo a pulsar
		if not at or LENGTH - at < SPEED * 1.4 then
			continue
		end
		local verdict = judge(offer)
		if verdict.affordable and verdict.improves then
			local value = Economy.carValue(carOf(offer))
			if value > bestValue then
				best, bestValue = id, value
			end
		end
		local gap = math.abs(at - LENGTH / 2 - reference)
		if gap < nearGap then
			near, nearGap = id, gap
		end
	end

	local current = if chosen then offers[chosen] else nil
	local at = if current then travelled(current, server) else nil
	if not current or not at or LENGTH - at < SPEED * 0.6 then
		choose(best or near, clock)
		return
	end
	if pending == current.id or hovering or clock < pinnedUntil then
		return
	end
	local verdict = judge(current)
	local good = verdict.affordable and verdict.improves
	local want: number? = nil
	local wait, dwell = 0.8, 0.8
	if best and best ~= current.id then
		if not good or bestValue > Economy.carValue(carOf(current)) * 1.15 then
			want, dwell = best, if good then 1.8 else 0.8
		end
	elseif not best and near and near ~= current.id then
		if math.abs(at - LENGTH / 2 - reference) - nearGap > 16 then
			want, wait, dwell = near, 0.4, 2.2
		end
	end
	if not want then
		betterSince = 0
		return
	end
	if betterSince == 0 then
		betterSince = clock
	end
	if clock - betterSince >= wait and clock - chosenAt >= dwell then
		choose(want, clock)
	end
end

local function buy(id: number?)
	local offer = if id then offers[id] else nil
	if not offer or pending then
		return
	end
	if not judge(offer).affordable then
		Sfx.play("deny")
		Ui.pop(lineText, 1.3)
		return
	end
	pending = offer.id
	pendingAt = os.clock()
	button.pop()
	local view = views[offer.id]
	if view then
		paintView(offer, view)
		Ui.pop(view.pill, 1.3)
	end
	paintCard()
	Net.fire("BuyCar", offer.id)
end

--- Coche de la cinta bajo un punto de la pantalla (contra esferas: no gasta física).
local function pick(point: Vector2): number?
	local ray = workspace.CurrentCamera:ScreenPointToRay(point.X, point.Y)
	local best: number? = nil
	-- manda el que queda más cerca del dedo, no el primero que corta el rayo
	local bestMiss = math.huge
	for id, view in views do
		local offset = view.root.Position + Vector3.new(0, view.height / 2 + 1, 0) - ray.Origin
		local along = offset:Dot(ray.Direction)
		if along > 0 and along < 420 then
			local miss = (offset - ray.Direction * along).Magnitude
			if miss < math.max(5.5, view.height * 1.2) and miss < bestMiss then
				best, bestMiss = id, miss
			end
		end
	end
	return best
end

--- Tocar un coche: si mejora la pista se compra; si no, primero se enseña en la tarjeta
--- (así nadie gasta sin querer) y el segundo toque lo compra.
local function touch(id: number)
	local offer = offers[id]
	if not offer then
		return
	end
	local verdict = judge(offer)
	local again = chosen == id and os.clock() < pinnedUntil
	choose(id, os.clock())
	pinnedUntil = os.clock() + 4
	paintCard()
	if verdict.affordable and (verdict.improves or again) then
		buy(id)
	elseif verdict.affordable then
		Sfx.play("click")
		lineText.Text = Loc.t("parade_again")
		Ui.pop(lineText, 1.2)
	else
		Sfx.play("deny")
	end
end

-- ────────────────────────────── Avisos ────────────────────────────

local function announce(offer: Types.Offer)
	local rarity = rarityOf(offer)
	if rarity < 4 and offer.size < 3 then
		return
	end
	local garage: { Types.Car } = Store.get("garage") or {}
	local best = if garage[1] then Cars.indexOf[garage[1].c] else 1
	-- sólo si para este jugador es de verdad algo grande, y de vez en cuando
	if (offer.car < best - 2 and offer.size < #Cars.SIZES) or os.clock() - shoutAt < 20 then
		return
	end
	shoutAt = os.clock()
	Toast.show(Loc.t("parade_rare", { what = carName(offer) }), "epic", "✨")
	Sfx.play("horn")
end

local function celebrateNew()
	newText.Visible = true
	newText.TextTransparency = 0
	newText.Position = UDim2.fromScale(0.5, 0.5)
	Ui.pop(newText, 2)
	Ui.tween(newText, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.fromScale(0.5, 0.36),
		TextTransparency = 1,
	})
	task.delay(1.6, function()
		if newText.TextTransparency > 0.9 then
			newText.Visible = false
		end
	end)
end

local function onBought(car: number, size: number, mutation: number, stays: boolean, cash: number, isNew: boolean)
	local def = Cars.list[car]
	if not def then
		return
	end
	ParadeView.Bought:Fire(car, size, mutation, stays, cash, isNew)
	local rarity = table.find(Cars.RARITIES, def.rarity) or 1
	local big = rarity >= 4 or size >= 3
	Sfx.play("buy")
	if rarity >= 2 or size >= 2 or mutation > 1 then
		Fx.confetti(math.min(70, rarity * 10 + (size - 1) * 10 + (mutation - 1) * 4))
	end
	if isNew then
		celebrateNew()
	end
	if big then
		Sfx.play("jackpot")
	elseif isNew then
		Sfx.play("reveal")
	end
	if not stays then
		Toast.show(Loc.t("parade_to_album", { cash = Fmt.cash(cash) }), "gold", "📔")
	end
	-- cuando el coche aterriza en la pista
	task.delay(FLIGHT, function()
		if stays then
			Sfx.play("place")
		end
	end)
end

local function onSold(id: number, plot: number)
	local offer = offers[id]
	if not offer then
		return
	end
	local mine = plot > 0 and plot == Store.number("plot")
	local wanted = pending == id or chosen == id
	local view = views[id]
	views[id] = nil
	offers[id] = nil
	if pending == id then
		pending = nil
	end
	if chosen == id then
		chosen = nil
		pinnedUntil = 0
	end
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	local home = plots and plots:FindFirstChild(tostring(plot))
	local who = home and home:GetAttribute("OwnerName")
	if view then
		if home then
			view.title.Visible = not mine and type(who) == "string"
			view.title.Text = if type(who) == "string" then who else ""
			view.title.TextColor3 = Ui.YELLOW
			view.gui.Size = UDim2.fromScale(16, 7)
			view.price.Text = if mine then "✔" else "💨"
			view.price.TextColor3 = Ui.WHITE
			view.price.TextTransparency = 0
			view.pill.BackgroundTransparency = 0
			view.pill.BackgroundColor3 = if mine then Ui.GREEN else Ui.ORANGE
			table.insert(flyers, {
				view = view,
				from = view.root.Position,
				to = Layout.plot(plot).Position + Vector3.new(0, 3, 0),
				at = os.clock(),
			})
		else
			release(view)
		end
	end
	if not mine and wanted and type(who) == "string" and who ~= "" then
		Toast.show(Loc.t("parade_lost", { who = who }), "info", "💨")
		Sfx.play("horn", 0.7, 0.7)
	end
	consider()
	paintCard()
end

-- ───────────────────────────── Interfaz ───────────────────────────

local function build()
	gui = Ui.screen("Parade", 15)
	card = Ui.frame({
		Name = "Card",
		Size = UDim2.fromScale(CameraRig.CARD.width, CameraRig.CARD.height),
		Position = UDim2.fromScale(0.5, CameraRig.CARD.bottom),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Ui.PANEL,
		Visible = false,
		Active = true,
		Parent = gui,
	}, { Ui.corner(0.16), Ui.stroke(3.5), Ui.aspect(CameraRig.CARD.ratio) })
	thumb = Ui.frame({
		Size = UDim2.fromScale(0.27, 0.88),
		Position = UDim2.fromScale(0.018, 0.06),
		Parent = card,
	}, { Ui.corner(0.18), Ui.stroke(2.5) })
	local function ink(props: { [string]: any }): TextLabel
		props.TextColor3 = Ui.INK
		props.TextXAlignment = Enum.TextXAlignment.Left
		props.stroke = false
		props.Parent = card
		return Ui.text(props)
	end
	nameText = ink({ Size = UDim2.fromScale(0.4, 0.3), Position = UDim2.fromScale(0.31, 0.05), maxText = 34 })
	rarityPill = Ui.frame({
		Size = UDim2.fromScale(0.27, 0.22),
		Position = UDim2.fromScale(0.31, 0.37),
		Parent = card,
	}, { Ui.corner(0.5), Ui.stroke(2) })
	rarityText = Ui.text({
		Size = UDim2.fromScale(0.9, 0.86),
		Position = UDim2.fromScale(0.05, 0.07),
		maxText = 22,
		stroke = 1.5,
		Parent = rarityPill,
	})
	lineText = ink({ Size = UDim2.fromScale(0.43, 0.32), Position = UDim2.fromScale(0.31, 0.63), maxText = 30 })
	button = Ui.button({
		parent = card,
		text = Loc.t("parade_buy"),
		size = UDim2.fromScale(0.23, 0.88),
		position = UDim2.fromScale(0.75, 0.06),
		onClick = function()
			buy(chosen)
		end,
	})
	button.label.Size = UDim2.fromScale(0.9, 0.46)
	button.label.Position = UDim2.fromScale(0.5, 0.3)
	priceText = Ui.text({
		Size = UDim2.fromScale(0.9, 0.34),
		Position = UDim2.fromScale(0.5, 0.74),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		maxText = 30,
		Parent = button.face,
	})
	priceStrike = Ui.frame({
		Size = UDim2.fromScale(0.7, 0.05),
		Position = UDim2.fromScale(0.5, 0.74),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.WHITE,
		Rotation = -6,
		ZIndex = 5,
		Visible = false,
		Parent = button.face,
	}, { Ui.stroke(1.5) })
	-- como la «F» del turbo: en la esquina de arriba a la izquierda de su botón
	keyHint = Ui.frame({
		Size = UDim2.fromScale(0.072, 0.24),
		Position = UDim2.fromScale(0.745, 0.04),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.INK,
		ZIndex = 6,
		Visible = UserInputService.KeyboardEnabled,
		Parent = card,
	}, { Ui.corner(0.25), Ui.stroke(2, Ui.WHITE) })
	Ui.text({ Text = "E", ZIndex = 7, Parent = keyHint })
	card.MouseEnter:Connect(function()
		hovering = true
	end)
	card.MouseLeave:Connect(function()
		hovering = false
	end)
	newText = Ui.text({
		Text = Loc.t("parade_new"),
		FontFace = Ui.TITLE,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.34, 0.16),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		stroke = 4,
		maxText = 90,
		Visible = false,
		Parent = gui,
	})
end

--- La tarjeta con el botón de comprar.
function ParadeView.card(): GuiObject
	return card
end

--- El botón de comprar de la tarjeta (lo que señala el tutorial).
function ParadeView.buyButton(): GuiObject
	return button.root
end

--- ¿Hay ahora mismo en la tarjeta un coche que mejora la pista y se puede pagar?
function ParadeView.canBuy(): boolean
	-- escondida no cuenta: el tutorial señalaría una tarjeta que no se ve
	return ready and shown
end

--- Esconde la tarjeta (editor, carrera) o la vuelve a enseñar.
function ParadeView.show(on: boolean)
	shown = on
	if card then
		card.Visible = on and chosen ~= nil
	end
end

local function toOffer(row: { number }): Types.Offer
	return { id = row[1], car = row[2], size = row[3], mutation = row[4], price = row[5], born = row[6] }
end

local function refresh()
	for id, view in views do
		local offer = offers[id]
		if offer then
			paintView(offer, view)
		end
	end
	paintCard()
end

local function input()
	local down: InputObject? = nil
	local from = Vector2.zero
	local downAt = 0
	UserInputService.InputBegan:Connect(function(object: InputObject, handled: boolean)
		if handled or Panels.current() then
			return
		end
		if object.KeyCode == Enum.KeyCode.E or object.KeyCode == Enum.KeyCode.ButtonX then
			if card.Visible then
				buy(chosen)
			end
		elseif
			object.UserInputType == Enum.UserInputType.MouseButton1
			or object.UserInputType == Enum.UserInputType.Touch
		then
			down, downAt = object, os.clock()
			from = Vector2.new(object.Position.X, object.Position.Y)
		end
	end)
	-- se compra al levantar el dedo sin haberlo arrastrado: arrastrar gira la cámara
	UserInputService.InputEnded:Connect(function(object: InputObject)
		if object ~= down then
			return
		end
		down = nil
		local point = Vector2.new(object.Position.X, object.Position.Y)
		if shown and os.clock() - downAt < 0.5 and (point - from).Magnitude < 14 then
			local id = pick(point)
			if id then
				touch(id)
			end
		end
	end)
end

function ParadeView.start()
	folder = Instance.new("Folder")
	folder.Name = "Parade"
	folder.Parent = workspace
	build()
	input()
	Net.on("Parade", function(rows: { { number } })
		for id in offers do
			drop(id)
		end
		for _, row in rows do
			offers[row[1]] = toOffer(row)
		end
	end)
	Net.on("Offer", function(row: { number })
		local offer = toOffer(row)
		offers[offer.id] = offer
		announce(offer)
	end)
	Net.on("Sold", onSold)
	Net.on("Bought", onBought)
	for _, key in { "cash", "perks", "garage", "spots", "gates", "up", "index" } do
		Store.on(key, refresh)
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		moveBelt(now())
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		-- sin respuesta (dinero justo, o ya no estaba): el botón vuelve
		if pending and os.clock() - pendingAt > 2 then
			pending = nil
			refresh()
		end
		local before = chosen
		consider()
		if chosen ~= before then
			paintCard()
		elseif chosen then
			card.Visible = shown
		end
	end)
end

return ParadeView
