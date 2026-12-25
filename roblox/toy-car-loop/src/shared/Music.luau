--!strict
--[[
	Las canciones de cada momento: suena la primera que cargue; si ninguna, silencio.
	Para cambiar una, pon otro número (Toolbox de Studio → Audio → Copy Asset ID). Volumen 0…1.
]]

local SoundIds = require(script.Parent.SoundIds)

type Song = {
	id: number,
	title: string?,
	author: string?,
	label: string?,
	volume: number?,
	speed: number?,
	effect: string?,
}

-- Monstercat en Roblox (acuerdo de 2020). Número visto en listados web, SIN comprobar en Studio.
local PLAY: Song = { id = 5410085763, title = "PLAY", author = "Tokyo Machine", label = "Monstercat", volume = 0.13 }
-- creator-docs, tutorials/use-case-tutorials/audio/add-3D-audio.md («cheerful, celebratory»)
local DOCS = 1846248593

local room: { Song } = {
	PLAY,
	{ id = DOCS, title = "Celebratory (ejemplo de la documentación)", author = "Roblox", volume = 0.18 },
	{ id = SoundIds.music, title = "Pista", author = "propia" },
}
-- la carrera contra Nyx: lo mismo, más rápido
local race: { Song } = {
	{ id = PLAY.id, title = PLAY.title, author = PLAY.author, label = PLAY.label, volume = 0.14, speed = 1.1 },
	{ id = DOCS, title = "Celebratory (ejemplo, acelerada)", author = "Roblox", volume = 0.19, speed = 1.12 },
	{ id = SoundIds.nyx, title = "Nyx", author = "propia" },
}

return {
	sites = { room = room, race = race } :: { [string]: { Song } },
	desks = {} :: { [string]: { [string]: { [string]: number } } },
}
