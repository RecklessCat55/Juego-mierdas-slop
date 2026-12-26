--!strict
--[[
	Lo que se ve de la Fiebre (docs/DOPAMINA.md §1): el medidor con llama junto al
	dinero, lo que cambia en cada nivel y el mundo de la Fiebre. La cuenta se predice
	con el mismo Hype que usa el servidor, y el servidor confirma. De paso, los
	momentos grandes que no son de una tirada: comprar, renacer.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cheer = require(Shared.Util.Cheer)
local Hype = require(Shared.Kit.Hype)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Net = require(Shared.Kit.Net)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Pop = require(Kit.Pop)
local Sfx = require(Kit.Sfx)
local Show = require(Kit.Show)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Field = require(script.Parent.Field)
local SkyView = require(script.Parent.SkyView)
local Stage = require(script.Parent.Stage)

local FeverView = {}

local COLORS = {
	[0] = Color3.fromRGB(150, 146, 168),
	Color3.fromRGB(255, 225, 80),
	Color3.fromRGB(255, 140, 40),
	Color3.fromRGB(255, 70, 60),
	Color3.fromRGB(255, 80, 200),
	Color3.fromRGB(190, 110, 255),
}
local FIRE = ColorSequence.new(Color3.fromRGB(255, 230, 90), Color3.fromRGB(255, 60, 30))
local RAINBOW: { ColorSequence } = {}
for index = 0, 11 do
	RAINBOW[index + 1] =
		ColorSequence.new(Color3.fromHSV(index / 12, 0.85, 1), Color3.fromHSV((index / 12 + 0.3) % 1, 0.85, 1))
end
local DOTS, STRIPES, GLOWS, SCARED, LINES = 12, 12, 12, 1, 10
local DRIVE_EVERY = 300

local state = Hype.new()
local volley = Cheer.volley()
local joined = os.clock()
local shown = 0
local auto = false
local melody = 0
local nudged = -math.huge
local where: (() -> (Vector3?, number))? = nil

local gui: ScreenGui
local meter: Frame
local fill: Frame
local flame: TextLabel
local title: TextLabel
local titleUntil = 0
local dots: { Frame } = {}
local edges: { Frame } = {}
local lines: { Frame } = {}
local glows: { Part } = {}
local stripes: { Part } = {}
local scared: { { anchor: Attachment, gui: BillboardGui } } = {}
local columns: { [number]: Part } = {}
local grade: ColorCorrectionEffect
local folder: Folder
local glowAt, glowNext, scanNext, beatNext, beat = 0, 0, 0, 0, 0
local world = false
--- cuánto se ven ya las franjas (entran fundidas)
local rise = 0

function FeverView.level(): number
	return state.level
end

function FeverView.value(): number
	return state.value
end

function FeverView.isFever(): boolean
	return Hype.isFever(state, workspace:GetServerTimeNow())
end

local function time(): number
	return workspace:GetServerTimeNow()
end

--- La estela de una peonza según el nivel; `base` es la suya.
function FeverView.trail(level: number, base: ColorSequence): ColorSequence
	if level >= 4 then
		return RAINBOW[if Fx.isCalm() then 1 else math.floor(os.clock() * 10) % #RAINBOW + 1]
	end
	return if level >= 2 then FIRE else base
end

local function say(text: string, color: Color3, seconds: number)
	title.Text = text
	title.TextColor3 = color
	title.Visible = true
	titleUntil = os.clock() + seconds
end

local function setWorld(on: boolean)
	if world == on then
		return
	end
	world = on
	rise = 0
	local seconds = if Fx.isCalm() then 1.5 else 0.4
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
	Ui.tween(grade, info, {
		TintColor = if on then Color3.fromRGB(215, 185, 255) else Color3.new(1, 1, 1),
		Saturation = if on then 0.35 else 0,
	})
	SkyView.fever(on, seconds)
	for _, stripe in stripes do
		stripe.Parent = if on then folder else nil
	end
	for _, dot in dots do
		dot.Visible = on
	end
end

--- Pone a la vista el nivel actual (sólo al cambiar).
local function paint()
	local level = state.level
	if level == shown then
		return
	end
	local up = level > shown
	shown = level
	fill.BackgroundColor3 = COLORS[level]
	flame.Size = UDim2.fromScale(1.6 + level * 0.45, 0.16 + level * 0.035)
	flame.TextTransparency = if level == 0 then 0.5 else 0
	for _, edge in edges do
		if level >= 2 and not edge.Visible then
			edge.BackgroundTransparency = 1
			Ui.tween(edge, TweenInfo.new(if Fx.isCalm() then 1.5 else 0.4), { BackgroundTransparency = 0 })
		end
		edge.Visible = level >= 2
	end
	Sfx.musicSpeed(if level >= 4 then 1.06 elseif level >= 2 then 1.03 else 1)
	CameraRig.lift(if level >= 2 then 3 else 0)
	Pop.floor(if level >= 4 then 5 else 1)
	setWorld(level == 5)
	if not up then
		return
	end
	say(Loc.t("hype_" .. level), COLORS[level], 1.6)
	Sfx.play("combo_up", Sfx.note(level * 2))
	if level < 5 then
		Show.mark(2, "hype")
		return
	end
	melody = 0
	Show.big(4, 1.4, function(small: boolean)
		Show.mark(4, "fever")
		Pop.word(Loc.t("hype_5"), "giant", { quiet = small })
		Sfx.play("jackpot")
		Fx.confetti()
	end)
end

--- Un suceso de la tirada propia: los mismos puntos que cuenta el servidor.
function FeverView.event(event: Types.RunEvent, animal: Types.Animal?, driven: boolean)
	local points = Cheer.points(event, animal, volley)
	if points <= 0 then
		return
	end
	if not Store.get("fevered") then
		points *= Cheer.rookie(os.clock() - joined)
	end
	-- la primera Fiebre se concede siempre, también en automático
	auto = Store.get("auto") == true and not driven and Store.get("fevered") == true
	state.hold = not Store.get("fevered")
	local now = time()
	Hype.feed(state, points, now, auto)
	paint()
	if Hype.isFever(state, now) then
		-- cada golpe, la nota siguiente
		Sfx.play("upgrade", Sfx.note(melody % 14), 0.5)
		melody += 1
	elseif auto and state.value >= Hype.AUTO_CAP and os.clock() - nudged >= DRIVE_EVERY then
		nudged = os.clock()
		say(Loc.t("hype_drive"), COLORS[4], 4)
		Show.mark(2, "drive")
		Ui.pop(flame, 1.4)
	end
end

--- Lo que dice el servidor manda; la predicción va un poco por delante.
local function confirm(value: number, fever: number, level: number)
	local now = time()
	if fever > now then
		state.value, state.fever, state.level = 100, fever, 5
	elseif state.fever > now then
		-- el servidor no la ha visto pasado un rato: no la hay
		if state.fever - now < Hype.FEVER - 2 then
			state.fever, state.value, state.level = 0, value, level
		end
	elseif math.abs(value - state.value) > 25 then
		state.value, state.level = math.min(value, Hype.AUTO_CAP), math.min(level, 4)
		state.at, state.seen = now, now
	end
	paint()
end

--- El punto de la peonza propia (nil sin tirada) y su rumbo.
function FeverView.follow(pose: () -> (Vector3?, number))
	where = pose
end

local function column(userId: number, position: Vector3?)
	local part = columns[userId]
	if not position then
		if part then
			part:Destroy()
			columns[userId] = nil
		end
		return
	end
	if not part then
		part = Make.part({
			name = "FeverColumn",
			shape = "cyl",
			size = Vector3.new(70, 3, 3),
			cframe = CFrame.identity,
			color = COLORS[5],
			material = Enum.Material.Neon,
			transparency = 0.55,
			shadow = false,
			parent = folder,
		})
		columns[userId] = part
	end
	(part :: Part).CFrame = CFrame.new(position.X, 35, position.Z) * CFrame.Angles(0, 0, math.pi / 2)
end

--- Columnas sobre quienes están en Fiebre; `topAt` dice dónde va su peonza.
local topAt: ((userId: number) -> Vector3?)? = nil
function FeverView.others(find: (userId: number) -> Vector3?)
	topAt = find
end

local function stepOthers()
	for _, player in Players:GetPlayers() do
		if player == Players.LocalPlayer then
			continue
		end
		local position: Vector3? = nil
		if player:GetAttribute("Hype") == 5 then
			local find = topAt
			if find then
				position = find(player.UserId)
			end
			if not position then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				position = if root and root:IsA("BasePart") then root.Position else nil
			end
		end
		column(player.UserId, position)
	end
end

local function stepScared(position: Vector3, heading: number)
	local ahead = Vector3.new(math.sin(heading), 0, math.cos(heading))
	local used = 0
	for id in Field.animals do
		if used >= SCARED then
			break
		end
		local at = Field.positionOf(id)
		if at then
			local to = at - position
			if to.Magnitude < 34 and to.Magnitude > 4 and to.Unit:Dot(ahead) > 0.6 then
				used += 1
				scared[used].anchor.WorldPosition = at + Vector3.new(0, 7, 0)
				scared[used].gui.Enabled = true
			end
		end
	end
	for index = used + 1, SCARED do
		scared[index].gui.Enabled = false
	end
end

local function step(dt: number)
	state.hold = not Store.get("fevered")
	Hype.step(state, time())
	paint()
	local now = os.clock()
	local level = state.level
	fill.Size = UDim2.fromScale(1, math.clamp(state.value / 100, 0, 1))
	if title.Visible and now > titleUntil then
		title.Visible = false
	end
	local position: Vector3? = nil
	local heading = 0
	if where then
		position, heading = where()
	end
	local calm = Fx.isCalm()
	for index, line in lines do
		local on = level >= 3 and position ~= nil and not calm
		line.Visible = on
		if on then
			local k = (now * 2.2 + index * 0.37) % 1
			local angle = index / LINES * math.pi * 2 + 0.3
			local far = 0.36 + k * 0.2
			line.Position = UDim2.fromScale(0.5 + math.cos(angle) * far, 0.5 + math.sin(angle) * far)
			line.Rotation = math.deg(math.atan2(math.sin(angle) * 0.56, math.cos(angle)))
			line.BackgroundTransparency = 0.35 + k * 0.6
		end
	end
	glowNext -= dt
	if level >= 3 and position and glowNext <= 0 then
		glowNext = 0.09
		glowAt = glowAt % GLOWS + 1
		local glow = glows[glowAt]
		glow.Color = if level >= 4 then Color3.fromHSV(now * 0.7 % 1, 0.8, 1) else COLORS[level]
		glow.CFrame = CFrame.new(position.X, 0.22 + glowAt * 0.005, position.Z) * CFrame.Angles(0, 0, math.pi / 2)
		glow.Transparency = 0.35
	end
	for _, glow in glows do
		if glow.Transparency < 1 then
			glow.Transparency = math.min(1, glow.Transparency + dt * 0.7)
		end
	end
	scanNext -= dt
	if scanNext <= 0 then
		scanNext = 0.15
		if level >= 3 and position then
			stepScared(position, heading)
		else
			for _, sign in scared do
				sign.gui.Enabled = false
			end
		end
		stepOthers()
	end
	if level < 5 then
		return
	end
	rise = math.min(1, rise + dt / (if calm then 1.5 else 0.4))
	local left = math.max(0, state.fever - time()) / Hype.FEVER
	for index, dot in dots do
		dot.Visible = index <= math.ceil(left * DOTS)
	end
	-- las franjas laten con la música, 15 veces por segundo
	beatNext -= dt
	if beatNext <= 0 then
		beatNext = 1 / 15
		beat += (math.clamp(Sfx.loudness() / 400, 0, 1) - beat) * 0.35
		local centre = position or Vector3.zero
		local hue = if calm then 0.75 else now * 0.25 % 1
		for index, stripe in stripes do
			stripe.Color = Color3.fromHSV((hue + index / STRIPES) % 1, 0.85, 1)
			stripe.Transparency = 1 - (if calm then 0.3 else 0.3 + beat * 0.3) * rise
			stripe.CFrame = CFrame.new(0, 0.18, (centre.Z // 14) * 14 + (index - 3) * 14)
		end
	end
end

--- Onda que sale del botón de la mejora y otra que recorre la peonza.
local function wave(button: GuiObject, color: Color3)
	local ring = Ui.frame({
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			button.AbsolutePosition.X + button.AbsoluteSize.X / 2 - gui.AbsolutePosition.X,
			button.AbsolutePosition.Y + button.AbsoluteSize.Y / 2 - gui.AbsolutePosition.Y
		),
		Size = UDim2.fromOffset(20, 20),
		Parent = gui,
	}, { Ui.corner(0.5) })
	local edge: UIStroke = Ui.new("UIStroke", { Thickness = 6, Color = color, Parent = ring })
	local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad)
	Ui.tween(ring, info, { Size = UDim2.fromOffset(190, 190) })
	Ui.tween(edge, info, { Transparency = 1 })
	task.delay(0.4, function()
		ring:Destroy()
	end)
	local position = where and where()
	if not position then
		local character = (Players.LocalPlayer :: Player).Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		position = if root and root:IsA("BasePart") then root.Position else nil
	end
	if position then
		Stage.ring(position, 1, 14, color, 0.45)
		Fx.burst(position + Vector3.new(0, 2, 0), color, 14, 0.9)
	end
end

local UPGRADE_COLORS = { power = Ui.RED, spin = Ui.ORANGE, magnet = Ui.PURPLE, pen = Ui.TEAL }

local function watch(button: (id: string) -> GuiObject)
	local levels: { [string]: number } = {}
	Store.on("up", function(up: { [string]: number })
		for id, level in up do
			local before = levels[id]
			levels[id] = level
			if before and level > before then
				local target = button(id)
				wave(target, (UPGRADE_COLORS :: any)[id] or Ui.GREEN)
				Show.mark(3, "upgrade")
				if level - before >= 2 then
					Show.levels(target, level - before, function(count: number): string
						return Loc.t("levels_up", { n = count })
					end)
				end
			end
		end
	end)
	Store.on("rebirths", function(value: number, old: number?)
		if old and value > old then
			Show.big(5, 2.2, function()
				Show.mark(5, "rebirth")
				local character = (Players.LocalPlayer :: Player).Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					for index = 1, 5 do
						task.delay(index * 0.18, function()
							Stage.ring(root.Position, 1, 12 + index * 9, COLORS[index], 0.6)
							Fx.burst(root.Position + Vector3.new(0, index * 3, 0), COLORS[index], 30, 2)
						end)
					end
				end
				Sfx.play("jackpot")
				Fx.confetti(60)
			end)
		end
	end)
end

local function build()
	gui = Ui.screen("Fever", 12)
	-- los bordes y las líneas llegan hasta el filo de la pantalla
	local rim = Ui.screen("FeverRim", 4)
	rim.IgnoreGuiInset = true
	rim.ScreenInsets = Enum.ScreenInsets.None
	meter = Ui.frame({
		Size = UDim2.fromScale(0.022, 0.27),
		Position = UDim2.fromScale(0.183, 0.35),
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.25,
		Parent = gui,
	}, { Ui.corner(0.45), Ui.stroke(2.5) })
	fill = Ui.frame({
		Size = UDim2.fromScale(1, 0),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = COLORS[0],
		Parent = meter,
	}, { Ui.corner(0.45) })
	flame = Ui.text({
		Text = "🔥",
		Size = UDim2.fromScale(1.6, 0.16),
		Position = UDim2.fromScale(0.5, -0.04),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextTransparency = 0.5,
		stroke = false,
		ZIndex = 3,
		maxText = 80,
		Parent = meter,
	})
	title = Ui.text({
		Size = UDim2.fromScale(0.16, 0.06),
		Position = UDim2.fromScale(0.215, 0.42),
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
		maxText = 34,
		stroke = 3,
		Parent = gui,
	})
	for index = 1, DOTS do
		local angle = index / DOTS * math.pi * 2 - math.pi / 2
		dots[index] = Ui.frame({
			Size = UDim2.fromOffset(9, 9),
			Position = UDim2.new(0.5, math.cos(angle) * 30, -0.04, math.sin(angle) * 30),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ui.YELLOW,
			Visible = false,
			ZIndex = 4,
			Parent = meter,
		}, { Ui.corner(0.5) })
	end
	-- bordes cálidos: cuatro franjas que se funden hacia dentro
	local function edge(size: UDim2, at: UDim2, anchor: Vector2, turn: number)
		local frame = Ui.frame({
			Size = size,
			Position = at,
			AnchorPoint = anchor,
			BackgroundColor3 = Color3.fromRGB(255, 110, 30),
			Visible = false,
			ZIndex = 0,
			Parent = rim,
		})
		Ui.new("UIGradient", { Rotation = turn, Transparency = NumberSequence.new(0.45, 1), Parent = frame })
		table.insert(edges, frame)
	end
	edge(UDim2.fromScale(0.09, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0), 0)
	edge(UDim2.fromScale(0.09, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180)
	edge(UDim2.fromScale(1, 0.12), UDim2.fromScale(0, 0), Vector2.new(0, 0), 90)
	edge(UDim2.fromScale(1, 0.12), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270)
	for index = 1, LINES do
		lines[index] = Ui.frame({
			Size = UDim2.fromScale(0.09, 0.006),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ui.WHITE,
			Visible = false,
			ZIndex = 0,
			Parent = rim,
		}, { Ui.corner(0.5) })
	end
	folder = Instance.new("Folder")
	folder.Name = "Fever"
	folder.Parent = workspace
	for index = 1, GLOWS do
		glows[index] = Make.part({
			name = "Glow",
			shape = "cyl",
			size = Vector3.new(0.1, 9, 9),
			cframe = CFrame.new(0, -60, 0),
			color = COLORS[3],
			material = Enum.Material.Neon,
			transparency = 1,
			shadow = false,
			parent = folder,
		})
	end
	for index = 1, STRIPES do
		stripes[index] = Make.part({
			name = "Stripe",
			size = Vector3.new(120, 0.1, 7),
			cframe = CFrame.new(0, -60, 0),
			color = COLORS[5],
			material = Enum.Material.Neon,
			transparency = 0.7,
			shadow = false,
		})
	end
	for index = 1, SCARED do
		local anchor = Instance.new("Attachment")
		anchor.Name = "Scared"
		anchor.Parent = workspace.Terrain
		local board: BillboardGui = Ui.new("BillboardGui", {
			Size = UDim2.fromScale(4, 4),
			AlwaysOnTop = true,
			LightInfluence = 0,
			Enabled = false,
			Adornee = anchor,
			Parent = anchor,
		})
		Ui.text({ Text = "😱", stroke = false, maxText = 60, Parent = board })
		scared[index] = { anchor = anchor, gui = board }
	end
	grade = Ui.new("ColorCorrectionEffect", { Name = "FeverGrade", Parent = Lighting })
end

function FeverView.start()
	build()
	Net.on("Fever", confirm)
	Players.PlayerRemoving:Connect(function(player)
		column(player.UserId, nil)
	end)
	RunService.Heartbeat:Connect(step)
end

--- Lo que se compra y lo que se renace (necesita los botones de la pantalla).
function FeverView.watch(button: (id: string) -> GuiObject)
	watch(button)
end

return FeverView
