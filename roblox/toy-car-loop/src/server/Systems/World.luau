--!strict
--[[
	Construye la habitación gigante al arrancar. Todo son piezas ancladas (≈700).

	Tres huecos que la decoración no puede tocar, porque los clientes dibujan ahí:
	las parcelas (pistas con rizos, hasta 35 de alto), el circuito de la carrera
	(`Layout.ring()`, con 16 studs de margen a cada lado) y la cinta del desfile.
	Los juguetes van en las franjas entre parcelas y circuito, y los muebles fuera.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Util.Layout)
local Make = require(Shared.Kit.Make)

local Props = require(script.Parent.Parent.Art.Props)

local World = {}

local W = Config.World
local NEON = Enum.Material.Neon
local WOOD = Enum.Material.Wood
local FABRIC = Enum.Material.Fabric

--- interior de la habitación (la mitad de cada lado)
local HALF_X, HALF_Z = W.room.X / 2, W.room.Z / 2
local BELT_END = W.beltLength / 2

--- alfombra y remate de cada parcela
local PLOTS = {
	{ "7FD6FF", "2F8FD0" },
	{ "FFB36B", "E0702A" },
	{ "8EE6A8", "34A866" },
	{ "FFE08A", "E0A21E" },
	{ "D4ADFF", "8A55D8" },
	{ "FF9EC4", "E0518C" },
}

local function folder(name: string, parent: Instance): Folder
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = parent
	return new
end

type Extra = { collide: boolean?, material: Enum.Material?, turn: Vector3?, shape: Make.Shape?, name: string? }

--- Caja suelta alineada con la habitación. Lo plano y lo pequeño no hace sombra.
local function slab(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
	extra: Extra?
): Part
	local options: Extra = extra or {}
	local frame = CFrame.new(x, y, z)
	local turn = options.turn
	if turn then
		frame *= CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
	end
	return Make.part({
		name = options.name,
		shape = options.shape,
		size = Vector3.new(sx, sy, sz),
		cframe = frame,
		color = Color3.fromHex(color),
		material = options.material,
		collide = options.collide,
		shadow = sx * sy * sz > 400 and sy > 2,
		parent = parent,
	})
end

--- Un juguete de Props en el suelo, mirando hacia `yaw` (0 = −Z). Lo grande es sólido.
local function put(
	parent: Instance,
	name: string,
	pieces: { Make.Piece },
	x: number,
	z: number,
	yaw: number?,
	scale: number?
): Model
	local at = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	local model = Make.static(name, pieces, at, scale, parent)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local size = part.Size
			if size.X * size.Y * size.Z > 150 then
				part.CanCollide = true
				part.CanQuery = true
			end
		end
	end
	return model
end

-- ---------------------------------------------------------------- suelo
local function buildFloor(map: Instance)
	-- la junta entre tablas es el propio suelo, que asoma
	Make.part({
		name = "Floor",
		size = Vector3.new(W.room.X, 4, W.room.Z),
		cframe = CFrame.new(0, -2, 0),
		color = Color3.fromHex("8A5A34"),
		collide = true,
		shadow = false,
		parent = map,
	})
	local planks = folder("Planks", map)
	local width = 27.5
	local count = math.floor(W.room.X / width)
	local tones = { "D99E62", "CB8C52", "E2AB70" }
	for i = 1, count do
		local x = -HALF_X + (i - 0.5) * width
		slab(planks, x, -0.45, 0, width - 0.7, 1, W.room.Z, tones[i % #tones + 1], { material = WOOD })
		-- una testa por tabla, salteadas
		if i % 2 == 0 then
			slab(planks, x, 0.04, (i * 137) % 400 - 200, width - 0.7, 0.1, 0.7, "8A5A34")
		end
	end
end

--- La alfombra de carreteras: la avenida del desfile y las calles entre parcelas.
local function buildPlayMat(map: Instance)
	local mat = folder("PlayMat", map)
	local matX, matZ = 142, 160
	slab(mat, 0, 0.05, 0, matX * 2 + 6, 0.2, matZ * 2 + 6, "FFF2D8")
	slab(mat, 0, 0.1, 0, matX * 2, 0.2, matZ * 2, "77C68A", { material = FABRIC })
	slab(mat, 0, 0.16, 0, 46, 0.2, matZ * 2, "62677F", { name = "Avenue" })
	for _, x in { -15.5, 15.5 } do
		for i = -3, 3 do
			slab(mat, x, 0.22, i * 44, 1.2, 0.14, 16, "FFF7E0")
		end
	end
	local streetFrom, streetTo = 23, matX - 4
	for _, z in { -W.plotGap / 2, W.plotGap / 2 } do
		for _, side in { -1, 1 } do
			local mid = side * (streetFrom + streetTo) / 2
			slab(mat, mid, 0.13, z, streetTo - streetFrom, 0.2, 9, "62677F")
			for i = -1, 1 do
				slab(mat, mid + i * 34, 0.22, z, 14, 0.14, 0.9, "FFF7E0")
			end
		end
		-- paso de cebra al salir de la avenida
		for _, x in { -20, 20 } do
			for k = -1, 1 do
				slab(mat, x, 0.3, z + k * 3, 6, 0.1, 1.6, "FFFFFF")
			end
		end
	end
end

-- ---------------------------------------------------------------- el desfile
local function buildBelt(map: Instance)
	Make.part({
		name = "Belt",
		size = Vector3.new(W.beltWidth, 2, W.beltLength),
		cframe = CFrame.new(0, 1, 0),
		color = Color3.fromHex("6A4BE8"),
		collide = true,
		parent = map,
	})
	local trim = folder("BeltTrim", map)
	local edge = W.beltWidth / 2 + 0.8
	for _, side in { -1, 1 } do
		slab(trim, side * edge, 1.15, 0, 1.7, 2.3, W.beltLength, "34245E")
		slab(trim, side * edge, 2.5, 0, 0.9, 0.45, W.beltLength, "5CF0FF", { material = NEON })
		slab(trim, side * (edge + 1.15), 0.4, 0, 0.7, 0.3, W.beltLength, "FFE066", { material = NEON })
		-- bombillas de feria a lo largo del borde
		for i = -4, 4 do
			local color = if i % 2 == 0 then "FFD23B" else "FF6FB8"
			slab(trim, side * edge, 3.2, i * 36, 1.5, 1.5, 1.5, color, { shape = "ball", material = NEON })
		end
	end
	-- flechas que dicen hacia dónde van los coches
	for i = -5, 5 do
		local z = i * 28
		for _, side in { -1, 1 } do
			slab(trim, side * 1.85, 2.02, z, 5, 0.12, 1.5, "FFD23B", { turn = Vector3.new(0, side * 38, 0) })
		end
	end
end

--- Salida: una caja de juguetes con la tapa levantada de la que salen los coches.
local function buildToyBox(parent: Instance)
	local home = folder("Start", parent)
	local z = -BELT_END - 2
	for _, side in { -1, 1 } do
		slab(home, side * 11, 11, z, 3, 22, 12, "FF5A5F", { collide = true })
		slab(home, side * 11, 11, z + 6.3, 3.6, 22.4, 1, "FFD23B")
		slab(home, side * 12.7, 11, z, 0.6, 9, 9, "FFF4E0", { turn = Vector3.new(45, 0, 0) })
	end
	slab(home, 0, 11, z - 5, 25, 22, 2, "E8453C", { collide = true })
	slab(home, 0, 10, z - 3.8, 19, 20, 0.4, "231A45")
	slab(home, 0, 23.2, z, 26, 2.6, 13, "3FA7FF")
	slab(home, 0, 20.6, z + 6.3, 19, 2.8, 1, "FFD23B")
	slab(home, 0, 27.2, z - 2.6, 26, 1.6, 9, "3FA7FF", { turn = Vector3.new(36, 0, 0) })
	for _, turn in { 0, 45 } do
		local depth = 0.5 + turn / 450
		slab(home, 0, 22.6, z + 6.8, 4.6, 4.6, depth, "FFF27A", { turn = Vector3.new(0, 0, turn), material = NEON })
	end
	slab(home, -7, 27, z + 1, 5.4, 5.4, 5.4, "3FBF6A", { shape = "ball" })
	slab(home, 7.5, 26.4, z + 2, 4, 4, 4, "FFD23B", { turn = Vector3.new(0, 30, 0) })
end

--- Llegada: cuatro arcos seguidos, con la bandera a cuadros. Se ve a través de ellos
--- para no tapar los tableros que hay detrás.
local function buildFinish(parent: Instance)
	local home = folder("Finish", parent)
	local colors = { "FF5A5F", "FFD23B", "3FBF6A", "3FA7FF" }
	for i, color in colors do
		local z = BELT_END - 13 + i * 5
		for _, side in { -1, 1 } do
			slab(home, side * 11.4, 10, z, 2.6, 20, 2.6, color, { collide = true })
		end
		slab(home, 0, 21.3, z, 25.4, 2.8, 2.6, color)
	end
	local front = BELT_END - 8 - 1.4
	slab(home, 0, 21.3, front, 24, 2.8, 0.2, "FFFFFF")
	for i = 0, 7 do
		local x = -10.5 + i * 3
		local y = if i % 2 == 0 then 22 else 20.6
		slab(home, x, y, front - 0.15, 3, 1.4, 0.2, "231A45")
	end
	for _, side in { -1, 1 } do
		slab(home, side * 11.4, 26, front + 1.4, 0.6, 6.6, 0.6, "FFF4E0")
		slab(home, side * 8.9, 27.7, front + 1.4, 4.4, 2.8, 0.3, "FF5A5F")
		slab(home, side * 11.4, 16, front - 0.2, 1.8, 1.8, 1.8, "FFF27A", { shape = "ball", material = NEON })
	end
end

-- ---------------------------------------------------------------- parcelas y tableros
local function buildPlots(map: Instance)
	local plots = folder("Plots", map)
	for index = 1, W.plots do
		local home = folder(tostring(index), plots)
		local colors = PLOTS[(index - 1) % #PLOTS + 1]
		local at = Layout.plot(index)
		Make.part({
			name = "Rug",
			size = Vector3.new(W.plotWidth, 0.6, W.plotDepth),
			cframe = at * CFrame.new(0, 0.3, 0),
			color = Color3.fromHex(colors[1]),
			material = FABRIC,
			collide = true,
			shadow = false,
			parent = home,
		})
		Make.part({
			name = "Trim",
			size = Vector3.new(W.plotWidth + 3.6, 0.4, W.plotDepth + 3.6),
			cframe = at * CFrame.new(0, 0.2, 0),
			color = Color3.fromHex(colors[2]),
			shadow = false,
			parent = home,
		})
		-- banderín del color de la parcela, en una esquina de atrás que la pista no pisa
		local corner = at * CFrame.new(W.plotWidth / 2 - 1.2, 0, W.plotDepth / 2 - 1.2)
		Make.part({
			name = "Pole",
			size = Vector3.new(0.8, 17, 0.8),
			cframe = corner * CFrame.new(0, 8.5, 0),
			color = Color3.fromHex("FFF4E0"),
			shadow = false,
			parent = home,
		})
		Make.part({
			name = "Flag",
			shape = "wedge",
			size = Vector3.new(0.4, 5, 8),
			cframe = corner * CFrame.new(-4.2, 14.4, 0) * CFrame.Angles(0, math.rad(-90), 0),
			color = Color3.fromHex(colors[2]),
			shadow = false,
			parent = home,
		})
	end
end

local function buildBoards(map: Instance)
	local boards = folder("Boards", map)
	local frames = folder("BoardFrames", map)
	local function trim(at: CFrame, size: Vector3, color: string, material: Enum.Material?, shape: Make.Shape?)
		Make.part({
			shape = shape,
			size = size,
			cframe = at,
			color = Color3.fromHex(color),
			material = material,
			shadow = false,
			parent = frames,
		})
	end
	for which = 1, 3 do
		local at = Layout.board(which)
		Make.part({
			name = tostring(which),
			size = Vector3.new(30, 19, 1),
			cframe = at,
			color = Color3.fromHex("33264F"),
			shadow = false,
			parent = boards,
		})
		trim(at * CFrame.new(0, 0, 0.7), Vector3.new(33, 22, 0.8), ({ "FFC93B", "FFC93B", "B06CF0" })[which])
		for _, side in { -1, 1 } do
			local leg = Vector3.new(1.8, at.Y - 9.5, 1.8)
			trim(at * CFrame.new(side * 11, -(at.Y + 9.5) / 2, 0.7), leg, "FFF4E0")
		end
		if which < 3 then
			for _, turn in { 0, 45 } do
				local star = at * CFrame.new(0, 13.2, 0.4) * CFrame.Angles(0, 0, math.rad(turn))
				trim(star, Vector3.new(3.6, 3.6, 0.6 + turn / 450), "FFF27A", NEON)
			end
		else
			trim(at * CFrame.new(0, 11.8, 0.6), Vector3.new(5, 1.6, 2), "FFC93B")
			trim(at * CFrame.new(0, 14.4, 0.6), Vector3.new(4.4, 4.4, 4.4), "9FE8FF", NEON, "ball")
		end
	end
end

-- ---------------------------------------------------------------- las paredes
local function buildWalls(map: Instance)
	local walls = folder("Walls", map)
	local high = W.room.Y
	--- pieza pegada a una pared: `u` a lo largo, `out` hacia dentro
	local function on(
		wall: number,
		u: number,
		y: number,
		out: number,
		sx: number,
		sy: number,
		color: string,
		sz: number?,
		turn: number?
	)
		local deep = sz or 0.2
		local spin = if turn then Vector3.new(0, 0, turn) else nil
		if wall <= 2 then
			local side = if wall == 1 then -1 else 1
			local lean = if turn then Vector3.new(turn, 0, 0) else nil
			slab(walls, side * (HALF_X - out), y, u, deep, sy, sx, color, { turn = lean })
		else
			local side = if wall == 3 then -1 else 1
			slab(walls, u, y, side * (HALF_Z - out), sx, sy, deep, color, { turn = spin })
		end
	end
	for wall = 1, 4 do
		local long = if wall <= 2 then W.room.Z else W.room.X
		if wall <= 2 then
			local side = if wall == 1 then -1 else 1
			slab(walls, side * (HALF_X + 2), high / 2, 0, 4, high, long + 8, "CDEFEA", { collide = true })
		else
			local side = if wall == 3 then -1 else 1
			slab(walls, 0, high / 2, side * (HALF_Z + 2), long, high, 4, "C4EAE8", { collide = true })
		end
		-- papel a rayas, zócalo y cenefa con rombos
		local stripes = math.floor(long / 70)
		for i = 1, stripes do
			on(wall, (i - (stripes + 1) / 2) * 70, high / 2, 0.1, 24, high - 1, "E6F9F2")
		end
		on(wall, 0, 7, 0.6, long, 14, "FFF4E0", 1.2)
		on(wall, 0, 15, 0.9, long, 2, "E8A06A", 1.8)
		on(wall, 0, 136, 0.4, long, 11, "FF9E7A", 0.4)
		local diamonds = math.floor(long / 88)
		for i = 1, diamonds do
			local color = if i % 2 == 0 then "FFE27A" else "FFF4E0"
			on(wall, (i - (diamonds + 1) / 2) * 88 + 30, 136, 0.7, 6.4, 6.4, color, 0.3, 45)
		end
	end
	slab(walls, 0, high + 1, 0, W.room.X + 8, 2, W.room.Z + 8, "FFFAF0", { name = "Ceiling" })
	-- la caja de la habitación no hace sombra: si no, el sol no entraría
	for _, part in walls:GetChildren() do
		(part :: BasePart).CastShadow = false
	end
	-- límites invisibles: nadie se sale ni se cuela detrás del papel
	for _, side in { -1, 1 } do
		for _, part in
			{
				slab(walls, side * (HALF_X - 1.5), 50, 0, 1, 100, W.room.Z, "FFFFFF", { collide = true }),
				slab(walls, 0, 50, side * (HALF_Z - 1.5), W.room.X, 100, 1, "FFFFFF", { collide = true }),
			}
		do
			part.Name = "Limit"
			part.Transparency = 1
			part.CastShadow = false
		end
	end
end

--- Ventana grande en la pared de la izquierda, con su paisaje y sus cortinas.
local function buildWindow(parent: Instance)
	local home = folder("Window", parent)
	local x = -HALF_X
	local function pane(out: number, y: number, z: number, sy: number, sz: number, color: string, deep: number?)
		return slab(home, x + out, y, z, deep or 0.4, sy, sz, color)
	end
	local function disc(out: number, y: number, z: number, d: number, color: string, material: Enum.Material?)
		slab(home, x + out, y, z, 0.4, d, d, color, { shape = "cyl", material = material })
	end
	-- cielo y nubes brillan: es la luz del día que entra
	pane(0.6, 80, 0, 82, 124, "7CC0F2").Material = NEON
	disc(1, 105, -30, 17, "FFE06A", NEON)
	for _, cloud in { { 102, 26 }, { 90, -8 } } do
		local y, z = cloud[1], cloud[2]
		disc(1.2, y, z, 11, "D6EEFF", NEON)
		disc(1.45, y - 2, z + 8, 8, "D6EEFF", NEON)
	end
	disc(1.6, 55, -26, 30, "6CC46A")
	disc(1.9, 52, 24, 38, "57B35C")
	pane(2.2, 45.5, 0, 13, 124, "57B35C")
	for _, z in { -63, 0, 63 } do
		pane(2.6, 80, z, 86, 4, "FFF4E0", 1.6)
	end
	for _, y in { 38, 80, 122 } do
		pane(2.7, y, 0, 4, 130, "FFF4E0", 1.6)
	end
	pane(5, 36, 0, 4, 140, "FFF4E0", 9)
	for _, side in { -1, 1 } do
		for k = 0, 1 do
			local color = if k % 2 == 0 then "FF7A6B" else "F2604F"
			slab(home, x + 5 + k * 1.6, 78, side * (69 + k * 11), 3, 94, 12, color, { material = FABRIC })
		end
		slab(home, x + 6, 66, side * 76, 6, 5, 27, "FFD23B")
		slab(home, x + 6, 128, side * 93, 6, 6, 6, "FFC93B", { shape = "ball" })
	end
	slab(home, x + 6, 128, 0, 2, 2, 186, "C9854A")
end

--- Estantería en la pared de la derecha, llena de libros y juguetes.
local function buildShelf(parent: Instance)
	local home = folder("Shelf", parent)
	local x = HALF_X - 14
	local from, to = -140, 56
	for _, z in { from, (from + to) / 2, to } do
		slab(home, x, 56, z, 26, 112, 4, "C9854A", { collide = true, material = WOOD })
	end
	local books = { "FF5A5F", "3FA7FF", "FFD23B", "3FBF6A", "B06CF0", "FF9F2E", "FF6FB8", "4E6BE0" }
	for level, y in { 24, 56, 88 } do
		slab(home, x, y, (from + to) / 2, 27, 3, to - from + 6, "E3A15F", { collide = true, material = WOOD })
		local z = from + 6
		for i = 1, 7 do
			local n = level * 7 + i * 3
			local wide = 6 + n % 5
			local tall = 17 + (n * 5) % 9
			local color = books[n % #books + 1]
			-- el último de cada grupo se apoya en los demás
			local lean = if i % 5 == 0 then Vector3.new(-14, 0, 0) else nil
			slab(home, x - 1, y + 1.4 + tall / 2, z + wide / 2, 17, tall, wide, color, { turn = lean })
			z += wide + (if lean then 3.4 else 0.5)
		end
	end
	slab(home, x - 2, 33.5, -6, 16, 16, 16, "FF4F5E", { shape = "ball" })
	slab(home, x - 2, 31.5, 34, 12, 12, 12, "FFD23B", { turn = Vector3.new(0, 24, 0) })
	slab(home, x - 2, 67.5, 6, 20, 10, 10, "F4F7FF", { shape = "cyl", turn = Vector3.new(0, 0, 90) })
	slab(home, x - 2, 79.5, 6, 10, 10, 10, "F4404F", { shape = "ball" })
	slab(home, x - 2, 95, 26, 11, 11, 11, "3FBF6A", { shape = "ball" })
	slab(home, x - 2, 104, 26, 8, 8, 8, "3FBF6A", { shape = "ball" })
	slab(home, x - 2, 92.5, -14, 10, 6, 10, "FFC93B")
	slab(home, x - 2, 100, -14, 9, 9, 9, "FFC93B", { shape = "ball" })
	slab(home, x - 2, 117, -100, 9, 18, 18, "3FA7FF", { shape = "cyl" })
end

local function buildFurniture(map: Instance)
	local home = folder("Furniture", map)
	buildWindow(home)
	buildShelf(home)
	put(home, "Bed", Props.bed(), -128, HALF_Z - 19)
	put(home, "Teddy", Props.teddy(), -96, HALF_Z - 20, 0, 1.15):PivotTo(
		CFrame.new(-96, 33.5, HALF_Z - 19) * CFrame.Angles(0, math.rad(12), 0)
	)
	put(home, "Nightstand", Props.nightstand(), 188, HALF_Z - 22, 12)
	put(home, "Chest", Props.chest(), 100, HALF_Z - 25, -6)
	put(home, "Table", Props.table(), 112, -HALF_Z + 17)
	put(home, "Chair", Props.chair(), 14, -HALF_Z + 20, 172)
	put(home, "Cushions", Props.cushions(), -HALF_X + 24, 160, -90)
	put(home, "Ball", Props.ballStriped(), -196, -196, 30, 1.9)
	put(home, "Drum", Props.drum(), HALF_X - 20, 124, 0, 2)

	-- la luz de la mesilla
	local bulb = slab(home, 181, 66, HALF_Z - 20, 1, 1, 1, "FFD58A", { name = "Bulb" })
	bulb.Transparency = 1
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromHex("FFC56B")
	glow.Brightness = 1.6
	glow.Range = 56
	glow.Shadows = false
	glow.Parent = bulb

	-- puerta
	local z = -HALF_Z
	slab(home, -96, 57, z + 1, 74, 114, 2, "FFF4E0")
	slab(home, -96, 55, z + 2.2, 64, 108, 1, "FFB26B", { material = WOOD })
	for _, y in { 30, 80 } do
		slab(home, -96, y, z + 2.9, 44, 38, 0.6, "F29A52")
	end
	slab(home, -72, 54, z + 4.4, 6, 6, 6, "FFC93B", { shape = "ball" })

	-- cuadro del cohete sobre la mesa y reloj en la pared del fondo
	slab(home, 112, 108, z + 1, 44, 36, 1.4, "FFF4E0")
	slab(home, 112, 108, z + 2, 38, 30, 0.6, "3B3A8C")
	slab(home, 112, 106, z + 2.6, 8, 15, 0.4, "F4F7FF")
	slab(home, 112, 116.5, z + 2.55, 6, 6, 0.4, "F4404F", { turn = Vector3.new(0, 0, 45) })
	slab(home, 112, 96.5, z + 2.55, 5, 5, 0.4, "FF9F1F", { turn = Vector3.new(0, 0, 45), material = NEON })
	slab(home, 124, 116, z + 2.6, 5, 5, 0.4, "FFE06A", { turn = Vector3.new(0, 0, 45) })

	local back = HALF_Z
	local turned = Vector3.new(0, 90, 0)
	slab(home, 34, 92, back - 1.5, 2, 34, 34, "FF7A6B", { shape = "cyl", turn = turned })
	slab(home, 34, 92, back - 2.7, 0.6, 28, 28, "FFF7EC", { shape = "cyl", turn = turned })
	slab(home, 34, 97, back - 3.2, 1.8, 11, 0.4, "2B2350")
	slab(home, 38.5, 92, back - 3.2, 10, 1.8, 0.4, "2B2350")

	-- guirnalda de banderines sobre los tableros
	local flags = { "FF5A5F", "FFD23B", "3FBF6A", "3FA7FF", "B06CF0" }
	slab(home, 0, 58, back - 1.5, 156, 0.8, 0.8, "FFF4E0")
	for i = -3, 3 do
		local color = Color3.fromHex(flags[i % #flags + 1])
		for _, side in { -1, 1 } do
			Make.part({
				shape = "wedge",
				size = Vector3.new(0.5, 10, 4.5),
				-- dos cuñas espalda con espalda hacen un triángulo que apunta abajo
				cframe = CFrame.new(i * 21 + side * 2.25, 52.6, back - 1.5)
					* CFrame.Angles(0, math.rad(side * 90), math.rad(180)),
				color = color,
				shadow = false,
				parent = home,
			})
		end
	end
end

-- ---------------------------------------------------------------- juguetes
--- Cubo con su letra, que mira hacia `yaw`.
local function letterCube(parent: Instance, letter: string, color: string, x: number, y: number, z: number, yaw: number)
	local pieces = Props.cube(color)
	pieces[1].n = "Core"
	local model = put(parent, "Cube", pieces, x, z, yaw)
	if y ~= 0 then
		model:PivotTo(model:GetPivot() + Vector3.new(0, y, 0))
	end
	local core = model:FindFirstChild("Core") :: BasePart
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Top } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 16
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.82, 0.7)
		label.Position = UDim2.fromScale(0.09, 0.15)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.fromHex(color)
		label.Text = letter
		label.Parent = gui
		gui.Parent = core
	end
end

local function buildToys(map: Instance)
	local toys = folder("Toys", map)
	-- entre las parcelas y el circuito sólo caben juguetes de fondo menor que 22
	local strip = 131
	-- izquierda: miran al desfile (+X)
	letterCube(toys, "A", "F4404F", -strip, 0, -146, -90)
	letterCube(toys, "B", "2F8FD0", -strip, 0, -134, -102)
	letterCube(toys, "C", "34A866", -strip, 10, -140, -80)
	put(toys, "Ball", Props.ballStriped(), -strip, -112, -90)
	put(toys, "Train", Props.train(), -strip, -68)
	put(toys, "Pencils", Props.pencilCup(), -strip, -18, -90)
	put(toys, "Top", Props.spinningTop(), -strip, 8)
	put(toys, "Robot", Props.robot(), -strip, 44, -76)
	put(toys, "Stacker", Props.stacker(), -strip, 80, -90)
	put(toys, "Marbles", Props.marbles(), -strip - 2, 102)
	letterCube(toys, "1", "E0702A", -strip, 0, 126, -100)
	letterCube(toys, "2", "8A55D8", -strip + 1, 0, 139, -76)
	-- derecha: miran al desfile (−X)
	put(toys, "Rocket", Props.rocket(), strip, -136, 90)
	put(toys, "Marbles", Props.marbles(), strip - 2, -108, 20)
	letterCube(toys, "X", "8A55D8", strip, 0, -82, 80)
	letterCube(toys, "Y", "E0A21E", strip, 0, -69, 104)
	put(toys, "Castle", Props.castle(), strip, -40, 90)
	put(toys, "PencilA", Props.pencil("FFB52E"), strip - 4, 2, 4)
	put(toys, "PencilB", Props.pencil("3FBF6A"), strip + 4, -3, -6)
	put(toys, "Top", Props.spinningTop(), strip, 34)
	put(toys, "Ball", Props.ballStriped(), strip, 74, 60, 0.85)
	put(toys, "Stacker", Props.stacker(), strip, 108, 90, 0.9)
	letterCube(toys, "D", "2F8FD0", strip, 0, 128, 96)
	letterCube(toys, "E", "F4404F", strip, 0, 141, 72)
	letterCube(toys, "F", "34A866", strip, 10, 133, 90)
end

--- Un móvil de cuna gigante colgado del techo.
local function buildMobile(map: Instance)
	local home = folder("Mobile", map)
	local y = 132
	slab(home, 0, (y + W.room.Y) / 2, 0, 0.8, W.room.Y - y, 0.8, "FFF4E0")
	slab(home, 0, y, 0, 104, 2, 2, "C9854A")
	slab(home, 0, y, 0, 2, 2, 104, "C9854A")
	local ends = {
		{ x = -50, z = 0, drop = 20, color = "FFE27A" },
		{ x = 50, z = 0, drop = 34, color = "FF9EC4" },
		{ x = 0, z = -50, drop = 28, color = "7FD6FF" },
		{ x = 0, z = 50, drop = 16, color = "8EE6A8" },
	}
	for i, tip in ends do
		local x, z, drop, color = tip.x, tip.z, tip.drop, tip.color
		slab(home, x, y - drop / 2, z, 0.4, drop, 0.4, "FFF4E0")
		if i % 2 == 0 then
			slab(home, x, y - drop - 6, z, 13, 13, 13, color, { shape = "ball" })
			slab(home, x, y - drop - 6, z, 1, 22, 22, "FFD23B", { shape = "cyl", turn = Vector3.new(0, 25, 70) })
		else
			for _, turn in { 0, 45 } do
				local side = 10 - turn / 90
				slab(home, x, y - drop - 6, z, side, side, 2 + turn / 225, color, { turn = Vector3.new(0, 0, turn) })
			end
		end
	end
end

function World.init()
	local map = folder("Map", workspace)
	buildFloor(map)
	buildPlayMat(map)
	buildBelt(map)
	buildToyBox(map)
	buildFinish(map)
	buildPlots(map)
	buildBoards(map)
	buildWalls(map)
	buildFurniture(map)
	buildToys(map)
	buildMobile(map)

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
end

return World
