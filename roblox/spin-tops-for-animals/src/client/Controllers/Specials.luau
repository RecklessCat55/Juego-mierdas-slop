--!strict
--[[
	Lo que hace único a cada animal especial: la ola del arcoíris, el brillo del
	dorado, los rayos, los gestos de los secretos, el aura, los anillos, las alas, la
	cinta, las explosiones de partículas, las caídas y sus sonidos. Todo en el cliente y en UN solo bucle: quien pinta un animal llama a
	`attach` y, antes de soltar el modelo, a `detach` (o a `faint` si cae). No hay
	bucles ni conexiones por animal. Las cuentas están en Util/Aura.

	Con efecto completo, los 12 más cercanos; el resto conserva cuerpo y color. Las
	alas, sólo los 4 más cercanos. Anillos y alas son Beam sin dibujo.
	«Menos efectos» (gama baja): sin partículas, alas, cinta ni luces, y el anillo
	quieto. «Menos movimiento»: el color cambia muy despacio, nada parpadea y el
	anillo y las alas casi no se mueven.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnimalArt = require(Shared.Art.AnimalArt)
local Aura = require(Shared.Util.Aura)
local Config = require(Shared.Config)
local Make = require(Shared.Kit.Make)
local Species = require(Shared.Species)
local TextureIds = require(Shared.TextureIds)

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

--- Un anillo: dos medios círculos entre dos puntos opuestos.
type Ring = { a: Attachment, b: Attachment, beams: { Beam }, wide: number }
type Feather = {
	tip: Attachment,
	beam: Beam,
	side: number,
	--- dónde está la punta respecto al nacimiento, en envergaduras
	at: Vector3,
	--- 0 = la primera, 1 = la última (la ola del arcoíris)
	u: number,
	width: number,
	tail: number,
}
type Wings = { points: { Attachment }, feathers: { Feather }, roots: { Vector3 }, span: number }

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
	wear: Aura.Wear,
	--- color de anillos, alas y cinta: el de la mutación, o el de su rareza
	tint: Color3,
	--- el lomo, ya a escala: alto, dónde empieza, dónde acaba y ancho
	back: { number },
	full: boolean,
	lit: boolean,
	aura: Attachment?,
	emitter: ParticleEmitter?,
	rings: { Ring },
	wings: Wings?,
	ribbon: { Attachment },
	--- entrada suave de anillos y alas (0 a 1)
	grown: number,
	--- hasta cuándo espera su explosión de partículas
	burst: number,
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
--- el dibujo de cada aura (texturas/) y su tamaño; sin subir, el de serie de Roblox
local DRAWINGS: { [string]: { id: number, size: number } } = {
	rare = { id = TextureIds.gold, size = 1 },
	coins = { id = TextureIds.gold, size = 1 },
	frost = { id = TextureIds.ice, size = 0.9 },
	sparks = { id = TextureIds.spark, size = 1.6 },
	sprinkles = { id = TextureIds.heart, size = 1.1 },
	spectrum = { id = TextureIds.star, size = 1.1 },
	smoke = { id = TextureIds.smoke, size = 2.2 },
}
--- el rayo dibujado sólo ocupa el centro de la cinta: se ensancha para que abulte igual
local BOLT_WIDE = 2.5
--- ancho de la pluma respecto a su largo
local FEATHER_WIDE = 0.55
local RAINBOW = { "FF3B3B", "FF9A2E", "FFE13B", "4DDB5A", "35C8FF", "5A6BFF", "C44BFF" }
local SWEETS = { "FF4FA8", "FFFFFF", "7CE8FF", "FFE13B", "8CF27A" }
--- cuerpos que no se velan ni se apagan: los ojos y las estrellas siguen ahí
local CALM_GESTURE = 0.2
--- lo mismo para anillos y alas
local CALM_FLOAT = 0.1
--- segundos de entrada de anillos y alas, y lo que aguarda una explosión a que haya aura
local GROW_TIME, BURST_WAIT = 0.4, 1.5
local TINTS = { Shadow = Color3.fromHex("9B4DFF") }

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
local lastBurst, bursts = -math.huge, 0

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
local function leave(handle: Handle, now: number)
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
		-- y vaho por el morro
		local ahead = handle.root.CFrame.LookVector
		bit({
			at = at + ahead * (handle.radius + 0.6) + Vector3.yAxis * handle.height * 0.45,
			size = Vector3.one * 0.8 * scale,
			color = Color3.fromHex("EAFBFF"),
			shape = "ball",
			transparency = 0.55,
			velocity = ahead * 3,
			life = 0.6,
		})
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

local function point(handle: Handle, name: string, at: CFrame): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.CFrame = at
	made.Parent = handle.root
	return made
end

--- Un Attachment con su eje X hacia `way`: por ahí sale la curva del Beam.
local function aimed(at: Vector3, way: Vector3): CFrame
	local right = way.Unit
	return CFrame.fromMatrix(at, right, Vector3.zAxis:Cross(right).Unit)
end

local function curve(from: Attachment, to: Attachment, name: string, props: { [string]: any }): Beam
	props.Name = name
	props.Attachment0, props.Attachment1 = from, to
	props.FaceCamera = true
	props.Segments = 10
	props.LightInfluence = 0
	props.Parent = from
	return Ui.new("Beam", props)
end

--- El rayo del eléctrico corre por sus anillos y sus alas. Devuelve cuánto ensanchar.
local function electrify(handle: Handle, beam: Beam): number
	if handle.mutation ~= Species.MUTATION_INDEX.Shocked or TextureIds.bolt == 0 then
		return 1
	end
	beam.Texture = `rbxassetid://{TextureIds.bolt}`
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = if Fx.isCalm() then 0 else 1.5
	return BOLT_WIDE
end

local function tintOf(handle: Handle): ColorSequence
	if handle.mutation == Species.MUTATION_INDEX.Rainbow then
		return colors(RAINBOW)
	end
	return ColorSequence.new(handle.tint)
end

--- Las partículas de su aura: un solo emisor, que da la vuelta alrededor del animal.
--- Motas, copos y chispas van pegados a él; humo y virutas se quedan atrás.
local function emit(handle: Handle)
	local name = if handle.mutation > 1 then Aura.KINDS[handle.mutation].trail else "rare"
	local s = handle.scale
	-- tamaño y transparencia entran y salen poco a poco
	local function puff(size: number, see: number?): (NumberSequence, NumberSequence)
		return NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, size * s),
			NumberSequenceKeypoint.new(1, 0),
		}),
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, see or 0.1),
				NumberSequenceKeypoint.new(1, 1),
			})
	end
	local drawing = DRAWINGS[name]
	local drawn = drawing.id > 0
	local size, see = puff(if drawn then drawing.size else 0.6)
	local props: { [string]: any } = {
		Name = "Aura",
		Texture = if drawn then `rbxassetid://{drawing.id}` else SPARKLES,
		Rate = Aura.RATE,
		Lifetime = NumberRange.new(1.2, 1.7),
		Speed = NumberRange.new(0.8, 1.6),
		SpreadAngle = Vector2.new(12, 12),
		LightEmission = 0.7,
		LockedToPart = true,
		Size = size,
		Transparency = see,
		Color = tintOf(handle),
	}
	if name == "frost" then
		props.EmissionDirection = Enum.NormalId.Bottom
		props.Color = ColorSequence.new(WHITE, handle.tint)
	elseif name == "sparks" then
		props.Lifetime = NumberRange.new(0.2, 0.35)
		props.Speed = NumberRange.new(7, 10)
		props.SpreadAngle = Vector2.new(180, 180)
		props.Rotation = NumberRange.new(0, 360)
		props.Color = ColorSequence.new(handle.tint, WHITE)
	elseif name == "sprinkles" then
		props.LockedToPart = false
		props.Speed = NumberRange.new(0.3, 1)
		props.SpreadAngle = Vector2.new(60, 60)
		-- los corazones, casi derechos
		props.Rotation = if drawn then NumberRange.new(-25, 25) else NumberRange.new(0, 360)
		props.RotSpeed = if drawn then NumberRange.new(-20, 20) else NumberRange.new(-120, 120)
		props.LightEmission = 0.3
		props.Color = colors(SWEETS)
	elseif name == "smoke" then
		if not drawn then
			props.Texture = SMOKE
		end
		props.Rotation = NumberRange.new(0, 360)
		props.LockedToPart = false
		props.Acceleration = Vector3.new(0, 1.5, 0)
		props.LightEmission = 0
		props.LightInfluence = 0
		props.Size, props.Transparency = puff(if drawn then drawing.size else 1.8, 0.4)
		props.Color = ColorSequence.new(Color3.fromHex("8A3FE0"), Color3.fromHex("2A1045"))
	end
	-- con «menos movimiento», la mitad
	if Fx.isCalm() then
		props.Rate *= 0.5
	end
	local high = if name == "frost" then 0.85 elseif name == "smoke" then 0.05 else 0.25
	handle.aura = point(handle, "Aura", CFrame.new(handle.radius + 0.6, handle.height * high, 0))
	props.Parent = handle.aura
	handle.emitter = Ui.new("ParticleEmitter", props)
end

local function ringRadius(handle: Handle, index: number): number
	return handle.radius + (if index == 1 then 0.5 else 0.9)
end

--- Un anillo de energía a la altura del cuerpo (sustituye al aro del suelo).
local function ringOf(handle: Handle, index: number): Ring
	local a, b = point(handle, "AuraRing", CFrame.identity), point(handle, "AuraRing", CFrame.identity)
	local beams: { Beam } = {}
	local wide = 1
	-- un Beam por cada medio círculo: con esta curva se desvía un 1,8 % del círculo
	local bow = ringRadius(handle, index) * 4 / 3
	for i = 1, Aura.RING_BEAMS do
		beams[i] = curve(a, b, "AuraRing", {
			Color = tintOf(handle),
			LightEmission = 1,
			CurveSize0 = if i == 1 then bow else -bow,
			CurveSize1 = if i == 1 then bow else -bow,
			Width0 = 0,
			Width1 = 0,
		})
		wide = electrify(handle, beams[i])
	end
	return { a = a, b = b, beams = beams, wide = wide }
end

--- Cada forma de ala: dónde acaba cada una de sus tres plumas (en envergaduras, hacia
--- fuera, arriba y atrás), su grosor, su curva y cómo aletea.
local WINGS: { [string]: { tips: { Vector3 }, wide: number, tail: number, bow: number, see: number } } = {
	feathers = {
		tips = { Vector3.new(1, 0.75, 0.15), Vector3.new(0.95, 0.4, 0.3), Vector3.new(0.65, 0.12, 0.45) },
		wide = 0.28,
		tail = 0,
		bow = 0.45,
		see = 0.1,
	},
	shards = {
		tips = { Vector3.new(0.6, 0.9, 0.15), Vector3.new(0.95, 0.5, 0.25), Vector3.new(0.85, 0.08, 0.35) },
		wide = 0.2,
		tail = 0,
		bow = 0,
		see = 0.25,
	},
	zigzag = {
		tips = { Vector3.new(0.4, 0.65, 0.1), Vector3.new(0.65, 0.2, 0.2), Vector3.new(1.1, 0.75, 0.3) },
		wide = 0.2,
		tail = 0,
		bow = 0,
		see = 0,
	},
	fairy = {
		tips = { Vector3.new(0.85, 0.6, 0.2), Vector3.new(0.8, 0.12, 0.3), Vector3.new(0.4, 0.05, 0.45) },
		wide = 0.22,
		tail = 0.18,
		bow = 0.6,
		see = 0.2,
	},
	bat = {
		tips = { Vector3.new(1.15, 0.65, 0.2), Vector3.new(0.9, 0.25, 0.35), Vector3.new(0.5, 0.05, 0.45) },
		wide = 0.4,
		tail = 0,
		bow = 0.35,
		see = 0.5,
	},
}
WINGS.rainbow = WINGS.feathers

--- Tres Beam por lado que nacen en el lomo, detrás de la cabeza, y no bajan de él.
local function wingsOf(handle: Handle): Wings
	local style = if handle.mutation > 1 then Aura.KINDS[handle.mutation].wings else "feathers"
	local shape = WINGS[style]
	local back, span = handle.back, handle.height * 0.7
	local wings: Wings = { points = {}, feathers = {}, roots = {}, span = span }
	for index, side in { -1, 1 } do
		local from = Vector3.new(side * back[4] * 0.3, back[1], back[2])
		wings.roots[index] = from
		local base = point(handle, "AuraWing", aimed(from, Vector3.new(side * 0.4, 1, 0)))
		table.insert(wings.points, base)
		local last = base
		for i, at in shape.tips do
			local tip = point(handle, "AuraWing", aimed(from, Vector3.new(side, -0.8, 0)))
			table.insert(wings.points, tip)
			local wide, tail = shape.wide * span, shape.tail * span
			-- el zigzag va de punta en punta, cada tramo más fino
			local start = base
			if style == "zigzag" then
				wide, tail = wide * (1 - (i - 1) / 4), wide * (1 - i / 3)
				start = last
			end
			local beam = curve(start, tip, "AuraWing", {
				Color = ColorSequence.new(handle.tint),
				Transparency = NumberSequence.new(shape.see),
				LightEmission = if style == "bat" then 0 else 0.3,
				CurveSize0 = shape.bow * span,
				CurveSize1 = shape.bow * span * 0.6,
				Width0 = 0,
				Width1 = 0,
			})
			local more = electrify(handle, beam)
			if TextureIds.feather > 0 and (style == "feathers" or style == "rainbow") then
				-- la pluma dibujada ya tiene su punta: cinta igual de ancha en toda su largura
				beam.Texture = `rbxassetid://{TextureIds.feather}`
				beam.TextureMode = Enum.TextureMode.Stretch
				beam.TextureSpeed = 0
				wide = at.Magnitude * span * FEATHER_WIDE
				tail = wide
			end
			table.insert(wings.feathers, {
				tip = tip,
				beam = beam,
				side = side,
				at = at,
				u = (i - 1) / 2,
				width = wide * more,
				tail = tail * more,
			})
			last = tip
		end
	end
	return wings
end

--- La cinta que deja al andar: dos puntos en el lomo, uno arriba y otro abajo.
local function ribbonOf(handle: Handle): { Attachment }
	local back = handle.back
	local at = Vector3.new(0, back[1], back[3])
	local top = point(handle, "AuraRibbon", CFrame.new(at))
	local bottom = point(handle, "AuraRibbon", CFrame.new(at - Vector3.new(0, back[1] * 0.45, 0)))
	Ui.new("Trail", {
		Name = "AuraRibbon",
		Attachment0 = top,
		Attachment1 = bottom,
		Lifetime = if handle.mutation == Species.MUTATION_INDEX.Rainbow then 0.5 else 0.35,
		Color = tintOf(handle),
		Transparency = NumberSequence.new(0.35, 1),
		WidthScale = NumberSequence.new(1, 0.2),
		LightEmission = 0.5,
		FaceCamera = true,
		Parent = top,
	})
	return { top, bottom }
end

local function clear(points: { Attachment })
	for _, item in points do
		item:Destroy()
	end
	table.clear(points)
end

--- Gira los anillos y aletea las alas (cada fotograma, sólo los completos).
local function float(handle: Handle, now: number, dt: number, calm: boolean, quiet: boolean)
	local wings = handle.wings
	if not wings and #handle.rings == 0 then
		return
	end
	local growing = handle.grown < 1
	handle.grown = math.min(1, handle.grown + dt / GROW_TIME)
	local grown = handle.grown
	-- «menos efectos»: el anillo, quieto
	local t = if quiet then handle.seed else now * (if calm then CALM_FLOAT else 1) + handle.seed
	for index, ring in handle.rings do
		-- el segundo, más ancho, más inclinado y girando al revés
		local turn = if index == 1 then t * 1.6 else -t * 1.6 + math.pi / 2
		local tilt = if index == 1 then 0.4 else -0.7
		local radius = ringRadius(handle, index)
		local frame = CFrame.new(0, handle.height * 0.38, 0) * CFrame.Angles(0, turn, 0) * CFrame.Angles(tilt, 0, 0)
		ring.a.CFrame = frame * CFrame.new(radius, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
		ring.b.CFrame = frame * CFrame.new(-radius, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		if growing then
			for _, beam in ring.beams do
				local wide = 0.3 * ring.wide * math.max(0.7, handle.scale) * grown
				beam.Width0, beam.Width1 = wide, wide
				beam.Transparency = NumberSequence.new(1 - 0.85 * grown)
			end
		end
	end
	if not wings then
		return
	end
	local style = if handle.mutation > 1 then Aura.KINDS[handle.mutation].wings else "feathers"
	local flap = math.sin(t * 2.2) * 0.2
	if style == "shards" then
		flap = math.sin(t * 1.3) * 0.03
	elseif style == "zigzag" then
		-- da tirones
		flap = if not calm and t % 0.9 < 0.15 then 0.18 else 0
	elseif style == "fairy" then
		flap = math.sin(t * 12) * 0.14
	end
	if calm then
		flap *= 0.3
	end
	for index, feather in wings.feathers do
		local from = wings.roots[if feather.side < 0 then 1 else 2]
		local at = feather.at
		-- nunca por debajo del lomo
		local out = Vector3.new(
			feather.side * at.X * (1 - math.abs(flap) * 0.3),
			math.max(0.04, at.Y + flap * (1.2 - (index - 1) % 3 * 0.25)),
			at.Z
		)
		feather.tip.Position = from + out * wings.span
		if growing then
			feather.beam.Width0 = feather.width * grown
			feather.beam.Width1 = feather.tail * grown
		end
	end
end

--- Enciende o apaga lo que sólo llevan los que se ven completos.
local function dress(handle: Handle)
	local rank = handle.rank
	local quiet = low()
	if handle.full ~= rank.full then
		handle.full = rank.full
		if not rank.full then
			rest(handle)
		end
	end
	local wanted = rank.full and handle.wear.aura and not quiet
	if wanted and not handle.aura then
		emit(handle)
	elseif not wanted and handle.aura then
		handle.aura:Destroy()
		handle.aura, handle.emitter = nil, nil
	end
	local loops = rank.loops or 0
	while #handle.rings > loops do
		local ring = table.remove(handle.rings) :: Ring
		ring.a:Destroy()
		ring.b:Destroy()
	end
	while #handle.rings < loops do
		table.insert(handle.rings, ringOf(handle, #handle.rings + 1))
		handle.grown = 0
	end
	local winged = rank.winged == true and not quiet
	local wings = handle.wings
	if winged and not wings then
		handle.wings = wingsOf(handle)
		handle.grown = 0
	elseif not winged and wings then
		clear(wings.points)
		handle.wings = nil
	end
	local ribboned = rank.ribboned == true and not quiet
	if ribboned and #handle.ribbon == 0 then
		handle.ribbon = ribbonOf(handle)
	elseif not ribboned then
		clear(handle.ribbon)
	end
	local light = rank.lit and not quiet
	handle.lit = light
	if light and not handle.light then
		local made = point(handle, "AuraLight", CFrame.new(0, handle.height * 0.8, 0))
		Ui.new("PointLight", {
			Color = handle.color,
			Range = 9 + handle.radius * 2,
			Brightness = 1.4,
			Parent = made,
		})
		handle.light = made
	elseif not light and handle.light then
		handle.light:Destroy()
		handle.light = nil
	end
end

--- Empieza a cuidar un animal especial (nil si no tiene nada de especial).
function Specials.attach(model: Model, root: BasePart, info: Info): Handle?
	local rarity = info.species.rarity
	local star = rarity == "Legendary" or rarity == "Secret" or rarity == "Flyer"
	if info.mutation <= 1 and not star and info.size < 3 then
		return nil
	end
	local color = if rarity == "Secret" then Ui.PINK elseif star then Ui.RARITY[rarity] else WHITE
	local wear = Aura.wear(rarity, info.mutation, info.size)
	-- en el corral y en el cuenco no andan: sin cinta
	wear.ribbon = wear.ribbon and info.walks
	local rank: Aura.Candidate = { distance = 0, star = star, full = false, lit = false, wear = wear }
	local mutated = Species.MUTATIONS[info.mutation]
	local tint = if info.mutation > 1 then TINTS[mutated.id] or mutated.color or WHITE else color
	local high, nape, rear, wide = AnimalArt.back(info.species)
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
		wear = wear,
		tint = tint,
		back = { high * info.scale, nape * info.scale, rear * info.scale, wide * info.scale },
		full = false,
		lit = false,
		aura = nil,
		emitter = nil,
		rings = {},
		wings = nil,
		ribbon = {},
		grown = 0,
		burst = 0,
		light = nil,
		trailAt = 0,
		stepAt = 0,
		sounded = -math.huge,
		rank = rank,
	}
	sortParts(handle)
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
	local rank = handle.rank
	rank.full, rank.lit, rank.loops, rank.winged, rank.ribboned = false, false, 0, false, false
	dress(handle)
end

--- Una explosión de partículas de su aura: al aparecer en el campo, al llegar al corral,
--- al fijarlo y al ganar un duelo. Si no le toca aura, no hay.
function Specials.burst(model: Model)
	local handle = handles[model]
	if handle then
		handle.burst = os.clock() + BURST_WAIT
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
	local aura = handle.aura
	if aura then
		-- el emisor da la vuelta: así el aura rodea al animal (y los copos bajan en espiral)
		local speed = if handle.mutation == Species.MUTATION_INDEX.Frozen then 4 else 2.4
		local turn = (now + seed) * speed * (if calm then 0.3 else 1)
		local out = handle.radius + 0.6
		aura.Position = Vector3.new(math.cos(turn) * out, aura.Position.Y, math.sin(turn) * out)
	end
	local wings = handle.wings
	if wings and handle.mutation == Species.MUTATION_INDEX.Rainbow then
		-- cada pluma de un color, con la misma ola del cuerpo
		for _, feather in wings.feathers do
			feather.beam.Color = ColorSequence.new(Color3.fromHSV(Aura.hue(now, feather.u, calm), 0.7, 1))
		end
	end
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
		dress(owners[rank])
	end
end

local function tick(now: number)
	local calm, quiet = Fx.isCalm(), low()
	local camera = workspace.CurrentCamera.CFrame.Position
	local clock = os.clock()
	-- antes de repartir: un emisor recién puesto espera al turno siguiente
	for _, rank in queue do
		local handle = owners[rank]
		local emitter = handle.emitter
		if emitter and handle.burst > clock and clock - lastBurst >= Aura.BURST_GAP then
			lastBurst, handle.burst = clock, 0
			bursts += 1
			emitter:Emit(Aura.BURST)
		end
	end
	share(camera)
	for _, rank in queue do
		local handle = owners[rank]
		if not handle.full then
			continue
		end
		animate(handle, now, calm)
		if not quiet then
			leave(handle, now)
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
	local calm, quiet = Fx.isCalm(), low()
	for _, rank in queue do
		local handle = owners[rank]
		if handle.full then
			if next(handle.gest) then
				gesture(handle, now, calm)
			end
			float(handle, now, dt, calm, quiet)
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
function Specials.stats(): {
	tracked: number,
	full: number,
	lights: number,
	windows: number,
	bits: number,
	bursts: number,
}
	local full, lights = 0, 0
	for _, handle in handles do
		full += if handle.full then 1 else 0
		lights += if handle.light then 1 else 0
	end
	return { tracked = #queue, full = full, lights = lights, windows = #windows, bits = #bits, bursts = bursts }
end

function Specials.start()
	folder = Instance.new("Folder")
	folder.Name = "Specials"
	folder.Parent = workspace
	RunService.Heartbeat:Connect(step)
end

return Specials
