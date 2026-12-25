--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Herding = require(script.Parent.Herding)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local Species = require(script.Parent.Parent.Species)

	it("nadie se sale de su zona ni del campo, pase el tiempo que pase", function()
		local half = Config.World.laneWidth / 2
		for seed = 1, 400 do
			local zone = seed % Config.World.zones + 1
			for _, now in { 0, 17.3, 1e5 + seed, 1.79e9 + seed * 7.7 } do
				local x, z = Herding.at(seed, zone, now)
				expect(math.abs(x) < half).to.equal(true)
				expect(Herding.zoneAt(z)).to.equal(zone)
			end
		end
	end)

	it("servidor y cliente calculan la misma posición", function()
		local x1, z1 = Herding.at(314, 3, 1.79e9 + 0.25)
		local x2, z2 = Herding.at(314, 3, 1.79e9 + 0.25)
		expect(x1).to.equal(x2)
		expect(z1).to.equal(z2)
		-- y se mueven despacio: 0,1 s de desfase entre relojes no se nota
		local x3, z3 = Herding.at(314, 3, 1.79e9 + 0.35)
		expect(math.abs(x3 - x1) < 0.5 and math.abs(z3 - z1) < 0.5).to.equal(true)
	end)

	it("cada zona saca sólo sus especies (y secretos de la siguiente)", function()
		local rng = Rng.new(5)
		for zone = 1, Config.World.zones do
			for _ = 1, 150 do
				local index, size, mutation = Herding.roll(
					rng,
					zone,
					{ weatherChance = 0.3, weatherMutation = 3, needsStar = false, mutationMult = 1 }
				)
				local species = Species.list[index]
				local ok = species.zone == zone or (species.zone == zone + 1 and species.rarity == "Secret")
				expect(ok).to.equal(true)
				expect(Species.SIZES[size] ~= nil and Species.MUTATIONS[mutation] ~= nil).to.equal(true)
			end
		end
	end)

	it("con mal tiempo aparecen mutaciones con su probabilidad", function()
		local rng = Rng.new(11)
		local found = 0
		for _ = 1, 4000 do
			local _, _, mutation =
				Herding.roll(rng, 1, { weatherChance = 0.25, weatherMutation = 3, needsStar = false, mutationMult = 1 })
			if mutation == 3 then
				found += 1
			end
		end
		expect(found / 4000).to.be.near(0.25, 0.03)
	end)

	it("el empujón va y vuelve igual en servidor y cliente", function()
		Herding.reset()
		local value = Herding.pack(3.5, 4)
		local dx, dz, instant = Herding.unpack(value)
		expect(dx).to.equal(3.5)
		expect(dz).to.equal(4)
		expect(instant).to.equal(false)
		local now = 1.79e9
		local x0, z0 = Herding.at(5, 2, now + Herding.SLIDE)
		Herding.push(5, 2, value, now)
		local x1, z1 = Herding.at(5, 2, now + Herding.SLIDE)
		expect(x1 - x0).to.be.near(3.5, 1e-3)
		expect(z1 - z0).to.be.near(4, 1e-3)
		expect((Herding.offset(5, 2, now + Herding.HOLD + Herding.RETURN + 0.1))).to.equal(0)
		Herding.forget(5, 2)
		expect((Herding.offset(5, 2, now + Herding.SLIDE))).to.equal(0)
	end)

	it("los animales llegan en manadas, sin repetir asiento", function()
		local rng = Rng.new(3)
		local seeds: { number } = {}
		local seen: { [number]: boolean } = {}
		local herds: { [number]: number } = {}
		for index = 1, 16 do
			seeds[index] = Herding.seat(rng, seeds, 1)
			local seat = seeds[index] % 64
			expect(seen[seat]).to.equal(nil)
			seen[seat] = true
			if seat < 20 then
				herds[seat // 5] = (herds[seat // 5] or 0) + 1
			end
		end
		local big = 0
		for _, count in herds do
			expect(count <= 5).to.equal(true)
			big += if count >= 3 then 1 else 0
		end
		expect(big >= 3).to.equal(true)
	end)
end
