--!strict
--[[
	Los 36 coches de juguete, de peor a mejor: seis por rareza. El dibujo de cada uno
	está en Art/CarArt; aquí sólo lo que vale y lo que cuesta.
]]

export type Car = { id: string, tier: number, rarity: string, value: number, price: number }
export type Size = { id: string, value: number, price: number, scale: number, chance: number }
export type Mutation = { id: string, icon: string, value: number, price: number, color: Color3? }

local Cars = {}

Cars.RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

--- valor por vuelta y precio del coche número t
local VALUE, VALUE_STEP = 4, 1.37
local PRICE, PRICE_STEP = 42, 3.2

local ORDER = {
	"woody",
	"brick",
	"crayon",
	"banana",
	"sneaker",
	"soap",
	"duck",
	"toaster",
	"burger",
	"bathtub",
	"pizza",
	"cactus",
	"cat",
	"shark",
	"melon",
	"robot",
	"piano",
	"frog",
	"dino",
	"unicorn",
	"toilet",
	"icecream",
	"rocket",
	"penguin",
	"dragon",
	"kraken",
	"ufo",
	"volcano",
	"king",
	"phoenix",
	"moon",
	"glitch",
	"goldthrone",
	"nyx",
	"galaxy",
	"blackhole",
}

Cars.list = {} :: { Car }
Cars.byId = {} :: { [string]: Car }
Cars.indexOf = {} :: { [string]: number }
Cars.byRarity = {} :: { [string]: { Car } }
--- no salen en el desfile: se ganan (a Nyx) o vienen en el pack inicial
Cars.SPECIAL = { nyx = "nyx" } :: { [string]: string }

for tier, id in ORDER do
	local rarity = Cars.RARITIES[(tier - 1) // 6 + 1]
	local car: Car = {
		id = id,
		tier = tier,
		rarity = rarity,
		value = VALUE * VALUE_STEP ^ (tier - 1),
		price = PRICE * PRICE_STEP ^ (tier - 1),
	}
	Cars.list[tier] = car
	Cars.byId[id] = car
	Cars.indexOf[id] = tier
	Cars.byRarity[rarity] = Cars.byRarity[rarity] or {}
	table.insert(Cars.byRarity[rarity], car)
end

--- Los grandes salen a cuenta: valen más de lo que cuestan de más.
Cars.SIZES = {
	{ id = "normal", value = 1, price = 1, scale = 1, chance = 0.84 },
	{ id = "big", value = 2, price = 1.5, scale = 1.22, chance = 0.125 },
	{ id = "giant", value = 5, price = 2.8, scale = 1.5, chance = 0.03 },
	{ id = "colossal", value = 15, price = 6, scale = 1.9, chance = 0.005 },
} :: { Size }

Cars.MUTATIONS = {
	{ id = "normal", icon = "", value = 1, price = 1 },
	{ id = "gold", icon = "🌟", value = 2, price = 1.4, color = Color3.fromHex("FFD23B") },
	{ id = "candy", icon = "🍬", value = 2.5, price = 1.6, color = Color3.fromHex("FF8FD0") },
	{ id = "bubble", icon = "🫧", value = 3, price = 1.8, color = Color3.fromHex("8FE3FF") },
	{ id = "glow", icon = "🌙", value = 4, price = 2.1, color = Color3.fromHex("8CFF7A") },
	{ id = "disco", icon = "🪩", value = 6, price = 2.6, color = Color3.fromHex("C08CFF") },
} :: { Mutation }

Cars.mutationOf = {} :: { [string]: number }
for index, mutation in Cars.MUTATIONS do
	Cars.mutationOf[mutation.id] = index
end

return Cars
