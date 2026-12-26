--!strict
--[[
	La Fiebre (docs/DOPAMINA.md §1): un número de 0 a 100 en seis niveles. Puro: la
	hora entra por parámetro, así cliente y servidor hacen la misma cuenta.
]]

local Hype = {}

--- valor desde el que empieza cada nivel (índice = nivel + 1)
Hype.FROM = { 0, 15, 35, 60, 85, 100 }
Hype.FEVER = 8
--- en lo que se queda al acabar la Fiebre
Hype.AFTER = 35
--- segundos sin sucesos antes de enfriar, puntos por segundo y mínimo entre bajadas
Hype.GRACE = 1.5
Hype.DECAY = 8
Hype.DROP = 2
--- con el automático: lo que valen los puntos y hasta dónde llega
Hype.AUTO = 0.6
Hype.AUTO_CAP = 99

export type State = {
	value: number,
	level: number,
	--- último suceso, hasta dónde se ha enfriado y última bajada de nivel
	at: number,
	seen: number,
	dropped: number,
	--- hora a la que acaba la Fiebre (0 = sin Fiebre)
	fever: number,
	--- no se enfría (hasta la primera Fiebre de quien empieza)
	hold: boolean?,
}

local function levelFor(value: number): number
	for index = #Hype.FROM, 1, -1 do
		if value >= Hype.FROM[index] then
			return index - 1
		end
	end
	return 0
end

function Hype.new(value: number?): State
	local start = math.clamp(value or 0, 0, Hype.AUTO_CAP)
	return {
		value = start,
		level = levelFor(start),
		at = -math.huge,
		seen = -math.huge,
		dropped = -math.huge,
		fever = 0,
	}
end

local function cool(state: State, now: number)
	if state.fever > 0 then
		if now < state.fever then
			return
		end
		local ended = state.fever
		state.fever = 0
		state.value = Hype.AFTER
		state.level = levelFor(Hype.AFTER)
		state.at, state.seen, state.dropped = ended, ended, ended
	end
	if state.hold then
		state.seen = now
		return
	end
	local from = math.max(state.seen, state.at + Hype.GRACE)
	if now <= from then
		return
	end
	state.seen = now
	local value = math.max(0, state.value - Hype.DECAY * (now - from))
	if levelFor(value) < state.level then
		if now - state.dropped >= Hype.DROP then
			state.level -= 1
			state.dropped = now
		end
		value = math.max(value, Hype.FROM[state.level + 1])
	end
	state.value = value
end

--- Suma puntos. Devuelve el nivel nuevo si cambia.
function Hype.feed(state: State, points: number, now: number, auto: boolean): number?
	local before = state.level
	cool(state, now)
	if state.fever == 0 and points > 0 then
		local gain = if auto then points * Hype.AUTO else points
		local cap = if auto then Hype.AUTO_CAP else 100
		state.value = math.max(state.value, math.min(cap, state.value + gain))
		state.at, state.seen = now, now
		if state.value >= 100 then
			state.fever = now + Hype.FEVER
		end
		state.level = levelFor(state.value)
	end
	return if state.level ~= before then state.level else nil
end

--- Enfriar. Devuelve el nivel nuevo si cambia.
function Hype.step(state: State, now: number): number?
	local before = state.level
	cool(state, now)
	return if state.level ~= before then state.level else nil
end

function Hype.level(state: State): number
	return state.level
end

function Hype.isFever(state: State, now: number): boolean
	return state.fever > now
end

return Hype
