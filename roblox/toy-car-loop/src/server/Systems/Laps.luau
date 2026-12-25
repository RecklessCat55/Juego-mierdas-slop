--!strict
--[[
	Las vueltas. El servidor sabe por dónde va cada pista (un número y una velocidad),
	paga cada vez que un coche cruza la meta y decide el turbo. El cliente sólo dice
	«piso» y «suelto»; con lo que marcaba su aguja, que se comprueba con este reloj.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Gates = require(Shared.Gates)
local LapSim = require(Shared.Util.LapSim)
local Layout = require(Shared.Util.Layout)
local Net = require(Shared.Kit.Net)
local TrackPath = require(Shared.Util.TrackPath)
local Turbo = require(Shared.Util.Turbo)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Analytics = require(Kit.Analytics)
local Boosts = require(Kit.Boosts)
local Data = require(Kit.Data)
local LiveConfig = require(Kit.LiveConfig)
local Market = require(Kit.Market)
local Pub = require(Kit.Pub)
local Stats = require(Kit.Stats)
local Wallet = require(Kit.Wallet)

local Plots = require(script.Parent.Plots)

local Laps = {}

type Track = {
	turbo: Turbo.State,
	run: Types.Run,
	mood: number,
	length: number,
	--- velocidad sin turbo ni potenciadores
	speed: number,
	--- por coche: adelanto en la pista, vueltas ya pagadas y lo que paga una vuelta
	--- normal y una de fiesta
	leads: { number },
	laps: { number },
	plain: { number },
	party: { number },
	bonus: number,
	--- el pedal lo está pisando la persona: el automático no se lo suelta
	manual: boolean,
}

local tracks: { [Player]: Track } = {}
--- quien está en la carrera maneja otro turbo
local away: { [Player]: (on: boolean, heat: number) -> () } = {}

local function clock(): number
	return workspace:GetServerTimeNow()
end

local function distance(track: Track, now: number): number
	return track.run.d0 + (now - track.run.t0) * track.run.rate
end

local function moodOf(track: Track, now: number): number
	if Turbo.crashed(track.turbo, now) then
		return 2
	elseif track.turbo.on then
		return 1
	end
	return if now < track.turbo.bonusUntil then 3 else 0
end

--- Vuelve a calcular la velocidad y, si algo ha cambiado, lo publica.
local function steer(player: Player, track: Track, now: number)
	local rate = track.speed * Turbo.speed(track.turbo, now) * Boosts.multiplier(player, "speed")
	local mood = moodOf(track, now)
	if math.abs(rate - track.run.rate) < 1e-3 and mood == track.mood then
		return
	end
	track.run = { d0 = distance(track, now), t0 = now, rate = rate }
	track.mood = mood
	Plots.publishRun(player, track.run, mood)
end

local function sendTurbo(player: Player, track: Track, event: string?)
	Net.send(player, "Turbo", Turbo.pack(track.turbo), event, track.bonus)
end

--- Dinero de cada vuelta completada desde la última vez.
local function pay(player: Player, data: Types.Profile, track: Track, now: number)
	local passed = distance(track, now) / track.length
	local total, laps, best = 0, 0, 0
	for slot, lead in track.leads do
		local done = math.floor(passed + lead)
		-- un tirón del servidor no puede regalar más de unas pocas vueltas
		for lap = math.max(track.laps[slot] + 1, done - 20), done do
			local value = if lap % Gates.JACKPOT_EVERY == 0 then track.party[slot] else track.plain[slot]
			total += value
			best = math.max(best, value)
			laps += 1
		end
		track.laps[slot] = done
	end
	if laps == 0 then
		return
	end
	local mult = Economy.stunts(data, track.run.rate)
		* Boosts.multiplier(player, "cash")
		* LiveConfig.number("cash_mult")
		* (if now < track.turbo.bonusUntil then track.bonus else 1)
	Wallet.add(player, "cash", total * mult, "Laps")
	Stats.add(player, "laps", laps)
	if best * mult > data.best then
		data.best = best * mult
		Pub.set(player, "best", data.best)
	end
end

--- Paga ya lo corrido: antes de un cambio que vacíe el dinero (renacer).
function Laps.settle(player: Player)
	local data = Data.get(player) :: Types.Profile?
	local track = tracks[player]
	if data and track then
		pay(player, data, track, clock())
	end
end

--- Relee el perfil: coches, puertas, mejoras o circuito han cambiado.
function Laps.refresh(player: Player)
	local data = Data.get(player) :: Types.Profile?
	-- quien se está yendo aún tiene perfil un instante: no se le abre pista nueva
	if not data or player.Parent ~= Players then
		return
	end
	local now = clock()
	local track = tracks[player]
	if track then
		pay(player, data, track, now)
	else
		track = {
			turbo = Turbo.new(now),
			run = { d0 = 0, t0 = now, rate = 0 },
			mood = 0,
			length = 1,
			speed = 0,
			leads = {},
			laps = {},
			plain = {},
			party = {},
			bonus = 1,
			manual = false,
		}
		tracks[player] = track
	end
	local length = TrackPath.get(data.layout).length
	-- al cambiar de circuito cada coche sigue en la misma parte de la vuelta
	local part = distance(track, now) / track.length
	if length ~= track.length then
		track.run = { d0 = part * length, t0 = now, rate = -1 }
		track.length = length
	end
	track.speed = Economy.trackSpeed(data)
	local unit = Economy.unit(data)
	table.clear(track.leads)
	table.clear(track.laps)
	for slot, car in data.garage do
		local value = Economy.carValue(car, data.garage)
		track.leads[slot] = Layout.spot(slot)
		track.laps[slot] = math.floor(part + track.leads[slot])
		track.plain[slot] = LapSim.run(value, data.gates, #data.garage, 1).value * unit
		track.party[slot] = LapSim.run(value, data.gates, #data.garage, Gates.JACKPOT_EVERY).value * unit
	end
	steer(player, track, now)
end

--- Pisa o suelta el turbo de casa. Devuelve lo que ha salido al soltar.
local function pedal(player: Player, track: Track, on: boolean, claimed: number?): string?
	local now = clock()
	local data = Data.get(player) :: Types.Profile?
	if not data then
		return nil
	end
	-- lo que ha corrido hasta ahora se paga con las condiciones de hasta ahora
	pay(player, data, track, now)
	local event: string? = nil
	if on then
		if not Turbo.press(track.turbo, now) then
			sendTurbo(player, track)
			return nil
		end
	else
		event = Turbo.release(track.turbo, now, claimed)
		if not event then
			sendTurbo(player, track)
			return nil
		end
		Stats.add(player, "turbos", 1)
		Pub.set(player, "turbos", data.stats.turbos)
		if event == "perfect" then
			track.bonus = Economy.perfectBonus(track.turbo.streak, data.perks.turbo)
			if Market.owns(player, "nitro") then
				track.turbo.bonusUntil = now + Config.Turbo.seconds * 2
			end
			Stats.add(player, "perfects", 1)
			Stats.max(player, "bestStreak", track.turbo.streak)
		end
	end
	steer(player, track, now)
	sendTurbo(player, track, event)
	return event
end

--- Mientras dure la carrera, el pedal de ese jugador lo atiende otro sistema.
function Laps.lend(player: Player, fn: ((on: boolean, heat: number) -> ())?)
	local lent = away[player] ~= nil
	away[player] = fn :: any
	local track = tracks[player]
	if not track then
		return
	end
	if fn then
		track.manual = false
		if track.turbo.on then
			pedal(player, track, false)
		end
	elseif lent then
		-- la aguja del cliente aún marca la de la carrera
		sendTurbo(player, track)
	end
end

function Laps.init()
	Net.handle("Pedal", function(player: Player, on: boolean, heat: number)
		local other = away[player]
		if other then
			other(on, heat)
			return
		end
		local track = tracks[player]
		if track then
			track.manual = on
			pedal(player, track, on, heat)
		end
	end)
end

--- El automático (gratis): pisa y suelta por ti, sin llegar nunca a perfecto.
local function autopilot(player: Player, data: Types.Profile, track: Track, now: number)
	if not data.auto or away[player] or Turbo.crashed(track.turbo, now) then
		return
	end
	local heat = Turbo.heatAt(track.turbo, now)
	if track.turbo.on then
		if heat >= Config.Turbo.autoHeat and not track.manual then
			pedal(player, track, false)
		end
	elseif heat <= 0 then
		track.manual = false
		pedal(player, track, true)
	end
end

local function step(player: Player, now: number)
	local track = tracks[player]
	local data = Data.get(player) :: Types.Profile?
	if not track or not data then
		return
	end
	pay(player, data, track, now)
	if Turbo.burn(track.turbo, now) then
		Stats.add(player, "crashes", 1)
		Analytics.event(player, "Crash")
		steer(player, track, now)
		sendTurbo(player, track, "crash")
	else
		autopilot(player, data, track, now)
		steer(player, track, now)
	end
end

function Laps.start()
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
		away[player] = nil
	end)
	while true do
		task.wait(0.1)
		local now = clock()
		for _, player in Data.players() do
			step(player, now)
		end
	end
end

return Laps
