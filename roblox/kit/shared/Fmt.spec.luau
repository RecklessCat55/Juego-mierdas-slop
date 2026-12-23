--!strict
return function()
	local Fmt = require(script.Parent.Fmt)

	describe("short", function()
		local EXPECTED: { [number]: string } = {
			[0] = "0",
			[7] = "7",
			[7.5] = "7.5",
			[99.96] = "100",
			[999] = "999",
			[1000] = "1.00K",
			[1250] = "1.25K",
			[15300] = "15.3K",
			[999499] = "999K",
			[999999] = "1.00M",
			[3.4e9] = "3.40B",
			[1e12] = "1.00T",
			[-1250] = "-1.25K",
		}

		it("abrevia como se espera", function()
			for value, text in EXPECTED do
				expect(Fmt.short(value)).to.equal(text)
			end
		end)

		it("no se rompe con valores imposibles", function()
			expect(Fmt.short(0 / 0)).to.equal("0")
			expect(Fmt.short(math.huge)).to.equal("MAX")
			expect(#Fmt.short(1e300) <= 9).to.equal(true)
		end)

		it("nunca escribe más de siete letras hasta 1e60", function()
			local value = 1.2345
			while value < 1e60 do
				expect(#Fmt.short(value) <= 7).to.equal(true)
				value *= 1.7
			end
		end)
	end)

	describe("tiempos", function()
		it("clock y span", function()
			expect(Fmt.clock(75)).to.equal("1:15")
			expect(Fmt.clock(0)).to.equal("0:00")
			expect(Fmt.clock(-4)).to.equal("0:00")
			expect(Fmt.clock(3700)).to.equal("1:01:40")
			expect(Fmt.span(59)).to.equal("59s")
			expect(Fmt.span(60)).to.equal("1m")
			expect(Fmt.span(3700)).to.equal("1h 1m")
		end)
	end)
end
