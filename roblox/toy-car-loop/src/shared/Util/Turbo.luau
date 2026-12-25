--!strict
--[[
	El calor del turbo: mantener acelera y calienta; soltar en verde es PERFECTO;
	pasarse hace derrapar. La misma cuenta en el servidor (decide) y en el cliente
	(pinta la aguja), y la misma en casa y en la carrera.
]]

local Config = require(script.Parent.Parent.Config)

export type State = {
	on: boolean,
	--- calor (0..1) en el instante `at`
	heat: number,
	at: number,
	--- hasta cuándo dura el derrape
	crashUntil: number,
	--- hasta cuándo dura el premio y cuántos perfectos seguidos van
	bonusUntil: number,
	streak: number,
}

local Turbo = {}

local T = Config.Turbo

function Turbo.new(now: number): State
	return { on = false, heat = 0, at = now, crashUntil = 0, bonusUntil = 0, streak = 0 }
end

function Turbo.heatAt(state: State, now: number): number
	local passed = math.max(0, now - state.at)
	if state.on then
		return math.min(1, state.heat + passed / T.heat)
	end
	return math.max(0, state.heat - passed / T.cool)
end

function Turbo.crashed(state: State, now: number): boolean
	return now < state.crashUntil
end

--- Empieza a acelerar. Falla si ya acelera o está derrapando.
function Turbo.press(state: State, now: number): boolean
	if state.on or Turbo.crashed(state, now) then
		return false
	end
	state.heat = Turbo.heatAt(state, now)
	state.at = now
	state.on = true
	return true
end

--- Suelta. `claimed` es lo que marcaba la aguja del jugador: si se parece a lo que
--- dice este reloj, decide el resultado (el retardo no roba perfectos). El calor que
--- queda es siempre el del reloj: si no, mentir a la baja enfriaría gratis.
function Turbo.release(state: State, now: number, claimed: number?): string?
	if not state.on then
		return nil
	end
	local heat = Turbo.heatAt(state, now)
	local judged = heat
	if claimed and math.abs(claimed - heat) <= T.tolerance then
		judged = claimed
	end
	state.on = false
	state.at = now
	if judged >= T.perfectMin and judged <= T.perfectMax then
		-- premio extra: se enfría de golpe y se puede volver a acelerar ya
		state.heat = 0
		state.streak += 1
		state.bonusUntil = now + T.seconds
		return "perfect"
	end
	state.heat = heat
	state.streak = 0
	return if judged >= 0.45 then "good" else "weak"
end

--- ¿Se ha pasado? Da un margen por si el «suelta» viene de camino.
function Turbo.burn(state: State, now: number): boolean
	if not state.on or now < state.at + (1 - state.heat) * T.heat + T.grace then
		return false
	end
	state.on = false
	state.heat = 0
	state.at = now
	state.streak = 0
	state.crashUntil = now + T.crashSeconds
	return true
end

--- Por cuánto multiplica la velocidad ahora mismo.
function Turbo.speed(state: State, now: number): number
	if Turbo.crashed(state, now) then
		return T.crashSpeed
	end
	return if state.on then T.speed else 1
end

--- Para la red: { pisado, calor, instante, fin del derrape, fin del premio, racha }.
function Turbo.pack(state: State): { any }
	return { state.on, state.heat, state.at, state.crashUntil, state.bonusUntil, state.streak }
end

function Turbo.unpack(row: { any }): State
	return { on = row[1], heat = row[2], at = row[3], crashUntil = row[4], bonusUntil = row[5], streak = row[6] }
end

return Turbo
