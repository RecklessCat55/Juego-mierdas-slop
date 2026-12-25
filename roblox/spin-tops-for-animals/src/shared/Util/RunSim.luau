--!strict
--[[
	Una tirada completa, calculada de golpe por el SERVIDOR.

	La peonza entra por el principio de la zona y avanza siempre hacia delante:
	se desvía hacia los animales que alcanza su imán, los golpea mientras puede
	vencerlos y, al final de la zona, se lía a golpes con el muro. Avanzar y golpear
	gastan giro; cuando se acaba, cae. El resultado es una lista de sucesos con su
	hora, que los clientes se limitan a representar.

	Pura y repetible: recibe los animales, el reloj y el azar.
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)
local Types = require(script.Parent.Parent.Types)

local Herding = require(script.Parent.Herding)

local RunSim = {}

RunSim.KIND = {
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
}

--- Objetivos especiales que puede elegir el jugador
RunSim.FOCUS_AUTO = 0
RunSim.FOCUS_WALL = -1

export type Input = {
	stats: Types.RunStats,
	--- multiplicador por la fuerza del lanzamiento (0,6…1,25)
	launch: number,
	animals: { [number]: Types.Animal },
	--- hora del servidor al lanzar
	now: number,
	startZone: number,
	--- carril desde el que lanza (donde está el jugador)
	startX: number,
	--- zonas abiertas (la última tiene el muro en pie)
	unlocked: number,
	wallHp: number,
	wallHpOf: (zone: number) -> number,
	focus: number,
	rng: Rng.Rng,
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
}

function RunSim.run(input: Input): Result
	local cfg = Config.Run
	local kind = RunSim.KIND
	local stats = input.stats
	local rng = input.rng
	local events: { Types.RunEvent } = {}
	local damage: { [number]: number } = {}
	local hpLeft: { [number]: number } = {}
	local knocked: { { id: number, t: number, combo: number } } = {}
	local broken: { { zone: number, t: number } } = {}
	local skipped: { [number]: boolean } = {}

	-- animales por zona, una sola vez
	local byZone: { { Types.Animal } } = {}
	for _, animal in input.animals do
		if animal.hp > 0 then
			local bucket = byZone[animal.zone]
			if not bucket then
				bucket = {}
				byZone[animal.zone] = bucket
			end
			table.insert(bucket, animal)
			hpLeft[animal.id] = animal.hp
		end
	end
	-- orden fijo: el recorrido de un diccionario no lo garantiza
	for _, bucket in byZone do
		table.sort(bucket, function(a: Types.Animal, b: Types.Animal)
			return a.id < b.id
		end)
	end

	local zone = input.startZone
	local unlocked = input.unlocked
	local wallHp = input.wallHp
	local wallDamage = 0
	local spin = stats.spin
	local power = stats.power * input.launch
	local x, z = input.startX, Herding.zoneStart(zone) + 6
	local t = cfg.launchTime / stats.speed
	local hits, combo = 0, 0
	local revived = stats.revive <= 0
	local last = Config.World.zones

	local function push(what: number, id: number, value: number)
		table.insert(events, { t = t, kind = what, id = id, x = x, z = z, value = value })
	end
	local function full(): boolean
		return #events >= cfg.maxEvents
	end
	local function moveTo(nx: number, nz: number)
		local dx, dz = nx - x, nz - z
		local distance = math.sqrt(dx * dx + dz * dz)
		spin -= distance * cfg.travelCost
		t += math.max(0.05, distance / (cfg.moveSpeed * stats.speed))
		x, z = nx, nz
		push(kind.Move, 0, 0)
	end
	local function tryRevive(): boolean
		if revived or spin > 0 then
			return spin > 0
		end
		revived = true
		spin = stats.spin * stats.revive
		t += 0.3
		push(kind.Revive, 0, 0)
		return true
	end
	local function knock(animal: Types.Animal)
		combo += 1
		table.insert(knocked, { id = animal.id, t = t, combo = combo })
		push(kind.Knock, animal.id, combo)
	end
	local function hurt(animal: Types.Animal, amount: number)
		local before = hpLeft[animal.id]
		local real = math.min(before, amount)
		hpLeft[animal.id] = before - real
		damage[animal.id] = (damage[animal.id] or 0) + real
	end
	--- daño a los vecinos (salpicadura en cada golpe, cadena al vencer)
	local function spread(from: Types.Animal, amount: number, radius: number, limit: number)
		local bucket = byZone[from.zone]
		if not bucket then
			return
		end
		local done = 0
		local fx, fz = Herding.at(from.seed, from.zone, input.now + t)
		for _, other in bucket do
			if done >= limit or full() then
				return
			end
			if other.id ~= from.id and hpLeft[other.id] > 0 then
				local ox, oz = Herding.at(other.seed, other.zone, input.now + t)
				if (ox - fx) ^ 2 + (oz - fz) ^ 2 <= radius * radius then
					done += 1
					hurt(other, amount)
					push(kind.Zap, other.id, amount)
					if hpLeft[other.id] <= 0 then
						knock(other)
					end
				end
			end
		end
	end
	local function pace(): number
		return math.max(cfg.hitTimeMin, cfg.hitTime - hits * 0.0035) / stats.speed
	end
	local function strike(animal: Types.Animal, first: boolean)
		hits += 1
		spin -= stats.hitCost
		t += pace()
		local critical = rng:chance(stats.crit)
		local amount = power * (if critical then stats.critMult else 1) * (if first then stats.opener else 1)
		-- golpes gratis: la parte entera seguro, la fracción por probabilidad
		local extra = math.floor(stats.multi) + (if rng:chance(stats.multi % 1) then 1 else 0)
		amount *= 1 + extra
		amount = math.floor(amount * rng:range(0.92, 1.08) + 0.5)
		hurt(animal, amount)
		push(if critical then kind.Crit else kind.Hit, animal.id, amount)
		if stats.splash > 0 then
			spread(animal, math.floor(amount * stats.splash + 0.5), 17, 4)
		end
	end

	local function attack(animal: Types.Animal, limit: number)
		local ax, az = Herding.at(animal.seed, animal.zone, input.now + t)
		moveTo(ax, az)
		local count = 0
		while hpLeft[animal.id] > 0 and count < limit and not full() do
			if spin <= 0 and not tryRevive() then
				break
			end
			count += 1
			strike(animal, count == 1)
		end
		if hpLeft[animal.id] <= 0 then
			knock(animal)
			if stats.chain > 0 then
				spread(animal, math.floor(power * stats.chain * 3 + 0.5), 26, 2)
			end
		else
			skipped[animal.id] = true
		end
	end

	--- El mejor objetivo al alcance del imán: cerca, delante y vencible.
	local function nextTarget(): Types.Animal?
		local best: Types.Animal? = nil
		local bestScore = math.huge
		local here: { Types.Animal } = byZone[zone] or {}
		for _, animal in here do
			local hp = hpLeft[animal.id]
			if hp > 0 and not skipped[animal.id] then
				local ax, az = Herding.at(animal.seed, animal.zone, input.now + t)
				local dx, dz = ax - x, az - z
				local distance = math.sqrt(dx * dx + dz * dz)
				if dz > -10 and distance <= stats.magnet then
					local needed = hp / (power * (1 + stats.multi))
					if needed <= math.min(cfg.patience, spin / stats.hitCost + 1) then
						-- atrás penaliza: la peonza siempre progresa
						local score = distance + (if dz < 0 then 14 else 0)
						if score < bestScore then
							bestScore = score
							best = animal
						end
					end
				end
			end
		end
		return best
	end

	-- objetivo elegido por el jugador: al entrar en su zona va directa y no lo suelta
	local function seek()
		local chosen = if input.focus > 0 then input.animals[input.focus] else nil
		if chosen and chosen.zone == zone and (hpLeft[chosen.id] or 0) > 0 then
			attack(chosen, math.huge)
		end
	end

	push(kind.Zone, zone, 0)
	seek()

	while not full() do
		if spin <= 0 and not tryRevive() then
			break
		end
		local wallZ = Herding.zoneStart(zone) + Config.World.zoneLength - 4
		local target = if input.focus == RunSim.FOCUS_WALL then nil else nextTarget()
		if target then
			attack(target, cfg.patience + 2)
		elseif z + 11 < wallZ then
			-- nada al alcance: sigue recta, volviendo poco a poco al centro
			moveTo(x * 0.8, math.min(wallZ, z + 11))
		else
			moveTo(x * 0.9, wallZ)
			if zone >= unlocked then
				-- muro en pie
				while wallHp > 0 and not full() do
					if spin <= 0 and not tryRevive() then
						break
					end
					hits += 1
					spin -= stats.hitCost
					t += pace()
					local critical = rng:chance(stats.crit)
					local amount = math.floor(
						power * stats.wall * (if critical then stats.critMult else 1) * rng:range(0.92, 1.08) + 0.5
					)
					local real = math.min(wallHp, amount)
					wallHp -= real
					wallDamage += real
					push(kind.Wall, zone, amount)
				end
				if wallHp > 0 then
					break
				end
				table.insert(broken, { zone = zone, t = t })
				push(kind.Break, zone, 0)
				if zone >= last then
					break
				end
				unlocked = zone + 1
				wallHp = input.wallHpOf(unlocked)
			end
			if zone >= last then
				break
			end
			zone += 1
			x, z = x, Herding.zoneStart(zone) + 6
			t += 0.12 / stats.speed
			push(kind.Zone, zone, 0)
			seek()
		end
	end

	push(kind.End, 0, 0)
	return {
		events = events,
		damage = damage,
		knocked = knocked,
		unlocked = unlocked,
		wallHp = wallHp,
		wallDamage = wallDamage,
		broken = broken,
		distance = z - Config.World.laneStart,
		duration = t + cfg.endTime,
		hits = hits,
		combo = combo,
	}
end

--- Fuerza del lanzamiento → multiplicador de daño, y si ha sido perfecto.
function RunSim.launchMult(power: number): (number, boolean)
	local cfg = Config.Run
	if power >= cfg.perfectMin and power <= cfg.perfectMax then
		return cfg.perfectMult, true
	end
	-- pasarse castiga un poco menos que quedarse corto
	local value = if power > cfg.perfectMax then 1 else 0.6 + 0.45 * (power / cfg.perfectMin)
	return value, false
end

return RunSim
