--!strict
--[[
	Una tirada en binario: 15 bytes por suceso en lugar de una tabla con claves.
	Con 8 jugadores lanzando sin parar son ~3 KB/s por cliente.
]]

local Types = require(script.Parent.Parent.Types)

local Timeline = {}

local ROW = 15

function Timeline.encode(events: { Types.RunEvent }): buffer
	local out = buffer.create(#events * ROW)
	for index, event in events do
		local at = (index - 1) * ROW
		buffer.writeu8(out, at, event.kind)
		buffer.writeu16(out, at + 1, math.clamp(math.floor(event.t * 100 + 0.5), 0, 65535))
		buffer.writeu32(out, at + 3, event.id)
		buffer.writei16(out, at + 7, math.clamp(math.floor(event.x * 32 + 0.5), -32768, 32767))
		buffer.writeu16(out, at + 9, math.clamp(math.floor(event.z * 32 + 0.5), 0, 65535))
		buffer.writef32(out, at + 11, event.value)
	end
	return out
end

function Timeline.decode(data: buffer): { Types.RunEvent }
	local events: { Types.RunEvent } = {}
	for index = 1, buffer.len(data) // ROW do
		local at = (index - 1) * ROW
		events[index] = {
			kind = buffer.readu8(data, at),
			t = buffer.readu16(data, at + 1) / 100,
			id = buffer.readu32(data, at + 3),
			x = buffer.readi16(data, at + 7) / 32,
			z = buffer.readu16(data, at + 9) / 32,
			value = buffer.readf32(data, at + 11),
		}
	end
	return events
end

return Timeline
