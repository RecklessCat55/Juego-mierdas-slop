--!strict
--[[
	Perfiles de jugador sobre ProfileStore (bloqueo de sesión, reintentos,
	autoguardado y BindToClose incluidos). Reglas de la skill roblox-datastores:

	· Si la carga falla se expulsa con un mensaje amable: NUNCA se juega con un
	  perfil por defecto encima de datos reales.
	· El juego sólo toca la tabla en memoria; nadie más llama a DataStores.
	· Los datos llevan versión y se migran paso a paso al cargar.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Try = require(game:GetService("ReplicatedStorage").Shared.Kit.Try)

local ProfileStore = require(script.Parent.Vendor.ProfileStore) :: any

export type Options = {
	store: string,
	version: number,
	template: { [string]: any },
	--- migrations[n] transforma datos de la versión n a la n+1
	migrations: { [number]: (data: any) -> () },
	--- En Studio se usa siempre el almacén simulado, salvo que se pida lo contrario.
	realDataInStudio: boolean?,
}

type LoadHook = (player: Player, data: any, isNew: boolean) -> ()
type Hook = { order: number, fn: LoadHook }
type LeaveHook = (player: Player, data: any) -> ()

local Data = {}

local KEY = "Player_"
local options: Options
local store: any
local profiles: { [Player]: any } = {}
local loadHooks: { Hook } = {}
local leaveHooks: { LeaveHook } = {}
local messageHandlers: { [string]: (player: Player, data: any, message: any) -> () } = {}

--- Se ejecutan en orden y de forma síncrona al cargar un perfil.
function Data.onLoad(order: number, fn: LoadHook)
	table.insert(loadHooks, { order = order, fn = fn })
	table.sort(loadHooks, function(a: Hook, b: Hook)
		return a.order < b.order
	end)
end

--- Última ocasión de tocar el perfil: al irse, al cerrarse el servidor o si otro
--- servidor toma la sesión, siempre antes de guardar.
function Data.onLeave(fn: LeaveHook)
	table.insert(leaveHooks, fn)
end

--- Mensajes entre servidores (p. ej. «tu amigo se ha unido»): llegan aunque el
--- destinatario esté desconectado.
function Data.onMessage(kind: string, fn: (player: Player, data: any, message: any) -> ())
	messageHandlers[kind] = fn
end

function Data.message(userId: number, message: { kind: string, [string]: any })
	task.spawn(function()
		pcall(function()
			store:MessageAsync(KEY .. userId, message)
		end)
	end)
end

function Data.get(player: Player): any?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function Data.profile(player: Player): any?
	return profiles[player]
end

function Data.save(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

function Data.deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy: { [any]: any } = {}
	for key, inner in value do
		copy[key] = Data.deepCopy(inner)
	end
	return copy
end

--- Cambia todo número NaN o infinito por el de la plantilla (0 si no hay), entrando
--- en las tablas. Uno solo estropea las cuentas para siempre y no deja guardar.
function Data.sanitize(data: { [any]: any }, template: any)
	for key, value in data do
		local default: any = if type(template) == "table" then template[key] else nil
		if type(value) == "number" then
			if value ~= value or value == math.huge or value == -math.huge then
				data[key] = if type(default) == "number" then default else 0
			end
		elseif type(value) == "table" then
			Data.sanitize(value, default)
		end
	end
end

function Data.migrate(data: any, version: number, migrations: { [number]: (data: any) -> () })
	while (data.version or 1) < version do
		local from = data.version or 1
		local step = migrations[from]
		if not step then
			error(`Falta la migración desde la versión {from}`)
		end
		step(data)
		data.version = from + 1
	end
end

local function load(player: Player)
	local profile = store:StartSessionAsync(KEY .. player.UserId, {
		Cancel = function(): boolean
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		if player.Parent == Players then
			player:Kick("Your data is still being saved. Please rejoin in a moment!")
		end
		return
	end
	local isNew = profile.SessionLoadCount <= 1
	-- primero se ensaya la migración sobre una copia: si falla, los datos reales
	-- se devuelven al almacén exactamente como estaban
	local ok, problem = Try(function()
		Data.migrate(Data.deepCopy(profile.Data), options.version, options.migrations)
		Data.migrate(profile.Data, options.version, options.migrations)
	end)
	if not ok then
		warn(`[Data] migración fallida de {player.UserId}: {problem}`)
		profile:EndSession()
		player:Kick("We could not load your data. Please try again later!")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	Data.sanitize(profile.Data, options.template)
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		-- al cerrar el servidor ya avisa Roblox: «otro sitio» sería falso
		if player.Parent == Players and not ProfileStore.IsClosing then
			player:Kick("You joined from another place. See you there!")
		end
	end)
	profile.OnSave:Connect(function()
		Data.sanitize(profile.Data, options.template)
		profile.Data.lastSeen = os.time()
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	-- aquí y no en PlayerRemoving: al cerrar el servidor ProfileStore suelta la
	-- sesión con la gente todavía dentro
	profile.OnLastSave:Connect(function()
		for _, leave in leaveHooks do
			local fine, err = Try(function()
				leave(player, profile.Data)
			end)
			if not fine then
				warn(`[Data] error al cerrar a {player.Name}: {err}`)
			end
		end
		Data.sanitize(profile.Data, options.template)
	end)
	for _, hook in loadHooks do
		local fine, err = Try(function()
			hook.fn(player, profile.Data, isNew)
		end)
		if not fine then
			warn(`[Data] error al preparar a {player.Name}: {err}`)
		end
	end
	profile:MessageHandler(function(message: any, processed: () -> ())
		local handler = if type(message) == "table" then messageHandlers[message.kind] else nil
		processed()
		if handler and profiles[player] == profile then
			handler(player, profile.Data, message)
		end
	end)
end

local function unload(player: Player)
	local profile = profiles[player]
	if profile then
		profile:EndSession()
	end
end

function Data.start(given: Options)
	options = given
	store = ProfileStore.New(given.store, given.template)
	if RunService:IsStudio() and not given.realDataInStudio then
		store = store.Mock
	end
	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(unload)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
end

--- Todos los jugadores con perfil cargado.
function Data.players(): { Player }
	local list: { Player } = {}
	for player in profiles do
		table.insert(list, player)
	end
	return list
end

return Data
