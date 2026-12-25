--!strict
--[[
	El carácter de cada especie (docs/PARTIDA.md §4). Como mucho un rasgo, y en cada
	zona hay al menos dos animales con rasgo. Los números están en Config.Traits.

	dodge   esquiva de un salto el primer golpe normal de cada tirada (Miss)
	shell   sus 3 primeros golpes hacen el 35 %; un golpazo lo parte y hace ×3
	bouncy  lanza la peonza el triple de lejos y le devuelve giro
	boom    al caer explota
	heavy   al caer rueda y arrolla
]]

local Species = require(script.Parent.Species)
local Types = require(script.Parent.Types)

local Traits = {}

local byId: { [string]: Types.Trait } = {
	-- 1 Pradera
	bunny = "dodge",
	cow = "heavy",
	-- 2 Bosque
	squirrel = "dodge",
	fox = "dodge",
	bear = "heavy",
	disco_cow = "boom",
	-- 3 Playa
	crab = "shell",
	seagull = "dodge",
	turtle = "shell",
	-- 4 Desierto
	gecko = "dodge",
	fennec = "dodge",
	camel = "heavy",
	scorpion = "shell",
	taco_cat = "dodge",
	-- 5 Jungla
	frog = "bouncy",
	monkey = "dodge",
	-- 6 Sabana
	meerkat = "dodge",
	lion = "heavy",
	banana_duck = "bouncy",
	-- 7 Tierra Helada
	penguin = "bouncy",
	seal = "bouncy",
	polar_bear = "heavy",
	mammoth = "heavy",
	-- 8 Pantano
	crocodile = "shell",
	capybara = "bouncy",
	king_capybara = "bouncy",
	-- 9 Caramelo
	gummy_bear = "bouncy",
	cotton_sheep = "bouncy",
	donut_cat = "boom",
	choco_moose = "heavy",
	-- 10 Volcán
	magma_slug = "boom",
	fire_fox = "dodge",
	lava_turtle = "shell",
	baby_dragon = "boom",
	robo_rex = "shell",
	-- 11 Espacio
	alien_blob = "bouncy",
	moon_bunny = "dodge",
	space_whale = "heavy",
	-- 12 Vacío
	shadow_cat = "dodge",
	void_axolotl = "bouncy",
	cosmic_unicorn = "boom",
	galaxy_cat = "dodge",
}

Traits.byId = byId

--- Rasgo de una especie por su índice en Species.list (el de `Animal.species`).
function Traits.of(species: number): Types.Trait?
	local entry = Species.list[species]
	return if entry then byId[entry.id] else nil
end

return Traits
