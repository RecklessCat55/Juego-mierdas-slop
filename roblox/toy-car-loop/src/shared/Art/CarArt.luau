--!strict
--[[
	El dibujo de cada coche: una lista de piezas, como un juguete de construcción. Lo
	usan las pistas, el desfile, la carrera y las miniaturas de los menús. Los modelos
	están en Cars1, Cars2 y Cars3 (por rareza) y sus ayudantes en CarParts; aquí sólo
	se montan: ruedas, acabado y nivel de detalle.

	Medidas: ninguno pasa de 6,9 de ancho (no roza los postes de los arcos ni, a tamaño
	colosal de pista, se sale de los 10 studs de asfalto) ni de 7,35 de alto.
]]

local Cars = require(script.Parent.Parent.Cars)
local P = require(script.Parent.CarParts)

type Piece = P.Piece

local CarArt = {}

local MODELS: { [string]: () -> P.Model } = {}
for _, file in { require(script.Parent.Cars1), require(script.Parent.Cars2), require(script.Parent.Cars3) } do
	for id, build in file do
		MODELS[id] = build
	end
end

local WHITE = Color3.fromHex("FFFFFF")
local SHADE = Color3.fromHex("140E22")

local MATERIALS: { [string]: Enum.Material } = {
	gold = Enum.Material.Foil,
	candy = Enum.Material.Glass,
	bubble = Enum.Material.Ice,
	disco = Enum.Material.DiamondPlate,
}

local function luma(color: Color3): number
	return color.R * 0.3 + color.G * 0.6 + color.B * 0.1
end

local function volume(piece: Piece): number
	return piece.z.X * piece.z.Y * piece.z.Z
end

--- Repinta la carrocería conservando sus claros y oscuros respecto al color principal
--- (el de la primera pieza).
local function repaint(paint: { Piece }, mutation: Cars.Mutation): { Piece }
	local color = mutation.color :: Color3
	local main = paint[1]
	for _, piece in paint do
		if volume(piece) > volume(main) then
			main = piece
		end
	end
	local list: { Piece } = {}
	for i, piece in paint do
		local copy = table.clone(piece)
		local contrast = luma(piece.c) - luma(paint[1].c)
		copy.c = if contrast > 0
			then color:Lerp(WHITE, math.min(contrast * 1.5, 0.65))
			else color:Lerp(SHADE, math.min(-contrast * 1.3, 0.55))
		-- en el óvalo el material no se ve, y Neon no puede llevar
		if piece.s ~= "egg" then
			copy.m = MATERIALS[mutation.id]
			-- el fosforito sólo enciende lo que ya contrastaba: si no, se borra la forma
			if mutation.id == "glow" and math.abs(contrast) > 0.1 then
				copy.m = Enum.Material.Neon
			end
		end
		-- la habitación busca este nombre para ponerle destellos durante un suceso
		if piece == main then
			copy.n = "Shine"
		end
		list[i] = copy
	end
	return list
end

local cache: { [string]: { Piece } } = {}

--- Dónde apoya cada grupo de piezas en la carrocería de un modelo.
function CarArt.mount(id: string): P.Mount
	return (MODELS[id] or MODELS.woody)().mount :: P.Mount
end

--- Piezas de un modelo con su acabado (índice de Cars.MUTATIONS). Con `light`, el
--- modelo ligero para verlo de lejos: sin las piezas de detalle.
function CarArt.pieces(id: string, mutation: number, light: boolean?): { Piece }
	local key = `{id}|{mutation}|{light == true}`
	local found = cache[key]
	if not found then
		local model = (MODELS[id] or MODELS.woody)()
		local finish = Cars.MUTATIONS[mutation] or Cars.MUTATIONS[1]
		local paint = if finish.color then repaint(model.paint, finish) else model.paint
		local rarity = ((Cars.indexOf[id] or 1) - 1) // 6 + 1
		-- del Mítico en adelante las llantas brillan
		local all = P.join(paint, model.trim, P.wheels(model, rarity >= 5))
		local list: { Piece } = {}
		for _, piece in all do
			if not (light and piece.d) then
				table.insert(list, piece)
			end
		end
		found = list
		cache[key] = list
	end
	return table.clone(found :: { Piece })
end

return CarArt
