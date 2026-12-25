--!strict
--[[
	Contadores de por vida (lanzamientos, animales, vueltas…). Misiones, logros y
	clasificaciones se cuelgan de aquí, así que cada acción se cuenta UNA vez.
]]

local Signal = require(game:GetService("ReplicatedStorage").Shared.Kit.Signal)

local Data = require(script.Parent.Data)

local Stats = {}

--- (jugador, contador, valor nuevo, cuánto ha subido)
Stats.Changed = Signal.new() :: Signal.Signal<Player, string, number, number>

function Stats.get(player: Player, name: string): number
	local data = Data.get(player)
	return if data then (data.stats[name] or 0) else 0
end

function Stats.add(player: Player, name: string, amount: number)
	local data = Data.get(player)
	if not data or amount <= 0 then
		return
	end
	local value = (data.stats[name] or 0) + amount
	data.stats[name] = value
	Stats.Changed:Fire(player, name, value, amount)
end

--- Para récords: sólo sube.
function Stats.max(player: Player, name: string, value: number)
	local data = Data.get(player)
	if not data then
		return
	end
	local old = data.stats[name] or 0
	if value > old then
		data.stats[name] = value
		Stats.Changed:Fire(player, name, value, value - old)
	end
end

return Stats
