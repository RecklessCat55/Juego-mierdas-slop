--!strict
--[[
	Tres misiones activas a la vez, siempre alcanzables: el objetivo sale de lo que
	el jugador ya hace (contadores de Stats) y crece un poco cada vez que completa
	esa misma misión. Al cobrar una entra otra: nunca hay lista vacía.
]]

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

local Analytics = require(script.Parent.Analytics)
local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)
local Rewards = require(script.Parent.Rewards)
local Stats = require(script.Parent.Stats)

export type Quest = {
	id: string,
	--- contador de Stats que la hace avanzar
	stat: string,
	goal: number,
	--- cuánto crece el objetivo cada vez (1.35 = +35 %)
	growth: number,
	max: number?,
	reward: Rewards.Reward,
	--- si ahora mismo se pueden hacer `missing` más; si no, ni sale ni se queda
	when: ((data: any, missing: number) -> boolean)?,
}
type Active = { id: string, goal: number, have: number }

local Quests = {}

local ACTIVE = 3
local list: { Quest } = {}
local byId: { [string]: Quest } = {}

local function publish(player: Player, data: any)
	Pub.set(player, "quests", data.quests.active)
end

local function goalFor(quest: Quest, data: any): number
	local times = data.quests.done[quest.id] or 0
	local goal = quest.goal * quest.growth ^ times
	-- cifras redondas: «Lanza 25» se entiende mejor que «Lanza 23»
	local step = if goal >= 1000 then 100 elseif goal >= 100 then 10 elseif goal >= 20 then 5 else 1
	return math.min(quest.max or math.huge, math.max(1, math.floor(goal / step + 0.5) * step))
end

local function refill(data: any)
	local active: { Active } = data.quests.active
	-- fuera las que ya no existan en esta versión o ya no se puedan terminar
	for i = #active, 1, -1 do
		local running = active[i]
		local quest = byId[running.id]
		local missing = running.goal - running.have
		if not quest or (quest.when and missing > 0 and not quest.when(data, missing)) then
			table.remove(active, i)
		end
	end
	while #active < ACTIVE do
		local best: Quest? = nil
		local bestScore = math.huge
		for order, quest in list do
			local busy = false
			for _, running in active do
				if running.id == quest.id then
					busy = true
				end
			end
			if not busy and (quest.when == nil or quest.when(data, goalFor(quest, data))) then
				-- primero las menos repetidas; a igualdad, el orden de la lista
				local score = (data.quests.done[quest.id] or 0) * 1000 + order
				if score < bestScore then
					bestScore = score
					best = quest
				end
			end
		end
		if not best then
			return
		end
		table.insert(active, { id = best.id, goal = goalFor(best, data), have = 0 })
	end
end

local function claim(player: Player, index: number)
	local data = Data.get(player)
	if not data then
		return
	end
	local active: { Active } = data.quests.active
	local running = active[index]
	if not running or running.have < running.goal then
		return
	end
	local quest = byId[running.id]
	if not quest then
		return
	end
	table.remove(active, index)
	data.quests.done[quest.id] = (data.quests.done[quest.id] or 0) + 1
	refill(data)
	publish(player, data)
	Rewards.grant(player, quest.reward, "Quest")
	Stats.add(player, "quests", 1)
	Pub.set(player, "questsDone", data.stats.quests)
	Analytics.event(player, "Quest_" .. quest.id)
end

function Quests.start(given: { Quest })
	list = given
	for _, quest in given do
		byId[quest.id] = quest
	end
	Data.onLoad(30, function(player, data)
		refill(data)
		Pub.set(player, "questsDone", data.stats.quests or 0)
		publish(player, data)
	end)
	Stats.Changed:Connect(function(player, name, _value, amount)
		local data = Data.get(player)
		if not data then
			return
		end
		local touched = false
		for _, running in data.quests.active :: { Active } do
			local quest = byId[running.id]
			if quest and quest.stat == name and running.have < running.goal then
				running.have = math.min(running.goal, running.have + amount)
				touched = true
			end
		end
		if touched then
			publish(player, data)
		end
	end)
	Net.handle("ClaimQuest", claim)
end

return Quests
