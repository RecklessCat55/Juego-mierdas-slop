--!strict
--[[ Textos de los menús, el editor de puertas, el tutorial y los consejos. ]]

local Loc = require(script.Parent.Kit.Loc)

local strings: Loc.Table = {}

local function add(key: string, en: string, es: string, pt: string)
	strings[key] = { en = en, es = es, pt = pt }
end

add("track", "Track", "Pista", "Pista")

return strings
