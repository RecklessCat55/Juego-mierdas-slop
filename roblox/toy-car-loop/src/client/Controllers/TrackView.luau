--!strict
--[[ Las pistas: asfalto, puertas y coches de las seis parcelas. (Provisional: ver docs/CONTRATO.md) ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Signal = require(Shared.Kit.Signal)

local TrackView = {}

--- Un coche propio cruza la meta: (dinero, dónde, coche número, es vuelta de fiesta)
TrackView.Lap = Signal.new() :: Signal.Signal<number, Vector3, number, boolean>
--- Un coche propio cruza una puerta: (sitio, lo que vale ahora, coche número)
TrackView.Gate = Signal.new() :: Signal.Signal<number, number, number>

--- Velocidad de la pista propia ahora mismo, en studs por segundo.
function TrackView.speed(): number
	return 0
end

--- Marco en el mundo del sitio de puerta `slot` de la pista propia (aunque esté vacío).
function TrackView.gateFrame(_slot: number): CFrame?
	return nil
end

--- Marco de un coche propio (para subirse a él).
function TrackView.carFrame(_slot: number): CFrame?
	return nil
end

--- Resalta un sitio de puerta propio (nil = ninguno).
function TrackView.highlight(_slot: number?) end

function TrackView.start() end

return TrackView
