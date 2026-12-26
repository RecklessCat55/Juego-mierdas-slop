--!strict
--[[
	El estado de una tirada en curso y lo que comparten sus dos mitades (RunSim, que
	mueve la peonza, y RunBlows, que reparte el daño): tipos, radios y sucesos.

	Regla que se cumple aquí, en `emit`: en ningún suceso la peonza está metida en un
	animal o en un champiñón. Si alguien se le ha echado encima, lo aparta.
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Rng = require(Shared.Kit.Rng)
local Species = require(Shared.Species)
local Types = require(Shared.Types)

local Air = require(script.Parent.Air)
local Contact = require(script.Parent.Contact)
local Herding = require(script.Parent.Herding)
local Pickups = require(script.Parent.Pickups)

local RunState = {}

RunState.KIND = {
	Move = 1,
	Hit = 2,
	Crit = 3,
	Knock = 4,
	Wall = 5,
	Break = 6,
	Zone = 7,
	Zap = 8,
	Revive = 9,
	End = 10,
	Miss = 11,
	Crack = 12,
	Bumper = 13,
	Pickup = 14,
	Dash = 15,
	Smash = 16,
	Boom = 17,
	Roll = 18,
	Charge = 19,
	Tackle = 20,
	Mud = 21,
	Jump = 22,
	--- empujón a un animal (value = Herding.pack)
	Push = 23,
	--- golpe que da el animal empujado a otro (no la peonza): id = el otro, value = daño
	Carom = 24,
	--- en el aire (docs/VOLADORES.md): la embestida sale hacia arriba, y el toque
	Rise = 25,
	Air = 26,
	--- especial de la peonza (value = segundos que dura, 0 = al instante)
	Special = 27,
	--- cada estrella de la lluvia (id = cuál, value = Herding.pack desde la peonza)
	Star = 28,
	--- el suelo tiembla tras el martillazo (value = radio)
	Quake = 29,
	--- se abre el aro del último tirón (value = segundos para pulsar)
	Ring = 30,
	--- último tirón dado
	Pull = 31,
}

--- salto (champiñón, saltarín o rampa): va por encima de todo
export type Flight = {
	vx: number,
	vz: number,
	left: number,
	ramp: boolean,
	--- salto de un especial: al caer aplasta `radius` con `times` veces la fuerza
	--- (`crack` parte antes los caparazones)
	crush: { radius: number, times: number, crack: boolean? }?,
	--- ya ha embestido hacia arriba en este salto (sólo una vez por salto)
	tried: boolean?,
	--- mientras sube: segundos de salto que le quedarán si falla
	after: number?,
}
--- embestida en marcha
export type Lunge = {
	left: number,
	travelled: number,
	passed: { [number]: boolean },
	jumped: { [number]: boolean },
	combo: number,
	first: boolean,
	--- el Cometa: no la frena nadie y barre `width` studs a cada lado
	comet: number?,
}

export type World = {
	--- vivos DE TIERRA de una zona, en orden estable por id (los que vuelan no están:
	--- así nada de lo que pasa en el suelo les llega)
	inZone: (zone: number) -> { Types.Animal },
	--- el volador de una zona, si hay
	flyer: ((zone: number) -> Types.Animal?)?,
	get: (id: number) -> Types.Animal?,
	--- aplica daño YA; devuelve la vida que queda (0 = vencido y retirado)
	hurt: (id: number, amount: number) -> number,
	--- ¿puede coger este jugador esa recarga? (la marca como cogida)
	take: (key: number) -> boolean,
}

--- Cómo está el suelo (el clima), fijo durante la tirada. `grip` < 1 gira menos;
--- `wind` empuja de lado (studs/s).
export type Rules = { grip: number, spinCost: number, speed: number, wind: number }

export type Input = {
	stats: Types.RunStats,
	--- multiplicador por la fuerza del lanzamiento (0,6…1,25)
	launch: number,
	world: World,
	--- hora del servidor al lanzar
	now: number,
	startZone: number,
	--- carril desde el que lanza (donde está el jugador)
	startX: number,
	--- zonas abiertas (la última tiene el muro en pie)
	unlocked: number,
	wallHp: number,
	wallHpOf: (zone: number) -> number,
	--- animal elegido, 0 (solo) o -1 (al muro)
	focus: number,
	rng: Rng.Rng,
	--- id de la peonza (para su radio; por defecto la de madera)
	top: string?,
	--- cartas de la ronda
	mods: Types.Mods?,
	rules: Rules?,
}

export type Result = {
	events: { Types.RunEvent },
	--- daño real por animal
	damage: { [number]: number },
	knocked: { { id: number, t: number, combo: number } },
	unlocked: number,
	wallHp: number,
	wallDamage: number,
	broken: { { zone: number, t: number } },
	distance: number,
	duration: number,
	hits: number,
	combo: number,
	--- para las estadísticas
	smashes: number,
	cracks: number,
	strikes: number,
	tackles: number,
	pickups: number,
	dashes: number,
	--- especiales soltados, tirones dados y carga con la que acaba
	specials: number,
	pulls: number,
	meter: number,
}

export type State = {
	input: Input,
	mods: Types.Mods,
	rules: Rules,
	events: { Types.RunEvent },
	--- cuántos sucesos se han entregado ya con `drain`
	sent: number,
	done: boolean,
	duration: number,
	t: number,
	x: number,
	z: number,
	--- rumbo en radianes (0 = adelante, + hacia +x); nunca pasa del cono
	heading: number,
	zone: number,
	spin: number,
	power: number,
	unlocked: number,
	wallHp: number,
	wallDamage: number,
	ramming: boolean,
	--- siguiente paso fijo por calcular
	tick: number,
	--- volante puesto a mano (nil = piloto automático) y cambios aún por llegar
	wheel: number?,
	wheels: { [number]: number | boolean },
	damage: { [number]: number },
	knocked: { { id: number, t: number, combo: number } },
	broken: { { zone: number, t: number } },
	hits: number,
	combo: number,
	charges: number,
	--- embestida pedida y aún sin salir
	wanted: { x: number, z: number, tick: number }?,
	lunge: Lunge?,
	flight: Flight?,
	--- hasta cuándo no se puede volver a golpear a cada animal (y al muro)
	hitAt: { [number]: number },
	wallAt: number,
	backAt: number,
	--- golpes seguidos al mismo animal
	engaged: number,
	presses: number,
	skipped: { [number]: boolean },
	dodged: { [number]: boolean },
	--- recargas y rampas ya usadas en esta tirada
	taken: { [number]: boolean },
	mud: boolean,
	--- animales caídos por procesar (explosiones y rodadas en cadena)
	fallen: { { animal: Types.Animal, x: number, z: number, angle: number } },
	revived: boolean,
	revivedCard: boolean,
	--- ya ha tirado un volador en esta tirada
	flew: boolean?,
	giantUntil: number,
	clonesUntil: number,
	--- multiplicador del siguiente golpe (champiñón)
	boost: number,
	bumps: number,
	bounces: number,
	smashes: number,
	cracks: number,
	strikes: number,
	tackles: number,
	pickups: number,
	dashes: number,
	--- carga del especial (0…Config.Special.combo) y especiales soltados
	meter: number,
	specials: number,
	--- paso en el que se ha pedido el especial y aún sin salir
	asked: number?,
	--- el especial que dura: hasta cuándo y cuándo vuelve a pegar
	active: { name: string, till: number, next: number }?,
	--- cuándo puede volver a morder a cada animal el especial que dura
	bitten: { [number]: number },
	--- el siguiente golpe es el martillazo
	hammer: boolean,
	--- último tirón: cuándo se abrió el aro, paso en el que se ha pulsado y si ya se dio
	ring: number?,
	tug: number?,
	tugged: boolean,
}

--- Radio de la peonza ahora mismo (gigante y cartas incluidos).
function RunState.radius(state: State): number
	local gold = if state.input.stats.gold then Config.Gold.radius else 1
	local base = Contact.topRadius(state.input.top or "wood") * (1 + (state.mods.radius or 0)) * gold
	return if state.t < state.giantUntil then base * Config.Pickups.giantRadius else base
end

--- Dónde está un animal en el instante `t` de la tirada (ahora, si no se dice).
function RunState.where(state: State, animal: Types.Animal, t: number?): (number, number)
	local when = state.input.now + (t or state.t)
	if Species.list[animal.species].air then
		return Air.at(animal.seed, animal.zone, when)
	end
	return Herding.at(animal.seed, animal.zone, when)
end

function RunState.animalRadius(animal: Types.Animal): number
	return Contact.animalRadius(animal.species, animal.size)
end

local function insert(state: State, kind: number, id: number, value: number)
	table.insert(state.events, { t = state.t, kind = kind, id = id, x = state.x, z = state.z, value = value })
end

--- Desplaza a un animal (dentro del campo) y lo cuenta: suceso Push.
function RunState.push(state: State, animal: Types.Animal, dx: number, dz: number, instant: boolean?)
	local value = Herding.pack(dx, dz, instant)
	Herding.push(animal.seed, animal.zone, value, state.input.now + state.t)
	insert(state, RunState.KIND.Push, animal.id, value)
end

--- Pone a un animal justo en contacto (borde con borde) en la dirección en que está.
function RunState.touch(state: State, animal: Types.Animal, gap: number?)
	local x, z = RunState.where(state, animal)
	local reach = RunState.radius(state) + RunState.animalRadius(animal) + (gap or 0)
	local dx, dz = x - state.x, z - state.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.01 then
		dx, dz, d = 0, 1, 1
	end
	local nx, nz = state.x + dx / d * reach, state.z + dz / d * reach
	-- contra la valla no se sale del campo: se escurre hacia delante
	local side = Contact.FENCE_X - 1
	if math.abs(nx) > side then
		nx = math.clamp(nx, -side, side)
		local lateral = nx - state.x
		nz = state.z + math.sqrt(math.max(0, reach * reach - lateral * lateral))
	end
	RunState.push(state, animal, nx - x, nz - z, true)
end

--- Nadie dentro de la peonza: champiñones (se adelanta ella) y animales (se apartan).
local function clear(state: State)
	local r = RunState.radius(state)
	for _, bumper in Pickups.bumpers(state.zone) do
		local reach = r + Contact.BUMPER_RADIUS
		local dx, dz = state.x - bumper.x, state.z - bumper.z
		if dx * dx + dz * dz < (reach - 0.1) ^ 2 then
			state.z = bumper.z + math.sqrt(reach * reach - dx * dx)
		end
	end
	for _, animal in state.input.world.inZone(state.zone) do
		local x, z = RunState.where(state, animal)
		local reach = r + RunState.animalRadius(animal) - 0.2
		if (x - state.x) ^ 2 + (z - state.z) ^ 2 < reach * reach then
			RunState.touch(state, animal, 0.05)
		end
	end
end

--- Un suceso en el sitio y el instante actuales.
function RunState.emit(state: State, kind: number, id: number, value: number)
	-- embistiendo o por el aire pasa por encima; la sierra los atraviesa
	local saw = state.active ~= nil and state.active.name == "saw"
	if not state.lunge and not state.flight and not saw then
		clear(state)
	end
	insert(state, kind, id, value)
end

return RunState
