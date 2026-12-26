--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local DuelBook = require(script.Parent.DuelBook)
	local DuelSim = require(script.Parent.DuelSim)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local Species = require(script.Parent.Parent.Species)
	local Types = require(script.Parent.Parent.Types)

	local function book(): DuelBook.Book
		return { day = 0, paid = 0, vs = {}, week = 0, cups = 0, team = {} }
	end
	local function pet(s: string, id: number, fav: boolean?): Types.Pet
		return { s = s, z = 1, m = 1, id = id, fav = fav }
	end
	local NOW = 20000 * 86400 + 100

	describe("premios", function()
		it("10 al día, 3 contra la misma persona, y al día siguiente otra vez", function()
			local mine = book()
			DuelBook.roll(mine, NOW)
			for _ = 1, Config.Duel.perRival do
				expect(DuelBook.canPay(mine, "7")).to.equal(true)
				DuelBook.count(mine, "7")
			end
			expect(DuelBook.canPay(mine, "7")).to.equal(false)
			expect(DuelBook.canPay(mine, "8")).to.equal(true)
			for _ = mine.paid + 1, Config.Duel.daily do
				DuelBook.count(mine, nil)
			end
			expect(DuelBook.canPay(mine, "8")).to.equal(false)
			expect(DuelBook.canPay(mine, nil)).to.equal(false)
			DuelBook.roll(mine, NOW + 86400)
			expect(mine.paid).to.equal(0)
			expect(DuelBook.canPay(mine, "7")).to.equal(true)
		end)

		it("contra la casa, un tercio y sin copa", function()
			local minutes, cup = DuelBook.prize("win", false)
			expect(minutes).to.equal(3)
			expect(cup).to.equal(true)
			minutes, cup = DuelBook.prize("lose", false)
			expect(minutes).to.equal(1)
			expect(cup).to.equal(false)
			minutes, cup = DuelBook.prize("win", true)
			expect(minutes).to.be.near(1)
			expect(cup).to.equal(false)
			expect((DuelBook.prize("draw", false))).to.equal(1)
		end)

		it("las copas son de la semana, que empieza en lunes", function()
			local monday = 4 * 86400
			expect(DuelBook.week(monday)).to.equal(DuelBook.week(monday + 6 * 86400))
			expect(DuelBook.week(monday - 1) < DuelBook.week(monday)).to.equal(true)
			local mine = book()
			DuelBook.roll(mine, monday)
			mine.cups = 4
			expect(DuelBook.weekCups(mine, monday + 86400)).to.equal(4)
			expect(DuelBook.weekCups(mine, monday + 7 * 86400)).to.equal(0)
		end)

		it("cinta, corona y aura a las 1, 10 y 50 victorias", function()
			expect(DuelBook.medal(nil)).to.equal(0)
			expect(DuelBook.medal(1)).to.equal(1)
			expect(DuelBook.medal(9)).to.equal(1)
			expect(DuelBook.medal(10)).to.equal(2)
			expect(DuelBook.medal(50)).to.equal(3)
		end)
	end)

	describe("equipos", function()
		local pets = { pet("bear", 1), pet("chick", 2), pet("bunny", 3, true), pet("cow", 4) }

		it("salen puestos los del último duelo, luego los fijados y los mejores", function()
			expect(table.concat(DuelBook.defaultTeam(pets, {}, 3), ",")).to.equal("3,1,4")
			expect(table.concat(DuelBook.defaultTeam(pets, { 2, 99 }, 3), ",")).to.equal("2,3,1")
		end)

		it("sólo valen números distintos del corral", function()
			expect(DuelBook.owns(pets, { 1, 2, 3 })).to.equal(true)
			expect(DuelBook.owns(pets, { 1, 1 })).to.equal(false)
			expect(DuelBook.owns(pets, { 1, 9 })).to.equal(false)
		end)

		it("el equipo es una copia, en el orden pedido y completada", function()
			local team = DuelBook.team(pets, { 4, 99 }, 3)
			expect(team[1].id).to.equal(4)
			expect(#team).to.equal(3)
			expect(team[1] ~= pets[4]).to.equal(true)
		end)

		it("la casa siempre tiene voladores entre los que elegir, también en la zona 1", function()
			local rng = Rng.new(9)
			for _, flyer in Species.flyers do
				local house = DuelBook.houseTeam({ { s = flyer.id, z = 1, m = 1 } }, 1, rng)
				expect(Species.byId[house[1].s].air).to.equal(true)
				expect(DuelSim.quality(house[1])).to.equal(DuelSim.quality({ s = "cow", z = 1, m = 1 }))
			end
		end)

		it("la casa lleva un equipo que vale lo mismo que el tuyo", function()
			local mine: { Types.Pet } = { { s = "bear", z = 3, m = 2 }, { s = "chick", z = 1, m = 1 } }
			local rng = Rng.new(4)
			for _ = 1, 200 do
				local house = DuelBook.houseTeam(mine, 2, rng)
				expect(#house).to.equal(2)
				for index, other in house do
					expect(DuelSim.quality(other)).to.equal(DuelSim.quality(mine[index]))
					expect(Species.byId[other.s].zone <= 2).to.equal(true)
				end
			end
		end)
	end)
end
