--!strict
--[[
	La Fiebre de cada persona (docs/DOPAMINA.md §1). La cuenta la lleva el servidor
	con los mismos sucesos que ve el cliente y sólo aquí se aplica el ×2. Los demás
	la ven por el atributo `Hype` del Player (con `PowerTier` y `SpinTier`, lo que
	lleva mejorada la peonza).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cheer = require(Shared.Util.Cheer)
local Hype = require(Shared.Kit.Hype)
local Net = require(Shared.Kit.Net)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Data = require(Kit.Data)
local Pub = require(Kit.Pub)

local Runs = require(script.Parent.Runs)

local Fever = {}

type Seat = { state: Hype.State, volley: Cheer.Volley, level: number, fever: number, joined: number }

local seats: { [Player]: Seat } = {}

local function seatOf(player: Player): Seat
	local seat = seats[player]
	if not seat then
		seat = { state = Hype.new(), volley = Cheer.volley(), level = 0, fever = 0, joined = os.clock() }
		seats[player] = seat
	end
	return seat
end

--- Cuenta al dueño y a los demás, sólo cuando cambia.
local function sync(player: Player, seat: Seat)
	local state = seat.state
	if state.level == seat.level and state.fever == seat.fever then
		return
	end
	seat.level, seat.fever = state.level, state.fever
	player:SetAttribute("Hype", state.level)
	Net.send(player, "Fever", state.value, state.fever, state.level)
end

local function observe(player: Player, events: { Types.RunEvent }, fallen: { [number]: Types.Animal }, driven: boolean)
	local data = Data.get(player) :: any
	if not data then
		return
	end
	local seat = seatOf(player)
	local now = workspace:GetServerTimeNow()
	-- la primera Fiebre se concede siempre, también en automático
	local auto = data.auto == true and not driven and data.fevered
	seat.state.hold = not data.fevered
	for _, event in events do
		local points = Cheer.points(event, fallen[event.id], seat.volley)
		if points > 0 then
			if not data.fevered then
				points *= Cheer.rookie(os.clock() - seat.joined)
			end
			Hype.feed(seat.state, points, now, auto)
			if seat.state.fever > 0 and not data.fevered then
				data.fevered = true
				seat.state.hold = false
				auto = data.auto == true and not driven
				Pub.set(player, "fevered", true)
			end
		end
	end
	sync(player, seat)
end

function Fever.multiplier(player: Player): number
	local seat = seats[player]
	return if seat and Hype.isFever(seat.state, workspace:GetServerTimeNow()) then 2 else 1
end

function Fever.init()
	local cash = Runs.cashMultiplier
	Runs.cashMultiplier = function(player: Player): number
		return cash(player) * Fever.multiplier(player)
	end
	local before = Runs.observe
	Runs.observe = function(player, events, fallen, driven)
		before(player, events, fallen, driven)
		observe(player, events, fallen, driven)
	end
	Data.onLoad(60, function(player)
		local data = Data.get(player) :: any
		seatOf(player).state.hold = not data.fevered
		Pub.set(player, "fevered", data.fevered)
		player:SetAttribute("Hype", 0)
		Net.send(player, "Fever", 0, 0, 0)
	end)
end

function Fever.start()
	Players.PlayerRemoving:Connect(function(player)
		seats[player] = nil
	end)
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since < 0.25 then
			return
		end
		since = 0
		local now = workspace:GetServerTimeNow()
		for player, seat in seats do
			Hype.step(seat.state, now)
			sync(player, seat)
		end
		for _, player in Data.players() do
			local data = Data.get(player) :: any
			local power = math.min(5, data.power // 10)
			local spin = math.min(5, data.spin // 10)
			if player:GetAttribute("PowerTier") ~= power then
				player:SetAttribute("PowerTier", power)
			end
			if player:GetAttribute("SpinTier") ~= spin then
				player:SetAttribute("SpinTier", spin)
			end
		end
	end)
end

return Fever
