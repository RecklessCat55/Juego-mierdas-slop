--!strict
--[[
	Las puertas de la pista. El coche las cruza EN ORDEN y cada una cambia lo que
	vale la vuelta: primero sumar y luego multiplicar no da lo mismo que al revés.
	Ese es el juego. Y si juntas ciertas puertas, salen combinaciones.
]]

export type Gate = {
	id: string,
	icon: string,
	color: string,
	--- efecto en el nivel 1 y lo que crece (suma: ×growth por nivel; resto: +step)
	base: number,
	growth: number?,
	step: number?,
	--- encarecimiento respecto a una puerta de suma
	price: number,
	--- renaceres necesarios para que salga en la tienda de puertas
	rebirths: number,
	--- cuántas se pueden tener a la vez
	limit: number?,
}

export type Combo = { id: string, icon: string, mult: number, test: (kinds: { string }) -> boolean }

local Gates = {}

Gates.list = {
	--- +N
	{ id = "add", icon = "➕", color = "38C172", base = 5, growth = 1.23, price = 1, rebirths = 0 },
	--- ×M
	{ id = "mult", icon = "✖️", color = "FF9F2E", base = 2, step = 0.065, price = 1.7, rebirths = 0 },
	--- repite la puerta anterior a esta fuerza
	{ id = "echo", icon = "🔁", color = "8A6BFF", base = 0.8, step = 0.05, price = 1.5, rebirths = 0 },
	--- +x por cada puerta ya cruzada: mejor al final
	{ id = "chain", icon = "🔗", color = "26B8D0", base = 0.18, step = 0.014, price = 1.6, rebirths = 1 },
	--- +x por cada coche en la pista
	{ id = "convoy", icon = "🚗", color = "FF6FB8", base = 0.2, step = 0.018, price = 1.7, rebirths = 1, limit = 1 },
	--- enorme si es la primera
	{ id = "pole", icon = "🚥", color = "E23E57", base = 3.4, step = 0.2, price = 1.8, rebirths = 2, limit = 1 },
	--- enorme si es la última
	{ id = "photo", icon = "📸", color = "33264F", base = 2.8, step = 0.17, price = 1.8, rebirths = 2, limit = 1 },
	--- toda la pista va más deprisa
	{ id = "boost", icon = "💨", color = "38A2FF", base = 0.25, step = 0.02, price = 1.8, rebirths = 3, limit = 2 },
	--- una de cada cinco vueltas paga muchísimo
	{ id = "jackpot", icon = "🎉", color = "FFC928", base = 7, step = 0.5, price = 2, rebirths = 4, limit = 1 },
} :: { Gate }

Gates.byId = {} :: { [string]: Gate }
for _, gate in Gates.list do
	Gates.byId[gate.id] = gate
end

--- Las que no están en su sitio (salida o meta) apenas ayudan
Gates.MISPLACED = 1.1
Gates.JACKPOT_EVERY = 5

local function run(kinds: { string }, length: number, equal: boolean): boolean
	for from = 1, #kinds - length + 1 do
		local seen: { [string]: boolean } = {}
		local distinct = 0
		for at = from, from + length - 1 do
			if not seen[kinds[at]] then
				seen[kinds[at]] = true
				distinct += 1
			end
		end
		if distinct == (if equal then 1 else length) then
			return true
		end
	end
	return false
end

--- De menos a más. Sólo cuenta la mejor de cada familia (trío ya incluye la pareja).
Gates.combos = {
	{
		id = "pair",
		icon = "👯",
		mult = 1.15,
		test = function(kinds: { string }): boolean
			return run(kinds, 2, true) and not run(kinds, 3, true)
		end,
	},
	{
		id = "trio",
		icon = "🎳",
		mult = 1.4,
		test = function(kinds: { string }): boolean
			return run(kinds, 3, true)
		end,
	},
	{
		id = "sandwich",
		icon = "🥪",
		mult = 1.5,
		test = function(kinds: { string }): boolean
			for at = 1, #kinds - 2 do
				if kinds[at] == "mult" and kinds[at + 1] ~= "mult" and kinds[at + 2] == "mult" then
					return true
				end
			end
			return false
		end,
	},
	{
		id = "ladder",
		icon = "🪜",
		mult = 1.6,
		test = function(kinds: { string }): boolean
			return run(kinds, 4, false) and not run(kinds, 6, false)
		end,
	},
	{
		id = "royal",
		icon = "👑",
		mult = 2.5,
		test = function(kinds: { string }): boolean
			return run(kinds, 6, false)
		end,
	},
	{
		id = "mirror",
		icon = "🪞",
		mult = 1.8,
		test = function(kinds: { string }): boolean
			local count = #kinds
			if count < 5 then
				return false
			end
			for at = 1, count // 2 do
				if kinds[at] ~= kinds[count + 1 - at] then
					return false
				end
			end
			return true
		end,
	},
} :: { Combo }

Gates.comboById = {} :: { [string]: Combo }
for _, combo in Gates.combos do
	Gates.comboById[combo.id] = combo
end

return Gates
