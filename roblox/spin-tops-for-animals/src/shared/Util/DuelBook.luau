--!strict
--[[
	Las cuentas de los duelos que no son el choque (docs/DUELOS.md): premios y sus topes
	diarios, copas de la semana, equipos y cintas. Puro: lo usan el servidor, las
	ventanas y las pruebas.
]]

local Config = require(script.Parent.Parent.Config)
local Economy = require(script.Parent.Economy)
local Rng = require(script.Parent.Parent.Kit.Rng)
local Species = require(script.Parent.Parent.Species)
local Types = require(script.Parent.Parent.Types)

local DuelBook = {}

--- Lo que se guarda en el perfil. `vs` cuenta los premios de hoy contra cada persona
--- (la clave es su UserId en texto).
export type Book = {
	day: number,
	paid: number,
	vs: { [string]: number },
	week: number,
	cups: number,
	team: { number },
}
export type Result = "win" | "lose" | "draw"

--- Victorias de un animal que dan cinta, corona y aura.
DuelBook.MEDALS = { 1, 10, 50 }
DuelBook.MEDAL_ICONS = { "🎀", "👑", "✨" }

function DuelBook.day(now: number): number
	return now // 86400
end

--- Semanas que empiezan en lunes (el día 0 de la época fue jueves).
function DuelBook.week(now: number): number
	return (now // 86400 + 3) // 7
end

--- Pone a cero lo que caduca: cada día (UTC) los premios y cada semana las copas.
function DuelBook.roll(book: Book, now: number)
	if book.day ~= DuelBook.day(now) then
		book.day = DuelBook.day(now)
		book.paid = 0
		table.clear(book.vs)
	end
	if book.week ~= DuelBook.week(now) then
		book.week = DuelBook.week(now)
		book.cups = 0
	end
end

function DuelBook.weekCups(book: Book, now: number): number
	return if book.week == DuelBook.week(now) then book.cups else 0
end

--- ¿Este duelo tiene premio? `rival` = nil es la casa. (Con el libro ya al día.)
function DuelBook.canPay(book: Book, rival: string?): boolean
	if book.paid >= Config.Duel.daily then
		return false
	end
	return rival == nil or (book.vs[rival] or 0) < Config.Duel.perRival
end

function DuelBook.count(book: Book, rival: string?)
	book.paid += 1
	if rival then
		book.vs[rival] = (book.vs[rival] or 0) + 1
	end
end

--- (minutos de ingreso, copa) de un resultado. Contra la casa, un tercio y sin copa.
function DuelBook.prize(result: Result, house: boolean): (number, boolean)
	local d = Config.Duel
	local minutes = if result == "win" then d.winMinutes else d.loseMinutes
	if house then
		return minutes * d.houseShare, false
	end
	return minutes, result == "win"
end

--- 0 = nada, 1 = cinta, 2 = corona, 3 = aura.
function DuelBook.medal(wins: number?): number
	local medal = 0
	for index, need in DuelBook.MEDALS do
		if (wins or 0) >= need then
			medal = index
		end
	end
	return medal
end

--- El equipo que sale puesto: los del último duelo que sigan en el corral, después los
--- fijados y después los que más dan.
function DuelBook.defaultTeam(pets: { Types.Pet }, last: { number }, count: number): { number }
	local ids: { number } = {}
	local used: { [number]: boolean } = {}
	local function add(id: number?)
		if id and not used[id] and #ids < count then
			used[id] = true
			table.insert(ids, id)
		end
	end
	local here: { [number]: boolean } = {}
	for _, pet in pets do
		here[pet.id or 0] = true
	end
	for _, id in last do
		if here[id] then
			add(id)
		end
	end
	local rest = table.clone(pets)
	table.sort(rest, function(a: Types.Pet, b: Types.Pet)
		if (a.fav == true) ~= (b.fav == true) then
			return a.fav == true
		end
		local first, second = Economy.petIncome(a), Economy.petIncome(b)
		if first ~= second then
			return first > second
		end
		return (a.id or 0) < (b.id or 0)
	end)
	for _, pet in rest do
		add(pet.id)
	end
	return ids
end

--- ¿Son números distintos y todos del corral? (Lo único que vale de un cliente.)
function DuelBook.owns(pets: { Types.Pet }, ids: { number }): boolean
	local here: { [number]: boolean } = {}
	for _, pet in pets do
		if pet.id then
			here[pet.id] = true
		end
	end
	for _, id in ids do
		if not here[id] then
			return false
		end
		here[id] = nil
	end
	return true
end

--- Copia del corral de los elegidos, en su orden; lo que falte (vendido, guardado o
--- sin elegir) se completa con el equipo de siempre.
function DuelBook.team(pets: { Types.Pet }, ids: { number }, count: number): { Types.Pet }
	local byId: { [number]: Types.Pet } = {}
	for _, pet in pets do
		if pet.id then
			byId[pet.id] = pet
		end
	end
	local team: { Types.Pet } = {}
	for _, id in DuelBook.defaultTeam(pets, ids, count) do
		table.insert(team, table.clone(byId[id]))
	end
	return team
end

--- El equipo de la casa: para cada uno de los tuyos, otro de su misma rareza, tamaño y
--- mutación (así vale lo mismo), de una especie al azar de las zonas que conoces.
function DuelBook.houseTeam(team: { Types.Pet }, zone: number, rng: Rng.Rng): { Types.Pet }
	local house: { Types.Pet } = {}
	for index, pet in team do
		local rarity = Species.byId[pet.s].rarity
		local choices: { string } = {}
		for _, species in Species.list do
			if species.rarity == rarity and species.zone <= math.max(zone, Species.byId[pet.s].zone) then
				table.insert(choices, species.id)
			end
		end
		house[index] = { s = rng:pick(choices), z = pet.z, m = pet.m }
	end
	return house
end

return DuelBook
