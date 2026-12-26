--!strict
--[[
	La tirada, a pasos fijos de 1/20 s (docs/PARTIDA.md §1-6). La MISMA función
	calcula en el servidor (con Config.Run.lag de retraso; sólo él paga) y en el
	cliente que conduce (al momento, con su propio World).

	PARA LA VISTA (peonza propia):
		-- `Run` trae (userId, peonza, startedAt, zona, startX, perfecto, lote,
		--  semilla, { stats, launch, unlocked, wallHp, focus, mods })
		local state = RunSim.begin({ ... , now = startedAt, startZone = zona,
			startX = startX, rng = Rng.new(semilla), top = peonza, world = miMundo })
		RunSim.step(state, hora - startedAt)          -- cada fotograma
		RunSim.steer(state, state.tick, wheel)        -- al tocar; nil = piloto
		Net.fire("Steer", paso, RunSim.wire(wheel))   -- paso = state.tick de antes
		RunSim.dash(state, x, z, state.tick)          -- y Net.fire("Dash", x, z, paso)
		RunSim.drain(state)                           -- sucesos para pintar y sonar
		RunSim.at(state, t)                           -- dónde está en el instante t
		RunSim.correct(state, ev.t, ev.x, ev.z)       -- con cada suceso confirmado
	El que no conduce no calcula nada: pinta lo que llega por `RunMore`.
	El mundo del cliente necesita: inZone, get, hurt (vida del servidor menos sus
	golpes sin confirmar) y take (true si no la tiene cogida). El simulador empuja
	los animales con Herding.push: de la peonza propia NO apliques los sucesos Push
	que confirme el servidor (ya están aplicados). El volante lo suelta el cliente
	(nil) tras Config.Drive.release s sin tocar.

	Determinista: mismo mundo + mismo volante + misma semilla = mismos sucesos.
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Traits = require(Shared.Traits)
local Types = require(Shared.Types)

local Contact = require(script.Parent.Contact)
local Herding = require(script.Parent.Herding)
local Pickups = require(script.Parent.Pickups)
local RunBlows = require(script.Parent.RunBlows)
local RunPilot = require(script.Parent.RunPilot)
local RunSpecials = require(script.Parent.RunSpecials)
local RunState = require(script.Parent.RunState)

export type World = RunState.World
export type Input = RunState.Input
export type Result = RunState.Result
export type State = RunState.State
export type Rules = RunState.Rules

local RunSim = {}

RunSim.KIND = RunState.KIND
--- Objetivos especiales que puede elegir el jugador
RunSim.FOCUS_AUTO = 0
RunSim.FOCUS_WALL = -1
--- Segundos de cada paso
RunSim.STEP = Config.Drive.step

local KIND = RunState.KIND
local cfg = Config.Run
local DT = Config.Drive.step
local CONE = math.rad(cfg.cone)
--- cuánto puede desviar la dirección un golpe
local GLANCE = math.rad(30)

local emit, where, radiusOf, animalRadius = RunState.emit, RunState.where, RunState.radius, RunState.animalRadius

local function speedOf(state: State): number
	return cfg.moveSpeed
		* state.input.stats.speed
		* state.rules.speed
		* (if state.mud then Config.Pickups.mudSlow else 1)
end

--- Lo que tarda un golpe: el ritmo sube con la tirada.
local function pace(state: State): number
	return math.max(cfg.hitTimeMin, cfg.hitTime - state.hits * 0.0035) / state.input.stats.speed
end

local function wallUp(state: State): boolean
	return state.zone >= state.unlocked and state.wallHp > 0
end

local function lengthOf(dx: number, dz: number): number
	return math.sqrt(dx * dx + dz * dz)
end

--- Adónde llega avanzando `length` con el rumbo actual: las vallas la devuelven
--- hacia dentro sin perder avance y el muro la para.
local function ahead(state: State, length: number): (number, number)
	local r = radiusOf(state)
	local wall = wallUp(state)
	local x1 = state.x + math.sin(state.heading) * length
	local z1 = state.z + math.cos(state.heading) * length
	local wind = state.rules.wind
	if wind ~= 0 then
		-- el viento la empuja de lado, pero sin sacarla del cono
		local forward = z1 - state.z
		x1 = state.x + math.clamp(x1 - state.x + wind * length / speedOf(state), -forward, forward)
	end
	local maxX, _, maxZ = Contact.bounds(state.zone, z1, r, wall)
	if math.abs(x1) > maxX then
		state.heading = -math.sign(x1) * math.abs(state.heading)
		x1 = state.x + math.sin(state.heading) * length
		if math.abs(x1) > maxX then
			local forward = z1 - state.z
			x1 = state.x + math.clamp(math.clamp(x1, -maxX, maxX) - state.x, -forward, forward)
		end
	end
	if wall and z1 > maxZ then
		local z = math.max(state.z, maxZ)
		x1 = state.x + (x1 - state.x) * (if z1 > state.z then (z - state.z) / (z1 - state.z) else 0)
		z1 = z
	end
	return x1, z1
end

local function atWall(state: State): boolean
	return wallUp(state) and state.z >= Contact.wallFace(state.zone) - radiusOf(state) - 0.05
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

local function finish(state: State)
	state.flight, state.lunge = nil, nil
	emit(state, KIND.End, 0, 0)
	state.done = true
	state.duration = state.t + cfg.endTime
end

----- recargas -----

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

type Met = { animal: Types.Animal?, bumper: Types.Bumper?, pickup: Types.Pickup?, f: number }

local function byFraction(a: Met, b: Met): boolean
	return a.f < b.f
end

--- Las recargas que pilla el tramo hasta (x1, z1), añadidas a `met`.
local function pickupsIn(state: State, x1: number, z1: number, met: { Met })
	local turn = Pickups.turnAt(state.input.now + state.t)
	local list = Pickups.at(state.zone, turn)
	if (state.mods.coins or 0) > 0 then
		table.insert(list, Pickups.extra(state.zone, turn))
	end
	local reach = radiusOf(state) + Contact.PICKUP_RADIUS + (state.mods.pull or 0)
	for _, pickup in list do
		if not state.taken[pickup.key] then
			local f: number? = 0
			if (pickup.x - state.x) ^ 2 + (pickup.z - state.z) ^ 2 > reach * reach then
				local _, _, hit = Contact.sweep(state.x, state.z, x1, z1, pickup.x, pickup.z, reach)
				f = hit
			end
			if f then
				table.insert(met, { pickup = pickup, f = f :: number })
			end
		end
	end
end

local function grab(state: State, pickup: Types.Pickup)
	state.taken[pickup.key] = true
	if state.input.world.take(pickup.key) then
		apply(state, pickup.class, pickup.key)
	end
end

--- Recoge, por orden, lo que haya en el tramo hasta la fracción `upto`.
local function collect(state: State, x1: number, z1: number, time: number, upto: number)
	local x0, z0, t0 = state.x, state.z, state.t
	local met: { Met } = {}
	pickupsIn(state, x1, z1, met)
	table.sort(met, byFraction)
	for _, entry in met do
		if entry.f <= upto then
			state.x, state.z, state.t = x0 + (x1 - x0) * entry.f, z0 + (z1 - z0) * entry.f, t0 + time * entry.f
			grab(state, entry.pickup :: Types.Pickup)
		end
	end
	state.x, state.z, state.t = x0, z0, t0
end

----- choques -----

--- Fracción del tramo en la que toca a ese animal (que también se mueve), o nil.
local function meets(state: State, animal: Types.Animal, x1: number, z1: number, time: number, extra: number?): number?
	local reach = radiusOf(state) + animalRadius(animal) + (extra or 0)
	local ax, az = where(state, animal, state.t + time / 2)
	local _, _, f = Contact.sweep(state.x, state.z, x1, z1, ax, az, reach)
	if f then
		ax, az = where(state, animal, state.t + time * f)
		local _, _, again = Contact.sweep(state.x, state.z, x1, z1, ax, az, reach)
		return again
	end
	return nil
end

--- Cuánto puede avanzar un animal empujado, y con quién choca si choca con otro.
local function room(state: State, animal: Types.Animal, angle: number, want: number): (number, Types.Animal?)
	if want <= 0 then
		return 0, nil
	end
	local x, z = where(state, animal)
	local ar = animalRadius(animal)
	local dx, dz = math.sin(angle) * want, math.cos(angle) * want
	local upto: number = 1
	local other: Types.Animal? = nil
	for _, near in state.input.world.inZone(state.zone) do
		if near.id ~= animal.id then
			local ox, oz = where(state, near)
			local _, _, f = Contact.sweep(x, z, x + dx, z + dz, ox, oz, ar + animalRadius(near))
			if f and f < upto then
				other = near
				upto = f :: number
			end
		end
	end
	for _, bumper in Pickups.bumpers(state.zone) do
		local _, _, f = Contact.sweep(x, z, x + dx, z + dz, bumper.x, bumper.z, ar + Contact.BUMPER_RADIUS)
		if f and f < upto then
			other = nil
			upto = f :: number
		end
	end
	local face = if wallUp(state) then Contact.wallFace(state.zone) else Herding.zoneStart(state.zone + 1) - 4
	local side = Contact.FENCE_X - ar
	if dz > 0 and z + dz * upto > face - ar then
		other = nil
		upto = math.max(0, (face - ar - z) / dz)
	end
	if dx ~= 0 and math.abs(x + dx * upto) > side then
		other = nil
		upto = math.max(0, (math.sign(dx) * side - x) / dx)
	end
	return want * upto, other
end

local function shove(state: State, animal: Types.Animal, angle: number, distance: number)
	RunState.push(state, animal, math.sin(angle) * distance, math.cos(angle) * distance)
end

local function fly(state: State, angle: number, length: number, speed: number, ramp: boolean)
	state.heading = angle
	state.flight = {
		vx = math.sin(angle) * speed,
		vz = math.cos(angle) * speed,
		left = length / speed,
		ramp = ramp,
	}
	state.engaged = 0
end

local function bounce(state: State, bumper: Types.Bumper)
	local p = Config.Pickups
	emit(state, KIND.Bumper, bumper.id, 0)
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
	fly(state, side * math.rad(cfg.exit), length, speedOf(state) * 1.6, false)
end

--- Los bordes se tocan: golpea, empuja y, si hay alguien detrás, carambola.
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
	if state.engaged ~= animal.id then
		state.engaged, state.presses = animal.id, 0
	end
	state.presses += 1
	state.hits += 1
	state.spin -= stats.hitCost * state.rules.spinCost
	state.hitAt[animal.id] = state.t + pace(state)
	local trait = Traits.of(animal.species)
	-- sólo rebota si la golpea con fuerza: sin ella es un animal normal, que se empuja
	-- y se persigue hasta que cae, en vez de salir disparada contra el muro
	local springy = trait == "bouncy" and animal.maxHp <= state.power * Config.Traits.bouncyHits
	local want = 0
	if not springy then
		want = math.clamp(cfg.push / ar, cfg.pushMin, cfg.pushMax) * (1 + (state.mods.push or 0))
	end
	local free, other = room(state, animal, angle, want)
	local squashed = want > 0 and free < cfg.pushMin * 0.6
	local landed = RunBlows.strike(state, animal, angle, if squashed then 1 + cfg.squash else 1, false)
	if not landed then
		-- esquiva de un salto hacia un lado
		RunState.push(state, animal, (if ax >= state.x then 1 else -1) * 4.5, 1.5)
		state.engaged = 0
	elseif world.get(animal.id) then
		shove(state, animal, angle, free)
		if other then
			local scale = cfg.caromDamage * (1 + (state.mods.carom or 0))
			if RunBlows.strike(state, other, angle, scale, true) and world.get(other.id) then
				shove(state, other, angle, (room(state, other, angle, (want - free) * 0.7 + 1)))
			end
		end
	end
	if springy and landed then
		local t = Config.Traits
		if state.bounces < t.bouncyMax then
			state.bounces += 1
			state.spin += t.bouncySpin
		end
		fly(state, angle, reach * 2 + 14, speedOf(state) * t.bouncyReach, false)
	end
	if state.engaged == animal.id and state.presses >= cfg.patience + 2 and state.input.focus ~= animal.id then
		-- no hay manera: se lo quita de encima
		state.skipped[animal.id] = true
		state.engaged = 0
		if world.get(animal.id) then
			RunState.push(state, animal, (if ax >= state.x then 1 else -1) * (reach + 1), 0)
		end
	end
	RunBlows.settle(state)
	if not world.get(animal.id) then
		-- sale desviada hacia delante, buscando al siguiente
		local exit = math.rad(cfg.exit)
		local nextOne = RunPilot.target(state)
		local turn = state.input.rng:range(-exit, exit)
		if nextOne then
			local nx, nz = where(state, nextOne)
			turn = math.clamp(math.atan2(nx - state.x, nz - state.z), -exit, exit)
		end
		state.heading = turn
	end
end

----- los pasos -----

--- Barro y rampa bajo los pies.
local function ground(state: State)
	local p = Config.Pickups
	local turn = Pickups.turnAt(state.input.now + state.t)
	local mud = false
	for _, spot in Pickups.mud(state.zone, turn) do
		mud = mud or lengthOf(spot.x - state.x, spot.z - state.z) < p.mudRadius
	end
	if mud ~= state.mud then
		state.mud = mud
		emit(state, KIND.Mud, 0, if mud then 1 else 0)
	end
	local ramp = Pickups.ramp(state.zone, turn)
	if not state.taken[ramp.key] and lengthOf(ramp.x - state.x, ramp.z - state.z) < p.rampRadius + radiusOf(state) then
		state.taken[ramp.key] = true
		emit(state, KIND.Jump, 0, p.jumpTime)
		fly(state, state.heading, speedOf(state) * p.jumpTime, speedOf(state), true)
	end
end

--- Rodando por el suelo: gira, avanza y para en lo primero que toque.
local function roll(state: State)
	local t0 = state.t
	local speed = speedOf(state)
	RunPilot.steer(state, DT, speed)
	local x1, z1 = ahead(state, speed * DT)
	local distance = lengthOf(x1 - state.x, z1 - state.z)
	if distance > 0.01 then
		local time = DT * distance / (speed * DT)
		local animal: Types.Animal? = nil
		local bumper: Types.Bumper? = nil
		local upto: number = 1
		-- la sierra los atraviesa: no se para en ninguno (los muerde RunSpecials)
		local saw = state.active ~= nil and state.active.name == "saw"
		for _, other in state.input.world.inZone(state.zone) do
			local f = if saw then nil else meets(state, other, x1, z1, time)
			if f and f < upto then
				animal, upto = other, f
			end
		end
		for _, other in Pickups.bumpers(state.zone) do
			local _, _, f =
				Contact.sweep(state.x, state.z, x1, z1, other.x, other.z, radiusOf(state) + Contact.BUMPER_RADIUS)
			if f and f <= upto then
				animal, bumper, upto = nil, other, f
			end
		end
		collect(state, x1, z1, time, upto)
		local dx, dz = (x1 - state.x) * upto, (z1 - state.z) * upto
		state.x += dx
		state.z += dz
		state.t = t0 + time * upto
		state.spin -= lengthOf(dx, dz) * cfg.travelCost * state.rules.spinCost
		if animal then
			-- hasta que toque otro golpe, se queda pegada a él
			if state.t >= (state.hitAt[animal.id] or 0) then
				tackle(state, animal)
			end
		elseif bumper then
			bounce(state, bumper)
		else
			waypoint(state)
		end
		enterZone(state)
		if not state.flight and not state.done then
			ground(state)
		end
	end
	if atWall(state) then
		state.ramming = true
		state.wallAt = math.max(state.wallAt, state.t)
		state.backAt = math.huge
	elseif not wallUp(state) and state.zone >= Config.World.zones and state.z >= Contact.wallFace(state.zone) then
		finish(state)
	end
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
	local face = Contact.wallFace(state.zone) - radiusOf(state)
	if state.t >= state.wallAt then
		state.z = face
		state.engaged = 0
		state.hits += 1
		state.spin -= state.input.stats.hitCost * state.rules.spinCost
		state.wallAt = state.t + pace(state)
		state.backAt = state.t + pace(state) / 2
		if RunBlows.wall(state, 1) then
			broke(state)
		elseif state.hits % cfg.debrisEvery == 0 then
			RunBlows.debris(state)
		end
	elseif state.t >= state.backAt then
		state.backAt = math.huge
		state.z = face - cfg.ramBack
		emit(state, KIND.Move, 0, 0)
	end
end

----- en el aire (docs/VOLADORES.md) -----

--- El volador de la zona en la que está, si hay.
local function flyerHere(state: State): Types.Animal?
	local look = state.input.world.flyer
	return if look then look(state.zone) else nil
end

--- Embestida hacia arriba: sólo en el salto de la rampa, con un volador en la zona y una
--- vez por salto. La carga sólo se gasta si le da.
local function rise(state: State, flight: RunState.Flight, wanted: { x: number, z: number })
	local dx, dz = wanted.x - state.x, wanted.z - state.z
	local angle = math.clamp(math.atan2(dx, math.max(0, dz)), -CONE, CONE)
	local speed = speedOf(state) * Config.Dash.speed
	local time = Config.Air.reach / speed
	state.heading = angle
	state.dashes += 1
	flight.tried = true
	flight.after = math.max(DT, flight.left - time)
	flight.left = time
	flight.vx, flight.vz = math.sin(angle) * speed, math.cos(angle) * speed
	emit(state, KIND.Rise, state.charges, angle)
end

--- ¿Le da en este tramo de la subida? Si le da, cae con él y lo aplasta al aterrizar.
local function touched(state: State, x1: number, z1: number, time: number): boolean
	local flyer = flyerHere(state)
	if not flyer then
		return false
	end
	local x, z = where(state, flyer, state.t + time / 2)
	local dx, dz = x1 - state.x, z1 - state.z
	local span = dx * dx + dz * dz
	local f = if span > 0 then math.clamp(((x - state.x) * dx + (z - state.z) * dz) / span, 0, 1) else 0
	local reach = radiusOf(state) + animalRadius(flyer) + Config.Air.grace
	if lengthOf(state.x + dx * f - x, state.z + dz * f - z) > reach then
		return false
	end
	state.x += dx * f
	state.z += dz * f
	state.t += time * f
	state.charges -= 1
	state.flight = { vx = 0, vz = 0, left = Config.Air.drop, ramp = true, tried = true }
	RunBlows.air(state, flyer, state.heading)
	return true
end

--- Por el aire: recto y por encima de todo.
local function glide(state: State, flight: RunState.Flight)
	local time = math.min(DT, flight.left)
	flight.left -= time
	state.heading = math.atan2(flight.vx, flight.vz)
	local x1, z1 = ahead(state, lengthOf(flight.vx, flight.vz) * time)
	flight.vx = math.sin(state.heading) * lengthOf(flight.vx, flight.vz)
	if flight.after and touched(state, x1, z1, time) then
		return
	end
	collect(state, x1, z1, time, 1)
	state.spin -= lengthOf(x1 - state.x, z1 - state.z) * cfg.travelCost * state.rules.spinCost
	state.x, state.z = x1, z1
	state.t += time
	waypoint(state)
	enterZone(state)
	if flight.left <= 0.001 then
		local after = flight.after
		if after then
			-- ha fallado: sigue cayendo, sin castigo y con su carga
			local speed = speedOf(state)
			flight.after, flight.left = nil, after
			flight.vx, flight.vz = math.sin(state.heading) * speed, math.cos(state.heading) * speed
			return
		end
		state.flight = nil
		local crush = flight.crush
		if crush then
			if crush.crack then
				for _, animal in RunBlows.around(state, state.x, state.z, crush.radius, 0) do
					if Traits.of(animal.species) == "shell" and (animal.shell or Config.Traits.shellHits) > 0 then
						animal.shell = 0
						state.cracks += 1
						emit(state, KIND.Crack, animal.id, 0)
					end
				end
			end
			RunBlows.boom(state, 0, state.x, state.z, crush.radius, crush.times, Config.Special.blow)
		elseif flight.ramp then
			local p = Config.Pickups
			RunBlows.boom(state, 0, state.x, state.z, p.crushRadius, p.crushPower)
		end
		waypoint(state)
	end
end

----- embestida -----

--- Con ayuda (RunBlows.guided): si por donde se pide embestir no se toca a nadie, se
--- va al animal razonable más cercano (delante, al alcance; antes el ya herido).
local function guide(state: State, x: number, z: number): (number, number)
	if not RunBlows.guided(state) then
		return x, z
	end
	local d = Config.Dash
	local dx, dz = x - state.x, z - state.z
	local heading = math.clamp(math.atan2(dx, math.max(0, dz)), -CONE, CONE)
	local length = math.clamp(lengthOf(dx, dz) + d.follow, d.min, d.reach)
	local x1, z1 = state.x + math.sin(heading) * length, state.z + math.cos(heading) * length
	local bestX, bestZ, best = x, z, math.huge
	for _, animal in state.input.world.inZone(state.zone) do
		if meets(state, animal, x1, z1, length / (speedOf(state) * d.speed)) then
			return x, z
		end
		local ax, az = where(state, animal)
		local away = lengthOf(ax - state.x, az - state.z)
		if away <= d.reach and math.abs(math.atan2(ax - state.x, az - state.z)) <= CONE then
			local score = away - (if state.damage[animal.id] then d.reach else 0)
			if score < best then
				bestX, bestZ, best = ax, az, score
			end
		end
	end
	return bestX, bestZ
end

local function launch(state: State, wanted: { x: number, z: number })
	local d = Config.Dash
	state.charges -= 1
	state.dashes += 1
	state.engaged = 0
	state.ramming = false
	state.flight = nil
	local x, z = guide(state, wanted.x, wanted.z)
	local dx, dz = x - state.x, z - state.z
	-- detrás o al lado sale por el borde del cono
	state.heading = math.clamp(math.atan2(dx, math.max(0, dz)), -CONE, CONE)
	emit(state, KIND.Dash, state.charges, state.heading)
	state.lunge = {
		left = math.clamp(lengthOf(dx, dz) + d.follow, d.min, d.reach),
		travelled = 0,
		passed = {},
		jumped = {},
		combo = state.combo,
		first = true,
	}
end

--- Un paso embistiendo: atraviesa; la frenan los enormes, los caparazones y el muro.
local function lunge(state: State, dash: RunState.Lunge)
	local d = Config.Dash
	local world = state.input.world
	local speed = speedOf(state) * d.speed
	local length = math.min(dash.left, speed * DT)
	dash.left -= length
	local x1, z1 = ahead(state, length)
	local x0, z0, t0 = state.x, state.z, state.t
	local time = lengthOf(x1 - x0, z1 - z0) / speed
	local met: { Met } = {}
	for _, animal in world.inZone(state.zone) do
		if not dash.passed[animal.id] then
			local f = meets(state, animal, x1, z1, time, dash.comet)
			if f then
				table.insert(met, { animal = animal, f = f })
			end
		end
	end
	local r = radiusOf(state)
	for _, bumper in Pickups.bumpers(state.zone) do
		if not dash.jumped[bumper.id] then
			local _, _, f = Contact.sweep(x0, z0, x1, z1, bumper.x, bumper.z, r + Contact.BUMPER_RADIUS)
			if f then
				table.insert(met, { bumper = bumper, f = f })
			end
		end
	end
	pickupsIn(state, x1, z1, met)
	table.sort(met, byFraction)
	local upto: number = 1
	for _, entry in met do
		state.x, state.z, state.t = x0 + (x1 - x0) * entry.f, z0 + (z1 - z0) * entry.f, t0 + time * entry.f
		local animal = entry.animal
		if entry.pickup then
			grab(state, entry.pickup)
		elseif entry.bumper then
			-- pasa por encima
			dash.jumped[entry.bumper.id] = true
			emit(state, KIND.Bumper, entry.bumper.id, 0)
			state.boost = Config.Pickups.bumperBoost
		elseif animal and world.get(animal.id) then
			dash.passed[animal.id] = true
			local stops = not dash.comet and RunPilot.braking(animal)
			-- ¡PLACAJE!: estaba a punto de tocarlo por primera vez
			local perfect = dash.first
				and state.damage[animal.id] == nil
				and dash.travelled + length * entry.f <= speedOf(state) * d.tackleWindow
			dash.first = false
			RunBlows.smash(state, animal, state.heading, perfect)
			if perfect and state.charges < d.max + (state.mods.charges or 0) then
				state.charges += 1
				emit(state, KIND.Charge, state.charges, 0)
			end
			RunBlows.settle(state)
			if world.get(animal.id) then
				shove(state, animal, state.heading, (room(state, animal, state.heading, 4)))
			end
			if stops then
				upto, dash.left = entry.f, 0
				break
			end
		end
	end
	state.x, state.z, state.t = x0 + (x1 - x0) * upto, z0 + (z1 - z0) * upto, t0 + time * upto
	dash.travelled += length
	RunBlows.settle(state)
	if upto == 1 and atWall(state) then
		dash.left = 0
		if RunBlows.wall(state, d.wall * (1 + (state.mods.dashDamage or 0))) then
			broke(state)
		end
	end
	if state.done then
		return
	end
	enterZone(state)
	waypoint(state)
	if dash.left <= 0.1 then
		if state.combo - dash.combo >= d.strike then
			state.strikes += 1
		end
		state.lunge = nil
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
	emit(state, KIND.Revive, 0, 0)
	return true
end

--- Sin giro: se abre el aro del último tirón. Devuelve true mientras siga abierto.
local function hanging(state: State): boolean
	if not state.input.stats.pull or state.tugged then
		return false
	end
	if not state.ring then
		state.ring = state.t
		state.active = nil
		emit(state, KIND.Ring, 0, Config.Pull.time)
	end
	return state.t - (state.ring :: number) < Config.Pull.time
end

--- El tirón pulsado en este paso: sólo vale con el aro abierto y a tiempo.
local function tug(state: State, n: number)
	local at = state.tug
	if not at or at > n then
		return
	end
	state.tug = nil
	local ring = state.ring
	local p = Config.Pull
	if ring and not state.tugged and state.t - ring >= p.early and state.t - ring <= p.time then
		state.tugged = true
		state.spin = state.input.stats.spin * p.spin
		emit(state, KIND.Pull, 0, 0)
	end
end

--- Un paso fijo.
local function tick(state: State)
	local n = state.tick
	state.t = math.max(state.t, n * DT)
	local wheel = state.wheels[n]
	if wheel ~= nil then
		state.wheel = if type(wheel) == "number" then wheel else nil
		state.wheels[n] = nil
	end
	tug(state, n)
	local asked = state.asked
	if asked and asked <= n and not state.lunge and not state.flight then
		state.asked = nil
		-- sin carga (o aún volando hacia el campo) la orden se pierde
		if RunSpecials.charged(state) and n * DT >= cfg.launchTime / state.input.stats.speed then
			RunSpecials.fire(state, speedOf(state))
		end
	end
	local wanted = state.wanted
	-- el salto de un especial y el Cometa no se cortan
	local busy = state.lunge ~= nil or (state.flight ~= nil and state.flight.crush ~= nil)
	if wanted and wanted.tick <= n and not busy then
		state.wanted = nil
		local flight = state.flight
		if flight and flight.ramp and (flight.tried or flyerHere(state)) then
			-- saltando con un volador en la zona, la embestida va hacia arriba
			if not flight.tried and state.charges > 0 then
				rise(state, flight, wanted)
			end
		elseif state.charges > 0 and n * DT >= cfg.launchTime / state.input.stats.speed then
			launch(state, wanted)
		end
	end
	if n * DT >= cfg.maxTime - cfg.endTime or #state.events >= cfg.maxEvents then
		finish(state)
	elseif n * DT >= cfg.launchTime / state.input.stats.speed then
		local dash, flight = state.lunge, state.flight
		if dash then
			lunge(state, dash)
		elseif flight then
			glide(state, flight)
		elseif state.spin <= 0 then
			if not revive(state) and not hanging(state) then
				finish(state)
			end
		elseif state.ramming and wallUp(state) then
			ram(state)
		else
			roll(state)
		end
		if not state.done and state.spin > 0 then
			RunSpecials.pulse(state)
		end
	end
	if not state.done then
		RunBlows.settle(state)
	end
	state.tick = n + 1
end

----- API -----

local NEUTRAL: RunState.Rules = { grip = 1, spinCost = 1, speed = 1, wind = 0 }

function RunSim.begin(input: Input): State
	local mods: Types.Mods = input.mods or {}
	local zone = input.startZone
	local state: State = {
		input = input,
		mods = mods,
		rules = input.rules or NEUTRAL,
		events = {},
		sent = 0,
		done = false,
		duration = 0,
		t = 0,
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
		tick = 0,
		wheel = nil,
		wheels = {},
		damage = {},
		knocked = {},
		broken = {},
		hits = 0,
		combo = 0,
		charges = Config.Dash.start + (mods.charges or 0),
		wanted = nil,
		lunge = nil,
		flight = nil,
		hitAt = {},
		wallAt = 0,
		backAt = math.huge,
		engaged = 0,
		presses = 0,
		skipped = {},
		dodged = {},
		taken = {},
		mud = false,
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
		tackles = 0,
		pickups = 0,
		dashes = 0,
		meter = math.clamp(input.stats.meter or 0, 0, Config.Special.combo),
		specials = 0,
		asked = nil,
		active = nil,
		bitten = {},
		hammer = false,
		ring = nil,
		tug = nil,
		tugged = false,
	}
	local side = Contact.PILLAR_X - radiusOf(state)
	state.x = math.clamp(input.startX, -side, side)
	emit(state, KIND.Zone, zone, 0)
	return state
end

--- Calcula los pasos que empiezan antes de `untilT` (o hasta que la peonza cae).
function RunSim.step(state: State, untilT: number)
	while not state.done and state.tick * DT < untilT do
		tick(state)
	end
end

--- Volante -1…1 desde ese paso; nil = piloto automático. Si el paso ya se calculó,
--- entra en el siguiente. Devuelve el paso en el que entra.
function RunSim.steer(state: State, at: number, wheel: number?): number
	local when = math.max(state.tick, math.floor(at))
	if wheel == nil then
		state.wheels[when] = false
	elseif wheel == wheel then
		-- cuantizado igual que por la red, para que todos calculen lo mismo
		state.wheels[when] = math.clamp(math.round(wheel * 16), -16, 16) / 16
	end
	return when
end

--- Volante tal como viaja (-16…16) y vuelta.
function RunSim.wire(wheel: number?): number?
	return if wheel then math.clamp(math.round(wheel * 16), -16, 16) else nil
end

function RunSim.wheel(wire: number?): number?
	return if wire then wire / 16 else nil
end

--- Pide una embestida hacia (x, z) en ese paso (o el siguiente si no se dice).
function RunSim.dash(state: State, x: number, z: number, at: number?): boolean
	-- x ~= x sólo si es NaN
	if state.done or state.wanted or state.charges <= 0 or x ~= x or z ~= z then
		return false
	end
	state.wanted = { x = x, z = z, tick = math.max(state.tick, math.floor(at or state.tick)) }
	return true
end

--- Pide el especial en ese paso (o el siguiente). Si sale o no se decide al llegar.
function RunSim.special(state: State, at: number?): boolean
	if state.done or state.asked or not state.input.stats.special then
		return false
	end
	state.asked = math.max(state.tick, math.floor(at or state.tick))
	return true
end

--- Pulsa el último tirón en ese paso (o el siguiente). Fuera de plazo no hace nada.
function RunSim.pull(state: State, at: number?): boolean
	if state.done or state.tug or state.tugged or not state.input.stats.pull then
		return false
	end
	state.tug = math.max(state.tick, math.floor(at or state.tick))
	return true
end

--- ¿Se puede soltar el especial? (para pintar el botón)
RunSim.charged = RunSpecials.charged

--- ¿Está abierto el aro del último tirón?
function RunSim.pulling(state: State): boolean
	return not state.done and state.ring ~= nil and not state.tugged and state.spin <= 0
end

--- Los sucesos nuevos desde la última vez.
function RunSim.drain(state: State): { Types.RunEvent }
	local fresh: { Types.RunEvent } = {}
	table.move(state.events, state.sent + 1, #state.events, 1, fresh)
	state.sent = #state.events
	return fresh
end

--- El último suceso anterior a `t` y la posición interpolada en ese instante.
local function locate(state: State, t: number): (number, number, number)
	local events = state.events
	local index = #events
	while index > 1 and events[index].t > t do
		index -= 1
	end
	local a, b = events[index], events[index + 1]
	local bx, bz, bt = state.x, state.z, state.t
	if b then
		bx, bz, bt = b.x, b.z, b.t
	end
	local k = if bt > a.t then math.clamp((t - a.t) / (bt - a.t), 0, 1) else 1
	return a.x + (bx - a.x) * k, a.z + (bz - a.z) * k, index
end

--- Dónde estaba (o está) la peonza en el instante `t`, según sus sucesos.
function RunSim.at(state: State, t: number): (number, number)
	local x, z = locate(state, t)
	return x, z
end

--- Corrige la peonza propia con un punto confirmado por el servidor. Devuelve el
--- error en studs: con menos de `Config.Drive.tolerance` no toca nada; por encima
--- de `snap`, la vista debería saltar en vez de fundir.
function RunSim.correct(state: State, t: number, x: number, z: number): number
	if t > state.t then
		return 0
	end
	local mx, mz, index = locate(state, t)
	local ex, ez = x - mx, z - mz
	local err = lengthOf(ex, ez)
	if err >= Config.Drive.tolerance then
		for later = index, #state.events do
			state.events[later].x += ex
			state.events[later].z += ez
		end
		state.x += ex
		state.z += ez
		state.zone = math.max(state.zone, Herding.zoneAt(state.z))
	end
	return err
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
		tackles = state.tackles,
		pickups = state.pickups,
		dashes = state.dashes,
		specials = state.specials,
		pulls = if state.tugged then 1 else 0,
		meter = state.meter,
	}
end

--- La tirada entera. `pilot` se llama antes de cada paso (para conducir o embestir).
function RunSim.run(input: Input, pilot: ((state: State) -> ())?): Result
	local state = RunSim.begin(input)
	while not state.done do
		if pilot then
			pilot(state)
		end
		RunSim.step(state, state.tick * DT + DT / 2)
	end
	return RunSim.result(state)
end

RunSim.aim = RunPilot.aim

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
