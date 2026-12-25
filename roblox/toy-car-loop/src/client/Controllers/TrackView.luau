--!strict
--[[
	Las pistas de las seis parcelas, dibujadas a partir de sus atributos: asfalto,
	puertas, coches y, en la propia, los números que explican el dinero.

	Los coches no viajan por la red. En la pista propia se predice el turbo (ver
	`setTurbo`) y la posición se arrima a la del servidor cambiando de velocidad, sin
	saltos. El dinero de cada vuelta se cuenta con las mismas fórmulas que el servidor.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local CarArt = require(Shared.Art.CarArt)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local GateArt = require(Shared.Art.GateArt)
local Gates = require(Shared.Gates)
local LapSim = require(Shared.Util.LapSim)
local Layout = require(Shared.Util.Layout)
local Make = require(Shared.Kit.Make)
local Signal = require(Shared.Kit.Signal)
local TrackPath = require(Shared.Util.TrackPath)
local Tracks = require(Shared.Tracks)
local Turbo = require(Shared.Util.Turbo)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Road = require(script.Parent.Parent.Art.Road)
local CameraRig = require(script.Parent.CameraRig)

type Effects = { trail: Trail, smoke: ParticleEmitter, sparks: ParticleEmitter, shine: ParticleEmitter }
type Bubble = { gui: BillboardGui, card: Frame, label: TextLabel, scale: UIScale }

type Car = {
	key: string,
	model: Model,
	root: BasePart,
	size: number,
	--- alto del techo y cola, medidos desde la raíz (para la burbuja y la cámara)
	top: number,
	rear: number,
	--- sitio en la pista (1 = el mejor)
	slot: number,
	--- parte de la vuelta de ventaja que se ve (se arrima a la de su sitio)
	lead: number,
	--- distancia lógica en el fotograma anterior (la de su sitio, sin suavizar)
	last: number?,
	frame: CFrame,
	--- lo que vale al salir y después de cada puerta, en dinero
	start: number,
	plain: { number },
	party: { number },
	lapPlain: number,
	lapParty: number,
	stage: number,
	pop: number,
	--- hasta cuándo se ve la burbuja de un coche que no está entre los mejores
	peek: number,
	bubble: Bubble?,
	effects: Effects?,
}

type Arch = { model: Model, key: string, sign: BillboardGui?, label: TextLabel?, anchor: Attachment }

type Ghost = { pad: Part, gui: BillboardGui }

type Plot = {
	index: number,
	home: Instance,
	origin: CFrame,
	folder: Folder,
	dirty: boolean,
	owner: number,
	mine: boolean,
	path: TrackPath.Path?,
	road: Folder?,
	roadKey: string,
	layout: number,
	slots: number,
	gates: { Types.Gate },
	gateAt: { number },
	arches: { [number]: Arch },
	cars: { Car },
	--- lo último publicado por el servidor
	d0: number,
	t0: number,
	rate: number,
	mood: number,
	--- distancia que se está enseñando
	shown: number,
	speed: number,
	snap: boolean,
	sign: BillboardGui?,
	signLabel: TextLabel?,
	vip: RBXScriptConnection?,
}

local TrackView = {}

--- Un coche propio cruza la meta: (dinero, dónde, coche número, es vuelta de fiesta)
TrackView.Lap = Signal.new() :: Signal.Signal<number, Vector3, number, boolean>
--- Un coche propio cruza una puerta: (sitio, lo que vale ahora, coche número)
TrackView.Gate = Signal.new() :: Signal.Signal<number, number, number>
--- Se ha tocado un sitio de puerta vacío: (sitio)
TrackView.SlotTapped = Signal.new() :: Signal.Signal<number>

local KMH = Config.Lap.kmh
local TRACK_SCALE = { 0.95, 1.08, 1.22, 1.38 }
--- lo que se levantan las pistas sobre la alfombra
local RAISE = 0.5
--- coches que se ven en una pista ajena con «menos efectos»
local CALM_CARS = 3
local POPS = 10
local CASH_SIGNS = 8
--- coches cuya burbuja se ve siempre; la de los demás, un momento al cruzar y de uno en uno
local ALWAYS = 3
local PEEK = 0.5
--- cuánto suben los números que saltan
local RISE = 4.5
--- tamaño (studs y píxeles de más) de cada clase de cartel
local POP_SIZE = { 3.6, 40, 1.6, 16 }
local CASH_SIZE = { 5.5, 40, 2, 16 }
local SIGN_SIZE = { 3.4, 30, 1.7, 13 }
local BUBBLE_SIZE = { 3.4, 34, 1.65, 15 }
--- sitios que se prueban, en anchos y altos del propio cartel
local SPOTS = { Vector2.zero, Vector2.yAxis, -Vector2.xAxis, Vector2.xAxis, Vector2.new(0, 2), -Vector2.yAxis }
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer :: Player
local plots: { Plot } = {}
local mine: Plot? = nil
local roots: { BasePart } = {}
local frames: { CFrame } = {}
local ticks = 0

local turbo: Turbo.State? = nil
local bonus = 1
--- hay un pisado o un suelto sin contestar: no se corrige contra el servidor todavía
local unsure = false

--- datos del perfil propio para las cuentas
local economyDirty = true
local unit = 1
--- dinero por segundo sin multiplicadores por cada stud/s de velocidad
local incomePerSpeed = 0

local ghosts: { [number]: Ghost } = {}
local marked: number? = nil
local marker: Part
local arrow: BillboardGui
local overlay: Instance
local wallet: GuiObject

type Float = { anchor: Attachment, gui: BillboardGui, label: TextLabel, edge: UIStroke, born: number, life: number }
local pops: { Float } = {}
local cashSigns: { Float } = {}
local popAt, cashAt = 0, 0
local popped: { [number]: number } = {}
--- hasta cuándo está ocupado el vistazo a un coche que no es de los mejores
local peekBusy = 0
local owed, owedParty = 0, false
local lastSign, lastCoins, lastLapSound, lastGateSound = 0, 0, 0, 0

local function now(): number
	return workspace:GetServerTimeNow()
end

--- El circuito tal y como se dibuja en casa: el mismo recorrido con el peralte más
--- suave, para que el borde de dentro no se hunda en la alfombra. Rizos y sacacorchos
--- quedan igual.
local shapes: { [number]: TrackPath.Path } = {}
local function shape(index: number): TrackPath.Path
	local made = shapes[index]
	if made then
		return made
	end
	local path = TrackPath.get(index)
	local softened: { CFrame } = {}
	for k, frame in path.frames do
		local forward = frame.LookVector
		local up = frame.UpVector
		local side = forward:Cross(Vector3.yAxis)
		if up.Y > 0.75 and side.Magnitude > 0.1 then
			local level = side.Unit:Cross(forward)
			local keep = math.clamp(1 - (up.Y - 0.75) / 0.15 * 0.6, 0.4, 1)
			up = level:Lerp(up, keep).Unit
			softened[k] = CFrame.fromMatrix(frame.Position, forward:Cross(up).Unit, up)
		else
			softened[k] = frame
		end
	end
	local copy: TrackPath.Path = {
		length = path.length,
		step = path.step,
		frames = softened,
		stunts = path.stunts,
		flat = path.flat,
	}
	shapes[index] = copy
	return copy
end

-- ─────────────────────────────── Números ───────────────────────────

local function profile(): Types.Profile
	local up = Store.get("up") or { engine = 0, speed = 0, cars = 0 }
	return {
		engine = up.engine,
		speed = up.speed,
		cars = up.cars,
		garage = Store.get("garage") or {},
		gates = Store.get("gates") or {},
		layout = Store.get("layout") or 1,
		index = Store.get("index") or {},
		rebirths = Store.number("rebirths"),
		perks = Store.get("perks") or { cash = 0, turbo = 0, sale = 0, offline = 0 },
	} :: any
end

--- Lo que el servidor multiplica al pagar (pases, amigos, potenciadores, ajustes en
--- caliente): se deduce de lo que dice que ganas, sin copiar la lista.
local function cashMultiplier(plot: Plot, serverBase: number): number
	local cps = Store.number("cps")
	if cps <= 0 or incomePerSpeed <= 0 or serverBase <= 0 or not plot.mine then
		return 1
	end
	return cps / (incomePerSpeed * serverBase)
end

--- Velocidad de la pista sin turbo, según lo último que publicó el servidor.
local function baseRate(plot: Plot): number
	if plot.mood == 1 then
		return plot.rate / Config.Turbo.speed
	elseif plot.mood == 2 then
		return plot.rate / Config.Turbo.crashSpeed
	end
	return plot.rate
end

local function carValues(plot: Plot)
	local count = #plot.cars
	-- el garaje entero: el coche de Nyx vale según el mejor de los que tiene al lado
	local garage: { Types.Car } = {}
	for index, car in plot.cars do
		local row = string.split(car.key, "/")
		garage[index] = { c = row[1], z = tonumber(row[2]) or 1, m = tonumber(row[3]) or 1 }
	end
	for slot, car in plot.cars do
		local value = Economy.carValue(garage[slot], garage)
		local plain = LapSim.run(value, plot.gates, count, 1)
		local party = LapSim.run(value, plot.gates, count, Gates.JACKPOT_EVERY)
		car.start = value * unit
		for index = 1, #plot.gates do
			car.plain[index] = plain.steps[index] * unit
			car.party[index] = party.steps[index] * unit
		end
		car.lapPlain = plain.value * unit
		car.lapParty = party.value * unit
		car.stage = -1
	end
end

-- ─────────────────────────────── Carteles ──────────────────────────

local function floating(width: number, height: number): Float
	local anchor = Instance.new("Attachment")
	anchor.Name = "TrackFloat"
	anchor.Parent = workspace.Terrain
	local gui: BillboardGui = Ui.new("BillboardGui", {
		Name = "TrackFloat",
		Size = UDim2.new(width, 40, height, 16),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 420,
		Enabled = false,
		Parent = anchor,
	})
	local label = Ui.text({ FontFace = Ui.TITLE, stroke = 2.5, maxText = 90, Parent = gui })
	local edge = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	return { anchor = anchor, gui = gui, label = label, edge = edge, born = 0, life = 0 }
end

local function show(float: Float, position: Vector3, text: string, color: Color3, life: number)
	float.anchor.WorldPosition = position
	float.label.Text = text
	float.label.TextColor3 = color
	float.label.TextTransparency = 0
	float.edge.Transparency = 0
	float.born = os.clock()
	float.life = life
	float.gui.StudsOffsetWorldSpace = Vector3.zero
	float.gui.Enabled = true
end

local function rise(list: { Float }, clock: number)
	for _, float in list do
		if float.gui.Enabled then
			local t = (clock - float.born) / float.life
			if t >= 1 then
				float.gui.Enabled = false
			else
				float.gui.StudsOffsetWorldSpace = Vector3.new(0, RISE * (1 - (1 - t) * (1 - t)), 0)
				local fade = math.max(0, (t - 0.65) / 0.35)
				float.label.TextTransparency = fade
				float.edge.Transparency = fade
			end
		end
	end
end

--- Dónde cae un punto en la pantalla y cuántos píxeles ocupa allí un stud.
local function project(position: Vector3): (number, number, number)
	local camera = workspace.CurrentCamera
	local point = camera:WorldToViewportPoint(position)
	local half = math.tan(math.rad(camera.FieldOfView / 2))
	return point.X, point.Y, camera.ViewportSize.Y / (2 * math.max(1, point.Z) * half)
end

--- ¿Un cartel de w×h píxeles en (x, y) pisaría el que hay en `other`?
local function hits(x: number, y: number, w: number, h: number, other: Vector3, size: { number }): boolean
	local ox, oy, pixels = project(other)
	return math.abs(x - ox) < (w + size[1] * pixels + size[2]) * 0.4
		and math.abs(y - oy) < (h + size[3] * pixels + size[4]) * 0.42
end

--- ¿Hay ya algo escrito ahí? Otros números, los carteles de puerta y las burbujas fijas.
local function crowded(plot: Plot, x: number, y: number, w: number, h: number): boolean
	for _, float in pops do
		if float.gui.Enabled then
			local at = float.anchor.WorldPosition + float.gui.StudsOffsetWorldSpace
			if hits(x, y, w, h, at, POP_SIZE) then
				return true
			end
		end
	end
	for _, float in cashSigns do
		if float.gui.Enabled then
			local at = float.anchor.WorldPosition + float.gui.StudsOffsetWorldSpace
			if hits(x, y, w, h, at, CASH_SIZE) then
				return true
			end
		end
	end
	for _, arch in plot.arches do
		if arch.sign and hits(x, y, w, h, arch.anchor.WorldPosition, SIGN_SIZE) then
			return true
		end
	end
	for slot = 1, math.min(ALWAYS, #plot.cars) do
		local car = plot.cars[slot]
		if hits(x, y, w, h, car.frame.Position + Vector3.new(0, car.top + 1.6, 0), BUBBLE_SIZE) then
			return true
		end
	end
	return false
end

--- Un hueco para un número que salta, junto a `position`; nil = no cabe ahora mismo.
local function freeSpot(plot: Plot, position: Vector3, size: { number }): Vector3?
	local x, y, pixels = project(position)
	local w, h = size[1] * pixels + size[2], size[3] * pixels + size[4]
	local right = workspace.CurrentCamera.CFrame.RightVector
	for _, spot in SPOTS do
		if not crowded(plot, x + spot.X * w, y - spot.Y * h, w, h) then
			return position + right * (spot.X * w / pixels) + Vector3.yAxis * (spot.Y * h / pixels)
		end
	end
	return nil
end

--- El dinero de la meta: como mucho seis carteles por segundo; lo demás se junta.
local function payday(plot: Plot, clock: number)
	if owed <= 0 or clock - lastSign < 1 / 6 or not plot.path then
		return
	end
	lastSign = clock
	local finish = (plot.origin * TrackPath.at(plot.path :: TrackPath.Path, 0)).Position
	-- sin hueco, se sigue juntando y sale después en un solo cartel
	local at = freeSpot(plot, finish + Vector3.new(0, 10, 0), CASH_SIZE)
	if not at then
		return
	end
	cashAt = cashAt % CASH_SIGNS + 1
	local slot = cashSigns[cashAt]
	if not slot then
		slot = floating(CASH_SIZE[1], CASH_SIZE[3])
		cashSigns[cashAt] = slot
	end
	show(slot, at, "+" .. Fmt.cash(owed), if owedParty then Ui.YELLOW else Ui.GREEN, 1.15)
	owed, owedParty = 0, false
	Sfx.play("cash", nil, 0.7)
	local mode = CameraRig.mode()
	if clock - lastCoins > 1.2 and mode ~= "race" and mode ~= "build" then
		local camera = workspace.CurrentCamera
		local point, visible = camera:WorldToScreenPoint(finish + Vector3.new(0, 4, 0))
		if visible then
			lastCoins = clock
			Fx.fly("🪙", Vector2.new(point.X, point.Y), wallet, 5)
		end
	end
end

local function gatePop(plot: Plot, slot: number, car: Car, stage: number, party: boolean)
	local values = if party then car.party else car.plain
	local before = if stage > 1 then values[stage - 1] else car.start
	local after = values[stage]
	local gate = plot.gates[slot]
	if not gate or not after or math.abs(after - before) < 1e-6 then
		return
	end
	local clock = os.clock()
	if clock - (popped[slot] or 0) < 0.7 then
		return
	end
	popped[slot] = clock
	local gateFrame = plot.origin * TrackPath.at(plot.path :: TrackPath.Path, plot.gateAt[slot])
	-- por encima del cartel de la puerta, que dice casi lo mismo
	local spot = freeSpot(plot, gateFrame.Position + Vector3.new(0, GateArt.TOP + 2.6, 0), POP_SIZE)
	if not spot then
		return
	end
	popAt = popAt % POPS + 1
	local float = pops[popAt]
	if not float then
		float = floating(POP_SIZE[1], POP_SIZE[3])
		pops[popAt] = float
	end
	local text
	if gate.k == "add" then
		text = "+" .. Fmt.short(after - before)
	else
		text = "×" .. string.format("%.2f", after / before):gsub("0+$", ""):gsub("%.$", "")
	end
	show(float, spot, text, GateArt.color(gate.k):Lerp(WHITE, 0.35), 0.8)
end

-- ─────────────────────────────── Coches ────────────────────────────

local function newBubble(car: Car): Bubble
	local gui: BillboardGui = Ui.new("BillboardGui", {
		Name = "Value",
		Size = UDim2.new(3.4, 34, 1.65, 15),
		StudsOffsetWorldSpace = Vector3.new(0, car.top + 1.6, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 320,
		Parent = car.root,
	})
	local card = Ui.frame({
		Size = UDim2.fromScale(0.94, 0.9),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = WHITE,
		Parent = gui,
	}, { Ui.corner(0.5), Ui.stroke(2.5) })
	local size: UIScale = Ui.new("UIScale", { Parent = card })
	local label = Ui.text({
		Size = UDim2.fromScale(0.9, 0.9),
		Position = UDim2.fromScale(0.05, 0.05),
		TextColor3 = Ui.INK,
		stroke = false,
		maxText = 40,
		Parent = card,
	})
	return { gui = gui, card = card, label = label, scale = size }
end

local function emitter(parent: Instance, color: ColorSequence, size: number, rate: number): ParticleEmitter
	return Ui.new("ParticleEmitter", {
		Enabled = false,
		Color = color,
		Rate = rate,
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(35, 35),
		EmissionDirection = Enum.NormalId.Back,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.5),
			NumberSequenceKeypoint.new(1, size * 1.6),
		}),
		Transparency = NumberSequence.new(0.15, 1),
		LightInfluence = 0,
		Parent = parent,
	})
end

local function newEffects(car: Car): Effects
	local scale = TRACK_SCALE[car.size]
	local function point(x: number, y: number, z: number): Attachment
		return Ui.new("Attachment", { Position = Vector3.new(x, y, z) * scale, Parent = car.root })
	end
	local left, right = point(-2, 1.2, 3.6), point(2, 1.2, 3.6)
	local tail = point(0, 1, 4.2)
	local trail: Trail = Ui.new("Trail", {
		Attachment0 = left,
		Attachment1 = right,
		Lifetime = 0.28,
		Color = ColorSequence.new(Color3.fromRGB(120, 230, 255), Color3.fromRGB(60, 130, 255)),
		Transparency = NumberSequence.new(0.2, 1),
		LightEmission = 0.8,
		LightInfluence = 0,
		Enabled = false,
		Parent = car.root,
	})
	local smoke = emitter(tail, ColorSequence.new(Color3.fromRGB(240, 240, 248)), 2.8 * scale, 34)
	local sparks = emitter(tail, ColorSequence.new(Ui.YELLOW, Ui.ORANGE), 0.4, 30)
	sparks.LightEmission = 1
	sparks.Speed = NumberRange.new(10, 18)
	local shine = emitter(point(0, 2.5, 0), ColorSequence.new(Color3.fromRGB(255, 240, 150), Ui.YELLOW), 0.6, 14)
	shine.LightEmission = 1
	shine.SpreadAngle = Vector2.new(180, 180)
	return { trail = trail, smoke = smoke, sparks = sparks, shine = shine }
end

local function paintEffects(effects: Effects, fast: boolean, crashed: boolean, golden: boolean)
	if effects.trail.Enabled ~= fast then
		effects.trail.Enabled = fast
	end
	if effects.smoke.Enabled ~= crashed then
		effects.smoke.Enabled = crashed
		effects.sparks.Enabled = crashed
	end
	if effects.shine.Enabled ~= golden then
		effects.shine.Enabled = golden
	end
end

local function extents(model: Model, root: BasePart): (number, number)
	local top, rear = 0, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root and part.Transparency < 1 then
			local at = root.CFrame:PointToObjectSpace(part.Position)
			top = math.max(top, at.Y + part.Size.Y / 2)
			rear = math.max(rear, at.Z + part.Size.Z / 2)
		end
	end
	return top, rear
end

local function makeCar(plot: Plot, key: string, slot: number): Car?
	local row = string.split(key, "/")
	local id, size, mutation = row[1], tonumber(row[2]) or 1, tonumber(row[3]) or 1
	if not Cars.byId[id] or not Cars.MUTATIONS[mutation] then
		return nil
	end
	size = math.clamp(size, 1, #TRACK_SCALE)
	local model, root = Make.rig("Car", CarArt.pieces(id, mutation, not plot.mine), TRACK_SCALE[size])
	local top, rear = extents(model, root)
	local car: Car = {
		top = top,
		rear = rear,
		key = key,
		model = model,
		root = root,
		size = size,
		slot = slot,
		lead = Layout.spot(slot),
		last = nil,
		frame = plot.origin,
		start = 0,
		plain = {},
		party = {},
		lapPlain = 0,
		lapParty = 0,
		stage = -1,
		pop = 0,
		peek = 0,
		bubble = nil,
		effects = nil,
	}
	-- nace ya en su sitio: el primer fotograma no lo enseña en el centro
	if plot.path then
		car.frame = plot.origin * TrackPath.at(plot.path, plot.shown + car.lead * plot.path.length)
		root.CFrame = car.frame
	end
	if plot.mine then
		car.bubble = newBubble(car)
		car.effects = newEffects(car)
	end
	model.Parent = plot.folder
	return car
end

local function syncCars(plot: Plot, rows: { { any } })
	local limit = #rows
	if not plot.mine and Fx.isCalm() then
		limit = math.min(limit, CALM_CARS)
	end
	local spare: { [string]: { Car } } = {}
	for _, car in plot.cars do
		-- las burbujas y efectos sólo van en la pista propia
		if (car.bubble ~= nil) == plot.mine then
			local list = spare[car.key] or {}
			table.insert(list, car)
			spare[car.key] = list
		else
			car.model:Destroy()
		end
	end
	table.clear(plot.cars)
	for slot = 1, limit do
		local row = rows[slot]
		local key = `{row[1]}/{row[2]}/{row[3]}`
		local list = spare[key]
		local car: Car? = if list then table.remove(list, 1) else nil
		if car then
			if car.slot ~= slot then
				car.slot = slot
				car.last = nil
			end
		else
			car = makeCar(plot, key, slot)
		end
		if car then
			table.insert(plot.cars, car)
		end
	end
	for _, list in spare do
		for _, car in list do
			car.model:Destroy()
		end
	end
end

-- ─────────────────────────────── Puertas ───────────────────────────

local function dropArch(plot: Plot, slot: number)
	local arch = plot.arches[slot]
	if arch then
		arch.model:Destroy()
		arch.anchor:Destroy()
		plot.arches[slot] = nil
	end
end

local function syncArches(plot: Plot, detail: GateArt.Detail)
	local path = plot.path :: TrackPath.Path
	for slot = 1, math.max(#plot.gates, Config.Gates.maxSlots) do
		local gate = plot.gates[slot]
		local at = plot.gateAt[slot]
		if not gate or not at or not Gates.byId[gate.k] then
			dropArch(plot, slot)
			continue
		end
		local key = `{gate.k}/{math.floor(at * 10)}/{plot.layout}/{detail}/{plot.mine}`
		local arch = plot.arches[slot]
		if not arch or arch.key ~= key then
			dropArch(plot, slot)
			local frame = plot.origin * TrackPath.at(path, at)
			local anchor = Instance.new("Attachment")
			anchor.Name = "GateAnchor"
			anchor.Parent = workspace.Terrain
			anchor.WorldPosition = frame.Position + frame.UpVector * GateArt.TOP
			local made: Arch = {
				model = GateArt.build(gate.k, frame, plot.folder, detail),
				key = key,
				anchor = anchor,
			}
			if plot.mine then
				local sign, label = GateArt.sign(gate.k)
				sign.MaxDistance = 330
				sign.Parent = anchor
				made.sign, made.label = sign, label
			end
			plot.arches[slot] = made
			arch = made
		end
		local label = (arch :: Arch).label
		if label then
			label.Text = GateArt.label(gate.k, gate.l, {
				slot = slot,
				count = #plot.gates,
				cars = #plot.cars,
				unit = unit,
			})
		end
	end
end

--- los «+» sólo estorban cuando se va subido o se corre
local function ghostsShown(): boolean
	local mode = CameraRig.mode()
	return mode ~= "ride" and mode ~= "race"
end

local function dropGhost(slot: number)
	local ghost = ghosts[slot]
	if ghost then
		ghost.pad:Destroy()
		ghost.gui:Destroy()
		ghosts[slot] = nil
	end
end

--- Los sitios vacíos de la pista propia: un «+» fantasma que se puede tocar.
local function syncGhosts(plot: Plot?)
	for slot = 1, Config.Gates.maxSlots do
		local at = if plot then plot.gateAt[slot] else nil
		if not plot or not plot.path or not at or slot <= #plot.gates or slot > plot.slots then
			dropGhost(slot)
			continue
		end
		local frame = plot.origin * TrackPath.at(plot.path, at)
		local ghost = ghosts[slot]
		if not ghost then
			local pad = Make.part({
				name = "GhostSlot",
				size = Vector3.new(9, 0.2, 2.4),
				cframe = frame,
				color = WHITE,
				transparency = 0.45,
				material = Enum.Material.Neon,
				shadow = false,
				parent = plot.folder,
			})
			local gui: BillboardGui = Ui.new("BillboardGui", {
				Name = "GhostSlot",
				Size = UDim2.new(2.4, 20, 2.4, 20),
				AlwaysOnTop = true,
				LightInfluence = 0,
				Active = true,
				ResetOnSpawn = false,
				MaxDistance = 300,
				Enabled = ghostsShown(),
				Adornee = pad,
				Parent = overlay,
			})
			local button: TextButton = Ui.new("TextButton", {
				Size = UDim2.fromScale(1, 1),
				Text = "",
				BackgroundColor3 = Ui.INK,
				BackgroundTransparency = 0.5,
				AutoButtonColor = true,
				Parent = gui,
			}, { Ui.corner(0.5), Ui.stroke(2, WHITE) })
			Ui.text({
				Text = "+",
				Size = UDim2.fromScale(1.5, 1.5),
				Position = UDim2.fromScale(-0.25, -0.27),
				TextColor3 = WHITE,
				maxText = 60,
				Parent = button,
			})
			button.Activated:Connect(function()
				TrackView.SlotTapped:Fire(slot)
			end)
			ghost = { pad = pad, gui = gui }
			ghosts[slot] = ghost
		end
		local made = ghost :: Ghost
		made.pad.CFrame = frame * CFrame.new(0, 0.15, 0)
		made.gui.StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0)
	end
end

local function paintMarker()
	local plot = mine
	local slot = marked
	local frame = if slot then TrackView.gateFrame(slot) else nil
	if not plot or not frame then
		marker.Parent = nil
		arrow.Enabled = false
		return
	end
	marker.CFrame = frame * CFrame.new(0, 0.3, 0)
	marker.Parent = plot.folder
	arrow.Adornee = marker
	arrow.Enabled = true
end

-- ─────────────────────────────── La parcela ────────────────────────

local function ownerName(plot: Plot)
	if plot.vip then
		plot.vip:Disconnect()
		plot.vip = nil
	end
	local name = plot.home:GetAttribute("OwnerName")
	if plot.owner == 0 or type(name) ~= "string" then
		if plot.sign then
			plot.sign.Enabled = false
		end
		return
	end
	if not plot.sign then
		local gui: BillboardGui = Ui.new("BillboardGui", {
			Name = "Owner",
			Size = UDim2.new(15, 44, 3.4, 10),
			LightInfluence = 0,
			MaxDistance = 460,
			StudsOffsetWorldSpace = Vector3.zero,
		})
		local anchor = Instance.new("Attachment")
		anchor.Name = "OwnerAnchor"
		anchor.Parent = workspace.Terrain
		anchor.WorldPosition = plot.origin:PointToWorldSpace(Vector3.new(0, 17, Config.World.plotDepth / 2 - 2))
		plot.signLabel = Ui.text({ FontFace = Ui.TITLE, stroke = 3, maxText = 60, Parent = gui })
		gui.Parent = anchor
		plot.sign = gui
	end
	local label = plot.signLabel :: TextLabel
	local owner = Players:GetPlayerByUserId(plot.owner)
	local function paint()
		local golden = owner ~= nil and owner:GetAttribute("Vip") == true
		label.TextColor3 = if golden then Ui.YELLOW else WHITE
		label.Text = if golden then `👑 {name}` elseif plot.mine then `⭐ {name}` else name
	end
	if owner then
		plot.vip = owner:GetAttributeChangedSignal("Vip"):Connect(paint)
	end
	paint();
	(plot.sign :: BillboardGui).Enabled = true
end

local function decode(plot: Plot, key: string): { { any } }
	local raw = plot.home:GetAttribute(key)
	if type(raw) ~= "string" or raw == "" then
		return {}
	end
	local ok, rows = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok and type(rows) == "table" then rows else {}
end

--- ¿Es una parcela ajena que no está al lado de la tuya (la siguiente de tu acera)?
local function far(plot: Plot): boolean
	local own = mine
	if not own or plot == own then
		return false
	end
	local beside = if own.index + 2 <= Config.World.plots then own.index + 2 else own.index - 2
	return plot.index ~= beside
end

local function readRun(plot: Plot)
	local raw = plot.home:GetAttribute("Run")
	if type(raw) ~= "string" then
		return
	end
	local parts = string.split(raw, "|")
	plot.d0 = tonumber(parts[1]) or 0
	plot.t0 = tonumber(parts[2]) or 0
	plot.rate = tonumber(parts[3]) or 0
	plot.mood = tonumber(parts[4]) or 0
end

--- Vuelve a dibujar de una parcela sólo lo que haya cambiado.
local function apply(plot: Plot)
	plot.dirty = false
	local owner = plot.home:GetAttribute("Owner")
	local layout = plot.home:GetAttribute("Layout")
	local slots = plot.home:GetAttribute("Slots")
	local newOwner = if type(owner) == "number" then owner else 0
	local changedOwner = newOwner ~= plot.owner
	plot.owner = newOwner
	plot.mine = newOwner == player.UserId
	if plot.mine then
		mine = plot
	elseif mine == plot then
		mine = nil
		syncGhosts(nil)
	end
	local index = if type(layout) == "number" and Tracks[layout] then layout else 1
	local path = shape(index)
	if changedOwner or index ~= plot.layout then
		plot.snap = true
		for _, car in plot.cars do
			car.last = nil
		end
	end
	plot.layout = index
	plot.path = path
	plot.slots = if type(slots) == "number" then slots else Config.Gates.slots
	readRun(plot)
	if plot.snap then
		plot.shown = plot.d0 + (now() - plot.t0) * plot.rate
		plot.snap = false
	end

	local distant = not plot.mine and far(plot)
	local roadKey = `{index}/{plot.mine}/{distant}/{plot.owner == 0}`
	if roadKey ~= plot.roadKey then
		plot.roadKey = roadKey
		if plot.road then
			plot.road:Destroy()
		end
		local track = Tracks[index]
		local road: Color3, rail: Color3 = Color3.fromHex(track.road), Color3.fromHex(track.rail)
		if plot.owner == 0 then
			road, rail = road:Lerp(WHITE, 0.55), rail:Lerp(WHITE, 0.55)
		end
		plot.road = Road.build(path, plot.origin, {
			road = road,
			rail = rail,
			width = Config.World.trackWidth,
			supports = not distant,
			detail = plot.mine,
			edge = not distant,
			coarse = distant,
		}, plot.folder)
		local rug = plot.home:FindFirstChild("Rug")
		if rug and rug:IsA("BasePart") then
			rug.Color = Color3.fromHex(track.rug):Lerp(WHITE, if plot.owner == 0 then 0.5 else 0)
		end
	end

	local list: { Types.Gate } = {}
	for slot, row in decode(plot, "Gates") do
		if Gates.byId[row[1]] then
			list[slot] = { k = row[1], l = row[2] }
		end
	end
	plot.gates = list
	plot.gateAt = TrackPath.gates(path, math.max(plot.slots, #list))
	syncCars(plot, decode(plot, "Cars"))
	syncArches(plot, if plot.mine then "full" elseif distant then "flat" else "cheap")
	if plot.mine then
		carValues(plot)
		syncGhosts(plot)
		paintMarker()
	end
	ownerName(plot)
end

local function refreshEconomy()
	economyDirty = false
	local data = profile()
	unit = Economy.unit(data)
	local speed = Economy.trackSpeed(data)
	incomePerSpeed = if speed > 0 then Economy.baseIncome(data) / speed else 0
	local plot = mine
	if plot and plot.path then
		carValues(plot)
		syncArches(plot, "full")
	end
end

-- ─────────────────────────────── Movimiento ────────────────────────

--- Avanza lo que se enseña hacia donde dice el servidor, sin saltar ni retroceder.
local function advance(plot: Plot, time: number, dt: number)
	local server = plot.d0 + (time - plot.t0) * plot.rate
	local rate = plot.rate
	local state = turbo
	if plot.mine and state then
		rate = baseRate(plot) * Turbo.speed(state, time)
	end
	local path = plot.path :: TrackPath.Path
	local gap = server - plot.shown
	if math.abs(gap) > math.max(60, path.length * 0.35) then
		plot.shown = server
		for _, car in plot.cars do
			car.last = nil
		end
	else
		local pull = 0
		if not (plot.mine and unsure) then
			pull = math.clamp(gap * 2.5, -rate * 0.45, rate * 0.6 + 14)
		end
		plot.shown += math.max(0, rate + pull) * dt
	end
	plot.speed = math.max(0, rate)
end

local function lapMoney(plot: Plot, car: Car, lap: number, time: number)
	local path = plot.path :: TrackPath.Path
	local party = lap % Gates.JACKPOT_EVERY == 0
	local value = if party then car.lapParty else car.lapPlain
	local state = turbo
	local rate = if state then baseRate(plot) * Turbo.speed(state, time) else plot.rate
	local money = value * TrackPath.stuntBonus(path, rate * KMH) * cashMultiplier(plot, baseRate(plot))
	if state and time < state.bonusUntil then
		money *= bonus
	end
	owed += money
	owedParty = owedParty or (party and car.lapParty > car.lapPlain)
	local clock = os.clock()
	if clock - lastLapSound > 0.3 and CameraRig.mode() ~= "race" then
		lastLapSound = clock
		Sfx.play("lap", nil, 0.6)
	end
	local finish = plot.origin * TrackPath.at(path, 0)
	TrackView.Lap:Fire(money, finish.Position, car.slot, party)
end

--- Puertas y meta que ha cruzado un coche propio desde el fotograma anterior.
local function glance(car: Car)
	local clock = os.clock()
	if car.slot > ALWAYS and clock >= peekBusy then
		peekBusy = clock + PEEK
		car.peek = peekBusy
	end
end

local function events(plot: Plot, car: Car, time: number)
	local path = plot.path :: TrackPath.Path
	local length = path.length
	local at = plot.shown + Layout.spot(car.slot) * length
	local last = car.last
	car.last = at
	local lap = math.floor(at / length)
	local into = at - lap * length
	local stage = 0
	for index = 1, #plot.gates do
		if into >= plot.gateAt[index] then
			stage = index
		end
	end
	local party = (lap + 1) % Gates.JACKPOT_EVERY == 0
	local moved = last ~= nil and at > last and at - last < length * 0.5
	if moved then
		local before = last :: number
		for index = 1, #plot.gates do
			local mark = plot.gateAt[index]
			local crossing = math.floor((at - mark) / length)
			if crossing > math.floor((before - mark) / length) then
				local lapParty = (crossing + 1) % Gates.JACKPOT_EVERY == 0
				local values = if lapParty then car.party else car.plain
				gatePop(plot, index, car, index, lapParty)
				TrackView.Gate:Fire(index, values[index] or car.start, car.slot)
				car.pop = os.clock()
				glance(car)
				local clock = os.clock()
				if clock - lastGateSound > 0.12 and CameraRig.mode() ~= "race" then
					lastGateSound = clock
					Sfx.play("gate", Sfx.note(math.min(index - 1, 9)), 0.5)
				end
			end
		end
		if lap > math.floor(before / length) then
			car.pop = os.clock()
			glance(car)
			lapMoney(plot, car, lap, time)
		end
	end
	local bubble = car.bubble
	if bubble then
		local seen = car.slot <= ALWAYS or os.clock() < car.peek
		if bubble.gui.Enabled ~= seen then
			bubble.gui.Enabled = seen
		end
		local shownStage = stage + (if party then 100 else 0)
		if car.stage ~= shownStage then
			car.stage = shownStage
			local values = if party then car.party else car.plain
			bubble.label.Text = Fmt.cash(if stage == 0 then car.start else values[stage])
			local gate = plot.gates[stage]
			local color = if gate then GateArt.color(gate.k) else WHITE
			bubble.card.BackgroundColor3 = color
			bubble.label.TextColor3 = if gate then WHITE else Ui.INK
		end
		if car.pop > 0 then
			local t = (os.clock() - car.pop) / 0.28
			bubble.scale.Scale = 1 + 0.55 * math.max(0, 1 - t)
			if t >= 1 then
				car.pop = 0
			end
		end
	end
end

local function step(dt: number)
	ticks += 1
	local time = now()
	local clock = os.clock()
	if economyDirty then
		refreshEconomy()
	end
	table.clear(roots)
	table.clear(frames)
	local eye = workspace.CurrentCamera.CFrame.Position
	local ease = 1 - math.exp(-4 * dt)
	local state = turbo
	for _, plot in plots do
		if plot.dirty then
			apply(plot)
		end
		local path = plot.path
		if not path or plot.owner == 0 then
			continue
		end
		advance(plot, time, dt)
		-- las pistas ajenas lejanas se mueven la mitad de veces
		if not plot.mine and (ticks + plot.index) % 2 == 0 and (plot.origin.Position - eye).Magnitude > 220 then
			continue
		end
		local crashed = plot.mood == 2
		local fast = plot.mood == 1
		local golden = plot.mood == 3
		if plot.mine and state then
			crashed = Turbo.crashed(state, time)
			fast = state.on
			golden = time < state.bonusUntil
		end
		local length = path.length
		for _, car in plot.cars do
			local want = Layout.spot(car.slot)
			local diff = (want - car.lead + 0.5) % 1 - 0.5
			car.lead += diff * ease
			local frame = plot.origin * TrackPath.at(path, plot.shown + car.lead * length)
			if crashed then
				frame *= CFrame.Angles(0, math.sin(clock * 11 + car.slot * 2) * 0.6, 0)
			elseif fast then
				frame *= CFrame.new(0, math.abs(math.sin(clock * 30 + car.slot)) * 0.12, 0)
			end
			car.frame = frame
			table.insert(roots, car.root)
			table.insert(frames, frame)
			local effects = car.effects
			if effects then
				paintEffects(effects, fast, crashed, golden)
				events(plot, car, time)
			end
		end
	end
	Make.move(roots, frames)
	rise(pops, clock)
	rise(cashSigns, clock)
	local own = mine
	if own then
		payday(own, clock)
	end
	if arrow.Enabled then
		arrow.StudsOffsetWorldSpace = Vector3.new(0, 17 + math.sin(clock * 6) * 1.2, 0)
	end
end

-- ─────────────────────────────── Interfaz ──────────────────────────

--- Velocidad de la pista propia ahora mismo, en studs por segundo.
function TrackView.speed(): number
	local plot = mine
	return if plot then plot.speed else 0
end

--- Marco en el mundo del sitio de puerta `slot` de la pista propia (aunque esté vacío).
function TrackView.gateFrame(slot: number): CFrame?
	local plot = mine
	if not plot or not plot.path then
		return nil
	end
	local at = plot.gateAt[slot]
	return if at then plot.origin * TrackPath.at(plot.path, at) else nil
end

--- Marco de un coche propio (para subirse a él).
function TrackView.carFrame(slot: number): CFrame?
	local plot = mine
	local car = if plot then plot.cars[slot] else nil
	return if car then car.frame else nil
end

--- Resalta un sitio de puerta propio (nil = ninguno).
function TrackView.highlight(slot: number?)
	marked = slot
	paintMarker()
end

--- El turbo de casa tal y como lo cree el cliente (nil = lo que diga el servidor) y lo
--- que multiplica el dinero mientras dure el premio. `pending`: sin confirmar.
function TrackView.setTurbo(state: Turbo.State?, multiplier: number?, pending: boolean?)
	turbo = state
	bonus = multiplier or bonus
	unsure = pending == true
end

--- El contador de dinero, para que las monedas vuelen hasta él.
function TrackView.moneyTarget(target: GuiObject)
	wallet = target
end

--- Coche propio bajo un punto de la pantalla.
local function carAt(point: Vector3): Car?
	local plot = mine
	if not plot then
		return nil
	end
	local camera = workspace.CurrentCamera
	local best: Car?, nearest = nil, 48
	for _, car in plot.cars do
		local screen, visible = camera:WorldToScreenPoint(car.frame.Position + Vector3.new(0, 2, 0))
		if visible then
			local distance = math.sqrt((screen.X - point.X) ^ 2 + (screen.Y - point.Y) ^ 2)
			if distance < nearest then
				best, nearest = car, distance
			end
		end
	end
	return best
end

local function ride(car: Car)
	Sfx.play("ride")
	CameraRig.ride(function(): CFrame?
		return if car.model.Parent then car.frame else nil
	end, car.top, car.rear)
end

local function watchTaps()
	local down: InputObject? = nil
	local from, since = Vector3.zero, 0
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local kind = input.UserInputType
		if processed or (kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1) then
			return
		end
		down, from, since = input, input.Position, os.clock()
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local kind = input.UserInputType
		local same = input == down or kind == Enum.UserInputType.MouseButton1
		if not down or not same then
			return
		end
		down = nil
		local mode = CameraRig.mode()
		if mode == "build" or mode == "race" then
			return
		end
		-- un arrastre para girar la cámara no es un toque
		if os.clock() - since > 0.45 or (input.Position - from).Magnitude > 16 then
			return
		end
		local car = carAt(input.Position)
		if car then
			ride(car)
		end
	end)
end

local function watch(index: number, home: Instance)
	local folder = Instance.new("Folder")
	folder.Name = tostring(index)
	folder.Parent = workspace:FindFirstChild("Tracks")
	local plot: Plot = {
		index = index,
		home = home,
		origin = Layout.plot(index) * CFrame.new(0, RAISE, 0),
		folder = folder,
		dirty = true,
		owner = -1,
		mine = false,
		path = nil,
		road = nil,
		roadKey = "",
		layout = 0,
		slots = Config.Gates.slots,
		gates = {},
		gateAt = {},
		arches = {},
		cars = {},
		d0 = 0,
		t0 = 0,
		rate = 0,
		mood = 0,
		shown = 0,
		speed = 0,
		snap = true,
		sign = nil,
		signLabel = nil,
		vip = nil,
	}
	plots[index] = plot
	for _, key in { "Owner", "OwnerName", "Layout", "Slots", "Gates", "Cars" } do
		home:GetAttributeChangedSignal(key):Connect(function()
			plot.dirty = true
		end)
	end
	home:GetAttributeChangedSignal("Run"):Connect(function()
		readRun(plot)
	end)
end

--- Todo lo que depende de cuál es la pista propia.
local function redrawAll()
	for _, plot in plots do
		plot.dirty = true
	end
end

function TrackView.start()
	local tracks = Instance.new("Folder")
	tracks.Name = "Tracks"
	tracks.Parent = workspace
	overlay = player:WaitForChild("PlayerGui")

	local gui = Ui.screen("Track", 9)
	wallet = Ui.frame({
		Name = "Wallet",
		Size = UDim2.fromScale(0.05, 0.08),
		Position = UDim2.fromScale(0.03, 0.03),
		BackgroundTransparency = 1,
		Parent = gui,
	})

	marker = Make.part({
		name = "Marker",
		size = Vector3.new(11, 0.3, 5),
		cframe = CFrame.identity,
		color = Ui.YELLOW,
		transparency = 0.2,
		material = Enum.Material.Neon,
		shadow = false,
	})
	arrow = Ui.new("BillboardGui", {
		Name = "Marker",
		Size = UDim2.new(3, 24, 3, 24),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Enabled = false,
		ResetOnSpawn = false,
		Parent = overlay,
	})
	Ui.text({ Text = "▼", TextColor3 = Ui.YELLOW, stroke = 3, maxText = 80, Parent = arrow })

	local homes = workspace:WaitForChild("Map"):WaitForChild("Plots")
	for index = 1, Config.World.plots do
		watch(index, homes:WaitForChild(tostring(index)))
	end

	local lastPlot: Plot? = nil
	RunService:BindToRenderStep("ToyTrack", Enum.RenderPriority.Camera.Value - 2, function(dt: number)
		step(math.min(dt, 0.1))
		local own = mine
		if own ~= lastPlot then
			-- al saber cuál es la propia cambia qué pistas están lejos
			lastPlot = own
			redrawAll()
		end
	end)

	for _, key in { "cps", "up", "gates", "garage", "index", "perks", "rebirths", "layout" } do
		Store.on(key, function()
			economyDirty = true
		end)
	end
	local calm = Fx.isCalm()
	Store.on("settings", function()
		-- «menos efectos» se aplica después de que lo lea el kit
		task.defer(function()
			if Fx.isCalm() ~= calm then
				calm = Fx.isCalm()
				redrawAll()
			end
		end)
	end)
	CameraRig.Changed:Connect(function()
		local shown = ghostsShown()
		for _, ghost in ghosts do
			ghost.gui.Enabled = shown
		end
	end)
	watchTaps()
end

return TrackView
