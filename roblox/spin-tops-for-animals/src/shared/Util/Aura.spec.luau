--!strict
return function()
	local AnimalArt = require(script.Parent.Parent.Art.AnimalArt)
	local Aura = require(script.Parent.Aura)
	local Species = require(script.Parent.Parent.Species)

	local SPECIAL = #Species.MUTATIONS - 1

	--- Lo que se ve de un modelo, pieza a pieza.
	local function look(pieces: { any }): string
		local out: { string } = {}
		for _, piece in pieces do
			table.insert(
				out,
				`{piece.n or ""}/{piece.s or ""}/{piece.c:ToHex()}/{tostring(piece.m)}/{piece.t or 0}/{piece.p}/{piece.z}`
			)
		end
		return table.concat(out, ";")
	end

	local function count(pieces: { any }, pattern: string): number
		local n = 0
		for _, piece in pieces do
			if piece.n and string.find(piece.n, pattern) then
				n += 1
			end
		end
		return n
	end

	it("cada mutación tiene cuerpo, aura, alas, movimiento, caída y sonido, y no hay dos iguales", function()
		local seen: { [string]: boolean } = {}
		local total = 0
		for mutation = 2, #Species.MUTATIONS do
			local kind = Aura.KINDS[mutation]
			expect(kind).to.be.ok()
			for _, value in
				{
					"trail " .. kind.trail,
					"wings " .. kind.wings,
					"fall " .. kind.fall,
					"move " .. kind.move,
					`{kind.sound.name} {kind.sound.pitch}`,
				}
			do
				expect(seen[value]).never.to.be.ok()
				seen[value] = true
			end
			total += 1
		end
		expect(total).to.equal(SPECIAL)
		expect(SPECIAL).to.equal(6)
	end)

	it("las 66 especies tienen un cuerpo distinto con cada mutación", function()
		local wrong: { string } = {}
		for _, species in Species.list do
			local seen: { [string]: number } = {}
			for mutation = 1, #Species.MUTATIONS do
				local text = look(AnimalArt.pieces(species, mutation))
				if seen[text] then
					table.insert(wrong, `{species.id}: {mutation} igual que {seen[text]}`)
				end
				seen[text] = mutation
			end
		end
		expect(table.concat(wrong, "\n")).to.equal("")
	end)

	it("cada mutación lleva su forma propia, también en gris", function()
		local cow = Species.byId.cow
		local function of(id: string): { any }
			return AnimalArt.pieces(cow, Species.MUTATION_INDEX[id])
		end
		local base = #AnimalArt.pieces(cow, 1)
		for mutation = 2, #Species.MUTATIONS do
			expect(#AnimalArt.pieces(cow, mutation) > base).to.equal(true)
		end
		expect(count(of("Golden"), "~g$") > 0).to.equal(true)
		expect(count(of("Frozen"), "^fx:spike") >= 10).to.equal(true)
		expect(count(of("Shocked"), "~b$") >= 6).to.equal(true)
		expect(count(of("Shocked"), "~k$") >= 8).to.equal(true)
		expect(count(of("Rainbow"), "~w$") >= 10).to.equal(true)
		expect(count(of("Shadow"), "~v$") > 0).to.equal(true)
		local translucent = 0
		for _, piece in of("Frozen") do
			translucent += if (piece.t or 0) > 0 then 1 else 0
		end
		expect(translucent > base / 2).to.equal(true)
	end)

	it("al arcoíris no le cambian ni los ojos ni el hocico", function()
		for _, species in Species.list do
			local plain = AnimalArt.pieces(species, 1)
			local rainbow = AnimalArt.pieces(species, Species.MUTATION_INDEX.Rainbow)
			for index, piece in plain do
				local eye = piece.c == Color3.fromHex("231C33") or (piece.c == Color3.new(1, 1, 1) and piece.z.X < 0.9)
				if piece.g == "snout" or (eye and piece.z.Z <= 0.3) then
					if rainbow[index].c ~= piece.c and not string.find(rainbow[index].n or "", "~w$") then
						error(`{species.id}: la pieza {index} ha cambiado`)
					end
					if piece.g == "snout" then
						expect(rainbow[index].c).to.equal(piece.c)
					end
				end
			end
		end
	end)

	it("cada secreto tiene su gesto, y solo el suyo", function()
		local gestures: { [string]: string } = {
			disco_cow = "^gest:disco",
			taco_cat = "^gest:leaf",
			banana_duck = "^gest:peel",
			king_capybara = "^gest:crown",
			galaxy_cat = "^gest:orbit",
			robo_rex = "^gest:scan",
		}
		local secrets = 0
		for _, species in Species.list do
			local pieces = AnimalArt.pieces(species, 1)
			for id, pattern in gestures do
				expect(count(pieces, pattern) > 0).to.equal(id == species.id)
			end
			if species.rarity == "Secret" then
				secrets += 1
				expect(gestures[species.id]).to.be.ok()
			end
		end
		expect(secrets).to.equal(6)
	end)

	it("con 40 especiales no se pasa de 12 completos ni de 4 luces, y son los de cerca", function()
		local list: { Aura.Candidate } = {}
		for i = 1, 40 do
			table.insert(list, { distance = (i * 17) % 41, star = i % 2 == 0, full = false, lit = false })
		end
		for _ = 1, 2 do
			Aura.pick(list)
			local full, lit, farthest = 0, 0, 0
			local nearest = math.huge
			for _, candidate in list do
				if candidate.full then
					full += 1
					farthest = math.max(farthest, candidate.distance)
				else
					nearest = math.min(nearest, candidate.distance)
				end
				if candidate.lit then
					lit += 1
					expect(candidate.full).to.equal(true)
					expect(candidate.star).to.equal(true)
				end
			end
			expect(full).to.equal(Aura.FULL)
			expect(lit).to.equal(Aura.LIGHTS)
			-- quien ya iba completo aguanta un poco: no se turnan en el límite
			expect(nearest >= farthest * 0.9).to.equal(true)
		end
	end)

	it("el arcoíris da la vuelta en 4 s, de la cabeza a la cola, y en calma muy despacio", function()
		expect(Aura.WAVE).to.equal(4)
		expect(Aura.STEP).to.equal(0.1)
		expect(Aura.hue(1, 0, false)).to.be.near(Aura.hue(5, 0, false))
		-- el color del morro llega más tarde a la cola
		expect(Aura.hue(1, 0, false)).to.be.near(Aura.hue(1 + Aura.SPREAD * Aura.WAVE, 1, false))
		local fast = math.abs(Aura.hue(1.1, 0.5, false) - Aura.hue(1, 0.5, false))
		local slow = math.abs(Aura.hue(1.1, 0.5, true) - Aura.hue(1, 0.5, true))
		expect(slow < fast / 5).to.equal(true)
	end)

	it("nunca más de 3 destellos por segundo, y en calma nada parpadea", function()
		-- las rayas y el rayo juntos, mirados cada 10 ms durante 10 s
		local flashes, calmChanges = 0, 0
		local was = { Aura.blink(0, false), Aura.bolt(0, false) }
		for step = 1, 1000 do
			local now = step / 100
			local lit = { Aura.blink(now, false), Aura.bolt(now, false) }
			if (lit[1] and not was[1]) or (lit[2] and not was[2]) then
				flashes += 1
			end
			was = lit
			if not Aura.blink(now, true) or not Aura.bolt(now, true) then
				calmChanges += 1
			end
		end
		expect(flashes > 0).to.equal(true)
		expect(flashes <= 30).to.equal(true)
		expect(calmChanges).to.equal(0)
		expect(Aura.STRIKE_GAP >= 1 / 3).to.equal(true)
	end)

	it("como mucho un sonido especial cada pocos segundos", function()
		expect(Aura.maySound(10, 10 - Aura.SOUND_GAP + 0.1, false)).to.equal(false)
		expect(Aura.maySound(10, 10 - Aura.SOUND_GAP, false)).to.equal(true)
		expect(Aura.maySound(10, 10 - Aura.SOUND_GAP, true)).to.equal(false)
		expect(Aura.SOUND_GAP >= 3).to.equal(true)
	end)

	it("quién lleva qué: cuanto más raro, más encima", function()
		local rainbow = Species.MUTATION_INDEX.Rainbow
		--- aura, anillos, alas y cinta
		local function of(rarity: string, mutation: number, size: number): string
			local wear = Aura.wear(rarity, mutation, size)
			return `{wear.aura} {wear.rings} {wear.wings} {wear.ribbon}`
		end
		for _, rarity in { "Common", "Rare", "Epic" } do
			expect(of(rarity, 1, 1)).to.equal("false 0 false false")
			expect(of(rarity, 1, 4)).to.equal("false 0 false false")
			expect(of(rarity, 2, 3)).to.equal("true 0 false false")
			expect(of(rarity, 2, 4)).to.equal("true 1 true true")
			expect(of(rarity, rainbow, 1)).to.equal("true 0 false true")
		end
		expect(of("Legendary", 1, 4)).to.equal("true 1 false false")
		expect(of("Legendary", 2, 1)).to.equal("true 1 false false")
		expect(of("Legendary", rainbow, 1)).to.equal("true 1 false true")
		expect(of("Legendary", 2, 4)).to.equal("true 1 true true")
		for mutation = 1, #Species.MUTATIONS do
			for size = 1, 4 do
				expect(of("Secret", mutation, size)).to.equal("true 2 true true")
			end
		end
		-- el volador brilla siempre; las alas de luz, sólo con mutación
		expect(of("Flyer", 1, 1)).to.equal("true 0 false false")
		expect(of("Flyer", 2, 1)).to.equal("true 0 true false")
		expect(of("Flyer", rainbow, 4)).to.equal("true 1 true true")
		expect(Aura.badges(Aura.wear("Common", 1, 1))).to.equal("")
		expect(Aura.badges(Aura.wear("Common", 2, 1))).to.equal("✨")
		expect(Aura.badges(Aura.wear("Legendary", 1, 1))).to.equal("✨💫")
		expect(Aura.badges(Aura.wear("Secret", 1, 1))).to.equal("✨💫🪽")
	end)

	it("con 40 secretos no se pasa de 60 Beam, 4 alas, 6 cintas ni 80 partículas por segundo", function()
		local list: { Aura.Candidate } = {}
		for i = 1, 40 do
			local wear = Aura.wear("Secret", 1, 1)
			table.insert(list, { distance = i, star = true, full = false, lit = false, wear = wear })
		end
		Aura.pick(list)
		local beams, wings, ribbons = 0, 0, 0
		for index, candidate in list do
			local loops = candidate.loops or 0
			-- todos los completos conservan al menos un anillo; los demás, nada
			expect(loops >= 1).to.equal(index <= Aura.FULL)
			beams += loops * Aura.RING_BEAMS + (if candidate.winged then Aura.WING_BEAMS else 0)
			wings += if candidate.winged then 1 else 0
			ribbons += if candidate.ribboned then 1 else 0
			expect(candidate.winged == true).to.equal(index <= Aura.WINGS)
		end
		expect(beams).to.equal(Aura.BEAMS)
		expect(Aura.BEAMS).to.equal(60)
		expect(wings).to.equal(4)
		expect(ribbons).to.equal(6)
		expect(Aura.FULL * Aura.RATE + Aura.BURST / Aura.BURST_GAP <= Aura.PARTICLES).to.equal(true)
	end)
end
