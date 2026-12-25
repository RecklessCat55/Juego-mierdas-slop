--!strict
--[[
	Las cámaras del juego: la de Roblox al pasear, la vista de tu pista desde el otro
	lado del desfile, subido a un coche, desde arriba para el editor y la de la carrera.
	Los cambios se funden y mover al personaje siempre devuelve la cámara.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Util.Layout)
local Signal = require(Shared.Kit.Signal)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

export type Mode = "walk" | "track" | "ride" | "build" | "race"

local CameraRig = {}

--- (modo nuevo)
CameraRig.Changed = Signal.new() :: Signal.Signal<Mode>

--- vista de la pista, en coordenadas de la parcela (−Z es el desfile)
local TRACK_EYE = Vector3.new(0, 64, -121)
local TRACK_AIM = Vector3.new(0, 0, -26)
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

local function camera(): Camera
	return workspace.CurrentCamera
end

local function plotFrame(): CFrame?
	local index = Store.get("plot")
	return if type(index) == "number" then Layout.plot(index) else nil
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

--- La pista propia vista desde el otro lado del desfile. En pantallas menos anchas se
--- aleja lo justo para que siga cabiendo.
local function overview(plot: CFrame): (CFrame, number)
	local size = camera().ViewportSize
	local back = math.max(1, 1.75 / math.max(0.5, size.X / size.Y)) ^ 0.8
	local target = plot:PointToWorldSpace(TRACK_AIM)
	local eye = plot:PointToWorldSpace(TRACK_AIM + (TRACK_EYE - TRACK_AIM) * back)
	return CFrame.lookAt(eye, target), TRACK_FOV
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
--- un rizo o un tirabuzón la cámara se queda donde estaba y mira cómo lo da.
local function onBoard(car: CFrame, dt: number, high: number, back: number): (CFrame, number)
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
			return onBoard(car, dt, math.max(6.5, tall * 1.5), math.max(13, tail + 12))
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
	local gui = Ui.screen("Camera", 12)
	button = Ui.button({
		parent = gui,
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

	Store.on("plot", function(index: number)
		if not chosen and type(index) == "number" then
			-- la primera imagen es ya la buena: sin viaje desde donde estuviera
			local view = camera()
			view.CameraType = Enum.CameraType.Scriptable
			local frame, fov = overview(Layout.plot(index))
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
