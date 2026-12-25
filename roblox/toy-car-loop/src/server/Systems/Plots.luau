--!strict
--[[
	Reparto de parcelas y lo que se ve de cada pista desde fuera. Todo son atributos de
	la parcela: se replican solos, también a quien llega tarde, y sólo cuando cambian.
	Los coches no viajan por la red: cada cliente los coloca a partir de `Run`.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Layout = require(Shared.Util.Layout)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Data = require(Kit.Data)
local Pub = require(Kit.Pub)

local Plots = {}

local owners: { [number]: Player } = {}
local plotOf: { [Player]: number } = {}

local function home(index: number): Instance
	return workspace:WaitForChild("Map"):WaitForChild("Plots"):WaitForChild(tostring(index))
end

function Plots.indexOf(player: Player): number?
	return plotOf[player]
end

--- Lleva al jugador delante de su pista.
function Plots.place(player: Player)
	local index = plotOf[player]
	local character = player.Character
	if index and character then
		character:PivotTo(Layout.spawn(index))
	end
end

--- La pista tal y como está: coches, puertas, circuito y sitios de puerta.
function Plots.publish(player: Player, data: Types.Profile)
	local index = plotOf[player]
	if not index then
		return
	end
	local cars: { { any } } = {}
	for slot, car in data.garage do
		cars[slot] = { car.c, car.z, car.m }
	end
	local gates: { { any } } = {}
	for slot, gate in data.gates do
		gates[slot] = { gate.k, gate.l }
	end
	local plot = home(index)
	plot:SetAttribute("Layout", data.layout)
	plot:SetAttribute("Slots", Economy.gateSlots(data))
	plot:SetAttribute("Gates", HttpService:JSONEncode(gates))
	plot:SetAttribute("Cars", HttpService:JSONEncode(cars))
end

--- Avance de la pista: «d0|t0|velocidad|ánimo» (0 normal, 1 turbo, 2 derrape,
--- 3 premio por turbo perfecto).
function Plots.publishRun(player: Player, run: Types.Run, mood: number)
	local index = plotOf[player]
	if index then
		home(index):SetAttribute("Run", string.format("%.3f|%.3f|%.3f|%d", run.d0, run.t0, run.rate, mood))
	end
end

local function clear(index: number)
	local plot = home(index)
	plot:SetAttribute("Owner", 0)
	plot:SetAttribute("OwnerName", "")
	plot:SetAttribute("Layout", 1)
	plot:SetAttribute("Slots", Config.Gates.slots)
	plot:SetAttribute("Gates", "[]")
	plot:SetAttribute("Cars", "[]")
	plot:SetAttribute("Run", "0|0|0|0")
end

local function assign(player: Player)
	for index = 1, Config.World.plots do
		if not owners[index] then
			owners[index] = player
			plotOf[player] = index
			local plot = home(index)
			plot:SetAttribute("Owner", player.UserId)
			plot:SetAttribute("OwnerName", player.DisplayName)
			Pub.set(player, "plot", index)
			return
		end
	end
end

local function release(player: Player)
	local index = plotOf[player]
	if index then
		plotOf[player] = nil
		owners[index] = nil
		clear(index)
	end
end

function Plots.start()
	for index = 1, Config.World.plots do
		clear(index)
	end
	local function welcome(player: Player)
		assign(player)
		player.CharacterAdded:Connect(function(character: Model)
			character:WaitForChild("HumanoidRootPart", 10)
			-- un instante: el motor coloca primero en el punto de aparición
			task.wait()
			Plots.place(player)
		end)
	end
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		task.spawn(welcome, player)
	end
	Players.PlayerRemoving:Connect(release)
	Data.onLoad(60, Plots.place)
end

return Plots
