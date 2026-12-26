--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local DuelSim = require(script.Parent.DuelSim)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local Species = require(script.Parent.Parent.Species)
	local Types = require(script.Parent.Parent.Types)

	local RAM, PLANT, AIM = DuelSim.RAM, DuelSim.PLANT, DuelSim.AIM
	local function pet(s: string, z: number?, m: number?): Types.Pet
		return { s = s, z = z or 1, m = m or 1 }
	end
	local function three(entry: Types.Pet): { Types.Pet }
		return { entry, entry, entry }
	end
	--- Pelea entera: cada lado elige con su función (nil = al azar).
	local function duel(
		first: { Types.Pet },
		second: { Types.Pet },
		rng: Rng.Rng,
		a: (() -> number)?,
		b: (() -> number)?
	): (number, number)
		local state = DuelSim.new(first, second)
		local rounds = 0
		while state.winner == nil do
			state = DuelSim.step(state, if a then a() else nil, if b then b() else nil, rng)
			rounds += 1
			assert(rounds < 200, "el duelo no acaba")
		end
		return state.winner :: number, rounds
	end
	--- Fracción que gana el primero de los duelos con ganador.
	local function rate(
		first: { Types.Pet },
		second: { Types.Pet },
		count: number,
		seed: number,
		a: (() -> number)?
	): number
		local rng = Rng.new(seed)
		local won, lost = 0, 0
		for _ = 1, count do
			local winner = duel(first, second, rng, a)
			won += if winner == 1 then 1 else 0
			lost += if winner == 2 then 1 else 0
		end
		return won / (won + lost)
	end
	--- Un animal de cada rasgo: el que más vale (dorado hasta arriba) o el que menos.
	local function extremes(best: boolean): { [string]: Types.Pet }
		local found: { [string]: Types.Pet } = {}
		for _, species in Species.list do
			local trait = DuelSim.trait(species.id)
			local entry = if best then pet(species.id, #Species.SIZES, #Species.MUTATIONS) else pet(species.id)
			local old = found[trait]
			if not old or (DuelSim.quality(entry) > DuelSim.quality(old)) == best then
				found[trait] = entry
			end
		end
		return found
	end

	describe("el choque", function()
		it("embestir gana a apuntar, plantarse a embestir y apuntar a plantarse", function()
			expect(DuelSim.clash(RAM, AIM)).to.equal(1)
			expect(DuelSim.clash(PLANT, RAM)).to.equal(1)
			expect(DuelSim.clash(AIM, PLANT)).to.equal(1)
			expect(DuelSim.clash(AIM, RAM)).to.equal(2)
			expect(DuelSim.clash(PLANT, PLANT)).to.equal(0)
		end)

		it("es puro: no toca el estado que recibe", function()
			local state = DuelSim.new({ pet("chick") }, { pet("chick") })
			local nextState = DuelSim.step(state, RAM, AIM, Rng.new(1))
			expect(state.sides[2].team[1].dizzy).to.equal(0)
			expect(state.round).to.equal(1)
			expect(nextState.sides[2].team[1].dizzy > 0).to.equal(true)
			expect(nextState.round).to.equal(2)
		end)

		it("quien no elige juega al azar y se sabe", function()
			local _, round = DuelSim.step(DuelSim.new({ pet("chick") }, { pet("chick") }), nil, RAM, Rng.new(3))
			expect(round.auto[1]).to.equal(true)
			expect(round.auto[2]).to.equal(false)
			expect(round.moves[1] >= 1 and round.moves[1] <= 3).to.equal(true)
		end)

		it("se iguala al equipo más corto y gana quien deja al otro sin animales", function()
			local state = DuelSim.new({ pet("chick"), pet("chick"), pet("chick") }, { pet("chick") })
			expect(#state.sides[1].team).to.equal(1)
			local rng = Rng.new(1)
			while state.winner == nil do
				state = DuelSim.step(state, RAM, AIM, rng)
			end
			expect(state.winner).to.equal(1)
			expect(DuelSim.left(state, 2)).to.equal(0)
		end)

		it("al acabarse el tiempo gana quien está menos mareado", function()
			local state = DuelSim.new({ pet("chick") }, { pet("chick") })
			expect(DuelSim.timeUp(state).winner).to.equal(0)
			state = DuelSim.step(state, RAM, AIM, Rng.new(1))
			expect(DuelSim.timeUp(state).winner).to.equal(1)
		end)
	end)

	describe("el carácter", function()
		--- Choca una vez `mine` contra un pollito y devuelve el choque.
		local function once(species: string, mine: number, theirs: number)
			local state = DuelSim.new({ pet(species) }, { pet("chick") })
			return DuelSim.step(state, mine, theirs, Rng.new(1))
		end

		it("esquiva, caparazón y rebote actúan una sola vez al perder", function()
			local cases: { [string]: string } = { bunny = "dodge", crab = "shell", frog = "bouncy" }
			for species, trait in cases do
				local state, first = once(species, AIM, RAM)
				expect(first.used[1]).to.equal(trait)
				local again, second = DuelSim.step(state, AIM, RAM, Rng.new(1))
				expect(second.used[1]).to.equal("")
				expect(second.hit[1] >= first.hit[1]).to.equal(true)
				expect(again.sides[1].team[1].used).to.equal(true)
				if trait == "bouncy" then
					expect(first.hit[2] > 0).to.equal(true)
				else
					expect(first.hit[1] < second.hit[1]).to.equal(true)
				end
			end
		end)

		it("el pesado empuja más en su primer choque ganado, el doble si estaba plantado", function()
			local state, first = once("cow", PLANT, RAM)
			expect(first.used[1]).to.equal("heavy")
			local _, second = DuelSim.step(state, PLANT, RAM, Rng.new(1))
			expect(first.hit[2]).to.be.near(second.hit[2] * Config.Duel.heavy)
			local _, other = once("cow", RAM, AIM)
			expect(other.used[1]).to.equal("heavy")
			expect(other.hit[2]).to.be.near(second.hit[2] * Config.Duel.heavyElse)
		end)

		it("el que explota marea al rival al caer", function()
			local state = DuelSim.new({ pet("magma_slug"), pet("chick") }, { pet("chick"), pet("chick") })
			local rng = Rng.new(1)
			local round
			repeat
				state, round = DuelSim.step(state, AIM, RAM, rng)
			until round.fell[1]
			expect(round.used[1]).to.equal("boom")
			expect(round.hit[2]).to.equal(Config.Duel.boom)
		end)

		it("el volador pasa por encima de un Plantarse, una sola vez, y sólo de eso", function()
			local state, first = once("owl", RAM, PLANT)
			expect(first.used[1]).to.equal("fly")
			expect(first.clash).to.equal(0)
			expect(first.hit[1]).to.equal(0)
			expect(first.hit[2]).to.equal(0)
			local _, second = DuelSim.step(state, RAM, PLANT, Rng.new(1))
			expect(second.used[1]).to.equal("")
			expect(second.hit[1] > 0).to.equal(true)
			local _, other = once("owl", AIM, RAM)
			expect(other.used[1]).to.equal("")
			expect(other.hit[1] > 0).to.equal(true)
		end)

		it("con tres voladores sólo uno por equipo pasa por encima", function()
			local state = DuelSim.new(
				{ pet("owl"), pet("bat"), pet("drone") },
				{ pet("chick"), pet("chick"), pet("chick") }
			)
			local rng = Rng.new(1)
			local passes = 0
			while state.winner == nil do
				local nextState, round = DuelSim.step(state, RAM, PLANT, rng)
				passes += if round.used[1] == "fly" then 1 else 0
				state = nextState
			end
			expect(passes).to.equal(1)
		end)

		it("el terco gana su primer empate", function()
			local state = DuelSim.new({ pet("chick") }, { pet("bunny") })
			local _, round = DuelSim.step(state, RAM, RAM, Rng.new(1))
			expect(round.hit[1]).to.equal(0)
			expect(round.hit[2] > Config.Duel.tie).to.equal(true)
		end)
	end)

	describe("equilibrio (miles de duelos)", function()
		it("ninguna jugada gana más del 40 % de los choques contra el azar", function()
			local rng = Rng.new(11)
			for move = 1, 3 do
				local won, total = 0, 0
				for _ = 1, 20000 do
					total += 1
					won += if DuelSim.clash(move, rng:int(1, 3)) == 1 then 1 else 0
				end
				expect(won / total < 0.4).to.equal(true)
			end
		end)

		it("repetir siempre lo mismo apenas da ventaja contra quien juega al azar", function()
			local team = extremes(false)
			for _, trait in { "grit", "dodge", "shell", "bouncy", "boom", "heavy", "fly" } do
				-- en el pesado plantarse rinde un poco más y en el volador embestir: es su
				-- carácter, y se ve
				local edge = if trait == "heavy" or trait == "fly" then 0.15 else 0.06
				for move = 1, 3 do
					local share = rate(three(team[trait]), three(team[trait]), 2000, 20 + move, function()
						return move
					end)
					expect(share < 0.5 + edge).to.equal(true)
					expect(share > 0.5 - edge).to.equal(true)
				end
			end
		end)

		it("el mejor equipo contra el peor gana menos del 65 % con jugadas al azar", function()
			local best, worst = extremes(true), extremes(false)
			local most = 0
			for _, first in best do
				for _, second in worst do
					local share = rate(three(first), three(second), 2000, 31)
					expect(share < 0.65).to.equal(true)
					most = math.max(most, share)
				end
			end
			-- pero algo se nota: coleccionar sirve
			expect(most > 0.55).to.equal(true)
		end)

		it("rareza, tamaño y mutación no pasan del 20 %", function()
			local low = DuelSim.fighter(pet("chick")).power
			local high = DuelSim.fighter(pet("galaxy_cat", 4, 7)).power
			expect(high / low <= 1.2).to.equal(true)
			expect(high > low).to.equal(true)
		end)

		it("un duelo de tres contra tres cabe en 1 a 2 minutos", function()
			local rng = Rng.new(5)
			local total = 0
			for _ = 1, 3000 do
				local _, rounds = duel(three(pet("chick")), three(pet("bunny")), rng)
				total += rounds
			end
			local mean = total / 3000
			local d = Config.Duel
			-- unos 2 s en elegir, el choque y unos segundos para el equipo
			local seconds = 8 + d.introTime + mean * (2 + d.revealTime)
			expect(seconds > 60).to.equal(true)
			expect(seconds < d.limit).to.equal(true)
		end)
	end)
end
