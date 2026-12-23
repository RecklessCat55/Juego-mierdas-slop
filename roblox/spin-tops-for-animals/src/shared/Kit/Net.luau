--!strict
--[[
	Frontera de red única y tipada (skills roblox-architecture + roblox-security).

	· Todos los remotos salen de UNA lista (Remotes.luau del proyecto).
	· Sólo el servidor los crea; el cliente espera a que existan.
	· Cada C2S pasa por: límite de frecuencia → nº de argumentos → validadores.
	  Lo que no cumple se descarta en silencio.
	· Nunca se usa InvokeClient: un cliente roto no puede colgar al servidor.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Validators = require(script.Parent.Validators)

export type RemoteDef = {
	dir: "C2S" | "S2C",
	args: { Validators.Validator }?,
	rate: { perSecond: number, burst: number }?,
	unreliable: boolean?,
}
export type RemoteList = { [string]: RemoteDef }

type AnyRemote = RemoteEvent | UnreliableRemoteEvent
type Bucket = { tokens: number, last: number }

local Net = {}

local FOLDER = "Remotes"
local DEFAULT_RATE = { perSecond = 5, burst = 10 }

local defs: RemoteList = {}
local folder: Folder? = nil
local buckets: { [Player]: { [string]: Bucket } } = {}
local dropped: { [Player]: number } = {}

local function allow(player: Player, key: string, perSecond: number, burst: number): boolean
	local now = os.clock()
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local bucket = mine[key]
	if not bucket then
		bucket = { tokens = burst, last = now }
		mine[key] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * perSecond)
	bucket.last = now
	if bucket.tokens < 1 then
		dropped[player] = (dropped[player] or 0) + 1
		return false
	end
	bucket.tokens -= 1
	return true
end

local function remoteOf(name: string): AnyRemote
	local def = defs[name]
	assert(def, `Remoto desconocido: {name}`)
	local root = folder
	if not root then
		root = ReplicatedStorage:WaitForChild(FOLDER) :: Folder
		folder = root
	end
	return (root :: Folder):WaitForChild(name) :: any
end

--- Declara la lista (ambos lados). En el servidor, además, crea los remotos.
function Net.setup(list: RemoteList)
	defs = list
	if not RunService:IsServer() then
		return
	end
	local root = Instance.new("Folder")
	root.Name = FOLDER
	for name, def in list do
		local remote: Instance = if def.unreliable
			then Instance.new("UnreliableRemoteEvent")
			else Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = root
	end
	root.Parent = ReplicatedStorage
	folder = root
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		dropped[player] = nil
	end)
end

--- Servidor: registra el manejador validado de un remoto C2S.
function Net.handle(name: string, handler: (player: Player, ...any) -> ())
	assert(RunService:IsServer(), "Net.handle es del servidor")
	local def = defs[name]
	assert(def and def.dir == "C2S", `{name} no es un remoto C2S`)
	local rate = def.rate or DEFAULT_RATE
	local args: { Validators.Validator } = def.args or {}
	local remote = remoteOf(name) :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, ...: unknown)
		if not allow(player, name, rate.perSecond, rate.burst) then
			return
		end
		if select("#", ...) > #args then
			return
		end
		local packed = table.pack(...)
		for index, validate in args do
			if not validate(packed[index]) then
				return
			end
		end
		handler(player, table.unpack(packed, 1, #args))
	end)
end

--- Cliente: escucha un remoto S2C.
function Net.on(name: string, handler: (...any) -> ()): RBXScriptConnection
	assert(RunService:IsClient(), "Net.on es del cliente")
	assert(defs[name] and defs[name].dir == "S2C", `{name} no es un remoto S2C`)
	local remote = remoteOf(name) :: RemoteEvent
	return remote.OnClientEvent:Connect(handler)
end

--- Cliente → servidor.
function Net.fire(name: string, ...: any)
	assert(defs[name] and defs[name].dir == "C2S", `{name} no es un remoto C2S`)
	local remote = remoteOf(name) :: RemoteEvent
	remote:FireServer(...)
end

--- Servidor → un cliente.
function Net.send(player: Player, name: string, ...: any)
	assert(defs[name] and defs[name].dir == "S2C", `{name} no es un remoto S2C`)
	local remote = remoteOf(name) :: RemoteEvent
	remote:FireClient(player, ...)
end

--- Servidor → todos.
function Net.sendAll(name: string, ...: any)
	assert(defs[name] and defs[name].dir == "S2C", `{name} no es un remoto S2C`)
	local remote = remoteOf(name) :: RemoteEvent
	remote:FireAllClients(...)
end

--- Peticiones descartadas por exceso (telemetría; nunca expulsar sólo por esto).
function Net.droppedBy(player: Player): number
	return dropped[player] or 0
end

return Net
