--!strict
--[[
	La pista de juguete a partir de la curva: asfalto, bordillos, línea central,
	pilares y meta ajedrezada. Donde la curva lo permite, muchas muestras se funden en
	una sola pieza larga. La usan las pistas de casa y el circuito de la carrera.

	La superficie del asfalto queda justo en la curva (ahí pisan los coches).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Make = require(Shared.Kit.Make)
local TrackPath = require(Shared.Util.TrackPath)

export type Look = {
	road: Color3,
	rail: Color3,
	width: number,
	--- pilares hasta el suelo del `origin` bajo lo elevado (por defecto, sí)
	supports: boolean?,
	--- false = versión barata (pistas ajenas): dos piezas por tramo y sin línea central
	detail: boolean?,
	--- con `detail = false`, false deja una sola losa sin borde (pistas lejanas)
	edge: boolean?,
	--- con `detail = false`, la mitad de piezas aún (parcelas que no son ni la tuya ni la de al lado)
	coarse: boolean?,
}

local Road = {}

type Quality = { gap: number, turn: number, roll: number, pillar: number }

--- cuánto puede separarse la pieza de la curva (studs) y torcerse antes de partirla
local FULL: Quality = { gap = 0.5, turn = math.rad(18), roll = math.rad(13), pillar = 18 }
local CHEAP: Quality = { gap = 1.8, turn = math.rad(37), roll = math.rad(28), pillar = 36 }
local COARSE: Quality = { gap = 4.5, turn = math.rad(65), roll = math.rad(50), pillar = 36 }

local THICK = 0.75
local RAIL_WIDE = 1
local RAIL_TOP = 0.55
local RAIL_BOTTOM = -0.45
local LONGEST = 48
local FLOOR = -1.5

local DARK = Color3.fromRGB(35, 26, 61)
local WHITE = Color3.new(1, 1, 1)

local function angle(a: Vector3, b: Vector3): number
	return math.acos(math.clamp(a:Dot(b), -1, 1))
end

--- Muestras donde se corta la curva (índices desde 0; la última es la primera otra vez).
local function cuts(path: TrackPath.Path, quality: Quality): { number }
	local frames = path.frames
	local count = #frames
	local function frame(index: number): CFrame
		return frames[index % count + 1]
	end
	local function fits(a: number, b: number): boolean
		if (b - a) * path.step > LONGEST then
			return false
		end
		local first, last = frame(a), frame(b)
		local from = first.Position
		local chord = last.Position - from
		if chord.Magnitude < 0.01 then
			return false
		end
		local along = chord.Unit
		for index = a + 1, b do
			local here = frame(index)
			local offset = here.Position - from
			if (offset - along * offset:Dot(along)).Magnitude > quality.gap then
				return false
			end
			if angle(here.LookVector, first.LookVector) > quality.turn then
				return false
			end
			if angle(here.UpVector, first.UpVector) > quality.roll then
				return false
			end
		end
		return true
	end
	local list: { number } = { 0 }
	local a = 0
	while a < count do
		local b = a + 1
		while b < count and fits(a, b + 1) do
			b += 1
		end
		table.insert(list, b)
		a = b
	end
	return list
end

type Span = { cframe: CFrame, length: number }

local function span(from: Vector3, to: Vector3, up: Vector3): Span
	local chord = to - from
	local direction = chord.Unit
	local right = direction:Cross(up).Unit
	return {
		cframe = CFrame.fromMatrix((from + to) / 2, right, right:Cross(direction)),
		length = chord.Magnitude,
	}
end

--- Lo que hay que alargar una pieza en una punta para que la esquina de fuera cierre
--- con la vecina: depende de cuánto gira (a lo ancho) y cuánto cabecea (a lo alto).
local function miter(here: CFrame, other: Vector3, half: number): number
	local away = here:VectorToObjectSpace(other)
	local yaw = math.abs(math.atan2(away.X, -away.Z))
	local pitch = math.abs(math.asin(math.clamp(away.Y, -1, 1)))
	return half * math.tan(math.min(yaw, 1.4) / 2) + THICK * 0.5 * math.tan(math.min(pitch, 1.4) / 2)
end

function Road.build(path: TrackPath.Path, origin: CFrame, look: Look, parent: Instance): Folder
	local full = look.detail ~= false
	local base = if full then FULL elseif look.coarse then COARSE else CHEAP
	-- cuanto más ancha, antes se nota el escalón entre dos piezas con distinto peralte
	local quality: Quality = {
		gap = base.gap,
		turn = base.turn,
		roll = math.min(base.roll, math.atan((if full then 0.9 elseif look.coarse then 4 else 2) / (look.width / 2))),
		pillar = base.pillar,
	}
	local folder = Instance.new("Folder")
	folder.Name = "Road"
	local width = look.width
	local half = width / 2
	local paint = look.road:Lerp(WHITE, 0.72)
	local support = look.rail:Lerp(DARK, 0.22)

	local function box(name: string, size: Vector3, cframe: CFrame, color: Color3, shadow: boolean): Part
		return Make.part({
			name = name,
			size = size,
			cframe = cframe,
			color = color,
			shadow = shadow,
			parent = folder,
		})
	end

	local count = #path.frames
	local marks = cuts(path, quality)
	local frames: { CFrame } = {}
	for index, mark in marks do
		frames[index] = origin * path.frames[mark % count + 1]
	end
	local total = #marks - 1
	local spans: { Span } = {}
	for index = 1, total do
		local a, b = frames[index], frames[index + 1]
		spans[index] = span(a.Position, b.Position, a.UpVector + b.UpVector)
	end

	for index = 1, total do
		local a, b = frames[index], frames[index + 1]
		local here = spans[index].cframe
		local before = spans[(index - 2) % total + 1].cframe.LookVector
		local after = spans[index % total + 1].cframe.LookVector
		local elevated = path.frames[marks[index] % count + 1].Position.Y > 2.5

		-- el asfalto: en la versión buena va entre los bordillos; en la barata, encima
		-- de una losa del color del borde
		local edge = full or look.edge ~= false
		local inner = if full then half - 0.25 elseif edge then half - RAIL_WIDE else half
		local head, tail = miter(here, before, inner), miter(here, after, inner)
		local middle = here * CFrame.new(0, -THICK / 2, (head - tail) / 2)
		box(
			"Asphalt",
			Vector3.new(inner * 2, THICK, spans[index].length + head + tail + 0.04),
			middle,
			look.road,
			elevated
		)

		if full then
			for _, side in { -1, 1 } do
				local offset = side * (half - RAIL_WIDE / 2)
				local rail = span(
					a.Position + a.RightVector * offset,
					b.Position + b.RightVector * offset,
					a.UpVector + b.UpVector
				)
				local front = miter(rail.cframe, before, RAIL_WIDE / 2)
				local back = miter(rail.cframe, after, RAIL_WIDE / 2)
				box(
					"Rail",
					Vector3.new(RAIL_WIDE, RAIL_TOP - RAIL_BOTTOM, rail.length + front + back + 0.06),
					rail.cframe * CFrame.new(0, (RAIL_TOP + RAIL_BOTTOM) / 2, (front - back) / 2),
					look.rail,
					false
				)
			end
		elseif edge then
			local front, back = miter(here, before, half), miter(here, after, half)
			box(
				"Rail",
				Vector3.new(width, THICK, spans[index].length + front + back + 0.04),
				here * CFrame.new(0, -THICK / 2 - 0.14, (front - back) / 2),
				look.rail,
				false
			)
		end
	end

	-- línea central discontinua
	if full then
		local dashes = math.floor(path.length / 11)
		local spacing = path.length / dashes
		for dash = 1, dashes - 1 do
			local s = dash * spacing
			if s > 5 and s < path.length - 5 then
				box(
					"Dash",
					Vector3.new(0.55 * math.max(1, width / 16), 0.1, 3.2),
					origin * TrackPath.at(path, s) * CFrame.new(0, 0.03, 0),
					paint,
					false
				)
			end
		end
	end

	-- meta ajedrezada
	local finish = origin * TrackPath.at(path, 0)
	local inside = width - RAIL_WIDE * 2
	local columns = math.max(4, math.floor(inside / 2 + 0.5))
	local square = inside / columns
	local rows = 2
	box("Finish", Vector3.new(inside, 0.3, square * rows), finish, WHITE, false)
	if full then
		for row = 0, rows - 1 do
			for column = 0, columns - 1 do
				if (row + column) % 2 == 0 then
					local x = -inside / 2 + (column + 0.5) * square
					local z = (row - (rows - 1) / 2) * square
					box("Finish", Vector3.new(square, 0.3, square), finish * CFrame.new(x, 0.04, z), DARK, false)
				end
			end
		end
	end

	if look.supports ~= false then
		local posts = math.floor(path.length / quality.pillar)
		for post = 1, posts do
			local s = (post - 0.5) * path.length / posts
			local at = TrackPath.at(path, s)
			local top = at.Position.Y - THICK
			if top < 2 or at.UpVector.Y < 0.7 then
				continue
			end
			-- nunca un pilar que atraviese otro tramo de la propia pista
			local clear = true
			for _, other in path.frames do
				local gap = other.Position - at.Position
				if gap.Y < -2.5 and Vector3.new(gap.X, 0, gap.Z).Magnitude < half + 1.2 then
					clear = false
					break
				end
			end
			if clear then
				local world = origin * CFrame.new(at.Position.X, (top + FLOOR) / 2, at.Position.Z)
				local pillar = box(
					"Pillar",
					Vector3.new(top - FLOOR, 1.8, 1.8),
					world * CFrame.Angles(0, 0, math.pi / 2),
					support,
					full
				)
				pillar.Shape = Enum.PartType.Cylinder
			end
		end
	end

	folder.Parent = parent
	return folder
end

return Road
