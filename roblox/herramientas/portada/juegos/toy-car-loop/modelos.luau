--!nocheck
--[[
	Lo que sale en las portadas de este juego, construido por su propio código:
	  coche/<id>/<acabado>   puerta/<tipo>   pista/<circuito>   carrera   habitacion/…
	Los datos llevan la curva de cada pista (para poner coches encima) y sus piruetas.
]]
local roblox = require("@lune/roblox")
local CFrame, Color3 = roblox.CFrame, roblox.Color3

return function(p)
	local c = p:entra({ nombre = "Ana", id = 1001 })
	p:corre(4)
	local Make = p:modulo(c, "Shared.Kit.Make")
	local CarArt = p:modulo(c, "Shared.Art.CarArt")
	local GateArt = p:modulo(c, "Shared.Art.GateArt")
	local Cars = p:modulo(c, "Shared.Cars")
	local Gates = p:modulo(c, "Shared.Gates")
	local Tracks = p:modulo(c, "Shared.Tracks")
	local TrackPath = p:modulo(c, "Shared.Util.TrackPath")
	local Layout = p:modulo(c, "Shared.Util.Layout")
	local Config = p:modulo(c, "Shared.Config")
	local Road = p:modulo(c, "Art.Road")

	local modelos = {}
	local datos = { pistas = {}, mundo = {} }

	local function curva(path)
		local marcos = {}
		for i, marco in path.frames do
			local m = { marco:GetComponents() }
			for j, x in m do
				m[j] = math.round(x * 10000) / 10000
			end
			marcos[i] = m
		end
		return { largo = path.length, paso = path.step, marcos = marcos, piruetas = path.stunts, llano = path.flat }
	end

	p:como(c, function()
		for _, coche in Cars.list do
			for i, acabado in Cars.MUTATIONS do
				modelos[`coche/{coche.id}/{acabado.id}`] = (Make.rig(coche.id, CarArt.pieces(coche.id, i)))
			end
		end
		for _, puerta in Gates.list do
			modelos[`puerta/{puerta.id}`] = (Make.rig(puerta.id, GateArt.pieces(puerta.id)))
		end
		for i, pista in Tracks do
			local path = TrackPath.get(i)
			modelos[`pista/{pista.id}`] = Road.build(path, CFrame.identity, {
				road = Color3.fromHex(pista.road),
				rail = Color3.fromHex(pista.rail),
				width = Config.World.trackWidth,
			}, c.servicios.Workspace)
			datos.pistas[pista.id] = curva(path)
		end
		-- el óvalo de la carrera, con los mismos colores que usa RaceView
		modelos.carrera = Road.build(Layout.ring(), CFrame.identity, {
			road = Color3.fromRGB(62, 54, 92),
			rail = Color3.fromRGB(255, 96, 150),
			width = Config.World.laneWidth * 3 + 3,
		}, c.servicios.Workspace)
		datos.pistas.carrera = curva(Layout.ring())
	end)

	local Props = p:modulo(p.servidores[1], "Art.Props")
	p:como(c, function()
		for nombre, hace in Props do
			if type(hace) == "function" and not table.find({ "box", "ball", "CX", "CY", "CZ" }, nombre) then
				-- el cubo y el lápiz piden color
				local color = if nombre == "cube" then "FF5A5F" elseif nombre == "pencil" then "FFD23B" else nil
				modelos[`juguete/{nombre}`] = (Make.rig(nombre, hace(color)))
			end
		end
	end)

	modelos.mundo = c.servicios.Workspace.Map
	datos.mundo = {
		plotX = Config.World.plotX,
		plotGap = Config.World.plotGap,
		ancho = Config.World.trackWidth,
	}
	return modelos, datos
end
