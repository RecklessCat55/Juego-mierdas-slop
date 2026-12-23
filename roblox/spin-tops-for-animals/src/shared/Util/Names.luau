--!strict
--[[ «Golden Huge Capybara» / «Capibara Enorme de Oro»: el orden depende del idioma. ]]

local Loc = require(script.Parent.Parent.Kit.Loc)
local Species = require(script.Parent.Parent.Species)

local Names = {}

function Names.pet(id: string, size: number, mutation: number): string
	local name = Loc.t("sp_" .. id)
	local big = Loc.t("size_" .. size)
	local mutant = Loc.t("mut_" .. mutation)
	local parts: { string } = if Loc.locale() == "en" then { mutant, big, name } else { name, big, mutant }
	local out: { string } = {}
	for _, part in parts do
		if part ~= "" then
			table.insert(out, part)
		end
	end
	return table.concat(out, " ")
end

function Names.icon(mutation: number): string
	return Species.MUTATIONS[mutation].icon
end

return Names
