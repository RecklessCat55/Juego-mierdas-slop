--!strict
--[[
	Efectos reutilizando siempre los mismos objetos (nada de crear y destruir por
	fotograma): números en el mundo, ráfagas de partículas, confeti, monedas que
	vuelan al contador y sacudida de cámara.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fmt = require(ReplicatedStorage.Shared.Kit.Fmt)
local Ui = require(script.Parent.Ui)

local Fx = {}

local NUMBERS = 32
local BURSTS = 14
--- a menos de estos studs de la cámara un número deja de crecer (sin esto, al pasar la
--- cámara por su lado ocupaba media pantalla) y por debajo de HIDE desaparece
local NEAR, HIDE = 26, 8
--- a partir de este tamaño es un golpe crítico: más grande, torcido y con estallido
local CRIT = 1.45
--- un daño que llega antes de estos segundos se suma al número que aún se ve
local MERGE = 0.45
--- huecos (en studs de cámara) para que varios números juntos se abran en abanico
local CELLS = {
	Vector2.new(0, 0),
	Vector2.new(3.6, 1.4),
	Vector2.new(-3.6, 1.6),
	Vector2.new(0.6, 3.6),
	Vector2.new(5.2, -1.2),
	Vector2.new(-5.2, -1),
	Vector2.new(3, 4.8),
	Vector2.new(-3, 5),
}
type NumberSlot = {
	anchor: Attachment,
	gui: BillboardGui,
	holder: Frame,
	label: TextLabel,
	back: TextLabel,
	edge: UIStroke,
	backEdge: UIStroke,
	shade: UIGradient,
	spikes: { Frame },
	age: number,
	life: number,
	scale: number,
	crit: boolean,
	tilt: number,
	cell: number,
	--- daño acumulado (nil = no es un número de daño)
	amount: number?,
	--- cuánto se abre el abanico: más si hay un crítico (grande) en medio
	spread: number,
	live: boolean,
}
type BurstSlot = { anchor: Attachment, emitter: ParticleEmitter }

local numbers: { NumberSlot } = {}
local bursts: { BurstSlot } = {}
local numberAt, burstAt = 0, 0
local screen: ScreenGui
local shake = 0
local lowFx = false

local function terrain(): Instance
	return workspace.Terrain
end

local function newNumber(): NumberSlot
	local anchor = Instance.new("Attachment")
	anchor.Name = "FxNumber"
	anchor.Parent = terrain()
	local gui: BillboardGui = Ui.new("BillboardGui", {
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 260,
		Adornee = anchor,
		ClipsDescendants = false,
		Enabled = false,
		Parent = screen,
	})
	local holder = Ui.frame({ BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	-- estallido de los críticos: dos cuadrados girados, uno oscuro detrás y otro amarillo
	local spikes: { Frame } = {}
	for index = 1, 4 do
		spikes[index] = Ui.frame({
			Name = "Spike",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Size = UDim2.fromScale(if index <= 2 then 1.45 else 1.2, if index <= 2 then 1.45 else 1.2),
			Rotation = if index % 2 == 0 then 45 else 0,
			BackgroundColor3 = if index <= 2 then Ui.INK else Ui.YELLOW,
			Visible = false,
			ZIndex = if index <= 2 then 1 else 2,
			Parent = holder,
		})
	end
	-- relieve: la misma cifra en oscuro, un poco más abajo
	local back = Ui.text({
		FontFace = Ui.TITLE,
		TextColor3 = Ui.INK,
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 3,
		maxText = 100,
		stroke = false,
		Parent = holder,
	})
	local label = Ui.text({
		FontFace = Ui.TITLE,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 4,
		maxText = 100,
		stroke = false,
		Parent = holder,
	})
	local shade: UIGradient = Ui.new("UIGradient", { Rotation = 90, Parent = label })
	return {
		anchor = anchor,
		gui = gui,
		holder = holder,
		label = label,
		back = back,
		edge = Ui.outline(label, 3),
		backEdge = Ui.outline(back, 3),
		shade = shade,
		spikes = spikes,
		age = 0,
		life = 0,
		scale = 1,
		crit = false,
		tilt = 0,
		cell = 1,
		amount = nil,
		spread = 1,
		live = false,
	}
end

--- Coloca un número según su edad. Devuelve false cuando ha terminado.
local function pose(slot: NumberSlot): boolean
	local camera = workspace.CurrentCamera
	local age, life = slot.age, slot.life
	if age >= life or not camera then
		return false
	end
	local depth = (slot.anchor.WorldPosition - camera.CFrame.Position):Dot(camera.CFrame.LookVector)
	if depth < HIDE then
		return false
	end
	local calm = Fx.isCalm()
	-- entrada con golpe: aparece pequeño, se pasa y se asienta
	local punch = 1
	if not calm then
		if age < 0.09 then
			punch = 0.4 + age / 0.09 * (if slot.crit then 1.2 else 0.95)
		elseif age < 0.22 then
			local t = (age - 0.09) / 0.13
			punch = (if slot.crit then 1.6 else 1.35) * (1 - t) + 0.9 * t
		elseif age < 0.3 then
			punch = 0.9 + (age - 0.22) / 0.08 * 0.1
		end
	end
	local out = math.clamp((age - (life - 0.22)) / 0.22, 0, 1)
	punch *= 1 - out * 0.35
	local height = camera.ViewportSize.Y
	local perStud = height / (2 * math.tan(math.rad(camera.FieldOfView) / 2) * math.max(NEAR, depth))
	local tall = math.min(height * 0.19, 2.5 * slot.scale * perStud) * punch
	slot.gui.Size = UDim2.fromOffset(tall * 4.5, tall)
	local rise = 1 - (1 - math.min(1, age / life)) ^ 3
	local cell = CELLS[slot.cell]
	slot.gui.StudsOffset =
		Vector3.new(cell.X * slot.spread, cell.Y * slot.spread + rise * (if calm then 1.5 else 3.5), 0)
	slot.back.Position = UDim2.new(0.5, tall * 0.035, 0.5, tall * 0.1)
	slot.edge.Thickness = math.max(1.5, tall * 0.075)
	slot.backEdge.Thickness = slot.edge.Thickness
	slot.holder.Rotation = if calm then 0 else slot.tilt * (1 + math.max(0, 0.25 - age) * 3)
	slot.label.TextTransparency = out
	slot.back.TextTransparency = out
	if slot.crit then
		-- fogonazo blanco del golpe y después su color
		slot.shade.Enabled = calm or age > 0.08
		for index, spike in slot.spikes do
			spike.BackgroundTransparency = math.clamp((age - 0.25) / 0.2, 0, 1)
			local base = (if index % 2 == 0 then 45 else 0) + age * 60
			spike.Rotation = if calm then base - age * 60 else base
		end
	end
	return true
end

--- Número flotante en el mundo. `size` 1 = normal; de 1.45 en adelante es un crítico
--- (mucho más grande, torcido y con estallido detrás). Con `amount` es daño: los golpes
--- seguidos se funden en un solo total que crece (como mucho uno normal y uno crítico),
--- en vez de llenar la pantalla de cifras.
function Fx.number(position: Vector3, text: string, color: Color3, size: number?, amount: number?)
	if amount then
		local big = (size or 1) >= CRIT
		for _, other in numbers do
			local sum = other.amount
			if sum and other.live and other.crit == big and other.age < MERGE then
				local total = sum + amount
				local shown = Fmt.short(total) .. (if big then "!" else "")
				other.amount = total
				other.label.Text = shown
				other.back.Text = shown
				other.shade.Color = ColorSequence.new(Ui.lighter(color, 0.6), color)
				other.anchor.WorldPosition = position + Vector3.new(0, 1, 0)
				-- otro golpe de entrada, sin volver a nacer pequeño
				other.age = 0.09
				other.live = pose(other)
				other.gui.Enabled = other.live
				return
			end
		end
	end
	numberAt = numberAt % NUMBERS + 1
	local slot = numbers[numberAt]
	if not slot then
		slot = newNumber()
		numbers[numberAt] = slot
	end
	local scale = size or 1
	local crit = scale >= CRIT
	local at = position + Vector3.new(0, 1, 0)
	-- hueco libre entre los números recientes de ese mismo sitio
	local used: { [number]: boolean } = {}
	local spread = if crit then 1.5 else 1.1
	for _, other in numbers do
		if other ~= slot and other.live and other.age < 0.55 and (other.anchor.WorldPosition - at).Magnitude < 6 then
			used[other.cell] = true
			spread = math.max(spread, if other.crit then 1.5 else 1.1)
		end
	end
	slot.spread = spread
	local cell = 1
	while used[cell] and cell < #CELLS do
		cell += 1
	end
	slot.cell = cell
	slot.amount = amount
	slot.age = 0
	slot.live = true
	slot.crit = crit
	slot.scale = if crit then scale * 1.15 else scale
	slot.life = if crit then 1.1 else 0.8
	-- alternan hacia un lado y otro para que no parezcan una columna
	slot.tilt = (if numberAt % 2 == 0 then 1 else -1) * (if crit then 11 else 3)
	slot.anchor.WorldPosition = at
	slot.label.Text = text
	slot.back.Text = text
	slot.label.TextColor3 = Ui.WHITE
	slot.shade.Color = ColorSequence.new(Ui.lighter(color, 0.6), color)
	slot.shade.Enabled = true
	-- los críticos pasan por delante
	slot.label.ZIndex = if crit then 6 else 4
	for _, spike in slot.spikes do
		spike.Visible = crit
	end
	slot.gui.Enabled = pose(slot)
	slot.live = slot.gui.Enabled
end

local function stepNumbers(dt: number)
	for _, slot in numbers do
		if slot.live then
			slot.age += dt
			if not pose(slot) then
				slot.live = false
				slot.gui.Enabled = false
			end
		end
	end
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
		stepNumbers(dt)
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
