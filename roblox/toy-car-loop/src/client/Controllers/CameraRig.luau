--!strict
--[[
	Las cámaras del juego: la de Roblox al pasear, la vista de tu pista desde el otro
	lado del desfile, subido a un coche, desde arriba para el editor y la de la carrera.
	Los cambios se funden y mover al personaje siempre devuelve la cámara.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local GateArt = require(Shared.Art.GateArt)
local Layout = require(Shared.Util.Layout)
local Signal = require(Shared.Kit.Signal)
local TrackPath = require(Shared.Util.TrackPath)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

export type Mode = "walk" | "track" | "ride" | "build" | "race"

local CameraRig = {}

--- (modo nuevo)
CameraRig.Changed = Signal.new() :: Signal.Signal<Mode>

--- La tarjeta del desfile, en fracción de la zona segura (la dibuja ParadeView).
CameraRig.CARD = { width = 0.42, height = 0.25, bottom = 0.985, ratio = 3.3 }

--- hacia dónde mira la vista de la pista, en coordenadas de la parcela (−Z es el desfile);
--- la distancia se calcula para que quepa en el hueco que dejan los menús. Más picada, la
--- cinta del desfile (en primer plano) no cabría debajo sin encoger la pista
local TRACK_EYE = Vector3.new(0, 48, -121)
local TRACK_AIM = Vector3.new(0, 0, -26)
--- bordes de ese hueco: rejilla de menús y dinero (Hud), mejoras y turbo, y arriba nada
local MENU_RIGHT = 0.238
local PANEL_LEFT = 0.787
local TOP_EDGE = 0.02
local EDGE = 0.008
--- los coches en venta tienen que seguir viéndose (y tocándose) por abajo
local BELT_LOW = 0.94
local BELT_SPOT = Vector3.new(0, 2.5, -Config.World.plotX)
--- lo que ocupa a lo ancho la pista y lo que sobresale por encima un coche
local TRACK_HALF = Config.World.trackWidth / 2 + 1.5
local CAR_TALL = 5
--- TrackView levanta las pistas sobre la alfombra
local RAISE = 0.5
local TRACK_FOV = 40
local BUILD_FOV = 40
local RIDE_FOV = 66
local BLEND_SECONDS = 0.55

local player = Players.LocalPlayer :: Player
local mode: Mode = "walk"
--- ya se ha elegido cámara alguna vez (si no, al saber la parcela se entra en `track`)
local chosen = false
local follow: (() -> CFrame?)? = nil
local blend = 1
local from = CFrame.identity
local fromFov = 70
local since = 0
--- lo suavizado al ir subido
local heading = Vector3.zAxis
local lean = Vector3.yAxis
local seat: Vector3? = nil
--- alto y cola del coche al que se va subido
local tall, tail = 0, 0
local aim = Vector3.zero
local last: Vector3? = nil
local pace = 0
local button: Ui.Button
local screen: ScreenGui
--- la vista de la pista ya calculada (local a la parcela); `dirty` = hay que rehacerla
local overviewLocal = CFrame.identity
local overviewWorld = CFrame.identity
local overviewPlot = 0
local dirty = true
--- borde de arriba de la tarjeta, de −1 (abajo) a 1 (arriba) de la ventana
local cardEdge = -0.45

local function camera(): Camera
	return workspace.CurrentCamera
end

local plotIndex = 0
local plotCFrame = CFrame.identity
local function plotFrame(): CFrame?
	local index = Store.get("plot")
	if type(index) ~= "number" then
		return nil
	end
	if index ~= plotIndex then
		plotIndex, plotCFrame = index, Layout.plot(index)
	end
	return plotCFrame
end

local function paintButton()
	if button then
		button.root.Visible = mode ~= "build" and mode ~= "race" and chosen
		button.setColor(if mode == "walk" then Ui.BLUE else Ui.ORANGE)
		button.setText(if mode == "walk" then "🎥" else "🚶")
	end
end

local function enter(next: Mode, frame: (() -> CFrame?)?)
	chosen = true
	follow = frame
	since = os.clock()
	seat, last, pace = nil, nil, 0
	if mode ~= next or next == "ride" then
		local view = camera()
		from, fromFov = view.CFrame, view.FieldOfView
		blend = if mode == "walk" and next == "walk" then 1 else 0
		local changed = mode ~= next
		mode = next
		if next == "walk" then
			view.CameraType = Enum.CameraType.Custom
			view.FieldOfView = 70
			blend = 1
		end
		if changed then
			CameraRig.Changed:Fire(next)
		end
	end
	paintButton()
end

function CameraRig.mode(): Mode
	return mode
end

--- La cámara normal de Roblox.
function CameraRig.walk()
	enter("walk")
end

--- Vista general de la pista propia, con el desfile en primer plano.
function CameraRig.track()
	enter("track")
end

--- Subida a algo que se mueve. `frame` se llama cada fotograma; nil = se acabó.
--- `height` y `rear` son lo que sobresale del marco: un coche gigante se ve de más lejos.
function CameraRig.ride(frame: () -> CFrame?, height: number?, rear: number?)
	tall, tail = height or 0, rear or 0
	enter("ride", frame)
end

--- Desde arriba, para mover puertas.
function CameraRig.build()
	enter("build")
end

function CameraRig.race(frame: () -> CFrame?)
	enter("race", frame)
end

--- Coloca la cámara de la pista: misma inclinación siempre, y tan cerca como permita
--- que el circuito entero quede entre los menús y por encima de la tarjeta. Cada punto
--- pone un tope a la posición de la cámara, así que sale de una sola pasada.
local function frameTrack()
	dirty = false
	local size = camera().ViewportSize
	local safe = screen.AbsoluteSize
	if safe.X < 1 or safe.Y < 1 then
		safe, dirty = size, true
	end
	local inset = GuiService:GetGuiInset()
	local insetX = math.max(inset.X, (size.X - safe.X) / 2)
	local card = CameraRig.CARD
	local cardTall = math.min(card.height * safe.Y, card.width * safe.X / card.ratio)
	local left = insetX + (MENU_RIGHT + EDGE) * safe.X
	local right = insetX + (PANEL_LEFT - EDGE) * safe.X
	local top = inset.Y + TOP_EDGE * safe.Y
	local bottom = inset.Y + (card.bottom - EDGE) * safe.Y - cardTall
	cardEdge = 1 - bottom / size.Y * 2

	local half = math.tan(math.rad(TRACK_FOV / 2))
	local wide = half * size.X / size.Y
	local kl = (left / size.X * 2 - 1) * wide
	local kr = (right / size.X * 2 - 1) * wide
	local kb = cardEdge * half
	local kt = (1 - top / size.Y * 2) * half
	local look = CFrame.lookAt(TRACK_EYE, TRACK_AIM).Rotation + TRACK_AIM
	local minL, maxR, minB, maxT = math.huge, -math.huge, math.huge, -math.huge
	local function take(point: Vector3)
		local q = look:PointToObjectSpace(point)
		minL = math.min(minL, q.X + kl * q.Z)
		maxR = math.max(maxR, q.X + kr * q.Z)
		minB = math.min(minB, q.Y + kb * q.Z)
		maxT = math.max(maxT, q.Y + kt * q.Z)
	end

	local path = TrackPath.get(math.max(1, Store.number("layout")))
	local raise = Vector3.new(0, RAISE, 0)
	for _, frame in path.frames do
		local middle = frame.Position + raise
		local side = frame.RightVector * TRACK_HALF
		take(middle + side)
		take(middle - side)
		-- el canto de los bordillos y el pie de los arcos quedan por debajo del asfalto
		take(middle + side - Vector3.yAxis * 1.2)
		take(middle - side - Vector3.yAxis * 1.2)
		take(middle + Vector3.yAxis * CAR_TALL)
	end
	-- los carteles de las puertas van muy por encima del asfalto
	local slots = math.max(Config.Gates.slots, Store.number("slots"))
	for _, at in TrackPath.gates(path, slots) do
		take(TrackPath.at(path, at).Position + raise + Vector3.yAxis * (GateArt.TOP + 1.5))
	end

	local belt = look:PointToObjectSpace(BELT_SPOT)
	local kBelt = (1 - (inset.Y + BELT_LOW * safe.Y) / size.Y * 2) * half
	local low = belt.Y + kBelt * belt.Z
	local far = math.max((maxR - minL) / (kr - kl), (maxT - minB) / (kt - kb), (maxT - low) / (kt - kBelt))
	local x = (maxR + minL - (kr + kl) * far) / 2
	local y = (maxT - kt * far + math.min(minB - kb * far, low - kBelt * far)) / 2
	overviewLocal = look * CFrame.new(x, y, far)
	overviewPlot = 0
end

local function overview(plot: CFrame): (CFrame, number)
	if dirty then
		frameTrack()
	end
	if overviewPlot ~= plotIndex then
		overviewPlot = plotIndex
		overviewWorld = plot * overviewLocal
	end
	return overviewWorld, TRACK_FOV
end

--- La pista ha cambiado de sitio o de forma: la cámara viaja hasta la vista nueva.
local function reframe()
	dirty = true
	if mode == "track" and chosen and blend >= 1 and os.clock() - since > 1 then
		local view = camera()
		from, fromFov, blend = view.CFrame, view.FieldOfView, 0
	end
end

--- Casi desde arriba, con el sitio libre abajo para la tira del editor.
local function above(plot: CFrame): (CFrame, number)
	local size = camera().ViewportSize
	local half = math.tan(math.rad(BUILD_FOV / 2))
	local height = math.max(58 / half, 50 / (half * size.X / size.Y))
	local target = plot:PointToWorldSpace(Vector3.new(0, 0, -9))
	local eye = plot:PointToWorldSpace(Vector3.new(0, height, -9 - height * 0.3))
	return CFrame.lookAt(eye, target), BUILD_FOV
end

--- Detrás y encima de un coche, con el morro a la vista. No copia sus volteretas: en
--- un rizo o un tirabuzón la cámara se queda donde estaba y mira cómo lo da. Con `rear`
--- (lo que mide la cola) se baja la mirada lo justo para que el coche quede sobre la tarjeta.
local function onBoard(car: CFrame, dt: number, high: number, back: number, rear: number?): (CFrame, number)
	local calm = Fx.isCalm()
	local flat = car.LookVector * Vector3.new(1, 0, 1)
	local upright = car.UpVector.Y > 0.65
	local ease = 1 - math.exp(-(if calm then 3 else 6) * dt)
	if upright and flat.Magnitude > 0.3 then
		local wanted = flat.Unit
		if seat == nil then
			heading = wanted
		elseif wanted:Dot(heading) > -0.2 then
			local mixed = heading:Lerp(wanted, ease)
			heading = if mixed.Magnitude > 0.01 then mixed.Unit else wanted
		end
	end
	local tilt = if upright and not calm then Vector3.yAxis:Lerp(car.UpVector, 0.3) else Vector3.yAxis
	lean = if seat then lean:Lerp(tilt, ease).Unit else Vector3.yAxis
	local eye = car.Position - heading * back + Vector3.yAxis * high
	local target = car.Position + heading * 5 + Vector3.yAxis * 2
	if rear then
		local below = math.atan(high / math.max(1, back - rear))
		local room = math.atan(-cardEdge * math.tan(math.rad(RIDE_FOV / 2)))
		local dip = math.max(math.atan((high - 2) / (back + 5)), below - room)
		-- a un gigante se le mira un poco de lado: de frente su cuerpo esconde el morro
		local side = math.clamp((tall - 6) * 2, 0, 14)
		local look = heading
		if side > 0 then
			local right = heading:Cross(Vector3.yAxis)
			eye += right * side
			look = (heading * (back + 5) - right * side).Unit
		end
		target = eye + (look * math.cos(dip) - Vector3.yAxis * math.sin(dip)) * (back + 5)
	end
	local snap = 1 - math.exp(-(if calm then 7 else 11) * dt)
	local old = seat
	if old and not upright and (car.Position - old).Magnitude < 80 then
		-- si siguiera al coche, en lo alto del rizo miraría la pista por detrás
		eye = old :: Vector3
		target = aim:Lerp(car.Position, snap)
	elseif old and (eye - old).Magnitude < 60 then
		eye = old:Lerp(eye, snap)
		target = aim:Lerp(target, snap)
	end
	seat, aim = eye, target
	if last then
		pace += ((car.Position - last).Magnitude / math.max(dt, 1e-3) - pace) * math.min(1, dt * 4)
	end
	last = car.Position
	local rush = if calm then 0 else math.clamp((pace - 50) / 35, 0, 1)
	return CFrame.lookAt(eye, target, lean), RIDE_FOV + rush * 10
end

local function goal(dt: number): (CFrame?, number)
	if mode == "ride" or mode == "race" then
		local car = if follow then follow() else nil
		if not car then
			enter("track")
			return nil, 0
		end
		if mode == "ride" then
			return onBoard(car, dt, math.max(7, tall * 1.7), math.max(14, tail * 1.6 + 11), tail)
		end
		return onBoard(car, dt, 15, 27)
	end
	local plot = plotFrame()
	if not plot then
		return nil, 0
	end
	if mode == "build" then
		return above(plot)
	end
	return overview(plot)
end

--- ¿El jugador está intentando andar?
local function walking(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and (humanoid.MoveDirection.Magnitude > 0.2 or humanoid.Jump)
end

local function step(dt: number)
	if mode == "walk" then
		return
	end
	if (mode == "track" or mode == "ride") and os.clock() - since > 0.4 and walking() then
		enter("walk")
		return
	end
	local view = camera()
	if view.CameraType ~= Enum.CameraType.Scriptable then
		view.CameraType = Enum.CameraType.Scriptable
	end
	local frame, fov = goal(dt)
	if not frame then
		return
	end
	if blend < 1 then
		blend = math.min(1, blend + dt / (if Fx.isCalm() then BLEND_SECONDS * 1.6 else BLEND_SECONDS))
		local t = 1 - (1 - blend) ^ 3
		frame = from:Lerp(frame, t)
		fov = fromFov + (fov - fromFov) * t
	end
	view.CFrame = frame
	view.FieldOfView = fov
end

function CameraRig.start()
	screen = Ui.screen("Camera", 12)
	button = Ui.button({
		parent = screen,
		icon = "🎥",
		color = Ui.BLUE,
		size = UDim2.fromScale(0.05, 0.09),
		aspect = 1,
		position = UDim2.fromScale(0.888, 0.012),
		anchor = Vector2.new(1, 0),
		onClick = function()
			Sfx.play("ride")
			if mode == "walk" or mode == "ride" then
				CameraRig.track()
			else
				CameraRig.walk()
			end
		end,
	})
	button.root.Visible = false

	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		dirty = true
	end)
	camera():GetPropertyChangedSignal("ViewportSize"):Connect(function()
		dirty = true
	end)
	Store.on("layout", reframe)
	Store.on("slots", reframe)
	Store.on("plot", function(index: number)
		if not chosen and type(index) == "number" then
			-- la primera imagen es ya la buena: sin viaje desde donde estuviera
			local view = camera()
			view.CameraType = Enum.CameraType.Scriptable
			local frame, fov = overview(plotFrame() :: CFrame)
			view.CFrame, view.FieldOfView = frame, fov
			enter("track")
			blend = 1
		end
	end)
	RunService:BindToRenderStep("ToyCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		step(math.min(dt, 0.1))
	end)
end

return CameraRig
