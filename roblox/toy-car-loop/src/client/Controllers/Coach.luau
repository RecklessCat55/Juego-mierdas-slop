--!strict
--[[
	El entrenador: mira cómo se juega y, cuando algo viene a cuento, dice UNA frase y no
	la repite nunca. Calla mientras el tutorial enseña lo básico.

	También decide cuándo callan los bocadillos (los suyos y los del tutorial) y los
	aparta de lo que no pueden tapar. El globo lo coloca `Guide`; aquí se corrige justo
	antes de dibujar, y vuelve a su sitio en cuanto deja de estorbar.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)
local TrackPath = require(Shared.Util.TrackPath)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Guide = require(Kit.Guide)
local Panels = require(Kit.Panels)
local Store = require(Kit.Store)
local Tips = require(Kit.Tips)

local Builder = require(script.Parent.Builder)
local CameraRig = require(script.Parent.CameraRig)
local Hud = require(script.Parent.Hud)
local ParadeView = require(script.Parent.ParadeView)
local RaceView = require(script.Parent.RaceView)
local Turbo = require(script.Parent.Turbo)
local Tutorial = require(script.Parent.Tutorial)

local Coach = {}

--- segundos que se ve un consejo (como en `Tips`) y margen alrededor de lo que no se tapa
local TIP_SHOW = Guide.SHOW
local GAP = 8
--- alturas de reserva para el globo, en partes de la pantalla
local ROWS = { 0.17, 0.3, 0.45, 0.58 }

type Tip = { id: string, object: GuiObject?, text: string, seen: number }

local playerGui: PlayerGui
local guide: ScreenGui
local bubble: Frame
--- el consejo que se está dando, por si hay que callarlo a medias y repetirlo
local tip: Tip? = nil
--- dónde lo puso `Guide` y dónde lo hemos puesto nosotros
local natural = UDim2.new()
local written: UDim2? = nil
--- rectángulos que no se tapan: x0, y0, x1, y1 seguidos (se reutiliza)
local rects: { number } = {}
local used = 0

--- turbos seguidos fuera del verde
local offGreen = 0
--- desde cuándo hay un orden mejor sin aprovechar
local badSince: number? = nil

-- ──────────────────────────── Callar ──────────────────────────────

local function racing(): boolean
	if Store.get("racing") == true or RaceView.isRacing() or CameraRig.mode() == "race" then
		return true
	end
	-- la tabla final
	local results = playerGui:FindFirstChild("RaceResult")
	return results ~= nil and results:FindFirstChild("Result") ~= nil
end

local function inside(object: GuiObject?, screen: string): boolean
	local layer = playerGui:FindFirstChild(screen)
	return object ~= nil and layer ~= nil and object:IsDescendantOf(layer)
end

--- ¿Tiene que callar un bocadillo que señala `object`? Con una ventana abierta sólo
--- habla el que explica algo de dentro de ella.
local function quiet(object: GuiObject?): boolean
	if racing() then
		return true
	end
	if Panels.current() then
		return not inside(object, "Panels")
	end
	return Builder.isOpen() and not inside(object, "Builder")
end

local function onShow(object: GuiObject): boolean
	local node: Instance? = object
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
		elseif node:IsA("ScreenGui") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

-- ──────────────────────────── Apartar ─────────────────────────────

local function block(x0: number, y0: number, x1: number, y1: number)
	rects[used + 1], rects[used + 2], rects[used + 3], rects[used + 4] = x0, y0, x1, y1
	used += 4
end

--- Lo que ocupa un objeto, en coordenadas del globo; `over` sobresale por arriba y abajo
--- (la chapa de una tecla, la aguja), como parte de su alto.
local function avoid(object: GuiObject?, over: number, under: number)
	if not object or not onShow(object) then
		return
	end
	local at = object.AbsolutePosition - guide.AbsolutePosition
	local size = object.AbsoluteSize
	block(at.X - GAP, at.Y - size.Y * over - GAP, at.X + size.X + GAP, at.Y + size.Y * (1 + under) + GAP)
end

local function free(x: number, y: number, w: number, h: number): boolean
	for index = 1, used, 4 do
		if x < rects[index + 2] and x + w > rects[index] and y < rects[index + 3] and y + h > rects[index + 1] then
			return false
		end
	end
	return true
end

--- Mejor sitio libre conocido (el más cercano al suyo).
local bestX, bestY, bestGap = 0, 0, math.huge

local function try(x: number, y: number, w: number, h: number, homeX: number, homeY: number, room: Vector2)
	x = math.clamp(x, 6, math.max(6, room.X - w - 6))
	y = math.clamp(y, 6, math.max(6, room.Y - h - 6))
	local gap = (x - homeX) ^ 2 + (y - homeY) ^ 2
	if gap < bestGap and free(x, y, w, h) then
		bestX, bestY, bestGap = x, y, gap
	end
end

local function move(target: GuiObject?)
	local now = bubble.Position
	if now ~= written then
		natural = now
	end
	local room = guide.AbsoluteSize
	local w, h = bubble.Size.X.Scale * room.X, bubble.Size.Y.Scale * room.Y
	local anchor = bubble.AnchorPoint
	local homeX = natural.X.Scale * room.X + natural.X.Offset - anchor.X * w
	local homeY = natural.Y.Scale * room.Y + natural.Y.Offset - anchor.Y * h

	used = 0
	local card = ParadeView.card()
	-- la chapa de la tecla asoma por encima de la tarjeta
	avoid(card, 0.12, 0)
	local gauge, cue = Turbo.gauge()
	avoid(gauge, 0.45, 0.45)
	avoid(cue, 0, 0)
	avoid(target, 0.15, 0)

	local place = natural
	if not free(homeX, homeY, w, h) then
		bestGap = math.huge
		for index = 1, used, 4 do
			try(homeX, rects[index + 1] - h - 1, w, h, homeX, homeY, room)
			try(homeX, rects[index + 3] + 1, w, h, homeX, homeY, room)
			try(rects[index] - w - 1, homeY, w, h, homeX, homeY, room)
			try(rects[index + 2] + 1, homeY, w, h, homeX, homeY, room)
		end
		for _, row in ROWS do
			try(homeX, row * room.Y, w, h, homeX, homeY, room)
			try((room.X - w) / 2, row * room.Y, w, h, homeX, homeY, room)
		end
		if bestGap < math.huge then
			place = UDim2.fromOffset(math.round(bestX + anchor.X * w), math.round(bestY + anchor.Y * h))
		end
	end
	if place ~= now then
		bubble.Position = place
	end
	written = place
end

--- Calla o enseña los bocadillos y los coloca. Se llama antes de dibujar cada fotograma.
function Coach.place(dt: number?)
	if not bubble then
		return
	end
	local current = tip
	local target = Tutorial.target()
	local pointed = target or (if current then current.object else nil)
	local hush = quiet(pointed)
	if guide.Enabled == hush then
		guide.Enabled = not hush
	end
	if current and target then
		-- el tutorial ha cogido la mano: su frase manda
		tip = nil
	elseif current then
		if not hush and bubble.Visible then
			current.seen += dt or 0
		end
		if current.seen >= TIP_SHOW then
			tip = nil
			Guide.clear()
		elseif not hush and not bubble.Visible and current.seen < TIP_SHOW - 1.5 then
			-- se calló a medias: vuelve donde estaba
			local object = current.object
			if not object then
				Guide.say(current.text)
			elseif onShow(object) then
				Guide.point(object, current.text)
			end
		end
	end
	if bubble.Visible and not hush then
		move(pointed)
	end
end

-- ─────────────────────────── Consejos ─────────────────────────────

local function offer(id: string, object: GuiObject?): boolean
	if (object and not object.Visible) or quiet(object) then
		return false
	end
	local text = Loc.t("tip_" .. id)
	if not Tips.offer(id, text, object) then
		return false
	end
	tip = { id = id, object = object, text = text, seen = 0 }
	return true
end

--- El consejo ya no viene a cuento.
local function dismiss()
	if tip then
		tip = nil
		if not Tutorial.target() then
			Guide.clear()
		end
	end
	Tips.dismiss()
end

local function hasBetterOrder(): boolean
	local gates: { Types.Gate } = Store.get("gates") or {}
	local garage = Store.get("garage")
	if #gates < 2 or not garage or not garage[1] then
		return false
	end
	return LapSim.hint(Economy.carValue(garage[1], garage), gates, #garage) ~= nil
end

--- ¿Hay una pirueta en tu pista a la que aún no llegas?
local function tooSlow(): boolean
	local up = Store.get("up")
	if not up then
		return false
	end
	local speed = Config.Lap.speed * Economy.upgradeValue("speed", up.speed) * LapSim.speed(Store.get("gates") or {})
	for _, stunt in TrackPath.get(math.max(1, Store.number("layout"))).stunts do
		if speed * Config.Lap.kmh < stunt.need then
			return true
		end
	end
	return false
end

local function review()
	local now = os.clock()
	if hasBetterOrder() then
		badSince = badSince or now
	else
		badSince = nil
	end
	if Store.number("step") < 5 or RaceView.isRacing() or Store.get("racing") == true then
		return
	end
	if Builder.isOpen() then
		if badSince and now - badSince > 25 and offer("order", Builder.bulbButton()) then
			return
		end
		local gates = Store.get("gates") or {}
		if #gates >= 2 and #(LapSim.combos(gates)) == 0 then
			offer("combo", Builder.addButton())
		end
		return
	end
	if offGreen >= 4 and offer("green", Turbo.button()) then
		return
	end
	if Store.number("turbos") >= Config.Turbo.autoAfter and Store.get("auto") ~= true then
		if offer("auto", Turbo.autoButton()) then
			return
		end
	end
	if badSince and now - badSince > 40 and offer("order", Hud.menuButton("builder")) then
		return
	end
	-- lo que sigue ya no es del principio: espera a que acabe el tutorial
	if Store.number("step") < 9 then
		return
	end
	if Hud.canRebirth() and offer("rebirth", Hud.menuButton("rebirth")) then
		return
	end
	local up = Store.get("up")
	local garage = Store.get("garage")
	if
		up
		and garage
		and #garage >= Store.number("spots")
		and Store.number("cash") >= Economy.upgradeCost("cars", up.cars, Store.number("rebirths"))
		and offer("spots", Hud.upgradeButton("cars"))
	then
		return
	end
	if tooSlow() and offer("stunt", Hud.upgradeButton("speed")) then
		return
	end
	if Store.number("gems") >= Config.Perks.sale.cost then
		offer("perks", Hud.menuButton("perks"))
	end
end

function Coach.start()
	playerGui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui") :: PlayerGui
	guide = playerGui:WaitForChild("Guide") :: ScreenGui
	bubble = guide:FindFirstChildWhichIsA("Frame") :: Frame
	RunService:BindToRenderStep("ToyBubbles", Enum.RenderPriority.Last.Value, Coach.place)

	Turbo.Result:Connect(function(result: string)
		offGreen = if result == "perfect" then 0 else offGreen + 1
		if result == "perfect" and tip and tip.id == "green" then
			dismiss()
		end
	end)
	-- lo señalado puede haber desaparecido al cambiar de pantalla
	Builder.Changed:Connect(dismiss)
	Net.on("Race", function(kind: string)
		if kind == "open" and Store.number("step") >= 5 then
			offer("race", nil)
		end
	end)
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(0.25)
			-- ha hecho caso: ha abierto el catálogo o la ventana que se le señalaba
			local current = tip
			if Builder.catalogOpen() or (current and Panels.current() == current.id) then
				dismiss()
			end
			ticks += 1
			if ticks % 4 == 0 and Store.isLoaded() then
				review()
			end
		end
	end)
end

return Coach
