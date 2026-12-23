--!strict
--[[
	Textos en inglés / español / portugués. El inglés es la base (lo exige el
	descubrimiento global de Roblox) y lo que falte cae siempre a inglés.
	Uso:  Loc.t("launch")   Loc.t("need_power", { n = "1.2K" })
]]

export type Table = { [string]: { en: string, es: string?, pt: string? } }

local Loc = {}

local strings: Table = {}
local lang: "en" | "es" | "pt" = "en"

function Loc.add(entries: Table)
	for key, entry in entries do
		strings[key] = entry
	end
end

function Loc.setLocale(locale: string)
	local prefix = string.lower(string.sub(locale, 1, 2))
	if prefix == "es" then
		lang = "es"
	elseif prefix == "pt" then
		lang = "pt"
	else
		lang = "en"
	end
end

function Loc.locale(): string
	return lang
end

function Loc.has(key: string): boolean
	return strings[key] ~= nil
end

function Loc.t(key: string, vars: { [string]: string | number }?): string
	local entry = strings[key]
	if entry == nil then
		return key
	end
	local text: string = entry.en
	if lang == "es" and entry.es then
		text = entry.es
	elseif lang == "pt" and entry.pt then
		text = entry.pt
	end
	if vars then
		-- función de reemplazo: así un «%» en el valor no se interpreta como patrón
		text = (
			string.gsub(text, "{(%w+)}", function(name: string): string
				local value = vars[name]
				return if value == nil then "{" .. name .. "}" else tostring(value)
			end)
		)
	end
	return text
end

function Loc.all(): Table
	return strings
end

return Loc
