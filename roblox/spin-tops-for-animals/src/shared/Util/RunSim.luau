--!strict
--[[
	Una tirada, calculada por el SERVIDOR sobre la marcha (docs/PARTIDA.md §1-6).

	Rollo rugby: la peonza SÓLO avanza (rumbo a ±45°). El imán curva su trayectoria,
	cada golpe empuja al animal hacia delante y ella lo sigue hasta que cae. Al final
	de la zona carga contra el muro. El jugador interviene embistiendo.

		local state = RunSim.begin(input)
		RunSim.step(state, t)          -- calcula hasta pasar del instante t
		RunSim.dash(state, x, z)       -- pide embestida (sale en el siguiente tramo)
		local fresh = RunSim.drain(state)
		RunSim.run(input, pilot?)      -- entera de una vez, para bots y pruebas

	Pura y repetible: recibe el mundo, el reloj y el azar. El daño se aplica en el
	momento de calcularlo (World.hurt); el empujón, en Util/Herding.
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Traits = require(Shared.Traits)
local Types = require(Shared.Types)

local Contact = require(script.Parent.Contact)
local Herding = require(script.Parent.Herding)
local Pickups = require(script.Parent.Pickups)
local RunBlows = require(script.Parent.RunBlows)
local RunState = require(script.Parent.RunState)

export type World = RunState.World
export type Input = RunState.Input
export type Result = RunState.Result
export type State = RunState.State

local RunSim = {}

RunSim.KIND = RunState.KIND
--- Objetivos especiales que puede elegir el jugador
RunSim.FOCUS_AUTO = 0
RunSim.FOCUS_WALL = -1

local KIND = RunState.KIND
local cfg = Config.Run
local CONE = math.rad(cfg.cone)
--- cada cuántos studs corrige el rumbo
local STEP = 4
--- cuánto puede desviar la dirección un golpe
local GLANCE = math.rad(30)

local emit, where, radiusOf, animalRadius = RunState.emit, RunState.where, RunState.radius, RunState.animalRadius

local function speedOf(state: State): number
	return cfg.moveSpeed * state.input.stats.speed
end

--- Lo que tarda un golpe: el ritmo sube con la tirada.
local function pace(state: State): number
	return math.max(cfg.hitTimeMin, cfg.hitTime - state.hits * 0.0035) / state.input.stats.speed
end

local function magnetOf(state: State): number
	return state.input.stats.magnet * (1 + (state.mods.magnet or 0))
end

local function wallUp(state: State): boolean
	return state.zone >= state.unlocked and state.wallHp > 0
end

local function lengthOf(dx: number, dz: number): number
	return math.sqrt(dx * dx + dz * dz)
end

--- Recorta un destino a lo que hay: vallas y muro, sin pasar nunca del cono.
local function fit(state: State, x1: number, z1: number): (number, number)
	local wall = wallUp(state)
	local maxX, _, maxZ = Contact.bounds(state.zone, z1, radiusOf(state), wall)
	if wall and z1 > maxZ then
		local z = math.max(state.z, maxZ)
		x1 = state.x + (x1 - state.x) * (if z1 > state.z then (z - state.z) / (z1 - state.z) else 0)
		z1 = z
	end
	if math.abs(x1) > maxX then
		local ahead = z1 - state.z
		x1 = state.x + math.clamp(math.clamp(x1, -maxX, maxX) - state.x, -ahead, ahead)
	end
	return x1, z1
end

--- Ha cruzado a otra zona (muro ya roto).
local function enterZone(state: State)
	local zone = Herding.zoneAt(state.z)
	if zone > state.zone then
		state.zone = zone
		state.engaged = 0
		emit(state, KIND.Zone, zone, 0)
	end
end

--- Un punto de paso. Los tramos rectos a la misma velocidad se funden en uno.
local function waypoint(state: State)
	local events = state.events
	local count = #events
	local last, before = events[count], events[count - 1]
	if count > state.sent and before and last.kind == KIND.Move then
		local ax, az, at = last.x - before.x, last.z - before.z, last.t - before.t
		local bx, bz, bt = state.x - last.x, state.z - last.z, state.t - last.t
		if
			at > 0
			and bt > 0
			and math.abs(ax * bz - az * bx) < 0.02
			and ax * bx + az * bz > 0
			and math.abs(lengthOf(ax, az) / at - lengthOf(bx, bz) / bt) < 1
		then
			table.remove(events)
		end
	end
	emit(state, KIND.Move, 0, 0)
end

----- recargas y champiñones -----

local function apply(state: State, class: number, key: number)
	local p = Config.Pickups
	emit(state, KIND.Pickup, key, class)
	state.pickups += 1
	local name = Pickups.CLASSES[class]
	if name == "battery" then
		local most = state.input.stats.spin
		state.spin = math.min(state.spin + most * p.battery, most * (1 + p.battery))
	elseif name == "giant" then
		state.giantUntil = state.t + p.giantTime
	elseif name == "bomb" then
		RunBlows.boom(state, 0, state.x, state.z, p.bombRadius, p.bombPower)
	elseif name == "clones" then
		state.clonesUntil = state.t + p.cloneTime
	end
	-- las monedas las paga quien llama (Runs)
end

--- Recoge lo que haya en el tramo hasta (x1, z1), sólo hasta la fracción `upto`.
local function collect(state: State, x1: number, z1: number, time: number, upto: number)
	local x0, z0, t0 = state.x, state.z, state.t
	local turn = Pickups.turnAt(state.input.now + t0)
	local list = Pickups.at(state.zone, turn)
	if (state.mods.coins or 0) > 0 then
		table.insert(list, Pickups.extra(state.zone, turn))
	end
	local reach = radiusOf(state) + Contact.PICKUP_RADIUS + (state.mods.pull or 0)
	type Found = { key: number, class: number, f: number }
	local found: { Found } = {}
	for _, pickup in list do
		if not state.taken[pickup.key] then
			local f: number? = 0
			if (pickup.x - x0) ^ 2 + (pickup.z - z0) ^ 2 > reach * reach then
				local _, _, hit = Contact.sweep(x0, z0, x1, z1, pickup.x, pickup.z, reach)
				f = hit
			end
			if f and f <= upto then
				table.insert(found, { key = pickup.key, class = pickup.class, f = f })
			end
		end
	end
	table.sort(found, function(a: Found, b: Found)
		return a.f < b.f
	end)
	for _, entry in found do
		state.taken[entry.key] = true
		if state.input.world.take(entry.key) then
			state.x, state.z, state.t = x0 + (x1 - x0) * entry.f, z0 + (z1 - z0) * entry.f, t0 + time * entry.f
			apply(state, entry.class, entry.key)
		end
	end
	state.x, state.z, state.t = x0, z0, t0
end

--- Fracción del tramo en la que toca a ese animal (que también se mueve), o nil.
local function meets(state: State, animal: Types.Animal, x1: number, z1: number, time: number): number?
	local reach = radiusOf(state) + animalRadius(animal)
	local ax, az = where(state, animal, state.t + time / 2)
	local _, _, f = Contact.sweep(state.x, state.z, x1, z1, ax, az, reach)
	if f then
		ax, az = where(state, animal, state.t + time * f)
		local _, _, again = Contact.sweep(state.x, state.z, x1, z1, ax, az, reach)
		return again
	end
	return nil
end

--- Va en línea recta hasta (x1, z1) en `time` s y se para en lo primero que toque.
local function go(state: State, x1: number, z1: number, time: number): (Types.Animal?, Types.Bumper?)
	local animal: Types.Animal? = nil
	local bumper: Types.Bumper? = nil
	local upto: number = 1
	for _, other in state.input.world.inZone(state.zone) do
		if not state.skipped[other.id] then
			local f = meets(state, other, x1, z1, time)
			if f and f < upto then
				animal, upto = other, f
			end
		end
	end
	local reach = radiusOf(state) + Contact.BUMPER_RADIUS
	for _, other in Pickups.bumpers(state.zone) do
		local _, _, f = Contact.sweep(state.x, state.z, x1, z1, other.x, other.z, reach)
		if f and f <= upto then
			animal, bumper, upto = nil, other, f
		end
	end
	collect(state, x1, z1, time, upto)
	local dx, dz = (x1 - state.x) * upto, (z1 - state.z) * upto
	state.x += dx
	state.z += dz
	state.t += time * upto
	state.spin -= lengthOf(dx, dz) * cfg.travelCost
	return animal, bumper
end

--- Salta hacia delante por encima de lo que haya (champiñón o saltarín).
local function hop(state: State, angle: number, length: number, rush: number)
	local x1, z1 = fit(state, state.x + math.sin(angle) * length, state.z + math.cos(angle) * length)
	local distance = lengthOf(x1 - state.x, z1 - state.z)
	if distance < 0.1 then
		return
	end
	state.heading = math.atan2(x1 - state.x, z1 - state.z)
	state.x, state.z = x1, z1
	state.t += distance / (speedOf(state) * rush)
	state.spin -= distance * cfg.travelCost
	waypoint(state)
	enterZone(state)
end

local function bounce(state: State, bumper: Types.Bumper)
	local p = Config.Pickups
	emit(state, KIND.Bumper, bumper.id, 0)
	state.engaged = 0
	state.boost = p.bumperBoost
	if state.bumps < p.bumperMax then
		state.bumps += 1
		state.spin += p.bumperSpin
	end
	local side = if state.x > bumper.x + 0.2
		then 1
		elseif state.x < bumper.x - 0.2 then -1
		elseif state.input.rng:chance(0.5) then 1
		else -1
	local length = math.max(p.bumperReach, 2 * (radiusOf(state) + Contact.BUMPER_RADIUS) + 3)
	hop(state, side * math.rad(cfg.exit), length, 1.6)
end

----- objetivos -----

local function needed(state: State, animal: Types.Animal): number
	local each = state.power * (1 + state.input.stats.multi)
	local hits = animal.hp / each
	if Traits.of(animal.species) == "shell" and (animal.shell or 1) > 0 then
		hits += 2
	end
	return hits
end

--- El mejor animal que queda POR DELANTE: cerca, casi en línea, en manada y vencible.
local function target(state: State): Types.Animal?
	local focus = state.input.focus
	if focus == RunSim.FOCUS_WALL then
		return nil
	end
	local list = state.input.world.inZone(state.zone)
	local xs: { number }, zs: { number } = {}, {}
	for index, animal in list do
		xs[index], zs[index] = where(state, animal, state.t + 0.15)
	end
	local r = radiusOf(state)
	local reach = cfg.reach + magnetOf(state)
	local limit = math.min(cfg.patience, state.spin / state.input.stats.hitCost + 1)
	local best: Types.Animal? = nil
	local bestScore = math.huge
	for index, animal in list do
		if not state.skipped[animal.id] then
			local dx, dz = xs[index] - state.x, zs[index] - state.z
			local size = r + animalRadius(animal)
			if dz > size * 0.5 and math.abs(dx) <= dz + size * 0.6 then
				if animal.id == focus then
					return animal
				end
				local distance = lengthOf(dx, dz)
				if distance - size <= reach and needed(state, animal) <= limit then
					local company = 0
					for other = 1, #list do
						if (xs[other] - xs[index]) ^ 2 + (zs[other] - zs[index]) ^ 2 < 144 then
							company += 1
						end
					end
					local score = distance + math.abs(math.atan2(dx, dz) - state.heading) * 16 - company * 5
					if score < bestScore then
						best, bestScore = animal, score
					end
				end
			end
		end
	end
	return best
end

----- placaje -----

--- Cuánto puede avanzar un animal empujado, y con quién choca si choca con otro.
local function room(state: State, animal: Types.Animal, angle: number, want: number): (number, Types.Animal?)
	if want <= 0 then
		return 0, nil
	end
	local x, z = where(state, animal)
	local ar = animalRadius(animal)
	local x1, z1 = x + math.sin(angle) * want, z + math.cos(angle) * want
	local upto: number = 1
	local other: Types.Animal? = nil
	for _, near in state.input.world.inZone(state.zone) do
		if near.id ~= animal.id then
			local ox, oz = where(state, near)
			local _, _, f = Contact.sweep(x, z, x1, z1, ox, oz, ar + animalRadius(near))
			if f and f < upto then
				other, upto = near, f
			end
		end
	end
	for _, bumper in Pickups.bumpers(state.zone) do
		local _, _, f = Contact.sweep(x, z, x1, z1, bumper.x, bumper.z, ar + Contact.BUMPER_RADIUS)
		if f and f < upto then
			other, upto = nil, f
		end
	end
	local face = if wallUp(state) then Contact.wallFace(state.zone) else Herding.zoneStart(state.zone + 1) - 4
	local side = Contact.FENCE_X - ar
	if z1 > z and z + (z1 - z) * upto > face - ar then
		other, upto = nil, math.max(0, (face - ar - z) / (z1 - z))
	end
	if x1 ~= x and math.abs(x + (x1 - x) * upto) > side then
		other, upto = nil, math.max(0, (math.sign(x1 - x) * side - x) / (x1 - x))
	end
	return want * upto, other
end

local function shoveAlong(state: State, animal: Types.Animal, angle: number, distance: number)
	RunState.push(state, animal, math.sin(angle) * distance, math.cos(angle) * distance)
end

--- Los bordes se han tocado: golpea, empuja y, si hay alguien detrás, carambola.
local function tackle(state: State, animal: Types.Animal)
	local world = state.input.world
	local stats = state.input.stats
	local ar = animalRadius(animal)
	local reach = radiusOf(state) + ar
	local ax, az = where(state, animal)
	if math.abs(lengthOf(ax - state.x, az - state.z) - reach) > 0.2 then
		RunState.touch(state, animal)
		ax, az = where(state, animal)
	end
	local toward = math.atan2(ax - state.x, az - state.z)
	local angle = math.clamp(state.heading + math.clamp(toward - state.heading, -GLANCE, GLANCE), -CONE, CONE)
	state.heading = angle
	if state.engaged ~= animal.id then
		state.engaged, state.tackles = animal.id, 0
	end
	state.tackles += 1
	state.hits += 1
	state.spin -= stats.hitCost
	local trait = Traits.of(animal.species)
	local want = 0
	if trait ~= "bouncy" then
		want = math.clamp(cfg.push / ar, cfg.pushMin, cfg.pushMax) * (1 + (state.mods.push or 0))
	end
	local free, other = room(state, animal, angle, want)
	local squashed = want > 0 and free < cfg.pushMin * 0.6
	local landed = RunBlows.strike(state, animal, angle, if squashed then 1 + cfg.squash else 1, false)
	if not landed then
		-- esquiva de un salto hacia un lado
		local side = if ax >= state.x then 1 else -1
		RunState.push(state, animal, side * 4.5, 1.5)
		state.engaged = 0
	elseif world.get(animal.id) then
		shoveAlong(state, animal, angle, free)
		if other then
			local scale = cfg.caromDamage * (1 + (state.mods.carom or 0))
			if RunBlows.strike(state, other, angle, scale, true) and world.get(other.id) then
				shoveAlong(state, other, angle, (room(state, other, angle, (want - free) * 0.7 + 1)))
			end
		end
	end
	if trait == "bouncy" and landed then
		local t = Config.Traits
		state.engaged = 0
		if state.bounces < t.bouncyMax then
			state.bounces += 1
			state.spin += t.bouncySpin
		end
		hop(state, angle, reach * 2 + 14, t.bouncyReach)
	end
	if state.engaged == animal.id and state.tackles >= cfg.patience + 2 and state.input.focus ~= animal.id then
		-- se da por vencida: la siguiente vez se lo quita de encima sin golpearlo
		state.skipped[animal.id] = true
		state.engaged = 0
	end
	RunBlows.settle(state)
	if not world.get(animal.id) or state.engaged ~= animal.id then
		-- sale desviada hacia delante, buscando al siguiente
		local exit = math.rad(cfg.exit)
		local nextOne = target(state)
		local turn = state.input.rng:range(-exit, exit)
		if nextOne then
			local nx, nz = where(state, nextOne)
			turn = math.clamp(math.atan2(nx - state.x, nz - state.z), -exit, exit)
		end
		state.heading = turn
		state.t += pace(state) / 2
	end
end

--- Sigue al animal que va empujando hasta volver a tocarlo, un golpe después.
local function follow(state: State, animal: Types.Animal)
	local beat = pace(state)
	local t0 = state.t
	local reach = radiusOf(state) + animalRadius(animal)
	local ax, az = where(state, animal, t0 + beat)
	local dx, dz = ax - state.x, az - state.z
	local distance = lengthOf(dx, dz)
	local angle = math.atan2(dx, dz)
	if dz <= 0 or math.abs(angle) > CONE or distance > reach + 14 then
		state.engaged = 0
		return
	end
	if distance > reach + 0.05 then
		state.heading = angle
		local k = (distance - reach) / distance
		local x1, z1 = fit(state, state.x + dx * k, state.z + dz * k)
		local other, bumper = go(state, x1, z1, beat)
		if bumper then
			bounce(state, bumper)
			return
		elseif other and other ~= animal then
			tackle(state, other)
			return
		end
		enterZone(state)
	end
	state.t = math.max(state.t, t0 + beat)
	tackle(state, animal)
end

--- Sin nadie entre manos: corrige el rumbo un poco y avanza un tramo.
local function drive(state: State)
	local goal = target(state)
	local length = STEP
	local desired = math.atan2(-state.x * 0.5, 30)
	if goal then
		local ax, az = where(state, goal)
		local distance = lengthOf(ax - state.x, az - state.z)
		ax, az = where(state, goal, state.t + distance / speedOf(state))
		desired = math.atan2(ax - state.x, az - state.z)
		length = math.clamp(distance, 1.5, STEP)
	end
	-- gira poco a poco: tope por stud
	local turn = math.rad(cfg.turn + cfg.turnPerMagnet * magnetOf(state)) * length
	state.heading = math.clamp(state.heading + math.clamp(desired - state.heading, -turn, turn), -CONE, CONE)
	local x1 = state.x + math.sin(state.heading) * length
	local z1 = state.z + math.cos(state.heading) * length
	local maxX = Contact.bounds(state.zone, z1, radiusOf(state), wallUp(state))
	if math.abs(x1) > maxX then
		-- la valla la devuelve hacia dentro sin perder avance
		state.heading = -math.sign(x1) * math.abs(state.heading)
	end
	x1, z1 = fit(state, x1, z1)
	local distance = lengthOf(x1 - state.x, z1 - state.z)
	if distance > 0.05 then
		local animal, bumper = go(state, x1, z1, distance / speedOf(state))
		if animal then
			tackle(state, animal)
			return
		elseif bumper then
			bounce(state, bumper)
			return
		end
		waypoint(state)
		enterZone(state)
	end
	if wallUp(state) and state.z >= Contact.wallFace(state.zone) - radiusOf(state) - 0.05 then
		state.ramming = true
	elseif not wallUp(state) and state.zone >= Config.World.zones and state.z >= Contact.wallFace(state.zone) then
		state.spin = 0
		state.revived, state.revivedCard = true, true
	end
end

----- muro -----

local function finish(state: State)
	emit(state, KIND.End, 0, 0)
	state.done = true
	state.duration = state.t + cfg.endTime
end

local function broke(state: State)
	table.insert(state.broken, { zone = state.zone, t = state.t })
	emit(state, KIND.Break, state.zone, 0)
	state.ramming = false
	state.heading = 0
	if state.zone >= Config.World.zones then
		finish(state)
		return
	end
	state.unlocked = state.zone + 1
	state.wallHp = state.input.wallHpOf(state.unlocked)
end

--- Carga como un carnero: golpe, un paso atrás y otra vez.
local function ram(state: State)
	local beat = pace(state)
	state.engaged = 0
	state.hits += 1
	state.spin -= state.input.stats.hitCost
	if RunBlows.wall(state, 1) then
		broke(state)
		state.t += beat
		return
	end
	local z = state.z
	state.t += beat / 2
	state.z = z - cfg.ramBack
	emit(state, KIND.Move, 0, 0)
	state.t += beat / 2
	state.z = z
end

----- embestida -----

local function braking(animal: Types.Animal): boolean
	return animal.size >= 3 or (Traits.of(animal.species) == "shell" and (animal.shell or Config.Traits.shellHits) > 0)
end

--- La embestida: recta, atravesando. La frenan los enormes, los caparazones y el muro.
local function lunge(state: State, wanted: { x: number, z: number })
	local d = Config.Dash
	local world = state.input.world
	state.charges -= 1
	state.dashes += 1
	state.engaged = 0
	state.ramming = false
	local dx, dz = wanted.x - state.x, wanted.z - state.z
	-- detrás o al lado sale por el borde del cono
	local angle = math.clamp(math.atan2(dx, math.max(0, dz)), -CONE, CONE)
	local left = math.clamp(lengthOf(dx, dz) + d.follow, d.min, d.reach)
	local speed = speedOf(state) * d.speed
	state.heading = angle
	emit(state, KIND.Dash, state.charges, angle)
	state.dashing = true
	local before = state.combo
	local passed: { [number]: boolean } = {}
	local jumped: { [number]: boolean } = {}
	while left > 0.1 and not state.done do
		local r = radiusOf(state)
		local length = math.min(left, 6)
		left -= length
		local x1 = state.x + math.sin(state.heading) * length
		local z1 = state.z + math.cos(state.heading) * length
		local maxX = Contact.bounds(state.zone, z1, r, wallUp(state))
		if math.abs(x1) > maxX then
			state.heading = -math.sign(x1) * math.abs(state.heading)
		end
		x1, z1 = fit(state, x1, z1)
		local x0, z0, t0 = state.x, state.z, state.t
		local time = lengthOf(x1 - x0, z1 - z0) / speed
		type Met = { animal: Types.Animal?, bumper: Types.Bumper?, f: number }
		local met: { Met } = {}
		for _, animal in world.inZone(state.zone) do
			if not passed[animal.id] then
				local f = meets(state, animal, x1, z1, time)
				if f then
					table.insert(met, { animal = animal, f = f })
				end
			end
		end
		for _, bumper in Pickups.bumpers(state.zone) do
			if not jumped[bumper.id] then
				local _, _, f = Contact.sweep(x0, z0, x1, z1, bumper.x, bumper.z, r + Contact.BUMPER_RADIUS)
				if f then
					table.insert(met, { bumper = bumper, f = f })
				end
			end
		end
		table.sort(met, function(a: Met, b: Met)
			return a.f < b.f
		end)
		local upto: number = 1
		for _, entry in met do
			state.x, state.z, state.t = x0 + (x1 - x0) * entry.f, z0 + (z1 - z0) * entry.f, t0 + time * entry.f
			local animal = entry.animal
			if entry.bumper then
				-- pasa por encima
				jumped[entry.bumper.id] = true
				emit(state, KIND.Bumper, entry.bumper.id, 0)
				state.boost = Config.Pickups.bumperBoost
			elseif animal and world.get(animal.id) then
				passed[animal.id] = true
				local stops = braking(animal)
				RunBlows.smash(state, animal, state.heading)
				RunBlows.settle(state)
				if world.get(animal.id) then
					shoveAlong(state, animal, state.heading, (room(state, animal, state.heading, 4)))
				end
				if stops then
					upto, left = entry.f, 0
					break
				end
			end
		end
		state.x, state.z, state.t = x0, z0, t0
		collect(state, x1, z1, time, upto)
		state.x, state.z, state.t = x0 + (x1 - x0) * upto, z0 + (z1 - z0) * upto, t0 + time * upto
		RunBlows.settle(state)
		if upto == 1 and wallUp(state) and state.z >= Contact.wallFace(state.zone) - radiusOf(state) - 0.05 then
			left = 0
			if RunBlows.wall(state, d.wall * (1 + (state.mods.dashDamage or 0))) then
				broke(state)
			end
		end
		if not state.done then
			enterZone(state)
		end
	end
	if state.combo - before >= d.strike then
		state.strikes += 1
	end
	state.dashing = false
	if not state.done then
		emit(state, KIND.Move, 0, 0)
	end
end

----- el reloj -----

local function revive(state: State): boolean
	local part = 0
	if not state.revived and state.input.stats.revive > 0 then
		state.revived = true
		part = state.input.stats.revive
	elseif not state.revivedCard and (state.mods.revive or 0) > 0 then
		state.revivedCard = true
		part = state.mods.revive or 0
	else
		return false
	end
	state.spin = state.input.stats.spin * part
	state.t += 0.3
	emit(state, KIND.Revive, 0, 0)
	return true
end

--- Un paso de la tirada: siempre deja el reloj más adelante.
local function act(state: State)
	local t0 = state.t
	local wanted = state.wanted
	if state.t >= cfg.maxTime - cfg.endTime or #state.events >= cfg.maxEvents then
		finish(state)
	elseif wanted then
		state.wanted = nil
		lunge(state, wanted)
	elseif state.spin <= 0 then
		if not revive(state) then
			finish(state)
		end
	elseif state.ramming and wallUp(state) then
		ram(state)
	else
		local animal = if state.engaged > 0 then state.input.world.get(state.engaged) else nil
		if animal and animal.zone == state.zone then
			follow(state, animal)
		else
			state.engaged = 0
			drive(state)
		end
	end
	if not state.done then
		RunBlows.settle(state)
		if state.t - t0 < 0.005 then
			state.t = t0 + 0.02
		end
	end
end

function RunSim.begin(input: Input): State
	local mods: Types.Mods = input.mods or {}
	local zone = input.startZone
	local state: State = {
		input = input,
		mods = mods,
		events = {},
		sent = 0,
		done = false,
		duration = 0,
		t = cfg.launchTime / input.stats.speed,
		x = 0,
		z = Herding.zoneStart(zone) + 6,
		heading = 0,
		zone = zone,
		spin = input.stats.spin,
		power = input.stats.power * input.launch,
		unlocked = input.unlocked,
		wallHp = input.wallHp,
		wallDamage = 0,
		ramming = false,
		damage = {},
		knocked = {},
		broken = {},
		hits = 0,
		combo = 0,
		charges = Config.Dash.start + (mods.charges or 0),
		wanted = nil,
		dashing = false,
		engaged = 0,
		tackles = 0,
		skipped = {},
		dodged = {},
		taken = {},
		fallen = {},
		revived = false,
		revivedCard = false,
		giantUntil = 0,
		clonesUntil = 0,
		boost = 1,
		bumps = 0,
		bounces = 0,
		smashes = 0,
		cracks = 0,
		strikes = 0,
		pickups = 0,
		dashes = 0,
	}
	local side = Contact.PILLAR_X - radiusOf(state)
	state.x = math.clamp(input.startX, -side, side)
	emit(state, KIND.Zone, zone, 0)
	return state
end

--- Calcula tramos enteros hasta pasar de `untilT` (o hasta que la peonza cae).
function RunSim.step(state: State, untilT: number)
	while not state.done and state.t < untilT do
		act(state)
	end
end

--- Pide una embestida hacia (x, z). Sale al empezar el siguiente tramo.
function RunSim.dash(state: State, x: number, z: number): boolean
	-- x ~= x sólo si es NaN
	if state.done or state.wanted or state.charges <= 0 or x ~= x or z ~= z then
		return false
	end
	state.wanted = { x = x, z = z }
	return true
end

--- Los sucesos nuevos desde la última vez.
function RunSim.drain(state: State): { Types.RunEvent }
	local fresh: { Types.RunEvent } = {}
	table.move(state.events, state.sent + 1, #state.events, 1, fresh)
	state.sent = #state.events
	return fresh
end

function RunSim.result(state: State): Result
	return {
		events = state.events,
		damage = state.damage,
		knocked = state.knocked,
		unlocked = state.unlocked,
		wallHp = state.wallHp,
		wallDamage = state.wallDamage,
		broken = state.broken,
		distance = state.z - Config.World.laneStart,
		duration = state.duration,
		hits = state.hits,
		combo = state.combo,
		smashes = state.smashes,
		cracks = state.cracks,
		strikes = state.strikes,
		pickups = state.pickups,
		dashes = state.dashes,
	}
end

--- La tirada entera. `pilot` puede pedir embestidas por el camino.
function RunSim.run(input: Input, pilot: ((state: State) -> ())?): Result
	local state = RunSim.begin(input)
	while not state.done do
		if pilot then
			pilot(state)
		end
		RunSim.step(state, state.t + 0.2)
	end
	return RunSim.result(state)
end

--- A qué embestiría alguien con buen ojo: recarga > manada > caparazón > recto.
--- (Para bots y órdenes de prueba.)
function RunSim.aim(state: State): (number, number)
	local function ahead(x: number, z: number): boolean
		local dx, dz = x - state.x, z - state.z
		return dz > 4 and math.abs(dx) <= dz and lengthOf(dx, dz) <= Config.Dash.reach - 6
	end
	for _, pickup in Pickups.at(state.zone, Pickups.turnAt(state.input.now + state.t)) do
		if not state.taken[pickup.key] and ahead(pickup.x, pickup.z) then
			return pickup.x, pickup.z
		end
	end
	local bestX, bestZ, bestScore = state.x, state.z + 40, 0
	local list = state.input.world.inZone(state.zone)
	for _, animal in list do
		local x, z = where(state, animal)
		if ahead(x, z) then
			local score = if braking(animal) then 1.5 else 1
			for _, other in list do
				local ox, oz = where(state, other)
				if (ox - x) ^ 2 + (oz - z) ^ 2 < 100 then
					score += 1
				end
			end
			if score > bestScore then
				bestX, bestZ, bestScore = x, z, score
			end
		end
	end
	return bestX, bestZ
end

--- Órdenes de prueba: cargas de más y forzar una recarga donde esté.
function RunSim.give(state: State, charges: number)
	state.charges = math.clamp(state.charges + charges, 0, Config.Dash.max + (state.mods.charges or 0))
	emit(state, KIND.Charge, state.charges, 0)
end

function RunSim.force(state: State, class: number)
	if not state.done and Pickups.CLASSES[class] then
		apply(state, class, Pickups.key(state.zone, Pickups.turnAt(state.input.now + state.t), 1))
		RunBlows.settle(state)
	end
end

--- Fuerza del lanzamiento → multiplicador de daño, y si ha sido perfecto.
function RunSim.launchMult(power: number): (number, boolean)
	if power >= cfg.perfectMin and power <= cfg.perfectMax then
		return cfg.perfectMult, true
	end
	-- pasarse castiga un poco menos que quedarse corto
	local value = if power > cfg.perfectMax then 1 else 0.6 + 0.45 * (power / cfg.perfectMin)
	return value, false
end

return RunSim
