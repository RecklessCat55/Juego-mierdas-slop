--!strict
--[[ Preferencias del jugador (música, efectos, vibración). Se guardan con el perfil. ]]

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)

local Settings = {}

function Settings.start()
	Data.onLoad(15, function(player, data)
		Pub.set(player, "settings", data.settings)
	end)
	Net.handle("SetSetting", function(player: Player, key: string, value: boolean)
		local data = Data.get(player)
		if data and data.settings[key] ~= nil then
			data.settings[key] = value
			Pub.set(player, "settings", data.settings)
		end
	end)
end

return Settings
