--!strict
--[[
	El dibujo de cada coche: una lista de piezas, como un juguete de construcción. Lo
	usan las pistas, el desfile, la carrera y las miniaturas de los menús.
	Un coche normal mide unos 8 studs de largo (z) y 5 de ancho (x), pisa en y = 0 y
	mira a −Z.
]]

local Cars = require(script.Parent.Parent.Cars)
local Make = require(script.Parent.Parent.Kit.Make)

local CarArt = {}

CarArt.LENGTH = 8

--- Piezas de un modelo con su acabado (índice de Cars.MUTATIONS).
function CarArt.pieces(id: string, mutation: number): { Make.Piece }
	local tier = Cars.indexOf[id] or 1
	local color = Cars.MUTATIONS[mutation].color or Color3.fromHSV((tier * 0.137) % 1, 0.7, 0.95)
	local pieces: { Make.Piece } = {
		{ s = "block", z = Vector3.new(4.6, 1.6, 7.6), p = Vector3.new(0, 1.7, 0), c = color },
		{ s = "block", z = Vector3.new(3.8, 1.5, 3.6), p = Vector3.new(0, 3.2, 0.4), c = color },
	}
	for _, x in { -2.3, 2.3 } do
		for _, z in { -2.4, 2.4 } do
			local wheel: Make.Piece = {
				s = "cyl",
				z = Vector3.new(0.9, 1.8, 1.8),
				p = Vector3.new(x, 0.9, z),
				c = Color3.fromRGB(40, 36, 52),
			}
			table.insert(pieces, wheel)
		end
	end
	return pieces
end

return CarArt
