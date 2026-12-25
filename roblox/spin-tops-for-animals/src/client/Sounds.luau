--!strict
--[[
	Todos los sonidos del juego (sólo datos; los reproduce Kit/Sfx). Cada nombre tiene su tramo
	propio en el atlas (herramientas/sonido.py; las variantes son `nombre_1`, `_2`…) y, mientras
	no esté subido, esta RESERVA hecha con los archivos que trae Roblox: capas, tonos, ritmos y
	filtros para que nueve archivos suenen a muchas cosas. Lo que tiene nota va sin variación al
	azar. Las canciones están en Shared/Music.
]]

local Sfx = require(script.Parent.Kit.Sfx)

type Def = Sfx.Def

local S = "rbxasset://sounds/"
local BLIP = S .. "volume_slider.ogg"
local OUCH = S .. "ouch.ogg"
local JUMP = S .. "action_jump.mp3"
local LAND = S .. "action_jump_land.mp3"
local UP = S .. "action_get_up.mp3"
local FALL = S .. "action_falling.ogg"
local SWIM = S .. "action_swim.mp3"
local SPLASH = S .. "impact_water.mp3"
local BOOM = S .. "impact_explosion_03.mp3"

--- Filtros fijos por los que pasa la reserva
local DESKS: { [string]: Sfx.Mixer } = {
	nasal = { EqualizerSoundEffect = { LowGain = -30, MidGain = 6, HighGain = -10 } },
	grave = { EqualizerSoundEffect = { LowGain = 6, MidGain = -4, HighGain = -30 } },
	fino = { EqualizerSoundEffect = { LowGain = -40, MidGain = -4, HighGain = 4 } },
	ronco = { DistortionSoundEffect = { Level = 0.65 }, EqualizerSoundEffect = { HighGain = -10 } },
	robot = { FlangeSoundEffect = { Depth = 0.9, Mix = 0.8, Rate = 9 }, DistortionSoundEffect = { Level = 0.45 } },
	temblor = { TremoloSoundEffect = { Depth = 0.9, Duty = 0.5, Frequency = 13 } },
	coro = { ChorusSoundEffect = { Depth = 0.7, Mix = 0.8, Rate = 5 } },
	agua = {
		ChorusSoundEffect = { Depth = 1, Mix = 0.7, Rate = 14 },
		EqualizerSoundEffect = { LowGain = 3, HighGain = -20 },
	},
	fantasma = {
		EchoSoundEffect = { Delay = 0.14, Feedback = 0.4, DryLevel = 0, WetLevel = -7 },
		ReverbSoundEffect = { DecayTime = 2.2, DryLevel = 0, WetLevel = -6 },
	},
}

--- Un archivo: tono, volumen, segundos de espera, de duración y filtro.
local function c(file: string, pitch: number, volume: number, delay: number?, length: number?, effect: string?): Def
	return {
		builtin = file,
		pitch = pitch,
		volume = volume,
		delay = delay,
		length = length,
		effect = effect,
		spread = 0.025,
	}
end

--- Varias cosas a la vez (cada una con su espera).
local function mix(...: Def): Def
	return { layers = { ... } }
end

--- El mismo archivo en fila, un tono cada `step` segundos: el ritmo es lo que más distingue.
local function row(
	file: string,
	volume: number,
	step: number,
	tones: { number },
	effect: string?,
	at: number?,
	length: number?
): Def
	local layers: { Def } = {}
	for i, tone in tones do
		table.insert(layers, c(file, tone, volume, (at or 0) + (i - 1) * step, length, effect))
	end
	return { layers = layers }
end

local function any(...: Def): Def
	return { variants = { ... } }
end

local function big(seconds: number, def: Def): Def
	def.duck = seconds
	return def
end

local function plain(file: string, volume: number, pitch: number, spread: number?): Def
	return { builtin = file, volume = volume, pitch = pitch, spread = spread }
end

local list: { [string]: Def } = {
	click = plain(BLIP, 0.4, 1.6, 0),
	deny = plain(OUCH, 0.25, 0.7),
	open = plain(JUMP, 0.3, 1.5, 0),
	reward = plain(UP, 0.7, 1.4, 0),
	upgrade = plain(JUMP, 0.5, 1.2, 0),
	launch = plain(JUMP, 0.7, 0.8, 0),
	charge = plain(BLIP, 0.35, 1, 0),
	perfect = plain(UP, 0.7, 1.7, 0),
	zap = plain(BLIP, 0.4, 2.4),
	revive = plain(UP, 0.7, 1, 0),
	fall = plain(FALL, 0.2, 1.6),
	cash = plain(BLIP, 0.3, 2, 0.1),
	reveal = plain(UP, 0.6, 1.3, 0),
	jackpot = big(1.2, plain(SPLASH, 0.6, 1, 0)),
	target = plain(BLIP, 0.4, 1.3, 0),
	equip = plain(LAND, 0.5, 1.3),
	mutate = plain(SPLASH, 0.3, 1.5, 0),
	weather = plain(SWIM, 0.3, 0.8),
	thunder = plain(BOOM, 0.5, 0.5),
	nyx = plain(BOOM, 0.6, 0.6, 0),
	read = plain(FALL, 0.3, 1.2, 0),
	rage = plain(BOOM, 0.7, 0.7),

	-- golpes, según lo que se toca (el tono sube con la racha)
	hit = any(
		c(LAND, 1, 0.55),
		mix(c(LAND, 1.3, 0.45), c(BLIP, 1.2, 0.4)),
		mix(c(LAND, 0.82, 0.55), c(BLIP, 2.2, 0.3)),
		mix(c(LAND, 1.15, 0.45), c(JUMP, 2.1, 0.25, 0, 0.07)),
		mix(c(SPLASH, 2.7, 0.2, 0, 0.07), c(LAND, 1.45, 0.45)),
		mix(c(BOOM, 2.6, 0.12, 0, 0.08), c(LAND, 0.92, 0.5))
	),
	hit_shell = any(
		mix(c(BLIP, 0.75, 0.65), c(LAND, 1.9, 0.4)),
		mix(c(BLIP, 0.6, 0.6), c(BLIP, 0.95, 0.5, 0.04), c(LAND, 1.6, 0.35)),
		mix(c(BLIP, 0.9, 0.6), c(LAND, 2.3, 0.45))
	),
	hit_jelly = any(
		mix(c(SPLASH, 2.2, 0.3, 0, 0.12, "agua"), c(JUMP, 1.7, 0.35, 0.01, 0.14, "temblor")),
		mix(c(SPLASH, 1.7, 0.3, 0, 0.14, "agua"), row(BLIP, 0.45, 0.05, { 0.7, 1.05 })),
		mix(c(JUMP, 1.35, 0.45, 0, 0.18, "temblor"), c(SPLASH, 3, 0.25, 0, 0.08))
	),
	hit_metal = any(
		mix(c(BLIP, 2.4, 0.5, 0, nil, "robot"), c(BLIP, 3.6, 0.35, 0.012, nil, "coro"), c(LAND, 1.9, 0.35)),
		mix(c(BLIP, 1.9, 0.55, 0, nil, "robot"), c(BLIP, 2.85, 0.35, 0.02, nil, "coro")),
		mix(row(BLIP, 0.45, 0.03, { 3, 2 }, "robot"), c(LAND, 1.4, 0.35))
	),
	crit = any(
		mix(c(BOOM, 1.8, 0.3, 0, 0.25), c(LAND, 0.75, 0.6), c(BLIP, 3, 0.35, 0.03)),
		mix(c(BOOM, 2.2, 0.3, 0, 0.2), c(LAND, 0.65, 0.6), row(BLIP, 0.35, 0.05, { 2.5, 3.4 })),
		mix(c(BOOM, 1.5, 0.3, 0, 0.3), c(LAND, 0.9, 0.55), c(BLIP, 2, 0.4, 0, nil, "coro"))
	),
	smash = big(
		0.4,
		any(
			mix(c(BOOM, 1.2, 0.6, 0, 0.6), c(LAND, 0.55, 0.8), row(BLIP, 0.4, 0.04, { 1.8, 1.4, 1 }, "coro")),
			mix(c(BOOM, 1, 0.6, 0, 0.6), c(LAND, 0.45, 0.8), c(OUCH, 0.4, 0.3, 0, 0.12, "ronco"))
		)
	),
	crack = mix(
		c(BOOM, 2.8, 0.35, 0, 0.1),
		c(LAND, 2.2, 0.7),
		row(BLIP, 0.5, 0.028, { 3, 2.3, 3.5, 1.9, 2.7, 1.5 }, "fino", 0.02)
	),
	miss = any(
		mix(c(JUMP, 2.2, 0.3, 0, 0.2, "fino"), row(BLIP, 0.25, 0.04, { 1.4, 1.8, 2.3, 2.9 }, "coro")),
		mix(c(FALL, 3, 0.2, 0, 0.22, "fino"), row(BLIP, 0.25, 0.05, { 2.6, 2, 1.5 }, "coro"))
	),
	bumper = any(
		mix(c(JUMP, 1.1, 0.55, 0, 0.3, "temblor"), c(BLIP, 1, 0.5), c(BLIP, 1.5, 0.4, 0.05)),
		mix(c(JUMP, 1.35, 0.55, 0, 0.3, "temblor"), c(BLIP, 1.19, 0.5), c(BLIP, 1.78, 0.4, 0.05))
	),
	["break"] = big(0.4, mix(c(BOOM, 1, 0.7), c(LAND, 0.45, 0.6), c(LAND, 0.7, 0.35, 0.12))),
	wall = any(
		c(LAND, 0.6, 0.6),
		mix(c(LAND, 0.5, 0.6), c(BOOM, 2.5, 0.12, 0, 0.08)),
		mix(c(LAND, 0.75, 0.55), c(BLIP, 0.5, 0.4))
	),
	knock = any(
		mix(c(LAND, 0.8, 0.6), c(JUMP, 1.6, 0.25, 0.03, 0.2)),
		mix(c(LAND, 0.7, 0.6), row(BLIP, 0.22, 0.07, { 1.6, 2.4 }, "coro", 0.08)),
		mix(c(LAND, 0.9, 0.6), c(JUMP, 2, 0.25, 0.02, 0.15), c(BLIP, 2, 0.2, 0.14))
	),
	boom = big(
		0.6,
		any(
			mix(c(BOOM, 1, 0.75), c(LAND, 0.5, 0.6)),
			mix(c(BOOM, 1.3, 0.7), c(LAND, 0.4, 0.6), c(BOOM, 0.8, 0.3, 0.08, nil, "grave"))
		)
	),
	roll = big(
		0.8,
		mix(
			row(LAND, 0.55, 0.11, { 0.55, 0.6, 0.55, 0.65, 0.6, 0.7, 0.65, 0.75 }),
			c(BOOM, 0.7, 0.35, 0.85, 0.5, "grave")
		)
	),

	-- recargas
	pickup_battery = mix(row(BLIP, 0.5, 0.05, { 1, 1.5, 2, 3 }), c(UP, 2, 0.3, 0.1, 0.3)),
	pickup_giant = big(0.5, mix(c(UP, 0.7, 0.7), c(JUMP, 0.55, 0.5, 0.1), c(BOOM, 0.9, 0.35, 0.3, 0.4, "grave"))),
	pickup_bomb = mix(c(LAND, 0.8, 0.6), row(BLIP, 0.4, 0.09, { 1.8, 1.8, 2.1, 2.4 }, "ronco", 0.08)),
	pickup_coins = mix(row(BLIP, 0.4, 0.045, { 2.6, 3.1, 2.8, 3.4, 3, 3.7 }), c(LAND, 1.8, 0.25)),
	pickup_clones = row(JUMP, 0.35, 0.09, { 2, 2, 2, 2, 2 }, "coro", 0, 0.08),
	dash_ready = row(BLIP, 0.45, 0.07, { 1.5, 2.25 }),
	dash = any(
		mix(c(JUMP, 0.9, 0.6), c(FALL, 2.6, 0.3, 0, 0.3), c(LAND, 0.7, 0.4)),
		mix(c(JUMP, 1.1, 0.6), c(FALL, 3.1, 0.3, 0, 0.28), c(SWIM, 2.2, 0.15, 0, 0.2))
	),
	combo_up = row(BLIP, 0.45, 0.045, { 1, 1.26, 1.5 }, "coro"),
	combo_end = mix(row(BLIP, 0.4, 0.06, { 3, 2.5, 2, 1.5 }, "coro"), c(UP, 1.5, 0.5, 0.25)),

	-- rondas (cartas y jefe) y momentos de zona
	card_show = mix(row(JUMP, 0.25, 0.09, { 2.4, 2.6, 2.8 }, "fino", 0, 0.08), row(BLIP, 0.35, 0.09, { 1, 1.26, 1.5 })),
	card_pick = mix(c(LAND, 1.4, 0.6), row(BLIP, 0.45, 0.06, { 1.5, 2.25 }, "coro"), c(UP, 1.6, 0.3, 0.05, 0.3)),
	round_start = big(0.6, mix(row(BOOM, 0.3, 0.14, { 1.6, 1.6, 1.3 }, "grave", 0, 0.12), c(UP, 1.2, 0.6, 0.3))),
	boss_in = big(
		1.5,
		mix(c(BOOM, 0.55, 0.8), c(BOOM, 0.45, 0.8, 0.45), c(OUCH, 0.4, 0.5, 0.5, 0.7, "ronco"), c(LAND, 0.4, 0.6))
	),
	boss_hit = big(
		0.2,
		any(
			mix(c(LAND, 0.55, 0.7), c(BOOM, 1.6, 0.25, 0, 0.15)),
			mix(c(LAND, 0.45, 0.7), c(BLIP, 0.6, 0.5, 0, nil, "ronco")),
			mix(c(LAND, 0.65, 0.7), c(OUCH, 0.5, 0.25, 0, 0.1, "grave"))
		)
	),
	boss_weak = big(0.4, mix(c(BOOM, 1.4, 0.55, 0, 0.45), c(LAND, 0.6, 0.7), row(BLIP, 0.45, 0.05, { 2, 2.83, 4 }))),
	boss_down = big(
		2,
		mix(
			row(BLIP, 0.35, 0.06, { 3, 2.6, 2.2, 1.9, 1.6, 1.35, 1.1, 0.9 }, "coro"),
			c(BOOM, 0.8, 0.8, 0.5),
			c(LAND, 0.4, 0.7, 0.5),
			c(UP, 1.1, 0.7, 0.9)
		)
	),
	boss_escape = big(
		1,
		mix(
			c(OUCH, 0.8, 0.45, 0, 0.2, "coro"),
			c(OUCH, 0.72, 0.45, 0.28, 0.2, "coro"),
			c(OUCH, 0.6, 0.45, 0.56, 0.6, "coro")
		)
	),
	chest_open = big(
		0.8,
		mix(c(LAND, 0.8, 0.6), c(UP, 1.4, 0.6, 0.15), row(BLIP, 0.4, 0.07, { 2, 2.52, 3, 4 }, "coro", 0.3))
	),
	stampede = big(
		1.5,
		mix(
			row(LAND, 0.5, 0.11, { 0.9, 0.7, 1.1, 0.8, 1, 0.65, 1.2, 0.75, 0.95, 0.7, 1.05, 0.8 }),
			row(LAND, 0.35, 0.13, { 1.3, 1.5, 1.2, 1.6, 1.35, 1.45, 1.25, 1.55 }, nil, 0.05),
			c(BOOM, 0.5, 0.25, 0, 1.3, "grave")
		)
	),
	runaway = mix(
		row(BLIP, 0.4, 0.055, { 2, 2.6, 2, 2.6, 2.1, 2.7, 2.2, 2.8, 2.3, 2.9 }),
		c(FALL, 3, 0.25, 0.2, 0.45, "fino")
	),
}
list.hit_flesh = list.hit

--- `voice_<familia>` al recibir y `faint_<familia>` al caer (familias de Shared/Voices). Cada
--- grupo corta al anterior del suyo con `Sfx.voice`: un quejido no calla una caída.
local function animal(family: string, hurtA: Def, hurtB: Def, faintA: Def, faintB: Def)
	list[`voice_{family}`] = { group = "quejido", variants = { hurtA, hurtB } }
	list[`faint_{family}`] = { group = "caida", variants = { faintA, faintB } }
end

animal(
	"pio",
	row(BLIP, 0.5, 0.07, { 2.7, 3.2 }),
	row(BLIP, 0.45, 0.06, { 3.1, 2.5, 3.5 }),
	mix(row(BLIP, 0.55, 0.09, { 3.3, 2.9, 2.5, 2 }), c(BLIP, 1.5, 0.5, 0.42), c(JUMP, 2.6, 0.3, 0, 0.1, "fino")),
	mix(row(BLIP, 0.5, 0.14, { 3, 3, 2.2 }), c(BLIP, 3.8, 0.3, 0.5))
)
animal(
	"graznido",
	c(OUCH, 1.75, 0.45, 0, 0.13, "nasal"),
	mix(c(OUCH, 1.6, 0.4, 0, 0.08, "nasal"), c(OUCH, 1.95, 0.45, 0.11, 0.1, "nasal")),
	mix(row(OUCH, 0.45, 0.13, { 1.8, 1.65, 1.5 }, "nasal", 0, 0.09), c(OUCH, 1.25, 0.5, 0.42, 0.35, "nasal")),
	mix(
		c(OUCH, 2.1, 0.45, 0, 0.12, "nasal"),
		c(OUCH, 1.1, 0.45, 0.14, 0.5, "nasal"),
		c(SWIM, 2.6, 0.2, 0.4, 0.25, "fino")
	)
)
animal(
	"chillido",
	mix(c(JUMP, 2.6, 0.45, 0, 0.14, "fino"), c(BLIP, 3.6, 0.35, 0.03)),
	mix(c(JUMP, 3, 0.4, 0, 0.08, "fino"), c(JUMP, 2.2, 0.45, 0.09, 0.12, "fino")),
	mix(row(JUMP, 0.45, 0.13, { 2.8, 2.3, 1.7 }, "fino", 0, 0.12), c(UP, 2.8, 0.25, 0.45, 0.2, "fino")),
	mix(row(BLIP, 0.4, 0.06, { 4, 3.4 }), c(JUMP, 1.9, 0.5, 0.14, 0.4, "temblor"))
)
animal(
	"maullido",
	mix(row(BLIP, 0.4, 0.043, { 1.35, 1.7, 1.9, 1.65, 1.4 }, "coro"), c(UP, 2.2, 0.2, 0.02, 0.18, "nasal")),
	mix(c(UP, 1.9, 0.45, 0, 0.22, "temblor"), row(BLIP, 0.4, 0.09, { 1.5, 2 }, "coro")),
	mix(row(BLIP, 0.45, 0.09, { 2.1, 1.9, 1.7, 1.5, 1.32, 1.15 }, "coro"), c(UP, 1.2, 0.25, 0, 0.5, "nasal")),
	mix(c(SWIM, 3, 0.3, 0, 0.18, "fino"), c(OUCH, 1.45, 0.35, 0.2, 0.14, "coro"), c(OUCH, 1.2, 0.35, 0.42, 0.3, "coro"))
)
animal(
	"ladrido",
	mix(c(OUCH, 1.15, 0.45, 0, 0.1, "ronco"), c(LAND, 1.7, 0.45)),
	mix(row(OUCH, 0.45, 0.12, { 1.35, 1.25 }, "ronco", 0, 0.08), row(LAND, 0.4, 0.12, { 1.9, 1.7 })),
	mix(
		c(OUCH, 1.9, 0.35, 0, 0.09, "nasal"),
		c(OUCH, 1.7, 0.35, 0.2, 0.09, "nasal"),
		c(OUCH, 1.45, 0.3, 0.42, 0.16, "nasal")
	),
	mix(c(OUCH, 1.2, 0.45, 0, 0.1, "ronco"), row(BLIP, 0.4, 0.1, { 1, 1.3, 1.25, 1, 0.8 }, "coro", 0.12))
)
animal(
	"mugido",
	mix(c(OUCH, 0.55, 0.7, 0, 0.45, "grave"), c(LAND, 0.6, 0.3)),
	mix(c(OUCH, 0.72, 0.6, 0, 0.15, "grave"), c(OUCH, 0.62, 0.7, 0.17, 0.35, "grave")),
	mix(c(OUCH, 0.5, 0.7, 0, 0.9, "grave"), c(OUCH, 0.42, 0.5, 0.18, 0.8, "temblor"), c(LAND, 0.5, 0.6, 0.9)),
	mix(
		row(OUCH, 0.6, 0.23, { 0.65, 0.58 }, "grave", 0, 0.18),
		c(OUCH, 0.45, 0.7, 0.46, 0.6, "grave"),
		c(BOOM, 0.6, 0.2, 0.46, 0.4, "grave")
	)
)
animal(
	"oink",
	mix(
		c(LAND, 1.5, 0.5, 0, nil, "nasal"),
		c(OUCH, 0.85, 0.5, 0.01, 0.09, "nasal"),
		c(OUCH, 1.3, 0.4, 0.1, 0.07, "nasal")
	),
	mix(
		c(OUCH, 0.8, 0.5, 0, 0.07, "ronco"),
		c(OUCH, 1.15, 0.5, 0.11, 0.09, "nasal"),
		row(LAND, 0.45, 0.11, { 1.2, 1.7 })
	),
	mix(row(BLIP, 0.45, 0.065, { 1.6, 2, 2.4, 2.2, 1.8, 1.3 }, "nasal"), c(OUCH, 0.75, 0.45, 0.45, 0.15, "ronco")),
	mix(row(OUCH, 0.45, 0.19, { 1.2, 1, 0.75 }, "nasal", 0, 0.1), row(LAND, 0.4, 0.19, { 1.6, 1.4, 1.1 }))
)
animal(
	"relincho",
	c(OUCH, 1.05, 0.5, 0, 0.32, "temblor"),
	row(BLIP, 0.4, 0.045, { 2.1, 1.75, 2.1, 1.75, 2, 1.6 }, "coro"),
	mix(row(BLIP, 0.45, 0.05, { 2.3, 1.9, 2.1, 1.7, 1.9, 1.5, 1.7, 1.3, 1.5, 1.1 }, "coro"), c(LAND, 1.3, 0.3, 0.55)),
	mix(c(OUCH, 1, 0.5, 0, 0.7, "temblor"), c(OUCH, 0.8, 0.4, 0.35, 0.5, "temblor"), c(BLIP, 2.4, 0.3, 0.85))
)
animal(
	"rugido",
	mix(c(BOOM, 1.5, 0.35, 0, 0.3, "ronco"), c(OUCH, 0.5, 0.55, 0, 0.3, "ronco")),
	mix(c(BOOM, 1.15, 0.35, 0, 0.35, "ronco"), c(OUCH, 0.65, 0.5, 0.08, 0.3, "ronco"), c(LAND, 0.7, 0.3)),
	mix(
		c(BOOM, 0.9, 0.4, 0, 0.5, "ronco"),
		c(OUCH, 0.45, 0.6, 0, 0.6, "ronco"),
		row(BLIP, 0.3, 0.05, { 2.2, 2.7, 2.4 }, "coro", 0.7)
	),
	mix(
		c(BOOM, 0.7, 0.4, 0, 0.6, "ronco"),
		c(OUCH, 0.55, 0.5, 0.05, 0.3, "ronco"),
		c(OUCH, 0.4, 0.55, 0.35, 0.6, "grave"),
		c(LAND, 0.45, 0.6, 0.9)
	)
)
animal(
	"croar",
	mix(row(BLIP, 0.6, 0.03, { 0.55, 0.55, 0.55 }), row(BLIP, 0.6, 0.03, { 0.8, 1 }, nil, 0.15)),
	row(BLIP, 0.6, 0.028, { 0.68, 0.65, 0.62, 0.59, 0.56, 0.53, 0.5 }),
	mix(
		row(BLIP, 0.6, 0.03, { 0.75, 0.75, 0.75, 0.75 }),
		row(BLIP, 0.6, 0.042, { 0.6, 0.6, 0.6, 0.6 }, nil, 0.22),
		row(BLIP, 0.6, 0.06, { 0.48, 0.45, 0.42 }, nil, 0.5),
		c(SPLASH, 1.8, 0.25, 0.75, 0.15, "agua")
	),
	mix(row(BLIP, 0.6, 0.055, { 0.5, 0.55, 0.6, 0.66, 0.72, 0.65, 0.55, 0.45, 0.38 }, "coro"), c(LAND, 0.9, 0.5, 0.55))
)
animal(
	"trompeta",
	mix(
		c(OUCH, 1.2, 0.5, 0, 0.1, "ronco"),
		c(OUCH, 1.55, 0.55, 0.07, 0.25, "ronco"),
		c(BLIP, 1.5, 0.25, 0.07, nil, "coro")
	),
	mix(
		c(OUCH, 1.4, 0.5, 0, 0.09, "ronco"),
		c(OUCH, 1.1, 0.45, 0.1, 0.07, "ronco"),
		c(OUCH, 1.7, 0.55, 0.2, 0.2, "ronco")
	),
	mix(
		c(OUCH, 0.95, 0.5, 0, 0.2, "ronco"),
		c(OUCH, 0.9, 0.5, 0.28, 0.2, "ronco"),
		c(OUCH, 0.8, 0.55, 0.56, 0.55, "coro")
	),
	mix(
		c(OUCH, 1.6, 0.5, 0, 0.2, "ronco"),
		c(OUCH, 1.1, 0.5, 0.16, 0.25, "ronco"),
		c(OUCH, 0.7, 0.5, 0.38, 0.5, "ronco"),
		c(LAND, 0.55, 0.6, 0.85)
	)
)
animal(
	"robot",
	row(BLIP, 0.45, 0.06, { 1, 2, 1.5 }, "robot"),
	row(BLIP, 0.45, 0.05, { 3, 1, 3, 0.75 }, "robot"),
	mix(
		row(BLIP, 0.45, 0.085, { 2.5, 2, 1.6, 1.26, 1, 0.8, 0.6, 0.45 }, "robot"),
		c(LAND, 1.8, 0.4, 0.75, nil, "robot")
	),
	mix(
		row(BLIP, 0.45, 0.13, { 2, 2, 2 }, "robot"),
		c(FALL, 2.5, 0.3, 0.4, 0.3, "robot"),
		c(BLIP, 0.5, 0.45, 0.75, nil, "robot")
	)
)
animal(
	"burbuja",
	mix(c(SPLASH, 2.6, 0.3, 0, 0.1, "agua"), row(BLIP, 0.4, 0.05, { 1.1, 1.7, 1.3, 2.1 }, "agua")),
	mix(c(SPLASH, 1.9, 0.35, 0, 0.16, "agua"), row(BLIP, 0.45, 0.07, { 0.8, 1.4 }, "agua")),
	mix(
		row(BLIP, 0.45, 0.07, { 2, 1.7, 1.9, 1.45, 1.6, 1.2, 1.3, 0.9 }, "agua"),
		c(SPLASH, 1.4, 0.35, 0.55, 0.35, "agua")
	),
	mix(
		c(SWIM, 1.8, 0.4, 0, 0.45, "agua"),
		c(SPLASH, 2.8, 0.3, 0.5, 0.1),
		row(BLIP, 0.45, 0.05, { 1, 2.2 }, "agua", 0.55)
	)
)
animal(
	"espectro",
	mix(c(FALL, 2.6, 0.3, 0, 0.2, "fantasma"), row(BLIP, 0.35, 0.1, { 0.9, 1.35 }, "fantasma")),
	mix(row(BLIP, 0.35, 0.14, { 1.5, 1.1 }, "fantasma"), c(FALL, 2, 0.25, 0.05, 0.2, "fantasma")),
	mix(c(FALL, 2.2, 0.35, 0, 0.6, "fantasma"), row(BLIP, 0.3, 0.12, { 0.8, 1, 1.2, 1.5, 1.8 }, "fantasma")),
	mix(c(SWIM, 0.6, 0.3, 0, 0.7, "fantasma"), row(BLIP, 0.3, 0.13, { 1.8, 1.4, 1.1, 0.85, 0.65 }, "fantasma"))
)

--- el presentador: sólo existe grabado (atlas propio)
for _, what in { "combo", "multikill", "flawless", "highscore", "levelup", "powerup" } do
	list[`announce_{what}`] = {}
end

--- lo que va por debajo en la mezcla del atlas y de la biblioteca (los demás, a 1)
for name, volume in
	{
		click = 0.45,
		open = 0.6,
		deny = 0.6,
		cash = 0.55,
		miss = 0.5,
		roll = 0.5,
		weather = 0.4,
		read = 0.6,
		target = 0.6,
		charge = 0.5,
		zap = 0.6,
		equip = 0.7,
		crack = 0.6,
		dash_ready = 0.6,
		combo_up = 0.7,
		bumper = 0.8,
	} :: { [string]: number }
do
	list[name].mix = volume
end

list.cash.rise = true
list.jackpot.announce = "highscore"
list["break"].announce = "levelup"
list.boss_down.announce = "flawless"
list.stampede.announce = "multikill"
for name, def in list do
	if string.match(name, "^voice_") or string.match(name, "^faint_") then
		def.mix = 0.8
	end
end

return { list = list, desks = DESKS }
