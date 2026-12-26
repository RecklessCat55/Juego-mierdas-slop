--!strict
--[[
	Construye el mapa fijo al arrancar: campo de 12 zonas, parcelas, plaza y
	estadio. Todo son piezas ancladas (≈1.900), así que no cuesta física.
	Los muros de cada zona NO están aquí: son de cada jugador y los pinta su cliente.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Herding = require(Shared.Util.Herding)
local Layout = require(Shared.Util.Layout)
local Make = require(Shared.Kit.Make)
local Rng = require(Shared.Kit.Rng)
local Zones = require(Shared.Zones)

local Props = require(script.Parent.Parent.Art.Props)

local World = {}

local W = Config.World
local NEON = Enum.Material.Neon
local SIDE = 34

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function folder(name: string, parent: Instance): Folder
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = parent
	return new
end

local function buildZone(index: number, parent: Instance)
	local zone = Zones[index]
	local home = folder(tostring(index), parent)
	local z0 = Herding.zoneStart(index)
	local middle = z0 + W.zoneLength / 2
	local rng = Rng.new(index * 77 + 5)

	Make.part({
		name = "Ground",
		size = Vector3.new(W.laneWidth, 4, W.zoneLength),
		cframe = CFrame.new(0, -2, middle),
		color = zone.ground,
		collide = true,
		shadow = false,
		parent = home,
	})
	-- franjas: dan referencia de velocidad cuando la cámara sigue a la peonza
	for band = 0, 4 do
		Make.part({
			name = "Band",
			size = Vector3.new(W.laneWidth, 0.1, W.zoneLength / 10),
			cframe = CFrame.new(0, 0.05, z0 + (band + 0.5) * W.zoneLength / 5),
			color = zone.ground2,
			shadow = false,
			parent = home,
		})
	end
	Make.part({
		name = "Line",
		size = Vector3.new(W.laneWidth, 0.16, 1.6),
		cframe = CFrame.new(0, 0.1, z0 + 1),
		color = Color3.new(1, 1, 1),
		shadow = false,
		parent = home,
	})
	for side = -1, 1, 2 do
		local x = side * (W.laneWidth / 2 + SIDE / 2)
		Make.part({
			name = "Side",
			size = Vector3.new(SIDE, 6, W.zoneLength),
			cframe = CFrame.new(x, -1.4, middle),
			color = zone.edge,
			collide = true,
			shadow = false,
			parent = home,
		})
		-- bordillo: separa el campo del decorado
		Make.part({
			name = "Curb",
			size = Vector3.new(2, 3, W.zoneLength),
			cframe = CFrame.new(side * (W.laneWidth / 2 + 1), 1, middle),
			color = zone.wall2,
			collide = true,
			parent = home,
		})
		for slot = 1, 7 do
			local kind = zone.props[(slot + (if side > 0 then 2 else 0)) % #zone.props + 1]
			local at = CFrame.new(
				side * (W.laneWidth / 2 + rng:range(8, SIDE - 7)),
				1.6,
				z0 + (slot - 0.5) * W.zoneLength / 7 + rng:range(-4, 4)
			) * CFrame.Angles(0, rng:range(0, math.pi * 2), 0)
			Make.static(kind, Props[kind], at, rng:range(1.05, 1.7), home)
		end
	end
	-- pilares del arco (el muro que hay entre ellos lo pinta cada cliente)
	local wallZ = Layout.wallZ(index)
	for side = -1, 1, 2 do
		local x = side * (W.laneWidth / 2 + 3)
		Make.part({
			name = "Pillar",
			size = Vector3.new(9, 34, 9),
			cframe = CFrame.new(x, 16, wallZ),
			color = zone.wall2,
			collide = true,
			parent = home,
		})
		Make.part({
			name = "Cap",
			size = Vector3.new(11, 4, 11),
			cframe = CFrame.new(x, 34, wallZ),
			color = zone.wall,
			parent = home,
		})
		Make.part({
			name = "Orb",
			shape = "ball",
			size = Vector3.new(8, 8, 8),
			cframe = CFrame.new(x, 40, wallZ),
			color = zone.ground,
			material = NEON,
			shadow = false,
			parent = home,
		})
	end
end

local PLOT_COLORS = { "FF5A5F", "FF9F2E", "FFD23B", "57D957", "26D0C4", "38A2FF", "8A6BFF", "FF6FB8" }

--- La casita: ahí duermen los que han perdido su sitio en el corral.
local function buildLodge(index: number, color: Color3, parent: Instance)
	local at = Layout.lodge(index)
	local function piece(name: string, size: Vector3, cframe: CFrame, paint: Color3, shape: Make.Shape?)
		Make.part({
			name = name,
			shape = shape,
			size = size,
			cframe = cframe,
			color = paint,
			collide = true,
			parent = parent,
		})
	end
	piece("Lodge", Vector3.new(11, 6, 8), CFrame.new(at + Vector3.new(0, 3, 0)), hex("C98A52"))
	-- tejado a dos aguas: la cara inclinada de cada cuña mira hacia fuera
	for side = -1, 1, 2 do
		piece(
			"Roof",
			Vector3.new(12.4, 3.6, 4.8),
			CFrame.new(at + Vector3.new(0, 7.8, side * 2.4)) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0),
			color,
			"wedge"
		)
	end
	piece("Door", Vector3.new(3.2, 4.2, 0.3), CFrame.new(at + Vector3.new(0, 2.1, 4.1)), hex("6B4226"))
	for side = -1, 1, 2 do
		piece("Window", Vector3.new(1.8, 1.8, 0.3), CFrame.new(at + Vector3.new(side * 3.6, 3.4, 4.1)), hex("FFF2A8"))
	end
end

local function buildPlot(index: number, parent: Instance)
	local center = Layout.plotCenter(index)
	local color = hex(PLOT_COLORS[(index - 1) % #PLOT_COLORS + 1])
	local home = folder(tostring(index), parent)
	home:SetAttribute("Owner", 0)
	home:SetAttribute("OwnerName", "")
	home:SetAttribute("Pets", "[]")
	Make.part({
		name = "Floor",
		size = Vector3.new(W.plotWidth - 3, 1.2, W.plotDepth - 4),
		cframe = CFrame.new(center.X, 0, center.Z),
		color = hex("FFF3DC"),
		collide = true,
		shadow = false,
		parent = home,
	})
	Make.part({
		name = "Rug",
		size = Vector3.new(W.plotWidth - 9, 0.1, W.plotDepth - 12),
		cframe = CFrame.new(center.X, 0.62, center.Z - 1),
		color = color:Lerp(Color3.new(1, 1, 1), 0.55),
		shadow = false,
		parent = home,
	})
	-- valla baja en U, abierta hacia el campo
	local half = (W.plotWidth - 4) / 2
	for side = -1, 1, 2 do
		Make.part({
			name = "Fence",
			size = Vector3.new(1.4, 3, W.plotDepth - 6),
			cframe = CFrame.new(center.X + side * half, 1.8, center.Z),
			color = color,
			collide = true,
			parent = home,
		})
	end
	Make.part({
		name = "Back",
		size = Vector3.new(W.plotWidth - 4, 3, 1.4),
		cframe = CFrame.new(center.X, 1.8, center.Z - (W.plotDepth - 6) / 2),
		color = color,
		collide = true,
		parent = home,
	})
	buildLodge(index, color, home)
	local sign = Make.part({
		name = "Sign",
		size = Vector3.new(26, 7, 1),
		cframe = CFrame.new(center.X, 13, center.Z + W.plotDepth / 2 - 3) * CFrame.Angles(0, 0, 0),
		color = color,
		parent = home,
	})
	for side = -1, 1, 2 do
		Make.part({
			name = "Post",
			size = Vector3.new(1.2, 13, 1.2),
			cframe = CFrame.new(center.X + side * 12, 6.5, center.Z + W.plotDepth / 2 - 3),
			color = hex("FFFFFF"),
			parent = home,
		})
	end
	-- el nombre se lee por las dos caras: desde el campo y desde la plaza
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Name"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(0.94, 0.84)
		label.Position = UDim2.fromScale(0.03, 0.08)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = "…"
		label.Parent = gui
		gui.Parent = sign
	end
end

local function buildPlaza(parent: Instance)
	local home = folder("Plaza", parent)
	local width = W.plots * W.plotWidth + 40
	Make.part({
		name = "Lawn",
		size = Vector3.new(width, 4, 340),
		cframe = CFrame.new(0, -2.6, -74),
		color = hex("7ED957"),
		collide = true,
		shadow = false,
		parent = home,
	})
	Make.part({
		name = "Front",
		size = Vector3.new(width, 4, 36),
		cframe = CFrame.new(0, -2.02, W.laneStart - 17),
		color = hex("FFE7B8"),
		collide = true,
		shadow = false,
		parent = home,
	})
	Make.part({
		name = "Road",
		size = Vector3.new(26, 0.2, 100),
		cframe = CFrame.new(0, -0.5, -62),
		color = hex("FFE7B8"),
		shadow = false,
		parent = home,
	})
	-- tableros
	for which = 1, 3 do
		local at = Layout.board(which)
		Make.part({
			name = "Board" .. which,
			size = Vector3.new(26, 17, 1),
			cframe = at,
			color = hex("33264F"),
			parent = home,
		})
		Make.part({
			name = "Frame",
			size = Vector3.new(28, 19, 0.8),
			cframe = at * CFrame.new(0, 0, 0.4),
			color = hex("FFC93B"),
			parent = home,
		})
		for side = -1, 1, 2 do
			Make.part({
				name = "Leg",
				size = Vector3.new(1.4, 6, 1.4),
				cframe = at * CFrame.new(side * 9, -11, 0.4),
				color = hex("FFFFFF"),
				collide = true,
				parent = home,
			})
		end
	end
	local rng = Rng.new(4242)
	for slot = 1, 18 do
		local side = if slot % 2 == 0 then 1 else -1
		local x = side * rng:range(70, width / 2 - 14)
		local z = rng:range(-225, -24)
		local kind = rng:pick({ "tree", "bush", "flower", "tree", "flower" })
		Make.static(kind, Props[kind], CFrame.new(x, -0.6, z), rng:range(1.1, 1.8), home)
	end
	-- punto de aparición neutral: en cuanto cargan los datos, cada uno va a su sitio
	local spawnAt = Instance.new("SpawnLocation")
	spawnAt.Name = "Spawn"
	spawnAt.Size = Vector3.new(24, 1, 10)
	spawnAt.CFrame = CFrame.new(0, 0.2, W.laneStart - 14)
	spawnAt.Anchored = true
	spawnAt.Neutral = true
	spawnAt.Transparency = 1
	spawnAt.CanCollide = false
	spawnAt.Parent = home
end

local function buildStadium(parent: Instance)
	local home = folder("Stadium", parent)
	local center = W.stadium
	local segments = 28
	-- cuenco: anillos de losas inclinadas
	for ring = 1, 4 do
		local inner = (ring - 1) / 4 * W.bowlRadius
		local outer = ring / 4 * W.bowlRadius
		local middle = (inner + outer) / 2
		local y0, y1 = Layout.bowlHeight(inner), Layout.bowlHeight(outer)
		local count = if ring == 1 then 10 else segments
		local tilt = math.atan2(y1 - y0, outer - inner)
		for step = 1, count do
			local angle = step / count * math.pi * 2
			local width = 2 * outer * math.tan(math.pi / count) + 0.4
			Make.part({
				name = "Bowl",
				size = Vector3.new(width, 1, (outer - inner) / math.cos(tilt) + 0.6),
				cframe = CFrame.new(center.X, center.Y + (y0 + y1) / 2 - 0.6, center.Z)
					* CFrame.Angles(0, angle, 0)
					* CFrame.new(0, 0, -middle)
					* CFrame.Angles(tilt, 0, 0),
				color = if (step + ring) % 2 == 0 then hex("4A3A7D") else hex("5A489A"),
				shadow = false,
				parent = home,
			})
		end
	end
	for step = 1, segments do
		local angle = step / segments * math.pi * 2
		local at = CFrame.new(center) * CFrame.Angles(0, angle, 0)
		local width = 2 * (W.bowlRadius + 3) * math.tan(math.pi / segments) + 0.4
		Make.part({
			name = "Rim",
			size = Vector3.new(width, 6, 3),
			cframe = at * CFrame.new(0, 10, -(W.bowlRadius + 2)),
			color = if step % 2 == 0 then hex("FF2E63") else hex("1B1428"),
			parent = home,
		})
		-- grada
		Make.part({
			name = "Stand",
			size = Vector3.new(width * 1.18, 10, 9),
			cframe = at * CFrame.new(0, 4.4, -(W.bowlRadius + 8)),
			color = if step % 2 == 0 then hex("2B1F4A") else hex("33264F"),
			collide = true,
			parent = home,
		})
		if step % 4 == 0 then
			Make.part({
				name = "Torch",
				size = Vector3.new(1.6, 16, 1.6),
				cframe = at * CFrame.new(0, 16, -(W.bowlRadius + 9)),
				color = hex("1B1428"),
				parent = home,
			})
			Make.part({
				name = "Flame",
				shape = "ball",
				size = Vector3.new(5, 5, 5),
				cframe = at * CFrame.new(0, 26, -(W.bowlRadius + 9)),
				color = hex("FF2E63"),
				material = NEON,
				shadow = false,
				parent = home,
			})
		end
	end
end

--- El cuenco de los duelos, con su campana y el tablero de copas (docs/DUELOS.md).
--- Las peonzas y los animales los pinta cada cliente.
local function buildDuel(parent: Instance)
	local home = folder("Duel", parent)
	home:SetAttribute("Show", "")
	local center = Layout.duel()
	local segments = 16
	local radius = Layout.DUEL_RADIUS
	for ring = 1, 3 do
		local inner = (ring - 1) / 3 * radius
		local outer = ring / 3 * radius
		local middle = (inner + outer) / 2
		local y0, y1 = Layout.duelHeight(inner), Layout.duelHeight(outer)
		local count = if ring == 1 then 8 else segments
		local tilt = math.atan2(y1 - y0, outer - inner)
		for step = 1, count do
			local angle = step / count * math.pi * 2
			local width = 2 * outer * math.tan(math.pi / count) + 0.2
			Make.part({
				name = "Floor",
				size = Vector3.new(width, 0.6, (outer - inner) / math.cos(tilt) + 0.3),
				cframe = CFrame.new(center.X, (y0 + y1) / 2 - 0.3, center.Z)
					* CFrame.Angles(0, angle, 0)
					* CFrame.new(0, 0, -middle)
					* CFrame.Angles(tilt, 0, 0),
				color = if (step + ring) % 2 == 0 then hex("FFB454") else hex("FFD08A"),
				shadow = false,
				parent = home,
			})
		end
	end
	for step = 1, segments do
		local angle = step / segments * math.pi * 2
		local at = CFrame.new(center) * CFrame.Angles(0, angle, 0)
		local width = 2 * (radius + 1.4) * math.tan(math.pi / segments) + 0.2
		Make.part({
			name = "Rim",
			size = Vector3.new(width, 2.4, 1.6),
			cframe = at * CFrame.new(0, 1.3, -(radius + 0.7)),
			color = if step % 2 == 0 then hex("FF5A5F") else hex("FFFFFF"),
			collide = true,
			parent = home,
		})
	end
	-- la campana: tocarla (o tocar el botón ⚔️) abre los duelos
	local bell = Layout.bell()
	for side = -1, 1, 2 do
		Make.part({
			name = "Post",
			size = Vector3.new(0.9, 9, 0.9),
			cframe = CFrame.new(bell + Vector3.new(side * 3, 3.9, 0)),
			color = hex("6B4226"),
			collide = true,
			parent = home,
		})
	end
	Make.part({
		name = "Beam",
		size = Vector3.new(7.6, 0.9, 1.1),
		cframe = CFrame.new(bell + Vector3.new(0, 8.6, 0)),
		color = hex("6B4226"),
		parent = home,
	})
	Make.part({
		name = "Bell",
		shape = "ball",
		size = Vector3.new(4, 4, 4),
		cframe = CFrame.new(bell + Vector3.new(0, 5.8, 0)),
		color = hex("FFC93B"),
		parent = home,
	})
	Make.part({
		name = "BellLip",
		shape = "cyl",
		size = Vector3.new(1, 5, 5),
		cframe = CFrame.new(bell + Vector3.new(0, 4.6, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = hex("FFB02E"),
		parent = home,
	})
	local at = Layout.cupBoard()
	Make.part({
		name = "Cups",
		size = Vector3.new(20, 15, 1),
		cframe = at,
		color = hex("33264F"),
		parent = home,
	})
	Make.part({
		name = "Frame",
		size = Vector3.new(22, 17, 0.8),
		cframe = at * CFrame.new(0, 0, 0.4),
		color = hex("FF5A5F"),
		parent = home,
	})
	for side = -1, 1, 2 do
		Make.part({
			name = "Leg",
			size = Vector3.new(1.2, 6, 1.2),
			cframe = at * CFrame.new(side * 7, -10.5, 0.4),
			color = hex("FFFFFF"),
			collide = true,
			parent = home,
		})
	end
end

function World.init()
	local map = folder("Map", workspace)
	-- mar alrededor de todo
	for step = 0, 1 do
		Make.part({
			name = "Sea",
			size = Vector3.new(2048, 2, 1200),
			cframe = CFrame.new(0, -7, 160 + step * 1200),
			color = hex("4FC3F7"),
			collide = true,
			shadow = false,
			parent = map,
		})
	end
	local zones = folder("Zones", map)
	for index = 1, W.zones do
		buildZone(index, zones)
	end
	local plots = folder("Plots", map)
	for index = 1, W.plots do
		buildPlot(index, plots)
	end
	buildPlaza(map)
	buildStadium(map)
	buildDuel(map)
end

return World
