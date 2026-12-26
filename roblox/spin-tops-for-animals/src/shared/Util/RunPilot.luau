--!strict
--[[
	Quién gira la peonza en cada paso: el piloto automático (busca objetivo y curva
	poco a poco; más imán, más alcance y más giro) o la persona, con el imán
	ayudando sólo en los últimos studs. También a qué embestir (`aim`).
]]

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Traits = require(Shared.Traits)
local Types = require(Shared.Types)

local Pickups = require(script.Parent.Pickups)
local RunState = require(script.Parent.RunState)

type State = RunState.State

local RunPilot = {}

local cfg = Config.Run
local drive = Config.Drive
local CONE = math.rad(cfg.cone)

local where, radiusOf, animalRadius = RunState.where, RunState.radius, RunState.animalRadius

local function magnetOf(state: State): number
	return state.input.stats.magnet * (1 + (state.mods.magnet or 0))
end

function RunPilot.braking(animal: Types.Animal): boolean
	return animal.size >= 3 or (Traits.of(animal.species) == "shell" and (animal.shell or Config.Traits.shellHits) > 0)
end

local function needed(state: State, animal: Types.Animal): number
	-- ningún golpe quita menos de `minHit` de su vida (RunBlows)
	local hits = animal.hp / math.max(state.power * (1 + state.input.stats.multi), animal.maxHp * cfg.minHit)
	if Traits.of(animal.species) == "shell" and (animal.shell or 1) > 0 then
		hits += 2
	end
	return hits
end

--- El mejor animal que queda POR DELANTE: cerca, casi en línea, en manada y vencible.
function RunPilot.target(state: State): Types.Animal?
	local focus = state.input.focus
	-- -1: a por el muro
	if focus == -1 then
		return nil
	end
	local list = state.input.world.inZone(state.zone)
	local xs: { number }, zs: { number } = {}, {}
	for index, animal in list do
		xs[index], zs[index] = where(state, animal, state.t + 0.15)
	end
	local r = radiusOf(state)
	local reach = cfg.reach + magnetOf(state)
	-- todo golpe cuenta (el daño se conserva): vale ir a por cualquiera que no sea eterno
	local limit = cfg.patience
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
				local distance = math.sqrt(dx * dx + dz * dz)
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

local function turn(state: State, desired: number, most: number)
	local heading = state.heading + math.clamp(desired - state.heading, -most, most)
	state.heading = math.clamp(heading, -CONE, CONE)
end

--- El animal que ya se iba a rozar, si está a pocos studs.
local function grazed(state: State): number?
	local magnet = magnetOf(state)
	local r = radiusOf(state)
	local assist = drive.assist + magnet * drive.assistPerMagnet
	local margin = drive.graze + magnet * drive.grazePerMagnet
	local fx, fz = math.sin(state.heading), math.cos(state.heading)
	local best: number? = nil
	local nearest = math.huge
	for _, animal in state.input.world.inZone(state.zone) do
		local x, z = where(state, animal)
		local dx, dz = x - state.x, z - state.z
		local along = dx * fx + dz * fz
		local size = r + animalRadius(animal)
		if dz > 0 and along > 0 and along <= size + assist and along < nearest then
			if math.abs(dx * fz - dz * fx) <= size + margin then
				best, nearest = math.atan2(dx, dz), along
			end
		end
	end
	return best
end

--- Gira la peonza lo que toca en un paso de `dt` segundos yendo a `speed`.
function RunPilot.steer(state: State, dt: number, speed: number)
	local wheel = state.wheel
	local grip = state.rules.grip
	if wheel then
		turn(state, wheel * CONE, math.rad(drive.turnRate) * grip * dt)
		local assist = grazed(state)
		if assist and math.abs(assist - state.heading) < math.rad(30) then
			turn(state, assist, math.rad(drive.assistRate) * grip * dt)
		end
		return
	end
	local desired = math.atan2(-state.x * 0.5, 30)
	local goal = RunPilot.target(state)
	if goal then
		local x, z = where(state, goal)
		local d = math.sqrt((x - state.x) ^ 2 + (z - state.z) ^ 2)
		x, z = where(state, goal, state.t + d / speed)
		desired = math.atan2(x - state.x, z - state.z)
	end
	turn(state, desired, math.rad(cfg.turn + cfg.turnPerMagnet * magnetOf(state)) * grip * speed * dt)
end

--- A qué embestiría alguien con buen ojo: recarga > manada > caparazón > recto.
function RunPilot.aim(state: State): (number, number)
	-- en el salto de la rampa, al volador: adonde estará cuando llegue
	local flight = state.flight
	local look = state.input.world.flyer
	local flyer = if flight and flight.ramp and not flight.tried and look then look(state.zone) else nil
	if flyer then
		local speed = cfg.moveSpeed * state.input.stats.speed * state.rules.speed * Config.Dash.speed
		local x, z = where(state, flyer)
		for _ = 1, 2 do
			local d = math.sqrt((x - state.x) ^ 2 + (z - state.z) ^ 2)
			x, z = where(state, flyer, state.t + d / speed)
		end
		return x, z
	end
	local function ahead(x: number, z: number): boolean
		local dx, dz = x - state.x, z - state.z
		return dz > 4 and math.abs(dx) <= dz and dx * dx + dz * dz <= (Config.Dash.reach - 6) ^ 2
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
			local score = if RunPilot.braking(animal) then 1.5 else 1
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

return RunPilot
