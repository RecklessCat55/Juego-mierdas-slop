--!strict
--[[ Nombre completo de un coche en el idioma del jugador: «Quackmobile GIANT Golden». ]]

local Cars = require(script.Parent.Parent.Cars)
local Loc = require(script.Parent.Parent.Kit.Loc)

local Names = {}

function Names.car(id: string, size: number, mutation: number): string
	local parts: { string } = {}
	if mutation > 1 then
		table.insert(parts, Cars.MUTATIONS[mutation].icon)
	end
	table.insert(parts, Loc.t("car_" .. id))
	if size > 1 then
		table.insert(parts, Loc.t("size_" .. Cars.SIZES[size].id))
	end
	return table.concat(parts, " ")
end

return Names
