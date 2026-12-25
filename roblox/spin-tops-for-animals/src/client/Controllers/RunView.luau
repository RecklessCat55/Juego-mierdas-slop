--!strict
--[[
	Representa las tiradas que calcula el servidor (la propia y las de los demás).
	Cada una es una lista de sucesos con hora: entre suceso y suceso se interpola y
	al cruzar uno se dispara su efecto. Aquí no se decide nada.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Fmt = require(Shared.Kit.Fmt)
local Make = require(Shared.Kit.Make)
local Net = require(Shared.Kit.Net)
local RunSim = require(Shared.Util.RunSim)
local Signal = require(Shared.Kit.Signal)
local Timeline = require(Shared.Util.Timeline)
local TopArt = require(Shared.Art.TopArt)
local Tops = require(Shared.Tops)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Field = require(script.Parent.Field)
local Walls = require(script.Parent.Walls)

type Playback = {
	mine: boolean,
	model: Model,
	root: BasePart,
	color: Color3,
	events: { Types.RunEvent },
	at: number,
	clock: number,
	px: number,
	pz: number,
	pt: number,
	angle: number,
	ending: number,
	hits: number,
	done: boolean,
}

local RunView = {}

--- Empieza / acaba la tirada propia
RunView.Started = Signal.new() :: Signal.Signal<number>
RunView.Ended = Signal.new() :: Signal.Signal<>
RunView.Combo = Signal.new() :: Signal.Signal<number>
RunView.Zone = Signal.new() :: Signal.Signal<number>

local KIND = RunSim.KIND
local SCALE = 1.35
local playing: { [number]: Playback } = {}
--- última peonza vista de cada jugador (en el estadio se usa la misma)
local lastTop: { [number]: string } = {}
local folder: Folder
local roots: { BasePart } = {}
local frames: { CFrame } = {}

--- Reparte los golpes alrededor del objetivo para que se vea a la peonza rebotar.
local function stage(events: { Types.RunEvent })
	local angle = 0
	for index, event in events do
		if event.kind == KIND.Hit or event.kind == KIND.Crit then
			angle += 2.4
			event.x += math.cos(angle) * 4
			event.z += math.sin(angle) * 4
		elseif event.kind == KIND.Wall then
			event.x += ((index * 7) % 5 - 2) * 5
			event.z -= 2
		end
	end
end

--- Corta una tirada aplicando sin efectos lo que quedaba: el servidor quitó esos
--- animales al lanzar y no vuelve a avisar.
local function cut(userId: number)
	local run = playing[userId]
	if not run then
		return
	end
	playing[userId] = nil
	for index = run.at, #run.events do
		local event = run.events[index]
		if event.kind == KIND.Hit or event.kind == KIND.Crit or event.kind == KIND.Zap then
			Field.hit(event.id, event.value)
		elseif event.kind == KIND.Knock then
			Field.knock(event.id, false)
		end
	end
	run.model:Destroy()
end

local function play(userId: number, topId: string, startX: number, data: buffer)
	cut(userId)
	local mine = userId == (Players.LocalPlayer :: Player).UserId
	local top = Tops.byId[topId] or Tops.byId.wood
	lastTop[userId] = top.id
	local events = Timeline.decode(data)
	stage(events)
	local model, root = Make.rig("Top_" .. topId, TopArt.pieces(topId), SCALE)
	local color = Color3.fromHex(top.colors[2])
	local a0: Attachment = Ui.new("Attachment", { Position = Vector3.new(0, 1.2, 0), Parent = root })
	local a1: Attachment = Ui.new("Attachment", { Position = Vector3.new(0, 4.2, 0), Parent = root })
	Ui.new("Trail", {
		Attachment0 = a0,
		Attachment1 = a1,
		Lifetime = 0.32,
		LightEmission = 0.6,
		LightInfluence = 0,
		Color = ColorSequence.new(color, Color3.fromHex(top.colors[1])),
		Transparency = NumberSequence.new(0.25, 1),
		Parent = root,
	})
	-- sale de los pies del jugador
	local origin = Vector3.new(startX, 0, (events[1] and events[1].z or 0) - 14)
	local owner = Players:GetPlayerByUserId(userId)
	local character = owner and owner.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if body and body:IsA("BasePart") and math.abs(body.Position.Z - origin.Z) < 60 then
		origin = body.Position
	end
	root.CFrame = CFrame.new(origin.X, 0.2, origin.Z)
	model.Parent = folder
	playing[userId] = {
		mine = mine,
		model = model,
		root = root,
		color = color,
		events = events,
		at = 1,
		clock = 0,
		px = origin.X,
		pz = origin.Z,
		pt = 0,
		angle = 0,
		ending = 0,
		hits = 0,
		done = false,
	}
	Sfx.play("launch", nil, if mine then 1 else 0.25)
	if mine then
		RunView.Started:Fire(#events)
	end
end

--- Efectos de un suceso.
local function trigger(run: Playback, event: Types.RunEvent)
	local kind = event.kind
	local mine = run.mine
	local where = Vector3.new(event.x, 3, event.z)
	if kind == KIND.Hit or kind == KIND.Crit or kind == KIND.Zap then
		local target = Field.positionOf(event.id)
		Field.hit(event.id, event.value)
		run.hits += 1
		if mine then
			local spot = (target or where) + Vector3.new(0, 5, 0)
			if kind == KIND.Crit then
				Fx.number(spot, Fmt.short(event.value) .. "!", Ui.YELLOW, 1.5)
				Fx.burst(spot, Ui.YELLOW, 12)
				Fx.shake(0.45)
				Sfx.play("crit")
			elseif kind == KIND.Zap then
				Fx.number(spot, Fmt.short(event.value), Ui.TEAL, 0.8)
				Fx.burst(spot, Ui.TEAL, 8)
				Sfx.play("zap")
			else
				Fx.number(spot, Fmt.short(event.value), Ui.WHITE, 0.95)
				Fx.burst(where, run.color, 5, 0.7)
				-- el tono sube con cada golpe de la tirada
				Sfx.play("hit", 0.85 + math.min(run.hits, 30) * 0.022)
			end
		end
	elseif kind == KIND.Knock then
		Field.knock(event.id, mine)
		if mine then
			RunView.Combo:Fire(event.value)
			Sfx.play("knock", 0.9 + math.min(event.value, 12) * 0.06)
			Fx.shake(0.3)
		end
	elseif kind == KIND.Wall then
		run.hits += 1
		if mine then
			Walls.hit(event.id, event.value, where)
			Fx.number(where + Vector3.new(0, 5, -3), Fmt.short(event.value), Ui.ORANGE, 1.1)
			Fx.burst(where, Ui.ORANGE, 6)
			Sfx.play("wall", 0.8 + math.min(run.hits, 30) * 0.018)
		end
	elseif kind == KIND.Break then
		if mine then
			Walls.shatter(event.id, true)
		end
	elseif kind == KIND.Zone then
		if mine then
			RunView.Zone:Fire(event.id)
		end
	elseif kind == KIND.Revive then
		Fx.burst(where, Ui.ORANGE, 40, 2)
		if mine then
			Sfx.play("revive")
			Fx.shake(0.8)
		end
	elseif kind == KIND.End then
		run.ending = 0.0001
		if mine then
			Sfx.play("fall")
		end
	end
end

local function advance(userId: number, run: Playback, dt: number)
	run.clock += dt
	local events = run.events
	local nextEvent = events[run.at]
	while nextEvent and nextEvent.t <= run.clock do
		run.px, run.pz, run.pt = nextEvent.x, nextEvent.z, nextEvent.t
		run.at += 1
		trigger(run, nextEvent)
		nextEvent = events[run.at]
	end
	local x, z, y, lean = run.px, run.pz, 0.2, 0.08
	if nextEvent then
		local span = nextEvent.t - run.pt
		local alpha = if span > 0 then math.clamp((run.clock - run.pt) / span, 0, 1) else 1
		local dx, dz = nextEvent.x - run.px, nextEvent.z - run.pz
		x += dx * alpha
		z += dz * alpha
		local distance = math.sqrt(dx * dx + dz * dz)
		y += math.sin(math.pi * alpha) * math.min(4.5, distance * 0.13)
		lean = math.min(0.42, 0.08 + distance * 0.012)
	end
	run.angle += dt * 22
	if run.ending > 0 then
		run.ending += dt
		local t = math.min(1, run.ending / Config.Run.endTime)
		lean = 0.1 + t * t * 1.25
		run.angle -= dt * 16 * t
		if t >= 1 then
			run.done = true
			playing[userId] = nil
			run.model:Destroy()
			if run.mine then
				CameraRig.release()
				RunView.Ended:Fire()
			end
			return
		end
	end
	local wobble = CFrame.Angles(lean * math.cos(run.clock * 9), 0, lean * math.sin(run.clock * 9))
	table.insert(roots, run.root)
	table.insert(frames, CFrame.new(x, y, z) * wobble * CFrame.Angles(0, run.angle, 0))
	if run.mine then
		CameraRig.follow(Vector3.new(x, 0, z))
	end
end

function RunView.topOf(userId: number): string
	return lastTop[userId] or "wood"
end

function RunView.isPlaying(): boolean
	return playing[(Players.LocalPlayer :: Player).UserId] ~= nil
end

function RunView.start()
	folder = Instance.new("Folder")
	folder.Name = "Tops"
	folder.Parent = workspace
	Net.on(
		"Run",
		function(
			userId: number,
			topId: string,
			_startedAt: number,
			_zone: number,
			startX: number,
			_perfect: boolean,
			data: buffer
		)
			play(userId, topId, startX, data)
		end
	)
	Players.PlayerRemoving:Connect(function(player)
		lastTop[player.UserId] = nil
		cut(player.UserId)
	end)
	-- al renacer, la tirada en curso ya está cobrada y sus muros vuelven a estar en pie
	Store.on("rebirths", function(value: number, old: number?)
		local me = (Players.LocalPlayer :: Player).UserId
		if old and value > old and playing[me] then
			cut(me)
			CameraRig.release()
			RunView.Ended:Fire()
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		if next(playing) == nil then
			return
		end
		table.clear(roots)
		table.clear(frames)
		for userId, run in playing do
			advance(userId, run, dt)
		end
		Make.move(roots, frames)
	end)
end

return RunView
