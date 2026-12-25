--!strict
return function()
	local Cars = require(script.Parent.Parent.Cars)
	local Config = require(script.Parent.Parent.Config)
	local Parade = require(script.Parent.Parade)
	local Rng = require(script.Parent.Parent.Kit.Rng)

	it("el alcance es el mejor coche que se puede pagar", function()
		expect(Parade.reach(0)).to.equal(1)
		local last = 1
		for index, car in Cars.list do
			local reach = Parade.reach(car.price)
			expect(reach).to.equal(index)
			expect(reach >= last).to.equal(true)
			last = reach
		end
	end)

	it("nunca saca un coche especial ni nada que no exista", function()
		local rng = Rng.new(41)
		for i = 1, 5000 do
			local car, size, mutation = Parade.roll(rng, {
				reach = i % #Cars.list + 1,
				eventChance = 0.3,
				eventMutation = 3,
				mutationMult = 1,
			})
			expect(Cars.list[car] ~= nil).to.equal(true)
			expect(Cars.SPECIAL[Cars.list[car].id]).to.equal(nil)
			expect(Cars.SIZES[size] ~= nil and Cars.MUTATIONS[mutation] ~= nil).to.equal(true)
		end
	end)

	it("casi siempre saca algo cercano a lo que se puede pagar", function()
		local rng = Rng.new(42)
		local near, total = 0, 4000
		for _ = 1, total do
			local car = Parade.roll(rng, { reach = 15, eventChance = 0, eventMutation = 1, mutationMult = 1 })
			near += if car <= 15 then 1 else 0
		end
		expect(near / total > 0.6).to.equal(true)
	end)

	it("con más gente salen más coches", function()
		local last = math.huge
		for players = 1, Config.World.plots do
			local gap = Parade.interval(players)
			expect(gap < last).to.equal(true)
			last = gap
		end
		expect(Parade.interval(1)).to.equal(Config.Parade.every)
		expect(Parade.interval(Config.World.plots)).to.equal(Config.Parade.everyFull)
		expect(Parade.interval(0)).to.equal(Config.Parade.every)
	end)

	it("un coche está en la cinta sólo mientras la cruza", function()
		local life = Config.World.beltLength / Config.Parade.speed
		expect(Parade.travelled(100, 99)).to.equal(nil)
		expect(Parade.travelled(100, 100)).to.equal(0)
		expect(Parade.travelled(100, 101)).to.be.near(Config.Parade.speed, 1e-9)
		expect(Parade.travelled(100, 101 + life)).to.equal(nil)
	end)
end
