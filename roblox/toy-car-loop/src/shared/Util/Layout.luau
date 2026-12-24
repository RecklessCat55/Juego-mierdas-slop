--!strict
--[[ Dónde está cada cosa en el mundo. Servidor y clientes leen las mismas fórmulas. ]]

local Config = require(script.Parent.Parent.Config)
local TrackPath = require(script.Parent.TrackPath)

local W = Config.World

local Layout = {}

--- En qué punto de la vuelta sale cada coche: añadir uno no mueve a los demás y
--- siempre quedan repartidos.
local SPOTS = { 0, 8, 4, 12, 2, 10, 6, 14, 1, 9, 5, 13 }

--- Parte de la vuelta (0..1) que lleva de ventaja el coche del sitio `slot`.
function Layout.spot(slot: number): number
	return SPOTS[(slot - 1) % #SPOTS + 1] / 16
end

--- Centro de la alfombra de una parcela, mirando al desfile. En estas coordenadas
--- locales se dibuja la pista: −Z es el frente (la meta), +Z el fondo.
function Layout.plot(index: number): CFrame
	local side = if index % 2 == 1 then -1 else 1
	local row = (index + 1) // 2
	local center = Vector3.new(side * W.plotX, 0, (row - (W.plots / 2 + 1) / 2) * W.plotGap)
	return CFrame.lookAt(center, center - Vector3.new(side, 0, 0))
end

--- Donde aparece el jugador: delante de su meta, mirando a la pista.
function Layout.spawn(index: number): CFrame
	return Layout.plot(index) * CFrame.new(-9, 3.4, -W.plotDepth / 2 + 5) * CFrame.Angles(0, math.pi, 0)
end

--- Un coche del desfile a `travelled` studs de la salida, mirando hacia donde va.
function Layout.belt(travelled: number): CFrame
	local at = Vector3.new(0, 2, travelled - W.beltLength / 2)
	return CFrame.lookAt(at, at + Vector3.new(0, 0, 1))
end

--- Tableros del fondo: 1 y 2 clasificaciones, 3 lo próximo que va a pasar.
function Layout.board(which: number): CFrame
	local at = Vector3.new((which - 2) * 36, 15, W.beltLength / 2 + 34)
	return CFrame.lookAt(at, at - Vector3.new(0, 0, 1))
end

--- Pista de la carrera: un óvalo enorme por encima de las parcelas.
local ring: TrackPath.Path? = nil
function Layout.ring(): TrackPath.Path
	local path = ring
	if not path then
		local x, z, y = W.ringX, W.ringZ, W.ringY
		path = TrackPath.of({
			{ x = 0, z = -z, y = y },
			{ x = x * 0.62, z = -z, y = y },
			{ x = x * 0.92, z = -z * 0.9, y = y },
			{ x = x, z = -z * 0.62, y = y + 1 },
			{ x = x, z = 0, y = y + 9 },
			{ x = x, z = z * 0.62, y = y + 2 },
			{ x = x * 0.92, z = z * 0.9, y = y },
			{ x = x * 0.62, z = z, y = y },
			{ x = 0, z = z, y = y + 7 },
			{ x = -x * 0.62, z = z, y = y },
			{ x = -x * 0.92, z = z * 0.9, y = y },
			{ x = -x, z = z * 0.62, y = y + 2 },
			{ x = -x, z = 0, y = y + 9 },
			{ x = -x, z = -z * 0.62, y = y + 1 },
			{ x = -x * 0.92, z = -z * 0.9, y = y },
			{ x = -x * 0.62, z = -z, y = y },
		})
		ring = path
	end
	return path :: TrackPath.Path
end

--- Sitio de un corredor: `lane` va de −1 (izquierda) a 1 y puede ser intermedio.
function Layout.racer(distance: number, lane: number): CFrame
	return TrackPath.at(Layout.ring(), distance) * CFrame.new(lane * W.laneWidth, 0.3, 0)
end

return Layout
