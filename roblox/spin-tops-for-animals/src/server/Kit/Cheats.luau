--!strict
--[[
	Órdenes de prueba (skill roblox-testing). Pasan por las mismas API que el juego
	real y la puerta está en el SERVIDOR: sólo Studio o el dueño de la experiencia.
	En el chat:  /gm cash 1e6   ·   /gm help
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

type Command = (player: Player, args: { string }) -> string?

local Cheats = {}

local commands: { [string]: Command } = {}

function Cheats.allowed(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

function Cheats.register(name: string, fn: Command)
	commands[name] = fn
end

function Cheats.run(player: Player, line: string)
	if not Cheats.allowed(player) then
		return
	end
	local words = string.split(line, " ")
	local name = string.lower(table.remove(words, 1) or "")
	local command = commands[name]
	if not command then
		local known: { string } = {}
		for key in commands do
			table.insert(known, key)
		end
		table.sort(known)
		Net.send(player, "Toast", "/gm " .. table.concat(known, " · "), "info")
		return
	end
	local ok, result = pcall(command, player, words)
	Net.send(player, "Toast", if ok then `GM {name}: {result or "ok"}` else `GM {name}: {result}`, "info")
end

function Cheats.start()
	local function listen(player: Player)
		if not Cheats.allowed(player) then
			return
		end
		player.Chatted:Connect(function(message: string)
			if string.sub(message, 1, 4) == "/gm " then
				Cheats.run(player, string.sub(message, 5))
			end
		end)
	end
	Players.PlayerAdded:Connect(listen)
	for _, player in Players:GetPlayers() do
		listen(player)
	end
	Net.handle("Cheat", Cheats.run)
end

return Cheats
