--!strict
--[[
	El estadio de Nyx: física de peonzas en un cuenco (la de Último Giro): muelle
	hacia el centro, órbita, rozamiento y choques con rebote. Aquí sí hay
	simulación continua en el servidor, a paso fijo.

	Cooperativo y sin «pagar para ganar»: el daño NO depende de tu fuerza, sino de
	con qué intensidad lanzas. Nyx te lee: se blinda contra la intensidad que más
	está usando el servidor y hay que cambiarla.

	Rescate: una peonza sin giro queda tumbada unos segundos. Si la toca la de otra
	persona se levanta con medio giro (una vez por lanzamiento). Nadie pierde nada por jugar solo (puede
	relanzar igual), pero juntos se aguanta más.
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)

export type Body = {
	key: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
	r: number,
	mass: number,
	spin: number,
	--- intensidad con la que se lanzó: 1 suave, 2 media, 3 fuerte
	band: number,
	perfect: boolean,
	cool: number,
	--- segundos que le quedan tumbada (0 = girando)
	down: number,
	--- ya la han rescatado una vez en este lanzamiento
	saved: boolean,
}
export type Hit = { key: number, damage: number, weak: boolean, x: number, z: number }
--- `key` se ha levantado gracias a `by`
export type Rescue = { key: number, by: number }
export type State = {
	boss: Body,
	tops: { Body },
	hp: number,
	maxHp: number,
	--- intensidad contra la que está blindada (0 = aún no ha leído a nadie)
	read: number,
	history: { number },
	readIn: number,
	time: number,
	rage: boolean,
	rng: Rng.Rng,
}

local Bowl = {}

Bowl.BANDS = { "soft", "medium", "hard" }
--- radios de choque: lo que se dibuja (NyxView) mide exactamente esto
Bowl.BOSS_RADIUS = 6.5
Bowl.TOP_RADIUS = 2.4
local R = Config.World.bowlRadius
local STEP = 1 / 60
local READ_EVERY = 11
--- alcance del tirón hacia una compañera caída
local LURE = 24

--- Cómo se mueven las peonzas: `seek` las lleva hacia Nyx (sin él se quedan dando
--- vueltas por el borde), `swirl` curva la trayectoria y `kick` es el rebote mínimo.
Bowl.FEEL = {
	seek = 150,
	pull = 1,
	swirl = 20,
	drag = 1.4,
	kick = 40,
	--- giro que se pierde por segundo y por golpe (con Nyx furioso, más)
	decay = 0.085,
	hitCost = 0.09,
	rageCost = 0.13,
	--- Nyx: grande y pesado; furioso persigue más deprisa
	chase = 26,
	rageChase = 55,
	bossSwirl = 6,
	bossDrag = 1.1,
	bossPull = 0.8,
}

function Bowl.bandOf(power: number): number
	if power < 0.4 then
		return 1
	elseif power < 0.75 then
		return 2
	end
	return 3
end

function Bowl.new(players: number, rng: Rng.Rng): State
	local n = Config.Nyx
	local hp = n.hpBase + n.hpPerPlayer * math.max(1, players)
	return {
		boss = {
			key = 0,
			x = 0,
			z = 0,
			vx = 14,
			vz = 0,
			r = Bowl.BOSS_RADIUS,
			mass = 9,
			spin = 1,
			band = 0,
			perfect = false,
			cool = 0,
			down = 0,
			saved = false,
		},
		tops = {},
		hp = hp,
		maxHp = hp,
		read = 0,
		history = {},
		readIn = READ_EVERY,
		time = 0,
		rage = false,
		rng = rng,
	}
end

--- Al entrar alguien más a mitad de pelea, Nyx crece en proporción a lo que queda.
function Bowl.addPlayer(state: State)
	local extra = Config.Nyx.hpPerPlayer * (state.hp / state.maxHp)
	state.hp += extra
	state.maxHp += Config.Nyx.hpPerPlayer
end

function Bowl.find(state: State, key: number): (Body?, number)
	for index, top in state.tops do
		if top.key == key then
			return top, index
		end
	end
	return nil, 0
end

--- Lanza la peonza de alguien. Si la suya estaba tumbada, la nueva la sustituye.
function Bowl.launch(state: State, key: number, power: number, perfect: boolean)
	local old, index = Bowl.find(state, key)
	if old then
		table.remove(state.tops, index)
	end
	local angle = state.rng:range(0, math.pi * 2)
	local speed = 34 + 62 * power
	local band = Bowl.bandOf(power)
	table.insert(state.tops, {
		key = key,
		x = math.cos(angle) * (R - 4),
		z = math.sin(angle) * (R - 4),
		-- hacia el centro con efecto: entra en órbita en vez de cruzar recta
		vx = -math.cos(angle) * speed * 0.8 - math.sin(angle) * speed * 0.6,
		vz = -math.sin(angle) * speed * 0.8 + math.cos(angle) * speed * 0.6,
		r = Bowl.TOP_RADIUS,
		mass = 1 + 0.5 * power,
		spin = 1,
		band = band,
		perfect = perfect,
		cool = 0,
		down = 0,
		saved = false,
	})
	table.insert(state.history, band)
	if #state.history > 12 then
		table.remove(state.history, 1)
	end
end

--- La intensidad más usada en los últimos lanzamientos.
function Bowl.favourite(history: { number }): number
	local count = { 0, 0, 0 }
	for _, band in history do
		count[band] += 1
	end
	local best, most = 0, 0
	for band, times in count do
		if times > most then
			best, most = band, times
		end
	end
	return best
end

function Bowl.damageOf(body: Body, read: number): (number, boolean)
	local base = if body.perfect then 1.5 else 1
	if read == 0 then
		return base, false
	elseif body.band == read then
		return base * 0.35, false
	end
	return base * 1.8, true
end

local function integrate(body: Body, dt: number, pull: number, swirl: number, drag: number)
	local distance = math.sqrt(body.x * body.x + body.z * body.z)
	local nx, nz = 0, 0
	if distance > 1e-4 then
		nx, nz = body.x / distance, body.z / distance
	end
	body.vx += (-nx * pull * distance - nz * swirl) * dt
	body.vz += (-nz * pull * distance + nx * swirl) * dt
	local keep = math.exp(-drag * dt)
	body.vx *= keep
	body.vz *= keep
	body.x += body.vx * dt
	body.z += body.vz * dt
	-- borde del cuenco
	local limit = R - body.r
	distance = math.sqrt(body.x * body.x + body.z * body.z)
	if distance > limit then
		nx, nz = body.x / distance, body.z / distance
		body.x, body.z = nx * limit, nz * limit
		local out = body.vx * nx + body.vz * nz
		if out > 0 then
			body.vx -= 1.8 * out * nx
			body.vz -= 1.8 * out * nz
		end
	end
end

--- Choque entre dos peonzas de jugadores. Devuelve si se han tocado.
local function bump(a: Body, b: Body): boolean
	local dx, dz = b.x - a.x, b.z - a.z
	local distance = math.sqrt(dx * dx + dz * dz)
	local reach = a.r + b.r
	if distance >= reach then
		return false
	end
	local nx, nz = 1, 0
	if distance > 1e-4 then
		nx, nz = dx / distance, dz / distance
	end
	local half = (reach - distance) / 2
	a.x -= nx * half
	a.z -= nz * half
	b.x += nx * half
	b.z += nz * half
	local closing = (b.vx - a.vx) * nx + (b.vz - a.vz) * nz
	if closing < 0 then
		local impulse = -1.7 * closing / (1 / a.mass + 1 / b.mass)
		a.vx -= impulse / a.mass * nx
		a.vz -= impulse / a.mass * nz
		b.vx += impulse / b.mass * nx
		b.vz += impulse / b.mass * nz
	end
	return true
end

--- Las que giran se desvían un poco hacia la compañera caída que tengan más cerca.
local function lure(state: State, top: Body, h: number)
	local target: Body? = nil
	local near = LURE * LURE
	for _, other in state.tops do
		if other.down > 0 then
			local d = (other.x - top.x) ^ 2 + (other.z - top.z) ^ 2
			if d < near then
				target, near = other, d
			end
		end
	end
	if target then
		local d = math.max(1, math.sqrt(near))
		top.vx += (target.x - top.x) / d * 110 * h
		top.vz += (target.z - top.z) / d * 110 * h
	end
end

local function meet(state: State, rescues: { Rescue })
	local tops = state.tops
	for i = 1, #tops - 1 do
		for j = i + 1, #tops do
			local a, b = tops[i], tops[j]
			local fallen, helper = a, b
			if b.down > 0 then
				fallen, helper = b, a
			end
			if bump(a, b) and fallen.down > 0 and helper.down <= 0 then
				fallen.down = 0
				fallen.spin = Config.Nyx.rescueSpin
				fallen.saved = true
				table.insert(rescues, { key = fallen.key, by = helper.key })
			end
		end
	end
end

--- Avanza la pelea. Devuelve los golpes a Nyx, las que acaban de caer y los rescates.
function Bowl.step(state: State, dt: number): ({ Hit }, { number }, { Rescue })
	local hits: { Hit } = {}
	local fallen: { number } = {}
	local rescues: { Rescue } = {}
	local feel = Bowl.FEEL
	local left = dt
	while left > 1e-6 and state.hp > 0 do
		local h = math.min(STEP, left)
		left -= h
		state.time += h
		state.readIn -= h
		if state.readIn <= 0 then
			state.readIn = READ_EVERY
			state.read = Bowl.favourite(state.history)
		end
		local boss = state.boss
		-- persigue a la peonza más cercana; furiosa, el doble
		local chase: Body? = nil
		local near = math.huge
		for _, top in state.tops do
			local d = (top.x - boss.x) ^ 2 + (top.z - boss.z) ^ 2
			if top.down <= 0 and d < near then
				chase, near = top, d
			end
		end
		if chase then
			local d = math.max(1, math.sqrt(near))
			local force = if state.rage then feel.rageChase else feel.chase
			boss.vx += (chase.x - boss.x) / d * force * h
			boss.vz += (chase.z - boss.z) / d * force * h
		end
		integrate(boss, h, feel.bossPull, feel.bossSwirl, feel.bossDrag)
		for i = #state.tops, 1, -1 do
			local top = state.tops[i]
			top.cool = math.max(0, top.cool - h)
			if top.down > 0 then
				-- tumbada: resbala hasta pararse y espera a que alguien la toque
				integrate(top, h, 0, 0, 4)
				top.down -= h
				if top.down <= 0 then
					table.remove(state.tops, i)
				end
				continue
			end
			top.spin -= h * feel.decay
			lure(state, top, h)
			local dx, dz = top.x - boss.x, top.z - boss.z
			local distance = math.sqrt(dx * dx + dz * dz)
			top.vx -= dx / math.max(1, distance) * feel.seek * h
			top.vz -= dz / math.max(1, distance) * feel.seek * h
			integrate(top, h, feel.pull, feel.swirl, feel.drag)
			dx, dz = top.x - boss.x, top.z - boss.z
			distance = math.sqrt(dx * dx + dz * dz)
			local reach = top.r + boss.r
			if distance < reach then
				local nx, nz =
					if distance > 1e-4 then dx / distance else 1, if distance > 1e-4 then dz / distance else 0
				top.x, top.z = boss.x + nx * reach, boss.z + nz * reach
				local closing = (top.vx - boss.vx) * nx + (top.vz - boss.vz) * nz
				if closing < 0 then
					local impulse = -1.9 * closing / (1 / top.mass + 1 / boss.mass)
					top.vx += impulse / top.mass * nx
					top.vz += impulse / top.mass * nz
					boss.vx -= impulse / boss.mass * nx
					boss.vz -= impulse / boss.mass * nz
				end
				-- empujón mínimo: que nunca se quede pegada
				top.vx += nx * feel.kick
				top.vz += nz * feel.kick
				if top.cool <= 0 then
					top.cool = 0.22
					top.spin -= if state.rage then feel.rageCost else feel.hitCost
					local amount, weak = Bowl.damageOf(top, state.read)
					state.hp = math.max(0, state.hp - amount)
					table.insert(hits, { key = top.key, damage = amount, weak = weak, x = top.x, z = top.z })
					if not state.rage and state.hp <= state.maxHp * 0.5 then
						state.rage = true
					end
				end
			end
			if top.spin <= 0 then
				top.spin = 0
				table.insert(fallen, top.key)
				-- un rescate por lanzamiento: después toca relanzar (y cambiar de fuerza)
				if top.saved then
					table.remove(state.tops, i)
				else
					top.down = Config.Nyx.downTime
				end
			end
		end
		meet(state, rescues)
	end
	return hits, fallen, rescues
end

return Bowl
