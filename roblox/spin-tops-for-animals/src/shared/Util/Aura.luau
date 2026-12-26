--!strict
--[[
	Lo que hace único a cada animal especial (docs/ESPECIALES.md), en datos y cuentas
	puras: quién se ve con todo, cómo corre la ola del arcoíris y cada cuánto puede
	sonar o parpadear algo. Lo pinta Controllers/Specials; el cuerpo de cada mutación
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

export type Sound = { name: string, pitch: number, volume: number, echo: number? }
export type Kind = {
	--- qué suelta mientras anda
	trail: string,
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
	fall = "fountain",
	move = "glint",
	sound = { name = "dash_ready", pitch = 1.6, volume = 0.6 },
})
kind(
	"Frozen",
	{ trail = "frost", fall = "shatter", move = "breath", sound = { name = "crack", pitch = 1.7, volume = 0.6 } }
)
kind(
	"Shocked",
	{ trail = "sparks", fall = "strike", move = "jerk", sound = { name = "zap", pitch = 0.8, volume = 0.6 } }
)
kind(
	"Candy",
	{ trail = "sprinkles", fall = "candies", move = "jelly", sound = { name = "bumper", pitch = 1.8, volume = 0.6 } }
)
kind("Rainbow", {
	trail = "spectrum",
	fall = "arc",
	move = "wave",
	sound = { name = "combo_up", pitch = 1, volume = 0.7, echo = 1.5 },
})
kind("Shadow", { trail = "smoke", fall = "sink", move = "veil", sound = { name = "read", pitch = 0.5, volume = 0.7 } })

--- el paso de los Titanes
Aura.GIANT_SOUND = { name = "wall", pitch = 0.45, volume = 0.45 } :: Sound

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
}

local function closer(a: Candidate, b: Candidate): boolean
	-- quien ya va completo tiene una pequeña ventaja: en el límite no se turnan
	local da = a.distance * (if a.full then 0.92 else 1)
	local db = b.distance * (if b.full then 0.92 else 1)
	return da < db
end

--- Reparte el efecto completo (los FULL más cercanos) y las luces (LIGHTS de ellos,
--- legendarios o secretos). Reordena la lista.
function Aura.pick(list: { Candidate })
	table.sort(list, closer)
	local lights = 0
	for index, candidate in list do
		candidate.full = index <= Aura.FULL
		candidate.lit = candidate.full and candidate.star and lights < Aura.LIGHTS
		if candidate.lit then
			lights += 1
		end
	end
end

return Aura
