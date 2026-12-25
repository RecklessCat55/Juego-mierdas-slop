--!strict
--[[ Códigos promocionales. La lista vive SÓLO en el servidor (nadie puede leerla). ]]

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

local Analytics = require(script.Parent.Analytics)
local Data = require(script.Parent.Data)
local Rewards = require(script.Parent.Rewards)

export type Code = { rewards: { Rewards.Reward }, expires: number? }

local Codes = {}

function Codes.start(list: { [string]: Code })
	Net.handle("Redeem", function(player: Player, raw: string)
		local data = Data.get(player)
		if not data then
			return
		end
		local key = string.upper((string.gsub(raw, "%s", "")))
		local code = list[key]
		if not code or (code.expires and os.time() > code.expires) then
			Net.send(player, "Toast", "code_bad", "bad")
			return
		end
		if data.codes[key] then
			Net.send(player, "Toast", "code_used", "bad")
			return
		end
		data.codes[key] = os.time()
		for _, reward in code.rewards do
			Rewards.grant(player, reward, "Code")
		end
		Analytics.event(player, "Code_" .. key)
	end)
end

return Codes
