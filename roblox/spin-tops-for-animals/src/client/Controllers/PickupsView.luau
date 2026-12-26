--!strict
--[[
	Las recargas y los champiñones del campo. Dónde están sale de Util/Pickups (la
	misma cuenta que el servidor); aquí sólo se pintan las zonas que se ven, con
	modelos reutilizados: silueta propia, luz, haz y flotando, para leerse de lejos.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Air = require(Shared.Util.Air)
local Config = require(Shared.Config)
local Contact = require(Shared.Util.Contact)
local Herding = require(Shared.Util.Herding)
local Layout = require(Shared.Util.Layout)
local Make = require(Shared.Kit.Make)
local Pickups = require(Shared.Util.Pickups)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Field = require(script.Parent.Field)
local Stage = require(script.Parent.Stage)

type Cap = { part: BasePart, weld: Weld, size: Vector3, at: CFrame }
type Item = {
	kind: string,
	model: Model,
	root: BasePart,
	disc: Part?,
	at: Vector3,
	phase: number,
	--- champiñón: rebote que queda (1 → 0) y sus piezas de sombrero
	bounce: number,
	caps: { Cap },
	--- cartel con su dibujo (sólo las recargas)
	sign: BillboardGui?,
}

local PickupsView = {}

local runAt: Vector3? = nil

local R = Contact.PICKUP_RADIUS
local B = Contact.BUMPER_RADIUS
local FLAT = Vector3.new(0, 0, 90)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local COLORS: { [string]: Color3 } = {
	battery = rgb(90, 255, 120),
	giant = rgb(200, 110, 255),
	bomb = rgb(255, 90, 60),
	coins = rgb(255, 215, 40),
	clones = rgb(60, 225, 255),
}
local ICONS: { [string]: string } = { battery = "🔋", giant = "⏫", bomb = "💣", coins = "💰", clones = "👥" }

local neon = Enum.Material.Neon
local BALL: Make.Shape, CYL: Make.Shape, WEDGE: Make.Shape = "ball", "cyl", "wedge"

--- Las siluetas (y = 0 es el suelo; flotan alrededor de y = 2,6).
local function pieces(kind: string): { Make.Piece }
	local color = COLORS[kind]
	if kind == "battery" then
		return {
			{ s = CYL, z = Vector3.new(3.4, 2.6, 2.6), p = Vector3.new(0, 2.7, 0), r = FLAT, c = color },
			{ s = CYL, z = Vector3.new(0.7, 1.2, 1.2), p = Vector3.new(0, 4.7, 0), r = FLAT, c = Ui.WHITE },
			{ s = CYL, z = Vector3.new(0.5, 2.8, 2.8), p = Vector3.new(0, 1.5, 0), r = FLAT, c = rgb(40, 60, 45) },
			{
				z = Vector3.new(0.5, 1.5, 0.3),
				p = Vector3.new(0.2, 3.2, -1.35),
				r = Vector3.new(0, 0, -32),
				c = Ui.YELLOW,
				m = neon,
			},
			{
				z = Vector3.new(0.5, 1.5, 0.3),
				p = Vector3.new(-0.2, 2.2, -1.35),
				r = Vector3.new(0, 0, -32),
				c = Ui.YELLOW,
				m = neon,
			},
		}
	elseif kind == "giant" then
		-- flecha gorda hacia arriba: «vas a crecer»
		return {
			{ z = Vector3.new(1.5, 2, 1.2), p = Vector3.new(0, 2, 0), c = color, m = neon },
			{
				s = WEDGE,
				z = Vector3.new(1.2, 2.2, 2.2),
				p = Vector3.new(-1.1, 4.1, 0),
				r = Vector3.new(0, 90, 0),
				c = color,
				m = neon,
			},
			{
				s = WEDGE,
				z = Vector3.new(1.2, 2.2, 2.2),
				p = Vector3.new(1.1, 4.1, 0),
				r = Vector3.new(0, -90, 0),
				c = color,
				m = neon,
			},
		}
	elseif kind == "bomb" then
		return {
			{ s = BALL, z = Vector3.one * 3.6, p = Vector3.new(0, 2.7, 0), c = rgb(35, 30, 45) },
			{ s = CYL, z = Vector3.new(0.7, 1.4, 1.4), p = Vector3.new(0, 4.6, 0), r = FLAT, c = rgb(150, 150, 165) },
			{
				z = Vector3.new(0.3, 1.2, 0.3),
				p = Vector3.new(0.3, 5.4, 0),
				r = Vector3.new(0, 0, -30),
				c = rgb(190, 150, 90),
			},
			{ s = BALL, z = Vector3.one * 0.9, p = Vector3.new(0.65, 6, 0), c = Ui.ORANGE, m = neon },
			{ s = BALL, z = Vector3.one * 0.8, p = Vector3.new(-0.7, 3.4, -1.45), c = color, m = neon },
		}
	elseif kind == "coins" then
		local gold = rgb(255, 245, 160)
		return {
			{
				s = CYL,
				z = Vector3.new(0.6, 3.6, 3.6),
				p = Vector3.new(0, 2.8, 0),
				r = Vector3.new(0, 90, 0),
				c = color,
			},
			{
				s = CYL,
				z = Vector3.new(0.8, 2.4, 2.4),
				p = Vector3.new(0, 2.8, 0),
				r = Vector3.new(0, 90, 0),
				c = gold,
				m = neon,
			},
			{ z = Vector3.new(0.5, 1.6, 0.9), p = Vector3.new(0, 2.8, 0), c = color },
			{ s = CYL, z = Vector3.new(0.4, 2.6, 2.6), p = Vector3.new(0.6, 1, 0.3), r = FLAT, c = color },
		}
	end
	-- clones: tres peonzas pequeñas
	local list: { Make.Piece } = {}
	for index = 0, 2 do
		local angle = index / 3 * math.pi * 2
		local x, z = math.sin(angle) * 1.4, math.cos(angle) * 1.4
		table.insert(
			list,
			{ s = CYL, z = Vector3.new(0.7, 1.7, 1.7), p = Vector3.new(x, 2.9, z), r = FLAT, c = color, m = neon }
		)
		table.insert(list, { s = BALL, z = Vector3.one * 0.9, p = Vector3.new(x, 2.3, z), c = Ui.WHITE })
		table.insert(list, { z = Vector3.new(0.3, 0.9, 0.3), p = Vector3.new(x, 3.6, z), c = Ui.WHITE })
	end
	return list
end

local function mushroom(): { Make.Piece }
	local red, cream = rgb(240, 60, 75), rgb(255, 242, 220)
	local list: { Make.Piece } = {
		{ s = CYL, z = Vector3.new(2.4, B * 1.1, B * 1.1), p = Vector3.new(0, 1.2, 0), r = FLAT, c = cream },
		{ s = CYL, z = Vector3.new(0.5, B * 2, B * 2), p = Vector3.new(0, 2.6, 0), r = FLAT, c = cream, n = "Cap" },
		{ s = CYL, z = Vector3.new(1, B * 1.96, B * 1.96), p = Vector3.new(0, 3.3, 0), r = FLAT, c = red, n = "Cap" },
		{
			s = CYL,
			z = Vector3.new(0.8, B * 1.45, B * 1.45),
			p = Vector3.new(0, 4.1, 0),
			r = FLAT,
			c = red,
			n = "Cap",
		},
		{
			s = CYL,
			z = Vector3.new(0.5, B * 0.8, B * 0.8),
			p = Vector3.new(0, 4.65, 0),
			r = FLAT,
			c = red,
			n = "Cap",
		},
		{ s = BALL, z = Vector3.one * 1.1, p = Vector3.new(0, 4.75, 0), c = cream, n = "Cap" },
	}
	for index = 0, 4 do
		local angle = index / 5 * math.pi * 2 + 0.3
		table.insert(list, {
			s = BALL,
			z = Vector3.one * 0.95,
			p = Vector3.new(math.sin(angle) * B * 0.73, 3.85, math.cos(angle) * B * 0.73),
			c = cream,
			n = "Cap",
		})
	end
	return list
end

local folder: Folder
local shown: { [number]: Item } = {}
local free: { [string]: { Item } } = {}
local taken: { [number]: boolean } = {}
local roots: { BasePart } = {}
local frames: { CFrame } = {}
local wanted: { [number]: boolean } = {}
local extra = false

--- Charco: varias manchas planas con burbujas.
local function mud(): { Make.Piece }
	local brown, dark = rgb(118, 78, 46), rgb(82, 52, 32)
	local r = Config.Pickups.mudRadius
	local list: { Make.Piece } = {
		{ s = CYL, z = Vector3.new(0.3, r * 1.8, r * 1.8), p = Vector3.new(0, 0.15, 0), r = FLAT, c = brown },
	}
	for index = 0, 4 do
		local angle = index / 5 * math.pi * 2 + 0.6
		local x, z = math.sin(angle) * r * 0.62, math.cos(angle) * r * 0.62
		table.insert(list, {
			s = CYL,
			z = Vector3.new(0.34 + index * 0.01, r * 0.75, r * 0.75),
			p = Vector3.new(x, 0.17, z),
			r = FLAT,
			c = brown,
		})
		table.insert(
			list,
			{ s = BALL, z = Vector3.one * (0.6 + index * 0.2), p = Vector3.new(x * 0.6, 0.2, z * 0.7), c = dark }
		)
	end
	return list
end

--- Rampa: sube hacia +Z, con flechas que se ven de lejos.
local function ramp(): { Make.Piece }
	local r = Config.Pickups.rampRadius
	local list: { Make.Piece } = {
		{ s = WEDGE, z = Vector3.new(r * 2, 2.4, r * 2), p = Vector3.new(0, 1.2, 0), c = rgb(255, 140, 40) },
	}
	local slope = math.deg(math.atan2(2.4, r * 2))
	for row = -1, 1 do
		local z = row * r * 0.55
		local y = 1.2 + z * 2.4 / (r * 2) + 0.15
		for side = -1, 1, 2 do
			table.insert(list, {
				z = Vector3.new(r * 0.85, 0.2, 0.6),
				p = Vector3.new(side * r * 0.32, y, z),
				r = Vector3.new(-slope, side * 32, 0),
				c = Ui.WHITE,
				m = neon,
			})
		end
	end
	return list
end

local function build(kind: string): Item
	local sign: BillboardGui? = nil
	local bumper = kind == "bumper"
	local ground = kind == "mud" or kind == "ramp"
	local shape = if bumper
		then mushroom()
		elseif kind == "mud" then mud()
		elseif kind == "ramp" then ramp()
		else pieces(kind)
	local model, root = Make.rig(kind, shape, 1)
	local caps: { Cap } = {}
	local disc: Part? = nil
	if bumper then
		for _, child in model:GetChildren() do
			local weld = child:FindFirstChildOfClass("Weld")
			if child.Name == "Cap" and child:IsA("BasePart") and weld then
				table.insert(caps, { part = child, weld = weld, size = child.Size, at = weld.C0 })
			end
		end
	elseif not ground then
		local color = COLORS[kind]
		-- el disco marca lo que hay que pisar; el haz se ve desde la otra punta
		disc = Make.part({
			name = "Disc",
			shape = "cyl",
			size = Vector3.new(0.2, R * 2, R * 2),
			cframe = CFrame.new(0, -60, 0),
			color = color,
			material = neon,
			transparency = 0.4,
			shadow = false,
			parent = model,
		})
		local beam = Make.part({
			name = "Beam",
			shape = "cyl",
			size = Vector3.new(16, 0.7, 0.7),
			cframe = root.CFrame * CFrame.new(0, 12, 0) * CFrame.Angles(0, 0, math.pi / 2),
			color = color,
			material = neon,
			transparency = 0.6,
			shadow = false,
		})
		beam.Anchored = false
		beam.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = beam
		weld.C0 = root.CFrame:ToObjectSpace(beam.CFrame)
		weld.Parent = beam
		beam.Parent = model
		Ui.new("PointLight", { Color = color, Range = 14, Brightness = 2.5, Parent = root })
		local gui: BillboardGui = Ui.new("BillboardGui", {
			Enabled = false,
			Size = UDim2.fromOffset(34, 34),
			StudsOffsetWorldSpace = Vector3.new(0, 8, 0),
			AlwaysOnTop = true,
			LightInfluence = 0,
			MaxDistance = 190,
			Adornee = root,
			Parent = model,
		})
		Ui.text({ Text = ICONS[kind], stroke = false, maxText = 34, Parent = gui })
		sign = gui
	end
	model.Parent = folder
	return {
		sign = sign,
		kind = kind,
		model = model,
		root = root,
		disc = disc,
		at = Vector3.zero,
		phase = 0,
		bounce = 0,
		caps = caps,
	}
end

--- Coloca en (x, z) un modelo de la clase `kind` (reutilizado si lo hay).
local function show(id: number, kind: string, zone: number, x: number, z: number)
	local list = free[kind]
	local item = if list then table.remove(list) else nil
	local used = item or build(kind)
	used.at = Layout.place(zone, x, z)
	used.phase = x * 0.7 + z * 0.3
	used.model.Parent = folder
	used.root.CFrame = CFrame.new(used.at)
	local disc = used.disc
	if disc then
		disc.CFrame = CFrame.new(used.at + Vector3.new(0, 0.22, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	end
	shown[id] = used
end

local function hide(id: number)
	local item = shown[id]
	if not item then
		return
	end
	shown[id] = nil
	item.model.Parent = nil
	local list = free[item.kind]
	if not list then
		list = {}
		free[item.kind] = list
	end
	table.insert(list, item)
end

--- Pinta lo que toca ahora y no estuviera ya.
local function want(id: number, kind: string, zone: number, x: number, z: number)
	wanted[id] = true
	if not shown[id] then
		show(id, kind, zone, x, z)
	end
end

--- Con un volador en la zona la rampa brilla y una línea de puntos marca el salto.
--- El primero es el brillo de la rampa; el resto, los puntos.
local jumps: { [number]: { BasePart } } = {}
local DOTS = 9

local function paintJump(zone: number, turn: number, on: boolean)
	local parts = jumps[zone]
	if not on then
		if parts and parts[1].Parent then
			for _, part in parts do
				part.Parent = nil
			end
		end
		return
	end
	if not parts then
		local made: { BasePart } = {}
		for index = 0, DOTS do
			local size = Config.Pickups.rampRadius * 2.8
			made[index + 1] = Make.part({
				name = "Jump",
				shape = if index == 0 then "cyl" else "ball",
				size = if index == 0 then Vector3.new(0.2, size, size) else Vector3.one * 1.1,
				cframe = CFrame.new(0, -60, 0),
				color = Ui.RARITY.Flyer,
				material = neon,
				transparency = if index == 0 then 0.45 else 0.15,
				shadow = false,
			})
		end
		jumps[zone], parts = made, made
	end
	local slope = Pickups.ramp(zone, turn)
	local x, z = Air.center(zone, turn)
	local from = Layout.place(zone, slope.x, slope.z)
	local goal = Vector3.new(x, 0, z)
	local settings = Store.get("settings")
	local low = settings ~= nil and settings.low == true
	for index, part in parts :: { BasePart } do
		local t = (index - 1) / DOTS
		local lift = math.sin(t * math.pi / 2) * Config.Air.height
		part.CFrame = if index == 1
			then CFrame.new(from + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			else CFrame.new(from:Lerp(goal, t) + Vector3.new(0, lift + 1, 0))
		-- en modo ligero, la mitad de puntos
		part.Parent = if index > 1 and low and index % 2 == 0 then nil else folder
	end
end

--- Las zonas a la vista y lo que hay ahora en ellas. Las recargas, el barro y la
--- rampa cambian con el turno (su clave lo lleva); los champiñones van en -id.
local function refresh()
	local z = workspace.CurrentCamera.CFrame.Position.Z + 45
	local turn = Pickups.turnAt(workspace:GetServerTimeNow())
	table.clear(wanted)
	for zone = 1, Config.World.zones do
		local start = Herding.zoneStart(zone)
		local near = start + Config.World.zoneLength > z - 60 and start < z + 190
		paintJump(zone, turn, near and Field.flyer(zone) ~= nil)
		if near then
			local list = Pickups.at(zone, turn)
			if extra then
				table.insert(list, Pickups.extra(zone, turn))
			end
			for _, pickup in list do
				if not taken[pickup.key] then
					want(pickup.key, Pickups.CLASSES[pickup.class], zone, pickup.x, pickup.z)
				end
			end
			for _, bumper in Pickups.bumpers(zone) do
				want(-bumper.id, "bumper", zone, bumper.x, bumper.z)
			end
			for _, spot in Pickups.mud(zone, turn) do
				want(spot.key, "mud", zone, spot.x, spot.z)
			end
			local slope = Pickups.ramp(zone, turn)
			want(slope.key, "ramp", zone, slope.x, slope.z)
		end
	end
	for id in shown do
		if not wanted[id] then
			hide(id)
		end
	end
end

--- La peonza propia va por aquí (nil = no hay tirada).
function PickupsView.setRun(position: Vector3?)
	runAt = position
end

--- Sólo lleva dibujo encima la recarga más cercana por delante: todas a la vez
--- tapaban lo que hay debajo. La forma y el color ya las distinguen.
local function paintSigns()
	local at = runAt or workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 0, 45)
	local best: BillboardGui? = nil
	local near = math.huge
	for _, item in shown do
		local sign = item.sign
		if sign then
			sign.Enabled = false
			local distance = (item.at - at).Magnitude
			if item.at.Z > at.Z - 6 and distance < near then
				best, near = sign, distance
			end
		end
	end
	if best then
		best.Enabled = true
	end
end

--- La carta Dorada añade una recarga de monedas por zona.
function PickupsView.setExtra(on: boolean)
	extra = on
end

--- Alguien (la peonza propia) ha cogido una recarga.
function PickupsView.take(key: number)
	taken[key] = true
	local item = shown[key]
	if item then
		local color = COLORS[item.kind]
		Fx.burst(item.at + Vector3.new(0, 3, 0), color, 26, 1.3)
		Stage.ring(item.at, R, R * 3.5, color)
		hide(key)
	end
end

--- El champiñón rebota.
function PickupsView.bump(id: number)
	local item = shown[-id]
	if item then
		item.bounce = 1
		Stage.ring(item.at, B, B * 2.6, Ui.WHITE)
		Fx.burst(item.at + Vector3.new(0, 4, 0), rgb(255, 120, 130), 12, 1)
	end
end

local function step(dt: number)
	local now = os.clock()
	table.clear(roots)
	table.clear(frames)
	for id, item in shown do
		if id > 0 then
			table.insert(roots, item.root)
			table.insert(
				frames,
				CFrame.new(item.at.X, math.sin(now * 2.6 + item.phase) * 0.45 + 0.3, item.at.Z)
					* CFrame.Angles(0, now * 1.8 + item.phase, 0)
			)
		elseif item.bounce > 0 then
			item.bounce = math.max(0, item.bounce - dt * 2.6)
			local k = item.bounce * math.cos((1 - item.bounce) * math.pi * 4)
			local scale = Vector3.new(1 + 0.3 * k, 1 - 0.3 * k, 1 + 0.3 * k)
			for _, cap in item.caps do
				-- cilindros tumbados: su eje largo (X) es la vertical del champiñón
				local flat = math.abs(cap.at.RightVector.Y) > 0.9
				cap.part.Size = cap.size * if flat then Vector3.new(scale.Y, scale.X, scale.Z) else Vector3.one
				cap.weld.C0 = cap.at.Rotation + cap.at.Position * scale
			end
		end
	end
	Make.move(roots, frames)
	paintSigns()
end

function PickupsView.start()
	folder = Instance.new("Folder")
	folder.Name = "Pickups"
	folder.Parent = workspace
	local acc = 1
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc > 0.25 then
			acc = 0
			refresh()
		end
		step(dt)
	end)
end

return PickupsView
