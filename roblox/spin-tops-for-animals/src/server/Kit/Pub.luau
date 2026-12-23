--!strict
--[[
	Estado público de cada jugador, propiedad del servidor. Los cambios se agrupan
	y se envían como mucho 10 veces por segundo; al entrar (o al recargar) el
	cliente recibe la foto completa.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Kit.Net)

type Mirror = { values: { [string]: any }, dirty: { [string]: boolean }, ready: boolean }

local Pub = {}

local FLUSH = 0.1
local mirrors: { [Player]: Mirror } = {}
local readyHooks: { (player: Player) -> () } = {}

local function mirrorOf(player: Player): Mirror
	local mirror = mirrors[player]
	if not mirror then
		mirror = { values = {}, dirty = {}, ready = false }
		mirrors[player] = mirror
	end
	return mirror
end

function Pub.set(player: Player, key: string, value: any)
	if player.Parent ~= Players then
		return
	end
	local mirror = mirrorOf(player)
	if type(value) ~= "table" and mirror.values[key] == value then
		return
	end
	mirror.values[key] = value
	mirror.dirty[key] = true
end

function Pub.get(player: Player, key: string): any
	local mirror = mirrors[player]
	return if mirror then mirror.values[key] else nil
end

function Pub.isReady(player: Player): boolean
	local mirror = mirrors[player]
	return mirror ~= nil and mirror.ready
end

--- El cliente ya escucha: momento de mandarle fotos completas (quien llega tarde
--- recibe el estado entero, no sólo los cambios).
function Pub.onReady(fn: (player: Player) -> ())
	table.insert(readyHooks, fn)
end

local function flush()
	for player, mirror in mirrors do
		if mirror.ready and next(mirror.dirty) ~= nil then
			local patch: { [string]: any } = {}
			for key in mirror.dirty do
				patch[key] = mirror.values[key]
			end
			table.clear(mirror.dirty)
			Net.send(player, "State", patch)
		end
	end
end

function Pub.start()
	Net.handle("Ready", function(player: Player)
		local mirror = mirrorOf(player)
		mirror.ready = true
		-- foto completa en el siguiente envío
		for key in mirror.values do
			mirror.dirty[key] = true
		end
		for _, fn in readyHooks do
			task.spawn(fn, player)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= FLUSH then
			acc = 0
			flush()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		-- tras los manejadores de salida, que aún pueden leer valores
		task.defer(function()
			mirrors[player] = nil
		end)
	end)
end

return Pub
