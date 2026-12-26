--!strict
--[[
	Lo que hace único a cada animal especial (docs/ESPECIALES.md), en datos y cuentas
	puras: quién se ve con todo, quién lleva aura, anillos, alas y cinta, cómo corre la
	ola del arcoíris y cada cuánto puede sonar o parpadear algo. Lo pinta Controllers/Specials; el cuerpo de cada mutación
	lo describe Art/AnimalArt.
]]

local Species = require(script.Parent.Parent.Species)

local Aura = {}

--- animales con efecto completo a la vez (los más cercanos) y luces de verdad
Aura.FULL = 12
Aura.LIGHTS = 4
--- el color cambia 10 veces por segundo, no en cada fotograma
Aura.STEP = 0.1
--- segundos que tarda el arcoíris en dar la vuelta; con «menos movimiento», muy despacio
Aura.WAVE = 4
Aura.CALM_WAVE = 30
--- cuánto arcoíris cabe a la vez de la cabeza a la cola (1 = la vuelta entera)
Aura.SPREAD = 0.85
--- medio ciclo de lo que parpadea: nunca más de 3 destellos por segundo
Aura.BLINK = 0.4
--- rayos entre orejas y cola: cada cuánto y cuánto duran
Aura.BOLT_EVERY, Aura.BOLT_TIME = 0.8, 0.2
--- entre dos rayos del cielo
Aura.STRIKE_GAP = 0.5
--- segundos sin ningún sonido especial para que suene una caída, o un animal que se acerca
Aura.SOUND_GAP = 4
Aura.IDLE_GAP = 11

--- entre todos: Beam, alas (los más cercanos) y cintas
Aura.BEAMS = 60
Aura.WINGS = 4
Aura.RIBBONS = 6
--- Beam de un anillo y de un par de alas
Aura.RING_BEAMS = 2
Aura.WING_BEAMS = 6
--- partículas por segundo: 12 auras a RATE y una explosión cada BURST_GAP no pasan de PARTICLES
Aura.PARTICLES = 80
Aura.RATE = 5
Aura.BURST, Aura.BURST_GAP = 20, 1

export type Sound = { name: string, pitch: number, volume: number, echo: number? }
export type Kind = {
	--- qué suelta mientras anda y cómo es su aura
	trail: string,
	--- forma de sus alas
	wings: string,
	--- cómo cae
	fall: string,
	--- cómo se mueve
	move: string,
	--- un sonido del juego con otro tono (no hay audios nuevos); `echo`: otra vez, más agudo
	sound: Sound,
}

--- por número de mutación (el de Species.MUTATIONS)
Aura.KINDS = {} :: { [number]: Kind }

local function kind(id: string, value: Kind)
	Aura.KINDS[Species.MUTATION_INDEX[id]] = value
end

kind("Golden", {
	trail = "coins",
	wings = "feathers",
	fall = "fountain",
	move = "glint",
	sound = { name = "dash_ready", pitch = 1.6, volume = 0.6 },
})
kind("Frozen", {
	trail = "frost",
	wings = "shards",
	fall = "shatter",
	move = "breath",
	sound = { name = "crack", pitch = 1.7, volume = 0.6 },
})
kind("Shocked", {
	trail = "sparks",
	wings = "zigzag",
	fall = "strike",
	move = "jerk",
	sound = { name = "zap", pitch = 0.8, volume = 0.6 },
})
kind("Candy", {
	trail = "sprinkles",
	wings = "fairy",
	fall = "candies",
	move = "jelly",
	sound = { name = "bumper", pitch = 1.8, volume = 0.6 },
})
kind("Rainbow", {
	trail = "spectrum",
	wings = "rainbow",
	fall = "arc",
	move = "wave",
	sound = { name = "combo_up", pitch = 1, volume = 0.7, echo = 1.5 },
})
kind("Shadow", {
	trail = "smoke",
	wings = "bat",
	fall = "sink",
	move = "veil",
	sound = { name = "read", pitch = 0.5, volume = 0.7 },
})

--- el paso de los Titanes
Aura.GIANT_SOUND = { name = "wall", pitch = 0.45, volume = 0.45 } :: Sound

--- Lo que lleva encima un animal: cuanto más raro, más.
export type Wear = { aura: boolean, rings: number, wings: boolean, ribbon: boolean }

--- Si coinciden varias cosas (secreto, mutación, Titán), se queda lo mayor de cada una.
function Aura.wear(rarity: string, mutation: number, size: number): Wear
	local mutated = mutation > 1
	local secret = rarity == "Secret"
	local legendary = rarity == "Legendary"
	local titan = mutated and size == 4
	--- el volador tiene sus alas de cuerpo; con mutación, además las de luz de ésta
	local flyer = rarity == "Flyer"
	return {
		aura = mutated or legendary or secret or flyer,
		rings = if secret then 2 elseif legendary or titan then 1 else 0,
		wings = secret or titan or (flyer and mutated),
		--- la cinta (sólo al andar)
		ribbon = secret or titan or mutation == Species.MUTATION_INDEX.Rainbow,
	}
end

--- La insignia de la ficha: en las ventanas no se ven los efectos.
function Aura.badges(wear: Wear): string
	return (if wear.aura then "✨" else "")
		.. (if wear.rings > 0 then "💫" else "")
		.. (if wear.wings then "🪽" else "")
end

--- Tono del arcoíris en el instante `now` para una pieza en `u` (0 = morro, 1 = cola):
--- la ola avanza hacia la cola.
function Aura.hue(now: number, u: number, calm: boolean): number
	return (now / (if calm then Aura.CALM_WAVE else Aura.WAVE) - u * Aura.SPREAD) % 1
end

--- ¿Encendido ahora? Lo que parpadea, todos al compás. Con «menos movimiento», siempre.
function Aura.blink(now: number, calm: boolean): boolean
	return calm or math.floor(now / Aura.BLINK) % 2 == 0
end

--- ¿Salta ahora el rayo? Con «menos movimiento», se queda quieto a la vista.
function Aura.bolt(now: number, calm: boolean): boolean
	return calm or now % Aura.BOLT_EVERY < Aura.BOLT_TIME
end

--- ¿Puede sonar algo especial? `idle`: es de ambiente, no una caída.
function Aura.maySound(now: number, last: number, idle: boolean): boolean
	return now - last >= (if idle then Aura.IDLE_GAP else Aura.SOUND_GAP)
end

export type Candidate = {
	distance: number,
	--- legendario o secreto: puede llevar luz
	star: boolean,
	full: boolean,
	lit: boolean,
	--- lo que querría llevar y lo que le toca: anillos, alas y cinta
	wear: Wear?,
	loops: number?,
	winged: boolean?,
	ribboned: boolean?,
}

local function closer(a: Candidate, b: Candidate): boolean
	-- quien ya va completo (o con alas) tiene una pequeña ventaja: en el límite no se turnan
	local da = a.distance * (if a.winged then 0.85 elseif a.full then 0.92 else 1)
	local db = b.distance * (if b.winged then 0.85 elseif b.full then 0.92 else 1)
	return da < db
end

--- Reparte el efecto completo (los FULL más cercanos), las luces (LIGHTS de ellos,
--- legendarios o secretos), las alas, las cintas y los anillos sin pasar de BEAMS.
--- Reordena la lista.
function Aura.pick(list: { Candidate })
	table.sort(list, closer)
	local lights, wings, ribbons, beams = 0, 0, 0, 0
	for index, candidate in list do
		candidate.full = index <= Aura.FULL
		candidate.lit = candidate.full and candidate.star and lights < Aura.LIGHTS
		if candidate.lit then
			lights += 1
		end
		local wear = candidate.wear
		candidate.loops = 0
		candidate.winged = candidate.full and wear ~= nil and wear.wings and wings < Aura.WINGS
		if candidate.winged then
			wings += 1
			beams += Aura.WING_BEAMS
		end
		candidate.ribboned = candidate.full and wear ~= nil and wear.ribbon and ribbons < Aura.RIBBONS
		if candidate.ribboned then
			ribbons += 1
		end
	end
	-- primero un anillo a cada uno; el segundo, mientras queden Beam
	for turn = 1, 2 do
		for _, candidate in list do
			local wear = candidate.wear
			if candidate.full and wear and wear.rings >= turn and beams + Aura.RING_BEAMS <= Aura.BEAMS then
				candidate.loops = turn
				beams += Aura.RING_BEAMS
			end
		end
	end
end

return Aura
