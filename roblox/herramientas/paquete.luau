--!nocheck
--[[
	Abre el .rbxl compilado y comprueba que lleva exactamente el código de src:
	ni un script de más, ni uno de menos, ni una prueba dentro.
		cd roblox && lune run herramientas/paquete.luau <proyecto> <fichero.rbxl>
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local proyecto, fichero = process.args[1], process.args[2]
assert(proyecto and fichero, "uso: lune run herramientas/paquete.luau <proyecto> <fichero.rbxl>")

local juego = roblox.deserializePlace(fs.readFile(fichero))
local dentro, total = {}, 0
for _, d in juego:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		dentro[d:GetFullName()] = d.Source
		total += 1
	end
end

local problemas = {}
local vistos = 0
local function carpeta(ruta, nombre)
	for _, entrada in fs.readDir(ruta) do
		local entera = ruta .. "/" .. entrada
		if fs.isDir(entera) then
			carpeta(entera, `{nombre}.{entrada}`)
		elseif string.sub(entrada, -10) == ".spec.luau" then
			local clave = `{nombre}.{string.sub(entrada, 1, -6)}`
			if dentro[clave] then
				table.insert(problemas, `lleva una prueba dentro: {clave}`)
			end
		elseif string.sub(entrada, -5) == ".luau" then
			local corto = string.gsub(string.gsub(string.gsub(entrada, "%.luau$", ""), "%.server$", ""), "%.client$", "")
			local clave = if corto == "init" then nombre else `{nombre}.{corto}`
			vistos += 1
			if dentro[clave] == nil then
				table.insert(problemas, `falta {clave}`)
			elseif dentro[clave] ~= fs.readFile(entera) then
				table.insert(problemas, `{clave} no es el de src`)
			end
			dentro[clave] = nil
		end
	end
end
local base = proyecto .. "/src/"
carpeta(base .. "shared", "ReplicatedStorage.Shared")
carpeta(base .. "server", "ServerScriptService.Server")
carpeta(base .. "client", "StarterPlayer.StarterPlayerScripts.Client")
for clave in dentro do
	table.insert(problemas, `sobra {clave}`)
end
local ws = juego:GetService("Workspace")
if ws.StreamingEnabled ~= false then
	table.insert(problemas, "StreamingEnabled debería estar apagado")
end
for _, problema in problemas do
	print("✗ " .. problema)
end
print(`{fichero}: {total} scripts, {vistos} ficheros, {#problemas} problemas, {#fs.readFile(fichero) // 1024} KB`)
process.exit(if #problemas > 0 then 1 else 0)
