--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Layout = require(script.Parent.Layout)
	local TrackPath = require(script.Parent.TrackPath)
	local Tracks = require(script.Parent.Parent.Tracks)

	local function each(check: (path: TrackPath.Path, name: string) -> ())
		for index, track in Tracks do
			check(TrackPath.get(index), track.id)
		end
		check(Layout.ring(), "carrera")
	end

	it("ningún circuito tiene saltos ni giros bruscos entre muestras", function()
		each(function(path: TrackPath.Path)
			local count = #path.frames
			expect(path.step * count).to.be.near(path.length, 1e-6)
			for k = 1, count do
				local a, b = path.frames[k], path.frames[k % count + 1]
				local gap = (a.Position - b.Position).Magnitude
				expect(gap > path.step * 0.9 and gap < path.step * 1.05).to.equal(true)
				expect(a.LookVector:Dot(b.LookVector) > 0.9).to.equal(true)
				expect(a.UpVector:Dot(b.UpVector) > 0.9).to.equal(true)
			end
		end)
	end)

	it("cualquier distancia da la vuelta", function()
		each(function(path: TrackPath.Path)
			for _, s in { 0, 1.3, path.length - 0.01, path.length * 0.5 } do
				local a = TrackPath.at(path, s).Position
				local b = TrackPath.at(path, s + path.length * 3).Position
				expect((a - b).Magnitude < 1e-2).to.equal(true)
			end
		end)
	end)

	it("siempre caben las puertas máximas, separadas y en llano", function()
		for index in Tracks do
			local path = TrackPath.get(index)
			for count = 1, Config.Gates.maxSlots do
				local places = TrackPath.gates(path, count)
				expect(#places).to.equal(count)
				for i = 1, count do
					expect(path.flat[math.floor(places[i] / path.step + 0.5) + 1]).to.equal(true)
					if i > 1 then
						expect(places[i] - places[i - 1] >= 12).to.equal(true)
					end
					local here = TrackPath.at(path, places[i]).Position
					for j = 1, i - 1 do
						local there = TrackPath.at(path, places[j]).Position
						expect((here - there).Magnitude > Config.World.trackWidth).to.equal(true)
					end
				end
			end
		end
	end)

	it("las piruetas premian más cuanto más deprisa y todas se alcanzan", function()
		--- la velocidad máxima sin pases: mejora al tope y turbo
		local speed = Config.Upgrades.speed
		local top = Config.Lap.speed * (speed.base + speed.step * speed.max) * Config.Turbo.speed * Config.Lap.kmh
		for index in Tracks do
			local path = TrackPath.get(index)
			expect(TrackPath.stuntBonus(path, 0)).to.equal(1)
			local last = 1
			for kmh = 0, 500, 10 do
				local bonus = TrackPath.stuntBonus(path, kmh)
				expect(bonus >= last).to.equal(true)
				last = bonus
			end
			for _, stunt in path.stunts do
				expect(stunt.need <= top).to.equal(true)
			end
		end
	end)
end
