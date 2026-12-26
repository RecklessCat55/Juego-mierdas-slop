--!strict
--[[
	Avisos breves arriba en el centro: una pastilla tan ancha como su texto, para no tapar
	el juego. Máximo 2 a la vez; los repetidos se renuevan.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loc = require(ReplicatedStorage.Shared.Kit.Loc)
local Net = require(ReplicatedStorage.Shared.Kit.Net)

local Sfx = require(script.Parent.Sfx)
local Ui = require(script.Parent.Ui)

local Toast = {}

local MAX = 2
local LIFE = 3.2
--- alto de la pastilla (fracción de `holder`) y ancho de una letra respecto a ese alto
local TALL, LETTER = 0.155, 0.36
--- con más letras que éstas, dos líneas
local LONG = 38
local COLORS: { [string]: Color3 } = {
	good = Ui.GREEN,
	bad = Ui.RED,
	info = Ui.BLUE,
	gold = Ui.YELLOW,
	epic = Ui.PURPLE,
}
type Item = { text: string, root: CanvasGroup, dies: number }
local items: { Item } = {}
local holder: Frame

local function drop(item: Item)
	local at = table.find(items, item)
	if not at then
		return
	end
	table.remove(items, at)
	Ui.tween(item.root, Ui.SMOOTH, { GroupTransparency = 1 })
	task.delay(0.3, function()
		item.root:Destroy()
	end)
end

function Toast.show(text: string, kind: string?, icon: string?)
	for _, item in items do
		if item.text == text then
			item.dies = os.clock() + LIFE
			Ui.pop(item.root, 1.08)
			return
		end
	end
	while #items >= MAX do
		drop(items[1])
	end
	local color = COLORS[kind or "info"] or Ui.BLUE
	local shown = if icon then `{icon}  {text}` else text
	local letters = utf8.len(shown) or #shown
	local tall, wide = TALL, letters * LETTER + 1.2
	if letters > LONG then
		tall, wide = TALL * 1.8, (letters / 2 * LETTER + 2) / 1.8
	end
	local root: CanvasGroup = Ui.new("CanvasGroup", {
		Size = UDim2.fromScale(1, tall),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		LayoutOrder = math.floor(os.clock() * 100),
	}, { Ui.corner(0.4), Ui.stroke(2.5), Ui.aspect(wide) })
	Ui.text({
		Text = shown,
		Size = UDim2.fromScale(0.92, 0.72),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		maxText = 30,
		Parent = root,
	})
	root.Parent = holder
	Ui.tween(root, Ui.SMOOTH, { GroupTransparency = 0 })
	Ui.pop(root, 0.8)
	local item: Item = { text = text, root = root, dies = os.clock() + LIFE }
	table.insert(items, item)
	if kind == "bad" then
		Sfx.play("deny")
	end
	task.spawn(function()
		while item.dies > os.clock() do
			task.wait(0.2)
		end
		drop(item)
	end)
end

function Toast.start()
	local gui = Ui.screen("Toasts", 60)
	holder = Ui.frame({
		Size = UDim2.fromScale(0.6, 0.4),
		-- debajo de la franja del protagonista (Pop)
		Position = UDim2.fromScale(0.5, 0.25),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Ui.new("UIListLayout", {
		Padding = UDim.new(0.025, 0),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	-- los avisos del servidor llegan como clave de texto (o texto ya hecho)
	Net.on("Toast", function(key: string, kind: string?, vars: { [string]: any }?)
		Toast.show(Loc.t(key, vars), kind)
	end)
end

return Toast
