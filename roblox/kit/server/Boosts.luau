--!strict
--[[
	Multiplicadores: pases, potenciadores temporales (sólo gastan tiempo jugando),
	potenciadores de servidor y amigos. Un único sitio decide «cuánto multiplica».

	Los juegos declaran qué aporta cada fuente:
	Boosts.define("x2cash", { stat = "cash", mult = 2 })
]]

local Players = game:GetService("Players")

local Data = require(script.Parent.Data)
local LiveConfig = require(script.Parent.LiveConfig)
local Pub = require(script.Parent.Pub)

export type Def = { stat: string, mult: number }

local Boosts = {}

local defs: { [string]: Def } = {}
--- Multiplicadores calculados fuera (pases, amigos, renacer…)
local providers: { { stat: string, fn: (player: Player, data: any) -> number } } = {}
--- id → instante (os.time) en que termina el potenciador de todo el servidor
local serverUntil: { [string]: number } = {}
local listeners: { (player: Player) -> () } = {}

function Boosts.define(id: string, def: Def)
	defs[id] = def
end

function Boosts.provide(stat: string, fn: (player: Player, data: any) -> number)
	table.insert(providers, { stat = stat, fn = fn })
end

--- Avisa cuando cambian los multiplicadores de alguien (para recalcular ingresos).
function Boosts.onChange(fn: (player: Player) -> ())
	table.insert(listeners, fn)
end

function Boosts.changed(player: Player)
	for _, fn in listeners do
		fn(player)
	end
end

local function publish(player: Player, data: any)
	local view: { [string]: number } = {}
	for id, seconds in data.boosts do
		view[id] = math.ceil(seconds)
	end
	Pub.set(player, "boosts", view)
end

function Boosts.multiplier(player: Player, stat: string): number
	local data = Data.get(player)
	if not data then
		return 1
	end
	local total = 1
	for id, seconds in data.boosts do
		local def = defs[id]
		if def and def.stat == stat and seconds > 0 then
			total *= def.mult
		end
	end
	local now = os.time()
	for id, untilTime in serverUntil do
		local def = defs[id]
		if def and def.stat == stat and untilTime > now then
			total *= def.mult
		end
	end
	for _, provider in providers do
		if provider.stat == stat then
			total *= provider.fn(player, data)
		end
	end
	return total
end

function Boosts.give(player: Player, id: string, seconds: number)
	assert(defs[id], `Potenciador desconocido: {id}`)
	local data = Data.get(player)
	if not data then
		return
	end
	data.boosts[id] = (data.boosts[id] or 0) + seconds
	publish(player, data)
	Boosts.changed(player)
end

function Boosts.giveServer(id: string, seconds: number)
	assert(defs[id], `Potenciador desconocido: {id}`)
	local now = os.time()
	serverUntil[id] = math.max(serverUntil[id] or 0, now) + seconds
	workspace:SetAttribute("Boost_" .. id, serverUntil[id])
	for _, player in Players:GetPlayers() do
		Boosts.changed(player)
	end
end

function Boosts.start()
	-- un ajuste en caliente (dinero x2…) también cambia lo que gana cada uno
	LiveConfig.onChange(function()
		for _, player in Data.players() do
			Boosts.changed(player)
		end
	end)
	Data.onLoad(20, function(player, data)
		publish(player, data)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Data.players() do
				local data = Data.get(player)
				if data and next(data.boosts) ~= nil then
					local ended = false
					for id, seconds in data.boosts do
						local left = seconds - 1
						if left <= 0 then
							data.boosts[id] = nil
							ended = true
						else
							data.boosts[id] = left
						end
					end
					publish(player, data)
					if ended then
						Boosts.changed(player)
					end
				end
			end
			local now = os.time()
			for id, untilTime in serverUntil do
				if untilTime <= now then
					serverUntil[id] = nil
					workspace:SetAttribute("Boost_" .. id, nil)
					for _, player in Players:GetPlayers() do
						Boosts.changed(player)
					end
				end
			end
		end
	end)
end

return Boosts
