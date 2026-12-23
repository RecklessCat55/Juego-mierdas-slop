--!strict
--[[
	El estadio de Nyx: física de peonzas en un cuenco (la de Último Giro): muelle
	hacia el centro, órbita, rozamiento y choques con rebote. Aquí sí hay
	simulación continua en el servidor, a paso fijo.

	Cooperativo y sin «pagar para ganar»: el daño NO depende de tu fuerza, sino de
	con qué intensidad lanzas. Nyx te lee: se blinda contra la intensidad que más
	está usando el servidor y hay que cambiarla.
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
}
export type Hit = { key: number, damage: number, weak: boolean, x: number, z: number }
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
local R = Config.World.bowlRadius
local STEP = 1 / 60
local READ_EVERY = 11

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
			r = 6.5,
			mass = 9,
			spin = 1,
			band = 0,
			perfect = false,
			cool = 0,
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

function Bowl.launch(state: State, key: number, power: number, perfect: boolean)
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
		r = 2.4,
		mass = 1 + 0.5 * power,
		spin = 1,
		band = band,
		perfect = perfect,
		cool = 0,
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

--- Avanza la pelea y devuelve los golpes a Nyx y las peonzas caídas.
function Bowl.step(state: State, dt: number): ({ Hit }, { number })
	local hits: { Hit } = {}
	local fallen: { number } = {}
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
			if d < near then
				chase, near = top, d
			end
		end
		if chase then
			local d = math.max(1, math.sqrt(near))
			local force = if state.rage then 70 else 36
			boss.vx += (chase.x - boss.x) / d * force * h
			boss.vz += (chase.z - boss.z) / d * force * h
		end
		integrate(boss, h, 1.6, if state.rage then 26 else 15, 0.45)
		for i = #state.tops, 1, -1 do
			local top = state.tops[i]
			top.cool = math.max(0, top.cool - h)
			top.spin -= h * 0.085
			integrate(top, h, 3.4, 30, 0.32)
			local dx, dz = top.x - boss.x, top.z - boss.z
			local distance = math.sqrt(dx * dx + dz * dz)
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
				top.vx += nx * 16
				top.vz += nz * 16
				if top.cool <= 0 then
					top.cool = 0.22
					top.spin -= if state.rage then 0.13 else 0.09
					local amount, weak = Bowl.damageOf(top, state.read)
					state.hp = math.max(0, state.hp - amount)
					table.insert(hits, { key = top.key, damage = amount, weak = weak, x = top.x, z = top.z })
					if not state.rage and state.hp <= state.maxHp * 0.5 then
						state.rage = true
					end
				end
			end
			if top.spin <= 0 then
				table.insert(fallen, top.key)
				table.remove(state.tops, i)
			end
		end
	end
	return hits, fallen
end

return Bowl
