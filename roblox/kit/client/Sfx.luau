--!strict
--[[
	Sonidos en tres escalones (docs/SONIDO.md): 1) el atlas propio del juego, con grabaciones
	(SoundIds, o el atributo EfectosId de ReplicatedStorage); 2) la biblioteca de Roblox que
	busca server/SoundFinder; 3) los archivos que trae el cliente. Nada se da por cargado: cada
	archivo se comprueba y, si falla, sus efectos bajan un escalón con UN aviso. Para que repetir
	no canse: variación de tono, variantes que no se repiten seguidas
	y capas (varios archivos a la vez, con su retraso, tono y volumen).

	Las voces se crean todas en `start` (unas pocas por archivo) y se reciclan: un golpe no
	crea instancias.

	Música: cada momento del juego tiene una lista de canciones y suena la primera que cargue.
]]

local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

--- `builtin`, `volume`, `pitch`, `variants` y `layers` son la reserva (escalón 3): el atlas y la
--- biblioteca ya vienen mezclados. `spread` es la variación al azar (0 para lo que tiene nota).
export type Def = {
	builtin: string?,
	volume: number?,
	pitch: number?,
	spread: number?,
	--- volumen del atlas y de la biblioteca (1 por defecto): la mezcla entre efectos
	mix: number?,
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
	--- suena una al azar, nunca la misma dos veces seguidas
	variants: { Def }?,
	--- suenan a la vez que `builtin` (o en su lugar)
	layers: { Def }?,
	--- cada vez seguida sube un tono (las monedas: clin, clín, clíiin)
	rise: boolean?,
	--- momento grande: además lo canta el presentador (`announce_<esto>` del atlas)
	announce: string?,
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
local LIBRARY_VOICES = 2
local ATLAS_VOLUME = 0.8
--- la biblioteca y lo grabado pueden ser largos: a los tantos segundos se apagan
local LIBRARY_LENGTH = 3
--- el presentador, como mucho uno cada tantos segundos
local ANNOUNCE_GAP = 8
local TIERS = { [0] = "nada", "atlas propio", "biblioteca", "cliente" }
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
local lastVariant: { [any]: number } = {}
--- lo comprobado: true si el archivo carga, false si no (nil: aún no se sabe)
local status: { [string]: boolean } = {}
local asked: { [string]: boolean } = {}
local warned: { [string]: boolean } = {}
local own: Atlas? = nil
local atlasSource = ""
local regions: { [string]: { NumberRange } } = {}
local library: { [string]: { string } } = {}
local rises: { [string]: { at: number, step: number } } = {}
local announcer, lastAnnounce = true, -math.huge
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

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn(`[sonido] {message}`)
	end
end

--- Todas las voces de un archivo se crean de una vez y se quedan: crearlas en plena partida
--- puede cortar la música, y así el archivo ya está cargado cuando hace falta.
local function poolOf(soundId: string, atlas: boolean, voices: number?): Pool
	local ready = pools[soundId]
	if ready then
		return ready
	end
	local pool: Pool = { sounds = {}, at = 0 }
	pools[soundId] = pool
	for i = 1, voices or (if atlas then ATLAS_VOICES else VOICES) do
		local sound = Instance.new("Sound")
		sound.Name = "Sfx"
		sound.SoundId = soundId
		sound.SoundGroup = effects
		sound.PlaybackRegionsEnabled = atlas
		sound.Parent = SoundService
		pool.sounds[i] = sound
	end
	return pool
end

--- Comprueba de verdad que los archivos cargan (PreloadAsync y AssetFetchStatus). Los que no,
--- quedan marcados y se avisa una vez.
local function verify(ids: { string }, what: string, after: (() -> ())?)
	local probes: { Sound } = {}
	for _, id in ids do
		if not asked[id] then
			asked[id] = true
			local probe = Instance.new("Sound")
			probe.SoundId = id
			table.insert(probes, probe)
		end
	end
	if #probes == 0 then
		return
	end
	task.spawn(function()
		local heard: { [string]: any } = {}
		local ok, problem = pcall(function()
			(ContentProvider :: any):PreloadAsync(probes, function(id: string, fetch: any)
				heard[id] = fetch
			end)
		end)
		for _, probe in probes do
			local id = probe.SoundId
			local fetch = heard[id]
			local good = if fetch ~= nil
				then fetch == Enum.AssetFetchStatus.Success
				else ok and probe.IsLoaded and probe.TimeLength > 0
			status[id] = good
			if not good then
				local reason = if fetch ~= nil then tostring(fetch) elseif ok then "no llega a cargar" else problem
				warnOnce(id, `{what} {id} no carga ({reason}): sus efectos bajan un escalón`)
			end
			probe:Destroy()
		end
		if after then
			after()
		end
	end)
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

--- Un archivo (o tramo) por una voz reciclada.
local function emit(
	pool: Pool,
	name: string,
	region: NumberRange?,
	tone: number,
	level: number,
	group: SoundGroup,
	length: number?,
	channel: Channel?
)
	local sound = freeVoice(pool)
	if region then
		sound.PlaybackRegion = region
		-- Play vuelve a la última posición que puso un script: que sea la de este tramo
		sound.TimePosition = region.Min
	end
	sound.Name = name
	sound.SoundGroup = group
	sound.PlaybackSpeed = tone
	sound.Volume = math.min(level, 1)
	sound:Play()
	local stamp = (stamps[sound] or 0) + 1
	stamps[sound] = stamp
	if channel then
		table.insert(channel.sounds, sound)
		table.insert(channel.stamps, stamp)
	end
	if length then
		fadeAfter(sound, stamp, length)
	end
end

local function jitter(def: Def): number
	return 1 + (math.random() * 2 - 1) * (def.spread or 0.06)
end

--- Un archivo de la reserva. Si ni ése carga, el primero del cliente que sí: algo tiene que sonar.
local function fire(def: Def, name: string, pitch: number, volume: number, channel: Channel?)
	local soundId = def.builtin
	if not soundId then
		return
	end
	if status[soundId] == false then
		for other, good in status do
			if good and string.sub(other, 1, 9) == "rbxasset:" then
				soundId = other
				break
			end
		end
	end
	local group = (def.effect and mixGroups[def.effect]) or effects
	local tone = pitch * (def.pitch or 1) * jitter(def)
	local length = if def.length then def.length / pitch else nil
	emit(poolOf(soundId, false), name, nil, tone, volume * (def.volume or 0.5), group, length, channel)
end

--- Una variante al azar entre las que no son la última.
local function choose(def: any, count: number): number
	local last = lastVariant[def]
	local pick = math.random(if last and count > 1 then count - 1 else count)
	if last and count > 1 and pick >= last then
		pick += 1
	end
	lastVariant[def] = pick
	return pick
end

--- La reserva: variantes y capas. Con `pitch` más grave las capas también van más despacio.
local function perform(def: Def, name: string, pitch: number, volume: number, channel: Channel?)
	local variants = def.variants
	if variants and #variants > 0 then
		perform(variants[choose(def, #variants)], name, pitch, volume, channel)
		return
	end
	fire(def, name, pitch, volume, channel)
	if not def.layers then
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

--- En qué escalón suena ahora un efecto (1 atlas, 2 biblioteca, 3 cliente, 0 nada) y los
--- archivos de la biblioteca que sirven.
local function tierOf(name: string): (number, { string })
	if regions[name] and status[atlasSource] then
		return 1, {}
	end
	local good: { string } = {}
	local found = library[name]
	if found then
		for _, id in found do
			if status[id] then
				table.insert(good, id)
			end
		end
	end
	if #good > 0 then
		return 2, good
	end
	local def = defs[name]
	return if def and (def.builtin or def.variants or def.layers) then 3 else 0, good
end

local function speak(def: Def, name: string, pitch: number, volume: number, channel: Channel?)
	local tier, ids = tierOf(name)
	local level = volume * (def.mix or 1)
	if tier == 1 then
		local list = regions[name]
		local region = list[choose(list, #list)]
		local pool = poolOf(atlasSource, true)
		emit(pool, name, region, pitch * jitter(def), level * ATLAS_VOLUME, effects, nil, channel)
	elseif tier == 2 then
		local id = ids[choose(library[name], #ids)]
		local pool = poolOf(id, false, LIBRARY_VOICES)
		emit(pool, name, nil, pitch * jitter(def), level * 0.5, effects, LIBRARY_LENGTH, channel)
	elseif tier == 3 then
		perform(def, name, pitch, volume, channel)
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

--- `atlas` es el SoundIds del juego: cada efecto toma por nombre su tramo (o sus tramos
--- `nombre_1`, `_2`…). `desks` son las mesas de efectos que usan los `effect` de la reserva.
function Sfx.define(list: { [string]: Def }, atlas: Atlas?, desks: { [string]: Mixer }?)
	own = atlas
	for name, def in list do
		defs[name] = def
		if atlas then
			local found: { NumberRange } = {}
			table.insert(found, atlas.regions[name])
			local i = 1
			while atlas.regions[`{name}_{i}`] do
				table.insert(found, atlas.regions[`{name}_{i}`])
				i += 1
			end
			if #found > 0 then
				regions[name] = found
			end
		end
	end
	-- dos nombres para la misma definición (`hit_flesh` es `hit`) comparten tramos
	for name, def in list do
		if not regions[name] then
			for other, twin in list do
				if twin == def and regions[other] then
					regions[name] = regions[other]
				end
			end
		end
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
	local tone = pitch or 1
	if def.rise then
		local now = os.clock()
		local last = rises[name]
		local step = if last and now - last.at < 0.8 then math.min(last.step + 1, 6) else 0
		rises[name] = { at = now, step = step }
		tone *= 2 ^ (step / 6)
	end
	speak(def, name, tone, volume or 1, nil)
	if def.announce then
		Sfx.announce(def.announce)
	end
end

--- El presentador («combo», «multikill», «flawless», «highscore», «levelup», «powerup»): sólo
--- momentos grandes, como mucho uno cada 8 s y con su propio ajuste. Sólo existe grabado.
function Sfx.announce(what: string)
	local name = `announce_{what}`
	local def = defs[name]
	if not announcer or not def or os.clock() - lastAnnounce < ANNOUNCE_GAP or tierOf(name) == 0 then
		return
	end
	if due(name) then
		lastAnnounce = os.clock()
		Sfx.duck(1.5)
		speak(def, name, 1, 1, nil)
	end
end

function Sfx.setAnnouncer(value: boolean)
	announcer = value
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
	speak(def, name, pitch or 1, volume or 1, channel)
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

--- Volumen que está sonando en la música ahora mismo (0 si no suena nada).
function Sfx.loudness(): number
	return if track and track.IsPlaying then track.PlaybackLoudness else 0
end

--- Crea las voces de la reserva y apunta sus archivos.
local function warm(def: Def, files: { [string]: boolean })
	if def.builtin then
		poolOf(def.builtin, false)
		files[def.builtin] = true
	end
	if def.variants then
		for _, variant in def.variants do
			warm(variant, files)
		end
	end
	if def.layers then
		for _, layer in def.layers do
			warm(layer, files)
		end
	end
end

--- El atlas: el del atributo EfectosId (subido a mano) antes que el de SoundIds.
local function loadAtlas()
	local typed = tonumber(ReplicatedStorage:GetAttribute("EfectosId") :: any)
	local id = if typed and typed > 0 then typed else (own and own.sfx or 0)
	if id <= 0 then
		if RunService:IsStudio() then
			warnOnce("sin atlas", "no hay atlas subido (SoundIds.sfx = 0 y sin atributo EfectosId)")
		end
		return
	end
	atlasSource = `rbxassetid://{id}`
	local pool = poolOf(atlasSource, true)
	verify({ atlasSource }, "el atlas", function()
		local last = 0
		for _, list in regions do
			for _, region in list do
				last = math.max(last, region.Max)
			end
		end
		local length = pool.sounds[1].TimeLength
		if status[`rbxassetid://{id}`] and length > 0 and length < last - 0.5 then
			status[`rbxassetid://{id}`] = false
			warnOnce(
				"atlas viejo",
				`el atlas {id} es de otra versión (dura {math.floor(length)} s): sube audio/efectos.ogg`
			)
		end
	end)
end

--- Lo que ha encontrado server/SoundFinder: { efecto = { ids } } en JSON.
local function loadLibrary()
	local raw = ReplicatedStorage:GetAttribute("SonidosBiblioteca")
	if type(raw) ~= "string" then
		return
	end
	local ok, found = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(found) ~= "table" then
		return
	end
	local files: { string } = {}
	for name, ids in found :: { [string]: { number } } do
		local list: { string } = {}
		for _, id in ids do
			table.insert(list, `rbxassetid://{id}`)
			table.insert(files, `rbxassetid://{id}`)
		end
		library[name] = list
	end
	-- con el atlas en marcha no hace falta comprobarlos ni crear sus voces
	if not status[atlasSource] then
		verify(files, "el sonido de biblioteca", function()
			for _, id in files do
				if status[id] then
					poolOf(id, false, LIBRARY_VOICES)
				end
			end
		end)
	end
end

--- Lista de prueba (`/gm sonidos`): cada efecto, su escalón y un botón para oírlo.
local function soundList()
	local gui = (Players.LocalPlayer :: any):FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local old = gui:FindFirstChild("ListaSonidos")
	if old then
		old:Destroy()
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "ListaSonidos"
	screen.DisplayOrder = 100
	screen.ResetOnSpawn = false
	local frame = Instance.new("ScrollingFrame")
	frame.Size = UDim2.fromScale(0.34, 0.8)
	frame.Position = UDim2.fromScale(0.02, 0.1)
	frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	frame.CanvasSize = UDim2.new()
	frame.Parent = screen
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.Name
	layout.Parent = frame
	for name in defs do
		local button = Instance.new("TextButton")
		button.Name = name
		button.Size = UDim2.new(1, -8, 0, 24)
		button.TextSize = 14
		button.Text = `▶ {name} · {TIERS[(tierOf(name))]}`
		button.Parent = frame
		button.Activated:Connect(function()
			lastPlay[name] = nil
			local def = defs[name]
			button.Text = `▶ {name} · {TIERS[(tierOf(name))]}`
			speak(def, name, 1, 1, nil)
		end)
	end
	screen.Parent = gui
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
	-- limitador suave: muchos golpes a la vez no saturan
	effects = desk("Effects", {
		CompressorSoundEffect = { Threshold = -8, Ratio = 8, Attack = 0.002, Release = 0.15, GainMakeup = 0 },
	}, SoundService)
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
	local files: { [string]: boolean } = {}
	for _, def in defs do
		warm(def, files)
	end
	local list: { string } = {}
	for file in files do
		table.insert(list, file)
	end
	verify(list, "el archivo del cliente")
	loadAtlas()
	loadLibrary()
	ReplicatedStorage:GetAttributeChangedSignal("EfectosId"):Connect(loadAtlas)
	ReplicatedStorage:GetAttributeChangedSignal("SonidosBiblioteca"):Connect(loadLibrary)
	local player = Players.LocalPlayer
	if player then
		player:GetAttributeChangedSignal("ListaSonidos"):Connect(soundList)
	end
	tune()
end

return Sfx
