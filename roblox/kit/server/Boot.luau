--!strict
--[[
	Arranque en dos fases (skill roblox-architecture): primero init() de TODOS los
	sistemas (cablear, sin bucles) y sólo después start() (bucles). El orden es
	alfabético, luego es siempre el mismo.
]]

local Boot = {}

function Boot.run(folder: Instance, label: string)
	local modules: { ModuleScript } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a, b)
		return a.Name < b.Name
	end)

	local systems: { { name: string, api: any } } = {}
	for _, module in modules do
		table.insert(systems, { name = module.Name, api = (require :: any)(module) })
	end
	for _, system in systems do
		if type(system.api) == "table" and type(system.api.init) == "function" then
			system.api.init()
		end
	end
	for _, system in systems do
		if type(system.api) == "table" and type(system.api.start) == "function" then
			task.spawn(system.api.start)
		end
	end
	print(`[{label}] {#systems} sistemas en marcha`)
end

return Boot
