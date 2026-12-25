--!strict
--[[
	El dinero se toca (docs/DOPAMINA.md §2): sale, rebota, se queda un instante y
	vuela a quien lo ha ganado; sin él, va al contador. Sólo vista: el dinero real ya
	lo ha dado el servidor. Nunca hay más de 48 piezas (20 en gama baja), de reserva.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Make = require(ReplicatedStorage.Shared.Kit.Make)

local Fx = require(script.Parent.Fx)
local Sfx = require(script.Parent.Sfx)
local Show = require(script.Parent.Show)
local Ui = require(script.Parent.Ui)

local Loot = {}

local CAP, LOW = 48, 20
--- piezas por montón: moneda, puñado, saco, lingote, diamante
local COUNT = { 2, 5, 8, 10, 12 }
local GOLD = Color3.fromRGB(255, 205, 50)
local SACK = Color3.fromRGB(170, 110, 55)
local GEM = Color3.fromRGB(90, 235, 255)
--- cuándo toca el suelo, acaba el rebote, deja de esperar y llega
local LAND, BOUNCE, WAIT, FLY = 0.25, 0.35, 0.55, 0.85
local FLY2D = 0.45
local NEON, FOIL = Enum.Material.Neon, Enum.Material.Foil

type Piece = { part: Part, live: boolean, t: number, from: Vector3, to: Vector3, turn: number }
type Flat = { frame: Frame, live: boolean, t: number, from: Vector2, side: Vector2 }

local pieces: { Piece } = {}
local flats: { Flat } = {}
local folder: Folder
local screen: ScreenGui
local live, peak = 0, 0
local roots: { BasePart } = {}
local frames: { CFrame } = {}
local sink: (() -> Vector3?)? = nil
local counter: GuiObject? = nil
local heard, note, clinked = 0, 0, 0

function Loot.live(): number
	return live
end

function Loot.peak(): number
	return peak
end

function Loot.cap(): number
	return if Fx.isCalm() then LOW else CAP
end

--- Adónde vuelan las piezas (nil = al contador).
function Loot.setSink(where: (() -> Vector3?)?)
	sink = where
end

function Loot.setCounter(target: GuiObject?)
	counter = target
end

--- Montón según cuántos segundos de tus ingresos vale.
function Loot.tier(amount: number, income: number): number
	local seconds = amount / math.max(1, income)
	return if seconds < 5 then 1 elseif seconds < 12 then 2 elseif seconds < 30 then 3 elseif seconds < 90 then 4 else 5
end

local function clin()
	local now = os.clock()
	if now - clinked < 0.06 then
		return
	end
	note = if now - heard < 0.8 then math.min(note + 1, 14) else 0
	heard, clinked = now, now
	Sfx.play("cash", Sfx.note(note), 0.25)
	Show.mark(1, "coin")
end

local function took()
	live += 1
	peak = math.max(peak, live)
end

local function screenOf(position: Vector3): Vector2
	local camera = workspace.CurrentCamera
	local point = if camera then camera:WorldToScreenPoint(position) else Vector3.zero
	return Vector2.new(point.X, point.Y)
end

local function spare(): Flat
	for _, other in flats do
		if not other.live then
			return other
		end
	end
	local frame = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = GOLD,
		Visible = false,
		Parent = screen,
	}, { Ui.corner(0.5), Ui.stroke(2) })
	local made: Flat = { frame = frame, live = false, t = 0, from = Vector2.zero, side = Vector2.zero }
	table.insert(flats, made)
	return made
end

local function flat(from: Vector2)
	if live >= Loot.cap() or not counter then
		return
	end
	local f = spare()
	took()
	f.live = true
	f.t = -math.random() * 0.25
	f.from = from + Vector2.new(math.random(-40, 40), math.random(-30, 30))
	f.side = Vector2.new(math.random(-120, 120), math.random(-140, -20))
	f.frame.Size = UDim2.fromOffset(18, 18)
	f.frame.Position = UDim2.fromOffset(f.from.X, f.from.Y)
	f.frame.Visible = true
end

--- Chorro de monedas de la pantalla al contador.
function Loot.toCounter(target: GuiObject, from: Vector3?, tier: number?)
	counter = target
	local at = from or (if sink then sink() else nil)
	local start = if at then screenOf(at) else screen.AbsoluteSize / 2
	for _ = 1, COUNT[math.clamp(tier or 3, 1, #COUNT)] do
		flat(start)
	end
end

local function freePiece(piece: Piece)
	piece.live = false
	live -= 1
	piece.part.Parent = nil
end

local function take(): Piece
	for _, piece in pieces do
		if not piece.live then
			return piece
		end
	end
	local part = Make.part({
		name = "Coin",
		size = Vector3.one,
		cframe = CFrame.identity,
		color = GOLD,
		shadow = false,
	})
	local piece = { part = part, live = false, t = 0, from = Vector3.zero, to = Vector3.zero, turn = 0 }
	table.insert(pieces, piece)
	return piece
end

local function dress(part: Part, tier: number, index: number, stars: boolean)
	if stars and index % 3 == 0 then
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.new(1.1, 1.1, 0.25)
		part.Color, part.Material = Color3.fromRGB(255, 255, 150), NEON
	elseif tier >= 5 and index % 2 == 0 then
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.new(1.4, 1.4, 1.4)
		part.Color, part.Material = GEM, NEON
	elseif tier >= 4 and index % 3 == 1 then
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.new(2.2, 0.8, 1.1)
		part.Color, part.Material = GOLD, FOIL
	elseif tier >= 3 and index == 1 then
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(2.6, 2.6, 2.6)
		part.Color, part.Material = SACK, Enum.Material.SmoothPlastic
	else
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(0.3, 1.3, 1.3)
		part.Color, part.Material = GOLD, if stars then NEON else FOIL
	end
end

--- Un montón de dinero sale de `position`.
function Loot.burst(position: Vector3, _amount: number, tier: number, stars: boolean?)
	local size = math.clamp(tier, 1, #COUNT)
	local count = math.min(COUNT[size], Loot.cap() - live)
	for index = 1, count do
		local piece = take()
		took()
		piece.live = true
		piece.t = 0
		piece.turn = math.random() * 6
		piece.from = position + Vector3.new(0, 2, 0)
		local angle, far = math.random() * math.pi * 2, 2 + math.random() * (3 + size)
		piece.to = Vector3.new(position.X + math.cos(angle) * far, 0.8, position.Z + math.sin(angle) * far)
		dress(piece.part, size, index, stars == true)
		piece.part.CFrame = CFrame.new(piece.from)
		piece.part.Parent = folder
	end
end

local function step(dt: number)
	table.clear(roots)
	table.clear(frames)
	local goal = if sink then sink() else nil
	for _, piece in pieces do
		if not piece.live then
			continue
		end
		piece.t += dt
		local t = piece.t
		local at: Vector3
		if t < LAND then
			local k = t / LAND
			at = piece.from:Lerp(piece.to, k) + Vector3.new(0, math.sin(math.pi * k) * 7, 0)
		elseif t < BOUNCE then
			at = piece.to + Vector3.new(0, math.sin(math.pi * (t - LAND) / (BOUNCE - LAND)) * 1.8, 0)
		elseif t < WAIT then
			at = piece.to
		elseif goal and t < FLY then
			local k = (t - WAIT) / (FLY - WAIT)
			at = piece.to:Lerp(goal + Vector3.new(0, 2, 0), k * k)
		else
			freePiece(piece)
			if goal then
				clin()
			else
				flat(screenOf(piece.to))
			end
			continue
		end
		table.insert(roots, piece.part)
		table.insert(frames, CFrame.new(at) * CFrame.Angles(0, piece.turn + t * 9, 0))
	end
	if #roots > 0 then
		Make.move(roots, frames)
	end
	for _, f in flats do
		if not f.live then
			continue
		end
		f.t += dt
		local target = counter
		if f.t >= FLY2D or not target or not target.Parent then
			f.live = false
			live -= 1
			f.frame.Visible = false
			if target and target.Parent then
				Ui.pop(target, 1.1)
				clin()
			end
			continue
		end
		local k = math.max(0, f.t / FLY2D)
		local center = target.AbsolutePosition + target.AbsoluteSize / 2 - screen.AbsolutePosition
		local mid = f.from + f.side
		local a, b = f.from:Lerp(mid, k), mid:Lerp(center, k)
		local p = a:Lerp(b, k * k)
		f.frame.Position = UDim2.fromOffset(p.X, p.Y)
	end
end

function Loot.start()
	folder = Instance.new("Folder")
	folder.Name = "Loot"
	folder.Parent = workspace
	screen = Ui.screen("Loot", 65)
	RunService.Heartbeat:Connect(step)
end

return Loot
