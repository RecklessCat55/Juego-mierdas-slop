--!strict
--[[
	Nyx: cada 10 minutos, en todos los servidores a la vez, su peonza gigante toma
	el estadio y el servidor entero la reta. Aquí sí hay física continua en el
	servidor (Util/Bowl); los clientes reciben 12 fotos por segundo e interpolan.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Bowl = require(Shared.Util.Bowl)
local Config = require(Shared.Config)
local Net = require(Shared.Kit.Net)
local Rng = require(Shared.Kit.Rng)
local RunSim = require(Shared.Util.RunSim)
local Sky = require(Shared.Util.Sky)

local Kit = script.Parent.Parent.Kit
local Data = require(Kit.Data)
local Pub = require(Kit.Pub)
local Rewards = require(Kit.Rewards)
local Stats = require(Kit.Stats)

local Plots = require(script.Parent.Plots)

local Nyx = {}

--- Quien está en un duelo no entra a la pelea (lo rellena Duels).
Nyx.blocked = function(_player: Player): boolean
	return false
end

local SEND = 1 / 12
type Fight = {
	state: Bowl.State,
	--- hora del servidor en la que acaba
	endsAt: number,
	--- cuántas personas a la vez cuentan ya en la vida de Nyx
	counted: number,
	damage: { [Player]: number },
	readyAt: { [Player]: number },
}

local fight: Fight? = nil
local joined: { [Player]: boolean } = {}
local loop: RBXScriptConnection? = nil

function Nyx.isFighting(player: Player): boolean
	return fight ~= nil and joined[player] == true
end

local function encode(state: Bowl.State): buffer
	-- giro 0 = tumbada, esperando un rescate
	local out = buffer.create(13 + 10 * #state.tops)
	buffer.writei16(out, 0, math.floor(state.boss.x * 100))
	buffer.writei16(out, 2, math.floor(state.boss.z * 100))
	buffer.writef32(out, 4, state.hp)
	buffer.writeu8(out, 8, state.read)
	buffer.writeu8(out, 9, if state.rage then 1 else 0)
	buffer.writeu8(out, 10, math.clamp(math.floor(state.readIn * 10), 0, 255))
	buffer.writeu8(out, 11, #state.tops)
	for index, top in state.tops do
		local at = 13 + (index - 1) * 10
		buffer.writeu8(out, at, top.key)
		buffer.writei16(out, at + 1, math.floor(top.x * 100))
		buffer.writei16(out, at + 3, math.floor(top.z * 100))
		buffer.writeu8(out, at + 5, if top.down > 0 then 0 else math.clamp(math.ceil(top.spin * 200), 1, 255))
		buffer.writeu8(out, at + 6, top.band)
	end
	return out
end

local function finish(current: Fight, won: boolean)
	fight = nil
	if loop then
		loop:Disconnect()
		loop = nil
	end
	local n = Config.Nyx
	local bestPlayer: Player? = nil
	local best = 0
	for player, amount in current.damage do
		if amount > best then
			bestPlayer, best = player, amount
		end
	end
	for player, amount in current.damage do
		if player.Parent == Players and amount > 0 then
			local star = player == bestPlayer
			Rewards.grant(player, { kind = "cash", n = if won then n.winMinutes else n.loseMinutes, min = 200 }, "Nyx")
			Rewards.grant(
				player,
				{ kind = "gems", n = (if won then n.winGems else n.loseGems) + (if star then 3 else 0) },
				"Nyx"
			)
			local data = Data.get(player)
			if won and data then
				Stats.add(player, "nyx", 1)
				data.nyxWins += 1
				Pub.set(player, "nyxWins", data.nyxWins)
				if data.nyxWins == n.winsForTop then
					Rewards.grant(player, { kind = "top", id = "lanegra" }, "Nyx")
				end
			end
		end
	end
	Net.sendAll("Nyx", "end", won, if bestPlayer then bestPlayer.DisplayName else "")
	for player in joined do
		Pub.set(player, "fighting", false)
	end
	table.clear(joined)
end

--- Quién pelea con la peonza de esa parcela.
local function fighterAt(key: number): Player?
	for player in joined do
		if Plots.indexOf(player) == key then
			return player
		end
	end
	return nil
end

--- Empieza la pelea (la llama el reloj o una orden de prueba).
function Nyx.begin()
	if fight then
		return
	end
	local state = Bowl.new(1, Rng.new(os.time()))
	local current: Fight = {
		state = state,
		endsAt = workspace:GetServerTimeNow() + Config.Nyx.duration,
		counted = 1,
		damage = {},
		readyAt = {},
	}
	fight = current
	Net.sendAll("Nyx", "begin", current.endsAt, state.maxHp)
	local acc = 0
	loop = RunService.Heartbeat:Connect(function(dt: number)
		local hits, fallen, rescues = Bowl.step(state, math.min(dt, 0.1))
		for _, hit in hits do
			local player = fighterAt(hit.key)
			if player then
				current.damage[player] = (current.damage[player] or 0) + hit.damage
			end
			Net.sendAll("NyxHit", hit.key, hit.damage, hit.weak, hit.x, hit.z)
		end
		for _, key in fallen do
			local player = fighterAt(key)
			if player then
				current.readyAt[player] = os.clock() + Config.Nyx.relaunch
			end
		end
		for _, rescue in rescues do
			local saved, helper = fighterAt(rescue.key), fighterAt(rescue.by)
			if saved and helper then
				current.readyAt[saved] = nil
				-- cuenta para ser la persona más útil de la pelea
				current.damage[helper] = (current.damage[helper] or 0) + 1.5
				Stats.add(helper, "rescue", 1)
				Net.sendAll("Nyx", "rescue", rescue.key, rescue.by, helper.DisplayName)
			end
		end
		acc += dt
		-- sin nadie dentro basta con que se la vea dar vueltas
		if acc >= (if next(joined) then SEND else SEND * 4) then
			acc = 0
			Net.sendAll("NyxState", encode(state), state.maxHp)
		end
		if state.hp <= 0 then
			finish(current, true)
		elseif workspace:GetServerTimeNow() >= current.endsAt then
			finish(current, false)
		end
	end)
end

function Nyx.launch(player: Player, power: number)
	local current = fight
	local index = Plots.indexOf(player)
	if not current or not index then
		return
	end
	local own = Bowl.find(current.state, index)
	if (own and own.down <= 0) or (current.readyAt[player] or 0) > os.clock() then
		return
	end
	local _, perfect = RunSim.launchMult(power)
	Bowl.launch(current.state, index, power, perfect)
	Stats.add(player, "launches", 1)
end

local function join(player: Player, on: boolean)
	local current = fight
	if not current or not Data.get(player) or (on and Nyx.blocked(player)) then
		return
	end
	if on and not joined[player] then
		joined[player] = true
		-- Nyx sólo crece cuando hay más gente a la vez que nunca: salir y volver
		-- a entrar no la cura
		local inside = 0
		for _ in joined do
			inside += 1
		end
		if inside > current.counted then
			current.counted = inside
			Bowl.addPlayer(current.state)
		end
	elseif not on then
		joined[player] = nil
	end
	Pub.set(player, "fighting", joined[player] == true)
end

function Nyx.init()
	Net.handle("JoinNyx", join)
	Data.onLoad(50, function(player)
		Pub.set(player, "fighting", false)
		local current = fight
		if current then
			Net.send(player, "Nyx", "begin", current.endsAt, current.state.maxHp)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		joined[player] = nil
		local current = fight
		if current then
			current.damage[player] = nil
			current.readyAt[player] = nil
		end
	end)
end

function Nyx.start()
	local lastSlot = 0
	while true do
		task.wait(1)
		local now = workspace:GetServerTimeNow()
		local at = Sky.nyxAt(now)
		-- sólo en los primeros segundos de su hora: un servidor recién abierto a
		-- mitad de combate espera al siguiente
		if now >= at and now < at + 5 and at ~= lastSlot then
			lastSlot = at
			Nyx.begin()
		end
	end
end

return Nyx
