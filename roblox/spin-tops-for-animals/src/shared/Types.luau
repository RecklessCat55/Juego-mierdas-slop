--!strict
--[[ Tipos que cruzan la frontera cliente/servidor. ]]

--- Un animal suelto en el campo. Su posición NO viaja por la red: sale de
--- (seed, tiempo) con la misma fórmula en ambos lados (Util/Herding).
export type Animal = {
	id: number,
	zone: number,
	--- índice en Species.list
	species: number,
	size: number,
	mutation: number,
	seed: number,
	hp: number,
	maxHp: number,
}

--- Un animal ya mareado, en el corral.
export type Pet = { s: string, z: number, m: number }

--- Lo que define una tirada: sale de mejoras, peonza, renaceres y potenciadores.
export type RunStats = {
	power: number,
	spin: number,
	magnet: number,
	speed: number,
	hitCost: number,
	--- golpes extra gratis de media por golpe
	multi: number,
	crit: number,
	critMult: number,
	--- multiplicador del primer golpe a cada animal
	opener: number,
	wall: number,
	--- fracción de daño que salta a otros animales al vencer uno
	chain: number,
	--- fracción de daño a los que estén cerca en cada golpe
	splash: number,
	--- fracción del giro que recupera una vez al caer
	revive: number,
}

export type RunEvent = {
	--- segundos desde el lanzamiento
	t: number,
	kind: number,
	--- animal (o zona, en golpes de muro)
	id: number,
	x: number,
	z: number,
	--- daño, o combo en los KO
	value: number,
}

export type Weather = { id: string, startsAt: number, endsAt: number }

--- Registro de jugador (lo que se guarda)
export type Profile = {
	version: number,
	cash: number,
	gems: number,
	power: number,
	spin: number,
	magnet: number,
	pen: number,
	top: string,
	tops: { [string]: boolean },
	pets: { Pet },
	zone: number,
	wall: number,
	start: number,
	index: { [string]: { [string]: boolean } },
	indexZones: { [string]: boolean },
	perks: { cash: number, power: number, bounty: number, offline: number },
	rebirths: number,
	nyxWins: number,
	auto: boolean,
	step: number,
	stats: { [string]: number },
	lastSeen: number,
}

return nil
