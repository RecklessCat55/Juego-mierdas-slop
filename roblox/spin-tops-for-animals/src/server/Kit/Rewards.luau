--!strict
--[[
	Un premio es un dato, no código: { kind = "cash", n = 10 }. Diario, regalos por
	tiempo, misiones, códigos, compras y jefes comparten este vocabulario, y cada
	juego registra sus premios propios (un animal, un coche…).
	En «cash», n son MINUTOS de ingresos: el premio vale lo mismo el día 1 que el 30.
]]

local Net = require(game:GetService("ReplicatedStorage").Shared.Kit.Net)

local Boosts = require(script.Parent.Boosts)
local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)
local Wallet = require(script.Parent.Wallet)

export type Reward = { kind: string, n: number?, id: string?, min: number? }
type Granter = (player: Player, reward: Reward, source: string) -> any?

local Rewards = {}

local granters: { [string]: Granter } = {}
local incomeOf: (player: Player) -> number = function(_player: Player): number
	return 0
end

function Rewards.register(kind: string, fn: Granter)
	granters[kind] = fn
end

local publishing = false

--- Publica `base`, el ingreso con el que se pagan los premios por minutos: es el
--- que la interfaz debe usar para enseñarlos.
function Rewards.publish(player: Player)
	Pub.set(player, "base", incomeOf(player))
end

--- El juego dice cuánto gana por segundo cada jugador (sin potenciadores temporales).
function Rewards.setIncome(fn: (player: Player) -> number)
	incomeOf = fn
	if publishing then
		return
	end
	publishing = true
	-- se publica sola aunque el juego no llame a publish al cambiar
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Data.players() do
				Rewards.publish(player)
			end
		end
	end)
end

--- Dinero equivalente a n minutos de ingresos, con un mínimo.
function Rewards.cashFor(player: Player, minutes: number, minimum: number?): number
	return math.floor(math.max(minimum or 50 * minutes, incomeOf(player) * 60 * minutes))
end

--- Entrega y avisa al cliente para que lo celebre. `source` va a la analítica.
function Rewards.grant(player: Player, reward: Reward, source: string, quiet: boolean?): boolean
	if not Data.get(player) then
		return false
	end
	local granter = granters[reward.kind]
	if not granter then
		warn(`[Rewards] premio desconocido: {reward.kind}`)
		return false
	end
	local detail = granter(player, reward, source)
	if not quiet then
		Net.send(player, "Reward", reward.kind, detail, reward.id, source)
	end
	return true
end

Rewards.register("cash", function(player, reward, source)
	local amount = Rewards.cashFor(player, reward.n or 1, reward.min)
	Wallet.add(player, "cash", amount, source)
	return amount
end)

Rewards.register("gems", function(player, reward, source)
	Wallet.add(player, "gems", reward.n or 1, source)
	return reward.n or 1
end)

Rewards.register("boost", function(player, reward)
	Boosts.give(player, reward.id or "x2cash", reward.n or 300)
	return reward.n or 300
end)

return Rewards
