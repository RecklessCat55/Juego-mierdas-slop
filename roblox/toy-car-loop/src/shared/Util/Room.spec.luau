--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local Room = require(script.Parent.Room)

	local R = Config.Race
	local START = 1800000000

	it("pasa algo un rato de cada tramo, lo mismo de principio a fin", function()
		local rng = Rng.new(31)
		for _ = 1, 500 do
			local slot = math.floor(START / Room.SLOT) + rng:int(0, 100000)
			local begin = slot * Room.SLOT
			local first = Room.at(begin)
			expect(first ~= nil).to.equal(true)
			if first then
				local later = Room.at(begin + rng:range(0, Room.ACTIVE - 1))
				expect(later ~= nil and later.id == first.id).to.equal(true)
				expect(Room.byId[first.id] ~= nil).to.equal(true)
			end
			expect(Room.at(begin + Room.ACTIVE)).to.equal(nil)
		end
	end)

	it("el pronóstico acierta", function()
		for _, event in Room.forecast(START, 20) do
			local real = Room.at(event.startsAt)
			expect(event.startsAt > START).to.equal(true)
			expect(real ~= nil and real.id == event.id).to.equal(true)
		end
	end)

	it("todo llega a salir", function()
		local seen: { [string]: boolean } = {}
		for _, event in Room.forecast(START, 300) do
			seen[event.id] = true
		end
		for _, kind in Room.KINDS do
			expect(seen[kind.id]).to.equal(true)
		end
	end)

	it("la carrera sale cada diez minutos, y en curso dice la suya", function()
		local last = 0
		for now = START, START + 3 * R.every, 1 do
			local goAt = Room.raceAt(now)
			expect((goAt - R.offset) % R.every).to.equal(0)
			expect(goAt >= last).to.equal(true)
			expect(now < goAt + R.duration and goAt - now <= R.every).to.equal(true)
			last = goAt
		end
	end)
end
