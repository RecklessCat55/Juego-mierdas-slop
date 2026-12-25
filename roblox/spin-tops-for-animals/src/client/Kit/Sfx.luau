--!strict
--[[
	Sonidos con reserva: cada efecto usa el propio del juego (un tramo del atlas que sube
	quien publica, ver SoundIds) y, si aún no está subido, uno que ya trae el cliente de
	Roblox. Variación de tono automática para que repetir no canse.
]]

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

--- `volume` y `pitch` sólo afinan la reserva: lo del atlas ya viene mezclado y a tono.
--- `spread` es la variación al azar en los dos casos (0 para lo que tiene nota).
export type Def = {
	builtin: string,
	--- con `region`, `id` es el atlas y sólo suena ese tramo (segundos del archivo)
	id: number?,
	region: NumberRange?,
	volume: number?,
	pitch: number?,
	spread: number?,
}
type Pool = { sounds: { Sound }, at: number }

local Sfx = {}

--- voces de cada efecto suelto, y las que comparten todos los del atlas
local VOICES = 5
local ATLAS_VOICES = 16
local ATLAS_VOLUME = 0.6
--- las pistas vienen a -16 LUFS: más alta, taparía los efectos flojos (clics, golpes)
local MUSIC_VOLUME = 0.25
local FADE = TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
--- pentatónica mayor: cualquier nota suena bien con cualquier otra
local SCALE = { 0, 2, 4, 7, 9 }

local defs: { [string]: Def } = {}
local pools: { [string]: Pool } = {}
local lastPlay: { [string]: number } = {}
local enabled = true
local effects: SoundGroup

local tracks: { [number]: Sound } = {}
local track: Sound? = nil
local musicOn = true
local speed = 1

local function newVoice(name: string, soundId: string): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.SoundGroup = effects
	sound.Parent = SoundService
	return sound
end

--- Las voces del atlas se crean todas de una vez y se quedan: crearlas en plena partida
--- puede cortar la música, y así el archivo ya está cargado cuando hace falta.
local function atlasPool(soundId: string): Pool
	local ready = pools[soundId]
	if ready then
		return ready
	end
	local pool: Pool = { sounds = {}, at = 0 }
	pools[soundId] = pool
	for i = 1, ATLAS_VOICES do
		local sound = newVoice("Atlas", soundId)
		sound.PlaybackRegionsEnabled = true
		pool.sounds[i] = sound
	end
	task.spawn(function()
		ContentProvider:PreloadAsync({ pool.sounds[1] })
	end)
	return pool
end

--- La siguiente voz libre; si suenan todas, la que lleva más tiempo.
local function freeVoice(pool: Pool): Sound
	for _ = 1, #pool.sounds do
		pool.at = pool.at % #pool.sounds + 1
		if not pool.sounds[pool.at].IsPlaying then
			return pool.sounds[pool.at]
		end
	end
	pool.at = pool.at % #pool.sounds + 1
	return pool.sounds[pool.at]
end

--- `own` es el SoundIds del juego: pone a cada efecto su tramo del atlas, por el nombre.
function Sfx.define(list: { [string]: Def }, own: { sfx: number, regions: { [string]: NumberRange } }?)
	for name, def in list do
		if own and own.regions[name] then
			def.id = own.sfx
			def.region = own.regions[name]
		end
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
	local own = def.id ~= nil and def.id > 0
	local soundId = if own then `rbxassetid://{def.id}` else def.builtin
	local tone, level = def.pitch or 1, def.volume or 0.5
	local sound: Sound
	if own and def.region then
		sound = freeVoice(atlasPool(soundId))
		sound.Name = name
		sound.PlaybackRegion = def.region
		-- Play vuelve a la última posición que puso un script: que sea la de este tramo
		sound.TimePosition = def.region.Min
		tone, level = 1, ATLAS_VOLUME
	else
		local pool: Pool = pools[name] or { sounds = {}, at = 0 }
		pools[name] = pool
		pool.at = pool.at % VOICES + 1
		sound = pool.sounds[pool.at] or newVoice(name, soundId)
		pool.sounds[pool.at] = sound
	end
	sound.PlaybackSpeed = tone * (pitch or 1) * (1 + (math.random() * 2 - 1) * (def.spread or 0.06))
	sound.Volume = level * (volume or 1)
	sound:Play()
end

--- Tono del peldaño 0, 1, 2… de la escala: `Sfx.play("gate", Sfx.note(n))` encadena
--- aciertos como una melodía. Cinco peldaños, una octava.
function Sfx.note(step: number): number
	return 2 ^ (step // 5 + SCALE[step % 5 + 1] / 12)
end

function Sfx.setEnabled(value: boolean)
	enabled = value
end

local function fade(sound: Sound, volume: number): Tween
	local tween = TweenService:Create(sound, FADE, { Volume = volume })
	tween:Play()
	return tween
end

function Sfx.setMusic(value: boolean)
	musicOn = value
	if track then
		fade(track, if value then MUSIC_VOLUME else 0)
	end
end

--- Pone una pista en bucle o cambia a otra con un fundido corto; al volver, cada una sigue
--- por donde iba. Una pista sin subir (0) no cambia nada.
function Sfx.music(id: number)
	local before = track
	if id <= 0 or (before and tracks[id] == before) then
		return
	end
	local after = tracks[id] or Instance.new("Sound")
	if tracks[id] then
		after:Resume()
	else
		tracks[id] = after
		after.Name = "Music"
		after.SoundId = `rbxassetid://{id}`
		after.Looped = true
		after.Volume = 0
		after.Parent = SoundService
		after:Play()
	end
	track = after
	after.PlaybackSpeed = speed
	fade(after, if musicOn then MUSIC_VOLUME else 0)
	if before then
		fade(before, 0).Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				before:Pause()
			end
		end)
	end
end

--- Acelera la música en momentos de tensión (jefe, turbo).
function Sfx.musicSpeed(value: number)
	speed = value
	if track then
		track.PlaybackSpeed = value
	end
end

--- Después de `define`: deja las voces del atlas listas antes de que empiece la música.
function Sfx.start()
	effects = Instance.new("SoundGroup")
	effects.Name = "Effects"
	effects.Volume = 1
	effects.Parent = SoundService
	for _, def in defs do
		if def.region and def.id and def.id > 0 then
			atlasPool(`rbxassetid://{def.id}`)
		end
	end
end

return Sfx
