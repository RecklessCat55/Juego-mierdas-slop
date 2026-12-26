--!strict
--[[
	Lanzamientos en vivo. El cliente sólo dice «lanzo con esta fuerza» y, durante la
	tirada, por dónde gira y adónde embiste. El servidor calcula todas las tiradas
	con Config.Run.lag de retraso (para que cada volante caiga en su paso), difunde
	lo nuevo 10 veces por segundo en un solo envío y paga cada cosa cuando toca
	(Due). Si el jugador se va, relanza o renace a mitad, la tirada se termina de
	golpe y se paga.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Layout = require(Shared.Util.Layout)
local Net = require(Shared.Kit.Net)
local Pickups = require(Shared.Util.Pickups)
local Rng = require(Shared.Kit.Rng)
local RunSim = require(Shared.Util.RunSim)
local Species = require(Shared.Species)
local Timeline = require(Shared.Util.Timeline)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Boosts = require(Kit.Boosts)
local Data = require(Kit.Data)
local Pub = require(Kit.Pub)
local Stats = require(Kit.Stats)
local Wallet = require(Kit.Wallet)

local Herd = require(script.Parent.Herd)
local Nyx = require(script.Parent.Nyx)
local Progress = require(script.Parent.Progress)

local Runs = {}

--- Las cartas de una ronda (docs/PARTIDA.md §9) cambian aquí la tirada.
Runs.boons = function(_player: Player, stats: Types.RunStats): (Types.RunStats, Types.Mods?)
	return stats, nil
end

--- Ganchos (docs/DOPAMINA.md): TODO el dinero que paga una caída se multiplica por
--- `cashMultiplier`, y `observe` ve todos los sucesos aplicados de cada tirada.
Runs.cashMultiplier = function(_player: Player): number
	return 1
end
Runs.observe = function(
	_player: Player,
	_events: { Types.RunEvent },
	_fallen: { [number]: Types.Animal },
	_driven: boolean
)
end

--- Cómo está el suelo (el clima lo cambiará); hoy, neutro.
Runs.rules = function(): RunSim.Rules
	return { grip = 1, spinCost = 1, speed = 1, wind = 0 }
end

--- Pago pendiente de una tirada en curso
type Due = { t: number, pay: () -> () }
type Live = {
	player: Player,
	state: RunSim.State,
	--- os.clock() al lanzar
	clock: number,
	--- por orden de hora
	dues: { Due },
	--- vencidos por esta tirada, a la espera de su suceso Knock
	fallen: { [number]: Types.Animal },
	closed: boolean,
	--- ha cogido el volante o ha embestido: cuenta como jugada
	driven: boolean?,
	--- hasta qué instante de la tirada paga el triple (el Decreto)
	decree: number?,
}

local live: { [Player]: Live } = {}
--- recargas cogidas por cada persona (clave → turno), aunque salga y vuelva
local taken: { [number]: { [number]: number? } } = {}
--- perfectos seguidos y carga del especial de cada persona (no se guardan)
local streaks: { [number]: number } = {}
local meters: { [number]: number } = {}
local batch: { { any } } = {}
local seeds = Rng.new(os.time() * 31 + math.random(1, 1e6))

local function catch(player: Player, animal: Types.Animal, combo: number, times: number?)
	local species = Species.list[animal.species]
	local pet: Types.Pet = { s = species.id, z = animal.size, m = animal.mutation }
	local mult = Runs.cashMultiplier(player) * (times or 1)
	local kept, cash, isNew = Progress.addPet(player, pet, combo, mult)
	-- los voladores llevan su cuenta: las misiones de «vence» son de los de tierra
	if species.air then
		Stats.add(player, "flyers", 1)
	else
		Stats.add(player, "knocks", 1)
		if animal.size > 1 then
			Stats.add(player, "bigs", 1)
		end
		if animal.mutation > 1 then
			Stats.add(player, "mutants", 1)
		end
		if species.rarity ~= "Common" and species.rarity ~= "Rare" then
			Stats.add(player, "epics", 1)
		end
	end
	Net.send(player, "Catch", animal.species, animal.size, animal.mutation, kept, cash, isNew, combo, mult)
	-- las rarezas grandes se anuncian a todo el servidor
	local top = species.rarity == "Legendary" or species.rarity == "Flyer"
	if species.rarity == "Secret" or animal.size == 4 or (top and animal.mutation >= 5) then
		Net.sendAll("Shout", player.DisplayName, species.id, animal.size, animal.mutation)
	end
end

--- La recarga de monedas: unos segundos de tus ingresos.
local function coins(player: Player, times: number)
	local p = Config.Pickups
	local value = Progress.income(player) * Boosts.multiplier(player, "cash") * p.coinsSeconds
	Wallet.add(player, "cash", math.floor(math.max(p.coinsMin, value) * times), "Pickup")
end

local function addDue(run: Live, t: number, pay: () -> ())
	local dues = run.dues
	local at = #dues + 1
	while at > 1 and dues[at - 1].t > t do
		at -= 1
	end
	table.insert(dues, at, { t = t, pay = pay })
end

--- Convierte en pagos lo recién calculado.
local function digest(run: Live, events: { Types.RunEvent })
	local player = run.player
	local state = run.state
	local KIND = RunSim.KIND
	Runs.observe(player, events, run.fallen, run.driven == true)
	for _, event in events do
		--- con el Decreto en marcha todo paga más
		local times = if run.decree and event.t <= run.decree then Config.Special.crown.pay else 1
		if event.kind == KIND.Special and state.input.top == "crown" then
			run.decree = event.t + Config.Special.crown.time
		elseif event.kind == KIND.Knock then
			local animal = run.fallen[event.id]
			if animal then
				run.fallen[event.id] = nil
				local combo = event.value
				addDue(run, event.t, function()
					catch(player, animal, combo, times)
				end)
				-- el volador llega a su hora, no se repone
				if not Species.list[animal.species].air then
					Herd.refillAfter(
						animal.zone,
						event.t + seeds:range(Config.Animals.respawn[1], Config.Animals.respawn[2])
					)
				end
			end
		elseif event.kind == KIND.Break then
			addDue(run, event.t, function()
				Stats.add(player, "walls", 1)
			end)
		elseif event.kind == KIND.Pickup and event.value == Pickups.CLASS.coins then
			addDue(run, event.t, function()
				coins(player, times)
			end)
		end
	end
	if state.done and not run.closed then
		run.closed = true
		meters[player.UserId] = state.meter
		local result = RunSim.result(state)
		addDue(run, result.duration - Config.Run.endTime, function()
			local wall = if result.wallHp > 0 then result.wallHp else Economy.wallHp(result.unlocked)
			Progress.openZone(player, result.unlocked, wall)
			Stats.max(player, "distance", math.floor(result.distance))
			Stats.max(player, "combo", result.combo)
			Stats.add(player, "smashes", result.smashes)
			Stats.add(player, "cracks", result.cracks)
			Stats.add(player, "pickups", result.pickups)
			Stats.add(player, "strikes", result.strikes)
			Stats.add(player, "tackles", result.tackles)
		end)
	end
end

--- Calcula una tirada hasta `untilT` y deja lo nuevo en el envío común.
local function advance(run: Live, untilT: number)
	RunSim.step(run.state, untilT)
	local events = RunSim.drain(run.state)
	if #events > 0 then
		digest(run, events)
		local entry: { any } = { run.player.UserId, Timeline.encode(events) }
		table.insert(batch, entry)
	end
end

local function flush()
	if #batch > 0 then
		Net.sendAll("RunMore", batch)
		batch = {}
	end
end

--- Paga lo vencido (o todo, con `untilT` infinito).
local function pay(run: Live, untilT: number)
	local dues = run.dues
	while dues[1] and dues[1].t <= untilT do
		-- primero se quita: un pago puede acabar llamando aquí otra vez
		local due = table.remove(dues, 1) :: Due
		due.pay()
	end
end

--- Termina de golpe la tirada en curso (sin embestidas) y la paga entera.
local function settle(player: Player)
	local run = live[player]
	if not run then
		return
	end
	live[player] = nil
	if not run.state.done then
		run.state.wanted, run.state.asked, run.state.tug = nil, nil, nil
		table.clear(run.state.wheels)
		run.state.wheel = nil
		advance(run, math.huge)
		-- que los demás lo vean antes de que desaparezca quien lanzaba
		flush()
	end
	pay(run, math.huge)
end

--- Un volador cae para todos los que le han dado: quien lo remata lo cobra con su
--- caída; los demás, en ese momento. Una copia para cada quien.
local function share(killer: Player, animal: Types.Animal)
	for other in Herd.takers(animal.id) do
		if other ~= killer and other.Parent then
			catch(other, animal, 1)
		end
	end
end

--- (pública para que las partidas de prueba den toques como los daría una tirada)
function Runs.worldFor(player: Player, fallen: { [number]: Types.Animal }): RunSim.World
	return {
		inZone = Herd.inZone,
		flyer = Herd.flyer,
		get = function(id: number): Types.Animal?
			return Herd.animals[id]
		end,
		hurt = function(id: number, amount: number): number
			local animal = Herd.animals[id]
			if not animal then
				return 0
			end
			local air = Species.list[animal.species].air
			if air then
				Herd.touch(id, player)
			end
			if Herd.hurt(id, amount) then
				fallen[id] = animal
				if air then
					share(player, animal)
				end
			end
			return animal.hp
		end,
		take = function(key: number): boolean
			local mine = taken[player.UserId]
			if not mine then
				mine = {}
				taken[player.UserId] = mine
			end
			if mine[key] then
				return false
			end
			local turn = Pickups.turnAt(workspace:GetServerTimeNow())
			for old, when in mine do
				if when and when < turn - 1 then
					mine[old] = nil
				end
			end
			mine[key] = turn
			return true
		end,
	}
end

--- Quien está en un duelo no lanza: el automático espera (lo rellena Duels).
Runs.blocked = function(_player: Player): boolean
	return false
end

--- ¿Tiene la peonza en juego ahora mismo?
function Runs.running(player: Player): boolean
	local run = live[player]
	return run ~= nil and not run.state.done
end

--- Lanza para un jugador. Devuelve false si todavía tiene la peonza en juego.
function Runs.launch(player: Player, power: number, focus: number): boolean
	local data = Data.get(player) :: Types.Profile?
	local base = Progress.runStats(player)
	if not data or not base or Runs.blocked(player) then
		return false
	end
	local current = live[player]
	local clock = os.clock()
	if current then
		local state = current.state
		if not state.done or clock - current.clock < state.duration * 0.92 then
			return false
		end
		-- en tiradas largas se puede relanzar antes del último pago: se cobra ya, y la
		-- nueva tirada se calcula con los muros que han quedado
		settle(player)
	end
	local stats, mods = Runs.boons(player, base)
	-- la potencia del automático es la suya: antes de lanzar elige zona
	if data.auto and power == Config.Run.autoPower then
		Progress.autoStart(player)
		-- no da el último tirón: que no se quede esperando con el aro abierto
		stats.pull = false
		-- el botón del muro es para tus tiros: en automático la dejaría estrellándose
		-- contra la piedra para siempre
		if focus == -1 then
			focus = 0
		end
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local startX = 0
	if root and root:IsA("BasePart") then
		startX = math.clamp(root.Position.X - Layout.place(data.start, 0, 0).X, -42, 42)
	end
	local mult, perfect = RunSim.launchMult(power)
	-- tres perfectos seguidos: lanzamiento de oro, y se vuelve a empezar la cuenta
	local streak = if perfect then (streaks[player.UserId] or 0) + 1 else 0
	if streak >= Config.Gold.streak then
		streak = 0
		stats.gold = true
		mult *= Config.Gold.power
	end
	streaks[player.UserId] = streak
	Pub.set(player, "streak", streak)
	stats.meter = meters[player.UserId] or 0
	local startedAt = workspace:GetServerTimeNow()
	local fallen: { [number]: Types.Animal } = {}
	local seed = math.floor(seeds:range(1, 2 ^ 31))
	-- lo que la vista de quien conduce necesita para calcular lo mismo
	local rules = Runs.rules()
	local sim = {
		rules = rules,
		stats = stats,
		launch = mult,
		unlocked = data.zone,
		wallHp = data.wall,
		focus = focus,
		mods = mods,
	}
	local state = RunSim.begin({
		rules = rules,
		stats = stats,
		mods = mods,
		top = data.top,
		launch = mult,
		world = Runs.worldFor(player, fallen),
		now = startedAt,
		startZone = data.start,
		startX = startX,
		unlocked = data.zone,
		wallHp = data.wall,
		wallHpOf = Economy.wallHp,
		focus = focus,
		rng = Rng.new(seed),
	})
	local run: Live = { player = player, state = state, clock = clock, dues = {}, fallen = fallen, closed = false }
	live[player] = run
	local events = RunSim.drain(state)
	digest(run, events)

	Stats.add(player, "launches", 1)
	if perfect then
		Stats.add(player, "perfects", 1)
	end
	Pub.set(player, "launches", data.stats.launches)
	local first = Timeline.encode(events)
	Net.sendAll("Run", player.UserId, data.top, startedAt, data.start, state.x, perfect, first, seed, sim)
	return true
end

--- La tirada en curso, si el paso que pide el cliente es creíble: ni viejo ni del
--- futuro. Lo que llega algo tarde entra en el siguiente paso.
local function reachable(player: Player, step: number?): Live?
	local run = live[player]
	if not run or run.state.done or Nyx.isFighting(player) then
		return nil
	end
	if step then
		local elapsed = os.clock() - run.clock
		local t = step * RunSim.STEP
		if t > elapsed + 0.5 or t < elapsed - 2 * Config.Run.lag then
			return nil
		end
	end
	return run
end

--- Volante de quien conduce (-16…16; nil = que siga el piloto).
function Runs.steer(player: Player, step: number, wire: number?)
	local run = reachable(player, step)
	if run then
		RunSim.steer(run.state, step, RunSim.wheel(wire))
		run.driven = run.driven or wire ~= nil
	end
end

--- Pide una embestida en la tirada en curso.
function Runs.dash(player: Player, x: number, z: number, step: number?): boolean
	local run = reachable(player, step)
	if not run or not RunSim.dash(run.state, x, z, step) then
		return false
	end
	run.driven = true
	return true
end

--- Suelta el especial en la tirada en curso. Que esté cargado se mira al llegar
--- a ese paso (la simulación), no aquí: el servidor va por detrás de quien pulsa.
function Runs.special(player: Player, step: number?): boolean
	local run = reachable(player, step)
	if not run or not RunSim.special(run.state, step) then
		return false
	end
	run.driven = true
	return true
end

--- Último tirón. Fuera de plazo (o sin aro abierto) no hace nada.
function Runs.pull(player: Player, step: number?): boolean
	local run = reachable(player, step)
	if not run or not RunSim.pull(run.state, step) then
		return false
	end
	run.driven = true
	return true
end

--- Orden de prueba: deja la carga del especial para la próxima tirada.
function Runs.fill(player: Player, meter: number)
	meters[player.UserId] = math.clamp(math.floor(meter), 0, Config.Special.combo)
end

--- Órdenes de prueba (Meta las registra con la misma puerta que las demás).
function Runs.give(player: Player, charges: number): boolean
	local run = live[player]
	if not run or run.state.done then
		return false
	end
	RunSim.give(run.state, charges)
	return true
end

function Runs.force(player: Player, class: number): boolean
	local run = live[player]
	if not run or run.state.done then
		return false
	end
	RunSim.force(run.state, class)
	return true
end

function Runs.aim(player: Player): (number, number)
	local run = live[player]
	if not run then
		return 0, 0
	end
	return RunSim.aim(run.state)
end

function Runs.init()
	Progress.settle = settle
	Net.handle("Launch", function(player: Player, power: number, focus: number)
		if Nyx.isFighting(player) then
			Nyx.launch(player, power)
		else
			Runs.launch(player, power, focus)
		end
	end)
	Net.handle("Steer", Runs.steer)
	Net.handle("Special", function(player: Player, step: number)
		Runs.special(player, step)
	end)
	Net.handle("Pull", function(player: Player, step: number)
		Runs.pull(player, step)
	end)
	Net.handle("Dash", function(player: Player, x: number, z: number, step: number?)
		Runs.dash(player, x, z, step)
	end)
	-- quien se va a mitad de tirada no pierde nada: se paga antes de guardar
	Data.onLeave(function(player: Player)
		settle(player)
		streaks[player.UserId], meters[player.UserId] = nil, nil
	end)
end

function Runs.start()
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		local tick = since >= Config.Run.tick - 0.001
		if tick then
			since = 0
		end
		local clock = os.clock()
		for player in live do
			local run = live[player] :: Live
			local elapsed = clock - run.clock
			if tick and not run.state.done then
				advance(run, elapsed - Config.Run.lag)
			end
			pay(run, elapsed)
			if live[player] == run and run.state.done and #run.dues == 0 then
				live[player] = nil
			end
		end
		if tick then
			flush()
		end
	end)
end

return Runs
