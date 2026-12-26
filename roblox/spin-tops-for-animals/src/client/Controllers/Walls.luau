--!strict
--[[
	Los muros entre zonas. Cada jugador ve los SUYOS: los que aún no ha roto están
	en pie (y le cierran el paso) y los demás no existen para él.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Layout = require(Shared.Util.Layout)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Zones = require(Shared.Zones)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Pop = require(Kit.Pop)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

type Wall = { model: Model, bricks: { Part }, home: { CFrame }, fill: Frame, label: TextLabel, gui: BillboardGui }

local Walls = {}

local walls: { [number]: Wall } = {}
local folder: Folder
--- vida que se está viendo (baja golpe a golpe, por delante del servidor)
local shownHp = 0
local shownZone = 1
--- durante la tirada el cartel se esconde (el HUD ya lleva la vida del muro y, desde la
--- cámara de la peonza, se metía detrás): sólo sale mientras se le está pegando
local running = false
local signUntil: { [number]: number } = {}

--- Sólo el muro que toca lleva cartel: los de detrás se amontonaban a lo lejos.
local function showSigns()
	local now = os.clock()
	local nearest = math.huge
	for zone in walls do
		nearest = math.min(nearest, zone)
	end
	for zone, wall in walls do
		wall.gui.Enabled = (not running and zone == nearest) or (signUntil[zone] or 0) > now
	end
end

local function build(zone: number): Wall
	local look = Zones[zone]
	local model = Instance.new("Model")
	model.Name = "Wall" .. zone
	local bricks: { Part } = {}
	local home: { CFrame } = {}
	local z = Layout.wallZ(zone)
	local width = Config.World.laneWidth / 6
	for row = 0, 2 do
		for column = 0, 5 do
			local at = CFrame.new(-Config.World.laneWidth / 2 + (column + 0.5) * width, 4 + row * 8, z)
			local brick = Make.part({
				name = "Brick",
				size = Vector3.new(width - 0.4, 7.6, 4),
				cframe = at,
				color = if (row + column) % 2 == 0 then look.wall else look.wall:Lerp(look.wall2, 0.45),
				collide = true,
				parent = model,
			})
			table.insert(bricks, brick)
			table.insert(home, at)
		end
	end
	local anchor = Make.part({
		name = "Anchor",
		size = Vector3.new(1, 1, 1),
		cframe = CFrame.new(0, 31, z),
		color = Ui.WHITE,
		transparency = 1,
		shadow = false,
		parent = model,
	})
	local gui: BillboardGui = Ui.new("BillboardGui", {
		Size = UDim2.fromScale(44, 9),
		LightInfluence = 0,
		MaxDistance = 330,
		Adornee = anchor,
		Parent = model,
	})
	local after = Zones[zone + 1]
	Ui.text({
		Text = if after then `{after.icon} {Loc.t("zone_" .. after.id)}` else "🏆",
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(1, 0.56),
		stroke = 3,
		maxText = 90,
		Parent = gui,
	})
	local bar = Ui.frame({
		Size = UDim2.fromScale(0.8, 0.34),
		Position = UDim2.fromScale(0.1, 0.62),
		BackgroundColor3 = Ui.INK,
		Parent = gui,
	}, { Ui.corner(0.5), Ui.stroke(2.5) })
	local fill = Ui.frame(
		{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.ORANGE, Parent = bar },
		{ Ui.corner(0.5) }
	)
	local label =
		Ui.text({ Size = UDim2.fromScale(1, 0.9), Position = UDim2.fromScale(0, 0.05), ZIndex = 3, Parent = bar })
	gui.Enabled = false
	model.Parent = folder
	return { model = model, bricks = bricks, home = home, fill = fill, label = label, gui = gui }
end

local function paint(zone: number, hp: number)
	local wall = walls[zone]
	if not wall then
		return
	end
	local max = Economy.wallHp(zone)
	wall.fill.Size = UDim2.fromScale(math.max(0.02, math.clamp(hp / max, 0, 1)), 1)
	wall.label.Text = Fmt.short(math.max(0, hp))
end

--- Golpe al muro: tiembla y baja la barra. `position` es el punto de contacto y
--- `strength` 1 es un golpe normal (un golpazo hunde los ladrillos más y más lejos).
function Walls.hit(zone: number, amount: number, position: Vector3, strength: number)
	if zone ~= shownZone then
		shownZone = zone
		shownHp = Economy.wallHp(zone)
	end
	shownHp = math.max(0, shownHp - amount)
	paint(zone, shownHp)
	local wall = walls[zone]
	if not wall then
		return
	end
	signUntil[zone] = os.clock() + 1.1
	showSigns()
	task.delay(1.15, showSigns)
	local reach = 14 + 8 * strength
	for index, brick in wall.bricks do
		local home = wall.home[index]
		local near = 1 - math.abs(home.Position.X - position.X) / reach
		if near > 0 then
			brick.CFrame = home
				* CFrame.new(0, 0, near * 1.7 * strength)
				* CFrame.Angles(0, 0, (math.random() - 0.5) * 0.14 * strength)
			task.delay(0.08, function()
				if brick.Parent then
					brick.CFrame = home
				end
			end)
		end
	end
end

--- Durante la tirada propia el cartel no estorba.
function Walls.setRunning(on: boolean)
	running = on
	table.clear(signUntil)
	showSigns()
end

--- Se viene abajo: los ladrillos salen volando.
function Walls.shatter(zone: number, mine: boolean)
	local wall = walls[zone]
	if not wall then
		return
	end
	walls[zone] = nil
	wall.gui.Enabled = false
	for _, brick in wall.bricks do
		brick.CanCollide = false
	end
	if mine then
		local after = Zones[zone + 1]
		Sfx.play("break")
		Fx.shake(1.6)
		Fx.confetti()
		Fx.burst(Vector3.new(0, 12, Layout.wallZ(zone)), Zones[zone].wall, 50, 3)
		if after then
			Pop.word(Loc.t("wall_down", { zone = Loc.t("zone_" .. after.id) }), "round")
		end
	end
	task.spawn(function()
		local clock = 0
		local speed: { Vector3 } = {}
		for index in wall.bricks do
			speed[index] = Vector3.new((math.random() - 0.5) * 50, 20 + math.random() * 34, 26 + math.random() * 50)
		end
		while clock < 1.4 do
			local dt = task.wait()
			clock += dt
			for index, brick in wall.bricks do
				speed[index] -= Vector3.new(0, 95 * dt, 0)
				brick.CFrame = (brick.CFrame + speed[index] * dt) * CFrame.Angles(dt * 5, dt * 3, dt * 4)
			end
		end
		wall.model:Destroy()
	end)
end

--- Deja en pie sólo los muros que le tocan a este jugador.
local function sync()
	local zone = Store.get("zone")
	if not zone then
		return
	end
	for index = 1, Config.World.zones do
		if index >= zone and not walls[index] then
			walls[index] = build(index)
			paint(index, Economy.wallHp(index))
		elseif index < zone and walls[index] then
			-- roto fuera de cámara (p. ej. al cargar): sin espectáculo
			walls[index].model:Destroy()
			walls[index] = nil
		end
	end
	shownZone = zone
	shownHp = Store.number("wall")
	paint(zone, shownHp)
	showSigns()
end

function Walls.start()
	folder = Instance.new("Folder")
	folder.Name = "Walls"
	folder.Parent = workspace
	Store.on("zone", sync)
	Store.on("wall", sync)
end

return Walls
