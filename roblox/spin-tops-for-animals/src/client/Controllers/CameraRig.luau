--!strict
--[[
	Tres cámaras: la normal de Roblox al pasear, una que persigue a la peonza y la
	del estadio. Los cambios se funden: nunca hay un corte seco.
]]

local RunService = game:GetService("RunService")

local CameraRig = {}

type Mode = "walk" | "run" | "nyx"
local mode: Mode = "walk"
local goal = CFrame.identity
local blend = 1
local from = CFrame.identity
local BLEND_SECONDS = 0.45

local function camera(): Camera
	return workspace.CurrentCamera
end

local function enter(next: Mode)
	if mode == next then
		return
	end
	from = camera().CFrame
	mode = next
	blend = 0
	camera().CameraType = Enum.CameraType.Scriptable
end

--- Sigue a la peonza: detrás y arriba, mirando hacia donde va.
function CameraRig.follow(position: Vector3, height: number?)
	enter("run")
	local h = height or 0
	goal = CFrame.lookAt(position + Vector3.new(-position.X * 0.12, 25 + h, -32 - h), position + Vector3.new(0, 0, 13))
end

function CameraRig.stadium(center: Vector3, angle: number)
	enter("nyx")
	local offset = Vector3.new(math.sin(angle) * 66, 58, math.cos(angle) * 66)
	goal = CFrame.lookAt(center + offset, center + Vector3.new(0, 2, 0))
end

--- Devuelve la cámara al jugador.
function CameraRig.release()
	if mode == "walk" then
		return
	end
	mode = "walk"
	blend = 1
	camera().CameraType = Enum.CameraType.Custom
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
