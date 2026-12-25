--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Herding = require(script.Parent.Herding)
	local Pickups = require(script.Parent.Pickups)

	it("recargas, barro y rampa: los mismos para todos, dentro de su zona y con claves únicas", function()
		local seen: { [number]: boolean } = {}
		for turn = 71_600_000, 71_600_040 do
			for zone = 1, Config.World.zones do
				local list = Pickups.at(zone, turn)
				expect(#list).to.equal(Config.Pickups.perZone)
				expect(#Pickups.mud(zone, turn)).to.equal(Config.Pickups.mud)
				local ramp = Pickups.ramp(zone, turn)
				local spots: { any } = table.clone(list :: { any })
				table.insert(spots, Pickups.extra(zone, turn))
				table.move(Pickups.mud(zone, turn), 1, Config.Pickups.mud, #spots + 1, spots)
				table.insert(spots, ramp)
				for _, spot in spots do
					expect(math.abs(spot.x) < Config.World.laneWidth / 2 - 8).to.equal(true)
					expect(Herding.zoneAt(spot.z)).to.equal(zone)
					expect(seen[spot.key]).to.equal(nil)
					seen[spot.key] = true
				end
				for _, pickup in list do
					local z, index = Pickups.parse(pickup.key)
					expect(z).to.equal(zone)
					expect(index).to.equal(pickup.index)
				end
			end
		end
	end)

	it("dos champiñones por zona, siempre en el mismo sitio", function()
		for zone = 1, Config.World.zones do
			expect(#Pickups.bumpers(zone)).to.equal(2)
			for _, bumper in Pickups.bumpers(zone) do
				expect(Pickups.bumper(bumper.id)).to.equal(bumper)
			end
		end
	end)
end
