--!nocheck
--[[
	Lo que sale en las portadas de este juego, construido por su propio código:
	  animal/<especie>/<mutación>   peonza/<id>   decorado/<nombre>
	  zona/<n>   muro/<n>   parcela/<n>   estadio   plaza
]]
return function(p, t)
	local c = p:entra({ nombre = "Ana", id = 1001 })
	p:corre(4)
	local Make = p:modulo(c, "Shared.Kit.Make")
	local AnimalArt = p:modulo(c, "Shared.Art.AnimalArt")
	local TopArt = p:modulo(c, "Shared.Art.TopArt")
	local Species = p:modulo(c, "Shared.Species")
	local Tops = p:modulo(c, "Shared.Tops")
	local Zones = p:modulo(c, "Shared.Zones")
	local Props = p:modulo(p.servidores[1], "Art.Props")

	local modelos = {}
	p:como(c, function()
		for _, especie in Species.list do
			for m, mutacion in Species.MUTATIONS do
				modelos[`animal/{especie.id}/{mutacion.id}`] = (Make.rig(especie.id, AnimalArt.pieces(especie, m)))
			end
		end
		for _, peonza in Tops.list do
			modelos[`peonza/{peonza.id}`] = (Make.rig(peonza.id, TopArt.pieces(peonza.id)))
		end
		for nombre, piezas in Props do
			modelos[`decorado/{nombre}`] = (Make.rig(nombre, piezas))
		end
	end)

	local espacio = c.servicios.Workspace
	local zonas = {}
	for i, zona in Zones do
		modelos[`zona/{i}`] = espacio.Map.Zones[tostring(i)]
		zonas[i] = {
			id = zona.id,
			suelo = t.hex(zona.ground),
			suelo2 = t.hex(zona.ground2),
			borde = t.hex(zona.edge),
			muro = t.hex(zona.wall),
			muro2 = t.hex(zona.wall2),
		}
	end
	for _, muro in espacio.Walls:GetChildren() do
		modelos[`muro/{string.match(muro.Name, "%d+")}`] = muro
	end
	for _, parcela in espacio.Map.Plots:GetChildren() do
		modelos[`parcela/{parcela.Name}`] = parcela
	end
	modelos.estadio = espacio.Map.Stadium
	modelos.plaza = espacio.Map.Plaza
	return modelos, { zonas = zonas }
end
