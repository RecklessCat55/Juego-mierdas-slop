--!strict
return function()
	local Bulk = require(script.Parent.Bulk)

	--- cuesta 10, 20, 30…
	local function cost(level: number): number
		return 10 * (level + 1)
	end

	describe("Bulk.plan", function()
		it("compra todo lo que alcance y suma el coste", function()
			local level, count, total = Bulk.plan(0, 100, 65, cost)
			expect(level).to.equal(3)
			expect(count).to.equal(3)
			expect(total).to.equal(60)
		end)

		it("con el dinero justo también compra el último", function()
			local _, count, total = Bulk.plan(2, 100, 70, cost)
			expect(count).to.equal(2)
			expect(total).to.equal(70)
		end)

		it("sin dinero no compra nada", function()
			local level, count, total = Bulk.plan(4, 100, 49, cost)
			expect(level).to.equal(4)
			expect(count).to.equal(0)
			expect(total).to.equal(0)
		end)

		it("no pasa del máximo", function()
			local level, count = Bulk.plan(7, 9, 1e9, cost)
			expect(level).to.equal(9)
			expect(count).to.equal(2)
			expect((select(2, Bulk.plan(9, 9, 1e9, cost)))).to.equal(0)
		end)

		it("sigue la función de siguiente nivel", function()
			local level, count, total = Bulk.plan(0, 7, 100, cost, function(at: number): number
				return math.max(at + 1, 4)
			end)
			-- 0 → 4 → 5: dos compras
			expect(level).to.equal(5)
			expect(count).to.equal(2)
			expect(total).to.equal(60)
		end)

		it("respeta el límite de compras", function()
			local level, count, total = Bulk.plan(0, 100, 1e9, cost, nil, 1)
			expect(level).to.equal(1)
			expect(count).to.equal(1)
			expect(total).to.equal(10)
		end)

		it("acaba aunque todo sea gratis y no compra con costes rotos", function()
			local _, count = Bulk.plan(0, math.huge, 0, function(): number
				return 0
			end)
			expect(count).to.equal(5000)
			local _, none = Bulk.plan(0, 10, 100, function(): number
				return 0 / 0
			end)
			expect(none).to.equal(0)
		end)
	end)
end
