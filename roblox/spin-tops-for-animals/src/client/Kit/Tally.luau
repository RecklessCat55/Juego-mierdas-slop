--!strict
--[[
	El recuento de fin de tirada (docs/DOPAMINA.md §3): sale la cifra base, los
	multiplicadores caen uno a uno y la golpean, y el total. Sólo enseña: nunca
	frena nada y `finish` lo quita de golpe.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fmt = require(ReplicatedStorage.Shared.Kit.Fmt)

local Fx = require(script.Parent.Fx)
local Sfx = require(script.Parent.Sfx)
local Show = require(script.Parent.Show)
local Ui = require(script.Parent.Ui)

local Tally = {}

export type Mult = { text: string, value: number, color: Color3 }
export type Props = {
	total: number,
	mults: { Mult },
	record: string?,
	--- versión pequeña junto al contador (automático)
	small: boolean?,
	onRecord: (() -> ())?,
}

local COUNT, EVERY = 0.45, 0.32
--- por debajo de este alto de pantalla, el recuento sube al centro
local COMPACT = 500
local HEAT = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 230, 80),
	Color3.fromRGB(255, 150, 40),
	Color3.fromRGB(255, 80, 70),
}

local root: Frame
local figure: TextLabel
local rows: { TextLabel } = {}
local stamp: TextLabel
local connection: RBXScriptConnection? = nil

function Tally.active(): boolean
	return connection ~= nil
end

function Tally.finish()
	if connection then
		connection:Disconnect()
		connection = nil
		root.Visible = false
	end
end

--- En pantallas bajas (móvil) las compras ocupan la derecha: el recuento va centrado en
--- la franja alta libre o, si es tan estrecha que no cabe, pegado a la izquierda.
local function place(small: boolean)
	local screen = (root.Parent :: ScreenGui).AbsoluteSize
	root.Size = if small then UDim2.fromScale(0.16, 0.18) else UDim2.fromScale(0.19, 0.24)
	if screen.Y >= COMPACT then
		-- a la derecha del centro: el centro es de las cartas y la izquierda de los menús
		root.Position = if small then UDim2.fromScale(0.72, 0.36) else UDim2.fromScale(0.715, 0.37)
		return
	end
	if not small then
		root.Size = UDim2.fromScale(0.26, 0.25)
	end
	root.Position = if screen.X > screen.Y * 1.4
		then UDim2.fromScale(0.5, 0.22 + root.Size.Y.Scale / 2)
		else UDim2.fromScale(0.01 + root.Size.X.Scale / 2, 0.5)
end

function Tally.play(props: Props)
	Tally.finish()
	local mults = props.mults
	local product = 1
	for _, mult in mults do
		product *= mult.value
	end
	local base = props.total / product
	local calm = Fx.isCalm()
	local record = props.record
	local seconds = if #mults == 0 and not record then 0.6 else 1.8
	place(props.small == true)
	for index, row in rows do
		row.Visible = false
		if mults[index] then
			row.Text = mults[index].text
			row.TextColor3 = mults[index].color
		end
	end
	stamp.Visible = false
	figure.Text = "+" .. Fmt.cash(0)
	figure.TextColor3 = HEAT[1]
	root.Visible = true
	Show.mark(if #mults > 0 then 3 else 2, "tally")
	local age, shown, sum, grow, stamped = 0, 0, base, 0, false
	connection = RunService.Heartbeat:Connect(function(dt: number)
		age += dt
		grow = math.max(0, grow - dt * 4)
		if shown < #mults and age >= COUNT + shown * EVERY then
			shown += 1
			sum *= mults[shown].value
			grow = if calm then 0 else 1
			rows[shown].Visible = true
			figure.TextColor3 = HEAT[math.min(#HEAT, shown + 1)]
			Sfx.play("combo_up", 1.15 - shown * 0.18, 0.5 + shown * 0.2)
		end
		local value = if age < COUNT then base * (age / COUNT) elseif shown >= #mults then props.total else sum
		figure.Text = "+" .. Fmt.cash(math.floor(value))
		local size = 0.4 * (1 + shown * 0.12 + grow * 0.25)
		figure.Size = UDim2.fromScale(1 + grow * 0.2, size)
		for index = 1, shown do
			local drop = math.clamp((age - COUNT - (index - 1) * EVERY) / 0.1, 0, 1)
			rows[index].Position = UDim2.fromScale(0.5, 0.52 + index * 0.16 - (if calm then 0 else (1 - drop) * 0.4))
		end
		if record and not stamped and age >= COUNT + #mults * EVERY + 0.1 then
			stamped = true
			stamp.Text = record
			stamp.Visible = true
			Sfx.play("jackpot")
			Show.mark(4, "record")
			if props.onRecord then
				props.onRecord()
			end
		end
		if stamped then
			local k = math.clamp((age - COUNT - #mults * EVERY - 0.1) / 0.15, 0, 1)
			stamp.Size = UDim2.fromScale(0.8, 0.3):Lerp(UDim2.fromScale(0.6, 0.22), if calm then 1 else k)
		end
		if age >= seconds then
			Tally.finish()
		end
	end)
end

function Tally.start()
	local screen = Ui.screen("Tally", 45)
	root = Ui.frame({
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		Parent = screen,
	})
	figure = Ui.text({
		Position = UDim2.fromScale(0.5, 0.3),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.4),
		maxText = 90,
		stroke = 4,
		Parent = root,
	})
	for index = 1, 3 do
		rows[index] = Ui.text({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.95, 0.17),
			maxText = 34,
			stroke = 3,
			Visible = false,
			Parent = root,
		})
	end
	stamp = Ui.text({
		Position = UDim2.fromScale(0.8, 0.02),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = -12,
		TextColor3 = Ui.RED,
		ZIndex = 5,
		maxText = 44,
		stroke = 4,
		Visible = false,
		Parent = root,
	})
end

return Tally
