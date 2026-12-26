--!strict
--[[ Dónde está cada cosa en el mundo. Servidor y clientes leen las mismas fórmulas. ]]

local Config = require(script.Parent.Parent.Config)

local Herding = require(script.Parent.Herding)

local W = Config.World

local Layout = {}

Layout.PEN_COLUMNS = 5
--- parcelas de otros jugadores: sólo se dibujan sus mejores animales
Layout.OTHERS_SHOWN = 8

--- Único paso de las coordenadas de la simulación (x, z de una zona) al mundo.
--- (Cuando cada zona sea una isla, sólo cambia esto.)
function Layout.place(_zone: number, x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

function Layout.plotCenter(index: number): Vector3
	return Vector3.new((index - (W.plots + 1) / 2) * W.plotWidth, 0, W.plotDepth / 2)
end

--- Hueco de un animal en el corral, mirando al campo. El 1 es el mejor: primera fila.
function Layout.pen(index: number, slot: number): CFrame
	local column = (slot - 1) % Layout.PEN_COLUMNS
	local row = (slot - 1) // Layout.PEN_COLUMNS
	-- del centro hacia fuera: 3,2,4,1,5
	local order = { 0, -1, 1, -2, 2 }
	local center = Layout.plotCenter(index)
	return CFrame.new(center.X + order[column + 1] * 8.2, 0.6, center.Z + 21 - row * 7.6) * CFrame.Angles(0, math.pi, 0)
end

--- La casita de una parcela (el suelo, en su centro): al fondo, detrás del corral.
function Layout.lodge(index: number): Vector3
	local center = Layout.plotCenter(index)
	return Vector3.new(center.X - 13, 0.6, center.Z - 21.5)
end

--- Sitio desde el que cada jugador lanza en cada zona, mirando hacia +Z.
function Layout.launch(zone: number, index: number): CFrame
	local x = (index - (W.plots + 1) / 2) * 11
	local z = Herding.zoneStart(zone) - 3
	return CFrame.lookAt(Vector3.new(x, 3.2, z), Vector3.new(x, 3.2, z + 10))
end

function Layout.wallZ(zone: number): number
	return Herding.zoneStart(zone) + W.zoneLength - 1
end

--- Tableros de la plaza: 1 y 2 clasificaciones, 3 pronóstico del cielo.
function Layout.board(which: number): CFrame
	local x = (which - 2) * 34
	return CFrame.lookAt(Vector3.new(x, 11, -14), Vector3.new(x, 11, 40))
end

--- El cuenco de los duelos (docs/DUELOS.md), su campana y el tablero de copas: en la
--- plaza, entre los tableros y el estadio.
Layout.DUEL_RADIUS = 13

function Layout.duel(): Vector3
	return Vector3.new(0, 0, -60)
end

--- Altura del suelo del cuenco de duelos a una distancia de su centro.
function Layout.duelHeight(radius: number): number
	return 0.6 + 1.8 * (radius / Layout.DUEL_RADIUS) ^ 2
end

function Layout.bell(): Vector3
	return Vector3.new(-20, 0, -48)
end

function Layout.cupBoard(): CFrame
	return CFrame.lookAt(Vector3.new(30, 11, -52), Vector3.new(16, 11, 20))
end

--- Altura del cuenco del estadio a una distancia del centro.
function Layout.bowlHeight(radius: number): number
	return 1.2 + 8 * (radius / W.bowlRadius) ^ 2
end

return Layout
