--!strict
--[[
	La habitación: la luz y la lluvia de cada suceso, su cartel y los tableros del fondo.
	Todo sale del reloj (Util/Room): no hace falta ningún mensaje para que todos vean lo
	mismo.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CarArt = require(Shared.Art.CarArt)
local Cars = require(Shared.Cars)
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

type Look = {
	clock: number,
	bright: number,
	ambient: Color3,
	outdoor: Color3,
	tint: Color3,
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
		clock = 17.3,
		bright = 2.8,
		ambient = rgb(168, 132, 80),
		outdoor = rgb(196, 160, 100),
		tint = rgb(255, 232, 175),
		rate = 34,
		speed = NumberRange.new(4, 9),
		size = 1.1,
		colors = { rgb(255, 214, 70), rgb(255, 245, 180) },
	},
	sugar = {
		clock = 14,
		bright = 2.6,
		ambient = rgb(180, 124, 160),
		outdoor = rgb(205, 150, 190),
		tint = rgb(255, 214, 240),
		rate = 42,
		speed = NumberRange.new(9, 15),
		size = 1.2,
		colors = { rgb(255, 105, 190), rgb(80, 220, 215), rgb(255, 235, 110) },
	},
	bubbles = {
		clock = 12,
		bright = 2.7,
		ambient = rgb(110, 165, 190),
		outdoor = rgb(140, 195, 220),
		tint = rgb(208, 244, 255),
		rate = 26,
		speed = NumberRange.new(5, 10),
		size = 2,
		colors = { rgb(190, 240, 255), rgb(255, 255, 255) },
		rises = true,
	},
	lights = {
		clock = 0,
		bright = 0.7,
		ambient = rgb(62, 58, 110),
		outdoor = rgb(70, 66, 130),
		tint = rgb(190, 196, 255),
		rate = 28,
		speed = NumberRange.new(1, 3),
		size = 0.8,
		colors = { rgb(140, 255, 122), rgb(220, 255, 160) },
		rises = true,
	},
	disco = {
		clock = 20,
		bright = 1.2,
		ambient = rgb(112, 80, 150),
		outdoor = rgb(128, 92, 170),
		tint = rgb(225, 190, 255),
		rate = 50,
		speed = NumberRange.new(8, 14),
		size = 1,
		colors = { rgb(255, 80, 200), rgb(80, 220, 255), rgb(255, 220, 70), rgb(140, 255, 120) },
	},
}

local DISCO = { rgb(255, 180, 235), rgb(180, 215, 255), rgb(215, 255, 190), rgb(235, 190, 255) }
local SLOW = TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local BEAT = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
--- cuánto se queda el cartel grande antes de recogerse en la pastilla
local CARD_SECONDS = 5.5

local base: { ClockTime: number, Brightness: number, Ambient: Color3, OutdoorAmbient: Color3 }
local grade: ColorCorrectionEffect
local cloud: Part
local emitter: ParticleEmitter
local ball: Part? = nil
local gui: ScreenGui
local pill: Frame
local pillText: TextLabel
local card: Frame?
local cardTime: TextLabel?
local cardUntil = 0
--- el suceso que se está enseñando (nil = la habitación de siempre)
local current: Types.RoomEvent? = nil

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

local function setBall(on: boolean)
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
	elseif not on and ball then
		ball:Destroy()
		ball = nil
	end
end

local function apply(id: string?)
	local look = if id then LOOKS[id] else nil
	Ui.tween(Lighting, SLOW, {
		ClockTime = if look then look.clock else base.ClockTime,
		Brightness = if look then look.bright else base.Brightness,
		Ambient = if look then look.ambient else base.Ambient,
		OutdoorAmbient = if look then look.outdoor else base.OutdoorAmbient,
	})
	-- por separado: el parpadeo de la disco vuelve a mover el tono y anularía el tween entero
	Ui.tween(grade, SLOW, { TintColor = if look then look.tint else Color3.new(1, 1, 1) })
	Ui.tween(grade, SLOW, { Saturation = if look then 0.18 else 0 })
	setRain(look)
	setBall(id == "disco")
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
		apply(if event then event.id else nil)
		if event and not RaceView.isRacing() and CameraRig.mode() ~= "build" then
			announce(event)
		end
	end
	paint()
end

-- ───────────────────────────── Tableros ───────────────────────────

local function board(which: number): Instance
	return workspace:WaitForChild("Map"):WaitForChild("Boards"):WaitForChild(tostring(which))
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
		setRain(if current then LOOKS[current.id] else nil)
	end)

	task.spawn(function()
		BoardView.ranking(board(1), "earned", Loc.t("room_earned"), Fmt.cash)
		BoardView.ranking(board(2), "rebirths", Loc.t("room_rebirths"), function(value: number): string
			return `♻️ {math.floor(value + 0.5)}`
		end)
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
				local look = if current then LOOKS[current.id] else nil
				local ahead = frame.Position + frame.LookVector * 45
				local height = if look and look.rises
					then math.max(1, ahead.Y - 18)
					else math.max(frame.Position.Y, ahead.Y) + 16
				cloud.CFrame = CFrame.new(ahead.X, height, ahead.Z)
			end
		end
		if beat >= 0.6 then
			beat = 0
			if current and current.id == "disco" and not calm() then
				step = step % #DISCO + 1
				Ui.tween(grade, BEAT, { TintColor = DISCO[step] })
			end
		end
	end)
end

return RoomView
