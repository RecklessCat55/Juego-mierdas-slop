--!strict
--[[
	Qué coche sale en el desfile. Cada uno se elige pensando en un jugador de la sala,
	por turnos: casi siempre algo que puede pagar, y de vez en cuando un sueño. Quien
	lo pague primero se lo queda. No hay suerte de pago ni nada que comprar aquí.
]]

local Cars = require(script.Parent.Parent.Cars)
local Config = require(script.Parent.Parent.Config)
local Rng = require(script.Parent.Parent.Kit.Rng)

local Parade = {}

--- El mejor modelo que se puede pagar con ese dinero.
function Parade.reach(money: number): number
	local reach = 1
	for index, car in Cars.list do
		if car.price <= money then
			reach = index
		end
	end
	return reach
end

--- Siguiente modelo que sí sale en el desfile, hacia abajo.
local function onSale(index: number): number
	while index > 1 and Cars.SPECIAL[Cars.list[index].id] do
		index -= 1
	end
	return index
end

export type Options = {
	--- alcance del jugador al que le toca
	reach: number,
	--- probabilidad extra de un acabado por lo que pasa en la habitación
	eventChance: number,
	eventMutation: number,
	mutationMult: number,
}

--- Devuelve (modelo, tamaño, acabado).
function Parade.roll(rng: Rng.Rng, options: Options): (number, number, number)
	local pick = rng:weighted(Config.Parade.offsets, function(offset): number
		return offset.weight
	end)
	local car = onSale(math.clamp(options.reach + pick.step, 1, #Cars.list))
	local size = 1
	local roll = rng:next()
	for index = #Cars.SIZES, 2, -1 do
		roll -= Cars.SIZES[index].chance
		if roll < 0 then
			size = index
			break
		end
	end
	local mutation = 1
	if rng:chance(options.eventChance * options.mutationMult) then
		mutation = options.eventMutation
	elseif rng:chance(0.012 * options.mutationMult) then
		mutation = Cars.mutationOf.gold
	end
	return car, size, mutation
end

--- Segundos hasta el próximo coche según la gente que haya.
function Parade.interval(players: number): number
	local p = Config.Parade
	local full = math.clamp((players - 1) / (Config.World.plots - 1), 0, 1)
	return p.every + (p.everyFull - p.every) * full
end

--- Studs recorridos por un coche que salió en `born`, o nil si ya se ha ido.
function Parade.travelled(born: number, now: number): number?
	local gone = (now - born) * Config.Parade.speed
	return if gone >= 0 and gone < Config.World.beltLength then gone else nil
end

return Parade
