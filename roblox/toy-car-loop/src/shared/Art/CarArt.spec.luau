--!strict
--[[ Los 36 coches con sus seis acabados: presupuesto, medidas, cara, ruedas y grupos. ]]
return function()
	local CarArt = require(script.Parent.CarArt)
	local Cars = require(script.Parent.Parent.Cars)

	--- piezas del modelo entero por rareza (docs/COCHES.md); el ligero, 14
	local FULL = { 30, 30, 38, 38, 46, 46 }
	local LIGHT = 14
	--- los ya rehechos, que se pueden fusionar: al rehacer otro, añadirlo aquí
	local REDONE = { "woody", "sneaker", "duck", "burger", "shark", "melon", "rocket", "dragon", "nyx" }

	--- medio tamaño de la caja que ocupa una pieza, contando su forma y su giro
	local function reach(piece: any): Vector3
		local turn = piece.r or Vector3.zero
		local frame = CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
		local _, _, _, a, b, c, d, e, f, g, h, i = frame:GetComponents()
		local half = piece.z / 2
		local function along(x: number, y: number, z: number): number
			if piece.s == "egg" then
				return math.sqrt((x * half.X) ^ 2 + (y * half.Y) ^ 2 + (z * half.Z) ^ 2)
			elseif piece.s == "ball" then
				return math.min(half.X, half.Y, half.Z)
			elseif piece.s == "cyl" then
				return math.abs(x) * half.X + math.min(half.Y, half.Z) * math.sqrt(math.max(0, 1 - x * x))
			end
			return math.abs(x) * half.X + math.abs(y) * half.Y + math.abs(z) * half.Z
		end
		return Vector3.new(along(a, b, c), along(d, e, f), along(g, h, i))
	end

	local function each(check: (car: Cars.Car, mutation: number, full: { any }, light: { any }) -> ())
		for _, car in Cars.list do
			for mutation = 1, #Cars.MUTATIONS do
				check(car, mutation, CarArt.pieces(car.id, mutation), CarArt.pieces(car.id, mutation, true))
			end
		end
	end

	describe("CarArt", function()
		it("respeta el presupuesto y el ligero nunca tiene más", function()
			each(function(car, _, full, light)
				local limit = FULL[(car.tier - 1) // 6 + 1]
				if #full > limit or #light > LIGHT or #light > #full then
					error(`{car.id}: {#full}/{limit} enteras, {#light}/{LIGHT} ligeras`)
				end
			end)
		end)

		it("no se sale de las medidas", function()
			each(function(car, _, full)
				for _, piece in full do
					local half = reach(piece)
					local low, high = piece.p - half, piece.p + half
					if math.max(-low.X, high.X) > 3.45 or high.Y > 7.35 or low.Y < -0.05 then
						error(`{car.id}: {low} a {high}`)
					end
					-- el cuerno del unicornio, aún sin rehacer, llega a 5,74 por el morro
					if math.max(-low.Z, high.Z) > 5.8 then
						error(`{car.id} es demasiado largo: {low.Z} a {high.Z}`)
					end
				end
			end)
		end)

		it("siempre tiene cara y cuatro ruedas, y ningún óvalo es Neon", function()
			each(function(car, _, full, light)
				for _, list in { full, light } do
					local face, wheels = 0, 0
					for _, piece in list do
						if piece.n == "Eye" or piece.n == "Pupil" or piece.n == "Mouth" then
							face += 1
						elseif piece.n == "Wheel" then
							wheels += 1
						end
						if piece.s == "egg" and piece.m == Enum.Material.Neon then
							error(`{car.id}: óvalo de Neon`)
						end
					end
					if face == 0 or wheels ~= 4 then
						error(`{car.id}: {face} piezas de cara, {wheels} ruedas`)
					end
				end
			end)
		end)

		it("los rehechos se pueden fusionar: cara, corona, cola, ruedas y anclajes", function()
			for _, id in REDONE do
				local found: { [string]: boolean } = {}
				for _, piece in CarArt.pieces(id, 1) do
					found[piece.g or "body"] = true
				end
				for _, group in { "body", "face", "crown", "tail", "wheel" } do
					if not found[group] then
						error(`{id}: sin grupo {group}`)
					end
				end
				local mount = CarArt.mount(id)
				expect(mount.roof).to.be.ok()
				expect(mount.rear).to.be.ok()
				expect(mount.flank.X > 0).to.equal(true)
				expect(mount.nose.Z < 0).to.equal(true)
				expect(mount.width > 0).to.equal(true)
			end
		end)
	end)
end
