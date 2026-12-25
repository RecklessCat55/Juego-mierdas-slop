--!strict
--[[
	Dónde está cada animal en cada instante. Determinista a partir de su semilla, del
	reloj compartido (GetServerTimeNow) y de los EMPUJONES que ha recibido: servidor y
	clientes coinciden sin enviar ni una posición por la red.

	PARA LA VISTA (rollo rugby, docs/PARTIDA.md §2):
	· `Herding.at(seed, zone, now)` YA incluye el empujón: se pinta como siempre.
	· Al representar un suceso `RunSim.KIND.Push` (id = animal, value = empujón):
	      Herding.push(animal.seed, animal.zone, event.value, workspace:GetServerTimeNow())
	  También al cortar una tirada a medias (aplicar los que quedaban).
	· El animal se desliza en SLIDE s, aguanta y, si sobrevive, vuelve andando a su
	  sitio en RETURN s. `Herding.forget(seed)` al quitarlo, como hasta ahora.

	Los animales salen en MANADAS: la semilla dice el asiento (seed % 64): 0…19 son
	4 manadas de hasta 5, el resto sitios sueltos. `Herding.seat` elige uno libre.
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)
local Species = require(script.Parent.Parent.Species)

local Herding = {}

local W = Config.World

--- un empujón: cuánto tarda en deslizarse, cuánto aguanta y cuánto tarda en volver
Herding.SLIDE = 0.1
Herding.HOLD = 0.7
Herding.RETURN = 3

local HERDS = 4
local PER_HERD = 5
local RING = 6.4
--- centro de cada manada (x, z dentro de la zona) antes del temblor
local CAMPS = { { -23, 41 }, { 23, 49 }, { -20, 87 }, { 22, 95 } }
--- sitios de los sueltos, entre manada y manada
local SPOTS = { { 2, 30 }, { -3, 66 }, { 3, 103 }, { -45, 66 }, { 45, 70 }, { 0, 84 }, { -44, 30 }, { 44, 30 } }
local SEATS = HERDS * PER_HERD

--- un vaivén: centro, fases, ritmos y amplitud
type Sway = { x: number, z: number, a: number, b: number, w1: number, w2: number, r: number }
type Path = { x: number, z: number, a: number, b: number, w1: number, w2: number, r: number, herd: Sway? }
local paths: { [number]: Path } = {}
local camps: { [number]: Sway } = {}

local function campOf(zone: number, herd: number): Sway
	local key = zone * HERDS + herd
	local camp = camps[key]
	if not camp then
		local rng = Rng.new(key * 4099 + 31)
		local mirror = if zone % 2 == 0 then -1 else 1
		local at = CAMPS[herd]
		camp = {
			x = at[1] * mirror + rng:range(-5, 5),
			z = at[2] + rng:range(-4, 4),
			a = rng:range(0, math.pi * 2),
			b = rng:range(0, math.pi * 2),
			w1 = rng:range(0.12, 0.25),
			w2 = rng:range(0.12, 0.25),
			r = rng:range(1.5, 2.5),
		}
		camps[key] = camp
	end
	return camp
end

local function pathOf(seed: number, zone: number): Path
	local key = zone * 65536 + seed
	local path = paths[key]
	if not path then
		local rng = Rng.new(seed * 7919 + 13)
		local seat = seed % 64
		local x, z, herd = 0, 0, nil :: Sway?
		if seat < SEATS then
			local which = seat // PER_HERD + 1
			herd = campOf(zone, which)
			local angle = (seat % PER_HERD) / PER_HERD * math.pi * 2 + (which + zone) * 1.3
			x = math.sin(angle) * RING + rng:range(-0.5, 0.5)
			z = math.cos(angle) * RING + rng:range(-0.5, 0.5)
		else
			local spot = SPOTS[(seat - SEATS) % #SPOTS + 1]
			x = spot[1] + rng:range(-2, 2)
			z = spot[2] + rng:range(-2, 2)
		end
		path = {
			x = x,
			z = z,
			a = rng:range(0, math.pi * 2),
			b = rng:range(0, math.pi * 2),
			w1 = rng:range(0.3, 0.7),
			w2 = rng:range(0.3, 0.7),
			r = rng:range(0.3, 0.7),
			herd = herd,
		}
		paths[key] = path
	end
	return path
end

function Herding.zoneStart(zone: number): number
	return W.laneStart + (zone - 1) * W.zoneLength
end

function Herding.zoneAt(z: number): number
	return math.clamp(math.floor((z - W.laneStart) / W.zoneLength) + 1, 1, W.zones)
end

--- Dónde pasta (sin empujones) a la hora `now`.
function Herding.home(seed: number, zone: number, now: number): (number, number)
	local p = pathOf(seed, zone)
	local x = p.x + p.r * math.sin(now * p.w1 + p.a)
	local z = p.z + p.r * math.sin(now * p.w2 + p.b)
	local c = p.herd
	if c then
		x += c.x + c.r * math.sin(now * c.w1 + c.a)
		z += c.z + c.r * math.sin(now * c.w2 + c.b)
	end
	return x, Herding.zoneStart(zone) + z
end

----- empujones -----

type Shove = { at: number, fx: number, fz: number, tx: number, tz: number }
local shoves: { [number]: { Shove } } = {}
local KEPT = 12
local STEP = 32
local SPAN = 2048

--- Un desplazamiento en un solo número (cabe exacto en el `value` de un suceso).
--- `instant`: se aparta de golpe, sin deslizarse.
function Herding.pack(dx: number, dz: number, instant: boolean?): number
	local ix = math.clamp(math.floor(dx * STEP + 0.5), -1023, 1023) + 1024
	local iz = math.clamp(math.floor(dz * STEP + 0.5), -1023, 1023) + 1024
	local code = ix * SPAN + iz
	return if instant then -code else code
end

function Herding.unpack(value: number): (number, number, boolean)
	local code = math.abs(value)
	return (code // SPAN - 1024) / STEP, (code % SPAN - 1024) / STEP, value < 0
end

local function offsetOf(shove: Shove, now: number): (number, number)
	local age = now - shove.at
	if age < Herding.SLIDE then
		local alpha = math.max(0, age) / Herding.SLIDE
		return shove.fx + (shove.tx - shove.fx) * alpha, shove.fz + (shove.tz - shove.fz) * alpha
	end
	local left = math.clamp(1 - (age - Herding.HOLD) / Herding.RETURN, 0, 1)
	return shove.tx * left, shove.tz * left
end

--- Cuánto está apartado de su sitio a la hora `now`.
function Herding.offset(seed: number, zone: number, now: number): (number, number)
	local list = shoves[zone * 65536 + seed]
	if list then
		for index = #list, 1, -1 do
			if list[index].at <= now then
				return offsetOf(list[index], now)
			end
		end
	end
	return 0, 0
end

--- Empuja a un animal a la hora `at`. `value` = Herding.pack(dx, dz), que es lo que
--- trae el suceso Push.
function Herding.push(seed: number, zone: number, value: number, at: number)
	local dx, dz, instant = Herding.unpack(value)
	local key = zone * 65536 + seed
	local list = shoves[key]
	if not list then
		list = {}
		shoves[key] = list
	end
	-- lo que hubiera previsto para después ya no vale
	while #list > 0 and list[#list].at > at do
		table.remove(list)
	end
	local last = list[#list]
	local fx, fz = 0, 0
	local bx, bz = 0, 0
	if last then
		fx, fz = offsetOf(last, at)
		-- si aún no ha empezado a volver, el empujón se suma entero al anterior
		bx, bz = fx, fz
		-- un apartón instantáneo parte de donde se le ve ahora
		if not instant and at - last.at < Herding.HOLD then
			bx, bz = last.tx, last.tz
		end
	end
	local tx, tz = bx + dx, bz + dz
	if instant then
		fx, fz = tx, tz
	end
	table.insert(list, { at = at, fx = fx, fz = fz, tx = tx, tz = tz })
	if #list > KEPT then
		table.remove(list, 1)
	end
end

--- Posición (x, z) en el mundo a la hora `now`, empujones incluidos.
function Herding.at(seed: number, zone: number, now: number): (number, number)
	local x, z = Herding.home(seed, zone, now)
	local dx, dz = Herding.offset(seed, zone, now)
	return x + dx, z + dz
end

--- Rumbo (radianes) para orientar el modelo.
function Herding.heading(seed: number, now: number): number
	local p = pathOf(seed, 1)
	return math.atan2(p.w1 * math.cos(now * p.w1 + p.a), p.w2 * math.cos(now * p.w2 + p.b))
end

--- Suelta a un animal que ya no está (su recorrido se recalcula si hiciera falta).
function Herding.forget(seed: number, zone: number?)
	for at = zone or 1, zone or W.zones do
		paths[at * 65536 + seed] = nil
		shoves[at * 65536 + seed] = nil
	end
end

--- Olvida todos los empujones (pruebas).
function Herding.reset()
	table.clear(shoves)
end

----- quién aparece y dónde -----

--- Semilla para un animal nuevo: un asiento libre de la zona. `taken` son las
--- semillas de los que ya están; los enormes y titanes van sueltos.
function Herding.seat(rng: Rng.Rng, taken: { number }, size: number): number
	local used: { [number]: boolean } = {}
	for _, seed in taken do
		used[seed % 64] = true
	end
	local members: { number } = {}
	local alone = 0
	for herd = 1, HERDS do
		local count = 0
		for seat = (herd - 1) * PER_HERD, herd * PER_HERD - 1 do
			if used[seat] then
				count += 1
			end
		end
		members[herd] = count
	end
	for spot = 0, #SPOTS - 1 do
		if used[SEATS + spot] then
			alone += 1
		end
	end
	local emptiest = rng:int(1, HERDS)
	for step = 1, HERDS do
		local herd = (emptiest + step) % HERDS + 1
		if members[herd] < members[emptiest] then
			emptiest = herd
		end
	end
	-- primero 3 por manada, luego 2 sueltos, luego 4 por manada y un tercer suelto
	local wantsSpot = size >= 3
		or (members[emptiest] >= 3 and alone < 2)
		or (members[emptiest] >= 4 and alone < 3)
		or members[emptiest] >= PER_HERD
	local free: { number } = {}
	if wantsSpot then
		for spot = 0, #SPOTS - 1 do
			if not used[SEATS + spot] then
				table.insert(free, SEATS + spot)
			end
		end
	end
	if #free == 0 then
		for seat = (emptiest - 1) * PER_HERD, emptiest * PER_HERD - 1 do
			if not used[seat] then
				table.insert(free, seat)
			end
		end
	end
	local seat = if #free > 0 then rng:pick(free) else rng:int(0, SEATS - 1)
	return rng:int(1, 900) * 64 + seat
end

export type Odds = {
	--- probabilidad de la mutación del tiempo que hace
	weatherChance: number,
	weatherMutation: number,
	--- la zona no tiene ningún Épico o mejor: que haya siempre algo que perseguir
	needsStar: boolean,
	mutationMult: number,
}

--- Elige especie, tamaño y mutación de un animal nuevo.
function Herding.roll(rng: Rng.Rng, zone: number, odds: Odds): (number, number, number)
	local species = rng:weighted(Species.poolOf(zone), function(candidate: Species.Species): number
		local weight = Species.WEIGHT[candidate.rarity]
		if odds.needsStar and (candidate.rarity == "Epic" or candidate.rarity == "Legendary") then
			weight *= 4
		end
		return weight
	end)
	local size = rng:weighted(Species.SIZES, function(entry: Species.Size): number
		return entry.weight
	end)
	local mutation = 1
	if odds.weatherMutation > 1 and rng:chance(odds.weatherChance * odds.mutationMult) then
		mutation = odds.weatherMutation
	elseif rng:chance(0.02 * odds.mutationMult) then
		mutation = Species.MUTATION_INDEX.Golden
	end
	return Species.indexOf[species.id], table.find(Species.SIZES, size) or 1, mutation
end

return Herding
