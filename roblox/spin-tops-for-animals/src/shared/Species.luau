--!strict
--[[
	Catálogo de animales. `look` describe el modelo con datos (ver Util/AnimalArt).
	Añadir una especie = añadir una línea AL FINAL de su zona y su nombre en
	Strings. Los ids son permanentes: están en los guardados de los jugadores.
]]

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Secret" | "Flyer"
export type Look = {
	--- cuerpo: quad (4 patas), bird, blob, crab, turtle, fish, lizard
	body: string,
	main: string,
	--- vientre / hocico
	belly: string,
	--- detalle: orejas, cresta, cuernos, púas…
	accent: string,
	size: number?,
	ears: ("round" | "long" | "point" | "flop" | "none")?,
	tail: ("puff" | "long" | "curl" | "bushy" | "flat" | "none")?,
	snout: ("short" | "long" | "beak" | "duck" | "trunk" | "none")?,
	extra: string?,
	pattern: ("spots" | "stripes" | "patch")?,
	neck: number?,
	legs: number?,
}
--- `air` = vuela (docs/VOLADORES.md): sólo se caza saltando por la rampa
export type Species = { id: string, zone: number, rarity: Rarity, look: Look, air: boolean? }

local Species = {}

Species.RARITIES = { "Common", "Rare", "Epic", "Legendary", "Secret" } :: { Rarity }
--- «Flyer» (volador) no entra en RARITIES: gana como un legendario, no sale en el sorteo
--- (sin peso) y su vida son toques (Config.Air.touches)
Species.INCOME = { Common = 1, Rare = 3, Epic = 9, Legendary = 30, Secret = 150, Flyer = 30 } :: { [string]: number }
Species.HP = { Common = 1, Rare = 2.1, Epic = 4.6, Legendary = 11, Secret = 40 } :: { [string]: number }
Species.WEIGHT = { Common = 60, Rare = 27, Epic = 10, Legendary = 3, Secret = 0.2 } :: { [string]: number }

local list: { Species } = {}

local function add(zone: number, rarity: Rarity, id: string, look: Look)
	table.insert(list, { id = id, zone = zone, rarity = rarity, look = look })
end

-- 1 · Pradera
add(
	1,
	"Common",
	"chick",
	{ body = "bird", main = "FFD93B", belly = "FFE97A", accent = "FF9A2E", size = 0.8, snout = "beak" }
)
add(1, "Rare", "bunny", {
	body = "quad",
	main = "F7F1EA",
	belly = "FFFFFF",
	accent = "FFB3C7",
	ears = "long",
	tail = "puff",
	snout = "short",
	size = 0.9,
})
add(1, "Epic", "piggy", {
	body = "quad",
	main = "FF9EB5",
	belly = "FFC1D0",
	accent = "F26D8F",
	ears = "flop",
	tail = "curl",
	snout = "long",
})
add(1, "Legendary", "cow", {
	body = "quad",
	main = "FFFFFF",
	belly = "FFC9D4",
	accent = "2E2A35",
	ears = "flop",
	tail = "long",
	snout = "long",
	pattern = "patch",
	extra = "horns",
	size = 1.25,
})
-- 2 · Bosque
add(2, "Common", "squirrel", {
	body = "quad",
	main = "C9713A",
	belly = "F6D9B8",
	accent = "9E4F22",
	ears = "point",
	tail = "bushy",
	snout = "short",
	size = 0.8,
})
add(2, "Rare", "fox", {
	body = "quad",
	main = "FF7A2B",
	belly = "FFFFFF",
	accent = "40302A",
	ears = "point",
	tail = "bushy",
	snout = "long",
})
add(2, "Epic", "raccoon", {
	body = "quad",
	main = "8C93A3",
	belly = "D9DEE8",
	accent = "2F3340",
	ears = "round",
	tail = "bushy",
	snout = "short",
	extra = "mask",
})
add(2, "Legendary", "bear", {
	body = "quad",
	main = "8A5230",
	belly = "C98F5E",
	accent = "5E3419",
	ears = "round",
	tail = "puff",
	snout = "short",
	size = 1.35,
})
add(2, "Secret", "disco_cow", {
	body = "quad",
	main = "FF4CD8",
	belly = "FFF35C",
	accent = "3BE8FF",
	ears = "flop",
	tail = "long",
	snout = "long",
	pattern = "patch",
	extra = "disco",
	size = 1.3,
})
-- 3 · Playa
add(3, "Common", "crab", { body = "crab", main = "FF5A4D", belly = "FFB199", accent = "D93A2F", size = 0.9 })
add(3, "Rare", "seagull", { body = "bird", main = "FFFFFF", belly = "FFFFFF", accent = "9BA6B5", snout = "beak" })
add(3, "Epic", "turtle", { body = "turtle", main = "7ED957", belly = "FFE9A8", accent = "2F9E5B" })
add(3, "Legendary", "flamingo", {
	body = "bird",
	main = "FF7FBF",
	belly = "FFB3DA",
	accent = "FF4F9E",
	snout = "beak",
	neck = 2.1,
	legs = 2.4,
	size = 1.1,
})
-- 4 · Desierto
add(4, "Common", "gecko", { body = "lizard", main = "B7D94C", belly = "F0F3B0", accent = "7FA32B", size = 0.9 })
add(4, "Rare", "fennec", {
	body = "quad",
	main = "F5CF95",
	belly = "FFF5E3",
	accent = "D9A05B",
	ears = "long",
	tail = "bushy",
	snout = "short",
	size = 0.9,
})
add(4, "Epic", "camel", {
	body = "quad",
	main = "D9A25F",
	belly = "EDC78F",
	accent = "A8713A",
	ears = "round",
	tail = "long",
	snout = "long",
	extra = "hump",
	neck = 1.3,
	legs = 1.5,
	size = 1.15,
})
add(
	4,
	"Legendary",
	"scorpion",
	{ body = "crab", main = "8E3BD6", belly = "C79BF2", accent = "FFD23B", extra = "stinger", size = 1.2 }
)
add(4, "Secret", "taco_cat", {
	body = "quad",
	main = "FFC54D",
	belly = "FFF1C9",
	accent = "57C43F",
	ears = "point",
	tail = "long",
	snout = "short",
	extra = "taco",
	size = 1.15,
})
-- 5 · Jungla
add(
	5,
	"Common",
	"frog",
	{ body = "blob", main = "4FD15A", belly = "D6F7A8", accent = "2E9E3C", extra = "frogeyes", size = 0.9 }
)
add(
	5,
	"Rare",
	"parrot",
	{ body = "bird", main = "FF3F4E", belly = "FFD93B", accent = "2B8CFF", snout = "beak", extra = "crest" }
)
add(5, "Epic", "monkey", {
	body = "quad",
	main = "8F5A34",
	belly = "F2CFA3",
	accent = "5E3719",
	ears = "round",
	tail = "curl",
	snout = "short",
})
add(5, "Legendary", "tiger", {
	body = "quad",
	main = "FF9130",
	belly = "FFFFFF",
	accent = "2B2430",
	ears = "round",
	tail = "long",
	snout = "short",
	pattern = "stripes",
	size = 1.3,
})
-- 6 · Sabana
add(6, "Common", "meerkat", {
	body = "quad",
	main = "D9B178",
	belly = "F7E3BF",
	accent = "7A5530",
	ears = "round",
	tail = "long",
	snout = "short",
	size = 0.85,
	legs = 1.2,
})
add(6, "Rare", "zebra", {
	body = "quad",
	main = "FFFFFF",
	belly = "FFFFFF",
	accent = "2B2736",
	ears = "point",
	tail = "long",
	snout = "long",
	pattern = "stripes",
	legs = 1.4,
})
add(6, "Epic", "giraffe", {
	body = "quad",
	main = "FFD063",
	belly = "FFF0C2",
	accent = "B8702C",
	ears = "point",
	tail = "long",
	snout = "long",
	pattern = "spots",
	neck = 2.8,
	legs = 2,
	size = 1.15,
})
add(6, "Legendary", "lion", {
	body = "quad",
	main = "F2B23E",
	belly = "FFE3A6",
	accent = "B3591E",
	ears = "round",
	tail = "long",
	snout = "short",
	extra = "mane",
	size = 1.3,
})
add(6, "Secret", "banana_duck", {
	body = "bird",
	main = "FFE135",
	belly = "FFF6A8",
	accent = "7A5A1E",
	snout = "duck",
	extra = "banana",
	size = 1.25,
})
-- 7 · Nieve
add(7, "Common", "penguin", { body = "bird", main = "2F3B57", belly = "FFFFFF", accent = "FFA52E", snout = "beak" })
add(7, "Rare", "seal", { body = "fish", main = "9FB4C9", belly = "E3EDF5", accent = "6C8299", extra = "whiskers" })
add(7, "Epic", "polar_bear", {
	body = "quad",
	main = "FFFFFF",
	belly = "EAF3FA",
	accent = "B9CCDB",
	ears = "round",
	tail = "puff",
	snout = "short",
	size = 1.35,
})
add(7, "Legendary", "mammoth", {
	body = "quad",
	main = "8A4F2D",
	belly = "A8683E",
	accent = "FFF6DD",
	ears = "flop",
	tail = "long",
	snout = "trunk",
	extra = "tusks",
	size = 1.55,
	legs = 1.2,
})
-- 8 · Pantano
add(8, "Common", "duck", { body = "bird", main = "3FA36B", belly = "E8E2D0", accent = "FFB52E", snout = "duck" })
add(8, "Rare", "beaver", {
	body = "quad",
	main = "8F5F3B",
	belly = "C79B6D",
	accent = "4D3220",
	ears = "round",
	tail = "flat",
	snout = "short",
	extra = "teeth",
})
add(
	8,
	"Epic",
	"crocodile",
	{ body = "lizard", main = "4C9E4A", belly = "DDEB9E", accent = "2F6E36", extra = "jaw", size = 1.3 }
)
add(8, "Legendary", "capybara", {
	body = "quad",
	main = "B07A48",
	belly = "C8925D",
	accent = "7A4E2B",
	ears = "round",
	tail = "none",
	snout = "long",
	extra = "orange",
	size = 1.3,
})
add(8, "Secret", "king_capybara", {
	body = "quad",
	main = "FFC93B",
	belly = "FFE9A1",
	accent = "C9471E",
	ears = "round",
	tail = "none",
	snout = "long",
	extra = "crown",
	size = 1.6,
})
-- 9 · Caramelo
add(9, "Common", "gummy_bear", {
	body = "quad",
	main = "FF4F6D",
	belly = "FF8FA3",
	accent = "D92B4B",
	ears = "round",
	tail = "puff",
	snout = "short",
	extra = "jelly",
	size = 0.95,
})
add(9, "Rare", "cotton_sheep", {
	body = "quad",
	main = "FFC4EC",
	belly = "FFF3FB",
	accent = "7FD8FF",
	ears = "flop",
	tail = "puff",
	snout = "short",
	extra = "wool",
})
add(9, "Epic", "donut_cat", {
	body = "quad",
	main = "F2B873",
	belly = "FFE9CC",
	accent = "FF6FB8",
	ears = "point",
	tail = "long",
	snout = "short",
	extra = "donut",
	size = 1.1,
})
add(9, "Legendary", "choco_moose", {
	body = "quad",
	main = "6B3E26",
	belly = "9E6440",
	accent = "FFF1DC",
	ears = "flop",
	tail = "puff",
	snout = "long",
	extra = "antlers",
	size = 1.45,
	legs = 1.4,
})
-- 10 · Volcán
add(
	10,
	"Common",
	"magma_slug",
	{ body = "blob", main = "FF6A1F", belly = "FFC93B", accent = "3B2A30", extra = "glow", size = 0.95 }
)
add(10, "Rare", "fire_fox", {
	body = "quad",
	main = "D9281E",
	belly = "FFD23B",
	accent = "FF8A1F",
	ears = "point",
	tail = "bushy",
	snout = "long",
	extra = "flame",
})
add(
	10,
	"Epic",
	"lava_turtle",
	{ body = "turtle", main = "5A4650", belly = "FFB03B", accent = "FF4F1F", extra = "glow", size = 1.2 }
)
add(
	10,
	"Legendary",
	"baby_dragon",
	{ body = "lizard", main = "E0342B", belly = "FFD98A", accent = "FF9A2E", extra = "wings", size = 1.45 }
)
add(
	10,
	"Secret",
	"robo_rex",
	{ body = "lizard", main = "A9B7C9", belly = "4CE8FF", accent = "FF3F4E", extra = "robot", size = 1.7 }
)
-- 11 · Espacio
add(
	11,
	"Common",
	"alien_blob",
	{ body = "blob", main = "7CFF5C", belly = "D8FFC9", accent = "2FB52E", extra = "antennae", size = 1 }
)
add(11, "Rare", "moon_bunny", {
	body = "quad",
	main = "D9D3FF",
	belly = "FFFFFF",
	accent = "8F7BFF",
	ears = "long",
	tail = "puff",
	snout = "short",
	extra = "helmet",
})
add(11, "Epic", "astro_dog", {
	body = "quad",
	main = "F5F7FF",
	belly = "FFD9A8",
	accent = "FF7A2E",
	ears = "flop",
	tail = "long",
	snout = "long",
	extra = "helmet",
	size = 1.15,
})
add(
	11,
	"Legendary",
	"space_whale",
	{ body = "fish", main = "3F5BD9", belly = "A8C6FF", accent = "7CF2FF", extra = "stars", size = 1.8 }
)
-- 12 · Vacío
add(12, "Common", "shadow_cat", {
	body = "quad",
	main = "3A2C5E",
	belly = "5A4590",
	accent = "FF4CF0",
	ears = "point",
	tail = "long",
	snout = "short",
	extra = "glow",
})
add(12, "Rare", "glitch_goose", {
	body = "bird",
	main = "F2F2FF",
	belly = "FFFFFF",
	accent = "00FFD5",
	snout = "duck",
	neck = 1.8,
	extra = "glitch",
})
add(
	12,
	"Epic",
	"void_axolotl",
	{ body = "lizard", main = "FF9EE8", belly = "FFE0F7", accent = "8A2BFF", extra = "gills", size = 1.25 }
)
add(12, "Legendary", "cosmic_unicorn", {
	body = "quad",
	main = "FFFFFF",
	belly = "E8DAFF",
	accent = "B04CFF",
	ears = "point",
	tail = "bushy",
	snout = "long",
	extra = "unicorn",
	size = 1.45,
	legs = 1.4,
})
add(12, "Secret", "galaxy_cat", {
	body = "quad",
	main = "1D1440",
	belly = "6A3BFF",
	accent = "FFE14C",
	ears = "point",
	tail = "long",
	snout = "short",
	extra = "galaxy",
	size = 1.7,
})

-- Voladores (docs/VOLADORES.md), uno por zona. SIEMPRE al final: los guardados y la red
-- dependen del orden de esta lista.
add(1, "Flyer", "queen_bee", { body = "flyer", main = "FFD021", belly = "FFF3B0", accent = "33261F", extra = "bee" })
add(
	2,
	"Flyer",
	"owl",
	{ body = "flyer", main = "8A5A36", belly = "F1D7AE", accent = "5A3920", extra = "owl", size = 1.05 }
)
add(
	3,
	"Flyer",
	"flying_fish",
	{ body = "flyer", main = "38B6F0", belly = "E6F7FF", accent = "9BEBFF", extra = "flyfish" }
)
add(
	4,
	"Flyer",
	"goggle_vulture",
	{ body = "flyer", main = "4A3A42", belly = "F0B7A0", accent = "F4F0E6", extra = "vulture", size = 1.1 }
)
add(
	5,
	"Flyer",
	"toucan",
	{ body = "flyer", main = "252232", belly = "FFF6DC", accent = "FF5A2E", extra = "toucan", size = 1.05 }
)
add(6, "Flyer", "bat", { body = "flyer", main = "6A4A8C", belly = "B99AD9", accent = "3D2857", extra = "bat" })
add(
	7,
	"Flyer",
	"snow_dragon",
	{ body = "flyer", main = "CDEBFF", belly = "FFFFFF", accent = "5AA9F0", extra = "snowdragon", size = 1.2 }
)
add(
	8,
	"Flyer",
	"dragonfly",
	{ body = "flyer", main = "2FBF9A", belly = "C9FFE9", accent = "8FF3FF", extra = "dragonfly" }
)
add(
	9,
	"Flyer",
	"gummy_fairy",
	{ body = "flyer", main = "FF7AC6", belly = "FFD1EC", accent = "8CF27A", extra = "fairy", size = 0.95 }
)
add(
	10,
	"Flyer",
	"drone",
	{ body = "flyer", main = "8E9BB0", belly = "3BE8FF", accent = "FF5A4D", extra = "drone", size = 1.1 }
)
add(
	11,
	"Flyer",
	"phoenix",
	{ body = "flyer", main = "FF5A1F", belly = "FFD23B", accent = "FF2E4C", extra = "phoenix", size = 1.2 }
)
add(
	12,
	"Flyer",
	"star_whale",
	{ body = "flyer", main = "3B2E8C", belly = "8FA8FF", accent = "FFE86B", extra = "starwhale", size = 1.35 }
)

Species.list = list
Species.byId = {} :: { [string]: Species }
Species.indexOf = {} :: { [string]: number }
--- las de tierra de cada zona (sorteo, álbum de zona) y, aparte, su volador
Species.byZone = {} :: { { Species } }
Species.flyers = {} :: { Species }
for index, species in list do
	Species.byId[species.id] = species
	Species.indexOf[species.id] = index
	if species.rarity == "Flyer" then
		species.air = true
		Species.flyers[species.zone] = species
		continue
	end
	local zone = Species.byZone[species.zone]
	if not zone then
		zone = {}
		Species.byZone[species.zone] = zone
	end
	table.insert(zone, species)
end

--- Los secretos salen en dos zonas (la suya y la anterior): más opciones de verlos.
function Species.poolOf(zone: number): { Species }
	local pool: { Species } = {}
	local own: { Species } = Species.byZone[zone] or {}
	local following: { Species } = Species.byZone[zone + 1] or {}
	for _, species in own do
		table.insert(pool, species)
	end
	for _, species in following do
		if species.rarity == "Secret" then
			table.insert(pool, species)
		end
	end
	return pool
end

export type Size = { id: string, income: number, hp: number, scale: number, weight: number }
Species.SIZES = {
	{ id = "Normal", income = 1, hp = 1, scale = 1, weight = 88 },
	{ id = "Big", income = 2, hp = 1.5, scale = 1.45, weight = 9 },
	{ id = "Huge", income = 5, hp = 3, scale = 2.1, weight = 2.5 },
	{ id = "Titan", income = 15, hp = 7, scale = 3.1, weight = 0.5 },
} :: { Size }

export type Mutation = { id: string, income: number, hp: number, color: Color3?, icon: string }
--- El orden es permanente (se guarda el número).
Species.MUTATIONS = {
	{ id = "None", income = 1, hp = 1, color = nil, icon = "" },
	{ id = "Golden", income = 3, hp = 1.4, color = Color3.fromHex("FFC91F"), icon = "🌟" },
	{ id = "Frozen", income = 4, hp = 1.6, color = Color3.fromHex("8BE3FF"), icon = "❄️" },
	{ id = "Shocked", income = 5, hp = 1.8, color = Color3.fromHex("FFF04C"), icon = "⚡" },
	{ id = "Candy", income = 6, hp = 1.9, color = Color3.fromHex("FF7AD1"), icon = "🍬" },
	{ id = "Rainbow", income = 8, hp = 2.2, color = Color3.fromHex("FF5CA8"), icon = "🌈" },
	{ id = "Shadow", income = 10, hp = 2.5, color = Color3.fromHex("2A1F4E"), icon = "🌑" },
} :: { Mutation }

Species.MUTATION_INDEX = {} :: { [string]: number }
for index, mutation in Species.MUTATIONS do
	Species.MUTATION_INDEX[mutation.id] = index
end

return Species
