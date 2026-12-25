--!strict
return function()
	local Species = require(script.Parent.Species)
	local Traits = require(script.Parent.Traits)

	it("los rasgos son de especies que existen y cada zona tiene al menos dos animales con carácter", function()
		for id in Traits.byId do
			expect(Species.byId[id]).to.be.ok()
		end
		local zones: { [number]: number } = {}
		for index, species in Species.list do
			if Traits.of(index) then
				zones[species.zone] = (zones[species.zone] or 0) + 1
			end
		end
		for zone = 1, #Species.byZone do
			expect((zones[zone] or 0) >= 2).to.equal(true)
		end
	end)
end
