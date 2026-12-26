--!strict
--[[
	Lo que se ponen los animales que ganan duelos (docs/DUELOS.md): cinta, corona y aura.
	Sólo adorno. Son piezas que se añaden a las del animal antes de montar el modelo.
]]

local Make = require(script.Parent.Parent.Kit.Make)

local MedalArt = {}

local RED = Color3.fromHex("FF2E55")
local GOLD = Color3.fromHex("FFC91F")

--- Añade a `pieces` los adornos de la medalla (0…3) de un animal de esa altura.
function MedalArt.add(pieces: { Make.Piece }, medal: number, height: number): { Make.Piece }
	if medal <= 0 then
		return pieces
	end
	local out = table.clone(pieces)
	-- cinta: un lazo de lado sobre la cabeza
	for side = -1, 1, 2 do
		table.insert(
			out,
			{
				s = "wedge",
				z = Vector3.new(0.4, 0.9, 1),
				p = Vector3.new(1.1 + side * 0.45, height * 0.86, -0.7),
				r = Vector3.new(0, side * 90, 0),
				c = RED,
				shadow = false,
			} :: Make.Piece
		)
	end
	table.insert(
		out,
		{
			s = "ball",
			z = Vector3.one * 0.5,
			p = Vector3.new(1.1, height * 0.86, -0.7),
			c = RED,
			shadow = false,
		} :: Make.Piece
	)
	if medal >= 2 then
		table.insert(
			out,
			{
				z = Vector3.new(1.7, 0.45, 1.7),
				p = Vector3.new(0, height + 0.45, -0.6),
				c = GOLD,
				m = Enum.Material.Neon,
				shadow = false,
			} :: Make.Piece
		)
		for index = -1, 1 do
			table.insert(
				out,
				{
					z = Vector3.new(0.4, 0.8, 0.4),
					p = Vector3.new(index * 0.65, height + 1, -0.6),
					c = GOLD,
					m = Enum.Material.Neon,
					shadow = false,
				} :: Make.Piece
			)
		end
	end
	if medal >= 3 then
		table.insert(
			out,
			{
				s = "cyl",
				z = Vector3.new(0.15, 7, 7),
				p = Vector3.new(0, 0.2, 0),
				r = Vector3.new(0, 0, 90),
				c = GOLD,
				m = Enum.Material.Neon,
				t = 0.6,
				shadow = false,
			} :: Make.Piece
		)
	end
	return out
end

return MedalArt
