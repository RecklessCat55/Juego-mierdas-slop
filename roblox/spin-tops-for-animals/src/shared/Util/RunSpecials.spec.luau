--!strict
return function()
	local Config = require(script.Parent.Parent.Config)
	local Herding = require(script.Parent.Herding)
	local Rng = require(script.Parent.Parent.Kit.Rng)
	local RunSim = require(script.Parent.RunSim)
	local RunState = require(script.Parent.RunState)
	local Species = require(script.Parent.Parent.Species)
	local Tops = require(script.Parent.Parent.Tops)
	local Traits = require(script.Parent.Parent.Traits)
	local Types = require(script.Parent.Parent.Types)

	local NOW = 1.79e9
	local KIND = RunSim.KIND
	--- instante en el que se suelta (ya en el suelo)
	local AT = 1
	local Z = Herding.zoneStart(1) + 30

	local function speciesWith(trait: string?): number
		for index, species in Species.list do
			if not species.air and Traits.of(index) == trait then
				return index
			end
		end
		error("no hay especie")
	end

	type Spot = { x: number, z: number, trait: string?, hp: number? }
	type Field = { state: RunSim.State, animals: { Types.Animal }, flyer: Types.Animal }

	--- Una tirada ya en marcha, con los animales puestos donde se dice respecto a la
	--- peonza (x, z = studs a un lado y delante), un volador encima y la carga llena.
	local function field(top: string, spots: { Spot }, stats: any?): Field
		Herding.reset()
		local rng = Rng.new(7)
		local animals: { Types.Animal } = {}
		local alive: { [number]: Types.Animal } = {}
		for index, spot in spots do
			local hp = spot.hp or 1e9
			local animal: Types.Animal = {
				id = index,
				zone = 1,
				species = speciesWith(spot.trait),
				size = 1,
				mutation = 1,
				seed = Herding.seat(rng, {}, 1) + index,
				hp = hp,
				maxHp = hp,
			}
			animals[index] = animal
			alive[index] = animal
		end
		local flyer: Types.Animal = {
			id = 99,
			zone = 1,
			species = Species.indexOf[Species.flyers[1].id],
			size = 1,
			mutation = 1,
			seed = 5,
			hp = 3,
			maxHp = 3,
		}
		local world: RunSim.World = {
			inZone = function(zone: number): { Types.Animal }
				local list: { Types.Animal } = {}
				for _, animal in animals do
					if zone == 1 and alive[animal.id] then
						table.insert(list, animal)
					end
				end
				return list
			end,
			flyer = function(zone: number): Types.Animal?
				return if zone == 1 then flyer else nil
			end,
			get = function(id: number): Types.Animal?
				return if id == flyer.id then flyer else alive[id]
			end,
			hurt = function(id: number, amount: number): number
				local animal = if id == flyer.id then flyer else alive[id]
				animal.hp = math.max(0, animal.hp - amount)
				if animal.hp == 0 then
					alive[id] = nil
				end
				return animal.hp
			end,
			take = function(_key: number): boolean
				return false
			end,
		}
		local base: any = {
			power = 100,
			spin = 40,
			magnet = 0,
			speed = 1,
			hitCost = 1,
			multi = 0,
			crit = 0,
			critMult = 2,
			opener = 1,
			wall = 1,
			chain = 0,
			splash = 0,
			revive = 0,
			special = true,
			meter = Config.Special.combo,
		}
		for key, value in stats or {} do
			base[key] = value
		end
		local state = RunSim.begin({
			stats = base,
			launch = 1,
			world = world,
			now = NOW,
			startZone = 1,
			startX = 0,
			unlocked = 1,
			wallHp = 1e12,
			wallHpOf = function(_zone: number): number
				return 1e12
			end,
			focus = 0,
			rng = Rng.new(3),
			top = top,
		})
		-- sin imán ni piloto que la desvíe: recta
		RunSim.steer(state, 0, 0)
		while state.tick * RunSim.STEP < AT do
			-- los animales, lejos hasta que toque
			for _, animal in animals do
				animal.zone = 2
			end
			RunSim.step(state, state.tick * RunSim.STEP + 0.01)
		end
		state.x, state.z, state.heading = 0, Z, 0
		for index, spot in spots do
			local animal = animals[index]
			animal.zone = 1
			local x, z = RunState.where(state, animal)
			local dx, dz = spot.x - x, Z + spot.z - z
			local parts = math.ceil(math.max(math.abs(dx), math.abs(dz), 1) / 30)
			for _ = 1, parts do
				Herding.push(animal.seed, 1, Herding.pack(dx / parts, dz / parts, true), NOW + state.t)
			end
		end
		return { state = state, animals = animals, flyer = flyer }
	end

	--- Suelta el especial y deja pasar `seconds`. Devuelve los sucesos desde entonces.
	local function cast(f: Field, seconds: number): { Types.RunEvent }
		local state = f.state
		RunSim.drain(state)
		RunSim.special(state)
		RunSim.step(state, state.tick * RunSim.STEP + seconds)
		return RunSim.drain(state)
	end

	local function count(events: { Types.RunEvent }, kind: number, id: number?): number
		local n = 0
		for _, event in events do
			if event.kind == kind and (id == nil or event.id == id) then
				n += 1
			end
		end
		return n
	end

	local function hurt(animal: Types.Animal): boolean
		return animal.hp < animal.maxHp
	end

	local function offset(f: Field, animal: Types.Animal): (number, number)
		local x, z = RunState.where(f.state, animal)
		return x - f.state.x, z - f.state.z
	end

	--- un grupo alrededor, uno lejos y uno a un lado
	local CROWD: { Spot } = {
		{ x = -9, z = 4 },
		{ x = 9, z = 4 },
		{ x = 0, z = 14 },
		{ x = -6, z = 24 },
		{ x = 6, z = 30 },
		{ x = 0, z = 40 },
		{ x = 40, z = 34 },
	}

	describe("los especiales de peonza", function()
		it("hay uno por peonza y ninguno toca al volador; todos deterministas", function()
			for _, top in Tops.list do
				local first = field(top.id, CROWD)
				local a = cast(first, 2.5)
				expect(count(a, KIND.Special)).to.equal(1)
				expect(first.state.specials).to.equal(1)
				expect(first.flyer.hp).to.equal(3)
				local second = field(top.id, CROWD)
				local b = cast(second, 2.5)
				expect(#b).to.equal(#a)
				for index, event in a do
					expect(b[index].kind).to.equal(event.kind)
					expect(b[index].id).to.equal(event.id)
					expect(b[index].x).to.equal(event.x)
					expect(b[index].z).to.equal(event.z)
					expect(b[index].value).to.equal(event.value)
				end
			end
		end)

		it("sin carga, o sin haberlo abierto, pedirlo no hace nada", function()
			local f = field("storm", CROWD, { meter = Config.Special.combo - 1 })
			expect(count(cast(f, 0.3), KIND.Special)).to.equal(0)
			local g = field("storm", CROWD, { special = false })
			expect(RunSim.special(g.state)).to.equal(false)
		end)

		it("Remolino: un segundo pegando a todo lo que esté a 10 studs", function()
			local f = field("wood", { { x = -8, z = 0 }, { x = 8, z = 0 }, { x = 45, z = 0 } })
			local events = cast(f, 1.2)
			expect(count(events, KIND.Zap, 1) >= 1).to.equal(true)
			expect(count(events, KIND.Zap, 2) >= 1).to.equal(true)
			expect(hurt(f.animals[3])).to.equal(false)
		end)

		it("Superbote: salta y aplasta 16 studs donde cae", function()
			local f = field("rubber", { { x = 6, z = 48 }, { x = 45, z = 10 } })
			local events = cast(f, 1.2)
			expect(count(events, KIND.Boom)).to.equal(1)
			expect(hurt(f.animals[1])).to.equal(true)
			expect(hurt(f.animals[2])).to.equal(false)
		end)

		it("Sierra: dos segundos atravesando sin frenar", function()
			local f = field("saw", { { x = 0, z = 12 }, { x = 0, z = 30 }, { x = 0, z = 50 } })
			local events = cast(f, 1.3)
			for index = 1, 3 do
				expect(hurt(f.animals[index])).to.equal(true)
			end
			expect(count(events, KIND.Hit)).to.equal(0)
			expect(f.state.z - Z > 55).to.equal(true)
		end)

		it("Martillazo: el golpe siguiente pega por seis y tiembla el suelo", function()
			local spots: { Spot } = { { x = 0, z = 14, hp = 500 }, { x = 8, z = 17 } }
			local plain = field("hammer", spots, { meter = 0 })
			local base = cast(plain, 0.5)
			local f = field("hammer", spots)
			local events = cast(f, 0.5)
			local function first(list: { Types.RunEvent }): number
				for _, event in list do
					if event.kind == KIND.Hit and event.id == 1 then
						return event.value
					end
				end
				return 0
			end
			expect(first(events) > 5 * first(base)).to.equal(true)
			expect(count(events, KIND.Quake)).to.equal(1)
			expect(count(events, KIND.Zap, 2)).to.equal(1)
			expect(f.state.hammer).to.equal(false)
		end)

		it("Imantar: junta delante a los de 40 studs", function()
			local f =
				field("magnet", { { x = -30, z = 5 }, { x = 30, z = 10 }, { x = 0, z = -35 }, { x = 45, z = 30 } })
			cast(f, 0.15)
			for index = 1, 3 do
				local dx, dz = offset(f, f.animals[index])
				expect(math.abs(f.state.x + dx) < 12).to.equal(true)
				expect(dz < 25).to.equal(true)
			end
			local dx = offset(f, f.animals[4])
			expect(dx > 30).to.equal(true)
		end)

		it("Topo: sale 30 studs después reventando caparazones", function()
			local f = field("drill", { { x = 4, z = 34, trait = "shell" }, { x = 0, z = 12 } })
			local events = cast(f, 0.6)
			expect(count(events, KIND.Crack, 1)).to.equal(1)
			expect(f.animals[1].shell).to.equal(0)
			expect(hurt(f.animals[1])).to.equal(true)
			expect(count(events, KIND.Hit)).to.equal(0)
			expect(f.state.z - Z > 29).to.equal(true)
		end)

		it("Cometa: embestida gratis hasta el fondo, sin que la frene nadie", function()
			local f = field("comet", { { x = 0, z = 20, trait = "shell" }, { x = 7, z = 45 }, { x = 0, z = 70 } })
			local charges = f.state.charges
			cast(f, 1.5)
			for index = 1, 3 do
				expect(hurt(f.animals[index])).to.equal(true)
			end
			expect(f.state.charges).to.equal(charges)
			expect(f.state.z - Z > 75).to.equal(true)
		end)

		it("Tormenta: seis rayos a los más cercanos", function()
			local f = field("storm", CROWD)
			local events = cast(f, 0.05)
			expect(count(events, KIND.Zap)).to.equal(6)
			expect(hurt(f.animals[7])).to.equal(false)
		end)

		it("Gemelas: las dos copias pegan a los lados", function()
			local f = field("twin", { { x = 9, z = 14 }, { x = -9, z = 30 }, { x = 30, z = 20 } })
			cast(f, 1.5)
			expect(hurt(f.animals[1])).to.equal(true)
			expect(hurt(f.animals[2])).to.equal(true)
			expect(hurt(f.animals[3])).to.equal(false)
		end)

		it("Agujero: se traga lo de delante y lo daña", function()
			local f = field("gravity", { { x = 14, z = 20 }, { x = -14, z = 16 } })
			cast(f, 0.15)
			for index = 1, 2 do
				expect(hurt(f.animals[index])).to.equal(true)
				local dx = offset(f, f.animals[index])
				expect(math.abs(dx) < 10).to.equal(true)
			end
		end)

		it("Renacer: recupera un 40 % de giro y suelta una ola de llamas", function()
			local f = field("phoenix", { { x = 18, z = 0 } })
			f.state.spin = 10
			local events = cast(f, 0.05)
			expect(f.state.spin > 25).to.equal(true)
			expect(count(events, KIND.Boom)).to.equal(1)
			expect(hurt(f.animals[1])).to.equal(true)
		end)

		it("Lluvia de estrellas: ocho, delante", function()
			local f = field("star", CROWD)
			local events = cast(f, 0.05)
			expect(count(events, KIND.Star)).to.equal(8)
			for _, event in events do
				if event.kind == KIND.Star then
					local _, dz = Herding.unpack(event.value)
					expect(dz > -5).to.equal(true)
				end
			end
			expect(hurt(f.animals[3])).to.equal(true)
		end)

		it("Decreto: cuatro segundos (el triple lo paga el servidor)", function()
			local f = field("crown", CROWD)
			local events = cast(f, 0.05)
			for _, event in events do
				if event.kind == KIND.Special then
					expect(event.value).to.equal(Config.Special.crown.time)
				end
			end
			expect(count(events, KIND.Zap)).to.equal(0)
		end)

		it("Zarpazo: tres garras a lo ancho de todo el campo", function()
			local f =
				field("lanegra", { { x = -50, z = 12 }, { x = 50, z = 26 }, { x = 30, z = 40 }, { x = 0, z = -12 } })
			cast(f, 0.05)
			for index = 1, 3 do
				expect(hurt(f.animals[index])).to.equal(true)
			end
			expect(hurt(f.animals[4])).to.equal(false)
		end)

		it("la carga sube con cada vencido y no pasa del tope", function()
			local spots: { Spot } = {}
			for index = 1, 12 do
				spots[index] = { x = index % 3 - 1, z = 4 + index * 2.5, hp = 1 }
			end
			local f = field("wood", spots, { meter = 0 })
			RunSim.step(f.state, AT + 2)
			expect(f.state.combo >= Config.Special.combo).to.equal(true)
			expect(RunSim.result(f.state).meter).to.equal(Config.Special.combo)
		end)
	end)

	describe("el último tirón y el lanzamiento de oro", function()
		--- Una tirada que se queda sin giro en el acto. Devuelve cuándo se abre el aro.
		local function spent(stats: any): (RunSim.State, { Types.RunEvent })
			local f = field("wood", {}, stats)
			f.state.spin = 0
			RunSim.drain(f.state)
			RunSim.step(f.state, f.state.tick * RunSim.STEP + 0.01)
			return f.state, RunSim.drain(f.state)
		end
		local function wait(state: RunSim.State, seconds: number)
			RunSim.step(state, state.tick * RunSim.STEP + seconds)
		end

		it("a tiempo devuelve un 30 % del giro, una sola vez", function()
			local state, events = spent({ pull = true })
			expect(count(events, KIND.Ring)).to.equal(1)
			expect(RunSim.pulling(state)).to.equal(true)
			wait(state, 0.4)
			expect(RunSim.pull(state)).to.equal(true)
			wait(state, 0.05)
			expect(count(RunSim.drain(state), KIND.Pull)).to.equal(1)
			expect(state.spin > 40 * Config.Pull.spin - 1).to.equal(true)
			expect(state.done).to.equal(false)
			state.spin = 0
			wait(state, 0.1)
			expect(state.done).to.equal(true)
			expect(RunSim.pull(state)).to.equal(false)
		end)

		it("antes de tiempo se ignora, y pasado el aro se acaba", function()
			local state = spent({ pull = true })
			expect(RunSim.pull(state)).to.equal(true)
			wait(state, 0.1)
			expect(count(RunSim.drain(state), KIND.Pull)).to.equal(0)
			expect(state.done).to.equal(false)
			wait(state, 1.2)
			expect(state.done).to.equal(true)
			expect(RunSim.result(state).pulls).to.equal(0)
		end)

		it("sin haberlo abierto no hay aro", function()
			local state, events = spent({})
			expect(count(events, KIND.Ring)).to.equal(0)
			expect(state.done).to.equal(true)
			expect(RunSim.pull(state)).to.equal(false)
		end)

		it("la peonza de oro es un 40 % más grande", function()
			local plain = field("wood", {})
			local gold = field("wood", {}, { gold = true })
			local ratio = RunState.radius(gold.state) / RunState.radius(plain.state)
			expect(math.abs(ratio - Config.Gold.radius) < 1e-6).to.equal(true)
		end)
	end)
end
