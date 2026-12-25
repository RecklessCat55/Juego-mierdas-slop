local Tree = require("./tree")
local shared, load = Tree.mount("src/shared")
local Config = load(shared.Config)
local Economy = load(shared.Util.Economy)
local Herding = load(shared.Util.Herding)
local RunSim = load(shared.Util.RunSim)
local Species = load(shared.Species)
local Rng = load(shared.Kit.Rng)
local function world(zone, seed, n)
	local rng = Rng.new(seed)
	local animals, list, id = {}, {}, 0
	for z = zone, math.min(12, zone + 2) do
		list[z] = {}
		for i = 1, n do
			local species, size, mut = Herding.roll(rng, z, {weatherChance=0, weatherMutation=1, needsStar=false, mutationMult=0})
			local taken = {}
			for _, a in list[z] do table.insert(taken, a.seed) end
			id += 1
			local hp = Economy.animalHp(species, size, mut, z)
			local a = {id=id, zone=z, species=species, size=size, mutation=mut, seed=Herding.seat(rng, taken, size), hp=hp, maxHp=hp}
			animals[id] = a
			table.insert(list[z], a)
		end
	end
	return {
		inZone = function(z) return list[z] or {} end,
		get = function(i) return animals[i] end,
		hurt = function(i, amount)
			local a = animals[i]
			a.hp = math.max(0, a.hp - amount)
			if a.hp <= 0 then
				animals[i] = nil
				table.remove(list[a.zone], table.find(list[a.zone], a))
				Herding.forget(a.seed, a.zone)
			end
			return a.hp
		end,
		take = function() return true end,
	}
end
for seed = 1, 8 do
	Herding.reset()
	local zone = (seed - 1) % 4 + 1
	local profile = {power=zone*9, spin=4+zone, magnet=zone, pen=0, top="wood", tops={}, rebirths=0, pets={}, index={}, perks={cash=0,power=0,bounty=0,offline=0}}
	local t0 = os.clock()
	local r = RunSim.run({stats=Economy.stats(profile,1), launch=1.25, world=world(zone, seed, 16), now=1.79e9+seed*31, startZone=zone, startX=0, unlocked=zone, wallHp=Economy.wallHp(zone), wallHpOf=Economy.wallHp, focus=0, rng=Rng.new(seed)})
	local kinds = {}
	for _, e in r.events do kinds[e.kind] = (kinds[e.kind] or 0) + 1 end
	local names = {}
	for name, k in RunSim.KIND do if kinds[k] then table.insert(names, name..":"..kinds[k]) end end
	table.sort(names)
	print(string.format("seed %d zona %d dur %.1f combo %d hits %d ev %d cpu %.1fms | %s", seed, zone, r.duration, r.combo, r.hits, #r.events, (os.clock()-t0)*1000, table.concat(names, " ")))
end
