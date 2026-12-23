--!strict
--[[
	Azar con semilla (mulberry32, el mismo generador que usaba Último Giro).
	Toda la lógica pura recibe un Rng: así las pruebas y los bots son repetibles
	y una partida se puede reproducir a partir de su semilla.
]]

export type Rng = {
	next: (self: Rng) -> number,
	range: (self: Rng, a: number, b: number) -> number,
	int: (self: Rng, a: number, b: number) -> number,
	chance: (self: Rng, p: number) -> boolean,
	pick: <T>(self: Rng, list: { T }) -> T,
	weighted: <T>(self: Rng, list: { T }, weightOf: (T) -> number) -> T,
}

local Rng = {}

local function imul(a: number, b: number): number
	-- producto de 32 bits sin perder precisión en doubles
	local ah, al = bit32.rshift(a, 16), bit32.band(a, 0xFFFF)
	local bh, bl = bit32.rshift(b, 16), bit32.band(b, 0xFFFF)
	local mid = bit32.band(ah * bl + al * bh, 0xFFFF)
	return bit32.band(al * bl + mid * 65536, 0xFFFFFFFF)
end

function Rng.new(seed: number): Rng
	local state = bit32.band(math.floor(seed), 0xFFFFFFFF)
	local self = {} :: any

	function self.next(_self: any): number
		state = bit32.band(state + 0x6D2B79F5, 0xFFFFFFFF)
		local t = imul(bit32.bxor(state, bit32.rshift(state, 15)), bit32.bor(1, state))
		t = bit32.bxor(bit32.band(t + imul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(61, t)), 0xFFFFFFFF), t)
		return bit32.bxor(t, bit32.rshift(t, 14)) / 4294967296
	end

	function self.range(s: any, a: number, b: number): number
		return a + (b - a) * s:next()
	end

	function self.int(s: any, a: number, b: number): number
		return math.min(b, a + math.floor((b - a + 1) * s:next()))
	end

	function self.chance(s: any, p: number): boolean
		return s:next() < p
	end

	function self.pick(s: any, list: { any }): any
		return list[s:int(1, #list)]
	end

	function self.weighted(s: any, list: { any }, weightOf: (any) -> number): any
		local total = 0
		for _, item in list do
			total += math.max(0, weightOf(item))
		end
		local roll = s:next() * total
		for _, item in list do
			roll -= math.max(0, weightOf(item))
			if roll < 0 then
				return item
			end
		end
		return list[#list]
	end

	return self
end

--- Semilla a partir de texto (FNV-1a), p. ej. una fecha.
function Rng.seedOf(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		h = imul(h, 16777619)
	end
	return h
end

return Rng
