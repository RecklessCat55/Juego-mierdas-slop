--!strict
-- Mide el ritmo con bots que juegan con las reglas reales.
--   lune run tests/balance                    → 120 min con tres habilidades
--   lune run tests/balance 180 skill=0.4      → minutos y sólo ese bot
--   lune run tests/balance 90 Gates.costGrowth=7 coche.valor=1.45 puerta.mult.step=0.1
--                                             → prueba números sin tocar el código
local process = require("@lune/process")
local Bot = require("./bot")

local minutes, skills, seeds = tonumber(process.args[1]) or 120, { 0.1, 0.4, 0.8 }, 1
for index = 2, #process.args do
	local path, text = string.match(process.args[index], "^([%w%._]+)=([%-%d%.e%+]+)$")
	local value = tonumber(text)
	assert(path and value, `no entiendo «{process.args[index]}»`)
	if path == "skill" then
		skills = { value }
	elseif path == "seeds" then
		seeds = value
	else
		Bot.set(path, value)
	end
end

local function clock(s: number): string
	return string.format("%d:%02d", s // 60, math.floor(s % 60))
end
local UNITS = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }
local function short(n: number): string
	local unit = 1
	while n >= 1000 and unit < #UNITS do
		n /= 1000
		unit += 1
	end
	return string.format(if n < 10 then "%.1f%s" else "%.0f%s", n, UNITS[unit])
end

for _, skill in skills do
	print(`— habilidad {skill}`)
	for seed = 1, seeds do
		local r = Bot.play({
			skill = skill,
			seed = seed * 977,
			minutes = minutes,
			onMinute = if seed > 1
				then nil
				else function(minute, state)
					if minute % 5 ~= 0 and minute ~= 1 and minute ~= 3 then
						return
					end
					local p = state.profile
					-- el mejor propio: el de Nyx va delante, pero escala con él
					local nyx = p.garage[1].c == "nyx"
					local best = p.garage[if nyx and p.garage[2] then 2 else 1]
					local text = string.format(
						"  %3d′  $%-6s %-7s motor %-3d vel %-2d coches %d/%d  %s  mejor %s%d%d%s  r%d",
						minute,
						short(state.cash),
						short(state.idle) .. "/s",
						p.engine,
						p.speed,
						#p.garage,
						1 + p.cars + (if nyx then 1 else 0),
						table.concat(state.kinds, " "),
						best.c,
						best.z,
						best.m,
						if nyx then "+nyx" else "",
						p.rebirths
					)
					print(text)
				end,
		})
		local gates: { string }, marks: { string } = {}, {}
		for n = 2, 12 do
			if r.gates[n] then
				table.insert(gates, `{n}@{clock(r.gates[n])}`)
			end
		end
		for n, at in r.rebirths do
			marks[n] = `r{n}@{clock(at)}(coche {r.cars[n]})`
		end
		print(`  1ª compra {clock(r.first)} · mayor espera {clock(r.longest)} · {r.bought} compras`)
		print(`  puertas {table.concat(gates, " ")} · {table.concat(marks, " ")}`)
		local nyx = if r.nyx then clock(r.nyx) else "no llega"
		print(`  carreras ganadas {r.wins} · coche de Nyx {nyx}`)
	end
end
