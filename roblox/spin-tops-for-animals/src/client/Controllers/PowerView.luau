--!strict
--[[
	Cómo se ve y suena el especial de cada peonza (docs/PARTIDA.md §12.3). Sólo pinta:
	lo que hace lo decide RunSpecials. Piezas de neón que nacen, se mueven y se van,
	más los destellos, aros y sonidos que ya había. Con «menos movimiento» o gama baja
	las piezas salen quietas y son menos.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Contact = require(Shared.Util.Contact)
local Make = require(Shared.Kit.Make)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Sfx = require(Kit.Sfx)
local Ui = require(Kit.Ui)

local Stage = require(script.Parent.Stage)

local PowerView = {}

--- Color de cada especial: el mismo en el botón, el cartel y los efectos.
PowerView.COLORS = {
	wood = Color3.fromRGB(255, 176, 90),
	rubber = Color3.fromRGB(255, 90, 190),
	saw = Color3.fromRGB(215, 230, 245),
	hammer = Color3.fromRGB(255, 205, 50),
	magnet = Color3.fromRGB(255, 70, 90),
	drill = Color3.fromRGB(170, 115, 70),
	comet = Color3.fromRGB(255, 120, 30),
	storm = Color3.fromRGB(255, 245, 90),
	twin = Color3.fromRGB(40, 220, 205),
	gravity = Color3.fromRGB(140, 80, 255),
	phoenix = Color3.fromRGB(255, 80, 30),
	star = Color3.fromRGB(255, 240, 150),
	crown = Color3.fromRGB(255, 210, 30),
	lanegra = Color3.fromRGB(235, 40, 60),
} :: { [string]: Color3 }

--- sonido y tono de cada uno al soltarlo
local SOUNDS: { [string]: { any } } = {
	wood = { "dash", 0.7 },
	rubber = { "bumper", 0.7 },
	saw = { "crack", 1.6 },
	hammer = { "charge", 0.6 },
	magnet = { "charge", 1.4 },
	drill = { "roll", 1.5 },
	comet = { "dash", 0.55 },
	storm = { "zap", 0.6 },
	twin = { "pickup_clones", 1.1 },
	gravity = { "roll", 0.55 },
	phoenix = { "revive", 0.8 },
	star = { "jackpot", 1.4 },
	crown = { "jackpot", 0.9 },
	lanegra = { "smash", 0.6 },
}

local folder: Folder? = nil

--- Una pieza de neón que vive `life` segundos y, si se puede mover, va hacia `goal`.
local function piece(shape: Make.Shape, size: Vector3, frame: CFrame, color: Color3, life: number, goal: any?)
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "Power"
		made.Parent = workspace
		folder = made
	end
	local part = Make.part({
		name = "Power",
		shape = shape,
		size = size,
		cframe = frame,
		color = color,
		material = Enum.Material.Neon,
		transparency = 0.15,
		shadow = false,
		parent = folder,
	})
	if goal and not Fx.isCalm() then
		-- el movimiento es un latigazo; luego se queda lo que le quede de vida
		local quick = math.min(life, 0.3)
		TweenService:Create(part, TweenInfo.new(quick, Enum.EasingStyle.Quad, Enum.EasingDirection.In), goal):Play()
	end
	task.delay(life, function()
		part:Destroy()
	end)
end

--- disco tumbado de radio `radius`
local function disc(at: Vector3, radius: number, color: Color3, life: number, to: number?)
	local frame = CFrame.new(at.X, 0.45, at.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local goal = if to then { Size = Vector3.new(0.2, to * 2, to * 2), Transparency = 0.8 } else nil
	piece("cyl", Vector3.new(0.2, radius * 2, radius * 2), frame, color, life, goal)
end

--- Un rayo en zigzag desde el cielo.
local function bolt(at: Vector3, color: Color3)
	local from = at + Vector3.new(2, 24, 0)
	local steps = if Fx.isCalm() then 2 else 4
	for index = 1, steps do
		local side = if index == steps then 0 elseif index % 2 == 0 then -2.5 else 2.5
		local to = at:Lerp(at + Vector3.new(2, 24, 0), 1 - index / steps) + Vector3.new(side, 0, 0)
		local size = Vector3.new(0.7, 0.7, (to - from).Magnitude)
		piece("block", size, CFrame.lookAt(from:Lerp(to, 0.5), to), color, 0.3)
		from = to
	end
	Fx.burst(at + Vector3.new(0, 2, 0), color, 12, 1.2)
end

--- Lo que hace una vez, al soltarlo. `at` = la peonza.
function PowerView.cast(id: string, at: Vector3, time: number, mine: boolean)
	local color = PowerView.COLORS[id] or Ui.WHITE
	local all = Config.Special
	local sound = SOUNDS[id] or SOUNDS.wood
	Sfx.play(sound[1], sound[2], if mine then 1 else 0.3)
	Fx.burst(at + Vector3.new(0, 2, 0), color, if mine then 30 else 10, 1.6)
	Stage.ring(at, 2, 16, color, 0.45)
	if id == "rubber" then
		Stage.ring(at, all.rubber.radius, 2, color, time)
	elseif id == "magnet" then
		-- tres aros que se cierran: lo está chupando todo
		for index = 1, 3 do
			task.delay((index - 1) * 0.12, function()
				Stage.ring(at, all.magnet.radius, 3, color, 0.45)
			end)
		end
	elseif id == "hammer" then
		piece(
			"block",
			Vector3.new(7, 4, 4),
			CFrame.new(at + Vector3.new(0, 14, 0)),
			color,
			0.5,
			{ CFrame = CFrame.new(at + Vector3.new(0, 3, 0)) }
		)
	elseif id == "phoenix" then
		disc(at, 3, color, 0.5, all.phoenix.radius)
		disc(at, 2, Ui.YELLOW, 0.4, all.phoenix.radius * 0.7)
		for side = -1, 1, 2 do
			local frame = CFrame.new(at + Vector3.new(side * 5, 5, 0)) * CFrame.Angles(0, 0, side * 0.6)
			piece("block", Vector3.new(9, 0.5, 4), frame, color, 0.6, { Transparency = 1 })
		end
		if mine then
			Fx.shake(0.8)
		end
	elseif id == "crown" then
		for index = 0, 4 do
			local frame = CFrame.new(at + Vector3.new((index - 2) * 2, 9 + (index % 2) * 2, 0))
			piece("ball", Vector3.new(2, 2, 2), frame, color, 1.2)
		end
		if mine then
			Fx.confetti(30)
		end
	elseif id == "lanegra" then
		for _, row in all.lanegra.rows do
			local centre = Vector3.new(0, 1.2, at.Z + row)
			-- tres uñas por zarpazo, que cruzan el campo de lado a lado
			for claw = -1, 1 do
				local frame = CFrame.new(centre + Vector3.new(0, 0, claw * 2.6)) * CFrame.Angles(0, 0.14, 0)
				local long = Vector3.new(Contact.FENCE_X * 2, 0.6, if claw == 0 then 1.8 else 1.2)
				if Fx.isCalm() then
					piece("block", long, frame, color, 0.8)
				else
					local from = frame * CFrame.new(-Contact.FENCE_X, 0, 0)
					piece("block", Vector3.new(1, long.Y, long.Z), from, color, 0.8, { Size = long, CFrame = frame })
				end
			end
			Fx.burst(centre, color, 14, 1.4)
		end
		if mine then
			Fx.shake(0.9)
		end
	end
end

--- Mientras dura, cada poco: `age` = segundos desde que salió. `ahead` = rumbo.
function PowerView.during(id: string, at: Vector3, age: number, heading: number)
	local color = PowerView.COLORS[id] or Ui.WHITE
	local all = Config.Special
	local calm = Fx.isCalm()
	if id == "wood" then
		-- aspas que giran a su alrededor
		for index = 0, if calm then 0 else 2 do
			local angle = age * 14 + index * math.pi * 2 / 3
			local frame = CFrame.new(at.X, 2, at.Z)
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0, all.wood.radius * 0.6)
			piece("block", Vector3.new(0.6, 0.6, all.wood.radius * 0.8), frame, color, 0.12)
		end
		Stage.ring(at, 3, all.wood.radius, color, 0.25)
	elseif id == "saw" then
		-- la sierra, tumbada y con dientes
		local r = Contact.topRadius("saw") + 3
		disc(at, r, color, 0.1)
		for index = 0, 7 do
			local angle = age * 20 + index * math.pi / 4
			local frame = CFrame.new(at.X, 1.4, at.Z) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, r + 0.8)
			piece("block", Vector3.new(1.8, 0.9, 2.6), frame * CFrame.Angles(0, 0.6, 0), Ui.ORANGE, 0.1)
		end
		Fx.burst(at + Vector3.new(0, 1, 0), Ui.YELLOW, 5, 0.9)
	elseif id == "comet" or id == "phoenix" then
		disc(at, all.comet.width, color, 0.9, 1)
		Fx.burst(at + Vector3.new(0, 1.5, 0), color, 8, 1.6)
	elseif id == "drill" then
		-- el montón de tierra del topo
		piece("ball", Vector3.new(4.5, 2.2, 4.5), CFrame.new(at.X, 0.2, at.Z), color, 0.35)
		Fx.burst(at + Vector3.new(0, 1, 0), color, 8, 1.1)
	elseif id == "twin" then
		Fx.burst(at + Vector3.new(0, 1.5, 0), color, 3, 0.7)
	elseif id == "gravity" then
		local g = all.gravity
		local centre = at + Vector3.new(math.sin(heading), 0, math.cos(heading)) * g.ahead
		local dark = Color3.fromRGB(15, 5, 35)
		disc(centre, 9, color, 0.12)
		disc(centre, 6, dark, 0.12)
		piece("ball", Vector3.new(8, 8, 8), CFrame.new(centre + Vector3.new(0, 4, 0)), dark, 0.12)
		Stage.ring(centre, g.radius, 3, color, 0.3)
	elseif id == "crown" then
		Stage.ring(at, 6, 1, color, 0.3)
		Fx.burst(at + Vector3.new(0, 5, 0), color, 4, 0.8)
	end
end

--- Cada cuánto se llama a `during` (segundos).
function PowerView.every(id: string): number
	return if id == "comet" or id == "drill" then 0.05 elseif id == "saw" or id == "gravity" then 0.08 else 0.12
end

--- Un rayo de la Tormenta sobre un animal.
function PowerView.bolt(at: Vector3)
	bolt(at, PowerView.COLORS.storm)
end

--- Cae una estrella en `at`, la `index`-ésima.
function PowerView.star(at: Vector3, index: number)
	local color = PowerView.COLORS.star
	task.delay(if Fx.isCalm() then 0 else index * 0.07, function()
		local high = CFrame.new(at + Vector3.new(6, 30, 0))
		local land = CFrame.new(at + Vector3.new(0, 1, 0))
		piece("ball", Vector3.new(2.6, 2.6, 2.6), if Fx.isCalm() then land else high, color, 0.25, { CFrame = land })
		disc(at, 1, color, 0.45, Config.Special.star.radius)
		Fx.burst(at + Vector3.new(0, 2, 0), color, 12, 1.3)
		Sfx.play("crit", 1 + index * 0.08)
	end)
end

local hoop: Frame
local hoopRim: UIStroke

--- El aro del último tirón, alrededor de la peonza: se cierra de `left` 1 a 0 y se pone
--- verde cuando ya se puede pulsar. Sin `at`, se quita.
function PowerView.hoop(at: Vector3?, left: number, open: boolean)
	if not hoop then
		if not at then
			return
		end
		hoop = Ui.frame({
			Name = "Hoop",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Parent = Ui.screen("Hoop", 14),
		}, { Ui.corner(0.5) })
		hoopRim = Ui.stroke(7, Ui.WHITE) :: UIStroke
		hoopRim.Parent = hoop
	end
	hoop.Visible = at ~= nil
	if not at then
		return
	end
	local camera = workspace.CurrentCamera
	local screen = camera:WorldToScreenPoint(at)
	local side = camera.ViewportSize.Y * (0.1 + 0.3 * math.clamp(left, 0, 1))
	hoop.Position = UDim2.fromOffset(screen.X, screen.Y)
	hoop.Size = UDim2.fromOffset(side, side)
	hoopRim.Color = if open then Ui.GREEN else Ui.WHITE
end

--- El suelo tiembla tras el martillazo.
function PowerView.quake(at: Vector3, radius: number, mine: boolean)
	local color = PowerView.COLORS.hammer
	disc(at, 2, color, 0.4, radius)
	Stage.ring(at, 2, radius * 1.5, color, 0.6)
	for index = 0, 5 do
		local angle = index * math.pi / 3 + 0.3
		local frame = CFrame.new(at.X, 0.4, at.Z) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, radius * 0.5)
		piece("block", Vector3.new(0.7, 0.4, radius * 0.9), frame, Ui.INK, 0.8)
	end
	if mine then
		Sfx.play("boom", 0.7)
		Fx.shake(1.6)
	end
end

return PowerView
