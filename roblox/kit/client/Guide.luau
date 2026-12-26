--!strict
--[[
	Tutorial visual: una mano que señala y una frase corta. Un solo objetivo a la
	vez, sin bloquear el juego y sin párrafos: se aprende haciendo. El globo dura
	`Guide.SHOW` s como mucho y no tapa el centro; la mano se queda señalando.
]]

local RunService = game:GetService("RunService")

local Pop = require(script.Parent.Pop)
local Ui = require(script.Parent.Ui)

local Guide = {}

--- segundos que dura un globo
Guide.SHOW = 4

local WIDE, SIDE = UDim2.fromScale(0.34, 0.11), UDim2.fromScale(0.25, 0.1)
local hand: TextLabel
local bubble: Frame
local bubbleText: TextLabel
local target: GuiObject? = nil
local connection: RBXScriptConnection? = nil
local gui: ScreenGui
--- hay un consejo en marcha (aunque ahora se esconda porque pasa un protagonista)
local busy = false
--- el globo sigue puesto (si no, sólo queda la mano) y cuál es
local talking = false
local token = 0

local function follow()
	-- nunca a la vez que un cartel protagonista
	local quiet = not Pop.busy()
	bubble.Visible = quiet and talking
	hand.Visible = quiet and target ~= nil
	local object = target
	if not object or not object.Parent then
		return
	end
	local at = object.AbsolutePosition - gui.AbsolutePosition
	local size = object.AbsoluteSize
	local bob = math.sin(os.clock() * 7) * 8
	hand.Position = UDim2.fromOffset(at.X + size.X * 0.62, at.Y + size.Y * 0.62 + bob)
	local screen, own = gui.AbsoluteSize, bubble.AbsoluteSize
	local center = at + size / 2
	local side = center.X < screen.X * 0.3 or center.X > screen.X * 0.7
	bubble.Size = if side then SIDE else WIDE
	if side then
		-- botones de los lados: debajo (o encima) y pegado a su borde, fuera del centro
		local right = center.X > screen.X / 2
		local under = at.Y + size.Y + own.Y + 8 < screen.Y
		bubble.AnchorPoint = Vector2.new(if right then 1 else 0, if under then 0 else 1)
		bubble.Position = UDim2.fromOffset(
			if right then math.min(screen.X - 6, at.X + size.X) else math.max(6, at.X),
			if under then at.Y + size.Y + 8 else at.Y - 8
		)
	else
		local above = at.Y > screen.Y * 0.24
		bubble.AnchorPoint = Vector2.new(0.5, if above then 1 else 0)
		-- justo sobre el botón de acción (abajo del todo), sin subir al centro
		local over = math.min(at.Y - 8, screen.Y * 0.83)
		bubble.Position = UDim2.fromOffset(center.X, if above then over else at.Y + size.Y + 8)
	end
end

--- ¿Hay algo señalado ahora mismo?
function Guide.isBusy(): boolean
	return busy
end

local function begin()
	busy = true
	talking = true
	token += 1
	local mine = token
	task.delay(Guide.SHOW, function()
		if token == mine then
			if target then
				Guide.hush()
			else
				Guide.clear()
			end
		end
	end)
	Ui.pop(bubble, 0.7)
	if not connection then
		connection = RunService.Heartbeat:Connect(follow)
	end
	follow()
end

function Guide.point(object: GuiObject, text: string)
	target = object
	bubbleText.Text = text
	begin()
end

--- Frase sin flecha, encima del botón de acción.
function Guide.say(text: string)
	target = nil
	bubbleText.Text = text
	bubble.Size = WIDE
	bubble.AnchorPoint = Vector2.new(0.5, 1)
	bubble.Position = UDim2.fromScale(0.5, 0.83)
	begin()
end

--- Quita el globo y deja la mano (al conducir o lanzar, y pasado su tiempo).
function Guide.hush()
	talking = false
	bubble.Visible = false
end

function Guide.clear()
	token += 1
	talking = false
	busy = false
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
		Size = WIDE,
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
