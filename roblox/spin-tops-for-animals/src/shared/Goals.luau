--!strict
--[[ Misiones, premios diarios y regalos por tiempo. «cash» = minutos de tus ingresos. ]]

local Species = require(script.Parent.Species)

type Reward = { kind: string, n: number?, id: string?, min: number? }

type Quest = {
	id: string,
	stat: string,
	goal: number,
	growth: number,
	max: number?,
	reward: Reward,
	when: ((data: any, missing: number) -> boolean)?,
}

local Goals = {}

--- ¿Quedan tantas especies por descubrir? Los secretos no cuentan (casi nunca salen) ni
--- los voladores (hay que cazarlos saltando).
local function unseen(data: any, missing: number): boolean
	local left = 0
	for _, species in Species.list do
		if species.rarity ~= "Secret" and not species.air and not data.index[species.id] then
			left += 1
		end
	end
	return left >= missing
end

Goals.quests = {
	{
		id = "launch",
		stat = "launches",
		goal = 8,
		growth = 1.5,
		max = 400,
		reward = { kind = "cash", n = 2, min = 60 },
	},
	{
		id = "knock",
		stat = "knocks",
		goal = 15,
		growth = 1.6,
		max = 3000,
		reward = { kind = "cash", n = 3, min = 150 },
	},
	{ id = "perfect", stat = "perfects", goal = 3, growth = 1.5, max = 100, reward = { kind = "gems", n = 5 } },
	{
		id = "upgrade",
		stat = "upgrades",
		goal = 10,
		growth = 1.4,
		max = 300,
		reward = { kind = "cash", n = 3, min = 200 },
	},
	{ id = "wall", stat = "walls", goal = 1, growth = 1.25, max = 12, reward = { kind = "gems", n = 8 } },
	{ id = "big", stat = "bigs", goal = 2, growth = 1.45, max = 60, reward = { kind = "gems", n = 5 } },
	{ id = "mutant", stat = "mutants", goal = 1, growth = 1.5, max = 50, reward = { kind = "gems", n = 6 } },
	{ id = "epic", stat = "epics", goal = 3, growth = 1.5, max = 120, reward = { kind = "cash", n = 5, min = 500 } },
	{ id = "nyx", stat = "nyx", goal = 1, growth = 1.2, max = 5, reward = { kind = "gems", n = 12 } },
	{
		id = "found",
		stat = "found",
		goal = 4,
		growth = 1.2,
		max = 10,
		reward = { kind = "gems", n = 8 },
		when = unseen,
	},
} :: { Quest }

Goals.days = {
	{ kind = "cash", n = 10, min = 500 },
	{ kind = "gems", n = 10 },
	{ kind = "boost", id = "x2cash", n = 900 },
	{ kind = "gems", n = 20 },
	{ kind = "boost", id = "x2power", n = 900 },
	{ kind = "cash", n = 60, min = 8000 },
	-- una vaca enorme de oro: da gusto verla sin saltarse media partida
	{ kind = "pet", id = "cow/3/2" },
} :: { Reward }

Goals.gifts = {
	{ minutes = 2, reward = { kind = "cash", n = 3, min = 150 } },
	{ minutes = 5, reward = { kind = "gems", n = 5 } },
	{ minutes = 10, reward = { kind = "boost", id = "x2cash", n = 300 } },
	{ minutes = 15, reward = { kind = "cash", n = 8, min = 1500 } },
	{ minutes = 22, reward = { kind = "gems", n = 10 } },
	{ minutes = 30, reward = { kind = "boost", id = "x2power", n = 600 } },
	{ minutes = 45, reward = { kind = "cash", n = 20, min = 8000 } },
	{ minutes = 60, reward = { kind = "gems", n = 25 } },
} :: { { minutes: number, reward: Reward } }

--- Consejos que se dan una sola vez (Controllers/Coach)
Goals.tips = { "green", "wall", "pens", "auto", "rebirth", "perks", "nyx", "dash", "fav", "flyer", "special", "pull" }

return Goals
