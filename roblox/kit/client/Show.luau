--!strict
--[[
	Momentos grandes (docs/DOPAMINA.md §5): un solo protagonista a la vez. El menor
	espera (máximo 4 s) o se queda en pequeño. También la cámara lenta, que es sólo
	de la vista, y el contador del botón TODO.
]]

local RunService = game:GetService("RunService")

local Fx = require(script.Parent.Fx)
local Pop = require(script.Parent.Pop)
local Sfx = require(script.Parent.Sfx)
local Ui = require(script.Parent.Ui)

local Show = {}

local WAIT = 4
local SLOW = 0.3

--- Sólo para pruebas: cada estímulo, con su tamaño (1 mínimo … 5 enorme).
Show.probe = nil :: ((size: number, what: string) -> ())?

type Act = { priority: number, seconds: number, play: (small: boolean) -> (), done: boolean }

local queue: { Act } = {}
local current: Act? = nil
local slowUntil = 0

function Show.mark(size: number, what: string)
	local probe = Show.probe
	if probe then
		probe(size, what)
	end
end

function Show.busy(): boolean
	return current ~= nil
end

local function start(act: Act)
	current = act
	act.done = true
	Sfx.duck(act.seconds)
	task.spawn(act.play, false)
	task.delay(act.seconds, function()
		if current ~= act then
			return
		end
		current = nil
		local best: number? = nil
		for index, other in queue do
			if not best or other.priority > queue[best].priority then
				best = index
			end
		end
		if best then
			start(table.remove(queue, best) :: Act)
		end
	end)
end

--- Pide el escenario. `play(true)` = no ha habido sitio: hazlo en pequeño.
function Show.big(priority: number, seconds: number, play: (small: boolean) -> ())
	local act: Act = { priority = priority, seconds = seconds, play = play, done = false }
	local now = current
	if not now or priority > now.priority then
		start(act)
		return
	end
	table.insert(queue, act)
	task.delay(WAIT, function()
		local at = table.find(queue, act)
		if at then
			table.remove(queue, at)
			play(true)
		end
	end)
end

--- Cámara lenta, sólo a la vista.
function Show.slow(seconds: number)
	if not Fx.isCalm() then
		slowUntil = math.max(slowUntil, os.clock() + seconds)
	end
end

--- A qué ritmo se pinta ahora (1 = normal).
function Show.pace(): number
	return if os.clock() < slowUntil then SLOW else 1
end

local counting: RBXScriptConnection? = nil
local badge: TextLabel? = nil

local function stopCount()
	if counting then
		counting:Disconnect()
		counting = nil
	end
	if badge then
		badge:Destroy()
		badge = nil
	end
end

--- El botón TODO: los niveles pasan acelerando en 0,9 s, con notas que suben, y al
--- final el golpe con `text(total)`.
function Show.levels(button: GuiObject, added: number, text: (count: number) -> string)
	stopCount()
	local label = Ui.text({
		Size = UDim2.fromScale(1.3, 1.1),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextColor3 = Ui.YELLOW,
		ZIndex = 20,
		maxText = 44,
		stroke = 3,
		Parent = button,
	})
	badge = label
	local age, shown, step, last = 0, -1, 0, 0
	counting = RunService.Heartbeat:Connect(function(dt: number)
		age += dt
		local t = math.min(1, age / 0.9)
		local count = math.floor(added * t * t)
		if count ~= shown then
			shown = count
			label.Text = `+{count}`
			if age - last >= 0.06 then
				last = age
				step += 1
				Sfx.play("upgrade", Sfx.note(math.min(step, 14)), 0.6)
				Show.mark(1, "level")
			end
		end
		if t < 1 then
			return
		end
		stopCount()
		Show.big(3, 1, function(small: boolean)
			Show.mark(3, "levels")
			Pop.word(text(added), "giant", { quiet = small })
			Sfx.play("jackpot")
			Ui.pop(button, 1.25)
			Fx.confetti(24)
		end)
	end)
end

return Show
