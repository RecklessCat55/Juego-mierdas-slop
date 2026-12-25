--!strict
--[[
	Ajustes en caliente con ConfigService (Creator Dashboard → Configs): permite
	reequilibrar y lanzar experimentos A/B sin volver a publicar. Si el servicio
	no responde o la clave no existe, manda el valor por defecto del código.
]]

local ConfigService = game:GetService("ConfigService")

local Validators = require(game:GetService("ReplicatedStorage").Shared.Kit.Validators)

local LiveConfig = {}

local defaults: { [string]: any } = {}
local snapshot: any = nil
local listeners: { () -> () } = {}

local function changed()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

--- Avisa cuando llegan valores nuevos, para recalcular lo que dependa de ellos.
function LiveConfig.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

function LiveConfig.get(key: string): any
	local fallback = defaults[key]
	assert(fallback ~= nil, `Ajuste sin valor por defecto: {key}`)
	if snapshot then
		local ok, value = pcall(function()
			return snapshot:GetValue(key)
		end)
		if ok and value ~= nil and type(value) == type(fallback) then
			if type(value) ~= "number" or Validators.finite(value) then
				return value
			end
		end
	end
	return fallback
end

function LiveConfig.number(key: string): number
	return LiveConfig.get(key) :: number
end

function LiveConfig.start(given: { [string]: any })
	defaults = given
	task.spawn(function()
		local ok, result = pcall(function()
			return ConfigService:GetConfigAsync()
		end)
		if not ok or result == nil then
			return
		end
		snapshot = result
		pcall(function()
			snapshot.UpdateAvailable:Connect(function()
				snapshot:Refresh()
				changed()
			end)
		end)
		-- puede haber alguien dentro desde antes de que llegara la configuración
		changed()
	end)
end

return LiveConfig
