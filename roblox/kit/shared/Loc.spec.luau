--!strict
return function()
	local Loc = require(script.Parent.Loc)
	local KitStrings = require(script.Parent.KitStrings)
	local GameStrings = require(script.Parent.Parent.Strings)

	it("cae al inglés y rellena los huecos", function()
		Loc.add({ spec_only_en = { en = "Win {n}%" }, spec_full = { en = "Go", es = "Dale", pt = "Vai" } })
		Loc.setLocale("es-es")
		expect(Loc.t("spec_full")).to.equal("Dale")
		expect(Loc.t("spec_only_en", { n = 20 })).to.equal("Win 20%")
		Loc.setLocale("pt-br")
		expect(Loc.t("spec_full")).to.equal("Vai")
		Loc.setLocale("fr-fr")
		expect(Loc.t("spec_full")).to.equal("Go")
		expect(Loc.t("spec_missing")).to.equal("spec_missing")
		expect(Loc.t("spec_only_en", { n = "%1" })).to.equal("Win %1%")
		Loc.setLocale("en-us")
	end)

	local function holes(text: string): string
		local found: { string } = {}
		for name in string.gmatch(text, "{(%w+)}") do
			table.insert(found, name)
		end
		table.sort(found)
		return table.concat(found, ",")
	end

	it("cada texto está en los tres idiomas y con los mismos huecos", function()
		for _, strings in { KitStrings, GameStrings } :: { Loc.Table } do
			for key, entry in strings do
				local es, pt = entry.es, entry.pt
				if not es or not pt or entry.en == "" and es ~= "" then
					error(`falta traducir «{key}»`)
				end
				if holes(entry.en) ~= holes(es) or holes(entry.en) ~= holes(pt) then
					error(`«{key}» no usa los mismos huecos en todos los idiomas`)
				end
			end
		end
	end)
end
