--!strict
--[[ La carrera contra Nyx. (Provisional: ver docs/CONTRATO.md) ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Kit.Signal)

local RaceView = {}

--- El jugador pisa aceite (false) o un impulso (true).
RaceView.Hit = Signal.new() :: Signal.Signal<boolean>

function RaceView.isRacing(): boolean
	return false
end

function RaceView.start() end

return RaceView
