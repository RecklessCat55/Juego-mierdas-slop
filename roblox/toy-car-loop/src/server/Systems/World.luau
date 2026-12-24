--!strict
--[[ Construye la habitación gigante al arrancar. Todo son piezas ancladas. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Util.Layout)
local Make = require(Shared.Kit.Make)

local World = {}

local W = Config.World

local function folder(name: string, parent: Instance): Folder
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = parent
	return new
end

function World.init()
	local map = folder("Map", workspace)
	Make.part({
		name = "Floor",
		size = Vector3.new(W.room.X, 4, W.room.Z),
		cframe = CFrame.new(0, -2, 0),
		color = Color3.fromHex("C98F5A"),
		collide = true,
		parent = map,
	})
	Make.part({
		name = "Belt",
		size = Vector3.new(W.beltWidth, 2, W.beltLength),
		cframe = CFrame.new(0, 1, 0),
		color = Color3.fromHex("7C5CFF"),
		collide = true,
		parent = map,
	})
	local plots = folder("Plots", map)
	for index = 1, W.plots do
		local home = folder(tostring(index), plots)
		Make.part({
			name = "Rug",
			size = Vector3.new(W.plotWidth, 0.6, W.plotDepth),
			cframe = Layout.plot(index) * CFrame.new(0, 0.3, 0),
			color = Color3.fromHex("7FD6FF"),
			collide = true,
			parent = home,
		})
	end
	-- punto de aparición neutral: en cuanto cargan los datos, cada uno va a su sitio
	local spawnAt = Instance.new("SpawnLocation")
	spawnAt.Name = "Spawn"
	spawnAt.Size = Vector3.new(10, 1, 24)
	spawnAt.CFrame = CFrame.new(-16, 0.2, 0)
	spawnAt.Anchored = true
	spawnAt.Neutral = true
	spawnAt.Transparency = 1
	spawnAt.CanCollide = false
	spawnAt.Parent = map
	local boards = folder("Boards", map)
	for which = 1, 3 do
		Make.part({
			name = tostring(which),
			size = Vector3.new(30, 19, 1),
			cframe = Layout.board(which),
			color = Color3.fromHex("33264F"),
			parent = boards,
		})
	end
end

return World
