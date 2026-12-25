--!strict
--[[
	El botón grande: mantener acelera y calienta, soltar en verde premia y pasarse hace
	derrapar. El cliente lleva su propia cuenta del calor (la misma que el servidor, en
	`shared/Util/Turbo`) para que responda al instante, y se corrige cuando contesta.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Heat = require(Shared.Util.Turbo)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local Signal = require(Shared.Kit.Signal)

local Kit = script.Parent.Parent.Kit
local Panels = require(Kit.Panels)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local TrackView = require(script.Parent.TrackView)

local Turbo = {}

--- Lo que ha salido al soltar: ("perfect" | "good" | "weak" | "crash", premio, racha)
Turbo.Result = Signal.new() :: Signal.Signal<string, number, number>
--- El jugador (no el automático) acaba de pisar.
Turbo.Pressed = Signal.new() :: Signal.Signal<>

local T = Config.Turbo
--- como mucho tres pisadas por segundo: el servidor admite seis mensajes
local BETWEEN = 0.34
--- cuánto puede resbalar el dedo (en altos de botón) antes de darlo por soltado
local SLIP = 1.3

type Source = InputObject | string

local state = Heat.new(0)
local bonus: number = T.bonus
local held: Source? = nil
local heldFrom = Vector3.zero
local shown = true
local pending = 0
local sent = 0
local lastPress = -1
local skid = false
local perfectAt = -10

local screen: ScreenGui
local root: TextButton
local face: Frame
local lip: Frame
local shade: UIGradient
local title: TextLabel
local icon: TextLabel
local press: UIScale
local auto: Ui.Button
local gauge: Frame
local fill: Frame
local zone: Frame
local needle: Frame
local needleSize: UIScale
local cue: TextLabel
local verdict: TextLabel
local verdictSize: UIScale
local chip: TextLabel

local phase = 0
local verdictUntil = 0
local paintedFace = ""
local paintedChip = 0
local paintedCount = -1

local function now(): number
	return workspace:GetServerTimeNow()
end

local function racing(): boolean
	return Store.get("racing") == true
end

local function share()
	TrackView.setTurbo(if racing() then nil else state, bonus, pending > 0)
end

local function send(on: boolean, heat: number)
	pending += 1
	sent = os.clock()
	Net.fire("Pedal", on, math.clamp(heat, 0, 1))
end

local function say(event: string)
	local text, color
	if event == "perfect" then
		text = if state.streak > 1 then Loc.t("turbo_perfect_x", { n = state.streak }) else Loc.t("turbo_perfect")
		color = Ui.YELLOW
		perfectAt = os.clock()
		Sfx.play("perfect", math.min(1.6, 1 + (state.streak - 1) * 0.08))
	elseif event == "good" then
		text, color = Loc.t("turbo_good"), Ui.WHITE
	elseif event == "weak" then
		text, color = Loc.t("turbo_weak"), Ui.GRAY
	else
		text, color = Loc.t("turbo_crash"), Ui.RED
		Sfx.play("burn")
	end
	verdict.Text = text
	verdict.TextColor3 = color
	verdict.Visible = true
	verdictUntil = os.clock() + 1.3
	verdictSize.Scale = if event == "perfect" then 1.9 else 1.35
	Ui.tween(verdictSize, Ui.BOUNCY, { Scale = 1 })
end

local function crash()
	held = nil
	if not skid then
		skid = true
		say("crash")
		Turbo.Result:Fire("crash", bonus, 0)
	end
end

local function hold(source: Source)
	if held or not shown or Panels.current() then
		return
	end
	local time = now()
	if Heat.crashed(state, time) then
		Sfx.play("deny")
		return
	end
	-- el automático ya está pisando: se le coge el pedal
	if not state.on then
		if os.clock() - lastPress < BETWEEN or not Heat.press(state, time) then
			return
		end
		lastPress = os.clock()
		send(true, state.heat)
	end
	held = source
	verdict.Visible = false
	Sfx.play("turbo", 0.9 + Heat.heatAt(state, time) * 0.3)
	press.Scale = 0.94
	Turbo.Pressed:Fire()
	share()
end

local function letGo()
	if not held then
		return
	end
	held = nil
	press.Scale = 1
	local time = now()
	if not state.on then
		return
	end
	local heat = Heat.heatAt(state, time)
	local event = Heat.release(state, time, nil)
	if event then
		send(false, heat)
		if event == "perfect" then
			local perks = Store.get("perks")
			bonus = Economy.perfectBonus(state.streak, if perks then perks.turbo else 0)
			local passes = Store.get("passes")
			if passes and passes.nitro and not racing() then
				state.bonusUntil = time + T.seconds * 2
			end
		end
		say(event)
		Turbo.Result:Fire(event, bonus, state.streak)
	end
	share()
end

--- Lo que dice el servidor. Las respuestas a órdenes ya superadas se ignoran.
local function heard(row: { any }, event: string?, multiplier: number)
	if event == "crash" then
		pending = 0
		state = Heat.unpack(row)
		bonus = multiplier
		crash()
		share()
		return
	end
	pending = math.max(0, pending - 1)
	if pending > 0 then
		return
	end
	local mine = now()
	state = Heat.unpack(row)
	bonus = multiplier
	-- lo ha soltado el servidor (el automático, o una pisada que no admitió)
	if not state.on and held then
		held = nil
		press.Scale = 1
	end
	if event == "perfect" and os.clock() - perfectAt > 1.5 and state.bonusUntil > mine then
		say("perfect")
		Turbo.Result:Fire("perfect", bonus, state.streak)
	end
	share()
end

-- ─────────────────────────────── Pintar ────────────────────────────

local LOOKS: { [string]: Color3 } = {
	idle = Ui.BLUE,
	heat = Ui.ORANGE,
	green = Ui.GREEN,
	over = Ui.RED,
	skid = Ui.GRAY,
}

local function dress(look: string)
	if paintedFace == look then
		return
	end
	paintedFace = look
	local color = LOOKS[look]
	shade.Color = ColorSequence.new(Ui.lighter(color, 0.25), color)
	lip.BackgroundColor3 = Ui.darker(color, 0.38)
	icon.Text = if look == "skid" then "🚫" elseif look == "idle" then "⚡" else "🔥"
	if look == "green" then
		title.Text = Loc.t("turbo_release")
	elseif look ~= "skid" then
		title.Text = Loc.t("turbo_btn")
	end
end

local function paint(dt: number)
	local time = now()
	local clock = os.clock()
	if pending > 0 and clock - sent > 2 then
		pending = 0
	end
	if held and Panels.current() then
		letGo()
	end
	if Heat.burn(state, time) then
		crash()
		share()
	end
	local crashed = Heat.crashed(state, time)
	if not crashed then
		skid = false
	end
	local heat = Heat.heatAt(state, time)
	local green = state.on and heat >= T.perfectMin and heat <= T.perfectMax

	if crashed then
		dress("skid")
		local tenths = math.ceil((state.crashUntil - time) * 10)
		if tenths ~= paintedCount then
			paintedCount = tenths
			title.Text = string.format("%.1f", tenths / 10)
		end
	else
		paintedCount = -1
		dress(if not state.on then "idle" elseif green then "green" elseif heat > T.perfectMax then "over" else "heat")
	end

	local visible = shown and (state.on or heat > 0.002 or crashed)
	gauge.Visible = visible
	if visible then
		fill.Size = UDim2.fromScale(math.max(0.001, heat), 1)
		needle.Position = UDim2.fromScale(heat, 0.5)
		-- el pulso se acelera al acercarse al verde
		local close = math.clamp(heat / T.perfectMin, 0, 1)
		phase += dt * (3 + 15 * close * close)
		needleSize.Scale = if state.on then 1 + 0.28 * close * math.abs(math.sin(phase)) else 1
		zone.BackgroundColor3 = if green and math.sin(clock * 22) > 0 then Ui.lighter(Ui.GREEN, 0.5) else Ui.GREEN
	end
	cue.Visible = visible and green
	if cue.Visible then
		cue.Rotation = math.sin(clock * 16) * 3
	end
	if verdict.Visible and clock > verdictUntil then
		verdict.Visible = false
	end

	-- sólo se escribe cuando cambian los segundos que quedan
	local left = if shown and not racing() then math.max(0, math.ceil(state.bonusUntil - time)) else 0
	local stamp = if left > 0 then left + math.floor(bonus * 100) * 1000 else 0
	if stamp ~= paintedChip then
		paintedChip = stamp
		chip.Visible = stamp ~= 0
		if stamp ~= 0 then
			local times = string.format("%.2f", bonus):gsub("0$", "")
			chip.Text = Loc.t("turbo_bonus", { x = times, s = left })
		end
	end
	share()
end

-- ─────────────────────────────── Interfaz ──────────────────────────

local function build()
	screen = Ui.screen("Turbo", 20)

	root = Ui.new("TextButton", {
		Name = "Turbo",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.205, 0.172),
		Position = UDim2.fromScale(0.992, 0.772),
		AnchorPoint = Vector2.new(1, 1),
		Parent = screen,
	})
	press = Ui.new("UIScale", { Parent = root })
	lip = Ui.frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ui.INK,
		Parent = root,
	}, { Ui.corner(0.36), Ui.stroke(3) })
	face = Ui.frame({
		Name = "Face",
		Size = UDim2.fromScale(1, 0.87),
		BackgroundColor3 = Ui.WHITE,
		ZIndex = 2,
		Parent = root,
	}, { Ui.corner(0.38), Ui.stroke(2, Ui.WHITE) })
	shade = Ui.new("UIGradient", { Rotation = 90, Parent = face })
	icon = Ui.text({
		Size = UDim2.fromScale(0.26, 0.78),
		Position = UDim2.fromScale(0.04, 0.11),
		stroke = false,
		ZIndex = 3,
		Parent = face,
	})
	title = Ui.text({
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.64, 0.76),
		Position = UDim2.fromScale(0.32, 0.12),
		ZIndex = 3,
		stroke = 3,
		maxText = 60,
		Parent = face,
	})
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
		local hint = Ui.text({
			Text = "F",
			Size = UDim2.fromScale(0.16, 0.42),
			Position = UDim2.fromScale(0.02, -0.12),
			BackgroundTransparency = 0,
			BackgroundColor3 = Ui.INK,
			ZIndex = 4,
			maxText = 22,
			Parent = root,
		})
		Ui.corner(0.3).Parent = hint
	end

	auto = Ui.button({
		parent = screen,
		text = Loc.t("turbo_auto"),
		color = Ui.GRAY,
		-- junto a la tarjeta y bajo el turbo: ni pisa la tarjeta ni tapa la pista
		size = UDim2.fromScale(0.068, 0.125),
		position = UDim2.fromScale(0.783, 0.868),
		anchor = Vector2.new(1, 1),
		onClick = function()
			Net.fire("SetAuto", not Store.get("auto"))
		end,
	})
	auto.root.Visible = false

	gauge = Ui.frame({
		Name = "Gauge",
		Size = UDim2.fromScale(0.42, 0.07),
		Position = UDim2.fromScale(0.5, 0.145),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.INK,
		Visible = false,
		Parent = screen,
	}, { Ui.corner(0.45), Ui.stroke(3, Ui.WHITE) })
	fill = Ui.frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Ui.WHITE,
		ZIndex = 2,
		Parent = gauge,
	}, {
		Ui.corner(0.45),
		Ui.new("UIGradient", { Color = ColorSequence.new(Ui.YELLOW, Ui.ORANGE) }),
	})
	Ui.frame({
		Name = "Over",
		Size = UDim2.fromScale(1 - T.perfectMax, 1),
		Position = UDim2.fromScale(T.perfectMax, 0),
		BackgroundColor3 = Ui.RED,
		ZIndex = 3,
		Parent = gauge,
	}, { Ui.corner(0.3) })
	zone = Ui.frame({
		Name = "Perfect",
		Size = UDim2.fromScale(T.perfectMax - T.perfectMin, 1.36),
		Position = UDim2.fromScale(T.perfectMin, 0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Ui.GREEN,
		ZIndex = 4,
		Parent = gauge,
	}, { Ui.corner(0.22), Ui.stroke(2.5, Ui.WHITE) })
	Ui.text({
		Text = "★",
		Size = UDim2.fromScale(1, 0.85),
		Position = UDim2.fromScale(0, 0.08),
		ZIndex = 5,
		Parent = zone,
	})
	needle = Ui.frame({
		Name = "Needle",
		Size = UDim2.fromScale(0.022, 1.75),
		Position = UDim2.fromScale(0, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.WHITE,
		ZIndex = 6,
		Parent = gauge,
	}, { Ui.corner(0.5), Ui.stroke(3) })
	needleSize = Ui.new("UIScale", { Parent = needle })

	cue = Ui.text({
		FontFace = Ui.TITLE,
		Text = Loc.t("turbo_release"),
		TextColor3 = Ui.lighter(Ui.GREEN, 0.25),
		Size = UDim2.fromScale(0.34, 0.105),
		Position = UDim2.fromScale(0.5, 0.235),
		AnchorPoint = Vector2.new(0.5, 0),
		Visible = false,
		stroke = 4,
		maxText = 72,
		Parent = screen,
	})
	verdict = Ui.text({
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.44, 0.115),
		Position = UDim2.fromScale(0.5, 0.29),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		stroke = 4,
		maxText = 80,
		ZIndex = 3,
		Parent = screen,
	})
	verdictSize = Ui.new("UIScale", { Parent = verdict })
	chip = Ui.text({
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.19, 0.07),
		Position = UDim2.fromScale(0.5, 0.045),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.2,
		Visible = false,
		stroke = 2.5,
		maxText = 34,
		Parent = screen,
	})
	Ui.corner(0.5).Parent = chip
	dress("idle")
end

local function watchInput()
	root.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			heldFrom = input.Position
			hold(input)
		end
	end)
	root.MouseLeave:Connect(function()
		local source = held
		if typeof(source) == "Instance" and source.UserInputType == Enum.UserInputType.MouseButton1 then
			letGo()
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input == held and input.UserInputType == Enum.UserInputType.Touch then
			if (input.Position - heldFrom).Magnitude > root.AbsoluteSize.Y * SLIP then
				letGo()
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			hold("F")
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			hold("R2")
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local source = held
		if not source then
			return
		end
		local kind = input.UserInputType
		if
			input == source
			or (input.KeyCode == Enum.KeyCode.F and source == "F")
			or (input.KeyCode == Enum.KeyCode.ButtonR2 and source == "R2")
			or (
				kind == Enum.UserInputType.MouseButton1
				and typeof(source) == "Instance"
				and source.UserInputType == kind
			)
		then
			letGo()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(letGo)
	GuiService.MenuOpened:Connect(letGo)
end

--- El botón (para señalarlo en el tutorial).
function Turbo.button(): GuiObject
	return root
end

--- El interruptor del automático.
function Turbo.autoButton(): GuiObject
	return auto.root
end

--- La barra de la aguja y el «¡SUELTA!» de debajo (para no taparlos).
function Turbo.gauge(): (GuiObject, GuiObject)
	return gauge, cue
end

function Turbo.isOn(): boolean
	return state.on
end

--- Calor de ahora (0..1).
function Turbo.heat(): number
	return Heat.heatAt(state, now())
end

--- Lo esconde (editor de puertas) o lo vuelve a enseñar.
function Turbo.show(on: boolean)
	if not on then
		letGo()
		verdict.Visible = false
	end
	shown = on
	screen.Enabled = on
end

local function reset()
	held = nil
	pending = 0
	skid = false
	state = Heat.new(now())
	press.Scale = 1
	share()
end

function Turbo.start()
	state = Heat.new(now())
	build()
	watchInput()
	Net.on("Turbo", heard)
	-- la carrera tiene su propio pedal: al entrar y al salir se empieza de cero
	Store.on("racing", function(_value: boolean, old: boolean?)
		if old ~= nil then
			reset()
		end
	end)
	local function paintAuto()
		auto.root.Visible = Store.number("turbos") >= T.autoAfter
		auto.setColor(if Store.get("auto") == true then Ui.GREEN else Ui.GRAY)
	end
	Store.on("turbos", paintAuto)
	Store.on("auto", paintAuto)
	RunService.Heartbeat:Connect(paint); -- que no quede pisado si el personaje reaparece
	(Players.LocalPlayer :: Player).CharacterRemoving:Connect(letGo)
end

return Turbo
