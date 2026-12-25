--!strict
--[[
	Ventanas modales: sólo una abierta a la vez, siempre con la misma cáscara
	(título, botón de cerrar, lista con desplazamiento) y animación de 0,3 s.
	El contenido se construye la primera vez que se abre: entrar al juego no paga
	por ventanas que quizá nadie mire.
]]

local Sfx = require(script.Parent.Sfx)
local Ui = require(script.Parent.Ui)

export type Def = {
	name: string,
	title: () -> string,
	color: Color3,
	size: Vector2?,
	build: (body: Frame) -> (),
	onOpen: (() -> ())?,
	onClose: (() -> ())?,
}
type Panel = { def: Def, root: Frame, scale: UIScale, titleLabel: TextLabel, body: Frame, built: boolean }

local Panels = {}

local gui: ScreenGui
local shade: TextButton
local panels: { [string]: Panel } = {}
local current: string? = nil

function Panels.current(): string?
	return current
end

function Panels.close()
	local name = current
	if not name then
		return
	end
	current = nil
	local panel = panels[name]
	Ui.tween(panel.scale, Ui.FAST, { Scale = 0.7 })
	Ui.tween(shade, Ui.FAST, { BackgroundTransparency = 1 })
	task.delay(0.12, function()
		if current ~= name then
			panel.root.Visible = false
		end
		if current == nil then
			shade.Visible = false
		end
	end)
	if panel.def.onClose then
		panel.def.onClose()
	end
end

function Panels.open(name: string)
	local panel = panels[name]
	if not panel or current == name then
		return
	end
	if current then
		Panels.close()
	end
	current = name
	if not panel.built then
		panel.built = true
		panel.def.build(panel.body)
	end
	panel.titleLabel.Text = panel.def.title()
	if panel.def.onOpen then
		panel.def.onOpen()
	end
	shade.Visible = true
	Ui.tween(shade, Ui.SMOOTH, { BackgroundTransparency = 0.45 })
	panel.root.Visible = true
	panel.scale.Scale = 0.6
	Ui.tween(panel.scale, Ui.BOUNCY, { Scale = 1 })
	Sfx.play("open")
end

function Panels.toggle(name: string)
	if current == name then
		Panels.close()
	else
		Panels.open(name)
	end
end

function Panels.add(def: Def)
	local size = def.size or Vector2.new(0.66, 0.8)
	local root = Ui.frame({
		Name = def.name,
		Size = UDim2.fromScale(size.X, size.Y),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = def.color,
		Visible = false,
		Active = true,
		ZIndex = 2,
		Parent = gui,
	}, { Ui.corner(0.05), Ui.stroke(4) })
	Ui.new("UISizeConstraint", { MaxSize = Vector2.new(1000, 680), Parent = root })
	local scale: UIScale = Ui.new("UIScale", { Parent = root })
	local titleLabel = Ui.text({
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.74, 0.1),
		Position = UDim2.fromScale(0.5, 0.015),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		maxText = 54,
		ZIndex = 3,
		Parent = root,
	})
	Ui.button({
		parent = root,
		text = "X",
		color = Ui.RED,
		size = UDim2.fromScale(0.1, 0.12),
		aspect = 1,
		position = UDim2.fromScale(1.005, -0.02),
		anchor = Vector2.new(0.8, 0.1),
		z = 5,
		onClick = Panels.close,
	})
	local body = Ui.frame({
		Name = "Body",
		Size = UDim2.fromScale(0.965, 0.855),
		Position = UDim2.fromScale(0.5, 0.982),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Ui.PANEL,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = root,
	}, { Ui.corner(0.045), Ui.stroke(2.5) })
	panels[def.name] = { def = def, root = root, scale = scale, titleLabel = titleLabel, body = body, built = false }
end

--- Lista con desplazamiento lista para usar dentro de una ventana.
function Panels.scroller(body: Frame, columns: number?, cell: Vector2?): ScrollingFrame
	local list: ScrollingFrame = Ui.new("ScrollingFrame", {
		Size = UDim2.fromScale(0.97, 0.96),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Ui.INK,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 2,
		Parent = body,
	})
	if columns and cell then
		local grid = Ui.new("UIGridLayout", {
			CellSize = UDim2.fromScale(cell.X, cell.Y),
			CellPadding = UDim2.fromScale(0.015, 0.02),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			FillDirectionMaxCells = columns,
			Parent = list,
		})
		-- la altura de la celda depende del ANCHO de la lista: así no se deforma
		local function fit()
			local width = list.AbsoluteSize.X
			if width > 0 then
				local w = width * cell.X
				grid.CellSize = UDim2.fromOffset(w, w * cell.Y)
				grid.CellPadding = UDim2.fromOffset(width * 0.015, width * 0.015)
			end
		end
		list:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	else
		Ui.new("UIListLayout", {
			Padding = UDim.new(0, 8),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = list,
		})
	end
	return list
end

--- Fila de alto fijo relativo a la ventana (dentro de un scroller sin rejilla).
function Panels.row(list: ScrollingFrame, body: Frame, height: number, order: number, color: Color3?): Frame
	local row = Ui.frame({
		Size = UDim2.new(0.97, 0, 0, 60),
		BackgroundColor3 = color or Ui.CARD,
		LayoutOrder = order,
		ZIndex = 2,
		Parent = list,
	}, { Ui.corner(0.16), Ui.stroke(2) })
	local function fit()
		row.Size = UDim2.new(0.97, 0, 0, math.max(34, body.AbsoluteSize.Y * height))
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return row
end

function Panels.start()
	gui = Ui.screen("Panels", 40)
	gui.IgnoreGuiInset = false
	shade = Ui.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1.4, 1.4),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = gui,
	})
	shade.Activated:Connect(Panels.close)
end

return Panels
