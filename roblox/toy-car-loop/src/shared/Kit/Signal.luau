--!strict
--[[
	Señal mínima y tipada. Sirve para comunicar módulos sin acoplarlos
	(«Tienda.Comprado:Connect(...)») sin crear BindableEvents.
	Los oyentes se ejecutan con task.spawn: un error en uno no tumba a los demás.
]]

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	type Slot = { fn: (T...) -> (), conn: Connection }
	local slots: { Slot } = {}

	local self = {} :: any

	function self.Connect(_self: any, fn: (T...) -> ()): Connection
		local conn = { Connected = true } :: any
		local slot: Slot = { fn = fn, conn = conn }
		function conn.Disconnect()
			if not conn.Connected then
				return
			end
			conn.Connected = false
			local at = table.find(slots, slot)
			if at then
				table.remove(slots, at)
			end
		end
		table.insert(slots, slot)
		return conn
	end

	function self.Once(selfRef: any, fn: (T...) -> ()): Connection
		local conn: Connection
		conn = selfRef:Connect(function(...)
			conn:Disconnect()
			fn(...)
		end)
		return conn
	end

	function self.Fire(_self: any, ...: T...)
		-- copia: un oyente puede desconectarse (o conectar otro) mientras se emite
		for _, slot in table.clone(slots) do
			if slot.conn.Connected then
				task.spawn(slot.fn, ...)
			end
		end
	end

	function self.DisconnectAll(_self: any)
		for _, slot in slots do
			slot.conn.Connected = false
		end
		table.clear(slots)
	end

	return self
end

return Signal
