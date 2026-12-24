--!strict
--[[ Textos de la pista, el desfile y la carrera. ]]

local Loc = require(script.Parent.Kit.Loc)

local strings: Loc.Table = {}

local function add(key: string, en: string, es: string, pt: string)
	strings[key] = { en = en, es = es, pt = pt }
end

add("race_soon", "🏁 Nyx race {t}", "🏁 Carrera {t}", "🏁 Corrida {t}")

return strings
