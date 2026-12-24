--!strict
--[[
	Envoltorio de AnalyticsService: nunca rompe el juego y agrupa la economía
	(los ingresos pasivos generarían miles de eventos).
	Embudo de bienvenida, embudos propios, economía y eventos sueltos aparecen
	en el Creator Dashboard sin configurar nada.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Try = require(ReplicatedStorage.Shared.Kit.Try)

type Flow = {
	player: Player,
	currency: string,
	kind: string,
	sku: string,
	amount: number,
	balance: number,
	source: boolean,
}

local Analytics = {}

local FLUSH_SECONDS = 60
local flows: { [Player]: { [string]: Flow } } = {}
local lastStep: { [Player]: number } = {}

local function safe(fn: () -> ())
	-- en Studio no se registra: ensuciaría los datos reales
	if RunService:IsStudio() then
		return
	end
	local ok, err = Try(fn)
	if not ok then
		warn(`[Analytics] {err}`)
	end
end

--- Pasos del embudo de bienvenida, sólo hacia delante.
function Analytics.step(player: Player, step: number, name: string)
	if (lastStep[player] or 0) >= step then
		return
	end
	lastStep[player] = step
	safe(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function Analytics.event(player: Player, name: string, value: number?)
	safe(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
end

function Analytics.funnel(player: Player, funnel: string, session: string, step: number, name: string)
	safe(function()
		AnalyticsService:LogFunnelStepEvent(player, funnel, session, step, name)
	end)
end

function Analytics.flow(
	player: Player,
	currency: string,
	amount: number,
	balance: number,
	kind: string,
	sku: string?,
	isSource: boolean
)
	local mine = flows[player]
	if not mine then
		mine = {}
		flows[player] = mine
	end
	local key = `{currency}|{kind}|{sku or ""}|{isSource}`
	local flow = mine[key]
	if flow then
		flow.amount += amount
		flow.balance = balance
	else
		mine[key] = {
			player = player,
			currency = currency,
			kind = kind,
			sku = sku or "",
			amount = amount,
			balance = balance,
			source = isSource,
		}
	end
end

local function flush(player: Player)
	local mine = flows[player]
	if not mine then
		return
	end
	flows[player] = nil
	for _, flow in mine do
		safe(function()
			AnalyticsService:LogEconomyEvent(
				player,
				if flow.source then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
				flow.currency,
				flow.amount,
				flow.balance,
				flow.kind,
				flow.sku
			)
		end)
	end
end

function Analytics.start()
	Players.PlayerRemoving:Connect(function(player)
		flush(player)
		flows[player] = nil
		lastStep[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(FLUSH_SECONDS)
			for player in flows do
				flush(player)
			end
		end
	end)
end

return Analytics
