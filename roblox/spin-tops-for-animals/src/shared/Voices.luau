--!strict
--[[
	Con qué voz protesta cada especie, a qué tono y de qué está hecha. Puro: la vista monta
	los nombres de sonido (`voice_<familia>` al recibir, `faint_<familia>` al caer y
	`Voices.HIT[material]` para el golpe). Una especie nueva sin apuntar aquí hace fallar la
	prueba.
]]

local Species = require(script.Parent.Species)

export type Material = "flesh" | "shell" | "jelly" | "metal"
export type Voice = { family: string, pitch: number, material: Material }

local Voices = {}

local FAMILIES: { [string]: { string } } = {
	pio = { "chick", "gecko", "queen_bee", "dragonfly" },
	graznido = {
		"seagull",
		"flamingo",
		"parrot",
		"banana_duck",
		"penguin",
		"duck",
		"owl",
		"goggle_vulture",
		"toucan",
		"phoenix",
	},
	chillido = { "bunny", "squirrel", "raccoon", "monkey", "meerkat", "beaver", "moon_bunny", "bat" },
	maullido = { "taco_cat", "donut_cat" },
	ladrido = { "fox", "fennec", "seal", "fire_fox", "astro_dog" },
	mugido = { "cow", "disco_cow", "camel", "choco_moose" },
	oink = { "piggy", "capybara", "king_capybara" },
	relincho = { "zebra", "giraffe", "cotton_sheep", "cosmic_unicorn" },
	rugido = { "bear", "tiger", "lion", "polar_bear", "crocodile", "baby_dragon", "snow_dragon" },
	croar = { "frog", "turtle", "lava_turtle" },
	trompeta = { "mammoth", "space_whale", "star_whale" },
	robot = { "robo_rex", "glitch_goose", "drone" },
	burbuja = {
		"crab",
		"scorpion",
		"gummy_bear",
		"magma_slug",
		"alien_blob",
		"void_axolotl",
		"flying_fish",
		"gummy_fairy",
	},
	espectro = { "shadow_cat", "galaxy_cat" },
}

--- Lo que no sea carne
local MATERIALS: { [string]: Material } = {
	turtle = "shell",
	lava_turtle = "shell",
	crab = "shell",
	scorpion = "shell",
	crocodile = "shell",
	frog = "jelly",
	gummy_bear = "jelly",
	magma_slug = "jelly",
	alien_blob = "jelly",
	void_axolotl = "jelly",
	gummy_fairy = "jelly",
	robo_rex = "metal",
	drone = "metal",
	glitch_goose = "metal",
}

--- El sonido de golpe de cada material
Voices.HIT = { flesh = "hit", shell = "hit_shell", jelly = "hit_jelly", metal = "hit_metal" } :: { [Material]: string }

--- Por tamaño del ejemplar (índice en Species.SIZES): los grandes, más graves
local SIZE_PITCH = { 1, 0.85, 0.72, 0.6 }

local familyOf: { [string]: string } = {}
local names: { string } = {}
for family, ids in FAMILIES do
	table.insert(names, family)
	for _, id in ids do
		familyOf[id] = family
	end
end
table.sort(names)
--- Todas las familias, en orden
Voices.FAMILIES = names

--- La especie apuntada en la tabla, o nil.
function Voices.familyOf(id: string): string?
	return familyOf[id]
end

--- `size` es el de Types.Animal (1…4). Lo desconocido suena como un animalillo normal.
function Voices.of(speciesIndex: number, size: number?): Voice
	local species = Species.list[speciesIndex]
	local id = if species then species.id else ""
	-- el dibujo grande (ballena) también baja un poco el tono, y el pequeño lo sube
	local drawn = if species then species.look.size or 1 else 1
	return {
		family = familyOf[id] or "chillido",
		pitch = math.clamp((SIZE_PITCH[size or 1] or 1) * drawn ^ -0.35, 0.55, 1.2),
		material = MATERIALS[id] or "flesh",
	}
end

return Voices
