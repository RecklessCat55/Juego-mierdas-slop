--!strict
--[[
	Único punto por el que entran y salen monedas. Comprueba saldo, evita
	desbordes y valores no finitos y deja rastro en la analítica económica.
]]

local Analytics = require(script.Parent.Analytics)
local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)

export type Currency = "cash" | "gems"

local Wallet = {}

local MAX = 1e60

function Wallet.balance(player: Player, currency: Currency): number
	local data = Data.get(player)
	return if data then data[currency] else 0
end

function Wallet.add(player: Player, currency: Currency, amount: number, kind: string, sku: string?)
	local data = Data.get(player)
	if not data or amount ~= amount or amount <= 0 then
		return
	end
	local balance = math.min(MAX, data[currency] + amount)
	data[currency] = balance
	if currency == "cash" then
		data.stats.earned = math.min(MAX, (data.stats.earned or 0) + amount)
	end
	Pub.set(player, currency, balance)
	Analytics.flow(player, currency, amount, balance, kind, sku, true)
end

function Wallet.canAfford(player: Player, currency: Currency, amount: number): boolean
	local data = Data.get(player)
	return data ~= nil and amount == amount and amount >= 0 and data[currency] >= amount
end

--- Devuelve true sólo si se ha cobrado.
function Wallet.spend(player: Player, currency: Currency, amount: number, kind: string, sku: string?): boolean
	if not Wallet.canAfford(player, currency, amount) then
		return false
	end
	local data = Data.get(player)
	if not data then
		return false
	end
	data[currency] -= amount
	Pub.set(player, currency, data[currency])
	Analytics.flow(player, currency, amount, data[currency], kind, sku, false)
	return true
end

function Wallet.set(player: Player, currency: Currency, amount: number)
	local data = Data.get(player)
	if data then
		data[currency] = math.clamp(amount, 0, MAX)
		Pub.set(player, currency, data[currency])
	end
end

function Wallet.start()
	Data.onLoad(10, function(player, data)
		Pub.set(player, "cash", data.cash)
		Pub.set(player, "gems", data.gems)
	end)
end

return Wallet
