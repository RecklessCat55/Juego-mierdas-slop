--!strict
--[[
	Jugar con amigos es una de las señales que más pesan en las recomendaciones de
	Roblox (días de juego conjunto), así que se premia de verdad:
	· +X % de ingresos por cada amigo en el servidor.
	· Quien llega invitado empieza con regalo, y quien invitó cobra aunque esté en
	  otro servidor o desconectado (mensaje de ProfileStore).
]]

local Players = game:GetService("Players")

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

local Analytics = require(script.Parent.Analytics)
local Boosts = require(script.Parent.Boosts)
local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)
local Rewards = require(script.Parent.Rewards)
local Stats = require(script.Parent.Stats)

export type Options = {
	perFriend: number,
	maxFriends: number,
	newcomer: { Rewards.Reward },
	inviter: { Rewards.Reward },
	--- tope de invitados premiados por jugador
	maxInvited: number,
}

local Social = {}

local options: Options
local friends: { [Player]: number } = {}

local function count(player: Player)
	local ok, list = pcall(function()
		return player:GetFriendsInServerAsync()
	end)
	if player.Parent ~= Players then
		return
	end
	local now = if ok and type(list) == "table" then #list else 0
	if friends[player] ~= now then
		friends[player] = now
		Pub.set(player, "friends", now)
		Boosts.changed(player)
	end
end

local function recount()
	for _, player in Players:GetPlayers() do
		task.spawn(count, player)
	end
end

function Social.friendCount(player: Player): number
	return friends[player] or 0
end

function Social.start(given: Options)
	options = given
	Boosts.provide("cash", function(player: Player): number
		return 1 + options.perFriend * math.min(options.maxFriends, friends[player] or 0)
	end)
	Data.onLoad(40, function(player, data, isNew)
		friends[player] = 0
		Pub.set(player, "friends", 0)
		task.spawn(recount)
		if not isNew or data.referredBy ~= 0 then
			return
		end
		local ok, join = pcall(function()
			return player:GetJoinData()
		end)
		local inviter = if ok and join then tonumber((join :: any).ReferredByPlayerId) or 0 else 0
		if inviter <= 0 or inviter == player.UserId then
			return
		end
		data.referredBy = inviter
		for index, reward in options.newcomer do
			Rewards.grant(player, reward, "Invited", index > 1)
		end
		Data.message(inviter, { kind = "invited", from = player.UserId })
		Analytics.event(player, "Joined_by_invite")
	end)
	Data.onMessage("invited", function(player, data, message)
		local from = tostring(message.from)
		if data.invited[from] then
			return
		end
		local total = 0
		for _ in data.invited do
			total += 1
		end
		if total >= options.maxInvited then
			return
		end
		data.invited[from] = true
		for index, reward in options.inviter do
			Rewards.grant(player, reward, "Invite", index > 1)
		end
		Stats.add(player, "invited", 1)
	end)
	Players.PlayerRemoving:Connect(function(player)
		friends[player] = nil
		task.delay(1, recount)
	end)
	Net.handle("InviteOpened", function(player: Player)
		Analytics.event(player, "Invite_opened")
	end)
end

return Social
