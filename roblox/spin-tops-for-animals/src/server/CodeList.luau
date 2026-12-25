--!strict
--[[ Códigos canjeables. Sólo existe en el servidor. Añade los tuyos aquí. ]]

local list: { [string]: { rewards: { { kind: string, n: number?, id: string?, min: number? } }, expires: number? } } = {
	RELEASE = { rewards = { { kind = "gems", n = 20 }, { kind = "cash", n = 10, min = 1000 } } },
	DIZZY = { rewards = { { kind = "boost", id = "x2cash", n = 900 } } },
	NYX = { rewards = { { kind = "gems", n = 15 }, { kind = "boost", id = "x2power", n = 600 } } },
	CAPYBARA = { rewards = { { kind = "pet", id = "piggy/2/2" }, { kind = "gems", n = 10 } } },
}

return list
