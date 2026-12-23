--!strict
-- Carga ligera de los módulos PUROS de un proyecto fuera de Roblox: monta el árbol
-- src/shared como si fuera ReplicatedStorage.Shared y resuelve require(script.Parent.X).
-- (El juego entero, servidor y clientes, se ejecuta con herramientas/jugar.luau.)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

export type Node = { Name: string, Parent: Node?, [string]: any }

local Tree = {}

--- globales extra para los módulos cargados (describe, it, expect…)
Tree.globals = {} :: { [string]: any }

function Tree.mount(directory: string): (any, (any) -> any)
	local cache: { [any]: any } = {}
	local shared: any
	local requireNode: (any) -> any

	local function build(path: string, name: string, parent: any): any
		local node = { Name = name, Parent = parent } :: any
		for _, entry in fs.readDir(path) do
			local full = path .. "/" .. entry
			if fs.isDir(full) then
				node[entry] = build(full, entry, node)
			elseif string.sub(entry, -5) == ".luau" then
				local short = string.sub(entry, 1, -6)
				node[short] = { Name = short, Parent = node, __file = full }
			end
		end
		return node
	end

	local environment = {
		Color3 = roblox.Color3,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		CFrame = roblox.CFrame,
		Enum = roblox.Enum,
		game = {
			GetService = function(_: any, service: string)
				assert(service == "ReplicatedStorage", `Un módulo puro no debería pedir {service}`)
				return { Shared = shared }
			end,
		},
	}

	requireNode = function(node: any): any
		assert(type(node) == "table" and node.__file, "require: módulo no encontrado")
		if cache[node] == nil then
			local env = table.clone(environment) :: any
			env.script = node
			env.require = requireNode
			for name, value in Tree.globals do
				env[name] = value
			end
			local chunk = luau.load(fs.readFile(node.__file), {
				debugName = node.__file,
				environment = env,
				injectGlobals = true,
				codegenEnabled = true,
			})
			cache[node] = chunk()
		end
		return cache[node]
	end

	shared = build(directory, "Shared", nil)
	return shared, requireNode
end

return Tree
