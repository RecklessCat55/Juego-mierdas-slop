--!strict
--[[
	Lo que hace único a cada animal especial: la ola del arcoíris, el brillo del
	dorado, los rayos, los gestos de los secretos, los aros, las caídas y sus
	sonidos. Todo en el cliente y en UN solo bucle: quien pinta un animal llama a
	`attach` y, antes de soltar el modelo, a `detach` (o a `faint` si cae). No hay
	bucles ni conexiones por animal. Las cuentas están en Util/Aura.

	Con efecto completo, los 12 más cercanos; el resto conserva cuerpo y color.
	«Menos efectos» (gama baja): sin partículas ni luces. «Menos movimiento»: el
	color cambia muy despacio y nada parpadea.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnimalArt = require(Shared.Art.AnimalArt)
local Aura = require(Shared.Util.Aura)
local Config = require(Shared.Config)
local Make = require(Shared.Kit.Make)
local Species = require(Shared.Species)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

--- Una pieza que se anima, con cómo era.
type Tracked = {
	part: BasePart,
	weld: Weld,
	at: CFrame,
	color: Color3,
	transparency: number,
	h: number,
	s: number,
	v: number,
	--- 0 = morro, 1 = cola
	u: number,
}

export type Handle = {
	model: Model,
	root: BasePart,
	mutation: number,
	size: number,
	--- legendario o secreto: aro y, si toca, luz
	star: boolean,
	color: Color3,
	scale: number,
	height: number,
	radius: number,
	seed: number,
	--- anda por el campo (en el corral no tiembla el suelo)
	walks: boolean,
	wave: { Tracked },
	glint: { Tracked },
	blink: { Tracked },
	bolt: { Tracked },
	veil: { Tracked },
	gest: { [string]: { Tracked } },
	--- aro de legendarios y secretos: quien mueve el animal mueve su raíz
	ring: BasePart?,
	full: boolean,
	lit: boolean,
	emitters: { Instance },
	light: Instance?,
	trailAt: number,
	stepAt: number,
	sounded: number,
	rank: Aura.Candidate,
}

export type Info = {
	species: Species.Species,
	mutation: number,
	size: number,
	--- escala con la que se ha montado el modelo
	scale: number,
	radius: number,
	walks: boolean,
}

type Window = { view: ViewportFrame, wave: { Tracked }, seen: boolean }
type Bit = {
	part: Part,
	x: number,
	y: number,
	z: number,
	vx: number,
	vy: number,
	vz: number,
	fall: number,
	floor: number,
	turn: CFrame,
	spin: number,
	transparency: number,
	t: number,
	life: number,
}
type Fade = { model: Model, parts: { BasePart }, from: { number }, t: number, life: number }
type Entrance = { beam: BasePart, t: number }

local Specials = {}

local BITS = 150
local ENTRANCE_TIME = 1.5
local WHITE, DARK = Color3.new(1, 1, 1), Color3.fromHex("14101F")
local DUST = Color3.fromRGB(215, 196, 165)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local RAINBOW = { "FF3B3B", "FF9A2E", "FFE13B", "4DDB5A", "35C8FF", "5A6BFF", "C44BFF" }
local SWEETS = { "FF4FA8", "FFFFFF", "7CE8FF", "FFE13B", "8CF27A" }
--- cuerpos que no se velan ni se apagan: los ojos y las estrellas siguen ahí
local CALM_GESTURE = 0.2

local handles: { [Model]: Handle } = {}
local owners: { [Aura.Candidate]: Handle } = {}
local queue: { Aura.Candidate } = {}
local windows: { Window } = {}
local bits: { Bit } = {}
local spare: { Bit } = {}
local fades: { Fade } = {}
local entrances: { Entrance } = {}
local folder: Folder
local moved: { BasePart } = {}
local places: { CFrame } = {}
local acc = 0
local lastSound, lastStrike, lastArc, lastShake = -math.huge, -math.huge, -math.huge, -math.huge

local function low(): boolean
	local settings = Store.get("settings")
	return settings ~= nil and settings.low == true
end

local function between(a: number, b: number): number
	return a + math.random() * (b - a)
end

--- Un sonido especial, como mucho uno cada pocos segundos entre todos.
local function sound(def: Aura.Sound, idle: boolean)
	local now = os.clock()
	if not Aura.maySound(now, lastSound, idle) then
		return
	end
	lastSound = now
	Sfx.play(def.name, def.pitch, def.volume)
	local echo = def.echo
	if echo then
		task.delay(0.18, function()
			Sfx.play(def.name, def.pitch * echo, def.volume)
		end)
	end
end

-- ───────────────────────── Trocitos sueltos ─────────────────────────

--- Un trocito del fondo común (moneda, escarcha, esquirla, caramelo, humo…). Se
--- recicla: al acabar sale del mundo.
local function bit(props: {
	at: Vector3,
	size: Vector3,
	color: Color3,
	life: number,
	velocity: Vector3?,
	fall: number?,
	floor: number?,
	turn: CFrame?,
	spin: number?,
	shape: Make.Shape?,
	material: Enum.Material?,
	transparency: number?,
	delay: number?,
})
	local found = table.remove(spare)
	if not found then
		if #bits >= BITS then
			return
		end
		found = {
			part = Make.part({
				name = "Bit",
				size = Vector3.one,
				cframe = CFrame.identity,
				color = WHITE,
				shadow = false,
			}),
			x = 0,
			y = 0,
			z = 0,
			vx = 0,
			vy = 0,
			vz = 0,
			fall = 0,
			floor = 0,
			turn = CFrame.identity,
			spin = 0,
			transparency = 0,
			t = 0,
			life = 1,
		}
	end
	local item = found :: Bit
	local part = item.part
	part.Shape = if props.shape == "ball"
		then Enum.PartType.Ball
		elseif props.shape == "cyl" then Enum.PartType.Cylinder
		elseif props.shape == "wedge" then Enum.PartType.Wedge
		else Enum.PartType.Block
	part.Size = props.size
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	local velocity = props.velocity or Vector3.zero
	item.x, item.y, item.z = props.at.X, props.at.Y, props.at.Z
	item.vx, item.vy, item.vz = velocity.X, velocity.Y, velocity.Z
	item.fall, item.floor = props.fall or 0, props.floor or 0.15
	item.turn, item.spin = props.turn or CFrame.identity, props.spin or 0
	item.transparency = props.transparency or 0
	item.t, item.life = -(props.delay or 0), props.life
	part.Transparency = if item.t < 0 then 1 else item.transparency
	part.CFrame = CFrame.new(props.at) * item.turn
	part.Parent = folder
	table.insert(bits, item)
end

local function stepBits(dt: number)
	table.clear(moved)
	table.clear(places)
	for index = #bits, 1, -1 do
		local item = bits[index]
		item.t += dt
		if item.t >= item.life then
			item.part.Parent = nil
			table.remove(bits, index)
			table.insert(spare, item)
		elseif item.t >= 0 then
			local faded = math.max(0, (item.t / item.life - 0.65) / 0.35)
			item.part.Transparency = item.transparency + (1 - item.transparency) * faded
			if item.fall ~= 0 or item.vy ~= 0 or item.vx ~= 0 or item.vz ~= 0 then
				item.vy -= item.fall * dt
				item.x += item.vx * dt
				item.y += item.vy * dt
				item.z += item.vz * dt
				if item.y <= item.floor and item.vy < 0 then
					item.y, item.vx, item.vy, item.vz, item.fall, item.spin = item.floor, 0, 0, 0, 0, 0
				end
				table.insert(moved, item.part)
				table.insert(
					places,
					CFrame.new(item.x, item.y, item.z) * CFrame.Angles(item.spin * item.t, 0, 0) * item.turn
				)
			end
		end
	end
	Make.move(moved, places)
end

local FLAT = CFrame.Angles(0, 0, math.pi / 2)

--- Lo que va dejando en el suelo mientras anda.
local function trail(handle: Handle, now: number)
	local name = if handle.mutation > 1 then Aura.KINDS[handle.mutation].trail else ""
	local every = if name == "coins" then 0.55 elseif name == "frost" then 0.45 elseif name == "sprinkles" then 0.3 else 0
	if every == 0 or not handle.walks or now - handle.trailAt < every then
		return
	end
	handle.trailAt = now
	local scale, spread = handle.scale, handle.radius * 0.8
	local at = handle.root.Position
	local where = Vector3.new(at.X + between(-spread, spread), 0.12, at.Z + between(-spread, spread))
	if name == "coins" then
		bit({
			at = where + Vector3.yAxis * 0.1,
			size = Vector3.new(0.18, 0.75, 0.75) * scale,
			color = Color3.fromHex("FFD23B"),
			material = Enum.Material.Foil,
			shape = "cyl",
			turn = FLAT,
			life = 1.4,
		})
	elseif name == "frost" then
		bit({
			at = where,
			size = Vector3.new(0.08, 2.2, 2.2) * scale * between(0.7, 1.2),
			color = Color3.fromHex("DFF6FF"),
			material = Enum.Material.Ice,
			shape = "cyl",
			turn = FLAT,
			transparency = 0.35,
			life = 1.8,
		})
	else
		bit({
			at = where,
			size = Vector3.new(0.7, 0.18, 0.18) * scale,
			color = Color3.fromHex(SWEETS[math.random(#SWEETS)]),
			turn = CFrame.Angles(0, between(0, math.pi), 0),
			life = 1.4,
		})
	end
end

--- Un abanico de trocitos que salen disparados.
local function scatter(
	at: Vector3,
	count: number,
	colors: { string },
	size: number,
	shape: Make.Shape,
	material: Enum.Material,
	transparency: number
)
	for i = 1, count do
		local angle = i / count * math.pi * 2 + math.random()
		local out = between(5, 16)
		bit({
			at = at,
			size = Vector3.one * size * between(0.7, 1.3),
			color = Color3.fromHex(colors[(i - 1) % #colors + 1]),
			shape = shape,
			material = material,
			transparency = transparency,
			velocity = Vector3.new(math.sin(angle) * out, between(16, 36), math.cos(angle) * out),
			fall = 80,
			floor = size * 0.4,
			spin = between(-9, 9),
			life = between(0.9, 1.4),
		})
	end
end

--- El rayo del cielo. Con «menos movimiento», uno tenue que se apaga sin destellar.
local function strike(at: Vector3, calm: boolean)
	local now = os.clock()
	if now - lastStrike < Aura.STRIKE_GAP then
		return
	end
	lastStrike = now
	local from = at + Vector3.new(0, 2, 0)
	for i = 1, 6 do
		local to = at
			+ Vector3.new(if i == 6 then 0 else between(-3, 3), i * 9, if i == 6 then 0 else between(-1.5, 1.5))
		bit({
			at = (from + to) / 2,
			size = Vector3.new(0.9, 0.9, (to - from).Magnitude),
			turn = CFrame.lookAt(Vector3.zero, to - from),
			color = Color3.fromHex("FFF7A0"),
			material = Enum.Material.Neon,
			transparency = if calm then 0.6 else 0,
			life = if calm then 0.8 else 0.3,
		})
		from = to
	end
end

--- Un arcoíris que cruza el campo, de un lado a otro.
local function arc(at: Vector3)
	local now = os.clock()
	if now - lastArc < 2 then
		return
	end
	lastArc = now
	local half, segments = Config.World.laneWidth / 2, 11
	for band, hex in RAINBOW do
		local radius = half - (band - 1) * 1.1
		for i = 1, segments do
			local a = math.pi * (1 - (i - 1) / segments)
			local b = math.pi * (1 - i / segments)
			local from = Vector3.new(math.cos(a) * radius, math.sin(a) * radius * 0.6, at.Z)
			local to = Vector3.new(math.cos(b) * radius, math.sin(b) * radius * 0.6, at.Z)
			bit({
				at = (from + to) / 2,
				size = Vector3.new(0.5, 1.05, (to - from).Magnitude + 0.3),
				turn = CFrame.lookAt(Vector3.zero, to - from),
				color = Color3.fromHex(hex),
				material = Enum.Material.Neon,
				transparency = 0.35,
				life = 1.6,
				delay = i * 0.04,
			})
		end
	end
end

-- ───────────────────────── Piezas animadas ─────────────────────────

local function tracked(part: BasePart, weld: Weld): Tracked
	local h, s, v = part.Color:ToHSV()
	return {
		part = part,
		weld = weld,
		at = weld.C0,
		color = part.Color,
		transparency = part.Transparency,
		h = h,
		s = s,
		v = v,
		u = 0,
	}
end

--- Reparte las piezas de un modelo según lo que dice su nombre (ver Art/AnimalArt).
local function sortParts(handle: Handle)
	local all: { Tracked } = {}
	local first: number, last: number = math.huge, -math.huge
	for _, child in handle.model:GetChildren() do
		local weld = child:FindFirstChildOfClass("Weld")
		if not weld or not child:IsA("BasePart") then
			continue
		end
		local z = weld.C0.Position.Z
		first = math.min(first, z)
		last = math.max(last, z)
		local name = child.Name
		local gesture = string.match(name, "^gest:(%w+)")
		local suffix = string.match(name, "~(%a)$")
		if not gesture and not suffix then
			continue
		end
		local entry = tracked(child, weld)
		table.insert(all, entry)
		if gesture then
			local group = handle.gest[gesture]
			if not group then
				group = {}
				handle.gest[gesture] = group
			end
			table.insert(group, entry)
		end
		if suffix == "w" then
			table.insert(handle.wave, entry)
		elseif suffix == "g" then
			table.insert(handle.glint, entry)
		elseif suffix == "k" then
			table.insert(handle.blink, entry)
		elseif suffix == "b" then
			table.insert(handle.bolt, entry)
		elseif suffix == "v" then
			table.insert(handle.veil, entry)
		end
	end
	for _, entry in all do
		entry.u = (entry.at.Position.Z - first) / math.max(0.1, last - first)
	end
end

--- Deja el animal como se montó.
local function rest(handle: Handle)
	for _, list in { handle.wave, handle.glint, handle.blink, handle.bolt, handle.veil } do
		for _, entry in list do
			entry.part.Color = entry.color
			entry.part.Transparency = entry.transparency
			entry.weld.C0 = entry.at
		end
	end
	for _, group in handle.gest do
		for _, entry in group do
			entry.weld.C0 = entry.at
		end
	end
end

local function colors(list: { string }): ColorSequence
	local points: { ColorSequenceKeypoint } = {}
	for index, hex in list do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#list - 1), Color3.fromHex(hex)))
	end
	return ColorSequence.new(points)
end

local function anchor(handle: Handle, at: Vector3): Attachment
	local point = Instance.new("Attachment")
	point.Name = "Aura"
	point.Position = at
	point.Parent = handle.root
	table.insert(handle.emitters, point)
	return point
end

--- Las partículas de su mutación (sólo con efecto completo y sin «menos efectos»).
local function emit(handle: Handle)
	if handle.mutation <= 1 then
		return
	end
	local name = Aura.KINDS[handle.mutation].trail
	local s, high, long = handle.scale, handle.height, handle.radius
	local function emitter(at: Vector3, props: { [string]: any })
		props.Name = "Aura"
		props.Parent = anchor(handle, at)
		-- con «menos movimiento», la mitad
		if Fx.isCalm() then
			props.Rate *= 0.5
		end
		Ui.new("ParticleEmitter", props)
	end
	local function twinkle(rate: number, size: number, color: ColorSequence)
		emitter(Vector3.new(0, high * 0.6, 0), {
			Texture = SPARKLES,
			Rate = rate,
			Lifetime = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(180, 180),
			LightEmission = 0.8,
			Size = NumberSequence.new(size * s, 0),
			Color = color,
		})
	end
	if name == "coins" then
		twinkle(4, 0.8, ColorSequence.new(Color3.fromHex("FFE66B")))
	elseif name == "frost" then
		emitter(Vector3.new(0, high * 0.45, -long - 0.8), {
			Texture = SMOKE,
			Rate = 4,
			Lifetime = NumberRange.new(0.8, 1.3),
			Speed = NumberRange.new(2, 4),
			SpreadAngle = Vector2.new(18, 18),
			EmissionDirection = Enum.NormalId.Front,
			Size = NumberSequence.new(0.6 * s, 2 * s),
			Transparency = NumberSequence.new(0.45, 1),
			Color = ColorSequence.new(Color3.fromHex("EAFBFF")),
		})
	elseif name == "sparks" then
		twinkle(6, 0.6, ColorSequence.new(Color3.fromHex("FFF04C"), WHITE))
	elseif name == "sprinkles" then
		twinkle(4, 0.5, ColorSequence.new(WHITE, Color3.fromHex("FFB8DC")))
	elseif name == "spectrum" then
		emitter(Vector3.new(0, high * 0.45, long), {
			Texture = SPARKLES,
			Rate = 16,
			Lifetime = NumberRange.new(0.9, 1.1),
			Speed = NumberRange.new(0, 0.6),
			SpreadAngle = Vector2.new(30, 30),
			LightEmission = 0.6,
			Size = NumberSequence.new(1.3 * s, 0.4 * s),
			Transparency = NumberSequence.new(0.15, 1),
			Color = colors(RAINBOW),
		})
	elseif name == "smoke" then
		emitter(Vector3.new(0, high * 0.35, 0), {
			Texture = SMOKE,
			Rate = 7,
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(1, 2.5),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0, 3, 0),
			LightInfluence = 0,
			Size = NumberSequence.new(1.2 * s, 2.6 * s),
			Transparency = NumberSequence.new(0.35, 1),
			Color = ColorSequence.new(Color3.fromHex("3A2160"), Color3.fromHex("0D0817")),
		})
	end
end

--- Enciende o apaga lo que sólo llevan los que se ven completos.
local function dress(handle: Handle, full: boolean, lit: boolean)
	local wanted = full and not low()
	if handle.full ~= full then
		handle.full = full
		if not full then
			rest(handle)
		end
	end
	if wanted and #handle.emitters == 0 then
		emit(handle)
	elseif not wanted then
		for _, item in handle.emitters do
			item:Destroy()
		end
		table.clear(handle.emitters)
	end
	local light = lit and not low()
	handle.lit = light
	if light and not handle.light then
		local point = Instance.new("Attachment")
		point.Name = "AuraLight"
		point.Position = Vector3.new(0, handle.height * 0.8, 0)
		Ui.new("PointLight", {
			Color = handle.color,
			Range = 9 + handle.radius * 2,
			Brightness = 1.4,
			Parent = point,
		})
		point.Parent = handle.root
		handle.light = point
	elseif not light and handle.light then
		handle.light:Destroy()
		handle.light = nil
	end
end

--- Aro en el suelo: uno los legendarios, dos (con picos) los secretos.
local function ringOf(handle: Handle, secret: boolean): BasePart
	local pieces: { Make.Piece } = {}
	local function circle(radius: number, count: number, wide: number, turn: number)
		for i = 1, count do
			local a = (i + turn) / count * math.pi * 2
			table.insert(pieces, {
				z = Vector3.new(math.pi * 2 * radius / count * 0.78, 0.14, wide),
				p = Vector3.new(math.sin(a) * radius, 0, math.cos(a) * radius),
				r = Vector3.new(0, math.deg(a), 0),
				c = handle.color,
				m = Enum.Material.Neon,
				shadow = false,
			})
		end
	end
	local radius = handle.radius + 0.5
	circle(radius, 16, 0.4, 0)
	if secret then
		circle(radius + 0.85, 10, 0.4, 0.5)
	end
	local ring, root = Make.rig("Aro", pieces)
	ring.Parent = handle.model
	return root
end

--- Empieza a cuidar un animal especial (nil si no tiene nada de especial).
function Specials.attach(model: Model, root: BasePart, info: Info): Handle?
	local rarity = info.species.rarity
	local star = rarity == "Legendary" or rarity == "Secret"
	if info.mutation <= 1 and not star and info.size < 3 then
		return nil
	end
	local color = if rarity == "Secret" then Ui.PINK elseif star then Ui.RARITY[rarity] else WHITE
	local rank: Aura.Candidate = { distance = 0, star = star, full = false, lit = false }
	local handle: Handle = {
		model = model,
		root = root,
		mutation = info.mutation,
		size = info.size,
		star = star,
		color = if star then color else Species.MUTATIONS[info.mutation].color or WHITE,
		scale = info.scale,
		height = AnimalArt.height(info.species) * info.scale,
		radius = info.radius,
		seed = math.random() * 10,
		walks = info.walks,
		wave = {},
		glint = {},
		blink = {},
		bolt = {},
		veil = {},
		gest = {},
		ring = nil,
		full = false,
		lit = false,
		emitters = {},
		light = nil,
		trailAt = 0,
		stepAt = 0,
		sounded = -math.huge,
		rank = rank,
	}
	sortParts(handle)
	if star then
		handle.color = color
		local ring = ringOf(handle, rarity == "Secret")
		ring.CFrame = CFrame.new(root.Position.X, root.Position.Y + 0.1, root.Position.Z)
		handle.ring = ring
	end
	handles[model] = handle
	owners[rank] = handle
	table.insert(queue, rank)
	return handle
end

--- Antes de soltar un modelo: no queda nada suyo vivo.
function Specials.detach(model: Model)
	local handle = handles[model]
	if not handle then
		return
	end
	handles[model] = nil
	owners[handle.rank] = nil
	local index = table.find(queue, handle.rank)
	if index then
		table.remove(queue, index)
	end
	dress(handle, false, false)
	local ring = handle.ring
	if ring and ring.Parent then
		ring.Parent:Destroy()
		handle.ring = nil
	end
end

--- El animal cae: su manera de caer y su sonido. Devuelve qué hacer con el modelo:
--- "fly" (sale despedido, como siempre), "hide" (se ha hecho añicos) o "sink" (se
--- deshace donde estaba). `rolls`: es un grandullón y rueda, así que se ve entero.
function Specials.faint(model: Model, position: Vector3, rolls: boolean): string
	local handle = handles[model]
	if not handle then
		return "fly"
	end
	local mutation, height, scale = handle.mutation, handle.height, handle.scale
	Specials.detach(model)
	if mutation <= 1 then
		return "fly"
	end
	local kind = Aura.KINDS[mutation]
	sound(kind.sound, false)
	local quiet, calm = low(), Fx.isCalm()
	local center = position + Vector3.new(0, height * 0.55, 0)
	local style = "fly"
	if kind.fall == "fountain" then
		if not quiet then
			for i = 1, 16 do
				local a = i / 16 * math.pi * 2
				bit({
					at = center,
					size = Vector3.new(0.22, 1, 1) * scale,
					color = Color3.fromHex("FFD23B"),
					material = Enum.Material.Foil,
					shape = "cyl",
					velocity = Vector3.new(math.sin(a) * between(3, 9), between(24, 40), math.cos(a) * between(3, 9)),
					fall = 75,
					spin = between(6, 12),
					life = between(1.1, 1.6),
				})
			end
		end
	elseif kind.fall == "shatter" then
		if not rolls then
			style = "hide"
		end
		if not quiet then
			scatter(center, 18, { "BDEBFF", "E8FBFF", "5BB8EE" }, 0.9 * scale, "wedge", Enum.Material.Glass, 0.15)
		end
	elseif kind.fall == "strike" then
		if not quiet then
			strike(position, calm)
			scatter(center, 8, { "FFF04C", "FFFFFF" }, 0.35 * scale, "block", Enum.Material.Neon, 0)
		end
	elseif kind.fall == "candies" then
		if not rolls then
			style = "hide"
		end
		if not quiet then
			scatter(center, 20, SWEETS, 0.85 * scale, "ball", Enum.Material.SmoothPlastic, 0)
		end
	elseif kind.fall == "arc" then
		if not quiet then
			arc(position)
		end
	elseif kind.fall == "sink" then
		if not rolls then
			style = "sink"
			local parts: { BasePart } = {}
			local from: { number } = {}
			for _, child in model:GetChildren() do
				if child:IsA("BasePart") then
					table.insert(parts, child)
					table.insert(from, child.Transparency)
				end
			end
			table.insert(fades, { model = model, parts = parts, from = from, t = 0, life = 0.85 })
		end
		if not quiet then
			-- humo que sube y vuelve al suelo
			for i = 1, 12 do
				local a = i / 12 * math.pi * 2
				bit({
					at = center,
					size = Vector3.one * between(1.4, 2.4) * scale,
					color = Color3.fromHex(if i % 3 == 0 then "6B2FA8" else "1A1030"),
					shape = "ball",
					transparency = 0.35,
					velocity = Vector3.new(math.sin(a) * between(2, 6), between(8, 18), math.cos(a) * between(2, 6)),
					fall = 32,
					floor = 0.6,
					life = between(1.1, 1.5),
				})
			end
		end
	end
	if style == "hide" then
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") then
				child.Transparency = 1
			end
		end
	end
	return style
end

--- Entrada con columna de luz: nace gorda y brillante y se queda en la de siempre.
function Specials.entrance(beam: BasePart)
	if not Fx.isCalm() then
		table.insert(entrances, { beam = beam, t = 0 })
	end
end

--- Miniatura de ventana: ni partículas ni neón brillante; el arcoíris cambia de color
--- sólo mientras se ve.
function Specials.preview(options: Preview.Options, species: Species.Species, mutation: number): ViewportFrame
	local view = Preview.new(AnimalArt.pieces(species, mutation), options)
	if mutation <= 1 then
		return view
	end
	local wave: { Tracked } = {}
	local model = view:FindFirstChildOfClass("Model")
	if model then
		local first: number, last: number = math.huge, -math.huge
		for _, child in model:GetChildren() do
			if not child:IsA("BasePart") then
				continue
			end
			if child.Material == Enum.Material.Neon then
				child.Material = Enum.Material.SmoothPlastic
			end
			first = math.min(first, child.Position.Z)
			last = math.max(last, child.Position.Z)
			if string.find(child.Name, "~w$") then
				local h, s, v = child.Color:ToHSV()
				table.insert(wave, {
					part = child,
					weld = nil :: any,
					at = child.CFrame,
					color = child.Color,
					transparency = child.Transparency,
					h = h,
					s = s,
					v = v,
					u = 0,
				})
			end
		end
		for _, entry in wave do
			entry.u = (entry.at.Position.Z - first) / math.max(0.1, last - first)
		end
	end
	if #wave > 0 then
		table.insert(windows, { view = view, wave = wave, seen = false })
	end
	return view
end

--- ¿Se ve ahora mismo esta miniatura? (ventana abierta y dentro de la lista)
local function shown(view: GuiObject): boolean
	local top, bottom = view.AbsolutePosition.Y, view.AbsolutePosition.Y + view.AbsoluteSize.Y
	local node: Instance? = view
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
			if node:IsA("ScrollingFrame") then
				local y = node.AbsolutePosition.Y
				if bottom < y or top > y + node.AbsoluteSize.Y then
					return false
				end
			end
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

local function paintWave(wave: { Tracked }, now: number, calm: boolean)
	for _, entry in wave do
		entry.part.Color = Color3.fromHSV(Aura.hue(now, entry.u, calm), entry.s, entry.v)
	end
end

--- Lo que cambia de color o de sitio 10 veces por segundo.
local function animate(handle: Handle, now: number, calm: boolean)
	local seed = handle.seed
	paintWave(handle.wave, now, calm)
	if #handle.glint > 0 then
		-- un brillo lo recorre cada 3 s
		local sweep = if calm then -1 else (now + seed) % 3 / 0.6
		for _, entry in handle.glint do
			local near = math.abs(entry.u - sweep) < 0.2
			entry.part.Color = if near then entry.color:Lerp(WHITE, 0.75) else entry.color
		end
	end
	if #handle.blink > 0 then
		-- todos a la vez: con varios en pantalla tampoco hay más de 3 destellos por segundo
		local on = Aura.blink(now, calm)
		for _, entry in handle.blink do
			entry.part.Color = if on then entry.color else entry.color:Lerp(DARK, 0.35)
		end
	end
	if #handle.bolt > 0 then
		local on = Aura.bolt(now, calm)
		for _, entry in handle.bolt do
			if on and entry.part.Transparency > 0.5 and not calm then
				entry.weld.C0 = entry.at + Vector3.new(between(-0.2, 0.2), between(-0.2, 0.2), 0) * handle.scale
			end
			entry.part.Transparency = if on then 0 else 1
		end
	end
	if #handle.veil > 0 then
		-- a ratos se vuelve medio transparente
		local phase = (now + seed) % 5
		local veil = if calm or phase > 1.8 then 0 else math.sin(phase / 1.8 * math.pi) * 0.5
		for _, entry in handle.veil do
			entry.part.Transparency = entry.transparency + (1 - entry.transparency) * veil
		end
	end
end

--- Gira (y sube o baja) un grupo alrededor del eje vertical de `pivot`.
local function spin(group: { Tracked }, pivot: Vector3, angle: number, lift: number)
	local turn = CFrame.new(pivot + Vector3.new(0, lift, 0)) * CFrame.Angles(0, angle, 0) * CFrame.new(-pivot)
	for _, entry in group do
		entry.weld.C0 = turn * entry.at
	end
end

local function biggest(group: { Tracked }): Vector3
	local best, at = -1, Vector3.zero
	for _, entry in group do
		local size = entry.part.Size
		local volume = size.X * size.Y * size.Z
		if volume > best then
			best, at = volume, entry.at.Position
		end
	end
	return at
end

--- El gesto que sólo hace cada secreto.
local function gesture(handle: Handle, now: number, calm: boolean)
	local t = (now + handle.seed) * (if calm then CALM_GESTURE else 1)
	for name, group in handle.gest do
		if name == "disco" then
			spin(group, biggest(group), t * 1.8, 0)
		elseif name == "crown" then
			spin(group, biggest(group), t * 0.9, if calm then 0 else math.sin(t * 2.2) * 0.3 * handle.scale)
		elseif string.sub(name, 1, 5) == "orbit" then
			local first: number, last: number = math.huge, -math.huge
			for _, entry in group do
				first = math.min(first, entry.at.Position.Z)
				last = math.max(last, entry.at.Position.Z)
			end
			local long = last - first + 0.5 * handle.scale
			for index, entry in group do
				local at = entry.at.Position
				local z = first + (at.Z - first + t * 0.7 * handle.scale) % long
				local y = at.Y + math.sin(t * 1.7 + index) * 0.2 * handle.scale
				entry.weld.C0 = CFrame.new(at.X, y, z) * entry.at.Rotation
			end
		elseif name == "scan" then
			-- el robot barre con la luz de su visor
			local swing = math.sin(t * 3) * 0.95 * handle.scale
			for _, entry in group do
				entry.weld.C0 = entry.at + Vector3.new(swing, 0, 0)
			end
		elseif string.sub(name, 1, 4) == "peel" then
			-- el plátano se pela: las pieles se abren hacia fuera y vuelven
			local phase = t % 3.5
			local open = if calm or phase > 1.6 then 0 else math.sin(phase / 1.6 * math.pi)
			for _, entry in group do
				local hinge = entry.at * CFrame.new(0, -entry.part.Size.Y / 2, 0)
				local angle = -math.sign(entry.at.Position.X) * 1.5 * open
				entry.weld.C0 = hinge * CFrame.Angles(0, 0, angle) * hinge:Inverse() * entry.at
			end
		elseif string.sub(name, 1, 4) == "leaf" then
			-- el taco pierde lechuga: cae, se queda un momento y vuelve a asomar
			local index = tonumber(string.sub(name, 5)) or 1
			local phase = (t + index * 1.1) % 4.4
			for _, entry in group do
				local at = entry.at.Position
				if calm or phase >= 1.7 then
					entry.weld.C0 = entry.at
				else
					local u = math.min(1, phase)
					local side = math.sign(at.X)
					local drop = Vector3.new(side * u * 1.4 * handle.scale, -(at.Y - 0.2) * u * u, 0)
					entry.weld.C0 = (entry.at + drop) * CFrame.Angles(u * 4, 0, u * 3)
				end
			end
		end
	end
end

--- Quién va completo y con luz (y suelta lo de quien ya no está).
local function share(eye: Vector3)
	for model in handles do
		if not model.Parent then
			Specials.detach(model)
		end
	end
	for _, rank in queue do
		rank.distance = (owners[rank].root.Position - eye).Magnitude
	end
	Aura.pick(queue)
	for _, rank in queue do
		dress(owners[rank], rank.full, rank.lit)
	end
end

local function tick(now: number)
	local calm, quiet = Fx.isCalm(), low()
	local camera = workspace.CurrentCamera.CFrame.Position
	share(camera)
	local clock = os.clock()
	for _, rank in queue do
		local handle = owners[rank]
		if not handle.full then
			continue
		end
		animate(handle, now, calm)
		if not quiet then
			trail(handle, now)
		end
		if handle.walks and handle.size >= 3 and now - handle.stepAt >= 0.6 then
			handle.stepAt = now
			local titan = handle.size == 4
			-- los grandes hacen temblar el suelo cerca
			if rank.distance < 45 and clock - lastShake > 0.5 then
				lastShake = clock
				Fx.shake(if titan then 0.3 else 0.14)
			end
			if titan then
				if not quiet then
					local at = handle.root.Position
					for side = -1, 1, 2 do
						bit({
							at = Vector3.new(
								at.X + side * handle.radius * 0.8,
								0.5,
								at.Z + between(-1, 1) * handle.radius
							),
							size = Vector3.one * between(1.2, 2),
							color = DUST,
							shape = "ball",
							transparency = 0.35,
							velocity = Vector3.new(side * 3, 4, 0),
							fall = 9,
							life = 0.8,
						})
					end
				end
				if rank.distance < 90 then
					sound(Aura.GIANT_SOUND, true)
				end
			end
		end
		if handle.mutation > 1 and rank.distance < 55 and clock - handle.sounded > 30 then
			if Aura.maySound(clock, lastSound, true) then
				handle.sounded = clock
				sound(Aura.KINDS[handle.mutation].sound, true)
			end
		end
	end
	for index = #windows, 1, -1 do
		local window = windows[index]
		if not window.view:IsDescendantOf(game) then
			if window.seen or not window.view.Parent then
				table.remove(windows, index)
			end
			continue
		end
		window.seen = true
		if shown(window.view) then
			paintWave(window.wave, now, calm)
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	acc += dt
	if acc >= Aura.STEP - 1e-4 then
		acc = math.min(acc - Aura.STEP, Aura.STEP)
		tick(now)
	end
	local calm = Fx.isCalm()
	for _, rank in queue do
		local handle = owners[rank]
		if handle.full and next(handle.gest) then
			gesture(handle, now, calm)
		end
	end
	stepBits(dt)
	for index = #fades, 1, -1 do
		local fade = fades[index]
		fade.t += dt
		local k = math.min(1, fade.t / fade.life)
		if not fade.model.Parent then
			table.remove(fades, index)
			continue
		end
		for i, part in fade.parts do
			part.Transparency = fade.from[i] + (1 - fade.from[i]) * k
		end
	end
	for index = #entrances, 1, -1 do
		local entry = entrances[index]
		entry.t += dt
		local k = math.min(1, entry.t / ENTRANCE_TIME)
		if entry.beam.Parent then
			local wide = 1.6 + 4.4 * (1 - k) ^ 2
			entry.beam.Size = Vector3.new(60, wide, wide)
			entry.beam.Transparency = 0.3 + 0.3 * k
		end
		if k >= 1 or not entry.beam.Parent then
			table.remove(entrances, index)
		end
	end
end

--- Cuánto hay en marcha (para las pruebas y para medir).
function Specials.stats(): { tracked: number, full: number, lights: number, windows: number, bits: number }
	local full, lights = 0, 0
	for _, handle in handles do
		full += if handle.full then 1 else 0
		lights += if handle.light then 1 else 0
	end
	return { tracked = #queue, full = full, lights = lights, windows = #windows, bits = #bits }
end

function Specials.start()
	folder = Instance.new("Folder")
	folder.Name = "Specials"
	folder.Parent = workspace
	RunService.Heartbeat:Connect(step)
end

return Specials
