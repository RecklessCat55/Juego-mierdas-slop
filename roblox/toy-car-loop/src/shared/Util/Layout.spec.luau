--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Layout = require(script.Parent.Layout)

	local W = Config.World

	it("las parcelas no se pisan, ni pisan el desfile, y caben en la habitación", function()
		for i = 1, W.plots do
			local a = Layout.plot(i).Position
			expect(math.abs(a.X) - W.plotDepth / 2 > W.beltWidth / 2).to.equal(true)
			expect(math.abs(a.X) + W.plotDepth / 2 < W.room.X / 2).to.equal(true)
			expect(math.abs(a.Z) + W.plotWidth / 2 < W.room.Z / 2).to.equal(true)
			for j = i + 1, W.plots do
				local b = Layout.plot(j).Position
				expect(math.abs(a.X - b.X) >= W.plotDepth or math.abs(a.Z - b.Z) >= W.plotWidth).to.equal(true)
			end
		end
	end)

	it("cada meta mira al desfile y ahí aparece su dueño", function()
		for i = 1, W.plots do
			local plot = Layout.plot(i)
			expect(math.abs((plot.Position + plot.LookVector).X) < math.abs(plot.Position.X)).to.equal(true)
			local spawn = Layout.spawn(i).Position
			expect(math.abs(spawn.X) < math.abs(plot.Position.X)).to.equal(true)
		end
	end)

	it("los coches de una pista salen en puntos distintos de la vuelta", function()
		local seen: { [number]: boolean } = {}
		for slot = 1, 12 do
			local spot = Layout.spot(slot)
			expect(spot >= 0 and spot < 1).to.equal(true)
			expect(seen[spot]).to.equal(nil)
			seen[spot] = true
		end
	end)

	it("la cinta cruza el centro de punta a punta", function()
		expect(Layout.belt(0).Position.Z).to.be.near(-W.beltLength / 2, 1e-4)
		expect(Layout.belt(W.beltLength).Position.Z).to.be.near(W.beltLength / 2, 1e-4)
		expect(Layout.belt(W.beltLength / 3).Position.X).to.equal(0)
	end)

	it("los tres carriles de la carrera van separados y por encima de las parcelas", function()
		for _, s in { 0, 100, 700 } do
			local left, mid = Layout.racer(s, -1).Position, Layout.racer(s, 0).Position
			expect((left - mid).Magnitude).to.be.near(W.laneWidth, 1e-3)
			expect(mid.Y > 20).to.equal(true)
		end
	end)
end
