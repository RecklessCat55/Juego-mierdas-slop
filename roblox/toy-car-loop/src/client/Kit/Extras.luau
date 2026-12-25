--!strict
--[[ Ventanas que comparten los juegos con renacer: ventajas con gemas y «mientras no estabas». ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Net = require(Shared.Kit.Net)

local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

export type Perk = { id: string, icon: string, color: Color3 }

local Extras = {}

--- `cost` devuelve nil cuando la ventaja está al máximo. Textos: `perk_<id>`.
function Extras.perks(list: { Perk }, cost: (id: string, level: number) -> number?)
	local function build(body: Frame)
		local rows: { [string]: { level: TextLabel, button: Ui.Button } } = {}
		for index, perk in list do
			local row = Ui.frame({
				Size = UDim2.fromScale(0.95, 0.215),
				Position = UDim2.fromScale(0.5, 0.03 + (index - 1) * 0.24),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Ui.lighter(perk.color, 0.68),
				Parent = body,
			}, { Ui.corner(0.16), Ui.stroke(2.5) })
			Ui.text({
				Text = perk.icon,
				stroke = false,
				Size = UDim2.fromScale(0.12, 0.76),
				Position = UDim2.fromScale(0.015, 0.12),
				Parent = row,
			})
			Ui.text({
				Text = Loc.t("perk_" .. perk.id),
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.fromScale(0.52, 0.46),
				Position = UDim2.fromScale(0.145, 0.08),
				maxText = 32,
				Parent = row,
			})
			local level = Ui.text({
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Ui.INK,
				stroke = false,
				Size = UDim2.fromScale(0.5, 0.32),
				Position = UDim2.fromScale(0.145, 0.57),
				maxText = 24,
				Parent = row,
			})
			local button = Ui.button({
				parent = row,
				text = "",
				color = Ui.TEAL,
				size = UDim2.fromScale(0.26, 0.7),
				position = UDim2.fromScale(0.985, 0.5),
				anchor = Vector2.new(1, 0.5),
				onClick = function()
					Net.fire("BuyPerk", perk.id)
				end,
			})
			rows[perk.id] = { level = level, button = button }
		end
		local function paint()
			local perks = Store.get("perks")
			if not perks then
				return
			end
			for id, row in rows do
				local level = perks[id]
				local price = cost(id, level)
				row.level.Text = Loc.t("level_n", { n = level })
				row.button.setText(if price then `💎 {price}` else Loc.t("max"))
				row.button.setEnabled(price ~= nil and Store.number("gems") >= price)
			end
		end
		Store.on("perks", paint)
		Store.on("gems", paint)
	end
	Panels.add({
		name = "perks",
		title = function()
			return "💎 " .. Loc.t("perks")
		end,
		color = Ui.TEAL,
		size = Vector2.new(0.56, 0.76),
		build = build,
	})
end

--- Lo ganado sin estar (Pub `offline` = {amount, seconds}). Se abre sola al entrar; si
--- no hay nada y `daily()` lo permite, se abre el premio diario.
function Extras.offline(daily: () -> boolean)
	local function build(body: Frame)
		local text = Ui.text({
			TextColor3 = Ui.GREEN,
			Size = UDim2.fromScale(0.9, 0.42),
			Position = UDim2.fromScale(0.5, 0.08),
			AnchorPoint = Vector2.new(0.5, 0),
			maxText = 44,
			Parent = body,
		})
		Store.on("offline", function(offline: { amount: number })
			text.Text = "🌙 " .. Loc.t("offline_d", { cash = Fmt.cash(offline.amount) })
		end)
		Ui.button({
			parent = body,
			text = Loc.t("collect"),
			color = Ui.GREEN,
			size = UDim2.fromScale(0.6, 0.32),
			position = UDim2.fromScale(0.5, 0.94),
			anchor = Vector2.new(0.5, 1),
			onClick = Panels.close,
		})
	end
	Panels.add({
		name = "offline",
		title = function()
			return Loc.t("offline")
		end,
		color = Ui.PURPLE,
		size = Vector2.new(0.46, 0.5),
		build = build,
	})
	Store.Loaded:Connect(function()
		task.wait(1.5)
		if Store.get("offline") then
			Panels.open("offline")
		elseif daily() then
			local state = Store.get("daily")
			if state and state.ready then
				Panels.open("daily")
			end
		end
	end)
end

return Extras
