--!strict
--[[
	Cielo, clima y tableros de la plaza. Todo se calcula con el reloj del servidor
	(Util/Sky): no hace falta ningún mensaje de red para que todos vean lo mismo.
]]

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Sky = require(Shared.Util.Sky)
local Zones = require(Shared.Zones)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local SkyView = {}

type Look = { clock: number, bright: number, tint: Color3, haze: number, air: Color3 }

local CLEAR: Look =
	{ clock = 14, bright = 2.6, tint = Color3.new(1, 1, 1), haze = 0.6, air = Color3.fromRGB(199, 227, 255) }
local LOOKS: { [string]: Look } = {
	golden = {
		clock = 17.4,
		bright = 2.8,
		tint = Color3.fromRGB(255, 240, 205),
		haze = 1.6,
		air = Color3.fromRGB(255, 214, 140),
	},
	blizzard = {
		clock = 13,
		bright = 2.2,
		tint = Color3.fromRGB(228, 242, 255),
		haze = 4,
		air = Color3.fromRGB(225, 240, 255),
	},
	thunder = {
		clock = 18.1,
		bright = 1.7,
		tint = Color3.fromRGB(205, 210, 240),
		haze = 2.4,
		air = Color3.fromRGB(110, 120, 175),
	},
	sugar = {
		clock = 14,
		bright = 2.7,
		tint = Color3.fromRGB(255, 232, 246),
		haze = 1.8,
		air = Color3.fromRGB(255, 190, 228),
	},
	rainbow = {
		clock = 12.5,
		bright = 3,
		tint = Color3.fromRGB(255, 255, 255),
		haze = 0.8,
		air = Color3.fromRGB(180, 235, 255),
	},
	eclipse = {
		clock = 19.6,
		bright = 1.3,
		tint = Color3.fromRGB(216, 190, 255),
		haze = 1.8,
		air = Color3.fromRGB(80, 45, 130),
	},
}

local grade: ColorCorrectionEffect
local air: Atmosphere
local cloud: Part
local emitter: ParticleEmitter
local arc: Model? = nil
local current: string? = "?"

local SLOW = TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

--- Lluvia de cosas según el cielo (un único emisor que sigue a la cámara).
local function setParticles(id: string?)
	emitter.Enabled = id ~= nil and id ~= "rainbow"
	if id == "blizzard" then
		emitter.Rate = 70
		emitter.Speed = NumberRange.new(16, 26)
		emitter.Size = NumberSequence.new(0.7)
		emitter.Color = ColorSequence.new(Ui.WHITE)
		emitter.LightEmission = 0.3
	elseif id == "thunder" then
		emitter.Rate = 110
		emitter.Speed = NumberRange.new(70, 90)
		emitter.Size = NumberSequence.new(0.35)
		emitter.Color = ColorSequence.new(Color3.fromRGB(170, 200, 255))
		emitter.LightEmission = 0.2
	elseif id == "sugar" then
		emitter.Rate = 40
		emitter.Speed = NumberRange.new(10, 16)
		emitter.Size = NumberSequence.new(1.1)
		emitter.Color = ColorSequence.new(Ui.PINK, Ui.TEAL)
		emitter.LightEmission = 0.4
	elseif id == "golden" then
		emitter.Rate = 28
		emitter.Speed = NumberRange.new(4, 9)
		emitter.Size = NumberSequence.new(0.8, 0)
		emitter.Color = ColorSequence.new(Ui.YELLOW)
		emitter.LightEmission = 1
	elseif id == "eclipse" then
		emitter.Rate = 34
		emitter.Speed = NumberRange.new(4, 10)
		emitter.Size = NumberSequence.new(0.9, 0)
		emitter.Color = ColorSequence.new(Ui.PURPLE)
		emitter.LightEmission = 1
	end
end

local function setRainbow(on: boolean)
	if arc then
		arc:Destroy()
		arc = nil
	end
	if not on then
		return
	end
	local pieces: { Make.Piece } = {}
	for band = 0, 5 do
		local radius = 300 - band * 13
		for step = 0, 18 do
			local angle = math.rad(step * 10)
			table.insert(pieces, {
				z = Vector3.new(radius * 0.18, 13, 4),
				p = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius - 20, 0),
				r = Vector3.new(0, 0, math.deg(angle) + 90),
				c = Color3.fromHSV(band / 7, 0.75, 1),
				m = Enum.Material.Neon,
				t = 0.45,
				shadow = false,
			})
		end
	end
	arc = Make.static("Rainbow", pieces, CFrame.new(0, 0, 1750), 1, workspace)
end

--- Aplica el aspecto del cielo y de la zona en la que se juega.
local function apply()
	local weather = Sky.at(workspace:GetServerTimeNow())
	local id = if weather then weather.id else nil
	local look = if id then LOOKS[id] else CLEAR
	local zone = Zones[math.max(1, Store.number("start"))]
	Ui.tween(Lighting, SLOW, { ClockTime = look.clock, Brightness = look.bright })
	Ui.tween(grade, SLOW, { TintColor = look.tint })
	Ui.tween(air, SLOW, {
		Haze = look.haze,
		Color = if id then look.air else look.air:Lerp(zone.edge, 0.22),
		Decay = zone.edge:Lerp(look.air, 0.4),
	})
	if id ~= current then
		current = id
		setParticles(id)
		setRainbow(id == "rainbow")
		if id then
			local kind = Sky.byId[id]
			Toast.show(Loc.t("sky_now", { sky = Loc.t("sky_" .. id) }), "epic", kind.icon)
			Sfx.play("weather")
		end
	end
end

local function lightning()
	if current ~= "thunder" or Fx.isCalm() or math.random() > 0.16 then
		return
	end
	grade.Brightness = 0.35
	Ui.tween(grade, Ui.SMOOTH, { Brightness = 0 })
	Sfx.play("thunder", nil, 0.4)
	Fx.shake(0.25)
end

-- ───────────────────────────── Tableros ───────────────────────────

local function board(which: number): Frame
	local plaza = workspace:WaitForChild("Map"):WaitForChild("Plaza")
	local gui: SurfaceGui = Ui.new("SurfaceGui", {
		Name = "Board" .. which,
		Adornee = plaza:WaitForChild("Board" .. which),
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 26,
		LightInfluence = 0,
		MaxDistance = 220,
		ResetOnSpawn = false,
		Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui"),
	})
	return Ui.frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
end

local function rows(root: Frame, title: string, count: number): { { left: TextLabel, right: TextLabel } }
	Ui.text({
		Text = title,
		FontFace = Ui.TITLE,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.9, 0.14),
		Position = UDim2.fromScale(0.05, 0.02),
		maxText = 70,
		Parent = root,
	})
	local list = {}
	for index = 1, count do
		local y = 0.17 + (index - 1) * (0.81 / count)
		local line = Ui.frame({
			Size = UDim2.fromScale(0.92, 0.81 / count - 0.012),
			Position = UDim2.fromScale(0.04, y),
			BackgroundColor3 = Ui.WHITE,
			BackgroundTransparency = if index % 2 == 0 then 0.94 else 0.88,
			Parent = root,
		}, { Ui.corner(0.2) })
		list[index] = {
			left = Ui.text({
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.fromScale(0.62, 0.8),
				Position = UDim2.fromScale(0.03, 0.1),
				maxText = 60,
				Parent = line,
			}),
			right = Ui.text({
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Ui.GREEN,
				Size = UDim2.fromScale(0.31, 0.8),
				Position = UDim2.fromScale(0.66, 0.1),
				maxText = 60,
				Parent = line,
			}),
		}
	end
	return list
end

local MEDALS = { "🥇", "🥈", "🥉" }

local function buildLeaderboard(which: number, id: string, title: string, show: (value: number) -> string)
	local list = rows(board(which), title, 8)
	local folder = ReplicatedStorage:WaitForChild("Boards")
	local function paint()
		local raw = folder:GetAttribute(id)
		if type(raw) ~= "string" then
			return
		end
		local ok, data = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if not ok then
			return
		end
		for index, row in list do
			local entry = data[index]
			row.left.Text = if entry then `{MEDALS[index] or tostring(index) .. "."} {entry[1]}` else ""
			row.right.Text = if entry then show(entry[2]) else ""
		end
	end
	folder:GetAttributeChangedSignal(id):Connect(paint)
	paint()
end

local function buildForecast()
	local list = rows(board(3), Loc.t("forecast"), 7)
	task.spawn(function()
		while true do
			local now = workspace:GetServerTimeNow()
			local nyx = math.max(0, Sky.nyxAt(now) - now)
			list[1].left.Text = "😈 NYX"
			list[1].right.Text = Fmt.clock(nyx)
			for index, coming in Sky.forecast(now, 6) do
				local kind = Sky.byId[coming.id]
				list[index + 1].left.Text = `{kind.icon} {Loc.t("sky_" .. kind.id)}`
				list[index + 1].right.Text = Fmt.clock(coming.startsAt - now)
			end
			task.wait(1)
		end
	end)
end

function SkyView.start()
	grade = Ui.new("ColorCorrectionEffect", { Name = "Grade", Saturation = 0.12, Contrast = 0.04, Parent = Lighting })
	Ui.new("BloomEffect", { Intensity = 0.5, Size = 20, Threshold = 1.5, Parent = Lighting })
	air = Ui.new("Atmosphere", {
		Density = 0.24,
		Offset = 0.1,
		Glare = 0,
		Haze = CLEAR.haze,
		Color = CLEAR.air,
		Parent = Lighting,
	})
	cloud = Make.part({
		name = "Weather",
		size = Vector3.new(150, 1, 150),
		cframe = CFrame.new(0, 90, 0),
		color = Ui.WHITE,
		transparency = 1,
		shadow = false,
		parent = workspace,
	})
	emitter = Ui.new("ParticleEmitter", {
		Enabled = false,
		EmissionDirection = Enum.NormalId.Bottom,
		Lifetime = NumberRange.new(2.4, 3.4),
		SpreadAngle = Vector2.new(14, 14),
		LightInfluence = 0,
		RotSpeed = NumberRange.new(-60, 60),
		Parent = cloud,
	})
	Store.on("start", apply)
	Store.on("settings", function(settings: { [string]: boolean })
		emitter.TimeScale = if settings.low then 0 else 1
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		cloud.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 42, 30))
	end)
	task.spawn(buildLeaderboard, 1, "earned", Loc.t("board_earned"), Fmt.cash)
	task.spawn(buildLeaderboard, 2, "rebirths", Loc.t("board_rebirths"), function(value: number): string
		local whole = math.floor(value + 0.5)
		return `♻️{whole // 100} {Zones[math.clamp(whole % 100, 1, #Zones)].icon}`
	end)
	task.spawn(buildForecast)
	task.spawn(function()
		while true do
			if Store.isLoaded() then
				apply()
			end
			for _ = 1, 4 do
				task.wait(1)
				lightning()
			end
		end
	end)
end

return SkyView
