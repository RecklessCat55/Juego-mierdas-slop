--!strict
--[[
	De puntos a curva. Devuelve el circuito muestreado a distancia constante: dado
	«llevo 137 studs» dice dónde está el coche y cómo va girado, con rizos incluidos.
	Lo usan el servidor (longitud, piruetas) y los clientes (dibujar y mover).
]]

local Tracks = require(script.Parent.Parent.Tracks)

export type Stunt = { kind: string, s: number, need: number, bonus: number }
export type Path = {
	length: number,
	--- separación entre muestras
	step: number,
	frames: { CFrame },
	stunts: { Stunt },
	--- true donde cabe una puerta (llano, sin piruetas y sin nada encima)
	flat: { boolean },
}

local TrackPath = {}

local STEP = 2
--- altura del asfalto sobre la alfombra
TrackPath.LIFT = 1.4
--- sitio que necesita el arco de una puerta
local GATE_CLEARANCE = 11
local GATE_REACH = 9

local UP = Vector3.yAxis

local function point(node: Tracks.Node): Vector3
	return Vector3.new(node.x, (node.y or 0) + TrackPath.LIFT, node.z)
end

local function hermite(a: Vector3, b: Vector3, ta: Vector3, tb: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return a * (2 * t3 - 3 * t2 + 1) + ta * (t3 - 2 * t2 + t) + b * (3 * t2 - 2 * t3) + tb * (t3 - t2)
end

--- Curva sin repartir: puntos muy juntos, con «hacia arriba» y si es pirueta.
local function trace(nodes: { Tracks.Node }): ({ Vector3 }, { Vector3 }, { boolean }, { Stunt })
	local count = #nodes
	local function at(index: number): Vector3
		return point(nodes[(index - 1) % count + 1])
	end
	local function node(index: number): Tracks.Node
		return nodes[(index - 1) % count + 1]
	end
	local function special(index: number): boolean
		return node(index).loop ~= nil or node(index).roll ~= nil
	end
	--- rumbo en un punto; a la entrada y a la salida de una pirueta, el de su recta
	local function heading(index: number): Vector3
		local before, here, after = at(index - 1), at(index), at(index + 1)
		if special(index) then
			return (here - before).Unit
		elseif special(index - 1) then
			return (after - here).Unit
		end
		local a, b = here - before, after - here
		return (a * b.Magnitude + b * a.Magnitude).Unit
	end

	local points: { Vector3 } = {}
	local ups: { Vector3 } = {}
	local stunt: { boolean } = {}
	local stunts: { Stunt } = {}
	local travelled = 0
	local function push(position: Vector3, up: Vector3, isStunt: boolean)
		if #points > 0 then
			travelled += (position - points[#points]).Magnitude
		end
		table.insert(points, position)
		table.insert(ups, up)
		table.insert(stunt, isStunt)
	end

	for index = 1, count do
		local a, b = at(index), at(index + 1)
		local here = node(index)
		if here.loop then
			local d = heading(index)
			local r = here.loop.r
			local shift = b - a
			table.insert(stunts, {
				kind = "loop",
				s = travelled,
				need = here.loop.need,
				bonus = here.loop.bonus,
			})
			for i = 0, 71 do
				local t = i / 72
				local angle = t * math.pi * 2
				local up = UP * math.cos(angle) - d * math.sin(angle)
				-- el desplazamiento lateral, sin tirones al entrar ni al salir
				local side = t - math.sin(angle) / (math.pi * 2)
				push(a + shift * side + d * math.sin(angle) * r + UP * (1 - math.cos(angle)) * r, up, true)
			end
		elseif here.roll then
			local d = (b - a).Unit
			local side = d:Cross(UP).Unit
			local r = here.roll.r
			table.insert(stunts, {
				kind = "roll",
				s = travelled,
				need = here.roll.need,
				bonus = here.roll.bonus,
			})
			for i = 0, 59 do
				local t = i / 60
				local angle = t * math.pi * 2 - math.sin(t * math.pi * 2)
				local up = UP * math.cos(angle) - side * math.sin(angle)
				push(a:Lerp(b, t) + UP * r - up * r, up, true)
			end
		else
			local gap = (b - a).Magnitude
			local ta, tb = heading(index) * gap, heading(index + 1) * gap
			local pieces = math.max(8, math.ceil(gap))
			for i = 0, pieces - 1 do
				push(hermite(a, b, ta, tb, i / pieces), UP, false)
			end
		end
	end
	return points, ups, stunt, stunts
end

local function build(track: Tracks.Track): Path
	local points, ups, stunt, stunts = trace(track.nodes)
	local count = #points
	local along: { number } = { 0 }
	for i = 2, count do
		along[i] = along[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	local length = along[count] + (points[1] - points[count]).Magnitude
	local samples = math.floor(length / STEP + 0.5)
	local step = length / samples

	-- repartir a distancia constante
	local where: { Vector3 }, up: { Vector3 }, trick: { boolean } = {}, {}, {}
	local cursor = 1
	for k = 1, samples do
		local s = (k - 1) * step
		while cursor < count and along[cursor + 1] <= s do
			cursor += 1
		end
		local after = cursor % count + 1
		local span = (if after == 1 then length else along[after]) - along[cursor]
		local t = if span > 0 then (s - along[cursor]) / span else 0
		where[k] = points[cursor]:Lerp(points[after], t)
		up[k] = ups[cursor]:Lerp(ups[after], t)
		trick[k] = stunt[cursor]
	end
	local function wrap(k: number): number
		return (k - 1) % samples + 1
	end
	local look: { Vector3 } = {}
	for k = 1, samples do
		look[k] = (where[wrap(k + 1)] - where[wrap(k - 1)]).Unit
	end
	-- peralte: el asfalto se inclina hacia dentro en las curvas
	local lean: { number } = {}
	for k = 1, samples do
		local a, b = look[wrap(k - 2)], look[wrap(k + 2)]
		local turn = if trick[k] then 0 else a.X * b.Z - a.Z * b.X
		lean[k] = math.clamp(turn * 1.6, -0.42, 0.42)
	end
	local frames: { CFrame } = {}
	local flat: { boolean } = {}
	for k = 1, samples do
		local bank = 0
		for near = -4, 4 do
			bank += lean[wrap(k + near)] / 9
		end
		local forward = look[k]
		local right = forward:Cross(up[k]).Unit
		local top = right:Cross(forward)
		if not trick[k] then
			local tilted = top * math.cos(bank) + right * math.sin(bank)
			right = forward:Cross(tilted).Unit
			top = right:Cross(forward)
		end
		frames[k] = CFrame.fromMatrix(where[k], right, top, -forward)
	end
	for k = 1, samples do
		local ok = math.abs(look[k].Y) < 0.32
		for near = -5, 5 do
			ok = ok and not trick[wrap(k + near)]
		end
		-- ni bajo un puente ni pegada a otro tramo
		if ok then
			for other = 1, samples do
				local apart = math.abs(other - k)
				if math.min(apart, samples - apart) * step > 16 then
					local gap = where[other] - where[k]
					if
						Vector3.new(gap.X, 0, gap.Z).Magnitude < GATE_REACH
						and gap.Y > -2
						and gap.Y < GATE_CLEARANCE
					then
						ok = false
						break
					end
				end
			end
		end
		flat[k] = ok
	end
	return { length = length, step = step, frames = frames, stunts = stunts, flat = flat }
end

local cache: { [number]: Path } = {}

--- El circuito número `index` (se calcula una vez).
function TrackPath.get(index: number): Path
	local path = cache[index]
	if not path then
		path = build(Tracks[index])
		cache[index] = path
	end
	return path
end

--- Un circuito suelto (la pista de la carrera).
function TrackPath.of(nodes: { Tracks.Node }): Path
	return build({ id = "", icon = "", road = "", rail = "", rug = "", nodes = nodes })
end

--- Posición a `s` studs de la meta (vale cualquier número: da la vuelta).
function TrackPath.at(path: Path, s: number): CFrame
	local count = #path.frames
	local k = (s % path.length) / path.step
	local whole = math.floor(k)
	local a, b = path.frames[whole % count + 1], path.frames[(whole + 1) % count + 1]
	return a:Lerp(b, k - whole)
end

--- Dónde van las puertas si hay `count` sitios: repartidas por los tramos llanos,
--- lejos de la meta.
function TrackPath.gates(path: Path, count: number): { number }
	local free: { number } = {}
	local samples = #path.frames
	for k = 1, samples do
		local s = (k - 1) * path.step
		if path.flat[k] and s > 9 and s < path.length - 7 then
			table.insert(free, s)
		end
	end
	local list: { number } = {}
	for slot = 1, count do
		list[slot] = free[math.clamp(math.floor((slot - 0.5) / count * #free) + 1, 1, #free)]
	end
	return list
end

--- Lo que multiplican las piruetas a una velocidad (en km/h).
function TrackPath.stuntBonus(path: Path, kmh: number): number
	local total = 1
	for _, stunt in path.stunts do
		if kmh >= stunt.need then
			total *= stunt.bonus
		end
	end
	return total
end

return TrackPath
