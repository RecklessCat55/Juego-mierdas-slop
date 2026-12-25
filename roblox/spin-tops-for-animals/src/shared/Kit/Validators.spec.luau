--!strict
return function()
	local Validators = require(script.Parent.Validators)

	local HOSTILE: { any } = { 0 / 0, math.huge, -math.huge, "7", "", true, {}, { 1 }, Vector3.new() }

	describe("finite", function()
		it("sólo acepta números de verdad", function()
			for _, value in HOSTILE do
				expect(Validators.finite(value)).to.equal(false)
			end
			expect(Validators.finite(nil)).to.equal(false)
			for _, value in { 0, -3.5, 1e300 } do
				expect(Validators.finite(value)).to.equal(true)
			end
		end)
	end)

	describe("number / integer", function()
		local number, integer = Validators.number(0, 1), Validators.integer(1, 12)

		it("incluyen los extremos y nada más", function()
			expect(number(0)).to.equal(true)
			expect(number(1)).to.equal(true)
			expect(number(-0.001)).to.equal(false)
			expect(number(1.001)).to.equal(false)
			expect(integer(1)).to.equal(true)
			expect(integer(12)).to.equal(true)
			expect(integer(0)).to.equal(false)
			expect(integer(13)).to.equal(false)
			expect(integer(2.5)).to.equal(false)
		end)

		it("rechazan todo lo hostil", function()
			for _, value in HOSTILE do
				expect(number(value)).to.equal(false)
				expect(integer(value)).to.equal(false)
			end
		end)
	end)

	describe("text / keyOf / optional", function()
		it("text acota la longitud", function()
			local short = Validators.text(4)
			expect(short("hola")).to.equal(true)
			expect(short("")).to.equal(false)
			expect(short("holas")).to.equal(false)
			expect(short(4)).to.equal(false)
		end)

		it("keyOf sólo acepta claves del catálogo", function()
			local known = Validators.keyOf({ wood = 1 })
			expect(known("wood")).to.equal(true)
			expect(known("gold")).to.equal(false)
			expect(known(1)).to.equal(false)
			expect(known(nil)).to.equal(false)
		end)

		it("optional deja pasar nil y valida lo demás", function()
			local maybe = Validators.optional(Validators.boolean)
			expect(maybe(nil)).to.equal(true)
			expect(maybe(false)).to.equal(true)
			expect(maybe(0)).to.equal(false)
		end)
	end)
end
