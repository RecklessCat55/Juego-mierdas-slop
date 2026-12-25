--!strict
--[[
	La habitación: la luz y la lluvia de cada suceso, su cartel y los tableros del fondo.
	Todo sale del reloj (Util/Room): no hace falta ningún mensaje para que todos vean lo
	mismo.

	Un suceso nunca oscurece: el ambiente lo ponen la ventana, las partículas, un tinte
	suave y destellos en los coches especiales. En el circuito de la carrera la luz es
	siempre la de la habitación normal.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CarArt = require(Shared.Art.CarArt)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Room = require(Shared.Util.Room)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local BoardView = require(Kit.BoardView)
local Fx = require(Kit.Fx)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local RaceView = require(script.Parent.RaceView)

type View = { sky: Color3, sun: Color3, cloud: Color3, hill: Color3 }

type Look = {
	--- nil = la hora de siempre: de noche Roblox deja la escena a oscuras
	clock: number?,
	bright: number,
	ambient: Color3,
	outdoor: Color3,
	tint: Color3,
	--- lo que se ve por la ventana
	view: View,
	--- brillo de la lámpara de la mesilla
	lamp: number?,
	--- lluvia: cadencia, velocidad, talla, colores y si sube desde el suelo
	rate: number,
	speed: NumberRange,
	size: number,
	colors: { Color3 },
	rises: boolean?,
}

local RoomView = {}

local rgb = Color3.fromRGB

local LOOKS: { [string]: Look } = {
	golden = {
		clock = 16.2,
		bright = 2.5,
		ambient = rgb(166, 142, 108),
		outdoor = rgb(204, 178, 134),
		tint = rgb(255, 244, 216),
		view = {
			sky = rgb(255, 176, 66),
			sun = rgb(255, 246, 180),
			cloud = rgb(255, 224, 160),
			hill = rgb(160, 188, 80),
		},
		rate = 34,
		speed = NumberRange.new(4, 9),
		size = 1.1,
		colors = { rgb(255, 214, 70), rgb(255, 245, 180) },
	},
	sugar = {
		bright = 2.3,
		ambient = rgb(166, 136, 154),
		outdoor = rgb(200, 166, 184),
		tint = rgb(255, 238, 248),
		view = {
			sky = rgb(255, 160, 214),
			sun = rgb(255, 240, 160),
			cloud = rgb(255, 228, 244),
			hill = rgb(128, 208, 160),
		},
		rate = 42,
		speed = NumberRange.new(9, 15),
		size = 1.2,
		colors = { rgb(255, 105, 190), rgb(80, 220, 215), rgb(255, 235, 110) },
	},
	bubbles = {
		bright = 2.25,
		ambient = rgb(136, 150, 164),
		outdoor = rgb(166, 184, 196),
		tint = rgb(236, 250, 255),
		view = {
			sky = rgb(96, 224, 232),
			sun = rgb(255, 244, 176),
			cloud = rgb(255, 255, 255),
			hill = rgb(92, 196, 154),
		},
		rate = 26,
		speed = NumberRange.new(5, 10),
		size = 2,
		colors = { rgb(190, 240, 255), rgb(255, 255, 255) },
		rises = true,
	},
	--- noche: fuera es de noche y dentro, luz de luna
	lights = {
		bright = 2,
		ambient = rgb(142, 148, 192),
		outdoor = rgb(166, 176, 222),
		tint = rgb(234, 239, 255),
		view = { sky = rgb(24, 34, 92), sun = rgb(255, 248, 210), cloud = rgb(74, 88, 164), hill = rgb(30, 70, 84) },
		lamp = 3.4,
		rate = 34,
		speed = NumberRange.new(1, 3),
		size = 0.9,
		colors = { rgb(140, 255, 122), rgb(220, 255, 160) },
		rises = true,
	},
	disco = {
		bright = 2.15,
		ambient = rgb(158, 138, 176),
		outdoor = rgb(190, 166, 206),
		tint = rgb(244, 234, 255),
		view = {
			sky = rgb(122, 63, 208),
			sun = rgb(255, 255, 255),
			cloud = rgb(255, 176, 240),
			hill = rgb(74, 46, 138),
		},
		rate = 50,
		speed = NumberRange.new(8, 14),
		size = 1,
		colors = { rgb(255, 80, 200), rgb(80, 220, 255), rgb(255, 220, 70), rgb(140, 255, 120) },
	},
}

--- tintes casi blancos: el parpadeo se nota sin comerse los colores
local DISCO = { rgb(255, 232, 246), rgb(230, 242, 255), rgb(242, 255, 234), rgb(246, 234, 255) }
local PARTY = { rgb(255, 80, 200), rgb(60, 200, 255), rgb(255, 214, 60), rgb(130, 240, 110) }
local SLOW = TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
--- al subir al circuito y al bajar
local FAST = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local BEAT = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
--- cuánto se queda el cartel grande antes de recogerse en la pastilla
local CARD_SECONDS = 5.5
--- focos de la fiesta: por lado, a lo largo de la avenida, fuera de la cinta y las parcelas
local SPOTS_PER_SIDE = 7
local SPOT_X = 15
local SPOT_GAP = 46
local MAX_GLINTS = 24

type Pane = { part: BasePart, role: string, color: Color3 }

local base: { ClockTime: number, Brightness: number, Ambient: Color3, OutdoorAmbient: Color3 }
local grade: ColorCorrectionEffect
local cloud: Part
local emitter: ParticleEmitter
local ball: Part? = nil
local spots: { Part } = {}
local stars: { Part } = {}
local panes: { Pane } = {}
local lamp: PointLight? = nil
local lampUsual = 0
--- coches con acabado especial que hay en el mundo, con su destello si ya lo tienen
local shines: { [BasePart]: ParticleEmitter | boolean } = {}
local gui: ScreenGui
local pill: Frame
local pillText: TextLabel
local card: Frame?
local cardTime: TextLabel?
local cardUntil = 0
--- el suceso que está pasando (nil = ninguno)
local current: Types.RoomEvent? = nil
--- el suceso cuya luz se está viendo (en el circuito, ninguno)
local shown: string? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

local function calm(): boolean
	local settings = Store.get("settings")
	return Fx.isCalm() or (settings ~= nil and settings.low == true)
end

local function colorsOf(list: { Color3 }): ColorSequence
	if #list == 1 then
		return ColorSequence.new(list[1])
	end
	local points: { ColorSequenceKeypoint } = {}
	for index, color in list do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#list - 1), color))
	end
	return ColorSequence.new(points)
end

--- Lluvia de cosas según el suceso: un único emisor que acompaña a la cámara.
local function setRain(look: Look?)
	if not look or calm() then
		emitter.Enabled = false
		return
	end
	emitter.Rate = look.rate
	emitter.Speed = look.speed
	emitter.Size = NumberSequence.new(look.size, if look.rises then look.size else look.size * 0.5)
	emitter.Color = colorsOf(look.colors)
	emitter.Lifetime = if look.rises then NumberRange.new(3, 4.5) else NumberRange.new(2.6, 3.6)
	emitter.EmissionDirection = if look.rises then Enum.NormalId.Top else Enum.NormalId.Bottom
	emitter.Enabled = true
end

--- La bola y los focos de colores del suelo.
local function setParty(on: boolean)
	if on and not ball then
		ball = Make.part({
			name = "DiscoBall",
			shape = "ball",
			size = Vector3.new(16, 16, 16),
			cframe = CFrame.new(0, 58, 0),
			color = rgb(225, 225, 245),
			material = Enum.Material.DiamondPlate,
			shadow = false,
			parent = workspace,
		})
		for side = -1, 1, 2 do
			for row = 1, SPOTS_PER_SIDE do
				local z = (row - (SPOTS_PER_SIDE + 1) / 2) * SPOT_GAP
				table.insert(
					spots,
					Make.part({
						name = "DiscoSpot",
						shape = "cyl",
						size = Vector3.new(0.1, 11, 11),
						cframe = CFrame.new(side * SPOT_X, 0.36, z) * CFrame.Angles(0, 0, math.rad(90)),
						color = PARTY[(row + side) % #PARTY + 1],
						material = Enum.Material.Neon,
						transparency = 0.25,
						shadow = false,
						parent = workspace,
					})
				)
			end
		end
	elseif not on and ball then
		ball:Destroy()
		ball = nil
		for _, spot in spots do
			spot:Destroy()
		end
		table.clear(spots)
	end
end

--- Estrellas delante del cristal, sólo de noche.
local function setStars(on: boolean)
	if on and #stars == 0 then
		local x = -Config.World.room.X / 2 + 2
		for _, at in { { 112, 44 }, { 96, 30 }, { 118, 10 }, { 92, 50 }, { 68, 40 }, { 110, -50 }, { 70, -44 } } do
			table.insert(
				stars,
				Make.part({
					name = "NightStar",
					size = Vector3.new(0.3, 2.2, 2.2),
					cframe = CFrame.new(x, at[1], at[2]) * CFrame.Angles(math.rad(45), 0, 0),
					color = rgb(255, 250, 215),
					material = Enum.Material.Neon,
					shadow = false,
					parent = workspace,
				})
			)
		end
	elseif not on then
		for _, star in stars do
			star:Destroy()
		end
		table.clear(stars)
	end
end

--- Destellos en los coches con acabado especial (CarArt marca su pieza mayor).
local function setGlints()
	local on = shown ~= nil and not calm()
	local count = 0
	for part, glint in shines do
		local wanted = on and count < MAX_GLINTS
		if wanted then
			count += 1
		end
		if typeof(glint) == "Instance" then
			glint.Enabled = wanted
		elseif wanted then
			shines[part] = Ui.new("ParticleEmitter", {
				Name = "Glint",
				Rate = 5,
				Lifetime = NumberRange.new(0.5, 0.8),
				Speed = NumberRange.new(2, 4),
				SpreadAngle = Vector2.new(180, 180),
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.4, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
				Color = ColorSequence.new(part.Color:Lerp(Ui.WHITE, 0.45)),
				LightEmission = 1,
				LightInfluence = 0,
				Parent = part,
			})
		end
	end
end

local function track(item: Instance)
	if item.Name == "Shine" and item:IsA("BasePart") then
		-- un coche que sólo cambia de carpeta conserva su destello
		local old = item:FindFirstChild("Glint")
		shines[item] = if old and old:IsA("ParticleEmitter") then old else false
	end
end

--- La ventana y la lámpara las crea el servidor; aquí sólo se cambian de color.
local function findRoom()
	local furniture = workspace:WaitForChild("Map"):WaitForChild("Furniture")
	local window = furniture:WaitForChild("Window")
	local sky: Pane? = nil
	local largest = 0
	for _, child in window:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		local color = child.Color
		local role: string? = nil
		if child.Material == Enum.Material.Neon then
			role = if color.R > color.B + 0.3 then "sun" else "cloud"
		elseif color.G > color.R and color.G > color.B then
			role = "hill"
		end
		if role then
			local pane: Pane = { part = child, role = role, color = color }
			table.insert(panes, pane)
			local area = child.Size.Y * child.Size.Z
			if child.Material == Enum.Material.Neon and area > largest then
				sky, largest = pane, area
			end
		end
	end
	if sky then
		sky.role = "sky"
	end
	local bulb = furniture:FindFirstChild("Bulb")
	local light = bulb and bulb:FindFirstChildOfClass("PointLight")
	if light then
		lamp, lampUsual = light, light.Brightness
	end
end

local function paintRoom(look: Look?, info: TweenInfo)
	for _, pane in panes do
		local view = if look then look.view else nil
		local color = pane.color
		if view then
			color = if pane.role == "sky"
				then view.sky
				elseif pane.role == "sun" then view.sun
				elseif pane.role == "cloud" then view.cloud
				else view.hill
		end
		Ui.tween(pane.part, info, { Color = color })
	end
	if lamp then
		Ui.tween(lamp, info, { Brightness = if look and look.lamp then look.lamp else lampUsual })
	end
end

local function apply(id: string?, info: TweenInfo)
	local look = if id then LOOKS[id] else nil
	Ui.tween(Lighting, info, {
		ClockTime = if look and look.clock then look.clock else base.ClockTime,
		Brightness = if look then look.bright else base.Brightness,
		Ambient = if look then look.ambient else base.Ambient,
		OutdoorAmbient = if look then look.outdoor else base.OutdoorAmbient,
	})
	-- por separado: el parpadeo de la disco vuelve a mover el tono y anularía el tween entero
	Ui.tween(grade, info, { TintColor = if look then look.tint else Color3.new(1, 1, 1) })
	Ui.tween(grade, info, { Saturation = if look then 0.06 else 0 })
	paintRoom(look, info)
	setRain(look)
	setParty(id == "disco")
	setStars(id == "lights")
	setGlints()
end

--- Lo que toca ver ahora. En el circuito, siempre la habitación normal.
local function refresh(info: TweenInfo)
	local event = current
	local id = if event and CameraRig.mode() ~= "race" then event.id else nil
	if id ~= shown then
		shown = id
		apply(id, info)
	end
end

local function dropCard()
	if card then
		card:Destroy()
		card = nil
		cardTime = nil
	end
end

--- El cartel del comienzo: qué pasa, qué coches salen ahora y cuánto dura.
local function announce(event: Types.RoomEvent)
	dropCard()
	local kind = Room.byId[event.id]
	local index = Cars.mutationOf[kind.mutation]
	local mutation = Cars.MUTATIONS[index]
	local panel = Ui.frame({
		Name = "Event",
		Size = UDim2.fromScale(0.42, 0.21),
		-- por debajo del aviso de carrera, que suele coincidir con el comienzo
		Position = UDim2.fromScale(0.5, 0.42),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.darker(kind.color, 0.5),
		Parent = gui,
	}, { Ui.corner(0.18), Ui.stroke(4, kind.color) })
	card = panel
	cardUntil = os.clock() + CARD_SECONDS
	Ui.text({
		Text = kind.icon,
		stroke = false,
		Size = UDim2.fromScale(0.17, 0.62),
		Position = UDim2.fromScale(0.015, 0.19),
		maxText = 90,
		Parent = panel,
	})
	Ui.text({
		Text = Loc.t("room_" .. event.id),
		FontFace = Ui.TITLE,
		TextColor3 = Ui.lighter(kind.color, 0.55),
		Size = UDim2.fromScale(0.56, 0.4),
		Position = UDim2.fromScale(0.19, 0.05),
		stroke = 3,
		maxText = 54,
		Parent = panel,
	})
	Ui.text({
		Text = Loc.t("room_cars", { what = Loc.t("mut_" .. mutation.id), n = mutation.value }),
		Size = UDim2.fromScale(0.56, 0.28),
		Position = UDim2.fromScale(0.19, 0.45),
		maxText = 30,
		Parent = panel,
	})
	cardTime = Ui.text({
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.56, 0.22),
		Position = UDim2.fromScale(0.19, 0.74),
		maxText = 24,
		Parent = panel,
	})
	-- un coche de muestra con ese acabado
	Preview.new(CarArt.pieces("duck", index), {
		parent = panel,
		size = UDim2.fromScale(0.24, 0.9),
		position = UDim2.fromScale(0.755, 0.05),
		yaw = 38,
	})
	Ui.pop(panel, 0.6)
	Sfx.play("weather")
end

--- La pastilla de arriba y el cartel, una vez por segundo.
local function paint()
	local event = current
	local hidden = RaceView.isRacing() or CameraRig.mode() == "build"
	if not event or hidden then
		pill.Visible = false
		dropCard()
		return
	end
	local left = Fmt.clock(math.max(0, event.endsAt - now()))
	local kind = Room.byId[event.id]
	if card and os.clock() >= cardUntil then
		dropCard()
		Ui.pop(pill, 1.4)
	end
	pill.Visible = card == nil
	pill.BackgroundColor3 = Ui.darker(kind.color, 0.45)
	pillText.Text = `{kind.icon} {left}`
	if cardTime then
		cardTime.Text = Loc.t("room_lasts", { t = left })
	end
end

local function watch()
	local event = Room.at(now())
	local before = current
	if (event and event.startsAt) ~= (before and before.startsAt) then
		current = event
		refresh(SLOW)
		if event and not RaceView.isRacing() and CameraRig.mode() ~= "build" then
			announce(event)
		end
	end
	paint()
	if shown then
		setGlints()
	end
end

-- ───────────────────────────── Tableros ───────────────────────────

local function board(which: number): Instance
	return workspace:WaitForChild("Map"):WaitForChild("Boards"):WaitForChild(tostring(which))
end

--- Sin nadie en la clasificación, el tablero invita a estrenarla.
local function invite(which: number, id: string)
	local surface = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui"):FindFirstChild(tostring(which))
	local root = surface and surface:FindFirstChildOfClass("Frame")
	if not root then
		return
	end
	local label = Ui.text({
		Name = "First",
		Text = Loc.t("room_first"),
		FontFace = Ui.TITLE,
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0,
		Size = UDim2.fromScale(0.84, 0.3),
		Position = UDim2.fromScale(0.08, 0.4),
		ZIndex = 4,
		stroke = 3,
		maxText = 100,
		Parent = root,
	})
	Ui.corner(0.3).Parent = label
	local folder = ReplicatedStorage:WaitForChild("Boards")
	local function check()
		local raw = folder:GetAttribute(id)
		label.Visible = type(raw) ~= "string" or raw == "[]" or raw == "{}"
	end
	folder:GetAttributeChangedSignal(id):Connect(check)
	check()
end

local function buildForecast()
	local lines = BoardView.list(board(3), Loc.t("room_next"), 6)
	while true do
		local clock = now()
		local goAt = Room.raceAt(clock)
		local rows: { { any } } = {
			{ goAt, "🏁 " .. Loc.t("room_race") },
		}
		local live = Room.at(clock)
		if live then
			local row: { any } = { live.startsAt, `{Room.byId[live.id].icon} {Loc.t("room_" .. live.id)}` }
			table.insert(rows, row)
		end
		for _, coming in Room.forecast(clock, 5) do
			local row: { any } = { coming.startsAt, `{Room.byId[coming.id].icon} {Loc.t("room_" .. coming.id)}` }
			table.insert(rows, row)
		end
		table.sort(rows, function(a: { any }, b: { any }): boolean
			return a[1] < b[1]
		end)
		for index, line in lines do
			local row = rows[index]
			line.left.Text = if row then row[2] else ""
			line.right.Text = if not row
				then ""
				elseif row[1] <= clock then Loc.t("room_live")
				else Fmt.clock(row[1] - clock)
		end
		task.wait(1)
	end
end

local function buildGui()
	gui = Ui.screen("Room", 14)
	pill = Ui.frame({
		Name = "Pill",
		Size = UDim2.fromScale(0.125, 0.085),
		Position = UDim2.fromScale(0.358, 0.02),
		Visible = false,
		Parent = gui,
	}, { Ui.corner(0.45), Ui.stroke(2.5, Ui.WHITE) })
	pillText = Ui.text({
		Size = UDim2.fromScale(0.9, 0.8),
		Position = UDim2.fromScale(0.05, 0.1),
		maxText = 34,
		Parent = pill,
	})
end

function RoomView.start()
	base = {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
	}
	grade = Ui.new("ColorCorrectionEffect", { Name = "RoomGrade", Parent = Lighting })
	cloud = Make.part({
		name = "RoomRain",
		size = Vector3.new(130, 1, 130),
		cframe = CFrame.new(0, 80, 0),
		color = Ui.WHITE,
		transparency = 1,
		shadow = false,
		parent = workspace,
	})
	emitter = Ui.new("ParticleEmitter", {
		Enabled = false,
		SpreadAngle = Vector2.new(16, 16),
		LightInfluence = 0,
		LightEmission = 0.6,
		RotSpeed = NumberRange.new(-60, 60),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.8, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = cloud,
	})
	buildGui()
	Store.on("settings", function()
		setRain(if shown then LOOKS[shown] else nil)
		setGlints()
	end)
	CameraRig.Changed:Connect(function()
		refresh(FAST)
	end)

	workspace.DescendantAdded:Connect(track)
	workspace.DescendantRemoving:Connect(function(item: Instance)
		if item.Name == "Shine" and item:IsA("BasePart") then
			shines[item] = nil
		end
	end)
	for _, item in workspace:GetDescendants() do
		track(item)
	end
	task.spawn(function()
		findRoom()
		paintRoom(if shown then LOOKS[shown] else nil, FAST)
	end)

	task.spawn(function()
		BoardView.ranking(board(1), "earned", Loc.t("room_earned"), Fmt.cash)
		invite(1, "earned")
		BoardView.ranking(board(2), "rebirths", Loc.t("room_rebirths"), function(value: number): string
			return `♻️ {math.floor(value + 0.5)}`
		end)
		invite(2, "rebirths")
	end)
	task.spawn(buildForecast)

	local slow, beat, step = 1, 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		slow += dt
		beat += dt
		if slow >= 0.3 then
			slow = 0
			watch()
			-- la lluvia cae (o sube) delante de la cámara
			if emitter.Enabled then
				local frame = workspace.CurrentCamera.CFrame
				local look = if shown then LOOKS[shown] else nil
				local ahead = frame.Position + frame.LookVector * 45
				local height = if look and look.rises
					then math.max(1, ahead.Y - 18)
					else math.max(frame.Position.Y, ahead.Y) + 16
				cloud.CFrame = CFrame.new(ahead.X, height, ahead.Z)
			end
		end
		if beat >= 0.6 then
			beat = 0
			if shown == "disco" and not calm() then
				step = step % #DISCO + 1
				Ui.tween(grade, BEAT, { TintColor = DISCO[step] })
				for index, spot in spots do
					spot.Color = PARTY[(index + step) % #PARTY + 1]
				end
				for _, pane in panes do
					if pane.role == "sky" then
						Ui.tween(pane.part, BEAT, { Color = PARTY[step % #PARTY + 1] })
					end
				end
			end
		end
	end)
end

return RoomView
