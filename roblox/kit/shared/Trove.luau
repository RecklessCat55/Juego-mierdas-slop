--!strict
--[[
	Lista de limpieza: todo objeto que crea conexiones, hilos o instancias las
	registra aquí y se liberan una sola vez. Es la defensa nº 1 contra fugas de
	memoria (ver skill roblox-performance).
]]

export type Trove = {
	add: <T>(self: Trove, item: T) -> T,
	connect: (self: Trove, signal: RBXScriptSignal, fn: (...any) -> ()) -> RBXScriptConnection,
	clean: (self: Trove) -> (),
}

local Trove = {}

local function release(item: any)
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "thread" then
		pcall(task.cancel, item)
	elseif kind == "function" then
		item()
	elseif kind == "table" then
		local object: any = item
		for _, method in { "Disconnect", "clean", "Destroy" } do
			local fn: any = object[method]
			if fn ~= nil then
				(fn :: any)(object)
				return
			end
		end
	end
end

function Trove.new(): Trove
	local items: { any } = {}
	local self = {} :: any

	function self.add(_self: any, item: any): any
		table.insert(items, item)
		return item
	end

	function self.connect(_self: any, signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
		local conn = signal:Connect(fn)
		table.insert(items, conn)
		return conn
	end

	function self.clean(_self: any)
		-- en orden inverso, y vaciando antes: si algo vuelve a llamar a clean() no se repite
		local pending = items
		items = {}
		for i = #pending, 1, -1 do
			release(pending[i])
		end
	end

	return self
end

return Trove
