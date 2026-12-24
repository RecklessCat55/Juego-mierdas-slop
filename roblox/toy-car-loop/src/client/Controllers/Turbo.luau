--!strict
--[[ El botón grande: mantener acelera, soltar en verde premia. (Provisional: ver docs/CONTRATO.md) ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Kit.Signal)

local Ui = require(script.Parent.Parent.Kit.Ui)

local Turbo = {}

--- Lo que ha salido al soltar: ("perfect" | "good" | "weak" | "crash", premio, racha)
Turbo.Result = Signal.new() :: Signal.Signal<string, number, number>
--- El jugador (no el automático) acaba de pisar.
Turbo.Pressed = Signal.new() :: Signal.Signal<>

local root: GuiObject

function Turbo.button(): GuiObject
	return root
end

--- El interruptor del automático.
function Turbo.autoButton(): GuiObject
	return root
end

function Turbo.isOn(): boolean
	return false
end

--- Calor de ahora (0..1).
function Turbo.heat(): number
	return 0
end

--- Lo esconde (editor de puertas) o lo vuelve a enseñar.
function Turbo.show(_on: boolean) end

function Turbo.start()
	local gui = Ui.screen("Turbo", 20)
	root = Ui.frame({ Size = UDim2.fromScale(0.1, 0.1), Position = UDim2.fromScale(0.8, 0.8), Parent = gui })
end

return Turbo
