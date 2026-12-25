--!strict
-- Pasa los *.spec.luau de src/shared fuera de Roblox (lógica pura), con la misma
-- forma que TestEZ (describe / it / expect):   lune run tests/specs [filtro]
-- La configuración se congela antes: si una fórmula la modifica, la prueba falla.
local process = require("@lune/process")
local Tree = require("./tree")

local FROZEN = { "Config", "Species", "Tops", "Zones", "Goals", "Cars", "Gates", "Tracks" }

local shared, load = Tree.mount("src/shared")

local function freeze(value: any)
	if type(value) == "table" and not table.isfrozen(value) then
		table.freeze(value)
		for _, inner in value do
			freeze(inner)
		end
	end
end
for _, name in FROZEN do
	if shared[name] then
		freeze(load(shared[name]))
	end
end

local function show(value: any): string
	return if type(value) == "string" then `"{value}"` else tostring(value)
end

local function expectation(value: any, negated: boolean): any
	local self: any = {}
	local function check(passed: boolean, text: string)
		if passed == negated then
			error(`se esperaba {if negated then "NO " else ""}{text}`, 3)
		end
		return self
	end
	setmetatable(self, {
		__index = function(_, key: string): any
			if key == "to" or key == "be" then
				return self
			elseif key == "never" then
				return expectation(value, not negated)
			elseif key == "ok" then
				return function()
					return check(value ~= nil, "un valor")
				end
			elseif key == "equal" then
				return function(other: any)
					return check(value == other, `{show(other)}, ha salido {show(value)}`)
				end
			elseif key == "near" then
				return function(other: number, margin: number?)
					return check(math.abs(value - other) <= (margin or 1e-3), `{other}, ha salido {show(value)}`)
				end
			elseif key == "a" then
				return function(kind: string)
					return check(type(value) == kind, `un {kind}, ha salido {type(value)}`)
				end
			elseif key == "throw" then
				return function()
					return check(not pcall(value), "un error")
				end
			end
			error(`expect: no existe «{key}»`)
		end,
	})
	return self
end

local passed, failed = 0, 0
local path: { string } = {}
local filter = process.args[1]

Tree.globals.expect = function(value: any)
	return expectation(value, false)
end
Tree.globals.describe = function(name: string, body: () -> ())
	table.insert(path, name)
	body()
	table.remove(path)
end
Tree.globals.it = function(name: string, body: () -> ())
	local full = table.concat(path, " › ") .. " › " .. name
	if filter and not string.find(full, filter, 1, true) then
		return
	end
	local ok, problem = pcall(body)
	if ok then
		passed += 1
	else
		failed += 1
		print(`✗ {full}\n    {problem}`)
	end
end

local function visit(node: any)
	local names: { string } = {}
	for key, child in node do
		if key ~= "Parent" and type(child) == "table" and child.Name then
			table.insert(names, key)
		end
	end
	table.sort(names)
	for _, name in names do
		local child = node[name]
		if child.__file then
			if string.sub(name, -5) == ".spec" then
				table.insert(path, string.sub(name, 1, -6))
				load(child)()
				table.remove(path)
			end
		else
			visit(child)
		end
	end
end
visit(shared)

print(`{passed} pruebas bien, {failed} mal`)
if failed > 0 or passed == 0 then
	process.exit(1)
end
