--!strict
--[[
	Segundo escalón del sonido (docs/SONIDO.md): mientras el atlas propio no esté subido, el
	servidor busca efectos en la biblioteca de Roblox y deja lo encontrado en el atributo
	`SonidosBiblioteca` de ReplicatedStorage (llega a cada cliente al entrar). Sólo vale lo que
	publica Roblox (o avala) y se llama «… (SFX)» con la palabra pedida. El resultado se guarda,
	con la versión de la lista, para que los demás servidores no busquen.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cheats = require(script.Parent.Cheats)

--- súbela al cambiar WANTED: lo guardado de otra versión no vale
local VERSION = 1
local VARIANTS = 4
local GAP = 2.5
local BUSY = 30
--- palabras del título que descartan un resultado
local FORBIDDEN = { "loop", "music", "ambien", "voice", "scream", "gun", "blood", "gore", "death", "kill", "horror" }

type Wanted = { word: string, seconds: number, names: { string } }

local function want(word: string, seconds: number, names: string): Wanted
	return { word = word, seconds = seconds, names = string.split(names, " ") }
end

--- una búsqueda por fila; su resultado vale para todos esos efectos
local WANTED: { Wanted } = {
	want("Punch", 2, "hit hit_flesh crit knock boss_hit"),
	want("Metal", 2, "hit_metal hit_shell"),
	want("Splat", 2, "hit_jelly oil"),
	want("Explosion", 3, "boom boss_down rage"),
	want("Whoosh", 2, "miss dash launch turbo boost"),
	want("Boing", 2, "bumper"),
	want("Crash", 3, "smash break wall crack"),
	want("Coin", 2, "cash pickup_coins"),
	want("Power Up", 2, "upgrade pickup_battery pickup_giant"),
	want("Click", 1, "click swap"),
	want("Pop", 1, "open pickup_clones"),
	want("Error", 2, "deny"),
	want("Win", 3, "jackpot finish"),
	want("Thunder", 4, "thunder"),
	want("Cat", 2, "voice_maullido faint_maullido"),
	want("Dog", 2, "voice_ladrido faint_ladrido"),
	want("Cow", 3, "voice_mugido faint_mugido"),
	want("Pig", 2, "voice_oink faint_oink"),
	want("Roar", 3, "voice_rugido faint_rugido boss_in nyx"),
	want("Frog", 2, "voice_croar faint_croar"),
	want("Duck", 2, "voice_graznido faint_graznido"),
	want("Horse", 3, "voice_relincho faint_relincho"),
	want("Bird", 2, "voice_pio faint_pio"),
	want("Horn", 2, "horn"),
}

local SoundFinder = {}

--- ¿Sirve este resultado para la palabra pedida?
function SoundFinder.valid(item: any, word: string): boolean
	local creator = item.Creator
	local trusted = item.IsEndorsed == true or (type(creator) == "table" and creator.Id == 1)
	local title = string.lower(tostring(item.Title or ""))
	if not trusted or not string.match(title, "%(sfx%)%s*$") then
		return false
	end
	if not string.find(title, string.lower(word), 1, true) then
		return false
	end
	for _, bad in FORBIDDEN do
		if string.find(title, bad, 1, true) then
			return false
		end
	end
	return true
end

local function search(entry: Wanted): (boolean, any)
	return pcall(function()
		local assets: any = game:GetService("AssetService")
		local params: any = Instance.new("AudioSearchParams")
		params.AudioSubType = Enum.AudioSubType.SoundEffect
		params.SearchKeyword = entry.word
		params.MaxDuration = entry.seconds
		local pages: any = assets:SearchAudioAsync(params)
		local ids: { number } = {}
		for _, item in pages:GetCurrentPage() do
			if #ids < VARIANTS and SoundFinder.valid(item, entry.word) then
				table.insert(ids, item.Id)
			end
		end
		return ids
	end)
end

local function publish(found: { [string]: { number } })
	if next(found) then
		ReplicatedStorage:SetAttribute("SonidosBiblioteca", HttpService:JSONEncode(found))
	end
end

local function run()
	local key = `v{VERSION}`
	local store: DataStore? = nil
	pcall(function()
		store = DataStoreService:GetDataStore("SonidosBiblioteca")
	end)
	local saved: any = nil
	if store then
		pcall(function()
			saved = (store :: DataStore):GetAsync(key)
		end)
	end
	if type(saved) == "table" and next(saved) then
		publish(saved)
		return
	end
	local found: { [string]: { number } } = {}
	local failures = 0
	for index, entry in WANTED do
		local ok, result = search(entry)
		if not ok and string.find(tostring(result), "429", 1, true) then
			task.wait(BUSY)
			ok, result = search(entry)
		end
		if ok and #result > 0 then
			for _, name in entry.names do
				found[name] = result
			end
		elseif not ok then
			failures += 1
			if failures == 1 then
				warn(`[sonido] la biblioteca de Roblox no responde ({result}): sonará la reserva del cliente`)
			end
			if failures >= 3 and not next(found) then
				return -- no está disponible: no se insiste
			end
		end
		if index % 6 == 0 then
			publish(found)
		end
		task.wait(GAP)
	end
	publish(found)
	-- lo incompleto por errores no se guarda: otro servidor lo intentará entero
	if store and failures == 0 and next(found) then
		pcall(function()
			(store :: DataStore):SetAsync(key, found)
		end)
	elseif not next(found) then
		warn("[sonido] la biblioteca de Roblox no ha dado ningún efecto válido")
	end
end

function SoundFinder.start()
	-- /gm sonidos (sólo en pruebas): el cliente abre o cierra la lista de efectos
	Cheats.register("sonidos", function(player)
		player:SetAttribute("ListaSonidos", os.clock())
		return "lista"
	end)
	task.spawn(run)
end

return SoundFinder
