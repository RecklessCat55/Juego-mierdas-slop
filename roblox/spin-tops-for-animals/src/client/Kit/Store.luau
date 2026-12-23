--!strict
--[[
	Espejo local del estado público (ver Pub en el servidor). Los controladores
	pintan a partir de aquí; nunca calculan nada con autoridad.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Kit.Net)
local Signal = require(ReplicatedStorage.Shared.Kit.Signal)

local Store = {}

local values: { [string]: any } = {}
local signals: { [string]: Signal.Signal<any, any> } = {}
local loaded = false
--- Se dispara una vez, con la primera foto completa.
Store.Loaded = Signal.new() :: Signal.Signal<>

function Store.get(key: string): any
	return values[key]
end

function Store.number(key: string): number
	local value = values[key]
	return if type(value) == "number" then value else 0
end

--- Escucha una clave. Si ya hay valor, llama enseguida (así da igual llegar tarde).
function Store.on(key: string, fn: (value: any, old: any) -> ()): Signal.Connection
	local signal = signals[key]
	if not signal then
		signal = Signal.new() :: Signal.Signal<any, any>
		signals[key] = signal
	end
	if values[key] ~= nil then
		task.spawn(fn, values[key], nil)
	end
	return signal:Connect(fn)
end

function Store.isLoaded(): boolean
	return loaded
end

function Store.start()
	Net.on("State", function(patch: { [string]: any })
		local changed: { { key: string, old: any } } = {}
		for key, value in patch do
			table.insert(changed, { key = key, old = values[key] })
			values[key] = value
		end
		-- primero se aplica todo el parche y luego se avisa: nadie ve estados a medias
		for _, change in changed do
			local signal = signals[change.key]
			if signal then
				signal:Fire(values[change.key], change.old)
			end
		end
		if not loaded then
			loaded = true
			Store.Loaded:Fire()
		end
	end)
end

--- Pide la foto completa. Se llama cuando TODOS los controladores ya escuchan.
function Store.ready()
	Net.fire("Ready")
end

return Store
