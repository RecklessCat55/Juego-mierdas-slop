--!strict
--[[
	Miniaturas 3D para tarjetas (ViewportFrame). La cámara se ajusta al tamaño real
	del modelo, así que sirve igual para un pollito que para una ballena. Sólo se
	vuelve a dibujar si algo cambia: una rejilla de 14 tarjetas quietas no cuesta.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Make = require(ReplicatedStorage.Shared.Kit.Make)

local Ui = require(script.Parent.Ui)

export type Options = {
	parent: Instance,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	--- giro inicial en grados
	yaw: number?,
	--- da vueltas despacio (sólo para una pieza protagonista a la vez)
	spin: boolean?,
	--- silueta oscura: aún no descubierto
	shadow: boolean?,
	z: number?,
}

local Preview = {}

local FOV = 28

local function bounds(pieces: { Make.Piece }): (Vector3, Vector3)
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, piece in pieces do
		-- con giros, la semidiagonal es una cota cómoda
		local half = if piece.r then Vector3.one * piece.z.Magnitude * 0.36 else piece.z / 2
		low = low:Min(piece.p - half)
		high = high:Max(piece.p + half)
	end
	return low, high
end

function Preview.new(pieces: { Make.Piece }, options: Options): ViewportFrame
	local view: ViewportFrame = Ui.new("ViewportFrame", {
		Size = options.size,
		Position = options.position or UDim2.fromScale(0, 0),
		AnchorPoint = options.anchor or Vector2.zero,
		BackgroundTransparency = 1,
		ZIndex = options.z or 2,
		Ambient = Color3.fromRGB(190, 190, 205),
		LightColor = Color3.fromRGB(255, 250, 235),
		LightDirection = Vector3.new(-0.6, -1, 0.8),
	})
	if options.shadow then
		view.ImageColor3 = Color3.new(0, 0, 0)
		view.ImageTransparency = 0.35
	end
	local model = Make.static("Preview", pieces, CFrame.identity, 1, view)
	local low, high = bounds(pieces)
	local center = (low + high) / 2
	local radius = (high - low).Magnitude / 2
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = view
	view.CurrentCamera = camera
	local distance = radius / math.sin(math.rad(FOV / 2)) * 0.92
	local function aim(yaw: number)
		-- el frente de los modelos mira a -Z: la cámara se pone delante y algo alta
		local offset = CFrame.Angles(0, yaw, 0) * Vector3.new(0, distance * 0.3, -distance * 0.955)
		camera.CFrame = CFrame.lookAt(center + offset, center)
	end
	local start = math.rad(options.yaw or 28)
	aim(start)
	view.Parent = options.parent
	if options.spin then
		local clock = 0
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function(dt: number)
			if model.Parent == nil then
				connection:Disconnect()
				return
			end
			clock += dt
			aim(start + clock * 1.1)
		end)
		view.Destroying:Once(function()
			connection:Disconnect()
		end)
	end
	return view
end

return Preview
