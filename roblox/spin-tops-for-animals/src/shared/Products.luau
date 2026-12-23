--!strict
--[[
	Catálogo de venta. Reglas: nada aleatorio, nada que otro jugador sufra, y todo
	lo que se vende también se puede conseguir jugando (salvo comodidad y adorno).
]]

local ProductIds = require(script.Parent.ProductIds)

type Reward = { kind: string, n: number?, id: string?, min: number? }
type Pass = { price: number, order: number }
type Product = { price: number, order: number, rewards: { Reward }, once: boolean?, ad: boolean? }

local passes: { [string]: Pass } = {
	x2cash = { price = 249, order = 2 },
	x2power = { price = 299, order = 3 },
	fast = { price = 149, order = 4 },
	pens = { price = 129, order = 5 },
	vip = { price = 199, order = 6 },
}

local products: { [string]: Product } = {
	starter = {
		price = 49,
		order = 1,
		once = true,
		rewards = {
			{ kind = "top", id = "crown" },
			{ kind = "gems", n = 40 },
			{ kind = "boost", id = "x2cash", n = 1200 },
			{ kind = "cash", n = 15, min = 1500 },
		},
	},
	server2x = { price = 99, order = 7, rewards = { { kind = "server", id = "party", n = 900 } } },
	power15 = { price = 39, order = 8, rewards = { { kind = "boost", id = "x2power", n = 900 } } },
	cash_s = { price = 25, order = 9, rewards = { { kind = "cash", n = 30, min = 3000 } } },
	cash_m = { price = 89, order = 10, rewards = { { kind = "cash", n = 150, min = 15000 } } },
	cash_l = { price = 249, order = 11, rewards = { { kind = "cash", n = 600, min = 60000 } } },
	gems_s = { price = 49, order = 12, rewards = { { kind = "gems", n = 60 } } },
	gems_l = { price = 199, order = 13, rewards = { { kind = "gems", n = 300 } } },
	-- anuncio opcional con premio fijo
	ad_x2 = { price = 9, order = 99, ad = true, rewards = { { kind = "boost", id = "x2cash", n = 600 } } },
}

return { passes = passes, products = products, ids = ProductIds }
