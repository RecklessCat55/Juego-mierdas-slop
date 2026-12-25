--!strict
--[[
	Dibuja los animales. El servidor sólo manda «qué hay»; aquí se calcula dónde
	está cada uno (Util/Herding) y se construye modelo sólo para los que se ven:
	con 240 animales en el mapa hay unos 35 modelos a la vez.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local AnimalArt = require(Shared.Art.AnimalArt)
local Config = require(Shared.Config)
local Fmt = require(Shared.Kit.Fmt)
local Herding = require(Shared.Util.Herding)
local Make = require(Shared.Kit.Make)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Signal = require(Shared.Kit.Signal)
local Species = require(Shared.Species)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Panels = require(Kit.Panels)
local Sfx = require(Kit.Sfx)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)

type View = {
	model: Model,
	root: BasePart,
	gui: BillboardGui,
	fill: Frame,
	bar: Frame,
	--- golpe reciente: el modelo se aplasta y vuelve
	squash: number,
	height: number,
	scale: number,
}

local Field = {}

--- Animales conocidos (copia local de lo que manda el servidor)
Field.animals = {} :: { [number]: Types.Animal }
--- Objetivo elegido: 0 automático, -1 muro, >0 animal
Field.focus = 0
Field.FocusChanged = Signal.new() :: Signal.Signal<number>

local views: { [number]: View } = {}
local folder: Folder
local ring: Part
local roots: { BasePart } = {}
local frames: { CFrame } = {}

local function toAnimal(row: { number }): Types.Animal
	return {
		id = row[1],
		zone = row[2],
		species = row[3],
		size = row[4],
		mutation = row[5],
		seed = row[6],
		hp = row[7],
		maxHp = row[8],
	}
end

function Field.positionOf(id: number): Vector3?
	local animal = Field.animals[id]
	if not animal then
		return nil
	end
	local x, z = Herding.at(animal.seed, animal.zone, workspace:GetServerTimeNow())
	return Vector3.new(x, 0, z)
end

local function buildView(animal: Types.Animal): View
	local species = Species.list[animal.species]
	local size = Species.SIZES[animal.size]
	local scale = size.scale * 1.15
	local model, root = Make.rig(species.id, AnimalArt.pieces(species, animal.mutation), scale)
	local height = AnimalArt.height(species) * scale
	local color = Ui.RARITY[species.rarity]
	local gui: BillboardGui = Ui.new("BillboardGui", {
		Size = UDim2.fromScale(9, 2.6),
		StudsOffsetWorldSpace = Vector3.new(0, height + 1.6, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 150,
		Adornee = root,
		Parent = model,
	})
	local special = animal.size > 1
		or animal.mutation > 1
		or species.rarity == "Legendary"
		or species.rarity == "Secret"
	Ui.text({
		Text = Names.pet(species.id, animal.size, animal.mutation),
		TextColor3 = Species.MUTATIONS[animal.mutation].color or color,
		Size = UDim2.fromScale(1, if special then 0.6 else 0.46),
		Position = UDim2.fromScale(0, if special then 0 else 0.14),
		maxText = 40,
		stroke = 2,
		Parent = gui,
	})
	local bar = Ui.frame({
		Size = UDim2.fromScale(0.7, 0.24),
		Position = UDim2.fromScale(0.15, 0.68),
		BackgroundColor3 = Ui.INK,
		Visible = animal.hp < animal.maxHp,
		Parent = gui,
	}, { Ui.corner(0.5), Ui.stroke(1.5) })
	local fill = Ui.frame({
		Size = UDim2.fromScale(math.max(0.03, animal.hp / animal.maxHp), 1),
		BackgroundColor3 = Ui.GREEN,
		Parent = bar,
	}, { Ui.corner(0.5) })
	if animal.mutation > 1 then
		local spark: ParticleEmitter = Ui.new("ParticleEmitter", {
			Rate = 5,
			Lifetime = NumberRange.new(0.6, 1.1),
			Speed = NumberRange.new(3, 6),
			SpreadAngle = Vector2.new(180, 180),
			LightEmission = 0.8,
			Size = NumberSequence.new(0.7 * size.scale, 0),
			Color = ColorSequence.new(Species.MUTATIONS[animal.mutation].color or Ui.WHITE),
			Parent = root,
		})
		spark.LockedToPart = true
	end
	model.Parent = folder
	return { model = model, root = root, gui = gui, fill = fill, bar = bar, squash = 0, height = height, scale = scale }
end

local function dropView(id: number)
	local view = views[id]
	if view then
		views[id] = nil
		view.model:Destroy()
	end
end

local function paintHp(id: number)
	local animal, view = Field.animals[id], views[id]
	if animal and view then
		local fraction = math.clamp(animal.hp / animal.maxHp, 0, 1)
		view.bar.Visible = fraction < 1
		view.fill.Size = UDim2.fromScale(math.max(0.03, fraction), 1)
		view.fill.BackgroundColor3 = Ui.RED:Lerp(Ui.GREEN, fraction)
	end
end

--- Un golpe visto en pantalla.
function Field.hit(id: number, amount: number)
	local animal = Field.animals[id]
	if not animal then
		return
	end
	animal.hp = math.max(0, animal.hp - amount)
	local view = views[id]
	if view then
		view.squash = 1
	end
	paintHp(id)
end

--- Cae: sale despedido dando vueltas y desaparece. Devuelve dónde estaba.
function Field.knock(id: number, mine: boolean): Vector3?
	local animal = Field.animals[id]
	if not animal then
		return nil
	end
	local position = Field.positionOf(id) :: Vector3
	Herding.forget(animal.seed)
	Field.animals[id] = nil
	if Field.focus == id then
		Field.setFocus(0)
	end
	local view = views[id]
	views[id] = nil
	if view then
		view.gui.Enabled = false
		local species = Species.list[animal.species]
		Fx.burst(
			position + Vector3.new(0, view.height / 2, 0),
			Ui.RARITY[species.rarity],
			if mine then 18 else 8,
			view.scale
		)
		local startFrame = view.root.CFrame
		local dx = (math.random() - 0.5) * 14
		task.spawn(function()
			local clock = 0
			while clock < 0.9 do
				clock += task.wait()
				local t = clock / 0.9
				local y = 26 * t - 24 * t * t
				view.root.CFrame = startFrame * CFrame.new(dx * t, y, 0) * CFrame.Angles(t * 7, t * 16, 0)
			end
			view.model:Destroy()
		end)
	end
	return position
end

function Field.setFocus(id: number)
	if Field.focus ~= id then
		Field.focus = id
		Field.FocusChanged:Fire(id)
	end
end

--- Animal bajo un punto de la pantalla (contra esferas: no gasta física).
local function pick(point: Vector2): number?
	local ray = workspace.CurrentCamera:ScreenPointToRay(point.X, point.Y)
	local best: number? = nil
	local bestDistance = math.huge
	for id, view in views do
		local center = view.root.Position + Vector3.new(0, view.height * 0.5, 0)
		local offset = center - ray.Origin
		local along = offset:Dot(ray.Direction)
		if along > 0 and along < 400 then
			local miss = (offset - ray.Direction * along).Magnitude
			if miss < math.max(3.4, view.height * 0.75) and along < bestDistance then
				best, bestDistance = id, along
			end
		end
	end
	return best
end

--- Zonas que merece la pena dibujar ahora mismo.
local function refreshViews()
	local z = workspace.CurrentCamera.CFrame.Position.Z + 45
	local first = z - 60
	local last = z + 190
	local built = 0
	for id, animal in Field.animals do
		local start = Herding.zoneStart(animal.zone)
		local near = start + Config.World.zoneLength > first and start < last
		if near and not views[id] then
			if built < 4 then
				built += 1
				views[id] = buildView(animal)
			end
		elseif not near and views[id] then
			dropView(id)
		end
	end
end

local function step(dt: number)
	local now = workspace:GetServerTimeNow()
	table.clear(roots)
	table.clear(frames)
	for id, view in views do
		local animal = Field.animals[id]
		if animal then
			local x, z = Herding.at(animal.seed, animal.zone, now)
			local yaw = Herding.heading(animal.seed, now) + math.pi
			-- saltitos al andar + sacudida al recibir
			local hop = math.abs(math.sin(now * 5 + animal.seed)) * 0.45 * view.scale
			if view.squash > 0 then
				view.squash = math.max(0, view.squash - dt * 6)
			end
			local wobble = math.sin(now * 60) * view.squash * 0.28
			table.insert(roots, view.root)
			table.insert(frames, CFrame.new(x, 0.1 + hop + view.squash * 0.8, z) * CFrame.Angles(0, yaw, wobble))
		end
	end
	Make.move(roots, frames)
	local focus = Field.focus
	local animal = if focus > 0 then Field.animals[focus] else nil
	if animal then
		local x, z = Herding.at(animal.seed, animal.zone, now)
		local size = 8 * Species.SIZES[animal.size].scale + math.sin(now * 6)
		ring.Size = Vector3.new(0.3, size, size)
		ring.CFrame = CFrame.new(x, 0.25, z) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Transparency = 0.35
	else
		ring.Transparency = 1
	end
end

function Field.start()
	folder = Instance.new("Folder")
	folder.Name = "Animals"
	folder.Parent = workspace
	ring = Make.part({
		name = "Target",
		shape = "cyl",
		size = Vector3.new(0.3, 8, 8),
		cframe = CFrame.new(0, -50, 0),
		color = Ui.RED,
		material = Enum.Material.Neon,
		transparency = 1,
		shadow = false,
		parent = folder,
	})
	Net.on("Herd", function(rows: { { number } })
		for id in views do
			dropView(id)
		end
		table.clear(Field.animals)
		for _, row in rows do
			Field.animals[row[1]] = toAnimal(row)
		end
	end)
	Net.on("Spawn", function(row: { number })
		Field.animals[row[1]] = toAnimal(row)
	end)
	Net.on("Mutate", function(id: number, mutation: number, hp: number, maxHp: number)
		local animal = Field.animals[id]
		if not animal then
			return
		end
		animal.mutation, animal.hp, animal.maxHp = mutation, hp, maxHp
		if views[id] then
			local position = Field.positionOf(id) :: Vector3
			local color = Species.MUTATIONS[mutation].color or Ui.WHITE
			Fx.burst(position + Vector3.new(0, 4, 0), color, 26, 1.6)
			Fx.number(position + Vector3.new(0, 6, 0), Species.MUTATIONS[mutation].icon, color, 1.4)
			Sfx.play("mutate")
			dropView(id)
			views[id] = buildView(animal)
		end
	end)
	Net.on("Heal", function(ids: { number })
		for _, id in ids do
			local animal = Field.animals[id]
			if animal then
				animal.hp = animal.maxHp
				paintHp(id)
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		if handled or Panels.current() or not CameraRig.isFree() then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			local id = pick(Vector2.new(input.Position.X, input.Position.Y))
			if id then
				Field.setFocus(if Field.focus == id then 0 else id)
				Sfx.play("target")
			end
		end
	end)
	local acc = 1
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc > 0.2 then
			acc = 0
			refreshViews()
		end
		step(dt)
	end)
end

--- Vida que muestra el cartel (para el panel de objetivo).
function Field.describe(id: number): string?
	local animal = Field.animals[id]
	if not animal then
		return nil
	end
	local species = Species.list[animal.species]
	return `{Names.pet(species.id, animal.size, animal.mutation)} · {Fmt.short(animal.hp)}`
end

return Field
