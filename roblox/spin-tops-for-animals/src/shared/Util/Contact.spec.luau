--!strict
return function()
	local AnimalArt = require(script.Parent.Parent.Art.AnimalArt)
	local Contact = require(script.Parent.Contact)
	local Species = require(script.Parent.Parent.Species)
	local TopArt = require(script.Parent.Parent.Art.TopArt)
	local Tops = require(script.Parent.Parent.Tops)

	--- Medio ancho en planta, calculado aparte: cada pieza como sus tres ejes girados.
	local function extent(piece: any): (number, number, number, number)
		local turn = piece.r or Vector3.new(0, 0, 0)
		local frame = CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
		local half = piece.z / 2
		local axes = {
			frame * Vector3.new(half.X, 0, 0),
			frame * Vector3.new(0, half.Y, 0),
			frame * Vector3.new(0, 0, half.Z),
		}
		local ex = math.abs(axes[1].X) + math.abs(axes[2].X) + math.abs(axes[3].X)
		local ez = math.abs(axes[1].Z) + math.abs(axes[2].Z) + math.abs(axes[3].Z)
		return piece.p.X - ex, piece.p.X + ex, piece.p.Z - ez, piece.p.Z + ez
	end

	it("el radio de las 66 especies es el de su cuerpo (colas y orejas no cuentan)", function()
		local wrong: { string } = {}
		for index, species in Species.list do
			local pieces = AnimalArt.pieces(species, 1)
			local biggest = 0
			for _, piece in pieces do
				if (piece.t or 0) < 0.5 then
					biggest = math.max(biggest, piece.z.X * piece.z.Y * piece.z.Z)
				end
			end
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, piece in pieces do
				-- el cuerpo: las piezas de al menos el 15 % de la mayor
				if (piece.t or 0) < 0.5 and piece.z.X * piece.z.Y * piece.z.Z >= biggest * 0.15 then
					local a, b, c, d = extent(piece)
					x0, x1 = math.min(x0, a), math.max(x1, b)
					z0, z1 = math.min(z0, c), math.max(z1, d)
				end
			end
			local drawn = (x1 - x0 + z1 - z0) / 4 * Contact.ANIMAL_SCALE
			local got = Contact.animalRadius(index, 1) / Species.SIZES[1].scale
			if math.abs(got - drawn) > drawn * 0.1 then
				table.insert(wrong, `{species.id}: {got} frente a {drawn}`)
			end
		end
		expect(#Species.list).to.equal(66)
		expect(table.concat(wrong, "\n")).to.equal("")
	end)

	it("el radio de cada peonza cubre lo que se pinta y no más", function()
		for _, top in Tops.list do
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for _, piece in TopArt.pieces(top.id) do
				local a, b, c, d = extent(piece)
				x0, x1 = math.min(x0, a), math.max(x1, b)
				z0, z1 = math.min(z0, c), math.max(z1, d)
			end
			local half = math.max(x1 - x0, z1 - z0) / 2 * Contact.TOP_SCALE
			local radius = Contact.topRadius(top.id)
			expect(radius >= half * 0.85 and radius <= half * 1.25).to.equal(true)
		end
	end)

	it("sweep para en el borde, no en el centro", function()
		local x, z, f = Contact.sweep(0, 0, 0, 10, 0, 8, 3)
		expect(x).to.equal(0)
		expect(z).to.be.near(5, 1e-6)
		expect(f).to.be.near(0.5, 1e-6)
		expect((Contact.sweep(0, 0, 0, 2, 0, 8, 3))).to.equal(nil)
		expect((Contact.sweep(0, 6, 0, 2, 0, 8, 3))).to.equal(nil)
	end)
end
