--!strict
--[[ Tableros en el mundo: clasificaciones (las publica Kit/Boards) y listas propias. ]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)

export type Line = { left: TextLabel, right: TextLabel }

local BoardView = {}

local MEDALS = { "🥇", "🥈", "🥉" }

--- Título y `count` renglones sobre la cara delantera de una pieza.
function BoardView.list(part: Instance, title: string, count: number): { Line }
	local gui: SurfaceGui = Ui.new("SurfaceGui", {
		Name = part.Name,
		Adornee = part,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 26,
		LightInfluence = 0,
		MaxDistance = 220,
		ResetOnSpawn = false,
		Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui"),
	})
	local root = Ui.frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	Ui.text({
		Text = title,
		FontFace = Ui.TITLE,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.9, 0.14),
		Position = UDim2.fromScale(0.05, 0.02),
		maxText = 70,
		Parent = root,
	})
	local lines: { Line } = {}
	for index = 1, count do
		local line = Ui.frame({
			Size = UDim2.fromScale(0.92, 0.81 / count - 0.012),
			Position = UDim2.fromScale(0.04, 0.17 + (index - 1) * (0.81 / count)),
			BackgroundColor3 = Ui.WHITE,
			BackgroundTransparency = if index % 2 == 0 then 0.94 else 0.88,
			Parent = root,
		}, { Ui.corner(0.2) })
		lines[index] = {
			left = Ui.text({
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.fromScale(0.62, 0.8),
				Position = UDim2.fromScale(0.03, 0.1),
				maxText = 60,
				Parent = line,
			}),
			right = Ui.text({
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Ui.GREEN,
				Size = UDim2.fromScale(0.31, 0.8),
				Position = UDim2.fromScale(0.66, 0.1),
				maxText = 60,
				Parent = line,
			}),
		}
	end
	return lines
end

--- Clasificación global `id`; se repinta cuando el servidor la actualiza.
function BoardView.ranking(part: Instance, id: string, title: string, show: (value: number) -> string)
	local lines = BoardView.list(part, title, 8)
	local folder = ReplicatedStorage:WaitForChild("Boards")
	local function paint()
		local raw = folder:GetAttribute(id)
		if type(raw) ~= "string" then
			return
		end
		local ok, data = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if not ok then
			return
		end
		for index, line in lines do
			local entry = data[index]
			line.left.Text = if entry then `{MEDALS[index] or tostring(index) .. "."} {entry[1]}` else ""
			line.right.Text = if entry then show(entry[2]) else ""
		end
	end
	folder:GetAttributeChangedSignal(id):Connect(paint)
	paint()
end

return BoardView
