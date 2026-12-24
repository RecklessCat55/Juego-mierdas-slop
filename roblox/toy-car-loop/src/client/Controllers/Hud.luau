--!strict
--[[ Dinero, menús y mejoras. (Provisional: ver docs/CONTRATO.md) ]]

local Ui = require(script.Parent.Parent.Kit.Ui)

local Hud = {}

local root: GuiObject

--- Botón de menú («builder», «index», «rebirth», «perks», «quests», «gifts», «shop»…).
function Hud.menuButton(_id: string): GuiObject
	return root
end

--- Botón de mejora («engine», «speed», «cars»).
function Hud.upgradeButton(_id: string): GuiObject
	return root
end

function Hud.canRebirth(): boolean
	return false
end

function Hud.start()
	local gui = Ui.screen("Hud", 10)
	root = Ui.frame({ Size = UDim2.fromScale(0.1, 0.1), Parent = gui })
end

return Hud
