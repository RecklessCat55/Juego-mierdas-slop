--!strict
--[[
	Reparto de parcelas y colocación del jugador. La parcela publica dueño y
	animales como atributos: se replican solos, también a quien llega tarde.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Util.Layout)
local Types = require(Shared.Types)

local Data = require(script.Parent.Parent.Kit.Data)
local Pub = require(script.Parent.Parent.Kit.Pub)

local Plots = {}

local owners: { [number]: Player } = {}
local plotOf: { [Player]: number } = {}

local function home(index: number): Instance
	return workspace:WaitForChild("Map"):WaitForChild("Plots"):WaitForChild(tostring(index))
end

local GOLD = Color3.fromRGB(255, 205, 40)

local function paintName(index: number, text: string, vip: boolean?)
	local sign = home(index):FindFirstChild("Sign")
	if not sign then
		return
	end
	for _, gui in sign:GetChildren() do
		local label = gui:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.Text = text
			label.TextColor3 = if vip then GOLD else Color3.new(1, 1, 1)
			label.TextStrokeTransparency = if vip then 0 else 1
		end
	end
end

function Plots.indexOf(player: Player): number?
	return plotOf[player]
end

--- Lleva al jugador a su sitio de lanzamiento de una zona (o a casa con zona 0).
function Plots.place(player: Player, zone: number)
	local index = plotOf[player]
	local character = player.Character
	if not index or not character then
		return
	end
	if zone <= 0 then
		local center = Layout.plotCenter(index)
		local at = Vector3.new(center.X, 4, center.Z + 32)
		character:PivotTo(CFrame.lookAt(at, at + Vector3.new(0, 0, -10)))
		return
	end
	character:PivotTo(Layout.launch(zone, index))
end

function Plots.publishPets(player: Player, pets: { Types.Pet })
	local index = plotOf[player]
	if not index then
		return
	end
	local rows: { { any } } = {}
	for slot, pet in pets do
		rows[slot] = { pet.s, pet.z, pet.m, if pet.fav then 1 else 0, pet.id or 0, pet.wins or 0 }
	end
	home(index):SetAttribute("Pets", HttpService:JSONEncode(rows))
end

--- Sobre la cabeza del VIP, su nombre dorado en vez del de Roblox.
local function crownHead(player: Player)
	local character = player.Character
	if not character or not player:GetAttribute("Vip") then
		return
	end
	local head = character:WaitForChild("Head", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid or head:FindFirstChild("VipName") then
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local gui = Instance.new("BillboardGui")
	gui.Name = "VipName"
	gui.Size = UDim2.fromScale(6, 1.2)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	gui.MaxDistance = 100
	gui.LightInfluence = 0
	gui.Adornee = head :: BasePart
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = GOLD
	label.TextStrokeTransparency = 0
	label.Text = "👑 " .. player.DisplayName
	label.Parent = gui
	gui.Parent = head
end

local function assign(player: Player)
	for index = 1, Config.World.plots do
		if not owners[index] then
			owners[index] = player
			plotOf[player] = index
			local plot = home(index)
			plot:SetAttribute("Owner", player.UserId)
			plot:SetAttribute("OwnerName", player.DisplayName)
			paintName(index, player.DisplayName)
			return
		end
	end
end

local function release(player: Player)
	local index = plotOf[player]
	if not index then
		return
	end
	plotOf[player] = nil
	owners[index] = nil
	local plot = home(index)
	plot:SetAttribute("Owner", 0)
	plot:SetAttribute("OwnerName", "")
	plot:SetAttribute("Pets", "[]")
	paintName(index, "…")
end

function Plots.start()
	local function welcome(player: Player)
		assign(player)
		player.CharacterAdded:Connect(function(character: Model)
			character:WaitForChild("HumanoidRootPart", 10)
			-- un instante: el motor coloca primero en el punto de aparición
			task.wait()
			local data = Data.get(player)
			Plots.place(player, if data then data.start else 1)
			crownHead(player)
		end)
		-- el pase se confirma después de entrar (o se compra jugando)
		player:GetAttributeChangedSignal("Vip"):Connect(function()
			local index = plotOf[player]
			if index then
				paintName(index, player.DisplayName, player:GetAttribute("Vip") == true)
			end
			crownHead(player)
		end)
	end
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		task.spawn(welcome, player)
	end
	Players.PlayerRemoving:Connect(release)
	Data.onLoad(60, function(player, data)
		-- no antes: el primer estado publicado da al cliente por cargado
		Pub.set(player, "plot", plotOf[player])
		Plots.place(player, data.start)
	end)
end

return Plots
