--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Sky = require(script.Parent.Sky)
	local Species = require(script.Parent.Parent.Species)

	local START = 1798020000

	it("el pronóstico siempre se cumple", function()
		for hour = 0, 40 do
			local now = START + hour * 1234
			for _, weather in Sky.forecast(now, 3) do
				expect(weather.startsAt > now).to.equal(true)
				local real = Sky.at(weather.startsAt)
				expect(real ~= nil and real.id).to.equal(weather.id)
				expect(Sky.at(weather.endsAt)).to.equal(nil)
			end
		end
	end)

	it("en un día salen todos los climas, y los raros menos", function()
		local count: { [string]: number } = {}
		for slot = 0, 3 * 288 do
			local weather = Sky.at(START + slot * Sky.SLOT)
			if weather then
				count[weather.id] = (count[weather.id] or 0) + 1
			end
		end
		for _, kind in Sky.KINDS do
			expect((count[kind.id] or 0) > 0).to.equal(true)
			expect(Species.MUTATION_INDEX[kind.mutation]).to.be.a("number")
		end
		expect(count.golden > count.eclipse).to.equal(true)
	end)

	it("Nyx viene cada diez minutos en punto y nunca se salta una", function()
		local n = Config.Nyx
		local last = 0
		for now = START, START + 4000, 7 do
			local at = Sky.nyxAt(now)
			expect(at % n.every).to.equal(n.offset)
			expect(now < at + n.duration).to.equal(true)
			expect(at - now <= n.every).to.equal(true)
			expect(at >= last).to.equal(true)
			last = at
		end
	end)
end
