--!strict
--[[ Los catálogos encajan entre sí: cada id existe, tiene texto y se puede conseguir. ]]
return function()
	local Config = require(script.Parent.Config)
	local Goals = require(script.Parent.Goals)
	local KitStrings = require(script.Parent.Kit.KitStrings)
	local Products = require(script.Parent.Products)
	local Species = require(script.Parent.Species)
	local Strings = require(script.Parent.Strings)
	local Tops = require(script.Parent.Tops)
	local Zones = require(script.Parent.Zones)

	local function needs(key: string)
		if not (Strings :: any)[key] and not (KitStrings :: any)[key] then
			error(`falta el texto «{key}»`)
		end
	end

	it("especies: id único, con nombre, y toda zona tiene de todo", function()
		local seen: { [string]: boolean } = {}
		for _, species in Species.list do
			expect(seen[species.id]).to.equal(nil)
			seen[species.id] = true
			needs("sp_" .. species.id)
		end
		for zone = 1, Config.World.zones do
			local rarities: { [string]: boolean } = {}
			for _, species in Species.byZone[zone] do
				rarities[species.rarity] = true
			end
			for _, rarity in { "Common", "Rare", "Epic", "Legendary" } do
				expect(rarities[rarity]).to.equal(true)
			end
			needs("zone_" .. Zones[zone].id)
		end
		for size in Species.SIZES do
			needs("size_" .. size)
		end
		for mutation in Species.MUTATIONS do
			needs("mut_" .. mutation)
		end
	end)

	it("peonzas: id único, nombre y precio que sube con la fuerza", function()
		local seen: { [string]: boolean } = {}
		local price, power = -1, 0
		for _, top in Tops.list do
			expect(seen[top.id]).to.equal(nil)
			seen[top.id] = true
			needs("top_" .. top.id)
			if top.how == nil or top.how == "cash" then
				expect(top.price > price and top.power > power).to.equal(true)
				price, power = top.price, top.power
			end
		end
	end)

	it("tienda: nada aleatorio, todo con texto y con premio que existe", function()
		for key in Products.passes do
			needs("pass_" .. key)
			needs(`pass_{key}_d`)
			expect(Products.ids.passes[key]).to.be.a("number")
		end
		local kinds = { cash = true, gems = true, boost = true, server = true, top = true, pet = true }
		for key, product in Products.products do
			if not product.ad then
				needs("prod_" .. key)
				needs(`prod_{key}_d`)
			end
			expect(Products.ids.products[key]).to.be.a("number")
			for _, reward in product.rewards do
				expect((kinds :: any)[reward.kind]).to.equal(true)
				if reward.kind == "top" then
					expect(Tops.byId[reward.id :: string] ~= nil).to.equal(true)
				end
			end
		end
	end)

	it("misiones, regalos y diario", function()
		expect(#Goals.days).to.equal(7)
		local last = 0
		for _, gift in Goals.gifts do
			expect(gift.minutes > last).to.equal(true)
			last = gift.minutes
		end
		for _, quest in Goals.quests do
			needs("quest_" .. quest.id)
			expect(quest.growth >= 1).to.equal(true)
		end
		for _, day in Goals.days do
			if day.kind == "pet" then
				local parts = string.split(day.id :: string, "/")
				expect(Species.byId[parts[1]] ~= nil).to.equal(true)
			end
		end
	end)
end
