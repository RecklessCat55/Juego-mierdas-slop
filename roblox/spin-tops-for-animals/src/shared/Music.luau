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

-- Monstercat en Roblox (acuerdo de 2020). Aprobadas por la moderación de Roblox; sin oír en Studio.
local CRAB_RAVE: Song =
	{ id = 5410086218, title = "Crab Rave", author = "Noisestorm", label = "Monstercat", volume = 0.13 }
local NEON: Song =
	{ id = 5410080857, title = "Neon", author = "F.O.O.L & Midranger", label = "Monstercat", volume = 0.14 }
-- creator-docs, tutorials/use-case-tutorials/audio/add-2D-audio.md («upbeat audio track»)
local DOCS = 1841461968

local field: { Song } = {
	CRAB_RAVE,
	{ id = DOCS, title = "Upbeat (ejemplo de la documentación)", author = "Roblox", volume = 0.18 },
	{ id = SoundIds.music, title = "Campo", author = "propia" },
}
-- Nyx y jefes: si cae en la de ejemplo, más rápida y más oscura
local nyx: { Song } = {
	NEON,
	{
		id = DOCS,
		title = "Upbeat (ejemplo, acelerada)",
		author = "Roblox",
		volume = 0.19,
		speed = 1.12,
		effect = "oscuro",
	},
	{ id = SoundIds.nyx, title = "Nyx", author = "propia" },
}

return {
	sites = { field = field, nyx = nyx, boss = nyx } :: { [string]: { Song } },
	desks = { oscuro = { EqualizerSoundEffect = { LowGain = 5, MidGain = -2, HighGain = -9 } } } :: {
		[string]: { [string]: { [string]: number } },
	},
}
