--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Herding = require(script.Parent.Herding)
	local Timeline = require(script.Parent.Timeline)
	local Types = require(script.Parent.Parent.Types)

	it("lo que sale es lo que entró (con la precisión prometida)", function()
		local far = Herding.zoneStart(Config.World.zones) + Config.World.zoneLength
		local events: { Types.RunEvent } = {
			{ t = 0, kind = 1, id = 0, x = -60, z = 0, value = 0 },
			{ t = 12.34, kind = 3, id = 4000000000, x = 59.97, z = far, value = 1.5e30 },
			{ t = 600, kind = 10, id = 7, x = 0.03, z = 100.5, value = 12 },
		}
		local out = Timeline.decode(Timeline.encode(events))
		expect(#out).to.equal(#events)
		for index, event in events do
			expect(out[index].kind).to.equal(event.kind)
			expect(out[index].id).to.equal(event.id)
			expect(out[index].t).to.be.near(event.t, 0.006)
			expect(out[index].x).to.be.near(event.x, 0.02)
			expect(out[index].z).to.be.near(event.z, 0.02)
			expect(out[index].value / math.max(1, event.value)).to.be.near(event.value / math.max(1, event.value), 1e-4)
		end
	end)

	it("una tirada vacía no rompe nada", function()
		expect(#Timeline.decode(Timeline.encode({}))).to.equal(0)
	end)
end
