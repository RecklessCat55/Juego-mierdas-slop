--!strict
--[[
	Dibuja los animales. El servidor sólo manda «qué hay»; aquí se calcula dónde
	está cada uno (Util/Herding, empujones incluidos) y se construye modelo sólo para
	los que se ven: con 240 animales en el mapa hay unos 35 modelos a la vez.

	La posición es SIEMPRE la de Herding: es la que usa el servidor para el contacto.
	El aplastamiento, la inclinación y los saltos son sólo a la vista.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Air = require(Shared.Util.Air)
local AnimalArt = require(Shared.Art.AnimalArt)
local Aura = require(Shared.Util.Aura)
local Config = require(Shared.Config)
local Contact = require(Shared.Util.Contact)
local Fmt = require(Shared.Kit.Fmt)
local Herding = require(Shared.Util.Herding)
local Make = require(Shared.Kit.Make)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Signal = require(Shared.Kit.Signal)
local Species = require(Shared.Species)
local Cheer = require(Shared.Util.Cheer)
local Traits = require(Shared.Traits)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Panels = require(Kit.Panels)
local Sfx = require(Kit.Sfx)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Flap = require(script.Parent.Flap)
local Specials = require(script.Parent.Specials)
local Stage = require(script.Parent.Stage)

--- Una pieza de un animal con lo necesario para aplastarla y devolverla a su sitio.
type Limb = {
	part: BasePart,
	weld: Weld,
	size: Vector3,
	at: CFrame,
	--- cuánto de cada eje de la pieza mira hacia X, Y y Z del animal
	right: Vector3,
	up: Vector3,
	look: Vector3,
}

type View = {
	model: Model,
	root: BasePart,
	gui: BillboardGui,
	title: TextLabel,
	icon: TextLabel?,
	fill: Frame,
	bar: Frame,
	trait: Types.Trait?,
	special: boolean,
	epic: boolean,
	height: number,
	scale: number,
	radius: number,
	yaw: number,
	--- aplastamiento: tiempo gastado, fuerza y dirección del golpe en sus ejes
	squash: number,
	amp: number,
	lx: number,
	lz: number,
	limbs: { Limb }?,
	--- derrape: 1 → 0, y hacia dónde lo empujan
	skid: number,
	sx: number,
	sz: number,
	--- salto de esquiva (segundos que quedan)
	jump: number,
	shell: { BasePart },
	spark: BasePart?,
	beam: BasePart?,
	--- lo que lo hace especial (Controllers/Specials), si tiene algo
	aura: Specials.Handle?,
	--- el aplastamiento en curso es un bote de gelatina
	jelly: boolean,
	--- sólo los voladores: sus alas y su sombra en el suelo
	wings: Flap.Set?,
	shadow: BasePart?,
}

type Fall = {
	id: number,
	model: Model,
	root: BasePart,
	from: CFrame,
	dx: number,
	dz: number,
	t: number,
	roll: boolean,
	height: number,
	radius: number,
	dust: number,
	--- se deshace donde estaba en vez de salir despedido
	sinks: boolean,
	--- un volador: "drop" cae a plomo, "away" se va volando
	air: string?,
}

local Field = {}

--- Animales conocidos (copia local de lo que manda el servidor)
Field.animals = {} :: { [number]: Types.Animal }
--- cambia cada vez que entra o sale uno
Field.version = 0
--- Objetivo elegido: 0 automático, -1 muro, >0 animal
Field.focus = 0
Field.FocusChanged = Signal.new() :: Signal.Signal<number>

local ICONS: { [string]: string } =
	{ dodge = "💨", shell = "🛡️", bouncy = "🏀", boom = "💣", heavy = "🪨" }
local DUST = Color3.fromRGB(235, 222, 200)
local SHELL = Color3.fromRGB(150, 225, 255)
local SQUASH_TIME, JELLY_TIME, JUMP_TIME = 0.26, 0.5, 0.55
local FALL_TIME, ROLL_TIME = 0.9, 0.65
--- el volador: lo que tarda en estrellarse y en perderse de vista, y su sombra
local DROP_TIME, AWAY_TIME = 0.8, 2
local SHADE = Color3.fromRGB(30, 26, 50)
--- nombres a la vez: paseando, y durante la tirada (sólo raros y el apuntado, y cerca)
local NAMES = 3
local NAMES_RUN = 2
local NAMES_RUN_REACH = 70
local SIGN_WALK = UDim2.fromScale(9, 3.4)
local SIGN_RUN = UDim2.new(4, 90, 1.5, 36)

local views: { [number]: View } = {}
--- voladores que se han ido sin que nadie los cazara: no se restauran
local departed: { [number]: boolean } = {}
local falls: { Fall } = {}
local cracked: { [number]: boolean } = {}
--- dónde va la peonza propia (nil = no hay tirada)
local runAt: Vector3? = nil
--- animales que ya han hecho su entrada con columna de luz
local entered: { [number]: boolean } = {}
--- y los que ya han aparecido con su explosión de partículas
local popped: { [number]: boolean } = {}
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
		shell = row[9],
	}
end

local function flies(animal: Types.Animal): boolean
	return Species.list[animal.species].air == true
end

--- Dónde está ahora en el suelo (el volador, su sombra).
local function placeOf(animal: Types.Animal, now: number): (number, number)
	if flies(animal) then
		return Air.at(animal.seed, animal.zone, now)
	end
	return Herding.at(animal.seed, animal.zone, now)
end

function Field.positionOf(id: number): Vector3?
	local animal = Field.animals[id]
	if not animal then
		return nil
	end
	local x, z = placeOf(animal, workspace:GetServerTimeNow())
	return Vector3.new(x, 0, z)
end

--- El volador que anda ahora por la zona, si lo hay.
function Field.flyer(zone: number): number?
	for id, animal in Field.animals do
		if animal.zone == zone and flies(animal) then
			return id
		end
	end
	return nil
end

function Field.radiusOf(id: number): number
	local animal = Field.animals[id]
	return if animal then Contact.animalRadius(animal.species, animal.size) else 0
end

--- ¿Le queda caparazón?
function Field.hasShell(id: number): boolean
	local animal = Field.animals[id]
	return animal ~= nil and Traits.of(animal.species) == "shell" and not cracked[id] and animal.shell ~= 0
end

--- Pieza de adorno soldada a un modelo ya montado (el carácter se ve sin leer).
local function attach(
	root: BasePart,
	shape: Make.Shape,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	local part = Make.part({
		name = "Trait",
		shape = shape,
		size = size,
		cframe = root.CFrame * at,
		color = color,
		material = material,
		transparency = transparency,
		shadow = false,
	})
	part.Anchored = false
	part.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = at
	weld.Parent = part
	part.Parent = root.Parent
	return part
end

local function dress(view: View, id: number)
	local root, radius, height = view.root, view.radius, view.height
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	if view.trait == "shell" and Field.hasShell(id) then
		local center = CFrame.new(0, math.min(height * 0.42, radius), 0)
		local dome = attach(root, "ball", Vector3.one * radius * 2, center, SHELL, Enum.Material.Glass, 0.62)
		local glint = attach(
			root,
			"ball",
			Vector3.one * radius * 0.35,
			center * CFrame.new(-radius * 0.45, radius * 0.6, -radius * 0.6),
			Ui.WHITE,
			Enum.Material.Neon,
			0.1
		)
		view.shell = { dome, glint }
	elseif view.trait == "boom" then
		local top = CFrame.new(0, height * 0.92, 0.3)
		attach(
			root,
			"block",
			Vector3.new(0.35, 1.5, 0.35) * view.scale,
			top * CFrame.new(0, 0.6 * view.scale, 0) * CFrame.Angles(0, 0, -0.35),
			Color3.fromRGB(45, 30, 40),
			Enum.Material.SmoothPlastic,
			0
		)
		local spark = attach(
			root,
			"ball",
			Vector3.one * 0.95 * view.scale,
			top * CFrame.new(0.28 * view.scale, 1.45 * view.scale, 0),
			Ui.YELLOW,
			Enum.Material.Neon,
			0
		)
		Ui.new("ParticleEmitter", {
			Rate = 14,
			Lifetime = NumberRange.new(0.2, 0.45),
			Speed = NumberRange.new(4, 8),
			SpreadAngle = Vector2.new(180, 180),
			LightEmission = 1,
			Size = NumberSequence.new(0.4 * view.scale, 0),
			Color = ColorSequence.new(Ui.YELLOW, Ui.RED),
			Parent = spark,
		})
		view.spark = spark
	elseif view.trait == "heavy" then
		-- losa bajo las patas: «éste pesa»
		attach(
			root,
			"cyl",
			Vector3.new(0.3, radius * 2.15, radius * 2.15),
			CFrame.new(0, 0.1, 0) * flat,
			Color3.fromRGB(72, 68, 92),
			Enum.Material.Slate,
			0.1
		)
	end
end

local function buildView(animal: Types.Animal): View
	local species = Species.list[animal.species]
	local size = Species.SIZES[animal.size]
	local scale = size.scale * Contact.ANIMAL_SCALE
	local model, root = Make.rig(species.id, AnimalArt.pieces(species, animal.mutation), scale)
	local height = AnimalArt.height(species) * scale
	local radius = Contact.animalRadius(animal.species, animal.size)
	local color = Ui.RARITY[species.rarity]
	local trait: Types.Trait? = Traits.of(animal.species)
	local gui: BillboardGui = Ui.new("BillboardGui", {
		Size = SIGN_WALK,
		StudsOffsetWorldSpace = Vector3.new(0, math.max(height, radius * 2) + 1.8, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 150,
		Adornee = root,
		Parent = model,
	})
	local special = animal.size > 1 or animal.mutation > 1 or species.rarity ~= "Common"
	local icon: TextLabel? = nil
	if trait then
		icon = Ui.text({
			Text = ICONS[trait],
			Size = UDim2.fromScale(1, 0.38),
			stroke = false,
			maxText = 40,
			Parent = gui,
		})
	end
	local title = Ui.text({
		Text = Names.pet(species.id, animal.size, animal.mutation),
		TextColor3 = Species.MUTATIONS[animal.mutation].color or color,
		Size = UDim2.fromScale(1, 0.36),
		Position = UDim2.fromScale(0, 0.38),
		maxText = 40,
		stroke = 2,
		Parent = gui,
	})
	local bar = Ui.frame({
		Size = UDim2.fromScale(0.7, 0.18),
		Position = UDim2.fromScale(0.15, 0.78),
		BackgroundColor3 = Ui.INK,
		Visible = animal.hp < animal.maxHp,
		Parent = gui,
	}, { Ui.corner(0.5), Ui.stroke(1.5) })
	local fill = Ui.frame({
		Size = UDim2.fromScale(math.max(0.03, animal.hp / animal.maxHp), 1),
		BackgroundColor3 = Ui.GREEN,
		Parent = bar,
	}, { Ui.corner(0.5) })
	model.Parent = folder
	local view: View = {
		model = model,
		root = root :: BasePart,
		gui = gui,
		title = title,
		icon = icon,
		fill = fill,
		bar = bar,
		trait = trait,
		special = special,
		epic = species.rarity ~= "Common" and species.rarity ~= "Rare",
		height = height,
		scale = scale,
		radius = radius,
		yaw = 0,
		squash = JELLY_TIME,
		amp = 0,
		lx = 0,
		lz = 1,
		limbs = nil,
		skid = 0,
		sx = 0,
		sz = 0,
		jump = 0,
		shell = {},
		spark = nil,
		jelly = false,
	}
	if Cheer.rare(animal) then
		-- columna de luz: se ve desde donde se tira
		view.beam = Make.part({
			name = "Beam",
			shape = "cyl",
			size = Vector3.new(60, 1.6, 1.6),
			cframe = CFrame.new(0, -90, 0),
			color = Species.MUTATIONS[animal.mutation].color or color,
			material = Enum.Material.Neon,
			transparency = 0.6,
			shadow = false,
			parent = model,
		})
	end
	dress(view, animal.id)
	view.aura = Specials.attach(model, view.root, {
		species = species,
		mutation = animal.mutation,
		size = animal.size,
		scale = scale,
		radius = radius,
		walks = not species.air,
	})
	if species.air then
		view.wings = Flap.of(model)
		view.shadow = Make.part({
			name = "Shadow",
			shape = "cyl",
			size = Vector3.new(0.15, radius * 1.8, radius * 1.8),
			cframe = CFrame.new(0, -90, 0),
			color = SHADE,
			transparency = 0.55,
			shadow = false,
			parent = model,
		})
	end
	if view.aura and not popped[animal.id] then
		popped[animal.id] = true
		Specials.burst(model)
	end
	if view.beam and view.aura and view.aura.star and not entered[animal.id] then
		entered[animal.id] = true
		Specials.entrance(view.beam)
	end
	return view
end

local function dropView(id: number)
	local view = views[id]
	if view then
		views[id] = nil
		Specials.detach(view.model)
		view.model:Destroy()
	end
end

--- Nombres: el del apuntado, los raros y (paseando) los más cercanos, con un tope; con
--- todos a la vez se amontonaban y no se leía ninguno. En la tirada, sólo dos.
local function paintSigns()
	local eye = runAt
	local camera = workspace.CurrentCamera.CFrame.Position
	local aim = eye or Field.positionOf(Field.focus) or camera
	type Near = { id: number, rank: number, distance: number }
	local near: { Near } = {}
	for id, view in views do
		local position = view.root.Position
		local animal = Field.animals[id]
		if animal and (not eye or position.Z > eye.Z - 6) then
			local distance = (position - aim).Magnitude
			local rank = if id == Field.focus then 0 elseif view.epic or Cheer.rare(animal) then 1 else 2
			if not eye or (rank < 2 and distance < NAMES_RUN_REACH) then
				table.insert(near, { id = id, rank = rank, distance = distance })
			end
		end
	end
	table.sort(near, function(a: Near, b: Near)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.distance < b.distance
	end)
	local named: { [number]: boolean } = {}
	for index = 1, math.min(if eye then NAMES_RUN else NAMES, #near) do
		named[near[index].id] = true
	end
	for id, view in views do
		if Field.animals[id] then
			local shown = named[id] == true
			view.title.Visible = shown
			if view.icon then
				view.icon.Visible = shown
			end
			view.gui.Enabled = shown or view.bar.Visible
			view.gui.Size = if eye then SIGN_RUN else SIGN_WALK
		end
	end
end

--- La tirada propia va por aquí (nil = ha terminado).
function Field.setRun(position: Vector3?)
	local changed = (position == nil) ~= (runAt == nil)
	runAt = position
	if changed then
		paintSigns()
	end
end

local function paintHp(id: number)
	local animal, view = Field.animals[id], views[id]
	if animal and view then
		local fraction = math.clamp(animal.hp / animal.maxHp, 0, 1)
		view.bar.Visible = fraction < 1
		view.gui.Enabled = view.gui.Enabled or view.bar.Visible
		view.fill.Size = UDim2.fromScale(math.max(0.03, fraction), 1)
		view.fill.BackgroundColor3 = Ui.RED:Lerp(Ui.GREEN, fraction)
	end
end

function Field.setFocus(id: number)
	if Field.focus ~= id then
		Field.focus = id
		Field.FocusChanged:Fire(id)
		paintSigns()
	end
end

-- ───────────────────────── Aplastamiento ─────────────────────────

local function limbsOf(view: View): { Limb }
	local limbs = view.limbs
	if limbs then
		return limbs
	end
	local made: { Limb } = {}
	for _, child in view.model:GetChildren() do
		local weld = child:FindFirstChildOfClass("Weld")
		-- las que mueve Specials (gestos y rayos) van por libre
		if
			weld
			and child:IsA("BasePart")
			and not string.find(child.Name, "^gest:")
			and not string.find(child.Name, "~b$")
		then
			local r, u, l = weld.C0.RightVector, weld.C0.UpVector, weld.C0.LookVector
			table.insert(made, {
				part = child,
				weld = weld,
				size = child.Size,
				at = weld.C0,
				right = r * r,
				up = u * u,
				look = l * l,
			})
		end
	end
	view.limbs = made
	return made
end

--- Aplasta en la dirección del golpe (k = 0 lo deja exactamente como era).
local function deform(view: View, k: number)
	local along, across = view.lx * view.lx, view.lz * view.lz
	local scale =
		Vector3.new(1 + k * (0.18 * across - 0.34 * along), 1 + k * 0.18, 1 + k * (0.18 * along - 0.34 * across))
	for _, limb in limbsOf(view) do
		limb.part.Size = limb.size * Vector3.new(limb.right:Dot(scale), limb.up:Dot(scale), limb.look:Dot(scale))
		limb.weld.C0 = limb.at.Rotation + limb.at.Position * scale
	end
end

local function squash(view: View, dx: number, dz: number, power: number)
	local local_ = CFrame.Angles(0, view.yaw, 0):VectorToObjectSpace(Vector3.new(dx, 0, dz))
	view.lx, view.lz = local_.X, local_.Z
	view.amp = power
	view.squash = 0
	view.jelly = false
end

--- ¿Tiene algo detrás que le impida seguir? (valla, muro u otro animal)
local function pinned(animal: Types.Animal, x: number, z: number, dx: number, dz: number): boolean
	local radius = Contact.animalRadius(animal.species, animal.size)
	local maxX = Contact.FENCE_X - radius - 0.7
	if (x > maxX and dx > 0) or (x < -maxX and dx < 0) or z + radius > Contact.wallFace(animal.zone) - 0.7 then
		return true
	end
	local now = workspace:GetServerTimeNow()
	for id, other in Field.animals do
		if id ~= animal.id and other.zone == animal.zone and not flies(other) then
			local ox, oz = Herding.at(other.seed, other.zone, now)
			local reach = radius + Contact.animalRadius(other.species, other.size) + 0.5
			local gx, gz = ox - x, oz - z
			if gx * gx + gz * gz < reach * reach and gx * dx + gz * dz > 0 then
				return true
			end
		end
	end
	return false
end

--- Sólo quita vida (sin golpe a la vista); negativa, la devuelve.
function Field.hurt(id: number, amount: number)
	local animal = Field.animals[id]
	if animal then
		animal.hp = math.clamp(animal.hp - amount, 0, animal.maxHp)
		paintHp(id)
	end
end

--- Un golpe visto en pantalla. (dx, dz) = hacia dónde empuja; `power` 1 = normal.
function Field.hit(id: number, amount: number, dx: number, dz: number, power: number)
	local animal = Field.animals[id]
	if not animal then
		return
	end
	Field.hurt(id, amount)
	local view = views[id]
	-- al volador no se le aplasta: lo suyo es caer (Field.knock)
	if view and not flies(animal) then
		local x, z = Herding.at(animal.seed, animal.zone, workspace:GetServerTimeNow())
		if pinned(animal, x, z, dx, dz) then
			-- estrujado: no tiene adónde ir
			power *= 1.6
			local far = Vector3.new(x + dx * view.radius, view.height * 0.45, z + dz * view.radius)
			Fx.burst(far, Ui.YELLOW, 7, 0.55)
		end
		squash(view, dx, dz, math.min(1.5, power))
	end
end

--- El derrape a la vista de un empujón que ya está en Herding: polvo, surco y
--- cuerpo echado hacia atrás.
function Field.skid(id: number, value: number)
	local animal = Field.animals[id]
	local view = views[id]
	local dx, dz, instant = Herding.unpack(value)
	local length = math.sqrt(dx * dx + dz * dz)
	-- apartarse para hacer sitio (instantáneo) o esquivar por el aire no deja surco
	if not animal or not view or instant or view.jump > 0 or length < 0.3 then
		return
	end
	local x, z = view.root.Position.X, view.root.Position.Z
	view.skid, view.sx, view.sz = 1, dx / length, dz / length
	Stage.skid(Vector3.new(x, 0, z), Vector3.new(x + dx, 0, z + dz), view.radius * 1.5)
	Fx.burst(Vector3.new(x, 0.5, z), DUST, 3, 0.6 * view.scale)
end

--- El placaje de otra peonza: se empuja (posición real) y derrapa.
function Field.push(id: number, value: number)
	local animal = Field.animals[id]
	if animal then
		Herding.push(animal.seed, animal.zone, value, workspace:GetServerTimeNow())
		Field.skid(id, value)
	end
end

--- Esquiva de un salto.
function Field.dodge(id: number)
	local view = views[id]
	if view then
		view.jump = JUMP_TIME
		Fx.burst(view.root.Position + Vector3.new(0, 0.5, 0), DUST, 8, 0.8)
	end
end

--- Se parte el caparazón: la cúpula desaparece en trozos.
function Field.crack(id: number)
	cracked[id] = true
	local view = views[id]
	if view and #view.shell > 0 then
		for _, part in view.shell do
			part.Transparency = 1
		end
		table.clear(view.shell)
		Stage.shards(view.root.Position, view.radius, SHELL, 12)
	end
end

--- Olvida un animal vencido. Devuelve su modelo, que sigue en pie.
local function forget(animal: Types.Animal): View?
	local id = animal.id
	Herding.forget(animal.seed, animal.zone)
	Field.animals[id] = nil
	Field.version += 1
	cracked[id] = nil
	if Field.focus == id then
		Field.setFocus(0)
	end
	local view = views[id]
	views[id] = nil
	if view and view.beam then
		view.beam:Destroy()
		view.beam = nil
	end
	if view and view.shadow then
		view.shadow:Destroy()
		view.shadow = nil
	end
	return view
end

--- Desaparece sin más (tiradas que se cortan).
function Field.drop(id: number)
	local animal = Field.animals[id]
	if animal then
		local view = forget(animal)
		if view then
			Specials.detach(view.model)
			view.model:Destroy()
		end
	end
end

--- Vuelve sin efectos uno que se dio por vencido antes de tiempo.
function Field.restore(animal: Types.Animal)
	if departed[animal.id] then
		return
	end
	animal.hp = math.max(1, animal.hp)
	Field.animals[animal.id] = animal
	Field.version += 1
end

--- Cae: sale despedido hacia donde lo empujaban. Devuelve dónde estaba.
function Field.knock(id: number, mine: boolean, dx: number, dz: number): Vector3?
	local animal = Field.animals[id]
	if not animal then
		return nil
	end
	local position = Field.positionOf(id) :: Vector3
	local view = forget(animal)
	if view then
		view.gui.Enabled = false
		if view.limbs then
			deform(view, 0)
		end
		local species = Species.list[animal.species]
		local up = if species.air then view.root.Position.Y else 0
		Fx.burst(
			position + Vector3.new(0, up + view.height / 2, 0),
			Ui.RARITY[species.rarity],
			if mine then 18 else 8,
			view.scale
		)
		local style = Specials.faint(view.model, position, Traits.of(animal.species) == "heavy")
		table.insert(falls, {
			id = id,
			model = view.model,
			root = view.root,
			from = view.root.CFrame,
			dx = dx,
			dz = dz,
			t = 0,
			roll = false,
			height = view.height,
			radius = view.radius,
			dust = 0,
			sinks = style == "sink",
			air = if species.air then "drop" else nil,
		})
	end
	return position
end

--- Nadie lo ha cazado: se va volando.
local function flee(id: number)
	departed[id] = true
	local animal = Field.animals[id]
	if not animal then
		return
	end
	local heading = Air.heading(animal.seed, animal.zone, workspace:GetServerTimeNow())
	local view = forget(animal)
	if view then
		Specials.detach(view.model)
		view.gui.Enabled = false
		table.insert(falls, {
			id = id,
			model = view.model,
			root = view.root,
			from = view.root.CFrame,
			dx = math.sin(heading),
			dz = math.cos(heading),
			t = 0,
			roll = false,
			height = view.height,
			radius = view.radius,
			dust = 0,
			sinks = false,
			air = "away",
		})
	end
end

--- Un grandullón no sale volando: rueda arrollando lo que pilla.
function Field.roll(id: number, dx: number, dz: number)
	for _, fall in falls do
		if fall.id == id then
			fall.roll, fall.dx, fall.dz, fall.t = true, dx, dz, 0
		end
	end
end

local function stepFalls(dt: number)
	for index = #falls, 1, -1 do
		local fall = falls[index]
		fall.t += dt
		local duration = if fall.air == "away"
			then AWAY_TIME
			elseif fall.air then DROP_TIME
			elseif fall.roll then ROLL_TIME
			else FALL_TIME
		local t = math.min(1, fall.t / duration)
		local from = fall.from
		if fall.air == "away" then
			fall.root.CFrame = from + Vector3.new(fall.dx * 70 * t, 45 * t * t, fall.dz * 70 * t)
		elseif fall.air then
			-- a plomo, dando vueltas, y aplastado contra el suelo
			local down = math.min(1, t * 2.2)
			local y = math.max(0.1, from.Y * (1 - down * down))
			fall.root.CFrame = CFrame.new(from.X, y, from.Z) * from.Rotation * CFrame.Angles(0, t * 9, down * 0.4)
			if down >= 1 and fall.dust <= 0 then
				fall.dust = 1
				local at = Vector3.new(from.X, 0.5, from.Z)
				Fx.burst(at, DUST, 30, 2)
				Stage.ring(at, 2, 20, Ui.WHITE, 0.4)
			end
		elseif fall.roll then
			local distance = Config.Traits.heavyRoll * (1 - (1 - t) ^ 2)
			local half = fall.height / 2
			local axis = Vector3.yAxis:Cross(Vector3.new(fall.dx, 0, fall.dz))
			local x =
				math.clamp(from.X + fall.dx * distance, -Contact.FENCE_X + fall.radius, Contact.FENCE_X - fall.radius)
			local z = from.Z + fall.dz * distance
			fall.root.CFrame = CFrame.new(x, half, z)
				* CFrame.fromAxisAngle(axis, distance / math.max(1.5, half))
				* CFrame.new(0, -half, 0)
				* from.Rotation
			fall.dust -= dt
			if fall.dust <= 0 then
				fall.dust = 0.07
				Fx.burst(Vector3.new(x, 0.5, z), DUST, 5, 1.1)
			end
		elseif fall.sinks then
			fall.root.CFrame = (from - Vector3.new(0, fall.height * 0.8 * t, 0)) * CFrame.Angles(0, t * 4, 0)
		else
			local y = 26 * t - 24 * t * t
			fall.root.CFrame = (from + Vector3.new(fall.dx * 16 * t, y, fall.dz * 16 * t))
				* CFrame.Angles(t * 7, t * 16, 0)
		end
		if t >= 1 then
			fall.model:Destroy()
			table.remove(falls, index)
		end
	end
end

--- Lo que hay por delante en un punto de la pantalla (un animal propio del corral): a
--- qué distancia. Si está más cerca que el del campo, el toque no apunta.
Field.cover = function(_point: Vector2): number?
	return nil
end

--- Animal bajo un punto de la pantalla (contra esferas: no gasta física) y distancia.
function Field.pick(point: Vector2): (number?, number)
	local ray = workspace.CurrentCamera:ScreenPointToRay(point.X, point.Y)
	local best: number? = nil
	local bestDistance = math.huge
	for id, view in views do
		-- al volador no se le apunta desde el suelo
		if view.wings then
			continue
		end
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
	return best, bestDistance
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
	paintSigns()
end

local function step(dt: number)
	local now = workspace:GetServerTimeNow()
	local calm = Fx.isCalm()
	table.clear(roots)
	table.clear(frames)
	for id, view in views do
		local animal = Field.animals[id]
		local wings = view.wings
		if animal and wings then
			-- vuela: da vueltas a la altura del salto, sobre su sombra
			local x, z = Air.at(animal.seed, animal.zone, now)
			local y = Config.Air.height - view.height / 2 + math.sin(now * 3 + animal.seed) * 0.7
			view.yaw = Air.heading(animal.seed, animal.zone, now) + math.pi
			Flap.step(wings, now * 11 + animal.seed, if calm then 0.3 else 0.55)
			table.insert(roots, view.root)
			table.insert(frames, CFrame.new(x, y, z) * CFrame.Angles(0, view.yaw, 0))
			if view.shadow then
				table.insert(roots, view.shadow)
				table.insert(frames, CFrame.new(x, 0.2, z) * CFrame.Angles(0, 0, math.pi / 2))
			end
		elseif animal then
			local x, z = Herding.at(animal.seed, animal.zone, now)
			local yaw = Herding.heading(animal.seed, now) + math.pi
			local y = 0.1
			local trait = view.trait
			local seed = animal.seed
			-- cada carácter anda a su manera
			if view.skid <= 0 and view.amp <= 0 then
				if trait == "bouncy" then
					y += math.abs(math.sin(now * 4 + seed)) * 1.5 * view.scale
				elseif trait == "heavy" then
					y += math.abs(math.sin(now * 2.4 + seed)) * 0.12
				elseif trait == "dodge" and (now + seed) % 2.2 < 0.55 then
					y += math.abs(math.sin((now + seed) % 2.2 / 0.55 * math.pi * 2)) * 0.9
				else
					y += math.abs(math.sin(now * 5 + seed)) * 0.45 * view.scale
				end
			end
			if view.jump > 0 then
				view.jump = math.max(0, view.jump - dt)
				local u = 1 - view.jump / JUMP_TIME
				y += 32 * u * (1 - u)
				yaw += u * math.pi * 2
			end
			view.yaw = yaw
			-- los especiales completos, además, se mueven a su manera
			local aura = view.aura
			local lurch = 0
			if aura and aura.full and aura.mutation > 1 and view.skid <= 0 and not calm then
				local move = Aura.KINDS[aura.mutation].move
				if move == "jerk" then
					-- da tirones
					if (now + seed) % 1.3 < 0.12 then
						lurch = 0.4 * view.scale
						yaw += 0.18
					end
				elseif move == "jelly" and view.amp <= 0 and (now + seed) % 1.7 < dt then
					-- bota como gelatina
					view.amp, view.squash, view.jelly = 0.6, 0, true
					view.lx, view.lz = 0.71, 0.71
				end
			end
			if view.amp > 0 then
				local bouncy = trait == "bouncy" or view.jelly
				local time = if bouncy then JELLY_TIME else SQUASH_TIME
				view.squash += dt
				local u = view.squash / time
				if u >= 1 then
					view.amp = 0
					deform(view, 0)
				else
					local waves = if bouncy then 5 else 3
					deform(view, view.amp * (1 - u) ^ 2 * math.cos(u * math.pi * waves))
				end
			end
			local frame = CFrame.new(x + lurch, y, z)
			if view.skid > 0 then
				view.skid = math.max(0, view.skid - dt * 3.4)
				-- echado hacia atrás mientras las patas resbalan
				frame *= CFrame.fromAxisAngle(Vector3.yAxis:Cross(Vector3.new(-view.sx, 0, -view.sz)), view.skid * 0.32)
			end
			frame *= CFrame.Angles(0, yaw, 0)
			if trait == "heavy" then
				frame *= CFrame.Angles(0, 0, math.sin(now * 2.4 + seed) * 0.05)
			end
			if view.spark then
				view.spark.Color = if (now * 7 + seed) % 2 < 1 then Ui.YELLOW else Ui.ORANGE
			end
			if view.beam then
				table.insert(roots, view.beam)
				table.insert(frames, CFrame.new(x, 30, z) * CFrame.Angles(0, 0, math.pi / 2))
			end
			table.insert(roots, view.root)
			table.insert(frames, frame)
		end
	end
	Make.move(roots, frames)
	stepFalls(dt)
	local focus = Field.focus
	local animal = if focus > 0 then Field.animals[focus] else nil
	if animal then
		local x, z = Herding.at(animal.seed, animal.zone, now)
		local size = Field.radiusOf(focus) * 2 + 3 + math.sin(now * 6) * 0.5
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
		table.clear(cracked)
		table.clear(entered)
		table.clear(popped)
		table.clear(departed)
		for _, row in rows do
			Field.animals[row[1]] = toAnimal(row)
		end
		Field.version += 1
	end)
	Net.on("Gone", flee)
	Net.on("Spawn", function(row: { number })
		Field.animals[row[1]] = toAnimal(row)
		Field.version += 1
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
			local point = Vector2.new(input.Position.X, input.Position.Y)
			local id, along = Field.pick(point)
			local cover = Field.cover(point)
			if id and (not cover or along < cover) then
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
