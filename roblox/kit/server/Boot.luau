--!strict
--[[
	Arranque en dos fases (skill roblox-architecture): primero init() de TODOS los
	sistemas (cablear, sin bucles) y sólo después start() (bucles). El orden es
	alfabético, luego es siempre el mismo.
]]

local Boot = {}

local function hook(api: any, name: string): any
	local fn = if type(api) == "table" then api[name] else nil
	return if type(fn) == "function" then fn else nil
end

function Boot.run(folder: Instance, label: string)
	local modules: { ModuleScript } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a: ModuleScript, b: ModuleScript)
		return a.Name < b.Name
	end)

	local systems: { { name: string, api: any } } = {}
	for _, module in modules do
		table.insert(systems, { name = module.Name, api = (require :: any)(module) })
	end
	for _, system in systems do
		local init: any = hook(system.api, "init")
		if init ~= nil then
			(init :: any)()
		end
	end
	for _, system in systems do
		local start: any = hook(system.api, "start")
		if start ~= nil then
			task.spawn(start)
		end
	end
	print(`[{label}] {#systems} sistemas en marcha`)
end

return Boot
