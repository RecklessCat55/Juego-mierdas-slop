--!strict
--[[ Cámaras del juego. (Provisional: ver docs/CONTRATO.md) ]]

export type Mode = "walk" | "track" | "ride" | "build" | "race"

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Kit.Signal)

local CameraRig = {}

--- (modo nuevo)
CameraRig.Changed = Signal.new() :: Signal.Signal<Mode>

local mode: Mode = "walk"

function CameraRig.mode(): Mode
	return mode
end

local function enter(next: Mode)
	if mode ~= next then
		mode = next
		CameraRig.Changed:Fire(next)
	end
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
function CameraRig.ride(_frame: () -> CFrame?)
	enter("ride")
end

--- Desde arriba, para mover puertas.
function CameraRig.build()
	enter("build")
end

function CameraRig.race(_frame: () -> CFrame?)
	enter("race")
end

function CameraRig.start() end

return CameraRig
