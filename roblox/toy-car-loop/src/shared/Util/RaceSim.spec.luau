--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Layout = require(script.Parent.Layout)
	local RaceSim = require(script.Parent.RaceSim)

	local length = Layout.ring().length

	it("los objetos nunca cierran los tres carriles", function()
		for seed = 1, 400 do
			local rows: { [number]: { [number]: boolean } } = {}
			local last = 0
			for _, item in RaceSim.items(seed, length) do
				expect(item.lane >= -1 and item.lane <= 1 and item.lane % 1 == 0).to.equal(true)
				expect(item.s >= last and item.s < length).to.equal(true)
				last = item.s
				local row = rows[item.s] or {}
				rows[item.s] = row
				expect(row[item.lane]).to.equal(nil)
				row[item.lane] = true
			end
			for _, row in rows do
				expect(row[-1] and row[0] and row[1]).never.to.equal(true)
			end
		end
	end)

	it("la misma semilla da la misma pista", function()
		local a, b = RaceSim.items(1234, length), RaceSim.items(1234, length)
		expect(#a).to.equal(#b)
		for index, item in a do
			expect(b[index].s == item.s and b[index].lane == item.lane and b[index].boost == item.boost).to.equal(true)
		end
	end)

	it("se pisa una vez por vuelta, sólo en su carril", function()
		local items: { RaceSim.Item } = { { s = 100, lane = 0, boost = true } }
		expect(RaceSim.hit(items, length, 90, 110, 0)).to.equal(items[1])
		expect(RaceSim.hit(items, length, 100, 110, 0)).to.equal(nil)
		expect(RaceSim.hit(items, length, 90, 110, 1)).to.equal(nil)
		expect(RaceSim.hit(items, length, 110, length + 99, 0)).to.equal(nil)
		expect(RaceSim.hit(items, length, 110, length + 101, 0)).to.equal(items[1])
	end)

	it("Nyx aprieta si va detrás y afloja si va delante, sin pasarse", function()
		local R = Config.Race
		expect(RaceSim.nyxRate(0, 100) > RaceSim.nyxRate(100, 0)).to.equal(true)
		expect(RaceSim.nyxRate(0, 1e6)).to.equal(R.nyxMax)
		expect(RaceSim.nyxRate(1e6, 0)).to.equal(R.nyxMin)
	end)

	it("sin turbo no se la alcanza; encadenando turbos sí", function()
		expect(RaceSim.rate(1, 1) < Config.Race.nyxMin).to.equal(true)
		expect(RaceSim.rate(Config.Turbo.speed, 1) > Config.Race.nyxMax).to.equal(true)
	end)
end
