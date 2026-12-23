--!strict
--[[
	Tutorial visual: una mano que señala y una frase corta. Un solo objetivo a la
	vez, sin bloquear el juego y sin párrafos: se aprende haciendo.
]]

local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Ui)

local Guide = {}

local hand: TextLabel
local bubble: Frame
local bubbleText: TextLabel
local target: GuiObject? = nil
local connection: RBXScriptConnection? = nil
local gui: ScreenGui

local function follow()
	local object = target
	if not object or not object.Parent then
		return
	end
	local at = object.AbsolutePosition - gui.AbsolutePosition
	local size = object.AbsoluteSize
	local bob = math.sin(os.clock() * 7) * 8
	hand.Position = UDim2.fromOffset(at.X + size.X * 0.62, at.Y + size.Y * 0.62 + bob)
	-- el globo va encima; si no cabe, debajo
	local above = at.Y > gui.AbsoluteSize.Y * 0.24
	bubble.AnchorPoint = Vector2.new(0.5, if above then 1 else 0)
	local width = bubble.AbsoluteSize.X
	local x = math.clamp(at.X + size.X / 2, width / 2 + 6, gui.AbsoluteSize.X - width / 2 - 6)
	bubble.Position = UDim2.fromOffset(x, if above then at.Y - 12 else at.Y + size.Y + 44)
end

function Guide.point(object: GuiObject, text: string)
	target = object
	bubbleText.Text = text
	hand.Visible = true
	bubble.Visible = true
	Ui.pop(bubble, 0.7)
	if not connection then
		connection = RunService.Heartbeat:Connect(follow)
	end
end

--- Frase sin flecha, centrada arriba.
function Guide.say(text: string)
	target = nil
	hand.Visible = false
	bubble.Visible = true
	bubbleText.Text = text
	bubble.AnchorPoint = Vector2.new(0.5, 0)
	bubble.Position = UDim2.fromScale(0.5, 0.2)
	Ui.pop(bubble, 0.7)
end

function Guide.clear()
	target = nil
	hand.Visible = false
	bubble.Visible = false
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

function Guide.start()
	gui = Ui.screen("Guide", 80)
	hand = Ui.text({
		Text = "👆",
		stroke = false,
		Size = UDim2.fromScale(0.09, 0.14),
		AnchorPoint = Vector2.new(0.3, 0.1),
		Visible = false,
		ZIndex = 3,
		Parent = gui,
	})
	bubble = Ui.frame({
		Size = UDim2.fromScale(0.34, 0.11),
		BackgroundColor3 = Ui.WHITE,
		Visible = false,
		ZIndex = 2,
		Parent = gui,
	}, { Ui.corner(0.35), Ui.stroke(3) })
	bubbleText = Ui.text({
		TextColor3 = Ui.INK,
		stroke = false,
		Size = UDim2.fromScale(0.92, 0.78),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		maxText = 32,
		ZIndex = 3,
		Parent = bubble,
	})
end

return Guide
