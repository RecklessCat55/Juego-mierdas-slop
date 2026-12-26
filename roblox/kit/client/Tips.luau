--!strict
--[[
	Consejos con motivo. Quien no pierde no los ve; quien tropieza tres veces en lo
	mismo recibe UNA frase, una sola vez en la vida de su partida (el servidor lo
	guarda) y nunca encima de una ventana o del tutorial.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Kit.Net)

local Guide = require(script.Parent.Guide)
local Panels = require(script.Parent.Panels)
local Sfx = require(script.Parent.Sfx)
local Store = require(script.Parent.Store)

local Tips = {}

--- segundos en pantalla y silencio mínimo entre un consejo y el siguiente
local SHOW = Guide.SHOW
local QUIET = 20

local seen: { [string]: boolean } = {}
local last = -QUIET
local token = 0

function Tips.seen(id: string): boolean
	local once = Store.get("once") or {}
	return seen[id] == true or once["tip_" .. id] == true
end

--- Lo enseña si toca. Devuelve si se ha enseñado.
function Tips.offer(id: string, text: string, target: GuiObject?): boolean
	if not Store.isLoaded() or Tips.seen(id) or Panels.current() or Guide.isBusy() or os.clock() - last < QUIET then
		return false
	end
	seen[id] = true
	last = os.clock()
	token += 1
	local mine = token
	if target then
		Guide.point(target, text)
	else
		Guide.say(text)
	end
	Sfx.play("open")
	Net.fire("Tip", id)
	task.delay(SHOW, function()
		if token == mine then
			Guide.clear()
		end
	end)
	return true
end

--- Quita el consejo antes de tiempo (el jugador ya ha hecho caso).
function Tips.dismiss()
	if os.clock() - last < SHOW then
		token += 1
		Guide.clear()
	end
end

return Tips
