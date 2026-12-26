--!strict
--[[
	Tres cámaras: la normal de Roblox al pasear, una que persigue a la peonza y la
	del estadio. Los cambios se funden: nunca hay un corte seco.

	La que persigue se acerca y baja en cada golpe (para que se vea el contacto) y se
	abre en las embestidas (para que se vea adónde va).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Fx = require(script.Parent.Parent.Kit.Fx)

local CameraRig = {}

type Mode = "walk" | "run" | "nyx" | "duel"
local mode: Mode = "walk"
local goal = CFrame.identity
local blend = 1
local from = CFrame.identity
local BLEND_SECONDS = 0.45
local FOV = 70
--- desde la peonza: en marcha, en el golpe y embistiendo. La peonza sólo avanza, así que
--- la cámara va baja y pegada a su espalda, mirando lo que viene
local CRUISE = Vector3.new(0, 19, -23)
local CLOSE = Vector3.new(0, 14, -18)
local WIDE = Vector3.new(0, 27, -31)
--- cuánto queda del último golpe y de la última embestida (de 1 a 0)
local close = 0
local wide = 0
--- grados de apertura extra que quedan del último «empujón»
local kick = 0
--- apertura fija (la Fiebre)
local lift = 0
--- en un duelo la cámara es del duelo: nadie más la mueve ni la suelta
local held = false

local function camera(): Camera
	return workspace.CurrentCamera
end

--- La calzada de la plaza acaba junto al estadio: desde su cámara su esquina parece un
--- triángulo blanco suelto. Se esconde sólo en esta pantalla y sólo mientras se pelea.
local function showRoad(on: boolean)
	local map = workspace:FindFirstChild("Map")
	local plaza = map and map:FindFirstChild("Plaza")
	local road = plaza and plaza:FindFirstChild("Road")
	if road and road:IsA("BasePart") then
		road.LocalTransparencyModifier = if on then 0 else 1
	end
end

local function enter(next: Mode)
	if mode == next or held then
		return
	end
	showRoad(next ~= "nyx")
	from = camera().CFrame
	mode = next
	blend = 0
	camera().CameraType = Enum.CameraType.Scriptable
end

--- Sigue a la peonza: detrás y arriba, con sitio por delante para ver adónde se va.
--- Gira un poco con su rumbo (radianes, 0 = adelante) y se abre cuando va lanzada.
function CameraRig.follow(position: Vector3, heading: number, speed: number)
	if held then
		return
	end
	enter("run")
	-- en los bordes del campo la cámara no se va tan a un lado como la peonza
	local side = position.X * math.min(0.2, 8 / Config.World.laneWidth)
	local near = math.min(1, close)
	local turn = CFrame.Angles(0, heading * 0.35, 0)
	local open = 1 + math.clamp((speed - Config.Run.moveSpeed) / 220, 0, 0.3)
	local offset = turn * (CRUISE:Lerp(CLOSE, near):Lerp(WIDE, math.min(1, wide)) * open)
	local ahead = turn * Vector3.new(0, 1, 14 - 9 * near)
	goal = CFrame.lookAt(position + offset + Vector3.new(-side, 0, 0), position + ahead)
end

--- Un golpe: la cámara se arrima un momento.
function CameraRig.impact(strength: number)
	close = math.max(close, strength)
end

--- Embestida o explosión: la cámara se abre y el objetivo se ensancha un instante.
function CameraRig.burst(degrees: number)
	wide = 1.3
	close = 0
	if not Fx.isCalm() then
		kick = math.max(kick, degrees)
	end
end

function CameraRig.lift(degrees: number)
	lift = if Fx.isCalm() then 0 else degrees
end

function CameraRig.stadium(center: Vector3, angle: number)
	if held then
		return
	end
	enter("nyx")
	local offset = Vector3.new(math.sin(angle) * 66, 58, math.cos(angle) * 66)
	goal = CFrame.lookAt(center + offset, center + Vector3.new(0, 2, 0))
end

--- El duelo: un plano fijo del cuenco hasta `endDuel`.
function CameraRig.duel(at: CFrame)
	held = false
	enter("duel")
	held = true
	goal = at
end

function CameraRig.endDuel()
	if held then
		held = false
		CameraRig.release()
	end
end

--- Devuelve la cámara al jugador.
function CameraRig.release()
	if mode == "walk" or held then
		return
	end
	showRoad(true)
	mode = "walk"
	blend = 1
	close, wide, kick = 0, 0, 0
	camera().CameraType = Enum.CameraType.Custom
	camera().FieldOfView = FOV
end

function CameraRig.isFree(): boolean
	return mode == "walk"
end

function CameraRig.start()
	RunService:BindToRenderStep("GameCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if mode == "walk" then
			return
		end
		local cam = camera()
		close = math.max(0, close - dt * 1.8)
		wide = math.max(0, wide - dt * 2.2)
		kick = math.max(0, kick - dt * 30)
		cam.FieldOfView = FOV + kick + lift
		if blend < 1 then
			blend = math.min(1, blend + dt / BLEND_SECONDS)
			local t = 1 - (1 - blend) ^ 3
			cam.CFrame = from:Lerp(goal, t)
		else
			-- suavizado independiente de los fotogramas por segundo
			cam.CFrame = cam.CFrame:Lerp(goal, 1 - math.exp(-9 * dt))
		end
	end)
end

return CameraRig
