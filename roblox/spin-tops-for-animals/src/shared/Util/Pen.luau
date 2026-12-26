--!strict
--[[
	Reglas de la casita (docs/CORRAL.md). Puras: listas dentro, listas fuera. Las usan el
	servidor, las ventanas del cliente y tests/balance; lo que gana el corral y quién sale
	de él están en Util/Economy.
]]

local Economy = require(script.Parent.Economy)
local Species = require(script.Parent.Parent.Species)
local Types = require(script.Parent.Parent.Types)
local Cheer = require(script.Parent.Cheer)

local Pen = {}

--- Raro: épico o mejor, dorado, arcoíris, sombra o TITÁN. No se vende solo y venderlo
--- a mano pide confirmar.
function Pen.rare(pet: Types.Pet): boolean
	local species = Species.byId[pet.s]
	return species ~= nil and (pet.z >= #Species.SIZES or Cheer.special(species.rarity, pet.m))
end

--- En qué sitio de la lista está el animal con ese número.
function Pen.find(list: { Types.Pet }, id: number): number?
	for index, pet in list do
		if pet.id == id then
			return index
		end
	end
	return nil
end

function Pen.favCount(pets: { Types.Pet }): number
	local count = 0
	for _, pet in pets do
		if pet.fav then
			count += 1
		end
	end
	return count
end

--- Los de una zona aún cerrada duermen en la casita hasta que se vuelve a abrir.
function Pen.awake(pet: Types.Pet, zone: number): boolean
	local species = Species.byId[pet.s]
	return species ~= nil and species.zone <= zone
end

--- Manda a la casita a quien ha perdido su sitio. Si ya está llena, se vende el que
--- menos vale de los que no están protegidos (raros, únicos de su especie y fijados);
--- si sólo quedan protegidos, el recién llegado. Devuelve el vendido, si lo hay.
function Pen.toLodge(pets: { Types.Pet }, lodge: { Types.Pet }, pet: Types.Pet, capacity: number): Types.Pet?
	if #lodge < capacity then
		table.insert(lodge, pet)
		return nil
	end
	local count: { [string]: number } = { [pet.s] = 1 }
	for _, list in { pets, lodge } do
		for _, other in list do
			count[other.s] = (count[other.s] or 0) + 1
		end
	end
	local at: number?, least = nil, math.huge
	local function consider(candidate: Types.Pet, index: number)
		local value = Economy.petIncome(candidate)
		if value <= least and not candidate.fav and not Pen.rare(candidate) and count[candidate.s] > 1 then
			at, least = index, value
		end
	end
	for index, other in lodge do
		consider(other, index)
	end
	consider(pet, 0)
	if not at or at == 0 then
		return pet
	end
	local sold = table.remove(lodge, at)
	table.insert(lodge, pet)
	return sold
end

--- Al renacer: se quedan los fijados y, si son menos de `keep`, los mejores hasta
--- completar. Devuelve (quién se queda, quién va a la casita), sin tocar la lista.
function Pen.split(pets: { Types.Pet }, keep: number): ({ Types.Pet }, { Types.Pet })
	local free: { Types.Pet } = {}
	for _, pet in pets do
		if not pet.fav then
			table.insert(free, pet)
		end
	end
	table.sort(free, function(a: Types.Pet, b: Types.Pet)
		return Economy.petIncome(a) > Economy.petIncome(b)
	end)
	local chosen: { [Types.Pet]: boolean } = {}
	for index = 1, math.min(#free, keep - (#pets - #free)) do
		chosen[free[index]] = true
	end
	local stay: { Types.Pet }, leave: { Types.Pet } = {}, {}
	for _, pet in pets do
		table.insert(if pet.fav or chosen[pet] then stay else leave, pet)
	end
	return stay, leave
end

--- Al cargar: cada animal con su número, sin repetidos ni huecos, y los corazones sólo
--- en el corral. No quita ni un animal. Devuelve el último número repartido.
function Pen.repair(pets: { Types.Pet }, lodge: { Types.Pet }, seq: number?): number
	local function valid(id: any): boolean
		return type(id) == "number" and id % 1 == 0 and id >= 1 and id < 2 ^ 52
	end
	local top: number = if valid(seq) then seq :: number else 0
	for _, list in { pets, lodge } do
		for _, pet in list do
			if valid(pet.id) then
				top = math.max(top, pet.id :: number)
			end
		end
	end
	local seen: { [number]: boolean } = {}
	for _, list in { pets, lodge } do
		for _, pet in list do
			if not valid(pet.id) or seen[pet.id :: number] then
				top += 1
				pet.id = top
			end
			seen[pet.id :: number] = true
			pet.fav = if pet.fav then true else nil
			local wins: any = pet.wins
			pet.wins = if type(wins) == "number" and wins >= 1 and wins < 2 ^ 52 then math.floor(wins) else nil
		end
	end
	for index = #lodge, 1, -1 do
		if lodge[index].fav then
			Economy.insertPet(pets, table.remove(lodge, index) :: Types.Pet)
		end
	end
	return top
end

return Pen
