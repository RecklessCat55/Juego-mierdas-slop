--!strict
--[[ Números y tiempos legibles: 1.25K, 3.40M… Los niños leen tamaños, no ceros. ]]

local SUFFIX = {
	"K",
	"M",
	"B",
	"T",
	"Qa",
	"Qi",
	"Sx",
	"Sp",
	"Oc",
	"No",
	"Dc",
	"Ud",
	"Dd",
	"Td",
	"Qad",
	"Qid",
	"Sxd",
	"Spd",
	"Ocd",
	"Nod",
	"Vg",
}

local Fmt = {}

function Fmt.short(value: number): string
	if value ~= value then
		return "0"
	end
	local sign = if value < 0 then "-" else ""
	local n = math.abs(value)
	if n == math.huge then
		return sign .. "MAX"
	end
	if n < 1000 then
		if n >= 100 or math.abs(n - math.round(n)) < 0.05 then
			return sign .. tostring(math.floor(n + 0.05))
		end
		return sign .. string.format("%.1f", n)
	end
	local tier = math.floor(math.log10(n) / 3 + 1e-9)
	local scaled = n / 10 ^ (tier * 3)
	-- 999.95 → no mostrar «1000K», sino «1M»
	if scaled >= 999.5 and tier < #SUFFIX then
		tier += 1
		scaled = n / 10 ^ (tier * 3)
	end
	local suffix = SUFFIX[tier]
	if suffix == nil then
		return sign .. string.format("%.2e", n)
	end
	local digits = if scaled >= 100 then "%.0f" elseif scaled >= 10 then "%.1f" else "%.2f"
	return sign .. string.format(digits, scaled) .. suffix
end

function Fmt.cash(value: number): string
	return "$" .. Fmt.short(value)
end

--- 75 → «1:15»; 3700 → «1:01:40»
function Fmt.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds + 0.5))
	local h = s // 3600
	local m = (s % 3600) // 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s % 60)
	end
	return string.format("%d:%02d", m, s % 60)
end

--- 3700 → «1h 1m»
function Fmt.span(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	if h > 0 then
		return `{h}h {m}m`
	elseif m > 0 then
		return `{m}m`
	end
	return `{s}s`
end

function Fmt.percent(fraction: number): string
	return `{math.floor(fraction * 100 + 0.5)}%`
end

return Fmt
