--!strict
--[[
	Efectos de suelo y de golpe en el mundo: ondas, trozos de caparazón y marcas de
	derrape. Todo sale de fondos fijos que se crean una vez y se reutilizan.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Make = require(ReplicatedStorage.Shared.Kit.Make)

local Fx = require(script.Parent.Parent.Kit.Fx)

type Ring = { part: Part, from: number, to: number, alpha: number, t: number, life: number }
type Shard = { part: Part, x: number, y: number, z: number, vx: number, vy: number, vz: number, t: number }
type Mark = { part: Part, t: number }

local Stage = {}

local RINGS, SHARDS, MARKS = 8, 24, 32
local SHARD_LIFE, MARK_LIFE = 0.9, 1.6
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local folder: Folder
local rings: { Ring } = {}
local shards: { Shard } = {}
local marks: { Mark } = {}
--- la flecha de adónde va la embestida: astil y dos puntas
local arrow: { Part } = {}
local arrowLeft = 0
local ARROW_LIFE = 0.45
local ringAt, shardAt, markAt = 0, 0, 0

local function part(name: string, shape: Make.Shape, material: Enum.Material): Part
	return Make.part({
		name = name,
		shape = shape,
		size = Vector3.new(1, 1, 1),
		cframe = CFrame.new(0, -60, 0),
		color = Color3.new(1, 1, 1),
		material = material,
		transparency = 1,
		shadow = false,
		parent = folder,
	})
end

--- Onda plana a ras de suelo que crece de `from` a `to` studs de radio y se apaga.
function Stage.ring(position: Vector3, from: number, to: number, color: Color3, life: number?)
	ringAt = ringAt % RINGS + 1
	local ring = rings[ringAt]
	ring.from, ring.to, ring.t, ring.life = from, to, 0, life or 0.35
	ring.alpha = if Fx.isCalm() then 0.75 else 0.35
	ring.part.Color = color
	ring.part.Size = Vector3.new(0.2, from * 2, from * 2)
	ring.part.CFrame = CFrame.new(position.X, 0.3 + ringAt * 0.01, position.Z) * UPRIGHT
end

--- Trozos que saltan de una cáscara de radio `radius`.
function Stage.shards(center: Vector3, radius: number, color: Color3, count: number)
	for index = 1, count do
		shardAt = shardAt % SHARDS + 1
		local shard = shards[shardAt]
		local angle = index / count * math.pi * 2 + math.random()
		local up = math.random()
		local ox, oz = math.sin(angle) * radius * (1 - up * 0.5), math.cos(angle) * radius * (1 - up * 0.5)
		shard.x, shard.y, shard.z = center.X + ox, center.Y + up * radius, center.Z + oz
		shard.vx, shard.vy, shard.vz = ox * 6, 18 + up * 22, oz * 6
		shard.t = 0
		shard.part.Color = color
		shard.part.Transparency = 0.1
		local side = math.max(0.5, radius * (0.3 + math.random() * 0.3))
		shard.part.Size = Vector3.new(side, side * 0.8, 0.3)
	end
end

--- Surco de las patas al derrapar de `a` a `b`; `width` = separación de las patas.
function Stage.skid(a: Vector3, b: Vector3, width: number)
	local along = b - a
	local length = along.Magnitude
	if length < 0.5 then
		return
	end
	local frame = CFrame.lookAt(a:Lerp(b, 0.5), b)
	for side = -1, 1, 2 do
		markAt = markAt % MARKS + 1
		local mark = marks[markAt]
		mark.t = 0
		mark.part.Size = Vector3.new(math.max(0.35, width * 0.22), 0.08, length + 0.6)
		mark.part.CFrame = (frame + Vector3.new(0, 0.18 - frame.Y, 0)) * CFrame.new(side * width * 0.35, 0, 0)
		mark.part.Transparency = 0.45
	end
end

--- Flecha a ras de suelo de `a` a `b`, con anillo en el destino.
function Stage.arrow(a: Vector3, b: Vector3, color: Color3)
	local along = b - a
	local length = along.Magnitude
	if length < 1 then
		return
	end
	local frame = CFrame.lookAt(a, b) + Vector3.new(0, 0.45, 0)
	arrow[1].Size = Vector3.new(0.9, 0.12, length - 2)
	arrow[1].CFrame = frame * CFrame.new(0, 0, -length / 2)
	for side = -1, 1, 2 do
		local head = arrow[if side < 0 then 2 else 3]
		head.Size = Vector3.new(0.9, 0.12, 4.4)
		head.CFrame = frame * CFrame.new(0, 0, -length) * CFrame.Angles(0, side * math.rad(40), 0) * CFrame.new(0, 0, 2)
	end
	for _, piece in arrow do
		piece.Color = color:Lerp(Color3.new(1, 1, 1), 0.5)
	end
	arrowLeft = ARROW_LIFE
	Stage.ring(b, 6, 2, color, ARROW_LIFE)
end

local function step(dt: number)
	if arrowLeft > 0 then
		arrowLeft -= dt
		for _, piece in arrow do
			piece.Transparency = math.clamp(1 - arrowLeft / ARROW_LIFE * 0.9, 0.1, 1)
		end
	end
	for _, ring in rings do
		if ring.t < ring.life then
			ring.t = math.min(ring.life, ring.t + dt)
			local u = ring.t / ring.life
			local radius = ring.from + (ring.to - ring.from) * (1 - (1 - u) ^ 3)
			ring.part.Size = Vector3.new(0.2, radius * 2, radius * 2)
			ring.part.Transparency = ring.alpha + (1 - ring.alpha) * u * u
		end
	end
	for _, shard in shards do
		if shard.t < SHARD_LIFE then
			shard.t += dt
			shard.vy -= 90 * dt
			shard.x += shard.vx * dt
			shard.y = math.max(0.2, shard.y + shard.vy * dt)
			shard.z += shard.vz * dt
			shard.part.CFrame = CFrame.new(shard.x, shard.y, shard.z)
				* CFrame.Angles(shard.t * 11, shard.t * 7, shard.vx * 0.05)
			if shard.t >= SHARD_LIFE then
				shard.part.Transparency = 1
			end
		end
	end
	for _, mark in marks do
		if mark.t < MARK_LIFE then
			mark.t += dt
			mark.part.Transparency = math.min(1, 0.45 + 0.55 * math.max(0, mark.t / MARK_LIFE - 0.5) * 2)
		end
	end
end

function Stage.start()
	folder = Instance.new("Folder")
	folder.Name = "Stage"
	folder.Parent = workspace
	for index = 1, RINGS do
		rings[index] = { part = part("Ring", "cyl", Enum.Material.Neon), from = 1, to = 1, alpha = 0, t = 9, life = 1 }
	end
	for index = 1, SHARDS do
		shards[index] =
			{ part = part("Shard", "wedge", Enum.Material.Glass), x = 0, y = 0, z = 0, vx = 0, vy = 0, vz = 0, t = 9 }
	end
	for index = 1, MARKS do
		local mark = part("Skid", "block", Enum.Material.SmoothPlastic)
		mark.Color = Color3.fromRGB(60, 45, 70)
		marks[index] = { part = mark, t = 9 }
	end
	for index = 1, 3 do
		arrow[index] = part("Arrow", "block", Enum.Material.Neon)
	end
	RunService.Heartbeat:Connect(step)
end

return Stage
