--!strict
--[[
	Piezas de interfaz. Todo en ESCALA + restricciones (skill roblox-ui): la misma
	pantalla sirve en un móvil de 5" y en un monitor. Estilo: trazo oscuro grueso,
	colores planos muy saturados y botones con «labio» que se hunden al pulsar.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Sfx = require(script.Parent.Sfx)

export type ButtonProps = {
	parent: Instance?,
	text: string?,
	icon: string?,
	color: Color3?,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	aspect: number?,
	maxText: number?,
	z: number?,
	onClick: (() -> ())?,
}
export type Button = {
	root: TextButton,
	face: Frame,
	label: TextLabel,
	setText: (text: string) -> (),
	setColor: (color: Color3) -> (),
	setEnabled: (enabled: boolean) -> (),
	pop: () -> (),
}

local Ui = {}

Ui.INK = Color3.fromRGB(35, 26, 61)
Ui.WHITE = Color3.fromRGB(255, 255, 255)
Ui.GREEN = Color3.fromRGB(76, 214, 84)
Ui.BLUE = Color3.fromRGB(56, 162, 255)
Ui.YELLOW = Color3.fromRGB(255, 200, 40)
Ui.ORANGE = Color3.fromRGB(255, 140, 46)
Ui.RED = Color3.fromRGB(255, 82, 92)
Ui.PINK = Color3.fromRGB(255, 106, 193)
Ui.PURPLE = Color3.fromRGB(158, 100, 255)
Ui.TEAL = Color3.fromRGB(38, 208, 196)
Ui.GRAY = Color3.fromRGB(150, 146, 168)
Ui.PANEL = Color3.fromRGB(255, 248, 232)
Ui.CARD = Color3.fromRGB(255, 255, 255)
Ui.SOFT = Color3.fromRGB(238, 226, 205)

Ui.RARITY = {
	Common = Color3.fromRGB(120, 200, 110),
	Rare = Color3.fromRGB(64, 156, 255),
	Epic = Color3.fromRGB(176, 92, 255),
	Legendary = Color3.fromRGB(255, 170, 30),
	Mythic = Color3.fromRGB(255, 70, 110),
	Secret = Color3.fromRGB(40, 36, 66),
} :: { [string]: Color3 }

Ui.FONT = Font.fromEnum(Enum.Font.FredokaOne)
Ui.TITLE = Font.fromEnum(Enum.Font.LuckiestGuy)
--- lo que hay que bajar un texto en LuckiestGuy (fracción de la cara del botón)
local TITLE_DROP = 0.075

-- vocabulario de animación: siempre los mismos ritmos
Ui.FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
Ui.SMOOTH = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
Ui.BOUNCY = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

--- Crea una instancia con propiedades e hijos. Parent se asigna al final.
function Ui.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className :: any) :: any
	local parent: Instance? = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function Ui.tween(instance: Instance, info: TweenInfo, goal: { [string]: any }): Tween
	local tween = TweenService:Create(instance, info, goal)
	tween:Play()
	return tween
end

function Ui.corner(radius: number): Instance
	return Ui.new("UICorner", { CornerRadius = UDim.new(radius, 0) })
end

function Ui.stroke(thickness: number, color: Color3?): Instance
	return Ui.new("UIStroke", {
		Thickness = thickness,
		Color = color or Ui.INK,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

function Ui.aspect(ratio: number): Instance
	return Ui.new("UIAspectRatioConstraint", { AspectRatio = ratio })
end

function Ui.pad(x: number, y: number): Instance
	return Ui.new("UIPadding", {
		PaddingLeft = UDim.new(x, 0),
		PaddingRight = UDim.new(x, 0),
		PaddingTop = UDim.new(y, 0),
		PaddingBottom = UDim.new(y, 0),
	})
end

--- Pantalla propia, dentro de la zona segura del dispositivo.
function Ui.screen(name: string, order: number): ScreenGui
	local gui = Ui.new("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	return gui
end

--- Los topes de letra (`maxText`) están pensados para una pantalla de 720 de alto. En una
--- mayor crecen con ella: si no, las cajas crecen y la letra se queda pequeña dentro.
local LETTER_SCREEN = 720
local limits: { [UITextSizeConstraint]: number } = setmetatable({}, { __mode = "k" }) :: any
local growth = 1

local function regrow()
	local camera = workspace.CurrentCamera
	growth = math.clamp((if camera then camera.ViewportSize.Y else 0) / LETTER_SCREEN, 1, 2.5)
	for limit, size in limits do
		limit.MaxTextSize = math.floor(size * growth)
	end
end

if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(regrow)
	regrow()
end

--- Texto escalado con contorno. `props` admite cualquier propiedad de TextLabel.
function Ui.text(props: { [string]: any }): TextLabel
	local maxText = props.maxText or 48
	local stroke = props.stroke
	props.maxText = nil
	props.stroke = nil
	local merged: { [string]: any } = {
		BackgroundTransparency = 1,
		FontFace = Ui.FONT,
		TextColor3 = Ui.WHITE,
		TextScaled = true,
		Text = "",
		Size = UDim2.fromScale(1, 1),
	}
	for key, value in props do
		merged[key] = value
	end
	local label = Ui.new("TextLabel", merged)
	local limit: UITextSizeConstraint = Ui.new("UITextSizeConstraint", {
		MaxTextSize = math.floor(maxText * growth),
		MinTextSize = 7,
		Parent = label,
	})
	limits[limit] = maxText
	if stroke ~= false then
		Ui.outline(label, if type(stroke) == "number" then stroke else 2)
	end
	return label
end

--- Contorno de letra que se funde con ella. En Roblox `UIStroke.Transparency` va aparte de
--- `TextTransparency`: sin esto, al fundir un texto el borde oscuro se queda para siempre.
function Ui.outline(label: TextLabel | TextButton | TextBox, thickness: number, color: Color3?): UIStroke
	local edge: UIStroke = Ui.new("UIStroke", {
		Thickness = thickness,
		Color = color or Ui.INK,
		LineJoinMode = Enum.LineJoinMode.Round,
		Transparency = label.TextTransparency,
		Parent = label,
	})
	label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		edge.Transparency = label.TextTransparency
	end)
	return edge
end

function Ui.frame(props: { [string]: any }, children: { Instance }?): Frame
	if props.BorderSizePixel == nil then
		props.BorderSizePixel = 0
	end
	return Ui.new("Frame", props, children)
end

function Ui.darker(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function Ui.lighter(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

local function gradient(color: Color3): ColorSequence
	return ColorSequence.new(Ui.lighter(color, 0.22), color)
end

function Ui.button(props: ButtonProps): Button
	local color = props.color or Ui.GREEN
	local root: TextButton = Ui.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = props.size or UDim2.fromScale(0.2, 0.1),
		Position = props.position or UDim2.fromScale(0, 0),
		AnchorPoint = props.anchor or Vector2.zero,
		LayoutOrder = props.order or 0,
		ZIndex = props.z or 1,
	})
	if props.aspect then
		Ui.aspect(props.aspect).Parent = root
	end
	local scale: UIScale = Ui.new("UIScale", { Parent = root })
	local lip = Ui.frame({
		Name = "Lip",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ui.darker(color, 0.38),
		Parent = root,
	}, { Ui.corner(0.22), Ui.stroke(2.5) })
	local face = Ui.frame({
		Name = "Face",
		Size = UDim2.fromScale(1, 0.89),
		BackgroundColor3 = Ui.WHITE,
		ZIndex = 2,
		Parent = root,
	}, { Ui.corner(0.24) })
	local shade: UIGradient = Ui.new("UIGradient", { Color = gradient(color), Rotation = 90, Parent = face })
	local hasIcon = props.icon ~= nil
	local hasText = props.text ~= nil
	local label = Ui.text({
		Name = "Label",
		Text = props.text or props.icon or "",
		Size = if hasIcon and hasText then UDim2.fromScale(0.66, 0.74) else UDim2.fromScale(0.9, 0.76),
		Position = if hasIcon and hasText then UDim2.fromScale(0.64, 0.5) else UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		maxText = props.maxText or 44,
		Parent = face,
	})
	if hasIcon and hasText then
		Ui.text({
			Name = "Icon",
			Text = props.icon,
			Size = UDim2.fromScale(0.28, 0.8),
			Position = UDim2.fromScale(0.17, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 3,
			stroke = false,
			Parent = face,
		})
	end

	-- LuckiestGuy se dibuja alta dentro de su caja: en los botones se compensa
	local rest = label.Position
	local function centre()
		local low = label.FontFace.Family == Ui.TITLE.Family
		label.Position = rest + UDim2.fromScale(0, if low then TITLE_DROP else 0)
	end
	label:GetPropertyChangedSignal("FontFace"):Connect(centre)
	centre()

	local enabled = true
	local live: Tween? = nil
	local function scaleTo(value: number, info: TweenInfo)
		if live then
			live:Cancel()
		end
		live = Ui.tween(scale, info, { Scale = value })
	end
	local function press()
		if enabled then
			face.Position = UDim2.fromScale(0, 0.08)
			scaleTo(0.95, Ui.FAST)
		end
	end
	local function release()
		face.Position = UDim2.fromScale(0, 0)
		scaleTo(1, Ui.BOUNCY)
	end
	root.MouseButton1Down:Connect(press)
	root.MouseButton1Up:Connect(release)
	root.MouseEnter:Connect(function()
		if enabled then
			scaleTo(1.05, Ui.FAST)
		end
	end)
	root.MouseLeave:Connect(release)
	-- Activated: ratón, toque y mando con el mismo código
	root.Activated:Connect(function()
		if not enabled then
			Sfx.play("deny")
			return
		end
		Sfx.play("click")
		if props.onClick then
			props.onClick()
		end
	end)

	local handle = {} :: any
	handle.root = root
	handle.face = face
	handle.label = label
	function handle.setText(text: string)
		if label.Text ~= text then
			label.Text = text
		end
	end
	local function paint(shown: Color3)
		shade.Color = gradient(shown)
		lip.BackgroundColor3 = Ui.darker(shown, 0.38)
	end
	function handle.setColor(value: Color3)
		color = value
		paint(if enabled then color else Ui.GRAY)
	end
	function handle.setEnabled(value: boolean)
		if enabled == value then
			return
		end
		enabled = value
		paint(if value then color else Ui.GRAY)
	end
	function handle.pop()
		scale.Scale = 1.18
		scaleTo(1, Ui.BOUNCY)
	end
	if props.parent then
		root.Parent = props.parent
	end
	return handle
end

--- Barra de progreso con texto. set(0..1, texto)
function Ui.bar(props: {
	parent: Instance,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	order: number?,
	z: number?,
}): { root: Frame, set: (fraction: number, text: string?) -> (), label: TextLabel, fill: Frame }
	local root = Ui.frame({
		Size = props.size,
		Position = props.position or UDim2.fromScale(0, 0),
		AnchorPoint = props.anchor or Vector2.zero,
		BackgroundColor3 = Ui.darker(Ui.INK, 0.1),
		LayoutOrder = props.order or 0,
		ZIndex = props.z or 1,
		ClipsDescendants = false,
	}, { Ui.corner(0.5), Ui.stroke(2) })
	local fill = Ui.frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = props.color or Ui.GREEN,
		ZIndex = 2,
		Parent = root,
	}, { Ui.corner(0.5) })
	local label = Ui.text({
		Size = UDim2.fromScale(0.94, 0.82),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		maxText = 26,
		Parent = root,
	})
	root.Parent = props.parent
	return {
		root = root,
		label = label,
		fill = fill,
		set = function(fraction: number, text: string?)
			local clamped = math.clamp(fraction, 0, 1)
			fill.Visible = clamped > 0.01
			Ui.tween(fill, Ui.FAST, { Size = UDim2.fromScale(math.max(0.06, clamped), 1) })
			if text then
				label.Text = text
			end
		end,
	}
end

--- Golpe de escala sobre cualquier elemento (necesita/crea un UIScale).
function Ui.pop(target: GuiObject, amount: number?)
	local scale: UIScale = target:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", { Parent = target })
	scale.Scale = amount or 1.2
	Ui.tween(scale, Ui.BOUNCY, { Scale = 1 })
end

return Ui
