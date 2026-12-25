--!strict
--[[
	Validadores puros para argumentos de remotos (tipo → rango). Un cliente
	manipulado puede enviar NaN, infinitos, tablas o cadenas gigantes: aquí se
	corta todo antes de tocar la lógica del juego. Sin dependencias de Roblox.
]]

export type Validator = (value: unknown) -> boolean

local Validators = {}

function Validators.finite(value: unknown): boolean
	if type(value) ~= "number" then
		return false
	end
	local n = value :: number
	return n == n and n ~= math.huge and n ~= -math.huge
end

function Validators.boolean(value: unknown): boolean
	return type(value) == "boolean"
end

function Validators.number(min: number, max: number): Validator
	return function(value: unknown): boolean
		if not Validators.finite(value) then
			return false
		end
		local n = value :: number
		return n >= min and n <= max
	end
end

function Validators.integer(min: number, max: number): Validator
	return function(value: unknown): boolean
		if not Validators.finite(value) then
			return false
		end
		local n = value :: number
		return n == math.floor(n) and n >= min and n <= max
	end
end

function Validators.text(maxLength: number): Validator
	return function(value: unknown): boolean
		return type(value) == "string" and #(value :: string) >= 1 and #(value :: string) <= maxLength
	end
end

--- Clave existente de un catálogo (p. ej. el id de una peonza).
function Validators.keyOf(map: { [string]: any }): Validator
	return function(value: unknown): boolean
		return type(value) == "string" and map[value :: string] ~= nil
	end
end

function Validators.optional(inner: Validator): Validator
	return function(value: unknown): boolean
		return value == nil or inner(value)
	end
end

return Validators
