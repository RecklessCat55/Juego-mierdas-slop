--!strict
return function()
	local Bowl = require(script.Parent.Bowl)
	local Config = require(script.Parent.Parent.Config)
	local Rng = require(script.Parent.Parent.Kit.Rng)

	--- Pelea entera: cada quien relanza cuando cae, tardando lo que tarda una persona.
	local function fight(players: number, seed: number, powerOf: (read: number) -> number): boolean
		local rng = Rng.new(seed)
		local state = Bowl.new(players, rng)
		local ready: { [number]: number } = {}
		while state.time < Config.Nyx.duration and state.hp > 0 do
			for key = 1, players do
				local top = Bowl.find(state, key)
				if (not top or top.down > 0) and state.time >= (ready[key] or 0) then
					Bowl.launch(state, key, powerOf(state.read), rng:chance(0.4))
					ready[key] = math.huge
				end
			end
			local before = state.hp
			local _, fallen, saved = Bowl.step(state, 0.1)
			expect(state.hp <= before).to.equal(true)
			for _, key in fallen do
				ready[key] = state.time + Config.Nyx.relaunch + 1.4
			end
			for _, rescue in saved do
				ready[rescue.key] = math.huge
			end
		end
		return state.hp <= 0
	end

	it("las intensidades parten la barra en tres", function()
		expect(Bowl.bandOf(0)).to.equal(1)
		expect(Bowl.bandOf(0.39)).to.equal(1)
		expect(Bowl.bandOf(0.4)).to.equal(2)
		expect(Bowl.bandOf(0.75)).to.equal(3)
		expect(Bowl.bandOf(1)).to.equal(3)
	end)

	it("Nyx se blinda contra lo más repetido y duele más lo que no espera", function()
		expect(Bowl.favourite({})).to.equal(0)
		expect(Bowl.favourite({ 3, 3, 1, 2, 3 })).to.equal(3)
		local state = Bowl.new(1, Rng.new(1))
		Bowl.launch(state, 1, 0.9, false)
		local body = state.tops[1]
		local blocked = Bowl.damageOf(body, 3)
		local surprise, weak = Bowl.damageOf(body, 1)
		expect(blocked < 1 and surprise > 1 and weak).to.equal(true)
	end)

	it("relanzar sustituye a la caída: nadie tiene dos peonzas", function()
		local state = Bowl.new(1, Rng.new(4))
		Bowl.launch(state, 1, 0.9, false)
		state.tops[1].down = 2
		Bowl.launch(state, 1, 0.5, false)
		expect(#state.tops).to.equal(1)
		expect(state.tops[1].down).to.equal(0)
	end)

	it("chocar con una compañera caída la levanta y se sabe quién fue", function()
		local state = Bowl.new(2, Rng.new(8))
		Bowl.launch(state, 1, 0.9, false)
		Bowl.launch(state, 2, 0.9, false)
		local a, b = state.tops[1], state.tops[2]
		a.x, a.z, a.down, a.spin = 30, 0, 3, 0
		b.x, b.z = 31, 0
		local _, _, saved = Bowl.step(state, 1 / 60)
		expect(#saved).to.equal(1)
		expect(saved[1].key).to.equal(1)
		expect(saved[1].by).to.equal(2)
		expect(a.down).to.equal(0)
		expect(a.spin > 0).to.equal(true)
	end)

	it("mirando el escudo se gana casi siempre; repitiendo fuerza, nunca", function()
		for _, players in { 1, 3, 8 } do
			local smart, stubborn = 0, 0
			for seed = 1, 6 do
				if
					fight(players, seed * 13, function(read: number): number
						return if read == 3 then 0.6 else 0.87
					end)
				then
					smart += 1
				end
				if fight(players, seed * 13, function(): number
					return 0.87
				end) then
					stubborn += 1
				end
			end
			expect(smart >= 5).to.equal(true)
			expect(stubborn).to.equal(0)
		end
	end)

	it("un rescate por lanzamiento: la segunda vez hay que relanzar", function()
		local state = Bowl.new(2, Rng.new(8))
		Bowl.launch(state, 1, 0.9, false)
		local top = state.tops[1]
		top.saved, top.spin = true, 1e-4
		local _, fallen = Bowl.step(state, 0.1)
		expect(#fallen).to.equal(1)
		expect(#state.tops).to.equal(0)
	end)

	it("nunca se sale del cuenco", function()
		local state = Bowl.new(4, Rng.new(21))
		for key = 1, 4 do
			Bowl.launch(state, key, 1, false)
		end
		for _ = 1, 200 do
			Bowl.step(state, 0.1)
			for _, top in state.tops do
				expect(math.sqrt(top.x ^ 2 + top.z ^ 2) <= Config.World.bowlRadius + 1).to.equal(true)
			end
		end
	end)
end
