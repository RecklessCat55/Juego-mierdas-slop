--!strict
--[[ Los catálogos encajan entre sí: cada id existe, tiene texto y se puede conseguir. ]]
return function()
	local Cars = require(script.Parent.Cars)
	local Config = require(script.Parent.Config)
	local Gates = require(script.Parent.Gates)
	local Goals = require(script.Parent.Goals)
	local KitStrings = require(script.Parent.Kit.KitStrings)
	local Products = require(script.Parent.Products)
	local Room = require(script.Parent.Util.Room)
	local Strings = require(script.Parent.Strings)
	local Tracks = require(script.Parent.Tracks)

	--- premios de potenciador que declara el servidor (Systems/Progress)
	local BOOSTS = { x2cash = true, party = true, rush = true }

	local function holes(text: string): string
		local found: { string } = {}
		for hole in string.gmatch(text, "{%w+}") do
			table.insert(found, hole)
		end
		table.sort(found)
		return table.concat(found, " ")
	end
	local function needs(key: string)
		if not (Strings :: any)[key] and not (KitStrings :: any)[key] then
			error(`falta el texto «{key}»`)
		end
	end
	local function unique(list: { any })
		local seen: { [string]: boolean } = {}
		for _, item in list do
			expect(seen[item.id]).to.equal(nil)
			seen[item.id] = true
		end
	end
	local function carReward(id: string)
		local parts = string.split(id, "/")
		expect(Cars.byId[parts[1]] ~= nil).to.equal(true)
		expect(Cars.SIZES[tonumber(parts[2]) or 0] ~= nil).to.equal(true)
		expect(Cars.MUTATIONS[tonumber(parts[3]) or 0] ~= nil).to.equal(true)
	end
	local function reward(entry: any)
		if entry.kind == "car" then
			carReward(entry.id)
		elseif entry.kind == "boost" or entry.kind == "server" then
			expect((BOOSTS :: any)[entry.id]).to.equal(true)
		else
			expect(entry.kind == "cash" or entry.kind == "gems").to.equal(true)
			expect(entry.n > 0).to.equal(true)
		end
	end

	it("ningún id repetido", function()
		unique(Cars.list)
		unique(Cars.SIZES)
		unique(Cars.MUTATIONS)
		unique(Gates.list)
		unique(Gates.combos)
		unique(Tracks)
		unique(Room.KINDS)
		unique(Goals.quests)
		expect(#Cars.list).to.equal(36)
		for _, rarity in Cars.RARITIES do
			expect(#Cars.byRarity[rarity]).to.equal(6)
		end
	end)

	it("todos los textos están en los tres idiomas y con los mismos huecos", function()
		for key, entry in Strings :: any do
			for _, lang in { "en", "es", "pt" } do
				local text: string? = entry[lang]
				if text == nil or text == "" then
					error(`«{key}» sin texto en {lang}`)
				end
				if holes(text :: string) ~= holes(entry.en) then
					error(`«{key}»: los huecos no coinciden en {lang}`)
				end
			end
		end
	end)

	it("coches, puertas, combinaciones, circuitos y sucesos tienen nombre", function()
		for _, car in Cars.list do
			needs("car_" .. car.id)
		end
		-- la regla del coche de Nyx dice la misma cifra que Config
		local factor = tostring(Config.Race.carFactor)
		local comma = (string.gsub(factor, "%.", ","))
		local rule: { [string]: string } = (Strings :: any).car_nyx_rule
		local shown: { [string]: string } = { en = factor, es = comma, pt = comma }
		for lang, figure in shown do
			expect(string.find(rule[lang], figure, 1, true) ~= nil).to.equal(true)
		end
		for _, size in Cars.SIZES do
			needs("size_" .. size.id)
		end
		for _, mutation in Cars.MUTATIONS do
			needs("mut_" .. mutation.id)
		end
		for _, gate in Gates.list do
			needs("gate_" .. gate.id)
			needs(`gate_{gate.id}_d`)
		end
		for _, combo in Gates.combos do
			needs("combo_" .. combo.id)
			needs(`combo_{combo.id}_d`)
		end
		for _, track in Tracks do
			needs("track_" .. track.id)
		end
		for _, kind in Room.KINDS do
			needs("room_" .. kind.id)
			expect(Cars.mutationOf[kind.mutation] ~= nil).to.equal(true)
		end
	end)

	it("mejoras, ventajas, misiones y consejos tienen texto", function()
		for kind in Config.Upgrades :: any do
			needs("up_" .. kind)
		end
		for kind in Config.Perks :: any do
			needs("perk_" .. kind)
		end
		for _, quest in Goals.quests do
			needs("quest_" .. quest.id)
			expect(string.find((Strings :: any)["quest_" .. quest.id].en, "{n}", 1, true) ~= nil).to.equal(true)
			expect(quest.growth >= 1 and quest.goal >= 1).to.equal(true)
			reward(quest.reward)
		end
		for _, tip in Goals.tips do
			needs("tip_" .. tip)
		end
	end)

	it("los pasos del tutorial no se repiten y caben en el remoto", function()
		local seen: { [string]: boolean } = {}
		for _, step in Goals.steps do
			expect(seen[step]).to.equal(nil)
			seen[step] = true
		end
		-- `Step` valida de 1 a 12
		expect(#Goals.steps <= 12).to.equal(true)
	end)

	it("diario y regalos entregan cosas que existen", function()
		expect(#Goals.days).to.equal(7)
		for _, day in Goals.days do
			reward(day)
		end
		local last = 0
		for _, gift in Goals.gifts do
			expect(gift.minutes > last).to.equal(true)
			last = gift.minutes
			reward(gift.reward)
		end
	end)

	it("cada pase y producto tiene clave de publicación, texto y premio", function()
		for key, pass in Products.passes do
			needs("pass_" .. key)
			needs(`pass_{key}_d`)
			expect(pass.price > 0).to.equal(true)
			expect(Products.ids.passes[key]).to.be.a("number")
		end
		for key, product in Products.products do
			if not product.ad then
				needs("prod_" .. key)
				needs(`prod_{key}_d`)
			end
			expect(product.price > 0).to.equal(true)
			expect(Products.ids.products[key]).to.be.a("number")
			for _, entry in product.rewards do
				reward(entry)
			end
		end
		-- y no sobra ninguna clave
		for key in Products.ids.passes do
			expect(Products.passes[key] ~= nil).to.equal(true)
		end
		for key in Products.ids.products do
			expect(Products.products[key] ~= nil).to.equal(true)
		end
	end)

	it("las puertas cerradas se abren antes del último renacer", function()
		for _, gate in Gates.list do
			expect(gate.rebirths <= Config.Rebirth.max).to.equal(true)
		end
	end)
end
