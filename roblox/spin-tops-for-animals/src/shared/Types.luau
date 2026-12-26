--!strict
--[[ Tipos que cruzan la frontera cliente/servidor. ]]

--- Carácter de una especie (tabla en shared/Traits).
export type Trait = "dodge" | "shell" | "bouncy" | "boom" | "heavy"

--- Una recarga en el campo (la calcula Util/Pickups; no viaja por la red).
export type Pickup = {
	--- cabe en el `id` de un suceso
	key: number,
	zone: number,
	--- 1…3; el 4 es la de monedas de más (mods.coins)
	index: number,
	--- índice en Pickups.CLASSES
	class: number,
	x: number,
	z: number,
}

--- Un champiñón fijo. `id` es el que viaja en el suceso Bumper.
export type Bumper = { id: number, zone: number, x: number, z: number }

--- Lo que las cartas de una ronda cambian en una tirada (docs/PARTIDA.md §9). Todo
--- opcional y ya resuelto según el nivel; sin nada puesto la tirada es la normal.
export type Mods = {
	--- fracción extra de empuje (0.6 = +60 %)
	push: number?,
	--- fracción extra de daño de las carambolas
	carom: number?,
	--- cada `sparkEvery` golpes, un rayo a `sparkTargets` animales cercanos
	sparkEvery: number?,
	sparkTargets: number?,
	--- todo animal que cae explota con estas veces la fuerza (14 studs)
	fuse: number?,
	--- giro que devuelve cada animal caído
	spinPerKnock: number?,
	--- daño extra de las copias en cada golpe (0.35 = una copia al 35 %)
	echo: number?,
	--- cargas de embestida de más (al salir y de tope) y fracción extra de su daño
	charges: number?,
	dashDamage: number?,
	--- fracción extra de radio y de daño de la peonza
	radius: number?,
	damage: number?,
	--- fracción extra de dinero (la paga Runs; el simulador no la usa)
	cash: number?,
	--- > 0: una recarga de monedas más en cada zona
	coins: number?,
	--- golpes de caparazón que se ignoran y fracción extra de daño al muro
	shellSkip: number?,
	wall: number?,
	--- daño extra por cada golpe dado en la tirada (tope +100 %)
	fury: number?,
	--- una resurrección más, con esta fracción del giro
	revive: number?,
	--- fracción extra de imán y studs desde los que atrae las recargas
	magnet: number?,
	pull: number?,
}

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
	--- golpes que le quedan al caparazón (nil = entero, 0 = partido); sólo `shell`
	shell: number?,
}

--- Un animal ya mareado, en el corral o en la casita. `id` lo pone siempre el servidor
--- (único en su perfil); `fav` es el corazón: sólo lo llevan los del corral. `wins` son
--- sus duelos ganados con premio (sólo si tiene alguno).
export type Pet = { s: string, z: number, m: number, id: number?, fav: boolean?, wins: number? }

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
	--- la embestida ayuda también fuera de la zona 1 (primeras tiradas)
	guide: boolean?,
	--- aún no ha cazado ningún volador: el primero le cae de un toque
	firstFlyer: boolean?,
	--- tiene el especial de su peonza, y con cuánta carga sale (0…Config.Special.combo)
	special: boolean?,
	meter: number?,
	--- puede dar el último tirón
	pull: boolean?,
	--- lanzamiento de oro: peonza más grande (la fuerza va en `launch`)
	gold: boolean?,
}

--- Un suceso de la tirada (números en RunSim.KIND). (t, x, z) es SIEMPRE dónde está
--- la peonza en ese instante: entre dos sucesos seguidos va en línea recta.
---
---   kind      id                        value
---   Move      0                         0        punto de paso o de rebote
---   Hit/Crit  animal                    daño     (en el punto de contacto)
---   Knock     animal                    combo
---   Wall      zona                      daño
---   Break     zona                      0
---   Zone      zona                      0
---   Zap       animal                    daño     salpicadura, rayo, explosión, rodada
---   Revive    0                         0
---   End       0                         0
---   Miss      animal                    0        esquiva de un salto
---   Crack     animal                    0        se parte el caparazón
---   Bumper    id de champiñón           0
---   Pickup    clave de la recarga       número de clase (Pickups.CLASSES)
---   Dash      cargas que quedan         ángulo = atan2(dx, dz)
---   Smash     animal                    daño     golpazo de la embestida
---   Boom      animal, o 0 si es bomba   radio
---   Roll      animal que rueda          ángulo = atan2(dx, dz)
---   Charge    cargas que hay ahora      0
---   Push      animal                    empujón (Herding.pack): ver Util/Herding
---   Carom     animal                    daño     se lo da el animal empujado a otro
---   Tackle    animal                    daño     ¡PLACAJE!
---   Mud       0                         1 / 0    entra o sale del barro
---   Jump      0                         segundos salta la rampa (al caer, Boom)
---   Air       animal volador            toques  embestida hacia arriba que le da
---
--- La peonza sólo avanza (±45°). Tras un Bumper, o tras golpear a un `bouncy`, el
--- tramo siguiente es un SALTO por encima (en planta lo cruza).
export type RunEvent = {
	--- segundos desde el lanzamiento (`startedAt` del remoto Run)
	t: number,
	kind: number,
	id: number,
	x: number,
	z: number,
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
	--- la casita: los que han perdido su sitio en el corral
	lodge: { Pet },
	--- último `Pet.id` repartido
	petSeq: number,
	zone: number,
	wall: number,
	start: number,
	index: { [string]: { [string]: boolean } },
	indexZones: { [string]: boolean },
	perks: { cash: number, power: number, bounty: number, offline: number },
	rebirths: number,
	nyxWins: number,
	auto: boolean,
	autoBuy: boolean,
	step: number,
	--- launches, knocks, walls, perfects, combo, distance… y de la tirada en vivo:
	--- smashes, cracks, pickups, strikes
	stats: { [string]: number },
	lastSeen: number,
}

return nil
