--!strict
--[[
	Las cuentas del editor: lo que da una vuelta con unas puertas u otras, y cómo se
	escribe. No pinta nada.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Gates = require(Shared.Gates)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Types = require(Shared.Types)

local Store = require(script.Parent.Parent.Kit.Store)

local Math = {}

Math.GOOD, Math.BAD, Math.GOLD = "#7CFF8A", "#FF8A8A", "#FFE14C"

function Math.signature(list: { Types.Gate }): string
	local parts: { string } = {}
	for index, gate in list do
		parts[index] = gate.k .. gate.l
	end
	return table.concat(parts, " ")
end

function Math.garage(): { Types.Car }
	local list = Store.get("garage")
	return if list and #list > 0 then list else { { c = "woody", z = 1, m = 1 } }
end

--- El perfil tal y como lo necesita Economy, con las puertas que se quieran probar.
function Math.profile(list: { Types.Gate }): any
	local up = Store.get("up") or { engine = 0, speed = 0, cars = 0 }
	return {
		engine = up.engine,
		speed = up.speed,
		cars = up.cars,
		garage = Math.garage(),
		gates = list,
		layout = math.max(1, Store.number("layout")),
		index = Store.get("index") or {},
		rebirths = Store.number("rebirths"),
		perks = Store.get("perks") or { cash = 0, turbo = 0, sale = 0, offline = 0 },
	}
end

--- Qué cambia al pasar de `before` a `list`: lo que da una vuelta o, si cambia la velocidad,
--- lo que entra por segundo (con la puerta de viento una vuelta vale lo mismo).
function Math.change(before: { Types.Gate }, list: { Types.Gate }): (boolean, number, number)
	if math.abs(LapSim.speed(list) - LapSim.speed(before)) > 1e-6 then
		return true, Economy.baseIncome(Math.profile(before)), Economy.baseIncome(Math.profile(list))
	end
	return false, Economy.lapValue(Math.profile(before)), Economy.lapValue(Math.profile(list))
end

function Math.tint(from: number, to: number): string?
	if to > from * 1.0001 then
		return Math.GOOD
	elseif to < from * 0.9999 then
		return Math.BAD
	end
	return nil
end

function Math.arrowText(from: number, to: number): string
	local color = Math.tint(from, to)
	local text = Fmt.cash(to)
	if color then
		text = `<font color="{color}">{text}</font>`
	end
	return `{Fmt.cash(from)} → {text}`
end

function Math.lapTitle(gates: { Types.Gate }, sec: boolean): string
	local cars = #Math.garage()
	if sec then
		return Loc.t("bld_sec")
	end
	local title = if cars > 1 then Loc.t("bld_lap_all", { n = cars }) else Loc.t("bld_lap")
	-- la media cuenta la vuelta fiesta, así que no cuadra con la suma de arriba
	for _, gate in gates do
		if gate.k == "jackpot" then
			return "🎉 " .. title
		end
	end
	return title
end

function Math.times(value: number): string
	if value >= 10 then
		return Fmt.short(value)
	end
	local text = string.format("%.2f", value)
	text = string.gsub(text, "0+$", "")
	return (string.gsub(text, "%.$", ""))
end

function Math.run(list: { Types.Gate }, lap: number?): (LapSim.Result, number, number)
	local cars = Math.garage()
	local base = Economy.carValue(cars[1], cars)
	return LapSim.run(base, list, #cars, lap or 1), base, Economy.unit(Math.profile(list))
end

--- Lo que hace la puerta `slot` al coche, escrito como se lee: «+$5» o «×2».
function Math.effectOf(list: { Types.Gate }, result: LapSim.Result, base: number, unit: number, slot: number): string
	local gate = list[slot]
	local before = if slot > 1 then result.steps[slot - 1] else base
	local after = result.steps[slot]
	if gate.k == "boost" then
		return `💨+{math.floor(LapSim.power("boost", gate.l) * 100 + 0.5)}%`
	end
	local sums = gate.k == "add" or (gate.k == "echo" and slot > 1 and list[slot - 1].k == "add")
	if sums then
		return "+" .. Fmt.cash((after - before) * unit)
	end
	return "×" .. Math.times(if before > 0 then after / before else 1)
end

function Math.effectColor(kind: string): string
	return if kind == "add" then Math.GOOD elseif kind == "boost" then "#8FD8FF" else "#FFB347"
end

--- La combinación que no está y cuya falta es de una sola puerta: primero añadiendo;
--- si no caben más, cambiando una.
function Math.nearCombo(gates: { Types.Gate }): (Gates.Combo?, string?, string?)
	if #gates == 0 then
		return nil, nil, nil
	end
	local active: { [string]: boolean } = {}
	for _, id in LapSim.combos(gates) do
		active[id] = true
	end
	local kinds = LapSim.kinds(gates)
	local available: { string } = {}
	for _, def in Gates.list do
		local count = 0
		for _, kind in kinds do
			count += if kind == def.id then 1 else 0
		end
		if def.rebirths <= Store.number("rebirths") and (not def.limit or count < def.limit) then
			table.insert(available, def.id)
		end
	end
	local best: Gates.Combo?, add: string?, from: string? = nil, nil, nil
	local function try(trial: { string }, kind: string, old: string?)
		for _, combo in Gates.combos do
			if
				not active[combo.id]
				and (best == nil or combo.mult > (best :: Gates.Combo).mult)
				and combo.test(trial)
			then
				best, add, from = combo, kind, old
			end
		end
	end
	if #gates < Store.number("slots") then
		for _, kind in available do
			for at = 1, #kinds + 1 do
				local trial = table.clone(kinds)
				table.insert(trial, at, kind)
				try(trial, kind, nil)
			end
		end
	else
		for at = 1, #kinds do
			for _, kind in available do
				if kind ~= kinds[at] then
					local trial = table.clone(kinds)
					trial[at] = kind
					try(trial, kind, kinds[at])
				end
			end
		end
	end
	return best, add, from
end

function Math.gateLabel(kind: string): string
	return `{Gates.byId[kind].icon} {Loc.t("gate_" .. kind)}`
end

--- Las puertas tras comprar una de este tipo, donde la va a poner el servidor.
function Math.after(gates: { Types.Gate }, kind: string): { Types.Gate }
	local list = table.clone(gates)
	local lesson = kind == "mult" and Store.number("step") < 5 and #list == 1 and list[1].k == "add"
	table.insert(list, if lesson then 1 else #list + 1, { k = kind, l = 1 })
	return list
end

function Math.count(gates: { Types.Gate }, kind: string): number
	local total = 0
	for _, gate in gates do
		total += if gate.k == kind then 1 else 0
	end
	return total
end

return Math
