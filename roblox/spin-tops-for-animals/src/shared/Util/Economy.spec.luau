--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Economy = require(script.Parent.Economy)
	local Species = require(script.Parent.Parent.Species)
	local Tops = require(script.Parent.Parent.Tops)
	local Types = require(script.Parent.Parent.Types)

	local function profile(changes: { [string]: any }?): Types.Profile
		local base: any = {
			version = 1,
			cash = 0,
			gems = 0,
			power = 0,
			spin = 0,
			magnet = 0,
			pen = 0,
			top = "wood",
			tops = { wood = true },
			pets = {},
			zone = 1,
			wall = 0,
			start = 1,
			index = {},
			indexZones = {},
			perks = { cash = 0, power = 0, bounty = 0, offline = 0 },
			rebirths = 0,
			nyxWins = 0,
			auto = false,
			step = 1,
			stats = {},
			lastSeen = 0,
		}
		for key, value in (changes or {}) :: { [string]: any } do
			base[key] = value
		end
		return base
	end
	local function finite(n: number): boolean
		return n == n and n < math.huge and n > 0
	end

	describe("mejoras", function()
		for _, kind in { "power", "spin", "magnet", "pen" } do
			it(kind .. ": cada nivel cuesta más y vale más", function()
				local cost, value = -1, -1
				for level = 0, Economy.upgradeMax(kind) - 1 do
					local nextCost, nextValue = Economy.upgradeCost(kind, level), Economy.upgradeValue(kind, level)
					expect(finite(nextCost)).to.equal(true)
					expect(nextCost > cost).to.equal(true)
					expect(nextValue > value).to.equal(true)
					cost, value = nextCost, nextValue
				end
			end)
		end

		it("la primera mejora se paga con un par de lanzamientos", function()
			expect(Economy.upgradeCost("power", 0) <= 20).to.equal(true)
		end)
	end)

	describe("animales", function()
		it("matriz completa: especie × tamaño × mutación siempre da cifras sanas", function()
			local seen = 0
			for index, species in Species.list do
				local last = 0
				for size in Species.SIZES do
					for mutation in Species.MUTATIONS do
						local hp = Economy.animalHp(index, size, mutation, species.zone)
						local income = Economy.petIncome({ s = species.id, z = size, m = mutation })
						expect(finite(hp) and finite(income)).to.equal(true)
						seen += 1
					end
					-- más grande = más ingreso, siempre
					local plain = Economy.petIncome({ s = species.id, z = size, m = 1 })
					expect(plain > last).to.equal(true)
					last = plain
				end
			end
			expect(seen).to.equal(#Species.list * #Species.SIZES * #Species.MUTATIONS)
		end)

		it("una especie desconocida no da dinero ni rompe nada", function()
			expect(Economy.petIncome({ s = "unicornio", z = 1, m = 1 })).to.equal(0)
		end)

		it("el combo tiene tope", function()
			expect(Economy.bounty(10, 1, 0)).to.be.near(10 * Config.Animals.bountySeconds)
			expect(Economy.bounty(10, 500, 0)).to.be.near(10 * Config.Animals.bountySeconds * Config.Animals.comboMax)
		end)
	end)

	describe("progreso", function()
		it("muros y renaceres crecen siempre", function()
			for zone = 2, Config.World.zones do
				expect(Economy.wallHp(zone) > Economy.wallHp(zone - 1)).to.equal(true)
			end
			for rebirths = 1, Config.Rebirth.max do
				expect(Economy.rebirthCost(rebirths) > Economy.rebirthCost(rebirths - 1)).to.equal(true)
				expect(Economy.rebirthZone(rebirths) <= Config.World.zones).to.equal(true)
			end
		end)

		it("el álbum suma especies y variantes sin contarlas dos veces", function()
			expect(Economy.indexBonus({})).to.equal(1)
			local bonus = Economy.indexBonus({
				chick = { ["1_1"] = true, ["2_1"] = true },
				bunny = { ["1_1"] = true },
			} :: { [string]: { [string]: boolean } })
			expect(bonus).to.be.near(1 + 2 * Config.Index.perSpecies + Config.Index.perVariant, 1e-9)
		end)

		it("renacer mejora el dinero y la fuerza", function()
			local before, after = profile(), profile({ rebirths = 1 })
			expect(Economy.cashMultiplier(after) > Economy.cashMultiplier(before)).to.equal(true)
			expect(Economy.stats(after, 1).power > Economy.stats(before, 1).power).to.equal(true)
			expect(Economy.slots(after, 0)).to.equal(Economy.slots(before, 0) + 1)
		end)

		it("todas las peonzas dan una tirada válida y ninguna es peor que la de madera", function()
			local base = Economy.stats(profile(), 1)
			for _, top in Tops.list do
				local stats = Economy.stats(profile({ top = top.id }), 1)
				for _, value in stats :: any do
					expect(value == value and value >= 0 and value < math.huge).to.equal(true)
				end
				expect(stats.power >= base.power).to.equal(true)
				expect(stats.crit <= 1).to.equal(true)
			end
		end)
	end)
end
