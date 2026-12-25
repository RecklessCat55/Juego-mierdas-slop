--!strict
--[[
	Cuántos niveles seguidos se pueden pagar de golpe. Pura: el servidor la usa para
	cobrar y la pantalla para decirlo antes, así el número que se ve es el que se compra.
]]

local Bulk = {}

--- tope de vueltas, por si una función de coste no crece: ninguna mejora llega tan lejos
local CAP = 5000

--- Devuelve el nivel en el que se queda, cuántas compras son y lo que cuestan juntas.
--- `following` dice qué nivel queda al comprar uno (por defecto, el siguiente) y `limit`,
--- cuántas compras como mucho. No crea tablas: se puede llamar a menudo.
function Bulk.plan(
	level: number,
	max: number,
	cash: number,
	cost: (level: number) -> number,
	following: ((level: number) -> number)?,
	limit: number?
): (number, number, number)
	local count, total = 0, 0
	local most = math.min(limit or CAP, CAP)
	while count < most and level < max do
		local sum = total + cost(level)
		-- escrito al revés para que un coste que no sea número tampoco pase
		if not (sum <= cash) then
			break
		end
		total = sum
		count += 1
		level = math.min(max, if following then following(level) else level + 1)
	end
	return level, count, total
end

return Bulk
