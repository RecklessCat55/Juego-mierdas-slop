--!strict
return function()
	local Cars = require(script.Parent.Parent.Cars)
	local Loc = require(script.Parent.Parent.Kit.Loc)
	local Names = require(script.Parent.Names)
	local Strings = require(script.Parent.Parent.Strings)

	local function inLocale(locale: string, check: () -> ())
		Loc.add(Strings)
		local before = Loc.locale()
		Loc.setLocale(locale)
		check()
		Loc.setLocale(before)
	end

	it("junta acabado, modelo y tamaño", function()
		inLocale("en-us", function()
			expect(Names.car("duck", 1, 1)).to.equal("Quackmobile")
			expect(Names.car("duck", 3, 2)).to.equal("🌟 Quackmobile GIANT")
		end)
		inLocale("es-es", function()
			expect(Names.car("duck", 2, 1)).to.equal("Patomóvil GRANDE")
		end)
	end)

	it("todo coche, tamaño y acabado tiene nombre, sin claves sueltas", function()
		for _, locale in { "en-us", "es-es", "pt-br" } do
			inLocale(locale, function()
				for _, car in Cars.list do
					for size = 1, #Cars.SIZES do
						for mutation = 1, #Cars.MUTATIONS do
							local name = Names.car(car.id, size, mutation)
							expect(string.find(name, "car_", 1, true) or string.find(name, "size_", 1, true)).to.equal(
								nil
							)
						end
					end
				end
			end)
		end
	end)
end
