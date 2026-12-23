--!strict
--[[
	Sonidos con reserva: cada efecto intenta el asset propio (SoundIds, lo rellena la
	herramienta de publicación) y, si no lo hay, un sonido que ya trae el cliente
	de Roblox. Variación de tono automática para que repetir no canse.
]]

local SoundService = game:GetService("SoundService")

export type Def = { builtin: string, id: number?, volume: number?, pitch: number?, spread: number? }

local Sfx = {}

local VOICES = 5
local defs: { [string]: Def } = {}
local pools: { [string]: { sounds: { Sound }, at: number } } = {}
local lastPlay: { [string]: number } = {}
local enabled = true
local music: Sound? = nil
local musicOn = true
local effects: SoundGroup

local function idOf(def: Def): string
	if def.id and def.id > 0 then
		return "rbxassetid://" .. def.id
	end
	return def.builtin
end

local function newVoice(list: { Sound }, at: number, name: string, def: Def): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = idOf(def)
	sound.SoundGroup = effects
	sound.Parent = SoundService
	list[at] = sound
	return sound
end

function Sfx.define(list: { [string]: Def })
	for name, def in list do
		defs[name] = def
	end
end

function Sfx.play(name: string, pitch: number?, volume: number?)
	local def = defs[name]
	if not enabled or not def then
		return
	end
	-- el mismo efecto no suena dos veces en el mismo instante
	local now = os.clock()
	if now - (lastPlay[name] or 0) < 0.03 then
		return
	end
	lastPlay[name] = now
	local pool = pools[name]
	if not pool then
		pool = { sounds = {}, at = 0 }
		pools[name] = pool
	end
	pool.at = pool.at % VOICES + 1
	local sound = pool.sounds[pool.at] or newVoice(pool.sounds, pool.at, name, def)
	local spread = def.spread or 0.06
	sound.PlaybackSpeed = (def.pitch or 1) * (pitch or 1) * (1 + (math.random() * 2 - 1) * spread)
	sound.Volume = (def.volume or 0.5) * (volume or 1)
	sound:Play()
end

function Sfx.setEnabled(value: boolean)
	enabled = value
end

function Sfx.setMusic(value: boolean)
	musicOn = value
	if music then
		music.Volume = if value then 0.28 else 0
	end
end

function Sfx.music(soundId: string)
	local track = music
	if not track then
		local fresh = Instance.new("Sound")
		fresh.Name = "Music"
		fresh.Looped = true
		fresh.Parent = SoundService
		music = fresh
		track = fresh
	end
	local sound = track :: Sound
	sound.SoundId = soundId
	sound.Volume = if musicOn then 0.28 else 0
	sound:Play()
end

--- Acelera la música en momentos de tensión (jefe, turbo).
function Sfx.musicSpeed(speed: number)
	if music then
		music.PlaybackSpeed = speed
	end
end

function Sfx.start()
	effects = Instance.new("SoundGroup")
	effects.Name = "Effects"
	effects.Volume = 1
	effects.Parent = SoundService
end

return Sfx
