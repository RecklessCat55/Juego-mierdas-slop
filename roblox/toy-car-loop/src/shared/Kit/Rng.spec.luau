--!strict
return function()
	local Rng = require(script.Parent.Rng)

	it("la misma semilla da siempre lo mismo", function()
		local a, b = Rng.new(42), Rng.new(42)
		for _ = 1, 200 do
			expect(a:next()).to.equal(b:next())
		end
		expect(Rng.new(1):next() ~= Rng.new(2):next()).to.equal(true)
	end)

	it("los números caen dentro del rango y lo cubren", function()
		local rng = Rng.new(9)
		local low, high = false, false
		for _ = 1, 3000 do
			local n = rng:int(1, 6)
			expect(n >= 1 and n <= 6 and n == math.floor(n)).to.equal(true)
			low = low or n == 1
			high = high or n == 6
			local x = rng:range(-2, 3)
			expect(x >= -2 and x < 3).to.equal(true)
		end
		expect(low and high).to.equal(true)
	end)

	it("weighted respeta los pesos y nunca saca un peso cero", function()
		local rng = Rng.new(77)
		local count = { a = 0, b = 0, c = 0 } :: { [string]: number }
		local weights = { a = 3, b = 1, c = 0 } :: { [string]: number }
		for _ = 1, 8000 do
			local pick = rng:weighted({ "a", "b", "c" }, function(id: string): number
				return weights[id]
			end)
			count[pick] += 1
		end
		expect(count.c).to.equal(0)
		expect(count.a / count.b).to.be.near(3, 0.35)
	end)

	it("seedOf es estable y distingue textos", function()
		expect(Rng.seedOf("dizzy")).to.equal(Rng.seedOf("dizzy"))
		expect(Rng.seedOf("dizzy") ~= Rng.seedOf("dizzz")).to.equal(true)
	end)
end
