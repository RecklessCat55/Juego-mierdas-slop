--!strict
--[[ Números que «ruedan» hasta su valor en vez de saltar: el dinero se nota subir. ]]

local RunService = game:GetService("RunService")

local Counter = {}

export type Counter = { set: (value: number, instant: boolean?) -> (), get: () -> number }

--- `paint` recibe el valor interpolado cada fotograma sólo mientras cambia.
function Counter.new(paint: (value: number) -> (), seconds: number?): Counter
	local duration = seconds or 0.45
	local shown, from, target = 0, 0, 0
	local elapsed = 0
	local connection: RBXScriptConnection? = nil

	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
	end

	return {
		get = function(): number
			return target
		end,
		set = function(value: number, instant: boolean?)
			target = value
			if instant then
				stop()
				shown = value
				paint(value)
				return
			end
			from = shown
			elapsed = 0
			if connection then
				return
			end
			connection = RunService.Heartbeat:Connect(function(dt: number)
				elapsed += dt
				local t = math.min(1, elapsed / duration)
				local eased = 1 - (1 - t) ^ 3
				shown = from + (target - from) * eased
				if t >= 1 then
					shown = target
					stop()
				end
				paint(shown)
			end)
		end,
	}
end

return Counter
