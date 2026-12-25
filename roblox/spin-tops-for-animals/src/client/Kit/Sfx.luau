--!strict
--[[
	Sonidos con reserva: cada efecto usa el propio del juego (un tramo del atlas que sube
	quien publica, ver SoundIds) y, si aún no está subido, uno que ya trae el cliente de
	Roblox. Para que repetir no canse: variación de tono, variantes que no se repiten seguidas
	y capas (varios archivos a la vez, con su retraso, tono y volumen).

	Las voces se crean todas en `start` (unas pocas por archivo) y se reciclan: un golpe no
	crea instancias.

	Música: cada momento del juego tiene una lista de canciones y suena la primera que cargue.
]]

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

--- `volume` y `pitch` sólo afinan la reserva: lo del atlas ya viene mezclado y a tono.
--- `spread` es la variación al azar en los dos casos (0 para lo que tiene nota).
export type Def = {
	builtin: string?,
	--- con `region`, `id` es el atlas y sólo suena ese tramo (segundos del archivo)
	id: number?,
	region: NumberRange?,
	volume: number?,
	pitch: number?,
	spread: number?,
	--- sólo en capas: segundos que tarda en entrar
	delay: number?,
	--- corta la reserva a los tantos segundos (para los archivos largos)
	length: number?,
	--- mesa de efectos (tercer argumento de `define`) por la que pasa la reserva
	effect: string?,
	--- `voice` corta lo último que sonó por `voice` con este mismo grupo
	group: string?,
	--- segundos que la música baja al sonar (golpes grandes)
	duck: number?,
	--- suena una al azar, nunca la misma dos veces seguidas. En el atlas son `nombre_1`, `_2`…
	variants: { Def }?,
	--- suenan a la vez que `builtin` (o en su lugar); el atlas, ya mezclado, las ignora
	layers: { Def }?,
}
--- clase de SoundEffect → sus propiedades
export type Mixer = { [string]: { [string]: number } }
--- una canción de un momento del juego; `effect` es una mesa del segundo argumento de `playlist`
export type Song = {
	id: number,
	title: string?,
	author: string?,
	label: string?,
	volume: number?,
	speed: number?,
	effect: string?,
}
type Atlas = { sfx: number, regions: { [string]: NumberRange } }
type Pool = { sounds: { Sound }, at: number }
--- lo que sonó por `voice` en un grupo: cada voz, con el número de su uso
type Channel = { turn: number, sounds: { Sound }, stamps: { number } }

local Sfx = {}

--- voces de cada archivo de la reserva, y las que comparten todos los tramos del atlas
local VOICES = 10
local ATLAS_VOICES = 16
local ATLAS_VOLUME = 0.6
--- las pistas propias vienen a -16 LUFS: más alta, taparía los efectos flojos (clics, golpes)
local MUSIC_VOLUME = 0.25
--- cuánto queda la música con un golpe grande o un menú abierto
local DUCK = 0.45
--- segundos que se le da a una canción para cargar antes de pasar a la siguiente
local PATIENCE = 8
local FADE = TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
--- pentatónica mayor: cualquier nota suena bien con cualquier otra
local SCALE = { 0, 2, 4, 7, 9 }

local defs: { [string]: Def } = {}
local pools: { [string]: Pool } = {}
local lastPlay: { [string]: number } = {}
local lastVariant: { [Def]: number } = {}
--- veces que se ha usado cada voz: para cortar o apagar sólo si sigue siendo el mismo uso
local stamps: { [Sound]: number } = {}
local channels: { [string]: Channel } = {}
local mixers: { [string]: Mixer } = {}
local mixGroups: { [string]: SoundGroup } = {}
local enabled = true
local effects: SoundGroup

local playlists: { [string]: { Song } } = {}
local musicMixers: { [string]: Mixer } = {}
local musicGroups: { [string]: SoundGroup } = {}
local musicGroup: SoundGroup
local duckDown: Tween
local duckUp: Tween
local ducked, menuOpen, duckedUntil = false, false, 0
--- las pistas ya creadas (por canción, velocidad y filtro) y el volumen de cada una
local tracks: { [string]: Sound } = {}
local levels: { [Sound]: number } = {}
local loaded: { [number]: boolean } = {}
local broken: { [number]: boolean } = {}
local probing: { [number]: boolean } = {}
local announced: { [string]: boolean } = {}
local site: string? = nil
local track: Sound? = nil
local song: Song? = nil
local musicOn = true
local speed = 1

--- ¿suena el audio propio?
local function isOwn(def: Def): boolean
	return def.id ~= nil and def.id > 0
end

local function sourceOf(def: Def): string?
	return if isOwn(def) then `rbxassetid://{def.id}` else def.builtin
end

--- Todas las voces de un archivo se crean de una vez y se quedan: crearlas en plena partida
--- puede cortar la música, y así el archivo ya está cargado cuando hace falta.
local function poolOf(soundId: string, atlas: boolean): Pool
	local ready = pools[soundId]
	if ready then
		return ready
	end
	local pool: Pool = { sounds = {}, at = 0 }
	pools[soundId] = pool
	for i = 1, if atlas then ATLAS_VOICES else VOICES do
		local sound = Instance.new("Sound")
		sound.Name = "Sfx"
		sound.SoundId = soundId
		sound.SoundGroup = effects
		sound.PlaybackRegionsEnabled = atlas
		sound.Parent = SoundService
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

--- Tres bajadas rápidas y se calla: cortar en seco un archivo largo hace «clic».
local function fadeAfter(sound: Sound, stamp: number, seconds: number)
	task.delay(seconds, function()
		for _ = 1, 3 do
			if stamps[sound] ~= stamp then
				return
			end
			sound.Volume *= 0.4
			task.wait()
		end
		if stamps[sound] == stamp then
			sound:Stop()
		end
	end)
end

--- Un solo archivo (o tramo) por una voz reciclada.
local function fire(def: Def, name: string, pitch: number, volume: number, channel: Channel?)
	local soundId = sourceOf(def)
	if not soundId then
		return
	end
	local region = if isOwn(def) then def.region else nil
	local sound = freeVoice(poolOf(soundId, region ~= nil))
	local tone, level, group = pitch, volume, effects
	if region then
		sound.PlaybackRegion = region
		-- Play vuelve a la última posición que puso un script: que sea la de este tramo
		sound.TimePosition = region.Min
		level *= ATLAS_VOLUME
	else
		tone *= def.pitch or 1
		level *= def.volume or 0.5
		group = (def.effect and mixGroups[def.effect]) or effects
	end
	sound.Name = name
	sound.SoundGroup = group
	sound.PlaybackSpeed = tone * (1 + (math.random() * 2 - 1) * (def.spread or 0.06))
	sound.Volume = level
	sound:Play()
	local stamp = (stamps[sound] or 0) + 1
	stamps[sound] = stamp
	if channel then
		table.insert(channel.sounds, sound)
		table.insert(channel.stamps, stamp)
	end
	if def.length and not region then
		fadeAfter(sound, stamp, def.length / pitch)
	end
end

--- Una variante al azar entre las que no son la última.
local function choose(def: Def, count: number): number
	local last = lastVariant[def]
	local pick = math.random(if last and count > 1 then count - 1 else count)
	if last and count > 1 and pick >= last then
		pick += 1
	end
	lastVariant[def] = pick
	return pick
end

--- Resuelve variantes y capas. Con `pitch` más grave las capas también van más despacio.
local function perform(def: Def, name: string, pitch: number, volume: number, channel: Channel?)
	local variants = def.variants
	if variants and #variants > 0 then
		local variant = variants[choose(def, #variants)]
		if isOwn(def) and not isOwn(variant) then
			fire(def, name, pitch, volume, channel)
		else
			perform(variant, name, pitch, volume, channel)
		end
		return
	end
	fire(def, name, pitch, volume, channel)
	if not def.layers or isOwn(def) then
		return
	end
	local turn = if channel then channel.turn else 0
	for _, layer in def.layers do
		local wait = layer.delay
		if wait and wait > 0 then
			task.delay(wait / pitch, function()
				if enabled and (not channel or channel.turn == turn) then
					perform(layer, name, pitch, volume, channel)
				end
			end)
		else
			perform(layer, name, pitch, volume, channel)
		end
	end
end

--- La definición, si ahora puede sonar: el mismo efecto no suena dos veces en el mismo instante.
local function due(name: string): Def?
	local def = defs[name]
	if not enabled or not def then
		return nil
	end
	local now = os.clock()
	if now - (lastPlay[name] or 0) < 0.03 then
		return nil
	end
	lastPlay[name] = now
	return def
end

--- `own` es el SoundIds del juego: pone a cada efecto (y a cada variante) su tramo del atlas,
--- por el nombre. `desks` son las mesas de efectos que usan los `effect` de la reserva.
function Sfx.define(list: { [string]: Def }, own: Atlas?, desks: { [string]: Mixer }?)
	local function claim(def: Def, name: string)
		if own and own.regions[name] then
			def.id = own.sfx
			def.region = own.regions[name]
		end
	end
	for name, def in list do
		claim(def, name)
		if def.variants then
			for index, variant in def.variants do
				claim(variant, `{name}_{index}`)
			end
		end
		defs[name] = def
	end
	if desks then
		for name, mixer in desks do
			mixers[name] = mixer
		end
	end
end

local function refreshDuck()
	local want = menuOpen or os.clock() < duckedUntil
	if want ~= ducked and duckDown then
		ducked = want;
		(if want then duckDown else duckUp):Play()
	end
end

--- Baja la música unos segundos para que se oiga lo que pasa.
function Sfx.duck(seconds: number)
	duckedUntil = math.max(duckedUntil, os.clock() + seconds)
	refreshDuck()
	task.delay(seconds + 0.05, refreshDuck)
end

--- La música baja mientras `check` diga que sí (un menú abierto). Se mira 5 veces por segundo.
function Sfx.duckWhile(check: () -> boolean)
	task.spawn(function()
		while true do
			menuOpen = check()
			refreshDuck()
			task.wait(0.2)
		end
	end)
end

function Sfx.play(name: string, pitch: number?, volume: number?)
	local def = due(name)
	if not def then
		return
	end
	if def.duck then
		Sfx.duck(def.duck)
	end
	perform(def, name, pitch or 1, volume or 1, nil)
end

--- Como `play`, pero calla a la voz anterior de su grupo (también las capas que faltaban):
--- veinte animales quejándose a la vez sólo hacen ruido.
function Sfx.voice(name: string, pitch: number?, volume: number?)
	local def = due(name)
	if not def then
		return
	end
	local key = def.group or "voz"
	local channel: Channel = channels[key] or { turn = 0, sounds = {}, stamps = {} }
	channels[key] = channel
	channel.turn += 1
	for index, sound in channel.sounds do
		if stamps[sound] == channel.stamps[index] then
			sound:Stop()
		end
	end
	table.clear(channel.sounds)
	table.clear(channel.stamps)
	if def.duck then
		Sfx.duck(def.duck)
	end
	perform(def, name, pitch or 1, volume or 1, channel)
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
		fade(track, if value then levels[track] else 0)
	end
end

--- Funde la pista que suena con otra (o con el silencio); al volver, cada una sigue por donde iba.
local function crossfade(after: Sound?, entry: Song?)
	local before = track
	song = entry
	if after == before then
		return
	end
	track = after
	if after and entry then
		levels[after] = entry.volume or MUSIC_VOLUME
		after.PlaybackSpeed = speed * (entry.speed or 1)
		fade(after, if musicOn then levels[after] else 0)
	end
	if before then
		fade(before, 0).Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				before:Pause()
			end
		end)
	end
end

--- En Studio, una línea por momento que diga qué ha quedado sonando.
local function announce(entry: Song?)
	local name = site
	if not name or announced[name] or not RunService:IsStudio() then
		return
	end
	announced[name] = true
	print(
		if entry
			then `[música] {name}: «{entry.title or "propia"}» – {entry.author or "?"} (rbxassetid://{entry.id})`
			else `[música] {name}: ninguna pista carga, sin música`
	)
end

local tune: () -> ()

--- Espera a ver si la canción carga; si no, se descarta y entra la siguiente de la lista.
local function probe(entry: Song, sound: Sound)
	local id = entry.id
	if probing[id] then
		return
	end
	probing[id] = true
	task.spawn(function()
		local ready = false
		for _ = 1, PATIENCE * 2 do
			task.wait(0.5)
			ready = sound.IsLoaded and sound.TimeLength > 0
			if ready then
				break
			end
		end
		probing[id] = nil
		if ready then
			loaded[id] = true
			if song and song.id == id then
				announce(song)
			end
			return
		end
		broken[id] = true
		for key, other in tracks do
			if other.SoundId == sound.SoundId then
				tracks[key] = nil
				levels[other] = nil
				if track == other then
					track = nil
				end
				other:Destroy()
			end
		end
		tune()
	end)
end

--- Pone lo que toca en el momento actual.
tune = function()
	local list = site and playlists[site]
	if not list or not musicGroup then
		return
	end
	local entry: Song? = nil
	for _, candidate in list do
		if candidate.id > 0 and not broken[candidate.id] then
			entry = candidate
			break
		end
	end
	if not entry then
		crossfade(nil, nil)
		announce(nil)
		return
	end
	local key = `{entry.id}@{entry.speed or 1}@{entry.effect or ""}`
	local sound = tracks[key]
	if not sound then
		local created = Instance.new("Sound")
		created.Name = "Music"
		created.SoundId = `rbxassetid://{entry.id}`
		created.Looped = true
		created.Volume = 0
		created.SoundGroup = (entry.effect and musicGroups[entry.effect]) or musicGroup
		created.Parent = SoundService
		created:Play()
		tracks[key] = created
		sound = created
	elseif sound ~= track then
		sound:Resume()
	end
	crossfade(sound, entry)
	if loaded[entry.id] then
		announce(entry)
	else
		probe(entry, sound :: Sound)
	end
end

--- Las canciones de cada momento, por orden de preferencia. `desks` son los filtros de `effect`.
function Sfx.playlist(sites: { [string]: { Song } }, desks: { [string]: Mixer }?)
	for name, list in sites do
		playlists[name] = list
	end
	if desks then
		for name, mixer in desks do
			musicMixers[name] = mixer
		end
	end
end

--- Cambia de momento (o a una pista suelta, por su id) con un fundido corto.
function Sfx.music(what: string | number)
	if type(what) == "number" then
		if what <= 0 then
			return
		end
		local name = `#{what}`
		playlists[name] = { { id = what } }
		site = name
	elseif playlists[what] then
		site = what
	else
		return
	end
	tune()
end

--- El crédito de lo que suena («Título – Autor (sello)»), o nil.
function Sfx.credit(): string?
	if not song or not song.title or not song.author then
		return nil
	end
	return `{song.title} – {song.author}` .. (if song.label then ` ({song.label})` else "")
end

--- Acelera la música en momentos de tensión (jefe, turbo).
function Sfx.musicSpeed(value: number)
	speed = value
	if track then
		track.PlaybackSpeed = value * (song and song.speed or 1)
	end
end

--- Crea las voces de todo lo que puede llegar a sonar.
local function warm(def: Def)
	local soundId = sourceOf(def)
	if soundId then
		poolOf(soundId, isOwn(def) and def.region ~= nil)
	end
	if def.variants then
		for _, variant in def.variants do
			warm(variant)
		end
	end
	if def.layers and not isOwn(def) then
		for _, layer in def.layers do
			warm(layer)
		end
	end
end

local function soundGroup(name: string, parent: Instance): SoundGroup
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = 1
	group.Parent = parent
	return group
end

local function desk(name: string, mixer: Mixer, parent: Instance): SoundGroup
	local group = soundGroup(name, parent)
	for className, properties in mixer do
		-- un filtro que no se pueda crear (simulador) deja el grupo sin él, no el juego sin sonido
		pcall(function()
			local effect = (Instance.new :: any)(className)
			for property, value in properties do
				effect[property] = value
			end
			effect.Parent = group
		end)
	end
	return group
end

--- Después de `define` y `playlist`: deja las mesas y las voces listas antes de la música.
function Sfx.start()
	effects = soundGroup("Effects", SoundService)
	for name, mixer in mixers do
		mixGroups[name] = desk(name, mixer, effects)
	end
	musicGroup = soundGroup("Music", SoundService)
	for name, mixer in musicMixers do
		musicGroups[name] = desk(name, mixer, musicGroup)
	end
	local down = TweenInfo.new(0.08, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	local up = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	duckDown = TweenService:Create(musicGroup, down, { Volume = DUCK })
	duckUp = TweenService:Create(musicGroup, up, { Volume = 1 })
	for _, def in defs do
		warm(def)
	end
	tune()
end

return Sfx
