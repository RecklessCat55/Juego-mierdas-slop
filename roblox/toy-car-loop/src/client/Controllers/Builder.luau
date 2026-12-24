--!strict
--[[ El editor de puertas. (Provisional: ver docs/CONTRATO.md) ]]

local Ui = require(script.Parent.Parent.Kit.Ui)

local Builder = {}

local root: GuiObject

function Builder.isOpen(): boolean
	return false
end

function Builder.open() end
function Builder.close() end

--- Tarjeta de la puerta puesta en `slot`, o el hueco para añadir una.
function Builder.slotButton(_slot: number): GuiObject
	return root
end

function Builder.start()
	local gui = Ui.screen("Builder", 30)
	root = Ui.frame({ Size = UDim2.fromScale(0.1, 0.1), Parent = gui })
end

return Builder
