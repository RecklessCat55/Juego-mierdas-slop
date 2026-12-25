--!strict
--[[
	Motivos para volver y para quedarse un rato más:
	· Racha diaria de 7 días (premios conocidos, sin azar). Faltar un día no borra
	  la racha: sólo la retrocede uno. Castigar una ausencia expulsa jugadores.
	· Regalos por tiempo jugado hoy, visibles con cuenta atrás.
]]

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

local Analytics = require(script.Parent.Analytics)
local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)
local Rewards = require(script.Parent.Rewards)

export type Gift = { minutes: number, reward: Rewards.Reward }

local Daily = {}

local days: { Rewards.Reward } = {}
local gifts: { Gift } = {}

local function today(): number
	return os.time() // 86400
end

--- La racha que cuenta hoy: cada día perdido la retrocede uno.
local function streakNow(daily: any): number
	local missed = if daily.last > 0 then math.max(0, today() - daily.last - 1) else 0
	return math.max(0, daily.streak - missed)
end

local function publish(player: Player, data: any)
	local daily = data.daily
	local streak = streakNow(daily)
	Pub.set(player, "daily", { ready = daily.last < today(), day = streak % #days + 1, streak = streak })
	Pub.set(player, "gifts", { secs = math.floor(data.gifts.secs), claimed = data.gifts.claimed })
end

local function rollover(data: any)
	if data.gifts.day ~= today() then
		data.gifts = { day = today(), secs = 0, claimed = 0 }
	end
end

local function claimDaily(player: Player)
	local data = Data.get(player)
	if not data or data.daily.last >= today() then
		return
	end
	local daily = data.daily
	daily.streak = streakNow(daily)
	local reward = days[daily.streak % #days + 1]
	daily.last = today()
	daily.streak += 1
	publish(player, data)
	Rewards.grant(player, reward, "Daily")
	Analytics.event(player, "Daily", daily.streak)
end

local function claimGift(player: Player)
	local data = Data.get(player)
	if not data then
		return
	end
	rollover(data)
	local gift = gifts[data.gifts.claimed + 1]
	if not gift or data.gifts.secs < gift.minutes * 60 then
		return
	end
	data.gifts.claimed += 1
	publish(player, data)
	Rewards.grant(player, gift.reward, "Gift")
end

function Daily.start(givenDays: { Rewards.Reward }, givenGifts: { Gift })
	days = givenDays
	gifts = givenGifts
	Data.onLoad(30, function(player, data)
		rollover(data)
		publish(player, data)
	end)
	Net.handle("ClaimDaily", claimDaily)
	Net.handle("ClaimGift", claimGift)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Data.players() do
				local data = Data.get(player)
				if data then
					rollover(data)
					data.gifts.secs += 5
					data.stats.playtime = (data.stats.playtime or 0) + 5
					publish(player, data)
				end
			end
		end
	end)
end

return Daily
