--!strict
--[[
	Tipos de datos del motor: los que trae Lune, los que faltan (TweenInfo,
	RaycastParams, Random…), y las comprobaciones de tipo de propiedades y argumentos.
]]

local roblox = require("@lune/roblox")

local Tipos = {}

--- `typeof` de Roblox: los objetos simulados llevan su nombre en la metatabla.
function Tipos.de(valor: any): string
	if type(valor) == "table" then
		local meta = getmetatable(valor)
		if type(meta) == "table" then
			local tipo = rawget(meta, "__tipo")
			if tipo then
				return tipo
			end
		end
		return "table"
	end
	return typeof(valor)
end

function Tipos.basico(valor: any): string
	local tipo = Tipos.de(valor)
	if tipo == "table" or type(valor) ~= "table" then
		return if type(valor) == "userdata" and tipo == "Vector3" then "vector" else type(valor)
	end
	return "userdata"
end

local function dato(tipo: string, campos: { [string]: any }): any
	return setmetatable(campos, {
		__tipo = tipo,
		__index = function(_, clave)
			error(`{clave} is not a valid member of {tipo}`, 2)
		end,
		__newindex = function(_, clave)
			error(`{clave} cannot be assigned to ({tipo} es inmutable)`, 2)
		end,
	})
end
Tipos.dato = dato

Tipos.TweenInfo = {
	new = function(
		tiempo: number?,
		estilo: any?,
		sentido: any?,
		repeticiones: number?,
		vuelta: boolean?,
		espera: number?
	)
		return dato("TweenInfo", {
			Time = tiempo or 1,
			EasingStyle = estilo or roblox.Enum.EasingStyle.Quad,
			EasingDirection = sentido or roblox.Enum.EasingDirection.Out,
			RepeatCount = repeticiones or 0,
			Reverses = vuelta or false,
			DelayTime = espera or 0,
		})
	end,
}

Tipos.RaycastParams = {
	new = function()
		return setmetatable({
			FilterDescendantsInstances = {},
			FilterType = roblox.Enum.RaycastFilterType.Exclude,
			IgnoreWater = false,
			CollisionGroup = "Default",
			RespectCanCollide = false,
			BruteForceAllSlow = false,
		}, { __tipo = "RaycastParams" })
	end,
}

--- Random reproducible (xorshift): la secuencia no es la de Roblox, pero sí estable.
local Azar = { __tipo = "Random" }
Azar.__index = Azar
function Azar.sig(self: any): number
	local x = self.s
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	self.s = x
	return x / 4294967296
end
function Azar.NextNumber(self: any, a: number?, b: number?): number
	local r = Azar.sig(self)
	return if a and b then a + (b - a) * r else r
end
function Azar.NextInteger(self: any, a: number, b: number): number
	return a + math.floor(Azar.sig(self) * (b - a + 1))
end
Tipos.Random = {
	new = function(semilla: number?)
		return setmetatable({ s = bit32.bor(math.floor(semilla or 1) % 4294967296, 1) }, Azar)
	end,
}

-- ---------------------------------------------------------------- valores por defecto
local base = roblox.getReflectionDatabase()
local V3, U2 = roblox.Vector3.new, roblox.UDim2.new
local E = roblox.Enum

-- lo que la base de datos de Lune no recoge (servicios, clases abstractas, enumerados
-- comunes); la clase más concreta gana
local FALTAN: { [string]: { [string]: any } } = {
	Instance = { Archivable = true },
	BaseScript = { Enabled = true, Disabled = false },
	LayerCollector = { Enabled = true, ResetOnSpawn = true, ZIndexBehavior = E.ZIndexBehavior.Global },
	ScreenGui = {
		DisplayOrder = 0,
		IgnoreGuiInset = false,
		ScreenInsets = E.ScreenInsets.CoreUISafeInsets,
		ClipToDeviceSafeArea = true,
		SafeAreaCompatibility = E.SafeAreaCompatibility.FullscreenExtension,
	},
	SurfaceGuiBase = { Face = E.NormalId.Front },
	BillboardGui = { DistanceStep = 0 },
	GuiObject = {
		Interactable = true,
		LayoutOrder = 0,
		GuiState = E.GuiState.Idle,
		Selectable = false,
		SizeConstraint = E.SizeConstraint.RelativeXY,
		AutomaticSize = E.AutomaticSize.None,
		BorderMode = E.BorderMode.Outline,
	},
	GuiButton = { Style = E.ButtonStyle.Custom },
	TextBox = { CursorPosition = 1, SelectionStart = -1 },
	UIGridStyleLayout = {
		HorizontalAlignment = E.HorizontalAlignment.Left,
		VerticalAlignment = E.VerticalAlignment.Top,
		SortOrder = E.SortOrder.Name,
	},
	UIListLayout = { FillDirection = E.FillDirection.Vertical },
	UIGridLayout = { FillDirection = E.FillDirection.Horizontal },
	UICorner = { CornerRadius = roblox.UDim.new(0, 8) },
	BasePart = {
		Material = E.Material.Plastic,
		LocalTransparencyModifier = 0,
		AssemblyLinearVelocity = V3(),
		AssemblyAngularVelocity = V3(),
		TopSurface = E.SurfaceType.Smooth,
		BottomSurface = E.SurfaceType.Smooth,
	},
	Part = { Shape = E.PartType.Block },
	Trail = { Texture = "" },
	Beam = { Texture = "" },
	ParticleEmitter = { Texture = "rbxasset://textures/particles/sparkles_main.dds" },
	Workspace = { Gravity = 196.2, FallenPartsDestroyHeight = -500, StreamingEnabled = true },
	Lighting = { ClockTime = 14 },
	Camera = { CameraType = E.CameraType.Custom, FieldOfView = 70 },
	Humanoid = {
		Health = 100,
		Jump = false,
		Sit = false,
		PlatformStand = false,
		MoveDirection = V3(),
		CameraOffset = V3(),
		WalkToPoint = V3(),
		TargetPoint = V3(),
	},
	Player = {
		LocaleId = "en-us",
		CameraMaxZoomDistance = 128,
		CameraMinZoomDistance = 0.5,
		CameraMode = E.CameraMode.Classic,
		AutoJumpEnabled = true,
		DevEnableMouseLock = true,
		MembershipType = E.MembershipType.None,
		HasVerifiedBadge = false,
		Neutral = true,
		FollowUserId = 0,
	},
	Sound = { SoundId = "", PlaybackLoudness = 0 },
	Atmosphere = { StartDistance = 0 },
	UserInputService = { MouseBehavior = E.MouseBehavior.Default, MouseIconEnabled = true, VREnabled = false },
	GuiService = { MenuIsOpen = false, TouchControlsEnabled = true, AutoSelectGuiEnabled = true },
	InputObject = { Delta = V3(), Position = V3() },
	TweenBase = { PlaybackState = E.PlaybackState.Begin },
}
Tipos.FALTAN = FALTAN

local memoria: { [string]: { [string]: any } } = {}
function Tipos.porDefecto(clase: string, prop: string): any
	local tabla = memoria[clase]
	if not tabla then
		tabla = {}
		local info = base:GetClass(clase)
		if info then
			for nombre, valor in info.DefaultProperties do
				tabla[nombre] = valor
			end
		end
		memoria[clase] = tabla
	end
	return tabla[prop]
end

-- ---------------------------------------------------------------- comprobaciones
local ALIAS: { [string]: string } = {
	int = "number",
	int64 = "number",
	float = "number",
	double = "number",
	bool = "boolean",
	Color3uint8 = "Color3",
	OptionalCoordinateFrame = "CFrame",
	-- los métodos que piden un User aceptan también el número (docs: players/users.md)
	User = "number",
	ContentId = "string",
	Function = "function",
	Array = "table",
	Dictionary = "table",
	Map = "table",
	Instances = "table",
	Objects = "table",
}

local function numero(valor: any): boolean
	return typeof(valor) == "number"
end

--- nil si vale; si no, el tipo que se esperaba.
function Tipos.falla(categoria: string, nombre: string, valor: any, esUn: (any, string) -> boolean): string?
	local tipo = Tipos.de(valor)
	if categoria == "Enum" then
		if tipo == "EnumItem" and string.gsub(tostring((valor :: any).EnumType), "^Enum%.", "") == nombre then
			return nil
		end
		return "Enum." .. nombre
	elseif categoria == "Class" then
		if valor == nil or (tipo == "Instance" and esUn(valor, nombre)) then
			return nil
		end
		return nombre
	end
	local real = ALIAS[nombre] or nombre
	if real == "string" then
		return if tipo == "string" or tipo == "number" then nil else "string"
	elseif real == "number" then
		if not numero(valor) then
			return "number"
		end
		return nil
	elseif nombre == "Variant" or nombre == "Tuple" or nombre == "Tuple<...any>" then
		return nil
	elseif string.sub(nombre, -1) == "?" then
		return nil
	end
	return if tipo == real then nil else real
end

--- Interpolación de propiedades para los tweens.
local LERP: { [string]: (any, any, number) -> any } = {
	number = function(a, b, t)
		return a + (b - a) * t
	end,
	Vector3 = function(a, b, t)
		return a:Lerp(b, t)
	end,
	Vector2 = function(a, b, t)
		return a:Lerp(b, t)
	end,
	Color3 = function(a, b, t)
		return a:Lerp(b, math.clamp(t, 0, 1))
	end,
	CFrame = function(a, b, t)
		return a:Lerp(b, t)
	end,
	UDim2 = function(a, b, t)
		return U2(
			a.X.Scale + (b.X.Scale - a.X.Scale) * t,
			math.round(a.X.Offset + (b.X.Offset - a.X.Offset) * t),
			a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t,
			math.round(a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t)
		)
	end,
	UDim = function(a, b, t)
		return roblox.UDim.new(a.Scale + (b.Scale - a.Scale) * t, math.round(a.Offset + (b.Offset - a.Offset) * t))
	end,
	boolean = function(a, b, t)
		return if t >= 1 then b else a
	end,
}
Tipos.LERP = LERP

local function curva(estilo: string, x: number): number
	-- fórmulas «In»
	if estilo == "Linear" then
		return x
	elseif estilo == "Sine" then
		return 1 - math.cos(x * math.pi / 2)
	elseif estilo == "Quad" then
		return x * x
	elseif estilo == "Cubic" then
		return x ^ 3
	elseif estilo == "Quart" then
		return x ^ 4
	elseif estilo == "Quint" then
		return x ^ 5
	elseif estilo == "Exponential" then
		return if x <= 0 then 0 else 2 ^ (10 * (x - 1))
	elseif estilo == "Circular" then
		return 1 - math.sqrt(math.max(0, 1 - x * x))
	elseif estilo == "Back" then
		return x * x * (2.70158 * x - 1.70158)
	elseif estilo == "Elastic" then
		if x <= 0 or x >= 1 then
			return x
		end
		return -(2 ^ (10 * (x - 1))) * math.sin((x - 1.075) * (2 * math.pi) / 0.3)
	elseif estilo == "Bounce" then
		local y = 1 - x
		local n, d = 7.5625, 2.75
		local out: number
		if y < 1 / d then
			out = n * y * y
		elseif y < 2 / d then
			y -= 1.5 / d
			out = n * y * y + 0.75
		elseif y < 2.5 / d then
			y -= 2.25 / d
			out = n * y * y + 0.9375
		else
			y -= 2.625 / d
			out = n * y * y + 0.984375
		end
		return 1 - out
	end
	error("curva desconocida " .. estilo)
end

function Tipos.suaviza(info: any, x: number): number
	local estilo, sentido = info.EasingStyle.Name, info.EasingDirection.Name
	if sentido == "In" then
		return curva(estilo, x)
	elseif sentido == "Out" then
		return 1 - curva(estilo, 1 - x)
	end
	return if x < 0.5 then curva(estilo, x * 2) / 2 else 1 - curva(estilo, 2 - x * 2) / 2
end

-- ---------------------------------------------------------------- red
local INMUTABLES: { [string]: number } = {
	Vector3 = 13,
	Vector2 = 9,
	CFrame = 20,
	Color3 = 13,
	UDim2 = 17,
	UDim = 9,
	EnumItem = 5,
	NumberRange = 9,
	BrickColor = 5,
	Rect = 17,
	Font = 20,
	NumberSequence = 40,
	ColorSequence = 50,
}

--- Copia un valor como lo haría un remoto: traduce instancias y rechaza lo que
--- Roblox perdería en silencio (tablas mixtas, con huecos, funciones, metatablas).
function Tipos.viajar(valor: any, traducir: (any) -> any, ruta: string): (any, number)
	local tipo = Tipos.de(valor)
	if valor == nil then
		return nil, 1
	elseif tipo == "boolean" then
		return valor, 1
	elseif tipo == "number" then
		return valor, 9
	elseif tipo == "string" then
		return valor, 2 + #valor
	elseif tipo == "buffer" then
		local copia = buffer.create(buffer.len(valor))
		buffer.copy(copia, 0, valor)
		return copia, 2 + buffer.len(valor)
	elseif tipo == "Instance" then
		return traducir(valor), 5
	elseif INMUTABLES[tipo] then
		return valor, INMUTABLES[tipo]
	elseif tipo == "table" then
		if getmetatable(valor) ~= nil then
			error(`{ruta}: una tabla con metatabla pierde la metatabla al viajar`)
		end
		local n = #valor
		local copia: { [any]: any } = {}
		local bytes = 3
		local textos, numeros = false, 0
		for clave, dentro in valor do
			if type(clave) == "string" then
				textos = true
				bytes += 2 + #clave
			elseif type(clave) == "number" then
				numeros += 1
				if clave ~= math.floor(clave) or clave < 1 or clave > n then
					error(`{ruta}[{clave}]: lista con huecos; Roblox perdería datos`)
				end
			else
				error(`{ruta}: clave de tipo {Tipos.de(clave)} no puede viajar`)
			end
			local otro, peso = Tipos.viajar(dentro, traducir, `{ruta}.{clave}`)
			copia[clave] = otro
			bytes += peso
		end
		if textos and numeros > 0 then
			error(`{ruta}: tabla mixta (texto y números); Roblox perdería datos`)
		end
		return copia, bytes
	end
	error(`{ruta}: un valor de tipo {tipo} no puede viajar por un remoto`)
end

return Tipos
