--!strict
--[[ Tipos que cruzan la frontera cliente/servidor. ]]

--- Una puerta puesta en la pista: tipo y nivel.
export type Gate = { k: string, l: number }

--- Un coche: modelo, tamaño y acabado.
export type Car = { c: string, z: number, m: number }

--- Un coche del desfile. Su posición sale de `born`: no viaja por la red.
export type Offer = {
	id: number,
	--- índice en Cars.list
	car: number,
	size: number,
	mutation: number,
	price: number,
	born: number,
}

--- Avance de una pista: d = d0 + (ahora − t0) · rate.
export type Run = { d0: number, t0: number, rate: number }

export type RoomEvent = { id: string, startsAt: number, endsAt: number }

--- Registro de jugador (lo que se guarda)
export type Profile = {
	version: number,
	cash: number,
	gems: number,
	engine: number,
	speed: number,
	cars: number,
	garage: { Car },
	gates: { Gate },
	layout: number,
	index: { [string]: { [string]: boolean } },
	indexRarities: { [string]: boolean },
	perks: { cash: number, turbo: number, sale: number, offline: number },
	rebirths: number,
	nyxWins: number,
	best: number,
	auto: boolean,
	step: number,
	stats: { [string]: number },
	lastSeen: number,
}

return nil
