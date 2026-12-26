--!strict
--[[
	El daño de una tirada: golpes, críticos, rasgos (esquivar, caparazón, explotar,
	arrollar), cartas y lo que pasa cuando un animal cae. No mueve la peonza.
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Traits = require(Shared.Traits)
local Types = require(Shared.Types)

local RunState = require(script.Parent.RunState)

type State = RunState.State

local KIND = RunState.KIND

local RunBlows = {}

--- Multiplicador de daño que vale para todo ahora mismo.
local function strength(state: State): number
	local mult = 1 + (state.mods.damage or 0)
	if state.t < state.giantUntil then
		mult *= Config.Pickups.giantPower
	end
	local fury = state.mods.fury
	if fury then
		mult *= 1 + math.min(1, fury * state.hits)
	end
	return mult
end

--- Fuerza base de explosiones, rodadas y rayos.
local function blast(state: State, times: number): number
	return math.floor(state.power * times * strength(state) + 0.5)
end

local function alive(state: State, animal: Types.Animal): boolean
	return state.input.world.get(animal.id) ~= nil and animal.hp >= 0
end

--- Golpe mínimo: ninguno quita menos de `share` de la vida máxima, así que nunca se
--- golpea en balde (los muros y Nyx no pasan por aquí). Con fuerza de sobra manda la fuerza.
local function atLeast(animal: Types.Animal, amount: number, share: number): number
	return math.max(amount, math.ceil(animal.maxHp * share - 1e-6))
end

--- Quita vida. Si cae, queda apuntado para `settle` (`angle` = hacia dónde iba el golpe).
local function wound(state: State, animal: Types.Animal, amount: number, angle: number)
	local world = state.input.world
	if not world.get(animal.id) then
		return
	end
	-- al caer se olvida su posición: se anota antes
	local x, z = RunState.where(state, animal)
	local before = animal.hp
	local left = world.hurt(animal.id, amount)
	state.damage[animal.id] = (state.damage[animal.id] or 0) + before - left
	if left <= 0 then
		table.insert(state.fallen, { animal = animal, x = x, z = z, angle = angle })
	end
end

--- Animales vivos a menos de `radius` de un punto, los más cercanos primero.
local function around(state: State, x: number, z: number, radius: number, except: number): { Types.Animal }
	type Near = { animal: Types.Animal, d: number }
	local found: { Near } = {}
	for _, animal in state.input.world.inZone(state.zone) do
		if animal.id ~= except then
			local ax, az = RunState.where(state, animal)
			local d = (ax - x) ^ 2 + (az - z) ^ 2
			if d <= radius * radius then
				table.insert(found, { animal = animal, d = d })
			end
		end
	end
	table.sort(found, function(a: Near, b: Near)
		return a.d < b.d or (a.d == b.d and a.animal.id < b.animal.id)
	end)
	local list: { Types.Animal } = {}
	for index, entry in found do
		list[index] = entry.animal
	end
	return list
end

local function zap(state: State, list: { Types.Animal }, amount: number, limit: number, angle: number, share: number?)
	for index, animal in list do
		if index > limit then
			return
		end
		local real = atLeast(animal, amount, share or Config.Run.minHit)
		RunState.emit(state, KIND.Zap, animal.id, real)
		wound(state, animal, real, angle)
	end
end

RunBlows.around = around

--- Golpe de un especial: a todos los de la lista, `times` veces la fuerza y como
--- poco `share` de su vida (por defecto `Run.minHit`). No se esquiva y ningún
--- caparazón lo para.
function RunBlows.hit(state: State, list: { Types.Animal }, times: number, share: number?)
	zap(state, list, blast(state, times), math.huge, state.heading, share)
end

--- Después del martillazo tiembla el suelo alrededor de donde ha caído.
local function quake(state: State, x: number, z: number, except: number)
	local h = Config.Special.hammer
	RunState.emit(state, KIND.Quake, 0, h.radius)
	zap(state, around(state, x, z, h.radius, except), blast(state, h.times), math.huge, 0)
end

--- Explosión centrada en un punto. `id` = quien explota (0 = bomba).
function RunBlows.boom(state: State, id: number, x: number, z: number, radius: number, times: number, share: number?)
	local list = around(state, x, z, radius, id)
	RunState.emit(state, KIND.Boom, id, radius)
	zap(state, list, blast(state, times), math.huge, 0, share)
end

--- Cascotes del muro: caen sobre el animal más cercano, para que chocar contra la
--- piedra no sea gastar el giro en balde.
function RunBlows.debris(state: State)
	local c = Config.Run
	zap(state, around(state, state.x, state.z, c.debrisRadius, 0), blast(state, 1), 1, 0)
end

--- Un grandullón rueda en la dirección del golpe y arrolla lo que pilla.
local function roll(state: State, animal: Types.Animal, x: number, z: number, angle: number)
	local dx, dz = math.sin(angle), math.cos(angle)
	local width = RunState.animalRadius(animal)
	local hit: { Types.Animal } = {}
	for _, other in state.input.world.inZone(state.zone) do
		local ox, oz = RunState.where(state, other)
		local along = math.clamp((ox - x) * dx + (oz - z) * dz, 0, Config.Traits.heavyRoll)
		local reach = width + RunState.animalRadius(other)
		if (ox - x - dx * along) ^ 2 + (oz - z - dz * along) ^ 2 <= reach * reach then
			table.insert(hit, other)
		end
	end
	RunState.emit(state, KIND.Roll, animal.id, angle)
	zap(state, hit, blast(state, Config.Traits.heavyPower), math.huge, angle)
end

local function charge(state: State)
	local top = Config.Dash.max + (state.mods.charges or 0)
	if state.combo % Config.Dash.comboPerCharge == 0 and state.charges < top then
		state.charges += 1
		RunState.emit(state, KIND.Charge, state.charges, 0)
	end
end

--- Procesa todo lo que ha caído (y lo que eso haga caer a su vez).
function RunBlows.settle(state: State)
	local index = 1
	while state.fallen[index] do
		local down = state.fallen[index]
		index += 1
		local animal = down.animal
		state.combo += 1
		if state.input.stats.special then
			state.meter = math.min(Config.Special.combo, state.meter + 1)
		end
		table.insert(state.knocked, { id = animal.id, t = state.t, combo = state.combo })
		RunState.emit(state, KIND.Knock, animal.id, state.combo)
		if state.engaged == animal.id then
			state.engaged = 0
		end
		charge(state)
		state.spin += state.mods.spinPerKnock or 0
		local trait = Traits.of(animal.species)
		if trait == "boom" then
			RunBlows.boom(state, animal.id, down.x, down.z, Config.Traits.boomRadius, Config.Traits.boomPower)
		elseif trait == "heavy" then
			roll(state, animal, down.x, down.z, down.angle)
		end
		local fuse = state.mods.fuse
		if fuse then
			RunBlows.boom(state, animal.id, down.x, down.z, 14, fuse)
		end
		local chain = state.input.stats.chain
		if chain > 0 then
			zap(state, around(state, down.x, down.z, 26, animal.id), blast(state, chain * 3), 2, down.angle)
		end
	end
	table.clear(state.fallen)
end

--- Un golpe de la peonza (o del animal empujado, `KIND.Carom`). `scale` multiplica
--- el daño. Devuelve false si lo ha esquivado.
function RunBlows.strike(state: State, animal: Types.Animal, angle: number, scale: number, carom: boolean): boolean
	local stats, mods, rng = state.input.stats, state.mods, state.input.rng
	local trait = Traits.of(animal.species)
	if trait == "dodge" and not carom and not state.dodged[animal.id] then
		state.dodged[animal.id] = true
		RunState.emit(state, KIND.Miss, animal.id, 0)
		return false
	end
	local critical = rng:chance(stats.crit)
	local first = state.damage[animal.id] == nil
	local amount = state.power
		* scale
		* strength(state)
		* (if critical then stats.critMult else 1)
		* (if first then stats.opener else 1)
	-- golpes gratis: la parte entera seguro, la fracción por probabilidad
	local multi = stats.multi + (if state.t < state.clonesUntil then Config.Pickups.cloneHits else 0)
	amount *= 1 + math.floor(multi) + (if rng:chance(multi % 1) then 1 else 0)
	amount *= 1 + (mods.echo or 0)
	local hammer = state.hammer and not carom
	if not carom then
		amount *= state.boost
		state.boost = 1
		state.hammer = state.hammer and not hammer
	end
	local cracked = false
	if trait == "shell" then
		local left = animal.shell or Config.Traits.shellHits
		if left > 0 then
			if left > (mods.shellSkip or 0) then
				amount *= Config.Traits.shellMult
				left -= 1
			end
			if left <= (mods.shellSkip or 0) then
				left = 0
				cracked = true
			end
			animal.shell = left
		end
	end
	amount = math.max(1, math.floor(amount * rng:range(0.92, 1.08) + 0.5))
	-- el martillazo multiplica el golpe de verdad, con su mínimo: si no, contra los
	-- duros no se notaría
	local real = atLeast(animal, amount, Config.Run.minHit) * (if hammer then Config.Special.hammer.hit else 1)
	RunState.emit(state, if carom then KIND.Carom elseif critical then KIND.Crit else KIND.Hit, animal.id, real)
	if cracked then
		state.cracks += 1
		RunState.emit(state, KIND.Crack, animal.id, 0)
	end
	local x, z = RunState.where(state, animal)
	wound(state, animal, real, angle)
	if hammer then
		quake(state, x, z, animal.id)
	end
	if stats.splash > 0 and not carom then
		zap(state, around(state, x, z, 17, animal.id), math.floor(amount * stats.splash + 0.5), 4, angle)
	end
	local every = mods.sparkEvery
	if every and state.hits > 0 and state.hits % every == 0 and not carom then
		zap(state, around(state, x, z, 22, animal.id), blast(state, 1), mods.sparkTargets or 2, angle)
	end
	return true
end

--- ¿Se ayuda a quien embiste? En la zona 1 y en las primeras tiradas (`stats.guide`,
--- que pone el servidor y viaja con la tirada: cliente y servidor calculan lo mismo).
function RunBlows.guided(state: State): boolean
	return state.zone == 1 or state.input.stats.guide == true
end

--- El golpazo de la embestida: no se esquiva y parte caparazones de una vez.
--- `tackle` = ¡PLACAJE!, la embestida dada justo antes de tocar.
function RunBlows.smash(state: State, animal: Types.Animal, angle: number, tackle: boolean)
	if not alive(state, animal) then
		return
	end
	local times = if tackle then Config.Dash.tackle else Config.Dash.damage
	local cracked = false
	if Traits.of(animal.species) == "shell" and (animal.shell or Config.Traits.shellHits) > 0 then
		animal.shell = 0
		cracked = true
		times = math.max(times, Config.Dash.shell)
	end
	state.dodged[animal.id] = true
	local hammer = state.hammer
	state.hammer = false
	local amount = math.floor(
		state.power * times * (1 + (state.mods.dashDamage or 0)) * strength(state) * state.input.rng:range(0.92, 1.08)
			+ 0.5
	)
	amount = atLeast(animal, amount, if RunBlows.guided(state) then Config.Dash.guidedHit else Config.Dash.minHit)
		* (if hammer then Config.Special.hammer.hit else 1)
	if cracked then
		state.cracks += 1
		RunState.emit(state, KIND.Crack, animal.id, 0)
	end
	if tackle then
		state.tackles += 1
		RunState.emit(state, KIND.Tackle, animal.id, amount)
	else
		state.smashes += 1
		RunState.emit(state, KIND.Smash, animal.id, amount)
	end
	local x, z = RunState.where(state, animal)
	wound(state, animal, amount, angle)
	if hammer then
		quake(state, x, z, animal.id)
	end
end

--- Toque en el aire a un volador: cuenta uno, pegue lo que pegue la peonza (el primero
--- que caza cada persona cae a la primera).
function RunBlows.air(state: State, animal: Types.Animal, angle: number)
	local first = state.input.stats.firstFlyer and not state.flew
	local amount = if first then animal.maxHp else 1
	RunState.emit(state, KIND.Air, animal.id, amount)
	wound(state, animal, amount, angle)
	state.flew = state.flew or not state.input.world.get(animal.id)
	RunBlows.settle(state)
end

--- Daño de un golpe al muro (y lo resta). Devuelve true si lo tira.
function RunBlows.wall(state: State, times: number): boolean
	local stats = state.input.stats
	local critical = state.input.rng:chance(stats.crit)
	local hammer = state.hammer
	if hammer then
		state.hammer = false
		times *= Config.Special.hammer.hit
	end
	local amount = math.floor(
		state.power
				* times
				* stats.wall
				* (1 + (state.mods.wall or 0))
				* strength(state)
				* (if critical then stats.critMult else 1)
				* state.input.rng:range(0.92, 1.08)
			+ 0.5
	)
	local real = math.min(state.wallHp, amount)
	state.wallHp -= real
	state.wallDamage += real
	RunState.emit(state, KIND.Wall, state.zone, amount)
	if hammer then
		quake(state, state.x, state.z, 0)
	end
	return state.wallHp <= 0
end

return RunBlows
