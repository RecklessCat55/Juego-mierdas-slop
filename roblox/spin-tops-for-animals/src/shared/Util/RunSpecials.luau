--!strict
--[[
	El especial de cada peonza (docs/PARTIDA.md §12.3). Parte de la misma simulación
	que RunSim (cliente y servidor calculan lo mismo): aquí se dice qué hace cada uno al
	soltarlo y, los que duran, en cada paso. Todo el daño pasa por `RunBlows.hit`, que
	sólo ve a los de tierra: ningún especial toca a un volador.
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Types = require(Shared.Types)

local Contact = require(script.Parent.Contact)
local Herding = require(script.Parent.Herding)
local RunBlows = require(script.Parent.RunBlows)
local RunState = require(script.Parent.RunState)

type State = RunState.State

local KIND = RunState.KIND
local CONE = math.rad(Config.Run.cone)

local RunSpecials = {}

--- Peonzas cuyo especial dura (segundos en `Config.Special[id].time`)
local LASTS = { wood = true, saw = true, twin = true, gravity = true, crown = true }

--- ¿Está cargado y se puede soltar en este paso? (Ni embistiendo ni por el aire: espera.)
function RunSpecials.charged(state: State): boolean
	return state.input.stats.special == true and state.meter >= Config.Special.combo and state.spin > 0
end

--- El fondo de la zona: hasta el muro, si sigue en pie.
local function far(state: State): number
	return if state.zone >= state.unlocked and state.wallHp > 0
		then Contact.wallFace(state.zone)
		else Herding.zoneStart(state.zone + 1) - 4
end

--- Un punto `ahead` studs por delante, sin salirse del campo ni pasar del muro.
local function front(state: State, ahead: number): (number, number)
	local side = Contact.FENCE_X - 6
	local x = math.clamp(state.x + math.sin(state.heading) * ahead, -side, side)
	local z = math.min(far(state) - 4, state.z + math.cos(state.heading) * ahead)
	return x, z
end

--- Arrastra un animal hasta (x, z). Un empujón no llega a más de 32 studs
--- (Herding.pack), así que los largos van en dos.
local function drag(state: State, animal: Types.Animal, x: number, z: number)
	local side = Contact.FENCE_X - RunState.animalRadius(animal)
	local ax, az = RunState.where(state, animal)
	local dx, dz = math.clamp(x, -side, side) - ax, z - az
	local parts = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dz)) / 30))
	for _ = 1, parts do
		RunState.push(state, animal, dx / parts, dz / parts)
	end
end

--- Imantar: los de 40 studs, juntos delante y en filas.
local function gather(state: State)
	local m = Config.Special.magnet
	state.heading = 0
	local cx, cz = front(state, RunState.radius(state) + 8)
	for index, animal in RunBlows.around(state, state.x, state.z, m.radius, 0) do
		if index > m.most then
			break
		end
		local column, row = (index - 1) % 3, (index - 1) // 3
		drag(state, animal, cx + (column - 1) * 4, math.min(far(state) - 4, cz + row * 4))
		state.skipped[animal.id] = nil
	end
end

--- Lluvia de estrellas: sobre los más cercanos de delante; las que sobran, en abanico.
local function stars(state: State)
	local s = Config.Special.star
	local spots: { { x: number, z: number } } = {}
	for _, animal in RunBlows.around(state, state.x, state.z, s.range, 0) do
		local x, z = RunState.where(state, animal)
		if z >= state.z - 4 and #spots < s.count then
			table.insert(spots, { x = x, z = z })
		end
	end
	for index = #spots + 1, s.count do
		local x = state.x + (index % 3 - 1) * 14
		table.insert(spots, { x = x, z = state.z + 6 + index * 5 })
	end
	for index, spot in spots do
		RunState.emit(state, KIND.Star, index, Herding.pack(spot.x - state.x, spot.z - state.z))
		RunBlows.hit(state, RunBlows.around(state, spot.x, spot.z, s.radius, 0), s.times, Config.Special.blow)
	end
end

--- Zarpazo: tres garras a lo ancho de todo el campo.
local function claws(state: State)
	local c = Config.Special.lanegra
	local caught: { Types.Animal } = {}
	for _, animal in state.input.world.inZone(state.zone) do
		local _, z = RunState.where(state, animal)
		for _, row in c.rows do
			if math.abs(z - state.z - row) <= c.width + RunState.animalRadius(animal) then
				table.insert(caught, animal)
				break
			end
		end
	end
	RunBlows.hit(state, caught, c.times, Config.Special.blow)
end

--- Suelta el especial. `speed` = lo que anda la peonza ahora mismo.
function RunSpecials.fire(state: State, speed: number)
	local id = state.input.top or "wood"
	local all = Config.Special
	state.meter = 0
	state.specials += 1
	state.ramming = false
	state.engaged = 0
	local time = 0
	if LASTS[id] then
		time = (all :: any)[id].time
		state.active = { name = id, till = state.t + time, next = state.t }
	elseif id == "rubber" then
		time = all.rubber.time
	elseif id == "drill" then
		time = all.drill.length / (speed * 1.5)
	end
	RunState.emit(state, KIND.Special, 0, time)

	if id == "rubber" or id == "drill" then
		local v = if id == "drill" then speed * 1.5 else speed
		local heading = math.clamp(state.heading, -CONE, CONE)
		state.flight = {
			vx = math.sin(heading) * v,
			vz = math.cos(heading) * v,
			left = time,
			ramp = false,
			crush = if id == "rubber"
				then { radius = all.rubber.radius, times = all.rubber.times }
				else { radius = all.drill.radius, times = all.drill.times, crack = true },
		}
	elseif id == "hammer" then
		state.hammer = true
	elseif id == "magnet" then
		gather(state)
	elseif id == "comet" then
		state.lunge = {
			left = math.min(all.comet.length, math.max(20, far(state) - state.z)),
			travelled = 0,
			passed = {},
			jumped = {},
			combo = state.combo,
			first = false,
			comet = all.comet.width,
		}
		RunState.emit(state, KIND.Dash, state.charges, state.heading)
	elseif id == "storm" then
		local near = RunBlows.around(state, state.x, state.z, all.storm.range, 0)
		local six: { Types.Animal } = {}
		table.move(near, 1, math.min(#near, all.storm.count), 1, six)
		RunBlows.hit(state, six, all.storm.times, all.blow)
	elseif id == "phoenix" then
		local p = all.phoenix
		local most = state.input.stats.spin
		state.spin = math.min(state.spin + most * p.spin, most * (1 + p.spin))
		RunBlows.boom(state, 0, state.x, state.z, p.radius, p.times, all.blow)
	elseif id == "star" then
		stars(state)
	elseif id == "lanegra" then
		claws(state)
	end
end

--- Muerde a los que estén a `reach` studs (más su radio) de (x, z), cada uno como
--- mucho cada `every` s: la peonza no para quieta, así que se mira en cada paso.
local function bite(state: State, spots: { { x: number, z: number } }, reach: number, every: number, times: number)
	local found: { Types.Animal } = {}
	for _, animal in state.input.world.inZone(state.zone) do
		if state.t >= (state.bitten[animal.id] or 0) then
			local ax, az = RunState.where(state, animal)
			local far2 = (reach + RunState.animalRadius(animal)) ^ 2
			for _, spot in spots do
				if (ax - spot.x) ^ 2 + (az - spot.z) ^ 2 <= far2 then
					state.bitten[animal.id] = state.t + every
					table.insert(found, animal)
					break
				end
			end
		end
	end
	RunBlows.hit(state, found, times)
end

--- Las dos copias de las Gemelas, a los lados y un poco atrás.
local function sides(state: State): { { x: number, z: number } }
	local t = Config.Special.twin
	local spots: { { x: number, z: number } } = {}
	for side = -1, 1, 2 do
		table.insert(spots, {
			x = state.x + math.cos(state.heading) * t.side * side - math.sin(state.heading) * 2,
			z = state.z - math.sin(state.heading) * t.side * side - math.cos(state.heading) * 2,
		})
	end
	return spots
end

--- El Agujero: se traga lo de delante hacia su centro y lo estruja.
local function hole(state: State)
	local g = Config.Special.gravity
	local x, z = front(state, g.ahead)
	local list = RunBlows.around(state, x, z, g.radius, 0)
	for _, animal in list do
		local ax, az = RunState.where(state, animal)
		drag(state, animal, ax + (x - ax) * 0.6, az + (z - az) * 0.6)
	end
	RunBlows.hit(state, list, g.times)
end

--- En cada paso, lo que hace el especial que está durando.
function RunSpecials.pulse(state: State)
	local active = state.active
	if not active then
		return
	end
	if state.t >= active.till then
		state.active = nil
		return
	end
	local all = Config.Special
	local name = active.name
	if name == "wood" then
		bite(state, { { x = state.x, z = state.z } }, all.wood.radius, all.wood.every, all.wood.times)
	elseif name == "saw" then
		bite(state, { { x = state.x, z = state.z } }, RunState.radius(state) + 1.5, all.saw.every, all.saw.times)
	elseif name == "twin" then
		bite(state, sides(state), all.twin.radius, all.twin.every, all.twin.times)
	elseif name == "gravity" and state.t >= active.next then
		active.next = state.t + all.gravity.every
		hole(state)
	end
end

return RunSpecials
