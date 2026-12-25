--!strict
--[[ Lista ÚNICA de remotos: los del kit más los del juego. Sólo el servidor los crea. ]]

local Config = require(script.Parent.Config)
local Gates = require(script.Parent.Gates)
local KitRemotes = require(script.Parent.Kit.KitRemotes)
local Net = require(script.Parent.Kit.Net)
local Tracks = require(script.Parent.Tracks)
local V = require(script.Parent.Kit.Validators)

local calm = { perSecond = 4, burst = 8 }
local quick = { perSecond = 12, burst = 20 }
local slow = { perSecond = 1, burst = 3 }
local slot = V.integer(1, Config.Gates.maxSlots)

local list: Net.RemoteList = {
	-- ── servidor → cliente ──
	--- filas { id, coche, tamaño, acabado, precio, born }: el desfile entero (al llegar)
	Parade = { dir = "S2C" },
	--- una fila igual: un coche nuevo en el desfile
	Offer = { dir = "S2C" },
	--- (id, parcela que lo ha comprado)
	Sold = { dir = "S2C" },
	--- al comprador: (coche, tamaño, acabado, se queda, lo que da el que sale, es nuevo)
	Bought = { dir = "S2C" },
	--- a todos: (quién, id de coche, tamaño, acabado)
	Shout = { dir = "S2C" },
	--- al dueño: (Turbo.pack(estado), "perfect"|"good"|"weak"|"crash" o nil, premio)
	Turbo = { dir = "S2C" },
	--- ("open", empieza, semilla) · ("end", { { userId, nombre, distancia } }, distancia de Nyx)
	Race = { dir = "S2C" },
	--- fila { clave, nombre, coche, acabado, d0, t0, rate, carril, humor }: clave = userId,
	--- 0 = Nyx; una fila de un solo elemento es que se ha ido
	Racer = { dir = "S2C" },
	--- al corredor: (true = impulso, false = aceite)
	Hit = { dir = "S2C" },

	-- ── cliente → servidor ──
	--- pisa o suelta el turbo (en casa o en la carrera) y lo que marca su aguja
	Pedal = { dir = "C2S", args = { V.boolean, V.number(0, 1) }, rate = { perSecond = 6, burst = 10 } },
	BuyCar = { dir = "C2S", args = { V.integer(1, 2 ^ 31) }, rate = calm },
	Upgrade = { dir = "C2S", args = { V.keyOf(Config.Upgrades :: any), V.boolean }, rate = quick },
	--- la puerta nueva se pone al final
	AddGate = { dir = "C2S", args = { V.keyOf(Gates.byId :: any) }, rate = calm },
	SwapGates = { dir = "C2S", args = { slot, slot }, rate = calm },
	UpGate = { dir = "C2S", args = { slot, V.boolean }, rate = quick },
	SellGate = { dir = "C2S", args = { slot }, rate = calm },
	SetLayout = { dir = "C2S", args = { V.integer(1, #Tracks) }, rate = slow },
	SetAuto = { dir = "C2S", args = { V.boolean }, rate = calm },
	GoHome = { dir = "C2S", args = {}, rate = slow },
	Rebirth = { dir = "C2S", args = {}, rate = slow },
	BuyPerk = { dir = "C2S", args = { V.keyOf(Config.Perks :: any) }, rate = calm },
	JoinRace = { dir = "C2S", args = { V.boolean }, rate = calm },
	Lane = { dir = "C2S", args = { V.integer(-1, 1) }, rate = { perSecond = 8, burst = 10 } },
	Step = { dir = "C2S", args = { V.integer(1, 12) }, rate = calm },
}
for name, def in KitRemotes do
	list[name] = def
end

return list
