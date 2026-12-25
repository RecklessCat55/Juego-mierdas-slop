--!strict
--[[
	Los corrales: animales mareados dando vueltas en su parcela, la tuya entera y
	los mejores de los demás. Se dibujan a partir de los atributos de la parcela.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AnimalArt = require(Shared.Art.AnimalArt)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Layout = require(Shared.Util.Layout)
local Make = require(Shared.Kit.Make)
local Species = require(Shared.Species)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

type Pet = { root: BasePart, model: Model, home: CFrame, key: string, phase: number, income: number, height: number }

local PlotView = {}

local plots: { [number]: { Pet } } = {}
local folder: Folder
local roots: { BasePart } = {}
local frames: { CFrame } = {}
--- tamaño en el corral: los gigantes no caben a escala real
local PEN_SCALE = { 0.62, 0.8, 1.02, 1.3 }

local function makePet(id: string, size: number, mutation: number, home: CFrame, slot: number): Pet
	local species = Species.byId[id]
	local scale = PEN_SCALE[size] / math.max(1, (species.look.size or 1) * 0.8)
	local model, root = Make.rig(id, AnimalArt.pieces(species, mutation), scale)
	local height = AnimalArt.height(species) * scale
	-- estrellitas de mareo alrededor de la cabeza
	for i = 1, 3 do
		local angle = i / 3 * math.pi * 2
		local star = Make.part({
			name = "Star",
			size = Vector3.new(0.45, 0.45, 0.45),
			cframe = CFrame.identity,
			color = Ui.YELLOW,
			material = Enum.Material.Neon,
			shadow = false,
		})
		star.Anchored = false
		star.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = star
		weld.C0 = CFrame.new(math.cos(angle) * 1.8, height + 0.5, math.sin(angle) * 1.8) * CFrame.Angles(0.8, 0, 0.8)
		weld.Parent = star
		star.Parent = model
	end
	root.CFrame = home
	model.Parent = folder
	return {
		root = root,
		model = model,
		home = home,
		key = `{id}/{size}/{mutation}`,
		phase = slot * 0.7,
		income = Economy.petIncome({ s = id, z = size, m = mutation }),
		height = height,
	}
end

--- Reconstruye sólo los huecos que han cambiado.
local function sync(index: number, plot: Instance)
	local ok, rows = pcall(function()
		return HttpService:JSONDecode(plot:GetAttribute("Pets") :: string)
	end)
	if not ok or type(rows) ~= "table" then
		return
	end
	local mine = plot:GetAttribute("Owner") == (Players.LocalPlayer :: Player).UserId
	local limit = if mine then #rows else math.min(#rows, Layout.OTHERS_SHOWN)
	local pets = plots[index] or {}
	plots[index] = pets
	for slot = #pets, limit + 1, -1 do
		pets[slot].model:Destroy()
		table.remove(pets, slot)
	end
	for slot = 1, limit do
		local row = rows[slot]
		local key = `{row[1]}/{row[2]}/{row[3]}`
		local old = pets[slot]
		if (not old or old.key ~= key) and Species.byId[row[1]] then
			if old then
				old.model:Destroy()
			end
			pets[slot] = makePet(row[1], row[2], row[3], Layout.pen(index, slot), slot)
		end
	end
end

local function step()
	-- sólo si la cámara está cerca de las parcelas
	if workspace.CurrentCamera.CFrame.Position.Z > Config.World.laneStart + 40 then
		return
	end
	local now = os.clock()
	table.clear(roots)
	table.clear(frames)
	for _, pets in plots do
		for _, pet in pets do
			local t = now * 2.2 + pet.phase
			table.insert(roots, pet.root)
			-- giran mareados, tambaleándose
			table.insert(
				frames,
				pet.home
					* CFrame.new(0, math.abs(math.sin(t * 2)) * 0.25, 0)
					* CFrame.Angles(math.sin(t) * 0.12, t * 0.9, math.cos(t) * 0.12)
			)
		end
	end
	Make.move(roots, frames)
end

--- Billetes que saltan de tus animales: se ve de dónde sale el dinero.
local function payday()
	local index = Store.get("plot")
	local pets = index and plots[index]
	if not pets or #pets == 0 or workspace.CurrentCamera.CFrame.Position.Z > Config.World.laneStart then
		return
	end
	local pet = pets[math.random(1, #pets)]
	local total = 0
	for _, other in pets do
		total += other.income
	end
	local share = Store.number("cps") * pet.income / math.max(1e-9, total)
	Fx.number(pet.home.Position + Vector3.new(0, pet.height, 0), "+" .. Fmt.cash(share), Ui.GREEN, 0.7)
end

function PlotView.start()
	folder = Instance.new("Folder")
	folder.Name = "Pens"
	folder.Parent = workspace
	local home = workspace:WaitForChild("Map"):WaitForChild("Plots")
	for index = 1, Config.World.plots do
		task.spawn(function()
			local plot = home:WaitForChild(tostring(index))
			plot:GetAttributeChangedSignal("Pets"):Connect(function()
				sync(index, plot)
			end)
			plot:GetAttributeChangedSignal("Owner"):Connect(function()
				sync(index, plot)
			end)
			sync(index, plot)
		end)
	end
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			task.wait(0.8)
			payday()
		end
	end)
end

return PlotView
