--!strict
--[[
	Constructor de piezas. Todo el arte de los juegos (mapa, animales, peonzas,
	coches) se describe con datos y se construye aquí con piezas básicas: pesa poco,
	no depende de subir mallas y se ve igual en el móvil más modesto.

	Un modelo móvil = una raíz anclada + piezas soldadas con Weld. Mover la raíz
	(BulkMoveTo) mueve el conjunto entero con una sola llamada.
]]

--- "egg" es un óvalo de tres medidas (un bloque con SpecialMesh): no enseña el
--- material, así que nunca lleva Neon.
export type Shape = "block" | "ball" | "cyl" | "wedge" | "corner" | "egg"
export type Piece = {
	--- forma (por defecto, bloque)
	s: Shape?,
	--- tamaño en studs
	z: Vector3,
	--- posición respecto al suelo del modelo (y = 0)
	p: Vector3,
	--- giro en grados
	r: Vector3?,
	c: Color3,
	m: Enum.Material?,
	--- transparencia
	t: number?,
	--- nombre, si alguien necesita encontrarla (alas, ojos…)
	n: string?,
	--- proyecta sombra (por defecto sólo las piezas grandes)
	shadow: boolean?,
	--- detalle: se puede quitar en una versión ligera del modelo
	d: boolean?,
	--- grupo de la pieza, para quien mezcle modelos (cara, cola, ruedas…)
	g: string?,
}

local Make = {}

local PART_TYPE: { [string]: Enum.PartType } = {
	block = Enum.PartType.Block,
	ball = Enum.PartType.Ball,
	cyl = Enum.PartType.Cylinder,
	wedge = Enum.PartType.Wedge,
	corner = Enum.PartType.CornerWedge,
	egg = Enum.PartType.Block,
}

--- Pieza anclada sin física ni consultas: decorado puro.
function Make.part(props: {
	shape: Shape?,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	name: string?,
	collide: boolean?,
	query: boolean?,
	shadow: boolean?,
	parent: Instance?,
}): Part
	local part = Instance.new("Part")
	part.Name = props.name or "Part"
	part.Shape = PART_TYPE[props.shape or "block"]
	part.Size = props.size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Transparency = props.transparency or 0
	part.Anchored = true
	part.CanCollide = props.collide == true
	part.CanTouch = false
	part.CanQuery = props.query == true or props.collide == true
	part.CastShadow = props.shadow ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.shape == "egg" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	if props.parent then
		part.Parent = props.parent
	end
	return part
end

local function frameOf(piece: Piece, scale: number): CFrame
	local frame = CFrame.new(piece.p * scale)
	local turn = piece.r
	if turn then
		frame *= CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
	end
	return frame
end

--- Modelo móvil: devuelve (modelo, raíz). La raíz está en el suelo del modelo.
function Make.rig(name: string, pieces: { Piece }, scale: number?): (Model, Part)
	local factor = scale or 1
	local model = Instance.new("Model")
	model.Name = name
	local root = Make.part({
		name = "Root",
		size = Vector3.new(0.2, 0.2, 0.2),
		cframe = CFrame.identity,
		color = Color3.new(1, 1, 1),
		transparency = 1,
		shadow = false,
		parent = model,
	})
	model.PrimaryPart = root
	for _, piece in pieces do
		local offset = frameOf(piece, factor)
		local size = piece.z * factor
		local part = Make.part({
			name = piece.n,
			shape = piece.s,
			size = size,
			cframe = offset,
			color = piece.c,
			material = piece.m,
			transparency = piece.t,
			shadow = if piece.shadow ~= nil then piece.shadow else size.X * size.Y * size.Z > 6,
		})
		part.Anchored = false
		part.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = model
	end
	return model, root
end

--- Cambia de sitio muchas raíces de golpe (sin disparar eventos por cada pieza).
function Make.move(roots: { BasePart }, frames: { CFrame })
	if #roots > 0 then
		workspace:BulkMoveTo(roots, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

--- Modelo fijo (decorado): todas las piezas ancladas en su sitio.
function Make.static(name: string, pieces: { Piece }, at: CFrame, scale: number?, parent: Instance?): Model
	local factor = scale or 1
	local model = Instance.new("Model")
	model.Name = name
	for _, piece in pieces do
		local size = piece.z * factor
		Make.part({
			name = piece.n,
			shape = piece.s,
			size = size,
			cframe = at * frameOf(piece, factor),
			color = piece.c,
			material = piece.m,
			transparency = piece.t,
			shadow = if piece.shadow ~= nil then piece.shadow else size.X * size.Y * size.Z > 12,
			parent = model,
		})
	end
	model.Parent = parent
	return model
end

function Make.rgb(hex: string): Color3
	return Color3.fromHex(hex)
end

return Make
