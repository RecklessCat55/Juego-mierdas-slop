--!strict
--[[ Misiones, premios diarios y regalos por tiempo. «cash» = minutos de tus ingresos. ]]

type Reward = { kind: string, n: number?, id: string?, min: number? }

local Cars = require(script.Parent.Cars)
local Config = require(script.Parent.Config)

type Quest = {
	id: string,
	stat: string,
	goal: number,
	growth: number,
	max: number?,
	reward: Reward,
	--- si ahora mismo se pueden hacer `missing` más; si no, ni sale ni se queda
	when: ((data: any, missing: number) -> boolean)?,
}

local Goals = {}

--- `stat` es lo que apunta el servidor con Stats.add
Goals.quests = {
	{ id = "laps", stat = "laps", goal = 40, growth = 1.6, max = 20000, reward = { kind = "cash", n = 2, min = 60 } },
	{ id = "perfect", stat = "perfects", goal = 3, growth = 1.5, max = 200, reward = { kind = "gems", n = 5 } },
	{ id = "buy", stat = "bought", goal = 2, growth = 1.4, max = 60, reward = { kind = "cash", n = 3, min = 150 } },
	{
		id = "gate",
		stat = "gates",
		goal = 2,
		growth = 1.2,
		max = 10,
		reward = { kind = "gems", n = 6 },
		-- con la pista llena no se pueden poner más: no puede ocupar un hueco
		when = function(data: any, missing: number): boolean
			return #data.gates + missing <= math.min(Config.Gates.maxSlots, Config.Gates.slots + data.rebirths)
		end,
	},
	{
		id = "gateup",
		stat = "gateups",
		goal = 6,
		growth = 1.4,
		max = 200,
		reward = { kind = "cash", n = 3, min = 200 },
	},
	{
		id = "upgrade",
		stat = "upgrades",
		goal = 10,
		growth = 1.4,
		max = 300,
		reward = { kind = "cash", n = 3, min = 200 },
	},
	{ id = "big", stat = "bigs", goal = 1, growth = 1.45, max = 40, reward = { kind = "gems", n = 6 } },
	{ id = "mutant", stat = "mutants", goal = 1, growth = 1.5, max = 40, reward = { kind = "gems", n = 6 } },
	{ id = "nyx", stat = "nyx", goal = 1, growth = 1.2, max = 5, reward = { kind = "gems", n = 12 } },
	{
		id = "found",
		stat = "found",
		goal = 3,
		growth = 1.2,
		max = 8,
		reward = { kind = "gems", n = 8 },
		-- sólo si quedan bastantes modelos por descubrir (el de Nyx no sale en el desfile)
		when = function(data: any, missing: number): boolean
			local left = 0
			for _, car in Cars.list do
				if not Cars.SPECIAL[car.id] and not data.index[car.id] then
					left += 1
				end
			end
			return left >= missing
		end,
	},
} :: { Quest }

Goals.days = {
	{ kind = "cash", n = 10, min = 500 },
	{ kind = "gems", n = 10 },
	{ kind = "boost", id = "x2cash", n = 900 },
	{ kind = "gems", n = 20 },
	{ kind = "boost", id = "rush", n = 900 },
	{ kind = "cash", n = 60, min = 8000 },
	{ kind = "car", id = "toaster/3/3" },
} :: { Reward }

Goals.gifts = {
	{ minutes = 2, reward = { kind = "cash", n = 3, min = 150 } },
	{ minutes = 5, reward = { kind = "gems", n = 5 } },
	{ minutes = 10, reward = { kind = "boost", id = "x2cash", n = 300 } },
	{ minutes = 15, reward = { kind = "cash", n = 8, min = 1500 } },
	{ minutes = 22, reward = { kind = "gems", n = 10 } },
	{ minutes = 30, reward = { kind = "boost", id = "rush", n = 600 } },
	{ minutes = 45, reward = { kind = "cash", n = 20, min = 8000 } },
	{ minutes = 60, reward = { kind = "gems", n = 25 } },
} :: { { minutes: number, reward: Reward } }

--- Pasos del tutorial, en orden (analítica de embudo)
Goals.steps = { "Turbo", "Perfect", "Upgrade", "Gate", "Order", "Car", "Upgrade3", "Quest", "Done" }

--- Consejos que se dan una sola vez (Controllers/Coach)
Goals.tips = { "green", "order", "combo", "spots", "stunt", "auto", "rebirth", "perks", "race" }

return Goals
