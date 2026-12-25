--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local Turbo = require(script.Parent.Turbo)

	local T = Config.Turbo
	--- Pisa desde frío y suelta cuando la aguja marca `heat`.
	local function hold(heat: number, claimed: number?): (Turbo.State, string?)
		local state = Turbo.new(100)
		Turbo.press(state, 100)
		return state, Turbo.release(state, 100 + heat * T.heat, claimed)
	end

	it("en verde: perfecto, se enfría de golpe y empieza el premio", function()
		for _, heat in { T.perfectMin + 0.001, (T.perfectMin + T.perfectMax) / 2, T.perfectMax - 0.001 } do
			local state, event = hold(heat)
			expect(event).to.equal("perfect")
			expect(state.heat).to.equal(0)
			expect(state.streak).to.equal(1)
			expect(state.bonusUntil).to.be.near(100 + heat * T.heat + T.seconds, 1e-9)
		end
	end)

	it("antes del verde no hay premio y se rompe la racha", function()
		local state, event = hold(0.3)
		expect(event).to.equal("weak")
		expect(state.streak).to.equal(0)
		local _, second = hold(0.6)
		expect(second).to.equal("good")
	end)

	it("pasarse derrapa, pero no antes del margen de la red", function()
		local state = Turbo.new(0)
		Turbo.press(state, 0)
		expect(Turbo.burn(state, T.heat + T.grace - 0.01)).to.equal(false)
		expect(Turbo.burn(state, T.heat + T.grace + 0.01)).to.equal(true)
		local now = T.heat + T.grace + 0.02
		expect(Turbo.speed(state, now)).to.equal(T.crashSpeed)
		expect(Turbo.press(state, now)).to.equal(false)
		expect(Turbo.press(state, now + T.crashSeconds)).to.equal(true)
		expect(Turbo.speed(state, now + T.crashSeconds)).to.equal(T.speed)
	end)

	it("la aguja del jugador decide si se parece al reloj, y sólo entonces", function()
		local _, lagged = hold(T.perfectMin - T.tolerance / 2, T.perfectMin + 0.01)
		expect(lagged).to.equal("perfect")
		local _, lie = hold(0.3, T.perfectMin + 0.01)
		expect(lie).to.equal("weak")
	end)

	it("mentir a la baja no enfría: el calor que queda es el del reloj", function()
		local state = hold(0.5, 0.5 - T.tolerance)
		expect(state.heat).to.be.near(0.5, 1e-9)
	end)

	it("pase lo que pase, el calor va de 0 a 1", function()
		local rng = Rng.new(21)
		local state = Turbo.new(0)
		local now = 0
		for _ = 1, 3000 do
			now += rng:range(0, 2)
			if rng:chance(0.5) then
				Turbo.press(state, now)
			else
				Turbo.release(state, now, rng:next())
			end
			Turbo.burn(state, now)
			local heat = Turbo.heatAt(state, now + rng:range(0, 10))
			expect(heat >= 0 and heat <= 1).to.equal(true)
		end
	end)

	it("viaja por la red sin perder nada", function()
		local state = Turbo.new(5)
		Turbo.press(state, 6)
		local copy: any = Turbo.unpack(Turbo.pack(state))
		for key, value in state :: any do
			expect(copy[key]).to.equal(value)
		end
	end)
end
