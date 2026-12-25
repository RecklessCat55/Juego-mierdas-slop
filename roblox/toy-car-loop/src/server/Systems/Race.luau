--!strict
--[[
	La carrera contra Nyx: cada 10 minutos, en todos los servidores a la vez. El servidor
	lleva a cada corredor como un número y una velocidad, y sólo avisa cuando algo cambia
	(turbo, carril, impulso, aceite). Los clientes mueven los coches con eso.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Layout = require(Shared.Util.Layout)
local Net = require(Shared.Kit.Net)
local RaceSim = require(Shared.Util.RaceSim)
local Room = require(Shared.Util.Room)
local Turbo = require(Shared.Util.Turbo)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Data = require(Kit.Data)
local Pub = require(Kit.Pub)
local Rewards = require(Kit.Rewards)
local Stats = require(Kit.Stats)

local Laps = require(script.Parent.Laps)

local Race = {}

local R = Config.Race
--- se puede entrar hasta este rato después de la salida
local LATE_SECONDS = 20
local NYX = 0

type Racer = {
	key: number,
	name: string,
	car: number,
	mutation: number,
	d0: number,
	t0: number,
	rate: number,
	lane: number,
	turbo: Turbo.State,
	--- impulso o aceite que lleva encima
	effect: number,
	effectUntil: number,
	--- hasta dónde se han mirado los objetos de la pista
	checked: number,
}
type State = {
	goAt: number,
	seed: number,
	length: number,
	items: { RaceSim.Item },
	racers: { [number]: Racer },
	nyx: Racer,
	nyxThink: number,
	--- quien se fue con la carrera en marcha no vuelve: reaparecería junto al último
	gone: { [number]: boolean },
}

local race: State? = nil

local function clock(): number
	return workspace:GetServerTimeNow()
end

local function at(racer: Racer, now: number): number
	return racer.d0 + math.max(0, now - racer.t0) * racer.rate
end

local function mood(racer: Racer, now: number): number
	if Turbo.crashed(racer.turbo, now) or (now < racer.effectUntil and racer.effect < 1) then
		return 2
	elseif racer.turbo.on or now < racer.effectUntil then
		return 1
	end
	return if now < racer.turbo.bonusUntil then 3 else 0
end

local function send(racer: Racer, now: number)
	local row: { any } = {
		racer.key,
		racer.name,
		racer.car,
		racer.mutation,
		racer.d0,
		racer.t0,
		racer.rate,
		racer.lane,
		mood(racer, now),
	}
	Net.sendAll("Racer", row)
end

--- Cambia la velocidad sin mover al corredor del sitio.
local function setRate(racer: Racer, now: number, rate: number): boolean
	if math.abs(rate - racer.rate) < 1e-3 then
		return false
	end
	racer.d0, racer.t0, racer.rate = at(racer, now), now, rate
	return true
end

local function rateOf(state: State, racer: Racer, now: number): number
	if now < state.goAt then
		return 0
	end
	local effect = if now < racer.effectUntil then racer.effect else 1
	return RaceSim.rate(Turbo.speed(racer.turbo, now), effect)
end

local function sendTurbo(player: Player, racer: Racer, event: string?)
	Net.send(player, "Turbo", Turbo.pack(racer.turbo), event, 1)
end

--- Lo que ha pisado desde la última vez, y su velocidad de ahora.
local function advance(state: State, racer: Racer, now: number, force: boolean?)
	local d = at(racer, now)
	local item = RaceSim.hit(state.items, state.length, racer.checked, d, racer.lane)
	racer.checked = d
	local player = Players:GetPlayerByUserId(racer.key)
	if item then
		racer.effect = if item.boost then R.boost else R.oil
		racer.effectUntil = now + (if item.boost then R.boostSeconds else R.oilSeconds)
		if player then
			Net.send(player, "Hit", item.boost)
		end
	end
	if Turbo.burn(racer.turbo, now) and player then
		sendTurbo(player, racer, "crash")
	end
	if setRate(racer, now, rateOf(state, racer, now)) or force then
		send(racer, now)
	end
end

local function pedal(player: Player, on: boolean, claimed: number)
	local state = race
	local racer = if state then state.racers[player.UserId] else nil
	if not state or not racer then
		return
	end
	local now = clock()
	if now < state.goAt then
		-- aún no vale, pero el cliente tiene que saber que su pisotón no ha entrado
		sendTurbo(player, racer)
		return
	end
	local event: string? = nil
	if on then
		Turbo.press(racer.turbo, now)
	else
		event = Turbo.release(racer.turbo, now, claimed)
		if event == "perfect" then
			-- en la carrera, soltar en verde da un empujón
			racer.effect, racer.effectUntil = R.boost, now + R.boostSeconds
		end
	end
	advance(state, racer, now)
	sendTurbo(player, racer, event)
end

--- Quita a alguien de la carrera (si estaba).
local function drop(userId: number)
	local state = race
	if state and state.racers[userId] then
		state.racers[userId] = nil
		if clock() >= state.goAt then
			state.gone[userId] = true
		end
		Net.sendAll("Racer", { userId })
	end
end

local function leave(player: Player)
	drop(player.UserId)
	Laps.lend(player, nil)
	Pub.set(player, "racing", false)
end

local function join(player: Player, on: boolean)
	local state = race
	local data = Data.get(player) :: Types.Profile?
	if not state or not data then
		return
	end
	if not on then
		leave(player)
		return
	end
	local now = clock()
	if state.racers[player.UserId] or state.gone[player.UserId] or now > state.goAt + LATE_SECONDS then
		return
	end
	-- quien llega tarde sale con el último
	local d, inLane = at(state.nyx, now), { [-1] = 0, [0] = 0, [1] = 0 }
	for _, other in state.racers do
		d = math.min(d, at(other, now))
		inLane[other.lane] += 1
	end
	local lane = 0
	for _, option in { 0, -1, 1 } do
		if inLane[option] < inLane[lane] then
			lane = option
		end
	end
	local best = data.garage[1]
	local racer: Racer = {
		key = player.UserId,
		name = player.DisplayName,
		car = Cars.indexOf[best.c],
		mutation = best.m,
		d0 = d,
		t0 = now,
		rate = 0,
		lane = lane,
		turbo = Turbo.new(now),
		effect = 1,
		effectUntil = 0,
		checked = d,
	}
	state.racers[player.UserId] = racer
	Laps.lend(player, function(pressed: boolean, heat: number)
		pedal(player, pressed, heat)
	end)
	Pub.set(player, "racing", true)
	sendTurbo(player, racer)
	advance(state, racer, now, true)
end

local function finish(state: State)
	race = nil
	local now = clock()
	local nyx = at(state.nyx, now)
	local rows: { { any } } = {}
	for _, racer in state.racers do
		local row: { any } = { racer.key, racer.name, math.floor(at(racer, now)) }
		table.insert(rows, row)
	end
	table.sort(rows, function(a: { any }, b: { any }): boolean
		return a[3] > b[3]
	end)
	Net.sendAll("Race", "end", rows, math.floor(nyx))
	for _, racer in state.racers do
		local player = Players:GetPlayerByUserId(racer.key)
		local data = if player then Data.get(player) :: Types.Profile? else nil
		if not player or not data then
			continue
		end
		Laps.lend(player, nil)
		Pub.set(player, "racing", false)
		local won = at(racer, now) > nyx
		Rewards.grant(player, { kind = "cash", n = if won then R.winMinutes else R.loseMinutes, min = 200 }, "Nyx")
		Rewards.grant(player, { kind = "gems", n = if won then R.winGems else R.loseGems }, "Nyx")
		if won then
			Stats.add(player, "nyx", 1)
			data.nyxWins += 1
			Pub.set(player, "nyxWins", data.nyxWins)
			if data.nyxWins == R.winsForCar then
				Rewards.grant(player, { kind = "car", id = "nyx/1/1" }, "Nyx")
			end
		end
	end
end

local function step(state: State)
	local now = clock()
	if now < state.goAt then
		return
	elseif now >= state.goAt + R.duration then
		finish(state)
		return
	end
	local first = 0
	for _, racer in state.racers do
		advance(state, racer, now)
		first = math.max(first, at(racer, now))
	end
	local nyx = state.nyx
	if now >= state.nyxThink then
		state.nyxThink = now + 0.5
		local mine = at(nyx, now)
		local lane = nyx.lane
		-- busca los impulsos, como cualquiera (a ella no le hacen nada: es teatro)
		for _, item in state.items do
			local ahead = (item.s - mine) % state.length
			if item.boost and ahead < 60 then
				lane = item.lane
				break
			end
		end
		local moved = lane ~= nyx.lane
		nyx.lane = lane
		if setRate(nyx, now, RaceSim.nyxRate(mine, if first > 0 then first else mine)) or moved then
			send(nyx, now)
		end
	end
end

--- Abre la parrilla. La llama el reloj, o una orden de prueba con menos espera.
function Race.open(goAt: number)
	if race then
		return
	end
	local seed = math.floor(goAt) % 1000003
	local length = Layout.ring().length
	local state: State = {
		goAt = goAt,
		seed = seed,
		length = length,
		items = RaceSim.items(seed, length),
		racers = {},
		nyx = {
			key = NYX,
			name = "Nyx",
			car = Cars.indexOf.nyx,
			mutation = 1,
			d0 = 0,
			t0 = goAt,
			rate = 0,
			lane = 0,
			turbo = Turbo.new(goAt),
			effect = 1,
			effectUntil = 0,
			checked = 0,
		},
		nyxThink = goAt,
		gone = {},
	}
	race = state
	Net.sendAll("Race", "open", goAt, seed)
	send(state.nyx, clock())
	while race == state do
		task.wait(0.1)
		step(state)
	end
end

function Race.init()
	Net.handle("JoinRace", join)
	Net.handle("Lane", function(player: Player, side: number)
		local state = race
		local racer = if state then state.racers[player.UserId] else nil
		if not state or not racer or side == 0 then
			return
		end
		local lane = math.clamp(racer.lane + side, -1, 1)
		if lane ~= racer.lane then
			local now = clock()
			-- lo que pisó hasta aquí cuenta con el carril de antes
			advance(state, racer, now)
			racer.lane = lane
			send(racer, now)
		end
	end)
	Data.onLoad(50, function(player)
		Pub.set(player, "racing", false)
		local state = race
		if state then
			local now = clock()
			Net.send(player, "Race", "open", state.goAt, state.seed)
			send(state.nyx, now)
			for _, racer in state.racers do
				send(racer, now)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		drop(player.UserId)
	end)
end

function Race.start()
	local lastRace = 0
	while true do
		task.wait(1)
		local now = clock()
		local goAt = Room.raceAt(now)
		-- un servidor recién abierto a mitad de carrera espera a la siguiente
		if goAt ~= lastRace and now >= goAt - R.warn and now < goAt then
			lastRace = goAt
			Race.open(goAt)
		end
	end
end

return Race
