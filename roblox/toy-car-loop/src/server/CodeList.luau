--!strict
--[[ Códigos canjeables. Sólo existe en el servidor. Añade los tuyos aquí. ]]

local list: { [string]: { rewards: { { kind: string, n: number?, id: string?, min: number? } }, expires: number? } } = {
	RELEASE = { rewards = { { kind = "gems", n = 20 }, { kind = "cash", n = 10, min = 1000 } } },
	VROOM = { rewards = { { kind = "boost", id = "x2cash", n = 900 } } },
	NYX = { rewards = { { kind = "gems", n = 15 }, { kind = "boost", id = "rush", n = 600 } } },
	QUACK = { rewards = { { kind = "car", id = "duck/2/1" }, { kind = "gems", n = 10 } } },
}

return list
