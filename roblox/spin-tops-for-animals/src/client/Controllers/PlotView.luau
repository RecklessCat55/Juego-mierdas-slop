--!strict
--[[
	Los corrales: animales mareados dando vueltas en su parcela, la tuya entera y
	los mejores de los demás. Se dibujan a partir de los atributos de la parcela.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local AnimalArt = require(Shared.Art.AnimalArt)
local Config = require(Shared.Config)
local Contact = require(Shared.Util.Contact)
local DuelBook = require(Shared.Util.DuelBook)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Layout = require(Shared.Util.Layout)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local MedalArt = require(Shared.Art.MedalArt)
local Species = require(Shared.Species)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Panels = require(Kit.Panels)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Field = require(script.Parent.Field)
local Flap = require(script.Parent.Flap)
local Launcher = require(script.Parent.Launcher)
local PenView = require(script.Parent.PenView)
local Specials = require(script.Parent.Specials)

type Pet = {
	root: BasePart,
	model: Model,
	home: CFrame,
	key: string,
	phase: number,
	income: number,
	height: number,
	--- su número, para abrir la ficha
	id: number,
	--- sólo los voladores: no pisan el corral, lo sobrevuelan
	wings: Flap.Set?,
}
--- un toque es corto y no se mueve; arrastrando se gira la cámara
local TAP_PIXELS, TAP_SECONDS = 16, 0.5
--- desde más lejos no se toca (se ven diminutos)
local REACH = 110

local PlotView = {}

local plots: { [number]: { Pet } } = {}
--- lo que había en cada corral (número -> fijado) y de quién era
local seen: { [number]: { owner: any, favs: { [number]: boolean } } } = {}
local folder: Folder
local roots: { BasePart } = {}
local frames: { CFrame } = {}
--- tamaño en el corral: los gigantes no caben a escala real
local PEN_SCALE = { 0.62, 0.8, 1.02, 1.3 }

local function makePet(
	id: string,
	size: number,
	mutation: number,
	fav: boolean,
	medal: number,
	home: CFrame,
	slot: number
): Pet
	local species = Species.byId[id]
	local scale = PEN_SCALE[size] / math.max(1, (species.look.size or 1) * 0.8)
	local pieces = MedalArt.add(AnimalArt.pieces(species, mutation), medal, AnimalArt.height(species))
	local model, root = Make.rig(id, pieces, scale)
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
	if fav then
		-- el corazón se ve desde donde se mira el corral
		local gui: BillboardGui = Ui.new("BillboardGui", {
			Name = "Heart",
			Size = UDim2.fromScale(2.2, 2.2),
			StudsOffsetWorldSpace = Vector3.new(0, height + 2.2, 0),
			MaxDistance = 90,
			LightInfluence = 0,
			Adornee = root,
			Parent = model,
		})
		Ui.text({ Text = "❤️", stroke = false, maxText = 100, Parent = gui })
	end
	model.Parent = folder
	Specials.attach(model, root, {
		species = species,
		mutation = mutation,
		size = size,
		scale = scale,
		radius = Contact.animalRadius(Species.indexOf[id], size)
			* scale
			/ (Species.SIZES[size].scale * Contact.ANIMAL_SCALE),
		walks = false,
	})
	return {
		root = root,
		model = model,
		home = home,
		key = `{id}/{size}/{mutation}/{fav}/{medal}`,
		phase = slot * 0.7,
		income = 0,
		height = height,
		id = 0,
		wings = if species.air then Flap.of(model) else nil,
	}
end

--- Por dónde se le ve: los de tierra, en su sitio; los voladores, donde vayan.
local function spot(pet: Pet): Vector3
	return if pet.wings then pet.root.Position else pet.home.Position
end

--- Un volador da vueltas por encima de los demás.
local function flight(pet: Pet, now: number): CFrame
	local t = now * 0.8 + pet.phase
	local center = pet.home.Position
	local y = 9 + pet.phase % 2.5 + math.sin(now * 2.4 + pet.phase) * 0.5
	local at = center + Vector3.new(math.cos(t) * 5, y, math.sin(t) * 4)
	-- mira hacia donde va
	return CFrame.lookAt(at, at + Vector3.new(-math.sin(t) * 5, 0, math.cos(t) * 4))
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
		Specials.detach(pets[slot].model)
		pets[slot].model:Destroy()
		table.remove(pets, slot)
	end
	-- un fijado cobra como mínimo lo del peor sin fijar: se calcula con el corral entero
	local all: { any } = {}
	for slot, row in rows do
		all[slot] = { s = row[1], z = row[2], m = row[3], fav = row[4] == 1 }
	end
	local incomes = Economy.penIncomes(all)
	-- quién acaba de llegar o de ser fijado (no lo que ya estaba al entrar tú)
	local owner = plot:GetAttribute("Owner")
	local before = seen[index]
	local favs: { [number]: boolean } = {}
	for _, row in rows do
		if row[5] then
			favs[row[5]] = row[4] == 1
		end
	end
	seen[index] = { owner = owner, favs = favs }
	for slot = 1, limit do
		local row = rows[slot]
		local fav = row[4] == 1
		local medal = DuelBook.medal(row[6])
		local key = `{row[1]}/{row[2]}/{row[3]}/{fav}/{medal}`
		local old = pets[slot]
		if (not old or old.key ~= key) and Species.byId[row[1]] then
			if old then
				Specials.detach(old.model)
				old.model:Destroy()
			end
			old = makePet(row[1], row[2], row[3], fav, medal, Layout.pen(index, slot), slot)
			pets[slot] = old
		end
		if old then
			old.income, old.id = incomes[slot], row[5] or 0
			if before and before.owner == owner then
				local was = before.favs[old.id]
				if was == nil or (fav and not was) then
					Specials.burst(old.model)
				end
			end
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
			local wings = pet.wings
			if wings then
				Flap.step(wings, now * 11 + pet.phase, 0.5)
				table.insert(frames, flight(pet, now))
				continue
			end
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
	Fx.number(spot(pet) + Vector3.new(0, pet.height, 0), "+" .. Fmt.cash(share), Ui.GREEN, 0.7)
end

--- Cuántos duermen, sobre tu casita (sólo la tuya).
local sign: BillboardGui? = nil
local signText: TextLabel

local function paintLodge()
	local index = Store.get("plot")
	local lodge = Store.get("lodge")
	if not index or not lodge then
		return
	end
	if not sign then
		local anchor = Make.part({
			name = "LodgeAnchor",
			size = Vector3.one,
			cframe = CFrame.new(Layout.lodge(index) + Vector3.new(0, 12, 0)),
			color = Ui.WHITE,
			transparency = 1,
			shadow = false,
			parent = folder.Parent :: Instance,
		})
		local gui: BillboardGui = Ui.new("BillboardGui", {
			Name = "LodgeSign",
			Size = UDim2.fromScale(10, 2.4),
			MaxDistance = 110,
			LightInfluence = 0,
			Adornee = anchor,
			Parent = anchor,
		})
		sign = gui
		signText = Ui.text({ maxText = 60, Parent = gui })
	end
	signText.Text = "💤 " .. Loc.t("pets_lodge", { a = #lodge, b = Config.Pen.lodge })
end

--- Al lado de tu casita, la percha donde duermen tus voladores.
local PERCHED = 3
local perch: Model? = nil
local perched = ""

local function paintPerch()
	local index = Store.get("plot")
	local lodge = Store.get("lodge")
	if not index or not lodge then
		return
	end
	local asleep: { any } = {}
	for _, pet in lodge do
		local species = Species.byId[pet.s]
		if species and species.air and #asleep < PERCHED then
			table.insert(asleep, pet)
		end
	end
	local key = tostring(index)
	for _, pet in asleep do
		key ..= `/{pet.s}{pet.z}{pet.m}`
	end
	if key == perched then
		return
	end
	perched = key
	if perch then
		perch:Destroy()
		perch = nil
	end
	if #asleep == 0 then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Perch"
	local at = Layout.lodge(index) + Vector3.new(8, 0, 0)
	local wood = Color3.fromRGB(150, 98, 55)
	local function pole(size: Vector3, offset: Vector3)
		Make.part({ name = "Pole", size = size, cframe = CFrame.new(at + offset), color = wood, parent = model })
	end
	pole(Vector3.new(0.5, 4, 0.5), Vector3.new(0, 2, -4))
	pole(Vector3.new(0.5, 4, 0.5), Vector3.new(0, 2, 4))
	pole(Vector3.new(0.4, 0.4, 8.6), Vector3.new(0, 4, 0))
	for slot, pet in asleep do
		local species = Species.byId[pet.s]
		local rig, root = Make.rig(pet.s, AnimalArt.pieces(species, pet.m), 0.5)
		root.CFrame = CFrame.new(at + Vector3.new(0, 4, (slot - 2) * 2.8)) * CFrame.Angles(0, math.pi, 0)
		rig.Parent = model
	end
	model.Parent = folder
	perch = model
end

--- Tu animal (o tu casita: número nil) bajo un punto de la pantalla, y a qué distancia.
local function under(point: Vector2): (number?, number?)
	local index = Store.get("plot")
	if
		not index
		or Panels.current()
		or not CameraRig.isFree()
		or Store.get("fighting") == true
		or Launcher.isCharging()
	then
		return nil, nil
	end
	local ray = workspace.CurrentCamera:ScreenPointToRay(point.X, point.Y)
	local best: number? = nil
	local nearest: number? = nil
	local function try(center: Vector3, radius: number, id: number?)
		local offset = center - ray.Origin
		local along = offset:Dot(ray.Direction)
		if along > 0 and along < REACH and (offset - ray.Direction * along).Magnitude < radius then
			if not nearest or along < nearest then
				best, nearest = id, along
			end
		end
	end
	local none: { Pet } = {}
	for _, pet in plots[index] or none do
		try(spot(pet) + Vector3.new(0, pet.height * 0.5, 0), math.max(2.4, pet.height * 0.6), pet.id)
	end
	-- la casita abre la ventana, pero sólo cuando ya hay algo que mirar en ella
	local lodge = Store.get("lodge")
	if lodge and #lodge > 0 then
		try(Layout.lodge(index) + Vector3.new(0, 4, 0), 5, nil)
	end
	return best, nearest
end

local function watchTaps()
	Field.cover = function(point: Vector2): number?
		local _, along = under(point)
		return along
	end
	--- ¿El toque es para algo tuyo y no hay un animal del campo por delante?
	local function mine(point: Vector2): (boolean, number?)
		local id, along = under(point)
		if not along then
			return false, nil
		end
		local field, far = Field.pick(point)
		return field == nil or along < far, id
	end
	Launcher.claimed = function(point: Vector3): boolean
		local claimed = mine(Vector2.new(point.X, point.Y))
		return claimed
	end
	local tap: { input: InputObject, at: Vector3, clock: number, id: number? }? = nil
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		tap = nil
		if handled then
			return
		end
		local claimed, id = mine(Vector2.new(input.Position.X, input.Position.Y))
		if claimed then
			tap = { input = input, at = input.Position, clock = os.clock(), id = id }
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local began = tap
		if not began or began.input ~= input then
			return
		end
		tap = nil
		local still = (input.Position - began.at).Magnitude <= TAP_PIXELS
		if still and os.clock() - began.clock <= TAP_SECONDS and not Panels.current() then
			Sfx.play("target")
			PenView.open(began.id)
		end
	end)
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
	for _, key in { "plot", "lodge" } do
		Store.on(key, paintLodge)
		Store.on(key, paintPerch)
	end
	watchTaps()
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			task.wait(0.8)
			payday()
		end
	end)
end

return PlotView
