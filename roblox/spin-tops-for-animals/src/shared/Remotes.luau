--!strict
--[[ Lista ÚNICA de remotos: los del kit más los del juego. Sólo el servidor los crea. ]]

local Config = require(script.Parent.Config)
local KitRemotes = require(script.Parent.Kit.KitRemotes)
local Net = require(script.Parent.Kit.Net)
local V = require(script.Parent.Kit.Validators)

local calm = { perSecond = 4, burst = 8 }
local slow = { perSecond = 1, burst = 3 }

local list: Net.RemoteList = {
	-- servidor → cliente
	Herd = { dir = "S2C" },
	Spawn = { dir = "S2C" },
	Mutate = { dir = "S2C" },
	Heal = { dir = "S2C" },
	--- (id): un volador que nadie ha cazado se va volando
	Gone = { dir = "S2C" },
	--- (userId, peonza, startedAt, zona, startX, perfecto, primer lote, semilla,
	--- { stats, launch, unlocked, wallHp, focus, mods } para que quien conduce la calcule)
	Run = { dir = "S2C" },
	--- { { userId, buffer }, … }: lo nuevo de todas las tiradas; 10 por segundo como mucho
	RunMore = { dir = "S2C" },
	Catch = { dir = "S2C" },
	--- (valor, hora a la que acaba la Fiebre o 0, nivel)
	Fever = { dir = "S2C" },
	Shout = { dir = "S2C" },
	--- lo que acaba de comprar el automático (para que se vea)
	Bought = { dir = "S2C" },
	NyxState = { dir = "S2C", unreliable = true },
	NyxHit = { dir = "S2C", unreliable = true },
	Nyx = { dir = "S2C" },
	--- duelos (docs/DUELOS.md): (qué, datos). La jugada del rival no viaja hasta que han
	--- elegido los dos
	Duel = { dir = "S2C" },
	-- cliente → servidor
	Launch = { dir = "C2S", args = { V.number(0, 1), V.integer(-1, 2 ^ 31) }, rate = { perSecond = 3, burst = 4 } },
	--- embestida hacia un punto del campo (x, z)
	--- volante de quien conduce: (paso, -16…16); sin volante = que siga el piloto
	Steer = {
		dir = "C2S",
		args = { V.integer(0, 2000), V.optional(V.integer(-16, 16)) },
		rate = { perSecond = 10, burst = 10 },
	},
	Dash = {
		dir = "C2S",
		args = {
			V.number(-Config.World.laneWidth / 2, Config.World.laneWidth / 2),
			V.number(Config.World.laneStart, Config.World.laneStart + Config.World.zones * Config.World.zoneLength),
			V.optional(V.integer(0, 2000)),
		},
		rate = { perSecond = 5, burst = 5 },
	},
	--- especial de la peonza y último tirón: sólo el paso en el que se pulsa
	Special = { dir = "C2S", args = { V.integer(0, 2000) }, rate = { perSecond = 5, burst = 5 } },
	Pull = { dir = "C2S", args = { V.integer(0, 2000) }, rate = { perSecond = 5, burst = 5 } },
	Upgrade = {
		dir = "C2S",
		args = { V.keyOf(Config.Upgrades :: any), V.boolean },
		rate = { perSecond = 12, burst = 20 },
	},
	BuyTop = { dir = "C2S", args = { V.text(16) }, rate = calm },
	EquipTop = { dir = "C2S", args = { V.text(16) }, rate = calm },
	SetStart = { dir = "C2S", args = { V.integer(0, Config.World.zones) }, rate = calm },
	SetAuto = { dir = "C2S", args = { V.boolean }, rate = calm },
	SetAutoBuy = { dir = "C2S", args = { V.boolean }, rate = calm },
	Rebirth = { dir = "C2S", args = {}, rate = slow },
	BuyPerk = { dir = "C2S", args = { V.keyOf(Config.Perks :: any) }, rate = calm },
	--- el corral (docs/CORRAL.md): el número del animal; el servidor lo busca en tu perfil
	PetFav = { dir = "C2S", args = { V.integer(1, 2 ^ 52), V.boolean }, rate = calm },
	PetMove = { dir = "C2S", args = { V.integer(1, 2 ^ 52), V.keyOf({ pen = true, lodge = true }) }, rate = calm },
	PetSell = { dir = "C2S", args = { V.integer(1, 2 ^ 52) }, rate = calm },
	JoinNyx = { dir = "C2S", args = { V.boolean }, rate = calm },
	--- retar ("player" y su UserId), tocar la campana ("any"), retirar el reto
	--- ("cancel") o rendirse ("quit")
	DuelAsk = {
		dir = "C2S",
		args = {
			V.keyOf({ player = true, any = true, cancel = true, quit = true }),
			V.optional(V.integer(-2 ^ 52, 2 ^ 52)),
		},
		rate = calm,
	},
	DuelAnswer = { dir = "C2S", args = { V.boolean }, rate = calm },
	--- hasta 3 números de animales del corral, en orden
	DuelTeam = {
		dir = "C2S",
		args = {
			V.integer(1, 2 ^ 52),
			V.optional(V.integer(1, 2 ^ 52)),
			V.optional(V.integer(1, 2 ^ 52)),
		},
		rate = calm,
	},
	--- (número de choque, jugada 1…3)
	DuelMove = { dir = "C2S", args = { V.integer(1, 999), V.integer(1, 3) }, rate = { perSecond = 5, burst = 8 } },
	Step = { dir = "C2S", args = { V.integer(1, 12) }, rate = calm },
}
for name, def in KitRemotes do
	list[name] = def
end

return list
