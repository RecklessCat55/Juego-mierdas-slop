--!strict
--[[
	Los duelos vistos por el jugador (docs/DUELOS.md): el reto que llega, la elección de
	equipo, los tres botones, el choque en el cuenco de la plaza, el resultado y la
	ventana «Duelos». Aquí no se decide nada: se enseña lo que manda el servidor.

	En el cuenco cada cliente pinta UN duelo: el suyo si está peleando y, si no, el que
	el servidor tiene puesto a la vista de todos.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local AnimalArt = require(Shared.Art.AnimalArt)
local Config = require(Shared.Config)
local Contact = require(Shared.Util.Contact)
local DuelBook = require(Shared.Util.DuelBook)
local DuelSim = require(Shared.Util.DuelSim)
local Layout = require(Shared.Util.Layout)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local MedalArt = require(Shared.Art.MedalArt)
local Fmt = require(Shared.Kit.Fmt)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Species = require(Shared.Species)
local TopArt = require(Shared.Art.TopArt)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local BoardView = require(Kit.BoardView)
local Fx = require(Kit.Fx)
local Guide = require(Kit.Guide)
local Panels = require(Kit.Panels)
local Pop = require(Kit.Pop)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Tally = require(Kit.Tally)
local Tips = require(Kit.Tips)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Field = require(script.Parent.Field)
local Launcher = require(script.Parent.Launcher)
local RunView = require(script.Parent.RunView)
local Specials = require(script.Parent.Specials)

local DuelView = {}

local Player = Players.LocalPlayer :: Player
local NAME = "duel"
--- pantallas del juego que sobran mientras se pelea
local HIDDEN = { "Hud", "Launch", "Aim", "Drive", "Feed", "Fever", "FeverRim", "Guide" }
local MOVE_COLORS = { Ui.RED, Ui.BLUE, Ui.ORANGE }
local KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.KeypadOne] = 1,
	[Enum.KeyCode.KeypadTwo] = 2,
	[Enum.KeyCode.KeypadThree] = 3,
}
--- tamaño de los animales en el cuenco (bastante más grandes que en el corral)
local PET_SCALE = { 0.85, 0.98, 1.12, 1.28 }
local TOP_RADIUS = 2.7
--- segundos del choque: carrera, golpe parado y vuelta
local RUSH, HOLD, BACK = 0.3, 0.25, 0.55
--- segundos que se queda el resultado si no se toca
local RESULT = 9
--- hasta aquí se toca a otra persona o la campana
local REACH = 120

type Look = {
	name: string,
	house: boolean,
	top: string,
	s: string,
	z: number,
	m: number,
	wins: number,
	slot: number,
	trait: string,
	used: boolean,
	dizzy: number,
	left: number,
	count: number,
}
type Actor = {
	key: string,
	side: number,
	model: Model,
	root: BasePart,
	topModel: Model,
	topRoot: BasePart,
	height: number,
	--- dónde está y adónde va (studs desde el centro, sobre el eje del cuenco)
	x: number,
	goal: number,
	dizzy: number,
}
type Anim = {
	clock: number,
	hit: { number },
	fell: { boolean },
	used: { string },
	after: { Look },
	from: { number },
	struck: boolean,
}
type Plate = {
	root: Frame,
	who: TextLabel,
	pet: TextLabel,
	trait: TextLabel,
	bar: any,
	dots: TextLabel,
}

--- ─── estado ───
--- "off", "team", "fight" o "result"
local mode = "off"
local token = 0

local folder: Folder
local actors: { Actor? } = {}
local anim: Anim? = nil
local roots: { BasePart } = {}
local frames: { CFrame } = {}
--- lo último que se ha visto del cuenco de todos
local publicSeen = 0

local gui: ScreenGui
local hidden: { ScreenGui } = {}

local inviteCard: Frame
local inviteText: TextLabel
local inviteTime: Frame
local inviteEnds = 0
local inviteLasts = 1

local waitCard: Frame
local waitText: TextLabel
local waitEnds = 0
local waitName: string? = nil

local teamWindow: Frame
local teamTitle: TextLabel
local teamNote: TextLabel
local teamGrid: ScrollingFrame
local teamInfo: TextLabel
local teamReady: Ui.Button
local teamCount = 1
local teamEnds = 0
local teamSent = false
local chosen: { number } = {}

local fightRoot: Frame
local plates: { Plate } = {}
local clock: TextLabel
local status: TextLabel
local verdict: TextLabel
local icons: { TextLabel } = {}
local notes: { TextLabel } = {}
local buttons: { Ui.Button } = {}
local quitSure = 0
local round = 0
local roundEnds = 0
local myMove: number? = nil
local foeChose = false

local resultCard: Frame
local resultTitle: TextLabel
local resultPrize: TextLabel
local resultNote: TextLabel

--- a quién se ha tocado: sale el primero en la ventana
local focus: number? = nil
local list: ScrollingFrame? = nil

local function dueling(): boolean
	return mode ~= "off"
end

local function petName(look: Look): string
	return Names.pet(look.s, look.z, look.m)
end

local function traitText(trait: string): string
	return `{DuelSim.TRAIT_ICONS[trait]} {Loc.t("duel_t_" .. trait)}`
end

local function moveName(move: number): string
	return Loc.t("duel_" .. DuelSim.MOVES[move])
end

-- ──────────────────────────── El cuenco ────────────────────────────

local function spot(side: number, dizzy: number): number
	local direction = if side == 1 then -1 else 1
	-- cuanto más mareado, más cerca del borde
	return direction * (3.8 + (Layout.DUEL_RADIUS - 6.5) * math.clamp(dizzy / Config.Duel.full, 0, 1))
end

local function removeActor(index: number)
	local actor = actors[index]
	if actor then
		Specials.detach(actor.model)
		actor.model:Destroy()
		actor.topModel:Destroy()
		actors[index] = nil
	end
end

local function clearBowl()
	anim = nil
	removeActor(1)
	removeActor(2)
end

local function keyOf(look: Look): string
	return `{look.top}/{look.s}/{look.z}/{look.m}/{look.slot}/{DuelBook.medal(look.wins)}`
end

--- Monta la peonza con su animal encima.
local function makeActor(side: number, look: Look, x: number): Actor
	local species = Species.byId[look.s]
	local pieces = TopArt.pieces(look.top)
	local topScale = TOP_RADIUS / Contact.topRadius(look.top, 1)
	local high = 0
	for _, piece in pieces do
		high = math.max(high, piece.p.Y + math.min(piece.z.X, piece.z.Y) / 2)
	end
	local topModel, topRoot = Make.rig("DuelTop" .. side, pieces, topScale)
	local scale = PET_SCALE[look.z] / math.max(1, (species.look.size or 1) * 0.8)
	local art = MedalArt.add(AnimalArt.pieces(species, look.m), DuelBook.medal(look.wins), AnimalArt.height(species))
	local model, root = Make.rig("DuelPet" .. side, art, scale)
	topModel.Parent, model.Parent = folder, folder
	local center = Layout.duel()
	root.CFrame = CFrame.new(center.X + x, high * topScale, center.Z)
	topRoot.CFrame = CFrame.new(center.X + x, 0, center.Z)
	Specials.attach(model, root, {
		species = species,
		mutation = look.m,
		size = look.z,
		scale = scale,
		radius = Contact.animalRadius(Species.indexOf[look.s], look.z)
			* scale
			/ (Species.SIZES[look.z].scale * Contact.ANIMAL_SCALE),
		walks = false,
	})
	return {
		key = keyOf(look),
		side = side,
		model = model,
		root = root,
		topModel = topModel,
		topRoot = topRoot,
		height = high * topScale,
		x = x,
		goal = spot(side, look.dizzy),
		dizzy = look.dizzy,
	}
end

local function setActor(side: number, look: Look)
	if look.left <= 0 then
		removeActor(side)
		return
	end
	local actor = actors[side]
	if actor and actor.key == keyOf(look) then
		actor.dizzy, actor.goal = look.dizzy, spot(side, look.dizzy)
		return
	end
	removeActor(side)
	-- el que entra salta desde el borde
	actors[side] = makeActor(side, look, if side == 1 then -Layout.DUEL_RADIUS else Layout.DUEL_RADIUS)
end

local function worldAt(x: number, lift: number): Vector3
	local center = Layout.duel()
	return Vector3.new(center.X + x, Layout.duelHeight(math.abs(x)) + lift, center.Z)
end

--- El golpe: se ve, se oye y se nota.
local function impact(now: Anim)
	now.struck = true
	local calm = Fx.isCalm()
	local at = worldAt(0, 4)
	Fx.burst(at, Ui.YELLOW, if calm then 10 else 28, 1.6)
	Sfx.play("hit")
	Sfx.play("wall", 0.8, 0.6)
	if not calm then
		Fx.shake(0.9)
	end
	for side = 1, 2 do
		local above = worldAt(spot(side, 0) * 1.3, 6)
		if now.hit[side] > 0.5 then
			Fx.number(above, `💫 {math.floor(now.hit[side] + 0.5)}`, Ui.YELLOW, 1.2)
		end
		if now.used[side] ~= "" then
			Fx.number(above + Vector3.new(0, 1.8, 0), traitText(now.used[side]) .. "!", Ui.TEAL, 1.1)
			Sfx.play(if now.used[side] == "dodge" then "target" else "crit")
		end
		if now.fell[side] then
			Sfx.play("fall")
		end
	end
end

--- Coloca las dos peonzas en este fotograma.
local function step(dt: number)
	local current = anim
	if current then
		current.clock += dt
		local t = current.clock
		if t >= RUSH and not current.struck then
			impact(current)
		end
		for side = 1, 2 do
			local actor = actors[side]
			if not actor then
				continue
			end
			local touch = if side == 1 then -2.6 else 2.6
			if t < RUSH then
				local p = (t / RUSH) ^ 2
				actor.x = current.from[side] + (touch - current.from[side]) * p
			elseif t < RUSH + HOLD then
				actor.x = touch
			else
				local p = math.min(1, (t - RUSH - HOLD) / BACK)
				local out = if side == 1 then -(Layout.DUEL_RADIUS + 5) else Layout.DUEL_RADIUS + 5
				local target = if current.fell[side] then out else spot(side, current.after[side].dizzy)
				actor.x = touch + (target - touch) * (1 - (1 - p) ^ 2)
			end
		end
		if t >= RUSH + HOLD + BACK then
			anim = nil
			for side = 1, 2 do
				if current.fell[side] then
					removeActor(side)
				end
				setActor(side, current.after[side])
			end
		end
	end
	if not actors[1] and not actors[2] then
		return
	end
	local calm = Fx.isCalm()
	local now = os.clock()
	table.clear(roots)
	table.clear(frames)
	for side = 1, 2 do
		local actor = actors[side]
		if not actor then
			continue
		end
		local lift = 0
		if not current then
			actor.x += (actor.goal - actor.x) * (1 - math.exp(-6 * dt))
		elseif current.fell[side] and current.clock > RUSH + HOLD and not calm then
			-- sale volando del cuenco
			lift = math.sin(math.min(1, (current.clock - RUSH - HOLD) / BACK) * math.pi * 0.8) * 9
		end
		local wobble = (0.05 + actor.dizzy / Config.Duel.full * 0.3) * (if calm then 0.3 else 1)
		local turn = now * (if calm then 2 else 9) + side
		local lean = CFrame.Angles(wobble * math.cos(now * 5 + side), 0, wobble * math.sin(now * 5 + side))
		local base = CFrame.new(worldAt(actor.x, lift)) * lean
		table.insert(roots, actor.topRoot)
		table.insert(frames, base * CFrame.Angles(0, turn, 0))
		-- el animal va montado, de tres cuartos: se le ve la cara y mira a su rival
		local face = (if side == 1 then -1 else 1) * math.pi * 0.74
		local sway = math.sin(now * 3 + side) * (if calm then 0.05 else 0.25)
		local seat = base * CFrame.new(0, actor.height, 0) * CFrame.Angles(0, face + sway, 0)
		table.insert(roots, actor.root)
		table.insert(frames, seat)
	end
	Make.move(roots, frames)
end

--- Un choque en el cuenco: carrera, golpe y cada uno a su sitio.
local function clashBowl(hit: { number }, fell: { boolean }, used: { string }, after: { Look })
	local from = { spot(1, 0), spot(2, 0) }
	for side = 1, 2 do
		local actor = actors[side]
		if actor then
			from[side] = actor.x
			actor.dizzy = after[side].dizzy
		end
	end
	anim = { clock = 0, hit = hit, fell = fell, used = used, after = after, from = from, struck = false }
end

--- El cuenco de todos (sólo si no estoy en uno).
local function public(raw: string)
	if dueling() then
		return
	end
	local ok, data: any = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(data) ~= "table" then
		clearBowl()
		publicSeen = 0
		return
	end
	local fresh = data.n > publicSeen
	publicSeen = data.n
	local clash = data.clash
	if fresh and clash and actors[1] and actors[2] then
		clashBowl(clash.hit, clash.fell, clash.used, { data.a, data.b })
	else
		anim = nil
		setActor(1, data.a)
		setActor(2, data.b)
	end
end

-- ──────────────────────────── Piezas de interfaz ────────────────────────────

local function card(name: string, size: UDim2, position: UDim2, color: Color3): Frame
	return Ui.frame({
		Name = name,
		Size = size,
		Position = position,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = color,
		Visible = false,
		Active = true,
		ZIndex = 2,
		Parent = gui,
	}, { Ui.corner(0.18), Ui.stroke(3) })
end

local function text(parent: Instance, size: UDim2, position: UDim2, maxText: number, color: Color3?): TextLabel
	return Ui.text({
		Size = size,
		Position = position,
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextColor3 = color or Ui.WHITE,
		maxText = maxText,
		ZIndex = 3,
		Parent = parent,
	})
end

--- Un botón de al menos 44 px de lado.
local function button(
	parent: Instance,
	name: string,
	label: string,
	color: Color3,
	size: UDim2,
	position: UDim2,
	onClick: () -> ()
): Ui.Button
	local made = Ui.button({
		parent = parent,
		text = label,
		color = color,
		size = size,
		position = position,
		anchor = Vector2.new(0.5, 0.5),
		z = 4,
		maxText = 40,
		onClick = onClick,
	})
	made.root.Name = name
	Ui.new("UISizeConstraint", { MinSize = Vector2.new(44, 44), Parent = made.root })
	return made
end

-- ──────────────────────────── Reto y espera ────────────────────────────

local function buildCards()
	-- arriba: ni el medidor del tiro ni el volante quedan debajo
	inviteCard = card("Invite", UDim2.fromScale(0.46, 0.17), UDim2.fromScale(0.5, 0.19), Ui.RED)
	Ui.new("UISizeConstraint", { MinSize = Vector2.new(260, 58), Parent = inviteCard })
	inviteText = text(inviteCard, UDim2.fromScale(0.54, 0.7), UDim2.fromScale(0.3, 0.45), 32)
	button(inviteCard, "DuelYes", "✔", Ui.GREEN, UDim2.fromScale(0.19, 0.78), UDim2.fromScale(0.68, 0.47), function()
		inviteCard.Visible = false
		Net.fire("DuelAnswer", true)
	end)
	button(inviteCard, "DuelNo", "✖", Ui.GRAY, UDim2.fromScale(0.17, 0.78), UDim2.fromScale(0.89, 0.47), function()
		inviteCard.Visible = false
		Net.fire("DuelAnswer", false)
	end)
	inviteTime = Ui.frame({
		Size = UDim2.fromScale(0.9, 0.07),
		Position = UDim2.fromScale(0.05, 0.9),
		BackgroundColor3 = Ui.YELLOW,
		ZIndex = 3,
		Parent = inviteCard,
	}, { Ui.corner(0.5) })
	waitCard = card("Wait", UDim2.fromScale(0.42, 0.15), UDim2.fromScale(0.5, 0.19), Ui.PURPLE)
	Ui.new("UISizeConstraint", { MinSize = Vector2.new(250, 54), Parent = waitCard })
	waitText = text(waitCard, UDim2.fromScale(0.72, 0.7), UDim2.fromScale(0.39, 0.5), 30)
	button(waitCard, "DuelCancel", "✖", Ui.GRAY, UDim2.fromScale(0.17, 0.82), UDim2.fromScale(0.88, 0.5), function()
		Net.fire("DuelAsk", "cancel")
	end)
end

-- ──────────────────────────── Elegir equipo ────────────────────────────

local function myPets(): { Types.Pet }
	return Store.get("pets") or {}
end

local function sendTeam()
	if teamSent or #chosen ~= teamCount then
		return
	end
	teamSent = true
	teamReady.setEnabled(false)
	teamReady.setText(Loc.t("duel_ready"))
	Net.fire("DuelTeam", chosen[1], chosen[2], chosen[3])
end

local function paintTeam()
	for _, child in teamGrid:GetChildren() do
		if child:IsA("GuiButton") then
			local id = tonumber((string.gsub(child.Name, "Pick", "")))
			local at = if id then table.find(chosen, id) else nil
			local badge = child:FindFirstChild("Order")
			if badge and badge:IsA("TextLabel") then
				badge.Visible = at ~= nil
				badge.Text = tostring(at or "")
			end
			child.BackgroundColor3 = if at then Ui.lighter(Ui.GREEN, 0.4) else Ui.WHITE
		end
	end
	if not teamSent then
		teamReady.setEnabled(#chosen == teamCount)
		teamReady.setText(Loc.t("duel_go"))
	end
end

local function pick(id: number, pet: Types.Pet)
	local trait = DuelSim.trait(pet.s)
	teamInfo.Text = `{traitText(trait)}: {Loc.t("duel_d_" .. trait)}`
	if teamSent then
		return
	end
	local at = table.find(chosen, id)
	if at then
		table.remove(chosen, at)
	elseif #chosen < teamCount then
		table.insert(chosen, id)
	else
		chosen[#chosen] = id
	end
	Sfx.play("target")
	paintTeam()
end

local function fillTeam()
	for _, child in teamGrid:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local here: { [number]: boolean } = {}
	for index, pet in myPets() do
		local id = pet.id
		local species = Species.byId[pet.s]
		if not id or not species then
			continue
		end
		here[id] = true
		local root: TextButton = Ui.new("TextButton", {
			Name = "Pick" .. id,
			Text = "",
			AutoButtonColor = true,
			BackgroundColor3 = Ui.WHITE,
			LayoutOrder = index,
			ZIndex = 3,
			Parent = teamGrid,
		}, { Ui.corner(0.14), Ui.stroke(3, Ui.RARITY[species.rarity]) })
		Specials.preview({
			parent = root,
			size = UDim2.fromScale(0.96, 0.66),
			position = UDim2.fromScale(0.02, 0),
			z = 3,
		}, species, pet.m)
		local trait = DuelSim.trait(pet.s)
		Ui.text({
			Text = traitText(trait),
			Size = UDim2.fromScale(0.96, 0.3),
			Position = UDim2.fromScale(0.02, 0.68),
			ZIndex = 4,
			maxText = 20,
			Parent = root,
		})
		local medal = DuelBook.medal(pet.wins)
		if medal > 0 or pet.fav then
			Ui.text({
				Text = `{if pet.fav then "❤️" else ""}{DuelBook.MEDAL_ICONS[medal] or ""}`,
				stroke = false,
				Size = UDim2.fromScale(0.45, 0.24),
				Position = UDim2.fromScale(0.53, 0.02),
				ZIndex = 4,
				Parent = root,
			})
		end
		local badge = Ui.text({
			Name = "Order",
			Size = UDim2.fromScale(0.34, 0.34),
			Position = UDim2.fromScale(0.02, 0.02),
			BackgroundTransparency = 0,
			BackgroundColor3 = Ui.GREEN,
			ZIndex = 5,
			Parent = root,
		})
		Ui.corner(0.5).Parent = badge
		root.Activated:Connect(function()
			pick(id, pet)
		end)
	end
	for slot = #chosen, 1, -1 do
		if not here[chosen[slot]] then
			table.remove(chosen, slot)
		end
	end
	paintTeam()
end

local function buildTeam()
	teamWindow = card("Team", UDim2.fromScale(0.78, 0.94), UDim2.fromScale(0.5, 0.03), Ui.RED)
	Ui.corner(0.05).Parent = teamWindow
	teamTitle = text(teamWindow, UDim2.fromScale(0.9, 0.11), UDim2.fromScale(0.5, 0.07), 40, Ui.WHITE)
	teamNote = text(teamWindow, UDim2.fromScale(0.9, 0.07), UDim2.fromScale(0.5, 0.155), 24, Ui.YELLOW)
	local body = Ui.frame({
		Size = UDim2.fromScale(0.96, 0.53),
		Position = UDim2.fromScale(0.02, 0.2),
		BackgroundColor3 = Ui.PANEL,
		ZIndex = 2,
		Parent = teamWindow,
	}, { Ui.corner(0.05) })
	teamGrid = Ui.new("ScrollingFrame", {
		Name = "Grid",
		Size = UDim2.fromScale(0.97, 0.95),
		Position = UDim2.fromScale(0.015, 0.025),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 3,
		Parent = body,
	})
	local layout: UIGridLayout = Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(80, 84),
		CellPadding = UDim2.fromOffset(6, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = teamGrid,
	})
	local function fit()
		local width = teamGrid.AbsoluteSize.X
		if width > 0 then
			local columns = math.max(3, math.min(6, math.floor(width / 90)))
			local side = math.floor((width - 10) / columns) - 6
			-- siempre caben dos filas enteras
			local tall = math.floor((teamGrid.AbsoluteSize.Y - 6) / 2)
			layout.CellSize = UDim2.fromOffset(side, math.clamp(tall, 60, math.floor(side * 0.95)))
		end
	end
	teamGrid:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	teamInfo = text(teamWindow, UDim2.fromScale(0.94, 0.07), UDim2.fromScale(0.5, 0.775), 24)
	teamReady = button(
		teamWindow,
		"DuelReady",
		Loc.t("duel_go"),
		Ui.GREEN,
		UDim2.fromScale(0.44, 0.16),
		UDim2.fromScale(0.5, 0.9),
		sendTeam
	)
end

-- ──────────────────────────── La pelea ────────────────────────────

local function buildPlate(side: number): Plate
	local root = Ui.frame({
		Name = "Plate" .. side,
		Size = UDim2.fromScale(0.31, 0.25),
		Position = UDim2.fromScale(if side == 1 then 0.01 else 0.99, 0.02),
		AnchorPoint = Vector2.new(if side == 1 then 0 else 1, 0),
		BackgroundColor3 = if side == 1 then Ui.BLUE else Ui.RED,
		ZIndex = 2,
		Parent = fightRoot,
	}, { Ui.corner(0.14), Ui.stroke(3) })
	local function line(y: number, height: number, maxText: number, color: Color3?): TextLabel
		return text(root, UDim2.fromScale(0.94, height), UDim2.fromScale(0.5, y), maxText, color)
	end
	return {
		root = root,
		who = line(0.12, 0.2, 24, Ui.YELLOW),
		pet = line(0.33, 0.22, 28),
		trait = line(0.55, 0.22, 26),
		bar = Ui.bar({
			parent = root,
			size = UDim2.fromScale(0.68, 0.2),
			position = UDim2.fromScale(0.03, 0.73),
			color = Ui.ORANGE,
		}),
		dots = text(root, UDim2.fromScale(0.27, 0.2), UDim2.fromScale(0.855, 0.83), 22),
	}
end

local function paintPlate(side: number, look: Look)
	local plate = plates[side]
	plate.who.Text = if side == 1 then Player.DisplayName elseif look.house then Loc.t("duel_house") else look.name
	plate.pet.Text = `{petName(look)} {DuelBook.MEDAL_ICONS[DuelBook.medal(look.wins)] or ""}`
	plate.trait.Text = traitText(look.trait)
	plate.trait.TextTransparency = if look.used then 0.6 else 0
	plate.bar.set(math.clamp(look.dizzy / Config.Duel.full, 0, 1), `💫 {math.floor(look.dizzy)}`)
	plate.dots.Text = string.rep("●", look.left) .. string.rep("○", math.max(0, look.count - look.left))
end

local function paintButtons(open: boolean)
	for move, made in buttons do
		-- la elegida se queda con su color
		made.setEnabled(myMove == move or (open and myMove == nil))
	end
end

local function choose(move: number)
	if mode ~= "fight" or myMove or os.clock() > roundEnds or Panels.current() then
		return
	end
	myMove = move
	Net.fire("DuelMove", round, move)
	Sfx.play("target")
	Ui.pop(buttons[move].root, 1.18)
	paintButtons(true)
end

local function buildFight()
	fightRoot = Ui.frame({
		Name = "Fight",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	plates = { buildPlate(1), buildPlate(2) }
	clock = text(fightRoot, UDim2.fromScale(0.3, 0.1), UDim2.fromScale(0.5, 0.075), 44, Ui.YELLOW)
	button(
		fightRoot,
		"DuelQuit",
		"🏳️",
		Ui.GRAY,
		UDim2.fromScale(0.07, 0.11),
		UDim2.fromScale(0.05, 0.37),
		function()
			-- dos toques: nadie se rinde sin querer
			if os.clock() < quitSure then
				Net.fire("DuelAsk", "quit")
				return
			end
			quitSure = os.clock() + 3
			status.Text = "🏳️ " .. Loc.t("duel_sure_quit")
		end
	)
	for side = 1, 2 do
		local x = if side == 1 then 0.36 else 0.64
		icons[side] = text(fightRoot, UDim2.fromScale(0.17, 0.17), UDim2.fromScale(x, 0.37), 100)
		notes[side] = text(fightRoot, UDim2.fromScale(0.22, 0.07), UDim2.fromScale(x, 0.48), 30)
	end
	verdict = text(fightRoot, UDim2.fromScale(0.6, 0.11), UDim2.fromScale(0.5, 0.605), 48, Ui.YELLOW)
	status = text(fightRoot, UDim2.fromScale(0.6, 0.07), UDim2.fromScale(0.5, 0.685), 30)
	-- tres botones grandes en el centro: fuera del joystick y del botón de saltar
	for move = 1, 3 do
		local made = button(
			fightRoot,
			"Move" .. move,
			"",
			MOVE_COLORS[move],
			UDim2.fromScale(0.182, 0.26),
			UDim2.fromScale(0.5 + (move - 2) * 0.19, 0.855),
			function()
				choose(move)
			end
		)
		local face = made.root
		local function part(value: string, height: number, y: number, maxText: number, color: Color3?)
			Ui.text({
				Text = value,
				Size = UDim2.fromScale(0.94, height),
				Position = UDim2.fromScale(0.5, y),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextColor3 = color or Ui.WHITE,
				maxText = maxText,
				ZIndex = 6,
				Parent = face,
			})
		end
		part(DuelSim.ICONS[move], 0.4, 0.23, 70)
		part(moveName(move), 0.24, 0.54, 30)
		local beaten = DuelSim.BEATS[move]
		part(Loc.t("duel_beats", { x = DuelSim.ICONS[beaten] }), 0.22, 0.77, 24, Ui.YELLOW)
		local key: TextLabel = Ui.text({
			Text = tostring(move),
			Size = UDim2.fromScale(0.16, 0.2),
			Position = UDim2.fromScale(0.03, 0.03),
			maxText = 20,
			ZIndex = 6,
			Visible = not UserInputService.TouchEnabled,
			Parent = face,
		})
		key.Name = "Key"
		buttons[move] = made
	end
end

local function buildResult()
	resultCard = card("Result", UDim2.fromScale(0.54, 0.5), UDim2.fromScale(0.5, 0.04), Ui.PURPLE)
	Ui.corner(0.08).Parent = resultCard
	resultTitle = text(resultCard, UDim2.fromScale(0.92, 0.24), UDim2.fromScale(0.5, 0.16), 64, Ui.YELLOW)
	resultPrize = text(resultCard, UDim2.fromScale(0.92, 0.18), UDim2.fromScale(0.5, 0.4), 44, Ui.GREEN)
	resultNote = text(resultCard, UDim2.fromScale(0.92, 0.14), UDim2.fromScale(0.5, 0.58), 28)
	button(resultCard, "DuelOk", "OK", Ui.GREEN, UDim2.fromScale(0.44, 0.24), UDim2.fromScale(0.5, 0.82), function()
		DuelView.leave()
	end)
end

-- ──────────────────────────── Entrar y salir ────────────────────────────

local function hideGame()
	if #hidden > 0 then
		return
	end
	local screens = Player:WaitForChild("PlayerGui")
	for _, name in HIDDEN do
		local screen = screens:FindFirstChild(name)
		if screen and screen:IsA("ScreenGui") and screen.Enabled then
			screen.Enabled = false
			table.insert(hidden, screen)
		end
	end
end

local function showGame()
	for _, screen in hidden do
		screen.Enabled = true
	end
	table.clear(hidden)
end

--- Vuelve todo a como estaba: pantalla, botones, cámara y cuenco.
function DuelView.leave()
	if mode == "off" then
		return
	end
	mode = "off"
	token += 1
	teamWindow.Visible, fightRoot.Visible, resultCard.Visible = false, false, false
	showGame()
	CameraRig.endDuel()
	clearBowl()
	publicSeen = 0
	local map = workspace:FindFirstChild("Map")
	local home = map and map:FindFirstChild("Duel")
	local raw = home and home:GetAttribute("Show")
	if type(raw) == "string" and raw ~= "" then
		public(raw)
	end
end

--- Lo que pasa antes de pelear: fuera lo que estorbe.
local function enter(next: string)
	mode = next
	token += 1
	inviteCard.Visible, waitCard.Visible, resultCard.Visible = false, false, false
	Panels.close()
	Tips.dismiss()
	Guide.hush()
	Pop.clear()
	Tally.finish()
	RunView.stop()
	hideGame()
end

local function startTeam(info: any)
	enter("team")
	fightRoot.Visible = false
	clearBowl()
	teamCount, teamSent = info.count, false
	teamEnds = os.clock() + info.secs
	chosen = table.clone(info.ids)
	local who = if info.house then Loc.t("duel_house") else info.foe
	teamTitle.Text = Loc.t("duel_pick", { n = info.count, who = who })
	teamNote.Text = if info.house then Loc.t("duel_house_note") else ""
	teamInfo.Text = ""
	teamWindow.Visible = true
	fillTeam()
	Sfx.play("open")
end

--- El plano del cuenco; con el resultado delante se mira más arriba y el cuenco queda abajo.
local function shot(low: boolean)
	local center = Layout.duel()
	local lift = Vector3.new(0, if low then 8 else 0, 0)
	CameraRig.duel(CFrame.lookAt(center + Vector3.new(0, 11, 19) + lift, center + Vector3.new(0, 4, 0) + lift))
end

local function startFight(info: any)
	enter("fight")
	teamWindow.Visible = false
	fightRoot.Visible = true
	clearBowl()
	shot(false)
	setActor(1, info.me)
	setActor(2, info.foe)
	paintPlate(1, info.me)
	paintPlate(2, info.foe)
	round, myMove, roundEnds = 0, nil, 0
	for side = 1, 2 do
		icons[side].Text, notes[side].Text = "", ""
	end
	verdict.Text = "⚔️"
	status.Text = if info.foe.house then Loc.t("duel_house_note") else ""
	clock.Text = ""
	paintButtons(false)
	Sfx.play("nyx")
end

local function onRound(info: any)
	if mode ~= "fight" then
		return
	end
	round, myMove, foeChose = info.n, nil, false
	roundEnds = os.clock() + info.secs
	for side = 1, 2 do
		icons[side].Text, notes[side].Text = "", ""
	end
	verdict.Text = ""
	paintButtons(true)
end

local function onClash(info: any)
	if mode ~= "fight" then
		return
	end
	roundEnds = 0
	myMove = info.mine
	paintButtons(false)
	status.Text = if info.auto then Loc.t("duel_random") else ""
	clock.Text = ""
	for side, move in { info.mine, info.theirs } do
		icons[side].Text = DuelSim.ICONS[move]
		notes[side].Text = moveName(move)
		Ui.pop(icons[side], 1.8)
	end
	clashBowl(info.hit, info.fell, info.used, { info.me, info.foe })
	Sfx.play("charge")
	local mine = token
	task.delay(RUSH, function()
		if mine ~= token then
			return
		end
		verdict.Text = if table.find(info.used, "fly")
			then Loc.t("duel_over")
			elseif info.win > 0 then Loc.t("duel_push")
			elseif info.win < 0 then Loc.t("duel_pushed")
			else Loc.t("duel_tie")
		verdict.TextColor3 = if info.win > 0 then Ui.GREEN elseif info.win < 0 then Ui.RED else Ui.YELLOW
		Ui.pop(verdict, 1.5)
		paintPlate(1, info.me)
		paintPlate(2, info.foe)
	end)
end

local function onEnd(info: any)
	if mode == "off" then
		return
	end
	mode = "result"
	token += 1
	local mine = token
	-- deja ver cómo sale volando el último
	task.delay(if anim then RUSH + HOLD + BACK else 0, function()
		if mine ~= token then
			return
		end
		teamWindow.Visible, fightRoot.Visible = false, false
		resultCard.Visible = true
		shot(true)
		resultTitle.Text = Loc.t("duel_" .. info.result)
		resultTitle.TextColor3 = if info.result == "lose" then Ui.WHITE else Ui.YELLOW
		resultPrize.Text = if info.cash > 0 then `+{Fmt.cash(info.cash)}{if info.cup then "   +1 🏆" else ""}` else ""
		local lines: { string } = {}
		for _, medal in info.medals do
			local who = Names.pet(medal.s, medal.z, medal.m)
			table.insert(lines, Loc.t("duel_medal", { icon = DuelBook.MEDAL_ICONS[medal.medal], who = who }))
		end
		if info.left then
			table.insert(lines, 1, Loc.t("duel_left"))
		elseif not info.paid and not info.quit then
			table.insert(lines, 1, Loc.t("duel_nopay"))
		end
		resultNote.Text = table.concat(lines, " · ")
		Ui.pop(resultTitle, 1.6)
		-- quien gana lo celebra con las partículas de su aura
		local winner = actors[if info.result == "win" then 1 elseif info.result == "lose" then 2 else 0]
		if winner then
			Specials.burst(winner.model)
		end
		if info.result == "win" then
			Sfx.play("jackpot")
			if not Fx.isCalm() then
				Fx.confetti(60)
			end
		else
			Sfx.play(if info.result == "lose" then "fall" else "open")
		end
		task.delay(RESULT, function()
			if mine == token then
				DuelView.leave()
			end
		end)
	end)
end

local function onMessage(what: string, info: any)
	if what == "invite" then
		if dueling() and mode ~= "result" then
			return
		end
		inviteText.Text = Loc.t("duel_invite", { who = info.name })
		inviteEnds, inviteLasts = os.clock() + info.secs, info.secs
		inviteCard.Visible = true
		waitCard.Visible = false
		Ui.pop(inviteCard, 1.15)
		Sfx.play("read")
	elseif what == "uninvite" then
		inviteCard.Visible = false
	elseif what == "wait" then
		waitEnds, waitName = os.clock() + info.secs, info.name
		waitCard.Visible = true
	elseif what == "waitover" then
		waitCard.Visible = false
	elseif what == "team" then
		startTeam(info)
	elseif what == "ready" then
		teamNote.Text = "✔ " .. Loc.t("duel_foe_ready")
	elseif what == "start" then
		startFight(info)
	elseif what == "round" then
		onRound(info)
	elseif what == "picked" then
		foeChose = true
	elseif what == "clash" then
		onClash(info)
	elseif what == "end" then
		onEnd(info)
	elseif what == "cancel" then
		DuelView.leave()
		require(Kit.Toast).show(Loc.t("duel_cancel"), "info", "⚔️")
	end
end

-- ──────────────────────────── La ventana «Duelos» ────────────────────────────

--- Los demás del servidor: el tocado, primero.
local function others(): { Player }
	local found: { Player } = {}
	for _, other in Players:GetPlayers() do
		if other ~= Player then
			table.insert(found, other)
		end
	end
	table.sort(found, function(a: Player, b: Player)
		if (a.UserId == focus) ~= (b.UserId == focus) then
			return a.UserId == focus
		end
		return a.DisplayName < b.DisplayName
	end)
	return found
end

local painted = ""

local function paintPanel()
	local parent = list
	if not parent or Panels.current() ~= NAME then
		return
	end
	local book = Store.get("duels") or { paid = 0, cups = 0 }
	local quiet = (Store.get("settings") or {}).noDuels == true
	local rows: { string } = { `{book.paid}/{book.cups}/{quiet}/{focus}` }
	local found = others()
	for _, other in found do
		table.insert(rows, `{other.UserId}:{other:GetAttribute("Duel")}`)
	end
	local key = table.concat(rows, " ")
	if key == painted then
		return
	end
	painted = key
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local function row(order: number, height: number, color: Color3?): Frame
		return Ui.frame({
			Size = UDim2.new(0.97, 0, 0, height),
			BackgroundColor3 = color or Ui.CARD,
			BackgroundTransparency = if color then 0 else 1,
			LayoutOrder = order,
			ZIndex = 2,
			Parent = parent,
		}, { Ui.corner(0.16) })
	end
	-- qué gana a qué, sin leer
	local rules = row(1, 50)
	for move = 1, 3 do
		local chip = Ui.frame({
			Size = UDim2.fromScale(0.315, 1),
			Position = UDim2.fromScale((move - 1) * 0.342, 0),
			BackgroundColor3 = MOVE_COLORS[move],
			ZIndex = 3,
			Parent = rules,
		}, { Ui.corner(0.2), Ui.stroke(2) })
		local beaten = DuelSim.BEATS[move]
		Ui.text({
			Text = `{DuelSim.ICONS[move]} ▶ {DuelSim.ICONS[beaten]}`,
			Size = UDim2.fromScale(0.94, 0.6),
			Position = UDim2.fromScale(0.03, 0.02),
			ZIndex = 4,
			Parent = chip,
		})
		Ui.text({
			Text = moveName(move),
			Size = UDim2.fromScale(0.94, 0.36),
			Position = UDim2.fromScale(0.03, 0.62),
			ZIndex = 4,
			maxText = 20,
			Parent = chip,
		})
	end
	local info = row(2, 24)
	Ui.text({
		Text = `{Loc.t("duel_today", { n = book.paid, max = Config.Duel.daily })}   {Loc.t("duel_cups", {
			n = book.cups,
		})}`,
		TextColor3 = Ui.INK,
		stroke = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		maxText = 22,
		Parent = info,
	})
	local function wide(order: number, name: string, label: string, color: Color3, onClick: () -> ())
		local holder = row(order, 52)
		button(holder, name, label, color, UDim2.fromScale(0.9, 1), UDim2.fromScale(0.5, 0.5), onClick)
	end
	wide(3, "DuelAny", Loc.t("duel_any"), Ui.GREEN, function()
		Panels.close()
		Net.fire("DuelAsk", "any")
	end)
	if #found == 0 then
		local alone = row(4, 26)
		Ui.text({
			Text = Loc.t("duel_alone"),
			TextColor3 = Ui.INK,
			stroke = false,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
			maxText = 22,
			Parent = alone,
		})
	end
	for index, other in found do
		local holder = row(4 + index, 52, if other.UserId == focus then Ui.lighter(Ui.YELLOW, 0.3) else Ui.SOFT)
		Ui.text({
			Text = other.DisplayName,
			TextColor3 = Ui.INK,
			stroke = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.52, 0.6),
			Position = UDim2.fromScale(0.04, 0.2),
			ZIndex = 3,
			maxText = 28,
			Parent = holder,
		})
		local state = other:GetAttribute("Duel") or "busy"
		local made = button(
			holder,
			"Ask" .. other.UserId,
			Loc.t(if state == "free" then "duel_ask" elseif state == "off" then "duel_off" else "duel_busy"),
			if state == "free" then Ui.RED else Ui.GRAY,
			UDim2.fromScale(0.4, 0.92),
			UDim2.fromScale(0.77, 0.5),
			function()
				if other:GetAttribute("Duel") == "free" then
					Panels.close()
					Net.fire("DuelAsk", "player", other.UserId)
				end
			end
		)
		made.setEnabled(state == "free")
	end
	wide(
		100,
		"DuelQuiet",
		Loc.t(if quiet then "duel_quiet_on" else "duel_quiet_off"),
		if quiet then Ui.PURPLE else Ui.GRAY,
		function()
			Net.fire("SetSetting", "noDuels", not quiet)
		end
	)
end

-- ──────────────────────────── Tocar el mundo ────────────────────────────

--- ¿Hay otra persona o la campana bajo ese punto? (UserId, o 0 = campana)
local function under(point: Vector2): number?
	if dueling() or Panels.current() or not CameraRig.isFree() or Launcher.isCharging() then
		return nil
	end
	if Store.get("fighting") == true or RunView.isPlaying() then
		return nil
	end
	local ray = workspace.CurrentCamera:ScreenPointToRay(point.X, point.Y)
	local best: number? = nil
	local nearest = REACH
	local function try(center: Vector3, radius: number, id: number)
		local offset = center - ray.Origin
		local along = offset:Dot(ray.Direction)
		if along > 0 and along < nearest and (offset - ray.Direction * along).Magnitude < radius then
			best, nearest = id, along
		end
	end
	try(Layout.bell() + Vector3.new(0, 5, 0), 4.5, 0)
	for _, other in Players:GetPlayers() do
		local character = other ~= Player and other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			try(root.Position, 3, other.UserId)
		end
	end
	return best
end

local function watchTaps()
	local claimed = Launcher.claimed
	Launcher.claimed = function(point: Vector3): boolean
		return claimed(point) or under(Vector2.new(point.X, point.Y)) ~= nil
	end
	local tap: { input: InputObject, at: Vector3, clock: number, id: number }? = nil
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		local move = KEYS[input.KeyCode]
		if move and not handled then
			choose(move)
			return
		end
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		tap = nil
		if handled then
			return
		end
		local id = under(Vector2.new(input.Position.X, input.Position.Y))
		if id and Field.pick(Vector2.new(input.Position.X, input.Position.Y)) == nil then
			tap = { input = input, at = input.Position, clock = os.clock(), id = id }
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local began = tap
		if not began or began.input ~= input then
			return
		end
		tap = nil
		if (input.Position - began.at).Magnitude <= 16 and os.clock() - began.clock <= 0.5 and not Panels.current() then
			focus = if began.id ~= 0 then began.id else nil
			Panels.open(NAME)
		end
	end)
end

--- Los relojes de las tarjetas, la elección y el choque.
local function tick()
	local now = os.clock()
	if inviteCard.Visible then
		local left = math.max(0, inviteEnds - now)
		inviteTime.Size = UDim2.fromScale(0.9 * left / inviteLasts, 0.07)
		inviteCard.Visible = left > 0
	end
	if waitCard.Visible then
		local left = math.max(0, math.ceil(waitEnds - now))
		waitText.Text = if waitName
			then Loc.t("duel_waiting", { who = waitName, n = left })
			else Loc.t("duel_searching", { n = left })
	end
	if mode == "team" then
		local left = math.max(0, math.ceil(teamEnds - now))
		if not teamSent then
			teamReady.setText(`{Loc.t("duel_go")} {left}`)
			-- antes de que acabe el plazo sale lo que haya elegido entero
			if teamEnds - now < 0.6 then
				sendTeam()
			end
		end
	elseif mode == "fight" and roundEnds > 0 then
		local left = math.max(0, math.ceil(roundEnds - now))
		clock.Text = if left > 0 then tostring(left) else ""
		if os.clock() >= quitSure then
			local line = if myMove then Loc.t("duel_chosen") else Loc.t("duel_choose", { n = left })
			status.Text = if foeChose then `{line} · {Loc.t("duel_foe_chosen")}` else line
		end
	end
end

function DuelView.start()
	folder = Instance.new("Folder")
	folder.Name = "Duelists"
	folder.Parent = workspace
	-- por encima del recuento y por debajo de los avisos
	gui = Ui.screen("Duel", 50)
	buildCards()
	buildTeam()
	buildFight()
	buildResult()
	Net.on("Duel", onMessage)
	Panels.add({
		name = NAME,
		title = function()
			return Loc.t("duel_t")
		end,
		color = Ui.RED,
		size = Vector2.new(0.6, 0.9),
		build = function(body: Frame)
			list = Panels.scroller(body)
		end,
		onOpen = function()
			painted = ""
			task.defer(paintPanel)
		end,
		onClose = function()
			focus = nil
		end,
	})
	watchTaps()
	Store.on("pets", function()
		if mode == "team" then
			fillTeam()
		end
	end)
	local home = workspace:WaitForChild("Map"):WaitForChild("Duel")
	-- el cartel de la campana
	local bell = home:WaitForChild("Bell")
	local sign: BillboardGui = Ui.new("BillboardGui", {
		Name = "DuelSign",
		Size = UDim2.fromScale(9, 2.4),
		StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0),
		MaxDistance = 110,
		LightInfluence = 0,
		Adornee = bell,
		Parent = bell,
	})
	Ui.text({ Text = "⚔️ " .. Loc.t("duel_btn"), maxText = 60, Parent = sign })
	home:GetAttributeChangedSignal("Show"):Connect(function()
		public(home:GetAttribute("Show") :: string)
	end)
	public(home:GetAttribute("Show") :: string)
	task.spawn(function()
		BoardView.ranking(home:WaitForChild("Cups"), "cups", Loc.t("board_cups"), function(value: number): string
			return `{math.floor(value + 0.5)} 🏆`
		end)
	end)
	RunService.Heartbeat:Connect(step)
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since < 0.1 then
			return
		end
		since = 0
		tick()
		paintPanel()
	end)
end

return DuelView
