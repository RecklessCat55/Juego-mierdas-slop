--!strict
--[[
	Efectos reutilizando siempre los mismos objetos (nada de crear y destruir por
	fotograma): números en el mundo, ráfagas de partículas, confeti, monedas que
	vuelan al contador y sacudida de cámara.
]]

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)

local Fx = {}

local NUMBERS = 36
local BURSTS = 14
type NumberSlot = { anchor: Attachment, gui: BillboardGui, label: TextLabel, tween: Tween?, fade: Tween? }
type BurstSlot = { anchor: Attachment, emitter: ParticleEmitter }

local numbers: { NumberSlot } = {}
local bursts: { BurstSlot } = {}
local numberAt, burstAt = 0, 0
local screen: ScreenGui
local shake = 0
local lowFx = false

local RISE = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.42)

local function terrain(): Instance
	return workspace.Terrain
end

local function newNumber(): NumberSlot
	local anchor = Instance.new("Attachment")
	anchor.Name = "FxNumber"
	anchor.Parent = terrain()
	local gui: BillboardGui = Ui.new("BillboardGui", {
		Size = UDim2.fromScale(9, 3),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 260,
		Adornee = anchor,
		Enabled = false,
		Parent = screen,
	})
	local label = Ui.text({ FontFace = Ui.TITLE, stroke = 3, maxText = 100, Parent = gui })
	return { anchor = anchor, gui = gui, label = label, tween = nil, fade = nil }
end

--- Número flotante en el mundo. `size` 1 = normal; críticos 1.6…
function Fx.number(position: Vector3, text: string, color: Color3, size: number?)
	numberAt = numberAt % NUMBERS + 1
	local slot = numbers[numberAt]
	if not slot then
		slot = newNumber()
		numbers[numberAt] = slot
	end
	if slot.tween then
		slot.tween:Cancel()
	end
	if slot.fade then
		slot.fade:Cancel()
	end
	local scale = size or 1
	slot.anchor.WorldPosition = position + Vector3.new(math.random() * 3 - 1.5, 1, math.random() * 2 - 1)
	slot.label.Text = text
	slot.label.TextColor3 = color
	slot.label.TextTransparency = 0
	slot.gui.Size = UDim2.fromScale(9 * scale, 3 * scale)
	slot.gui.StudsOffsetWorldSpace = Vector3.zero
	slot.gui.Enabled = true
	slot.tween = Ui.tween(slot.gui, RISE, { StudsOffsetWorldSpace = Vector3.new(0, 4 + 2 * scale, 0) })
	local fade = TweenService:Create(slot.label, FADE, { TextTransparency = 1 })
	slot.fade = fade
	fade.Completed:Once(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed then
			slot.gui.Enabled = false
		end
	end)
	fade:Play()
end

local function newBurst(): BurstSlot
	local anchor = Instance.new("Attachment")
	anchor.Name = "FxBurst"
	anchor.Parent = terrain()
	local emitter: ParticleEmitter = Ui.new("ParticleEmitter", {
		Enabled = false,
		Lifetime = NumberRange.new(0.35, 0.8),
		Speed = NumberRange.new(14, 34),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Acceleration = Vector3.new(0, -30, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-220, 220),
		LightEmission = 0.5,
		LightInfluence = 0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = anchor,
	})
	return { anchor = anchor, emitter = emitter }
end

function Fx.burst(position: Vector3, color: Color3, count: number?, size: number?)
	burstAt = burstAt % BURSTS + 1
	local slot = bursts[burstAt]
	if not slot then
		slot = newBurst()
		bursts[burstAt] = slot
	end
	local scale = size or 1
	slot.anchor.WorldPosition = position
	slot.emitter.Color = ColorSequence.new(Ui.lighter(color, 0.35), color)
	slot.emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.5 * scale),
		NumberSequenceKeypoint.new(1, 0.2 * scale),
	})
	local amount = count or 14
	slot.emitter:Emit(if lowFx then math.ceil(amount * 0.4) else amount)
end

--- Confeti de interfaz para los momentos grandes.
function Fx.confetti(amount: number?)
	local colors = { Ui.GREEN, Ui.BLUE, Ui.YELLOW, Ui.PINK, Ui.PURPLE, Ui.ORANGE }
	local count = if lowFx then 14 else amount or 42
	for i = 1, count do
		local piece = Ui.frame({
			Size = UDim2.fromScale(0.012, 0.03),
			Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.2, 0.32),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = math.random(0, 360),
			BackgroundColor3 = colors[i % #colors + 1],
			ZIndex = 50,
			Parent = screen,
		})
		local seconds = 0.9 + math.random() * 0.9
		local x = 0.5 + (math.random() - 0.5) * 1.1
		Ui.tween(piece, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(x, 1.1),
			Rotation = math.random(-720, 720),
		})
		task.delay(seconds, function()
			piece:Destroy()
		end)
	end
end

--- Monedas (o cualquier emoji) que vuelan de un punto de la pantalla a un elemento.
function Fx.fly(icon: string, from: Vector2, target: GuiObject, count: number?, onArrive: (() -> ())?)
	local total = if lowFx then 3 else count or 8
	for i = 1, total do
		local coin = Ui.text({
			Text = icon,
			stroke = false,
			Size = UDim2.fromScale(0.05, 0.07),
			Position = UDim2.fromOffset(from.X, from.Y),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 60,
			Parent = screen,
		})
		local spread = Vector2.new((math.random() - 0.5) * 160, (math.random() - 0.5) * 120)
		Ui.tween(coin, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(from.X + spread.X, from.Y + spread.Y),
		})
		task.delay(0.24 + i * 0.035, function()
			local center = target.AbsolutePosition + target.AbsoluteSize / 2 - screen.AbsolutePosition
			Ui.tween(coin, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(center.X, center.Y),
			})
			task.wait(0.36)
			coin:Destroy()
			if i == 1 and onArrive then
				onArrive()
			end
		end)
	end
end

--- Sacudida breve: sólo para golpes importantes.
function Fx.shake(strength: number)
	shake = math.min(2.2, math.max(shake, strength))
end

function Fx.setLow(value: boolean)
	lowFx = value
end

--- «Menos movimiento»: ni sacudidas ni destellos ni cámaras que giran solas. Lo pide
--- quien lo tenga puesto en los ajustes de Roblox o en los del juego.
function Fx.isCalm(): boolean
	return lowFx or GuiService.ReducedMotionEnabled
end

function Fx.start()
	screen = Ui.screen("Fx", 70)
	RunService:BindToRenderStep("KitShake", Enum.RenderPriority.Camera.Value + 5, function(dt: number)
		if shake <= 0.01 then
			return
		end
		local camera = workspace.CurrentCamera
		if camera and not Fx.isCalm() then
			local t = os.clock() * 45
			camera.CFrame *= CFrame.new(math.noise(t, 0) * shake, math.noise(0, t) * shake, 0)
		end
		shake = math.max(0, shake - dt * 5)
	end)
end

return Fx
