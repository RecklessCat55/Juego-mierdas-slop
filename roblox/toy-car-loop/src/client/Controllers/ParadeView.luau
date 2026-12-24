--!strict
--[[ El desfile: coches que pasan, precios y tarjeta de compra. (Provisional: ver docs/CONTRATO.md) ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Kit.Signal)

local Ui = require(script.Parent.Parent.Kit.Ui)

local ParadeView = {}

--- Has comprado: (índice del coche, tamaño, acabado, se queda en la pista, dinero, es nuevo)
ParadeView.Bought = Signal.new() :: Signal.Signal<number, number, number, boolean, number, boolean>

local card: GuiObject

--- La tarjeta con el botón de comprar.
function ParadeView.card(): GuiObject
	return card
end

--- ¿Hay ahora mismo en la tarjeta un coche que mejora la pista y se puede pagar?
function ParadeView.canBuy(): boolean
	return false
end

--- Esconde la tarjeta (editor, carrera) o la vuelve a enseñar.
function ParadeView.show(_on: boolean) end

function ParadeView.start()
	local gui = Ui.screen("Parade", 15)
	card = Ui.frame({ Size = UDim2.fromScale(0.1, 0.1), Position = UDim2.fromScale(0.45, 0.8), Parent = gui })
end

return ParadeView
