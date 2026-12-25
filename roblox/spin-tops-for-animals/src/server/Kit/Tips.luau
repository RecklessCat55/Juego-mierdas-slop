--!strict
--[[
	Consejos de una sola vez. El cliente decide cuándo viene a cuento; aquí sólo se
	apunta cuáles ha visto ya cada jugador (en once["tip_…"]) para no repetirlos nunca.
]]

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

local Analytics = require(script.Parent.Analytics)
local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)

local Tips = {}

function Tips.start(ids: { string })
	local valid: { [string]: boolean } = {}
	for _, id in ids do
		valid[id] = true
	end
	Net.handle("Tip", function(player: Player, id: string)
		local data = Data.get(player)
		local key = "tip_" .. id
		if not data or not valid[id] or data.once[key] then
			return
		end
		data.once[key] = true
		Pub.set(player, "once", data.once)
		Analytics.event(player, "Tip_" .. id)
	end)
end

return Tips
