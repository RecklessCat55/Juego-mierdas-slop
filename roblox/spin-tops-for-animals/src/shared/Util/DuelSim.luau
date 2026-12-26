--!strict
--[[
	El duelo de animales (docs/DUELOS.md). Puro: estado + dos jugadas + azar → estado
	nuevo. Lo usa el servidor para decidir y las pruebas para medir el equilibrio; el
	cliente sólo lee nombres y la tabla de «qué gana a qué».

	Cada animal aguanta `Config.Duel.full` de mareo; al llenarse sale del cuenco y entra
	el siguiente. Gana quien deja al otro sin animales.

	  💥 Embestir (1)  gana a 🎯 Apuntar
	  🛡️ Plantarse (2) gana a 💥 Embestir
	  🎯 Apuntar (3)   gana a 🛡️ Plantarse

	El carácter actúa UNA vez por animal:
	  dodge   esquiva una jugada perdida: sólo se marea un poco (`Config.Duel.dodge`)
	  shell   aguanta la mitad de una jugada perdida
	  bouncy  al perder, parte del empujón vuelve al rival
	  boom    al caer, marea al rival
	  heavy   en su primer choque ganado empuja más: el doble si estaba plantado
	  grit    (los que no tienen rasgo) en su primer empate no se marea y el rival el doble
  fly     (voladores) pasa por encima de una jugada de Plantarse: esa no la pierde.
          Sólo uno por equipo y duelo: con tres, repetir Embestir ganaba 3 de cada 4
]]

local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)
local Species = require(script.Parent.Parent.Species)
local Traits = require(script.Parent.Parent.Traits)
local Types = require(script.Parent.Parent.Types)

local DuelSim = {}

DuelSim.RAM, DuelSim.PLANT, DuelSim.AIM = 1, 2, 3
DuelSim.MOVES = { "ram", "plant", "aim" }
DuelSim.ICONS = { "💥", "🛡️", "🎯" }
--- BEATS[a] = la jugada a la que gana `a`
DuelSim.BEATS = { 3, 1, 2 }
DuelSim.TRAIT_ICONS = {
	dodge = "💨",
	shell = "🐚",
	bouncy = "🪀",
	boom = "💣",
	heavy = "🏋️",
	grit = "💪",
	fly = "🪽",
} :: { [string]: string }

export type Fighter = {
	--- especie, tamaño, mutación, número en el perfil de su dueño
	s: string,
	z: number,
	m: number,
	id: number?,
	--- multiplica lo que marea al rival (1 … 1 + spread)
	power: number,
	trait: string,
	dizzy: number,
	used: boolean,
}
export type Side = { team: { Fighter }, at: number }
export type State = {
	sides: { Side },
	round: number,
	--- nil mientras se pelea; 1 o 2; 0 = empate
	winner: number?,
}
--- Lo que ha pasado en un choque (todo por lado, 1 y 2).
export type Round = {
	round: number,
	moves: { number },
	--- no eligió a tiempo: jugada al azar
	auto: { boolean },
	--- 0 = empate; si no, el lado que gana el choque
	clash: number,
	--- mareo que recibe cada uno
	hit: { number },
	--- rasgo que ha saltado en este choque ("" si ninguno)
	used: { string },
	--- quién sale del cuenco
	fell: { boolean },
	--- quién estaba peleando (índice en su equipo)
	at: { number },
}

--- Lo «bueno» que es un animal, de 0 a 1: rareza, tamaño y mutación.
function DuelSim.quality(pet: Types.Pet): number
	local species = Species.byId[pet.s]
	if not species then
		return 0
	end
	-- un volador vale como un legendario
	local name: Species.Rarity = if species.air then "Legendary" else species.rarity
	local rarity = (table.find(Species.RARITIES, name) or 1) - 1
	return 0.5 * rarity / (#Species.RARITIES - 1)
		+ 0.25 * (pet.z - 1) / (#Species.SIZES - 1)
		+ 0.25 * (pet.m - 1) / (#Species.MUTATIONS - 1)
end

function DuelSim.trait(species: string): string
	local entry = Species.byId[species]
	if entry and entry.air then
		return "fly"
	end
	return Traits.byId[species] or "grit"
end

function DuelSim.fighter(pet: Types.Pet): Fighter
	return {
		s = pet.s,
		z = pet.z,
		m = pet.m,
		id = pet.id,
		power = 1 + Config.Duel.spread * DuelSim.quality(pet),
		trait = DuelSim.trait(pet.s),
		dizzy = 0,
		used = false,
	}
end

--- Empieza un duelo con las copias de los dos equipos, igualados al más corto.
function DuelSim.new(first: { Types.Pet }, second: { Types.Pet }): State
	local count = math.min(Config.Duel.team, #first, #second)
	assert(count >= 1, "hace falta al menos un animal por equipo")
	local sides: { Side } = {}
	for index, pets in { first, second } do
		local team: { Fighter } = {}
		for slot = 1, count do
			team[slot] = DuelSim.fighter(pets[slot])
		end
		sides[index] = { team = team, at = 1 }
	end
	return { sides = sides, round = 1, winner = nil }
end

--- 0 = empate, 1 = gana la jugada `a`, 2 = gana `b`.
function DuelSim.clash(a: number, b: number): number
	if a == b then
		return 0
	end
	return if DuelSim.BEATS[a] == b then 1 else 2
end

local function clone(state: State): State
	local sides: { Side } = {}
	for index, side in state.sides do
		local team: { Fighter } = {}
		for slot, fighter in side.team do
			team[slot] = table.clone(fighter)
		end
		sides[index] = { team = team, at = side.at }
	end
	return { sides = sides, round = state.round, winner = state.winner }
end

--- El que está en el cuenco por cada lado (nil si ya no le quedan).
function DuelSim.active(state: State, side: number): Fighter?
	local own = state.sides[side]
	return own.team[own.at]
end

--- Cuántos animales le quedan en pie a un lado.
function DuelSim.left(state: State, side: number): number
	local own = state.sides[side]
	return math.max(0, #own.team - own.at + 1)
end

--- ¿Ya ha pasado por encima algún volador de este lado?
local function flown(side: Side): boolean
	for _, fighter in side.team do
		if fighter.trait == "fly" and fighter.used then
			return true
		end
	end
	return false
end

--- Un choque. Una jugada `nil` es de quien no ha elegido: sale al azar.
function DuelSim.step(state: State, first: number?, second: number?, rng: Rng.Rng): (State, Round)
	assert(state.winner == nil, "el duelo ya ha acabado")
	local d = Config.Duel
	local nextState = clone(state)
	local fighters = {
		DuelSim.active(nextState, 1) :: Fighter,
		DuelSim.active(nextState, 2) :: Fighter,
	}
	local moves = { first or rng:int(1, 3), second or rng:int(1, 3) }
	local round: Round = {
		round = state.round,
		moves = moves,
		auto = { first == nil, second == nil },
		clash = DuelSim.clash(moves[1], moves[2]),
		hit = { 0, 0 },
		used = { "", "" },
		fell = { false, false },
		at = { nextState.sides[1].at, nextState.sides[2].at },
	}
	local hit = round.hit
	local function spend(side: number)
		fighters[side].used = true
		round.used[side] = fighters[side].trait
	end
	local function ready(side: number, trait: string): boolean
		return fighters[side].trait == trait and not fighters[side].used
	end

	local winner = round.clash
	if winner == 0 then
		hit[1] = d.tie * fighters[2].power
		hit[2] = d.tie * fighters[1].power
		-- con dos «grit» a la vez no hay quien gane el empate: se lo guardan
		for side = 1, 2 do
			local other = 3 - side
			if ready(side, "grit") and not ready(other, "grit") then
				spend(side)
				hit[side] = 0
				hit[other] *= d.grit
				break
			end
		end
	elseif moves[winner] == DuelSim.PLANT and ready(3 - winner, "fly") and not flown(nextState.sides[3 - winner]) then
		-- el volador pasa por encima: nadie gana este choque
		spend(3 - winner)
		round.clash = 0
	else
		local loser = 3 - winner
		local push = d.hit * fighters[winner].power
		-- el pesado, en su primer choque ganado: el doble si estaba plantado
		if ready(winner, "heavy") then
			spend(winner)
			push *= if moves[winner] == DuelSim.PLANT then d.heavy else d.heavyElse
		end
		hit[loser] = push
		if ready(loser, "dodge") then
			spend(loser)
			hit[loser] = push * d.dodge
		elseif ready(loser, "shell") then
			spend(loser)
			hit[loser] = push * d.shell
		elseif ready(loser, "bouncy") then
			spend(loser)
			hit[winner] = push * d.bounce
		end
	end

	for side = 1, 2 do
		fighters[side].dizzy = math.min(d.full, fighters[side].dizzy + hit[side])
		round.fell[side] = fighters[side].dizzy >= d.full
	end
	-- quien explota al caer marea al que tiene delante (y puede tirarlo)
	for _ = 1, 2 do
		for side = 1, 2 do
			local other = 3 - side
			if round.fell[side] and not round.fell[other] and ready(side, "boom") then
				spend(side)
				hit[other] += d.boom
				fighters[other].dizzy = math.min(d.full, fighters[other].dizzy + d.boom)
				round.fell[other] = fighters[other].dizzy >= d.full
			end
		end
	end
	for side = 1, 2 do
		if round.fell[side] then
			nextState.sides[side].at += 1
		end
	end
	local out1, out2 = DuelSim.left(nextState, 1) == 0, DuelSim.left(nextState, 2) == 0
	if out1 or out2 then
		nextState.winner = if out1 and out2 then 0 elseif out1 then 2 else 1
	end
	nextState.round += 1
	return nextState, round
end

--- Cuánto le queda a un lado sin marear, sumando todos los que siguen en pie.
function DuelSim.stamina(state: State, side: number): number
	local own = state.sides[side]
	local total = 0
	for slot = own.at, #own.team do
		total += Config.Duel.full - own.team[slot].dizzy
	end
	return total
end

--- Se acabó el tiempo: gana quien tenga menos mareo.
function DuelSim.timeUp(state: State): State
	if state.winner ~= nil then
		return state
	end
	local nextState = clone(state)
	local first, second = DuelSim.stamina(state, 1), DuelSim.stamina(state, 2)
	nextState.winner = if math.abs(first - second) < 0.01 then 0 elseif first > second then 1 else 2
	return nextState
end

return DuelSim
