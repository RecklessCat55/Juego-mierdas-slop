--!strict
--[[
	Conducir la peonza propia. Volante: arrastrar el pulgar por el campo, A/D o
	flechas, ratón pulsado o palanca izquierda; al soltar, 1,2 s recto y vuelve el
	piloto. Embestida: toque corto en el campo, Espacio, A o gatillo (y el botón de
	Launcher). Pinta el volante pequeño junto a la peonza y, la primera vez, una mano.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Kit.Loc)

local Kit = script.Parent.Parent.Kit
local Panels = require(Kit.Panels)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local RunView = require(script.Parent.RunView)

--- Un dedo o el ratón apoyado en el campo.
type Pointer = {
	input: InputObject,
	x: number,
	y: number,
	fromX: number,
	fromY: number,
	--- volante que había al apoyar: arrastrar lo mueve desde ahí
	base: number,
	at: number,
	moved: boolean,
}

local Drive = {}

local CONE = math.rad(Config.Run.cone)
local ACTION = "TopDrive"
local TAP_SECONDS, TAP_PIXELS = 0.25, 14

local running = false
--- cuándo se lanzó: mientras vuela al campo aún no hay volante que enseñar
local since = 0
local pointer: Pointer? = nil
local value: number? = nil
local lastInput = 0
--- ya ha conducido alguna vez en esta sesión: sobra la mano
local learnt = false

local wheelFrame: Frame
local wheelRim: UIStroke
local wheelName: TextLabel
local hint: Frame
local hand: TextLabel
local hintText: TextLabel

--- A lo mejor que haya delante, o al punto del suelo que se ha tocado.
function Drive.dash(point: Vector3?)
	-- con el aro abierto, cualquier orden de embestir es el último tirón
	if RunView.pulling() then
		RunView.pull()
		return
	end
	-- en el aire el toque no tiene suelo que señalar: va a por el volador
	if point and not RunView.airborne() then
		RunView.dash(point.X, point.Z)
		return
	end
	local x, z = RunView.aim()
	if x then
		RunView.dash(x, z)
	end
end

local function ground(x: number, y: number): Vector3?
	local ray = workspace.CurrentCamera:ScreenPointToRay(x, y)
	if ray.Direction.Y > -0.02 then
		return nil
	end
	return ray.Origin - ray.Direction * (ray.Origin.Y / ray.Direction.Y)
end

local function blocked(): boolean
	return Panels.current() ~= nil or UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen
end

--- -1…1 según las teclas y la palanca, o nil. En pantalla, la derecha es -X del
--- mundo: por eso el volante va al revés.
local function keys(): number?
	local side = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		side += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		side -= 1
	end
	if side ~= 0 then
		return side
	end
	if UserInputService.GamepadEnabled then
		for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if state.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(state.Position.X) > 0.2 then
				return -math.clamp(state.Position.X, -1, 1)
			end
		end
	end
	return nil
end

local function dragged(position: Vector3?, heading: number): number?
	local held = pointer
	if not held then
		return nil
	end
	local camera = workspace.CurrentCamera
	local width = camera.ViewportSize.X
	if held.input.UserInputType == Enum.UserInputType.Touch then
		-- volante flotante: se mide desde donde apoyó el dedo
		local range = width * 0.13
		local raw = held.base - (held.x - held.fromX) / range
		-- el ancla acompaña: volver atrás se nota en el acto
		if raw > 1 then
			held.fromX -= (raw - 1) * range
		elseif raw < -1 then
			held.fromX += (-1 - raw) * range
		end
		return math.clamp(raw, -1, 1)
	end
	-- ratón: la peonza busca el lado del puntero
	if not position or (not held.moved and os.clock() - held.at < TAP_SECONDS) then
		return math.clamp(heading / CONE, -1, 1)
	end
	local screen = camera:WorldToScreenPoint(position)
	return math.clamp(-(held.x - screen.X) / (width * 0.14), -1, 1)
end

local function paint(position: Vector3?)
	wheelFrame.Visible = position ~= nil
	if position then
		local camera = workspace.CurrentCamera
		local screen = camera:WorldToScreenPoint(position + Vector3.new(0, 2, 0))
		-- abajo y a un lado: delante va la flecha
		local size = camera.ViewportSize
		local y = screen.Y + size.Y * 0.08
		-- con la mano enseñando a arrastrar, el volante queda por encima del letrero
		if hint.Visible then
			y = math.min(y, hint.AbsolutePosition.Y - wheelFrame.AbsoluteSize.Y)
		end
		wheelFrame.Position = UDim2.fromOffset(screen.X + size.X * 0.07, y)
		local mine = value ~= nil
		wheelRim.Color = if mine then Ui.GREEN else Ui.WHITE
		wheelRim.Transparency = if mine then 0 else 0.35
		wheelFrame.Rotation = -(value or 0) * 80
		wheelName.Visible = not mine
		wheelName.Rotation = -wheelFrame.Rotation
	end
	local teach = running and not learnt and position ~= nil and Store.number("launches") <= 10
	hint.Visible = teach
	if teach then
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local swing = math.sin(os.clock() * 3.2)
		hand.Text = if touch then "👆" else "⌨️"
		hand.Position = UDim2.fromScale(0.5 + swing * 0.34, 0.62)
		hintText.Text = if touch then Loc.t("steer_hint") else "◀ A    D ▶"
	end
end

local function step()
	if not running then
		return
	end
	local position, heading = RunView.pose()
	local now = os.clock()
	local input: number? = nil
	if blocked() then
		pointer = nil
	else
		input = dragged(position, heading) or keys()
	end
	if input then
		value, lastInput = input, now
		learnt = learnt or math.abs(input - heading / CONE) > 0.35
	elseif value and now - lastInput > Config.Drive.release then
		value = nil
	elseif value then
		value = 0
	end
	RunView.steer(value)
	paint(if now - since > Config.Run.launchTime then position else nil)
end

--- Mientras se conduce, el personaje ni anda ni salta y no hay palanca en pantalla.
local function capture(on: boolean)
	GuiService.TouchControlsEnabled = not on
	if not on then
		ContextActionService:UnbindAction(ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(
		ACTION,
		function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			local code = input.KeyCode
			local fire = code == Enum.KeyCode.Space or code == Enum.KeyCode.ButtonA or code == Enum.KeyCode.ButtonR2
			if blocked() then
				return Enum.ContextActionResult.Pass
			end
			if fire and state == Enum.UserInputState.Begin then
				Drive.dash()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		3000,
		Enum.KeyCode.A,
		Enum.KeyCode.D,
		Enum.KeyCode.W,
		Enum.KeyCode.S,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.Space,
		Enum.KeyCode.ButtonA,
		Enum.KeyCode.ButtonR2,
		Enum.KeyCode.Thumbstick1
	)
end

local function build()
	local gui = Ui.screen("Drive", 15)
	wheelFrame = Ui.frame({
		Name = "Wheel",
		Size = UDim2.fromOffset(46, 46),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.45,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(0.5) })
	wheelRim = Ui.stroke(4, Ui.WHITE) :: UIStroke
	wheelRim.Parent = wheelFrame
	for _, spoke in { 0, 90, 180 } do
		local angle = math.rad(spoke)
		Ui.frame({
			Size = UDim2.fromScale(if spoke == 90 then 0.12 else 0.44, if spoke == 90 then 0.44 else 0.12),
			Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.22, 0.5 + math.sin(angle) * 0.22),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ui.WHITE,
			Parent = wheelFrame,
		})
	end
	wheelName = Ui.text({
		Text = "AUTO",
		Size = UDim2.fromScale(1.3, 0.42),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		Parent = wheelFrame,
	})
	hint = Ui.frame({
		Name = "Hint",
		Size = UDim2.fromScale(0.4, 0.2),
		Position = UDim2.fromScale(0.5, 0.71),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	hintText = Ui.text({ Size = UDim2.fromScale(1, 0.36), maxText = 34, Parent = hint })
	hand = Ui.text({
		Size = UDim2.fromScale(0.3, 0.55),
		AnchorPoint = Vector2.new(0.5, 0.5),
		stroke = false,
		maxText = 60,
		Parent = hint,
	})
end

function Drive.start()
	build()
	RunView.Started:Connect(function()
		running, value, since = true, nil, os.clock()
		capture(true)
	end)
	RunView.Ended:Connect(function()
		running, value, pointer = false, nil, nil
		capture(false)
		RunView.steer(nil)
		paint(nil)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		if handled or not running or pointer or blocked() then
			return
		end
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local x, y = input.Position.X, input.Position.Y
		local _, heading = RunView.pose()
		pointer = {
			input = input,
			x = x,
			y = y,
			fromX = x,
			fromY = y,
			base = value or math.clamp(heading / CONE, -1, 1),
			at = os.clock(),
			moved = false,
		}
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local held = pointer
		if not held then
			return
		end
		local mouse = held.input.UserInputType == Enum.UserInputType.MouseButton1
		if input == held.input or (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
			held.x, held.y = input.Position.X, input.Position.Y
			held.moved = held.moved or math.abs(held.x - held.fromX) + math.abs(held.y - held.fromY) > TAP_PIXELS
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local held = pointer
		if not held or input.UserInputType ~= held.input.UserInputType then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch and input ~= held.input then
			return
		end
		pointer = nil
		-- un toque corto y quieto es «¡allí!»
		if running and not held.moved and os.clock() - held.at < TAP_SECONDS then
			local point = ground(held.x, held.y)
			if point then
				Drive.dash(point)
			end
		end
	end)
	RunService:BindToRenderStep("TopDrive", Enum.RenderPriority.Input.Value + 1, step)
end

return Drive
