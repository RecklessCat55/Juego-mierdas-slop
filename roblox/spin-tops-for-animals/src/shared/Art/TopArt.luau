--!strict
--[[ Las peonzas, por piezas. La punta está en y = 0 y giran sobre el eje Y. ]]

local Make = require(script.Parent.Parent.Kit.Make)
local Tops = require(script.Parent.Parent.Tops)

type Piece = Make.Piece

local TopArt = {}

local NEON = Enum.Material.Neon
local FOIL = Enum.Material.Foil

local cache: { [string]: { Piece } } = {}

local function build(top: Tops.Top): { Piece }
	local body, trim, tip = Color3.fromHex(top.colors[1]), Color3.fromHex(top.colors[2]), Color3.fromHex(top.colors[3])
	local list: { Piece } = {}
	local function add(piece: Piece)
		table.insert(list, piece)
	end
	--- disco horizontal: base, alto, diámetro
	local function disc(y: number, h: number, d: number, color: Color3, material: Enum.Material?)
		add({
			s = "cyl",
			z = Vector3.new(h, d, d),
			p = Vector3.new(0, y + h / 2, 0),
			r = Vector3.new(0, 0, 90),
			c = color,
			m = material,
		})
	end
	local function box(
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3,
		turn: Vector3?,
		material: Enum.Material?
	)
		table.insert(list, { z = Vector3.new(sx, sy, sz), p = Vector3.new(x, y, z), c = color, r = turn, m = material })
	end
	local function ball(x: number, y: number, z: number, d: number, color: Color3, material: Enum.Material?)
		add({ s = "ball", z = Vector3.new(d, d, d), p = Vector3.new(x, y, z), c = color, m = material })
	end
	--- n piezas repartidas en círculo
	local function around(
		n: number,
		radius: number,
		y: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3,
		tilt: number?,
		material: Enum.Material?
	)
		for i = 1, n do
			local angle = i / n * math.pi * 2
			box(
				math.sin(angle) * radius,
				y,
				math.cos(angle) * radius,
				sx,
				sy,
				sz,
				color,
				Vector3.new(tilt or 0, math.deg(angle), 0),
				material
			)
		end
	end
	local shape = top.shape

	-- punta común
	disc(0, 0.5, 0.5, tip)
	disc(0.5, 0.5, 1.2, tip)

	if shape == "ball" then
		ball(0, 2.2, 0, 3.6, body)
		disc(1.9, 0.6, 3.9, trim)
		around(4, 1.95, 2.2, 0.7, 0.75, 0.3, tip)
		disc(3.8, 1.0, 0.7, tip)
	elseif shape == "saw" then
		disc(1.0, 0.6, 2.4, tip)
		disc(1.6, 0.5, 4.0, body, Enum.Material.DiamondPlate)
		around(8, 2.1, 1.85, 0.9, 0.35, 0.9, body, 0)
		disc(2.1, 0.5, 2.0, trim)
		disc(2.6, 1.1, 0.6, tip)
	elseif shape == "hammer" then
		disc(1.0, 0.8, 2.6, tip)
		disc(1.8, 0.8, 2.2, body)
		box(0, 2.2, 0, 4.6, 0.6, 0.8, trim)
		box(-2.5, 2.2, 0, 1.3, 1.5, 1.6, body)
		box(2.5, 2.2, 0, 1.3, 1.5, 1.6, body)
		disc(2.6, 1.1, 0.7, trim)
	elseif shape == "magnet" then
		disc(1.0, 0.7, 2.4, tip)
		disc(1.7, 0.9, 3.0, body)
		box(-1.7, 2.6, 0, 0.9, 1.9, 1.2, body)
		box(1.7, 2.6, 0, 0.9, 1.9, 1.2, body)
		box(-1.7, 3.8, 0, 0.95, 0.7, 1.25, trim)
		box(1.7, 3.8, 0, 0.95, 0.7, 1.25, trim)
		around(2, 1.5, 2.1, 0.5, 0.5, 0.3, trim)
	elseif shape == "drill" then
		disc(1.0, 0.7, 1.8, body)
		disc(1.7, 0.7, 2.6, trim)
		disc(2.4, 0.8, 3.4, body)
		around(3, 1.2, 1.7, 0.5, 1.7, 0.5, tip, 26)
		around(6, 1.7, 2.8, 0.6, 0.6, 0.4, tip)
		disc(3.2, 0.9, 0.8, trim)
	elseif shape == "comet" then
		ball(0, 2.1, 0, 2.8, trim, NEON)
		disc(1.7, 0.7, 3.8, body)
		around(5, 1.9, 2.3, 0.5, 1.3, 0.9, body, -34, NEON)
		disc(3.4, 0.9, 0.6, tip)
	elseif shape == "storm" then
		disc(1.0, 0.7, 2.6, tip)
		disc(1.7, 0.9, 3.8, body)
		around(4, 1.95, 2.2, 0.35, 1.7, 0.5, trim, 20, NEON)
		disc(2.6, 0.5, 2.2, trim, NEON)
		disc(3.1, 1.0, 0.6, tip)
	elseif shape == "twin" then
		disc(1.0, 0.7, 3.0, tip)
		disc(1.7, 0.5, 3.8, body)
		ball(-1.0, 2.9, 0, 1.9, trim)
		ball(1.0, 2.9, 0, 1.9, body)
		around(4, 1.9, 1.95, 0.6, 0.6, 0.3, trim)
	elseif shape == "ring" then
		ball(0, 2.3, 0, 2.2, Color3.new(0, 0, 0))
		disc(2.05, 0.35, 4.6, trim, NEON)
		disc(1.95, 0.5, 3.6, body)
		around(3, 2.3, 2.25, 0.7, 0.7, 0.7, body, 45)
		disc(3.4, 0.7, 0.5, trim, NEON)
	elseif shape == "phoenix" then
		disc(1.0, 0.8, 2.8, tip)
		disc(1.8, 0.8, 3.2, body)
		box(-2.3, 2.7, 0, 2.6, 0.35, 1.5, trim, Vector3.new(0, 12, -28), NEON)
		box(2.3, 2.7, 0, 2.6, 0.35, 1.5, trim, Vector3.new(0, 12, 28), NEON)
		box(0, 3.4, 0, 1.0, 1.4, 1.0, body)
		box(0, 3.5, -0.8, 0.4, 0.4, 0.7, trim)
	elseif shape == "star" then
		disc(1.0, 0.7, 2.0, tip)
		disc(1.7, 0.7, 2.6, body, FOIL)
		around(5, 1.8, 2.05, 1.0, 0.7, 1.9, body, 0, FOIL)
		around(5, 2.9, 2.05, 0.5, 0.5, 0.7, trim, 0, NEON)
		ball(0, 2.9, 0, 1.3, trim, NEON)
	elseif shape == "crown" then
		disc(1.0, 0.8, 2.8, tip)
		disc(1.8, 0.9, 3.6, body, FOIL)
		around(6, 1.6, 3.1, 0.7, 1.2, 0.4, body, 0, FOIL)
		around(6, 1.85, 2.25, 0.4, 0.4, 0.2, trim, 0, NEON)
		ball(0, 3.0, 0, 1.5, trim)
	elseif shape == "lanegra" then
		disc(1.0, 0.8, 3.0, tip)
		disc(1.8, 1.0, 4.2, body)
		around(8, 2.3, 2.3, 0.45, 0.5, 1.4, trim, 0, NEON)
		disc(2.8, 0.7, 2.8, body)
		disc(2.75, 0.2, 3.2, trim, NEON)
		disc(3.5, 1.2, 0.7, tip)
		ball(0, 4.8, 0, 0.9, trim, NEON)
	else -- classic
		disc(1.0, 0.7, 2.4, body)
		disc(1.7, 0.9, 3.7, body)
		disc(1.95, 0.35, 3.85, trim)
		around(4, 1.75, 2.15, 0.8, 0.8, 0.3, trim)
		disc(2.6, 0.6, 2.2, trim)
		disc(3.2, 1.2, 0.6, tip)
	end
	return list
end

function TopArt.pieces(id: string): { Piece }
	local pieces = cache[id]
	if not pieces then
		pieces = build(Tops.byId[id] or Tops.byId.wood)
		cache[id] = pieces
	end
	return pieces
end

return TopArt
