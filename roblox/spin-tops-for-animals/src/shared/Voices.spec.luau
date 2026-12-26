--!strict
return function()
	local Species = require(script.Parent.Species)
	local Voices = require(script.Parent.Voices)

	it("las 66 especies tienen su familia, y no sobra ni una familia", function()
		local used: { [string]: boolean } = {}
		expect(#Species.list).to.equal(66)
		for index, species in Species.list do
			local family = Voices.familyOf(species.id)
			if not family then
				error(`«{species.id}» no tiene voz`)
			end
			used[family] = true
			local voice = Voices.of(index, 1)
			expect(voice.family).to.equal(family)
			expect(Voices.HIT[voice.material]).to.be.a("string")
		end
		for _, family in Voices.FAMILIES do
			expect(used[family]).to.equal(true)
		end
	end)

	it("cuanto más grande el ejemplar, más grave, y siempre dentro de lo que se entiende", function()
		for index in Species.list do
			local before = math.huge
			for size = 1, #Species.SIZES do
				local pitch = Voices.of(index, size).pitch
				expect(pitch < before or pitch == 0.55).to.equal(true)
				expect(pitch >= 0.55 and pitch <= 1.2).to.equal(true)
				before = pitch
			end
		end
		expect(Voices.of(Species.indexOf.chick, 1).pitch > Voices.of(Species.indexOf.space_whale, 1).pitch).to.equal(
			true
		)
	end)

	it("el material es lo que se ve tocar, y lo desconocido no rompe nada", function()
		expect(Voices.of(Species.indexOf.turtle, 1).material).to.equal("shell")
		expect(Voices.of(Species.indexOf.gummy_bear, 1).material).to.equal("jelly")
		expect(Voices.of(Species.indexOf.robo_rex, 1).material).to.equal("metal")
		expect(Voices.of(Species.indexOf.cow, 1).material).to.equal("flesh")
		local unknown = Voices.of(999, 9)
		expect(unknown.material).to.equal("flesh")
		expect(unknown.pitch).to.equal(1)
	end)
end
