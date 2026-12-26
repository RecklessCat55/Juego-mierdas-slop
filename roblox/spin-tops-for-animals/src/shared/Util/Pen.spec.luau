--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Economy = require(script.Parent.Economy)
	local Pen = require(script.Parent.Pen)
	local Species = require(script.Parent.Parent.Species)
	local Types = require(script.Parent.Parent.Types)

	local function pet(s: string, z: number?, m: number?, id: number?, fav: boolean?): Types.Pet
		return { s = s, z = z or 1, m = m or 1, id = id, fav = fav }
	end
	local function has(list: { Types.Pet }, wanted: Types.Pet): boolean
		return table.find(list, wanted) ~= nil
	end

	describe("fijados", function()
		it("un fijado malo aguanta 500 cazas mejores", function()
			local bad = pet("chick", 1, 1, 1, true)
			local pets = { bad, pet("chick"), pet("chick") }
			for i = 1, 500 do
				local catch = pet(Species.list[1 + i % #Species.list].id, 1 + i % 4, 1 + i % 7, i + 1)
				local _, out = Economy.placePet(pets, catch, 3)
				expect(out ~= bad).to.equal(true)
			end
			expect(has(pets, bad)).to.equal(true)
			expect(#pets).to.equal(3)
		end)

		it("con todo fijado no entra nadie y no sale nadie", function()
			local pets = { pet("chick", 1, 1, 1, true), pet("bunny", 1, 1, 2, true) }
			local stays, out = Economy.placePet(pets, pet("bear", 4, 7), 2)
			expect(stays).to.equal(false)
			expect(out).never.to.be.ok()
			expect(#pets).to.equal(2)
		end)

		it("fijar no castiga: gana como mínimo lo del peor sin fijar", function()
			local bad, mid, good = pet("chick", 1, 1, 1, true), pet("bunny", 2), pet("bear", 3)
			local incomes = Economy.penIncomes({ good, mid, bad })
			expect(incomes[1]).to.equal(Economy.petIncome(good))
			expect(incomes[2]).to.equal(Economy.petIncome(mid))
			expect(incomes[3]).to.equal(Economy.petIncome(mid))
			-- sin nadie más, lo suyo; y uno bueno fijado nunca baja
			expect(Economy.penIncomes({ bad })[1]).to.equal(Economy.petIncome(bad))
			local top = pet("bear", 4, 7, 9, true)
			expect(Economy.penIncomes({ top, mid })[1]).to.equal(Economy.petIncome(top))
		end)

		it("3 al empezar, +1 cada 2 renaceres hasta 8 y siempre menos que los sitios", function()
			local slots = Economy.upgradeValue("pen", 0)
			expect(Economy.favLimit(0, slots)).to.equal(3)
			expect(Economy.favLimit(1, slots)).to.equal(3)
			expect(Economy.favLimit(2, slots)).to.equal(4)
			expect(Economy.favLimit(10, 24)).to.equal(8)
			expect(Economy.favLimit(60, 24)).to.equal(8)
			expect(Economy.favLimit(60, 5)).to.equal(4)
			for rebirths = 0, Config.Rebirth.max do
				local least = slots + math.min(Config.Rebirth.maxSlots, rebirths)
				expect(Economy.favLimit(rebirths, least) < least).to.equal(true)
			end
		end)
	end)

	describe("casita", function()
		it("quien sale del corral va a la casita", function()
			local worst = pet("chick", 1, 1, 1)
			local pets, lodge = { pet("bunny", 1, 1, 2), worst }, {}
			local stays, out = Economy.placePet(pets, pet("bear", 1, 1, 3), 2)
			expect(stays).to.equal(true)
			expect(out).to.equal(worst)
			expect(Pen.toLodge(pets, lodge, out :: Types.Pet, 60)).never.to.be.ok()
			expect(lodge[1]).to.equal(worst)
		end)

		it("llena, se vende el que menos vale, nunca un raro ni el único de su especie", function()
			local rare, only = pet("chick", 1, 2, 1), pet("bunny", 1, 1, 2)
			local cheap, dear = pet("chick", 1, 1, 3), pet("chick", 3, 1, 4)
			local lodge = { rare, only, cheap, dear }
			local newcomer = pet("chick", 2, 1, 5)
			expect(Pen.toLodge({}, lodge, newcomer, 4)).to.equal(cheap)
			expect(#lodge).to.equal(4)
			expect(has(lodge, newcomer) and has(lodge, rare) and has(lodge, only)).to.equal(true)
		end)

		it("si sólo quedan protegidos se vende el recién llegado", function()
			local lodge = { pet("chick", 1, 2, 1), pet("bunny", 1, 1, 2), pet("piggy", 4, 1, 3) }
			local newcomer = pet("chick", 1, 1, 4)
			expect(Pen.toLodge({}, lodge, newcomer, 3)).to.equal(newcomer)
			expect(#lodge).to.equal(3)
			expect(has(lodge, newcomer)).to.equal(false)
		end)

		it("rebosada tras renacer no se vacía de golpe: sale uno por cada uno que llega", function()
			local lodge: { Types.Pet } = {}
			for i = 1, 70 do
				table.insert(lodge, pet("chick", 1, 1, i))
			end
			expect(Pen.toLodge({}, lodge, pet("chick", 2, 1, 71), 60)).to.be.ok()
			expect(#lodge).to.equal(70)
		end)

		it("los de una zona cerrada duermen", function()
			local far = pet(Species.byZone[5][1].id)
			expect(Pen.awake(far, 4)).to.equal(false)
			expect(Pen.awake(far, 5)).to.equal(true)
		end)
	end)

	describe("renacer", function()
		it("se quedan los fijados y se completa con los mejores", function()
			local fav = pet("chick", 1, 1, 1, true)
			local a, b, c, d = pet("bear", 3), pet("bear", 2), pet("bear", 1), pet("bunny")
			local stay, leave = Pen.split({ a, b, c, d, fav }, 3)
			expect(#stay).to.equal(3)
			expect(has(stay, fav) and has(stay, a) and has(stay, b)).to.equal(true)
			expect(#leave).to.equal(2)
			expect(has(leave, c) and has(leave, d)).to.equal(true)
		end)

		it("con más fijados que sitios de relleno se quedan todos ellos y nadie más", function()
			local pets = { pet("bear", 3) }
			for i = 1, 5 do
				table.insert(pets, pet("chick", 1, 1, i, true))
			end
			local stay, leave = Pen.split(pets, 3)
			expect(#stay).to.equal(5)
			expect(#leave).to.equal(1)
		end)
	end)

	describe("datos", function()
		it("reparte números a quien no lo tiene o lo repite, sin perder a nadie", function()
			local pets = { pet("chick", 1, 1, 7), pet("bunny"), pet("chick", 1, 1, 7) }
			local lodge = { pet("bear", 1, 1, 7), pet("fox", 1, 1, -2), pet("cow", 1, 1, 0.5) }
			local seq = Pen.repair(pets, lodge, 3)
			local seen: { [number]: boolean } = {}
			for _, list in { pets, lodge } do
				for _, one in list do
					local id = one.id :: number
					expect(seen[id]).never.to.be.ok()
					expect(id >= 1 and id % 1 == 0 and id <= seq).to.equal(true)
					seen[id] = true
				end
			end
			expect(#pets).to.equal(3)
			expect(#lodge).to.equal(3)
			expect(pets[1].id).to.equal(7)
		end)

		it("un corazón en la casita vuelve al corral", function()
			local lost = pet("bear", 1, 1, 2, true)
			local pets, lodge = { pet("chick", 1, 1, 1) }, { lost }
			Pen.repair(pets, lodge, 2)
			expect(has(pets, lost)).to.equal(true)
			expect(#lodge).to.equal(0)
		end)
	end)
end
