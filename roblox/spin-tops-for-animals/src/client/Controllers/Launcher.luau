--!strict
--[[
	El botón grande. Un toque arranca el medidor, el siguiente (o soltar, si lo has
	mantenido) lo para. En lo verde es PERFECTO: +25 %.
	Automático gratis tras unos lanzamientos: quien quiera mirar, mira.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Loc = require(Shared.Kit.Loc)
local Tops = require(Shared.Tops)
local Net = require(Shared.Kit.Net)
local Signal = require(Shared.Kit.Signal)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Guide = require(Kit.Guide)
local Panels = require(Kit.Panels)
local Pop = require(Kit.Pop)
local Sfx = require(Kit.Sfx)
local Show = require(Kit.Show)
local Store = require(Kit.Store)
local Tips = require(Kit.Tips)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Drive = require(script.Parent.Drive)
local Field = require(script.Parent.Field)
local PowerView = require(script.Parent.PowerView)
local RunView = require(script.Parent.RunView)
local Stage = require(script.Parent.Stage)

local Launcher = {}

--- Potencia con la que acaba de lanzar el jugador (no el automático)
Launcher.Fired = Signal.new() :: Signal.Signal<number>

--- Un toque que ya es de otra cosa (abrir la ficha de un animal del corral) no lanza.
Launcher.claimed = function(_point: Vector3): boolean
	return false
end

local BAND_COLORS = { Ui.TEAL, Ui.YELLOW, Ui.RED }
local BAND_EDGES = { 0, 0.4, 0.75, 1 }
local BANDS = { "soft", "medium", "hard" }

--- tocar el mundo: más largo o más movido que esto es girar la cámara, no un toque
local TAP_SECONDS, TAP_PIXELS = 0.5, 14
--- parado este rato, el botón de lanzar empieza a latir (y sigue cada `PULSE` s)
local IDLE_SECONDS, PULSE = 3, 1.1

type State = "idle" | "charging" | "waiting" | "flying"

local state: State = "idle"
local power = 0
local chargeClock = 0
local waitingSince = 0
local autoIn = 0
local pressedAt = 0
--- segundos sin hacer nada y dónde empezó el toque en el mundo
local idleFor = 0
local tap: { at: Vector3, clock: number, input: InputObject }? = nil

--- peleando con Nyx: el medidor enseña las tres intensidades y cuál bloquea
local nyx = false
local blocked = 0

local button: Ui.Button
local autoButton: Ui.Button
local buyButton: Ui.Button
local wallButton: Ui.Button
--- el especial: se llena por dentro; cargado, se enciende
local special: Ui.Button
local fill: Frame
local specialName: TextLabel
local wasReady = false
local meter: Frame
local plus: TextLabel
local pips: Frame
local dots: { Frame } = {}
local needle: Frame
local bands: { Frame } = {}
local locks: { TextLabel } = {}
local perfectZone: Frame

--- Ida y vuelta: 0 → 1 → 0. Sube en 0,85 s.
local function wave(clock: number): number
	local phase = (clock / 0.85) % 2
	return if phase <= 1 then phase else 2 - phase
end

--- En plena tirada el botón grande es EMBESTIR, con sus cargas encima.
local function paintDash()
	-- con el aro abierto el botón grande es el último tirón
	if state == "flying" and not nyx and RunView.pulling() then
		pips.Visible = false
		button.setText(Loc.t("pull"))
		button.setColor(Ui.PURPLE)
		button.setEnabled(true)
		return
	end
	local charges = RunView.charges()
	local dashing = state == "flying" and not nyx
	pips.Visible = dashing
	if not dashing then
		return
	end
	-- en el aire con un volador: la embestida va hacia arriba
	local up = RunView.airborne()
	button.setText(if up then "🪽" else Loc.t("dash"))
	button.setColor(if up then Ui.RARITY.Flyer else Ui.ORANGE)
	button.setEnabled(charges > 0)
	for index, dot in dots do
		dot.Visible = index <= math.max(Config.Dash.max, charges)
		dot.BackgroundColor3 = if index <= charges then Ui.YELLOW else Ui.INK
	end
end

--- El botón del especial: sólo en la tirada propia y con la segunda peonza.
local function paintSpecial()
	local charge = RunView.power()
	local show = charge ~= nil and state == "flying" and not nyx
	special.root.Visible = show
	local ready = show and (charge :: number) >= Config.Special.combo
	if show then
		local id = RunView.top()
		local full = Config.Special.combo
		local color = PowerView.COLORS[id] or Ui.YELLOW
		special.setText(Tops.byId[id].icon)
		special.setColor(if ready then color else Ui.GRAY)
		fill.Size = UDim2.fromScale(1, if ready then 0 else (charge :: number) / full)
		fill.BackgroundColor3 = color
		specialName.Text = if ready then Loc.t("special_" .. id) else `{charge}/{full}`
	end
	if ready and not wasReady then
		Ui.pop(special.root, 1.5)
		Sfx.play("dash_ready", 1.4)
		Tips.offer("special", Loc.t("tip_special"), special.root)
	end
	wasReady = ready
end

local function setState(next: State)
	state = next
	meter.Visible = next == "charging"
	if next == "idle" then
		button.setText(Loc.t("launch"))
		button.setColor(Ui.GREEN)
		button.setEnabled(true)
	elseif next == "charging" then
		button.setText(Loc.t("stop"))
		button.setColor(Ui.ORANGE)
	else
		button.setEnabled(false)
	end
	paintDash()
	paintSpecial()
end

--- El veredicto del tiro (sólo a mano: con el automático no hay nada que juzgar).
local function say(style: string, extra: string?)
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		Pop.world(root.Position + Vector3.new(0, 6, 0), Loc.t(style) .. (extra or ""), style)
	end
end

local function fire(value: number, quiet: boolean)
	setState("waiting")
	waitingSince = os.clock()
	Net.fire("Launch", math.clamp(value, 0, 1), Field.focus)
	if quiet then
		return
	end
	Launcher.Fired:Fire(value)
	if nyx then
		return
	end
	local cfg = Config.Run
	if value >= cfg.perfectMin and value <= cfg.perfectMax then
		-- la racha que lleva contando éste (la de oro lo celebra ella al salir)
		local streak = Store.number("streak") + 1
		say("perfect", if streak < Config.Gold.streak then ` {streak}/{Config.Gold.streak}` else nil)
		Sfx.play("perfect")
		Show.mark(2, "perfect")
	elseif value > 0.5 then
		say("good")
	else
		say("weak")
	end
end

local function begin()
	if state ~= "idle" then
		return
	end
	chargeClock = 0
	power = 0
	pressedAt = os.clock()
	setState("charging")
	Sfx.play("charge")
	Show.mark(1, "charge")
end

local function press()
	if Store.get("dueling") == true then
		return
	end
	if state == "flying" and not nyx then
		-- responde al apretar, no al soltar
		Drive.dash()
		button.pop()
	elseif state == "idle" then
		begin()
	elseif state == "charging" then
		fire(power, false)
	end
end

--- Mantener y soltar también vale (un solo gesto, más rápido).
local function release()
	if state == "charging" and os.clock() - pressedAt > 0.3 then
		fire(power, false)
	end
end

function Launcher.button(): GuiObject
	return button.root
end

function Launcher.autoButton(): GuiObject
	return autoButton.root
end

--- El interruptor «Auto-compra», al lado de AUTO.
function Launcher.autoBuyButton(): GuiObject
	return buyButton.root
end

function Launcher.wallButton(): GuiObject
	return wallButton.root
end

--- El botón del especial.
function Launcher.specialButton(): GuiObject
	return special.root
end

--- Los botones de los lados llegan cuando hacen falta: primero, sólo «lanza».
local function paintSides()
	autoButton.root.Visible = not nyx and Store.number("launches") >= Config.Run.autoAfter
	buyButton.root.Visible = autoButton.root.Visible and Store.get("auto") == true
	wallButton.root.Visible = not nyx and (Store.number("step") >= 4 or Store.number("zone") >= 2)
end

--- Entra o sale del modo estadio.
function Launcher.setNyx(on: boolean)
	nyx = on
	blocked = 0
	paintSides()
	for index, band in bands do
		band.Visible = on
		locks[index].Visible = false
	end
	perfectZone.BackgroundTransparency = if on then 0.5 else 0
	setState("idle")
end

--- Intensidad que Nyx está bloqueando (0 = ninguna).
function Launcher.setBlocked(band: number)
	blocked = band
	for index, lock in locks do
		lock.Visible = nyx and index == blocked
		bands[index].BackgroundColor3 = if index == blocked then Ui.GRAY else BAND_COLORS[index]
	end
end

--- La peonza propia sigue en el cuenco: no se puede lanzar otra.
function Launcher.setFlying(on: boolean)
	if on and state ~= "flying" then
		setState("flying")
	elseif not on and state == "flying" then
		setState("idle")
	end
end

--- Segundos que lleva parada, sin tirada, sin ventana y sin automático.
function Launcher.idleSeconds(): number
	return idleFor
end

function Launcher.isIdle(): boolean
	return state == "idle"
end

function Launcher.isCharging(): boolean
	return state == "charging"
end

local function build()
	local gui = Ui.screen("Launch", 20)
	button = Ui.button({
		parent = gui,
		text = Loc.t("launch"),
		color = Ui.GREEN,
		size = UDim2.fromScale(0.25, 0.155),
		position = UDim2.fromScale(0.5, 0.975),
		anchor = Vector2.new(0.5, 1),
		maxText = 64,
	})
	button.label.FontFace = Ui.TITLE
	button.root.MouseButton1Down:Connect(press)
	button.root.MouseButton1Up:Connect(release)
	-- con mando: el botón se activa sin ratón
	button.root.Activated:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			press()
		end
	end)

	autoButton = Ui.button({
		parent = gui,
		text = Loc.t("auto"),
		color = Ui.GRAY,
		size = UDim2.fromScale(0.085, 0.1),
		position = UDim2.fromScale(0.637, 0.97),
		anchor = Vector2.new(0, 1),
		onClick = function()
			Net.fire("SetAuto", not Store.get("auto"))
		end,
	})
	autoButton.root.Visible = false
	buyButton = Ui.button({
		parent = gui,
		text = Loc.t("auto_buy"),
		color = Ui.GRAY,
		size = UDim2.fromScale(0.1, 0.1),
		position = UDim2.fromScale(0.73, 0.97),
		anchor = Vector2.new(0, 1),
		onClick = function()
			Net.fire("SetAutoBuy", Store.get("autoBuy") ~= true)
		end,
	})
	buyButton.root.Visible = false
	wallButton = Ui.button({
		parent = gui,
		icon = "🧱",
		color = Ui.GRAY,
		size = UDim2.fromScale(0.07, 0.1),
		position = UDim2.fromScale(0.363, 0.97),
		anchor = Vector2.new(1, 1),
		onClick = function()
			Field.setFocus(if Field.focus == -1 then 0 else -1)
			if Field.focus == -1 then
				Toast.show(Loc.t("target_wall"), "info", "🧱")
			end
		end,
	})
	wallButton.root.Visible = false

	-- el especial, encima y a la derecha del botón grande: ni tapa el medidor ni a los
	-- otros botones, y deja sitio debajo para el globo de su consejo
	special = Ui.button({
		parent = gui,
		icon = "🪵",
		color = Ui.GRAY,
		size = UDim2.fromScale(0.19, 0.19),
		position = UDim2.fromScale(0.72, 0.7),
		anchor = Vector2.new(0, 1),
		maxText = 60,
	})
	special.root.Name = "Special"
	special.root.SizeConstraint = Enum.SizeConstraint.RelativeYY
	special.root.Visible = false
	special.label.Size = UDim2.fromScale(0.8, 0.54)
	special.label.Position = UDim2.fromScale(0.5, 0.36)
	specialName = Ui.text({
		Name = "Name",
		Size = UDim2.fromScale(0.94, 0.3),
		Position = UDim2.fromScale(0.5, 0.78),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 5,
		Parent = special.root,
	})
	fill = Ui.frame({
		Name = "Fill",
		Size = UDim2.fromScale(1, 0),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 0.35,
		ZIndex = 2,
		Parent = special.label.Parent,
	}, { Ui.corner(0.24) })
	special.root.MouseButton1Down:Connect(RunView.special)
	special.root.Activated:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			RunView.special()
		end
	end)

	pips = Ui.frame({
		Name = "Charges",
		Size = UDim2.fromScale(0.2, 0.045),
		Position = UDim2.fromScale(0.5, 0.81),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	}, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0.06, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	plus = Ui.text({
		Text = "+1",
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.07, 0.065),
		Position = UDim2.fromScale(0.605, 0.82),
		AnchorPoint = Vector2.new(0, 1),
		Visible = false,
		Parent = gui,
	})
	for index = 1, Config.Dash.max + 1 do
		dots[index] = Ui.frame({
			Size = UDim2.fromScale(0.9, 0.9),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			LayoutOrder = index,
			Parent = pips,
		}, { Ui.corner(0.5), Ui.stroke(3, Ui.WHITE) })
	end

	-- el medidor lleva pantalla propia, por encima de todo: nada (ni la guía, ni un
	-- aviso, ni un cartel) puede tapar dónde está el tiro perfecto
	meter = Ui.frame({
		Name = "Meter",
		Size = UDim2.fromScale(0.34, 0.06),
		Position = UDim2.fromScale(0.5, 0.79),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Ui.INK,
		Visible = false,
		Parent = Ui.screen("Aim", 90),
	}, { Ui.corner(0.4), Ui.stroke(3) })
	Guide.reserve(meter)
	local colors = Ui.frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ui.WHITE,
		Parent = meter,
	}, { Ui.corner(0.4) })
	Ui.new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Ui.RED),
			ColorSequenceKeypoint.new(0.5, Ui.ORANGE),
			ColorSequenceKeypoint.new(0.78, Ui.YELLOW),
			ColorSequenceKeypoint.new(1, Ui.RED),
		}),
		Parent = colors,
	})
	for index = 1, 3 do
		local band = Ui.frame({
			Name = "Band" .. index,
			Size = UDim2.fromScale(BAND_EDGES[index + 1] - BAND_EDGES[index], 1),
			Position = UDim2.fromScale(BAND_EDGES[index], 0),
			BackgroundColor3 = BAND_COLORS[index],
			Visible = false,
			ZIndex = 2,
			Parent = meter,
		}, { Ui.corner(0.3), Ui.stroke(1.5) })
		Ui.text({
			Text = Loc.t("band_" .. BANDS[index]),
			Size = UDim2.fromScale(0.94, 0.62),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 3,
			Parent = band,
		})
		locks[index] = Ui.text({
			Text = "🛡️",
			stroke = false,
			Size = UDim2.fromScale(0.5, 1.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Visible = false,
			ZIndex = 5,
			Parent = band,
		})
		bands[index] = band
	end
	local cfg = Config.Run
	perfectZone = Ui.frame({
		Name = "Perfect",
		Size = UDim2.fromScale(cfg.perfectMax - cfg.perfectMin, 1.3),
		Position = UDim2.fromScale(cfg.perfectMin, 0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Ui.GREEN,
		ZIndex = 2,
		Parent = meter,
	}, { Ui.corner(0.25), Ui.stroke(2.5, Ui.WHITE) })
	needle = Ui.frame({
		Size = UDim2.fromScale(0.018, 1.9),
		Position = UDim2.fromScale(0, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.WHITE,
		ZIndex = 4,
		Parent = meter,
	}, { Ui.corner(0.5), Ui.stroke(2.5) })
end

--- El estreno de una peonza recién conseguida, en su primer lanzamiento: aros donde
--- sale, confeti y un aviso arriba. Es de los momentos grandes, sin ventanas ni nada
--- que tape la conducción.
local function premieres()
	local owned: { [string]: boolean }? = nil
	local fresh: { [string]: boolean } = {}
	Store.on("tops", function(tops: { [string]: boolean })
		local before = owned
		if before then
			for id in tops do
				if not before[id] then
					fresh[id] = true
				end
			end
		end
		owned = table.clone(tops)
	end)
	RunView.Started:Connect(function()
		local id = Store.get("top")
		if nyx or not id or not fresh[id] then
			return
		end
		fresh[id] = nil
		Show.big(5, 1.6, function()
			Show.mark(5, "premiere")
			local character = (Players.LocalPlayer :: Player).Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				for index, color in BAND_COLORS do
					task.delay((index - 1) * 0.18, function()
						Stage.ring(root.Position, 1, 10 + index * 9, color, 0.55)
						Fx.burst(root.Position + Vector3.new(0, index * 2, 0), color, 24, 1.6)
					end)
				end
			end
			Toast.show(Loc.t("top_" .. id), "gold", "🌀")
			Sfx.play("jackpot")
			Fx.confetti(40)
		end)
	end)
end

function Launcher.start()
	build()
	premieres()
	RunView.Started:Connect(function()
		if not nyx then
			setState("flying")
		end
	end)
	RunView.Ended:Connect(function()
		autoIn = 0.35
		if state == "flying" and not nyx then
			setState("idle")
		end
	end)
	RunView.Charges:Connect(paintDash)
	RunView.Power:Connect(paintSpecial)
	RunView.Pulling:Connect(function()
		if state == "flying" then
			setState("flying")
			if RunView.pulling() then
				button.pop()
			end
		end
	end)
	-- al tercer perfecto, lanzamiento de oro: la zona buena se pone dorada
	Store.on("streak", function(streak: number)
		perfectZone.BackgroundColor3 = if streak >= Config.Gold.streak - 1 then Ui.YELLOW else Ui.GREEN
	end)
	RunView.Airborne:Connect(paintDash)
	-- «+1» en el punto de carga que se acaba de encender
	local gained = 0
	RunView.Charged:Connect(function()
		local dot = dots[math.clamp(RunView.charges(), 1, #dots)]
		Ui.pop(dot, 1.8)
		gained += 1
		local mine = gained
		plus.Visible = true
		Ui.pop(plus, 1.5)
		task.delay(0.6, function()
			if gained == mine then
				plus.Visible = false
			end
		end)
	end)
	Field.FocusChanged:Connect(function(focus: number)
		wallButton.setColor(if focus == -1 then Ui.ORANGE else Ui.GRAY)
	end)
	Store.on("auto", function(on: boolean)
		autoButton.setColor(if on then Ui.GREEN else Ui.GRAY)
	end)
	Store.on("autoBuy", function(on: boolean)
		buyButton.setColor(if on then Ui.GREEN else Ui.GRAY)
	end)
	for _, key in { "launches", "step", "zone", "auto" } do
		Store.on(key, paintSides)
	end
	-- un medidor a medias no sobrevive a un duelo
	Store.on("dueling", function(on: boolean)
		if on and state ~= "flying" then
			tap = nil
			setState("idle")
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		if handled or Panels.current() then
			return
		end
		if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
			press()
		elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonY then
			RunView.special()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
			release()
		end
	end)
	-- sin tirada ni ventana, tocar el mundo (no un botón) vale como el botón grande
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		tap = nil
		if handled or nyx or Panels.current() or not CameraRig.isFree() or Store.get("fighting") == true then
			return
		end
		-- parado, el toque sobre un animal del corral abre su ficha; cargando, para la aguja
		if state == "idle" and Launcher.claimed(input.Position) then
			return
		end
		if state == "idle" or state == "charging" then
			tap = { at = input.Position, clock = os.clock(), input = input }
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local began = tap
		if not began or began.input ~= input then
			return
		end
		tap = nil
		local moved = (input.Position - began.at).Magnitude
		if moved <= TAP_PIXELS and os.clock() - began.clock <= TAP_SECONDS and not Panels.current() then
			press()
		end
	end)
	local beat = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if state == "idle" and not nyx and not Panels.current() and Store.get("auto") ~= true then
			idleFor += dt
			beat -= dt
			if idleFor >= IDLE_SECONDS and beat <= 0 then
				beat = PULSE
				button.pop()
			end
		else
			idleFor, beat = 0, 0
		end
		if state == "charging" then
			-- va por encima de todo: con una ventana abierta se aparta ella
			meter.Visible = not Panels.current()
			chargeClock += dt
			power = wave(chargeClock)
			needle.Position = UDim2.fromScale(power, 0.5)
		elseif state == "waiting" then
			-- el servidor no ha contestado (mala conexión o en el estadio): otra vez
			if os.clock() - waitingSince > 1.2 then
				setState("idle")
			end
		elseif
			state == "idle"
			and Store.get("auto") == true
			and Store.get("fighting") ~= true
			and Store.get("dueling") ~= true
		then
			autoIn -= dt
			if autoIn <= 0 and not Panels.current() then
				autoIn = 0.6
				fire(Config.Run.autoPower, true)
			end
		end
	end)
end

return Launcher
