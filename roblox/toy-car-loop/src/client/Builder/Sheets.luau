--!strict
--[[
	Las dos ventanas de dentro del editor: el catálogo de puertas y el desglose de tu
	mejor vuelta.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Gates = require(Shared.Gates)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Panels = require(Kit.Panels)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Math = require(script.Parent.Math)

export type Events = {
	--- «volver»
	back: () -> (),
	--- se ha tocado el precio de una puerta del catálogo
	buy: (kind: string) -> (),
}

type Choice = { root: Frame, preview: TextLabel, button: Ui.Button }

local Sheets = {}

Sheets.catalog = nil :: any -- Frame, tras build
Sheets.breakdown = nil :: any -- Frame, tras build

local on: Events
local choices: { [string]: Choice } = {}
local breakdownList: ScrollingFrame? = nil
local breakdownShown = ""

--- Las dos ventanas de dentro del editor (catálogo y desglose), con su «volver».
local function sheet(gui: Instance, name: string, title: string): (Frame, Frame)
	local root = Ui.frame({
		Name = name,
		Size = UDim2.fromScale(0.98, 0.85),
		Position = UDim2.fromScale(0.5, 0.992),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Ui.PANEL,
		Visible = false,
		Active = true,
		ZIndex = 10,
		Parent = gui,
	}, { Ui.corner(0.045), Ui.stroke(3) })
	Ui.text({
		Text = title,
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.6, 0.12),
		Position = UDim2.fromScale(0.5, 0.02),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		maxText = 44,
		ZIndex = 11,
		Parent = root,
	})
	Ui.button({
		parent = root,
		text = "◀ " .. Loc.t("bld_back"),
		color = Ui.RED,
		size = UDim2.fromScale(0.17, 0.13),
		position = UDim2.fromScale(0.015, 0.015),
		maxText = 26,
		z = 12,
		onClick = function()
			on.back()
		end,
	})
	local holder = Ui.frame({
		Name = "Holder",
		Size = UDim2.fromScale(0.98, 0.83),
		Position = UDim2.fromScale(0.5, 0.985),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = root,
	})
	return root, holder
end

function Sheets.paintCatalog(gates: { Types.Gate })
	local cash, rebirths = Store.number("cash"), Store.number("rebirths")
	local full = #gates >= Store.number("slots")
	for kind, choice in choices do
		local def = Gates.byId[kind]
		local button, preview = choice.button, choice.preview
		if def.rebirths > rebirths then
			preview.Text = ""
			button.setText("🔒 " .. Loc.t("bld_locked", { n = def.rebirths }))
			button.setColor(Ui.GRAY)
			button.setEnabled(false)
		elseif def.limit and Math.count(gates, kind) >= def.limit then
			preview.Text = Loc.t("bld_limit")
			button.setText(Loc.t("max"))
			button.setEnabled(false)
		elseif full then
			preview.Text = Loc.t("bld_full")
			button.setText(Loc.t("max"))
			button.setEnabled(false)
		else
			local cost = Economy.gateCost(kind, #gates, rebirths)
			local sec, from, to = Math.change(gates, Math.after(gates, kind))
			preview.Text = `{Math.lapTitle(gates, sec)} {Math.arrowText(from, to)}`
			button.setText(Fmt.cash(cost))
			button.setEnabled(true)
			button.setColor(if cash >= cost then Ui.GREEN else Ui.GRAY)
		end
	end
end

--- Cuánto ha puesto cada puerta en la vuelta de tu mejor coche.
function Sheets.paintBreakdown(gates: { Types.Gate }, result: LapSim.Result, base: number, unit: number)
	local best = Store.number("best")
	local key = `{Math.signature(gates)}|{base * unit}|{best}`
	if key == breakdownShown then
		return
	end
	breakdownShown = key
	if breakdownList then
		breakdownList:Destroy()
	end
	local holder = Sheets.breakdown:FindFirstChild("Holder") :: Frame
	local list = Panels.scroller(holder)
	breakdownList = list
	local total = math.max(result.value, 1e-6)
	local order = 0
	local function row(text: string, amount: string, share: number, color: Color3)
		order += 1
		local line = Panels.row(list, holder, 0.17, order, Ui.lighter(color, 0.75))
		if share > 0 then
			Ui.frame({
				Size = UDim2.fromScale(math.clamp(share, 0.02, 1), 1),
				BackgroundColor3 = Ui.lighter(color, 0.25),
				ZIndex = 2,
				Parent = line,
			}, { Ui.corner(0.16) })
		end
		Ui.text({
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.64, 0.74),
			Position = UDim2.fromScale(0.03, 0.13),
			ZIndex = 3,
			maxText = 30,
			Parent = line,
		})
		Ui.text({
			Text = amount,
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.fromScale(0.3, 0.74),
			Position = UDim2.fromScale(0.67, 0.13),
			ZIndex = 3,
			maxText = 30,
			Parent = line,
		})
	end
	row(`🚗 {Loc.t("bld_car")}`, Fmt.cash(base * unit), base / total, Ui.BLUE)
	local before = base
	for slot, gate in gates do
		local gained = result.steps[slot] - before
		before = result.steps[slot]
		row(
			`{Math.gateLabel(gate.k)} {Math.effectOf(gates, result, base, unit, slot)}`,
			"+" .. Fmt.cash(gained * unit),
			gained / total,
			Color3.fromHex(Gates.byId[gate.k].color)
		)
	end
	if #result.combos > 0 then
		local names: { string } = {}
		for _, id in result.combos do
			table.insert(names, Gates.comboById[id].icon .. " " .. Loc.t("combo_" .. id))
		end
		local gained = result.value - before
		row(table.concat(names, " "), "+" .. Fmt.cash(gained * unit), gained / total, Ui.ORANGE)
	end
	row(`🏁 {Loc.t("bld_total")}`, Fmt.cash(result.value * unit), 0, Ui.YELLOW)
	if Math.count(gates, "jackpot") > 0 then
		local party = Math.run(gates, Gates.JACKPOT_EVERY)
		order += 1
		local line = Panels.row(list, holder, 0.14, order, Ui.lighter(Ui.PINK, 0.3))
		Ui.text({
			Text = "🎉 " .. Loc.t("bld_party", { cash = Fmt.cash(party.value * unit) }),
			Size = UDim2.fromScale(0.94, 0.74),
			Position = UDim2.fromScale(0.03, 0.13),
			ZIndex = 3,
			maxText = 28,
			Parent = line,
		})
	end
	if best > 0 then
		order += 1
		local line = Panels.row(list, holder, 0.14, order, Ui.lighter(Ui.INK, 0.2))
		Ui.text({
			Text = "🏆 " .. Loc.t("bld_record", { cash = Fmt.cash(best) }),
			Size = UDim2.fromScale(0.94, 0.74),
			Position = UDim2.fromScale(0.03, 0.13),
			ZIndex = 3,
			maxText = 28,
			Parent = line,
		})
	end
end

local function buildCatalog(gui: Instance)
	local root, holder = sheet(gui, "Catalog", Loc.t("bld_catalog"))
	Sheets.catalog = root
	local list = Panels.scroller(holder, 3, Vector2.new(0.315, 0.74))
	for order, def in Gates.list do
		local color = Color3.fromHex(def.color)
		local card = Ui.frame({
			BackgroundColor3 = Ui.lighter(color, 0.62),
			LayoutOrder = order,
			ZIndex = 2,
			Parent = list,
		}, { Ui.corner(0.1), Ui.stroke(2.5) })
		local function line(y: number, height: number, maxText: number): TextLabel
			return Ui.text({
				Size = UDim2.fromScale(0.94, height),
				Position = UDim2.fromScale(0.5, y),
				AnchorPoint = Vector2.new(0.5, 0),
				ZIndex = 3,
				maxText = maxText,
				Parent = card,
			})
		end
		local name = line(0.03, 0.22, 30)
		name.Text = Math.gateLabel(def.id)
		local desc = line(0.26, 0.24, 18)
		desc.Text = Loc.t("gate_" .. def.id .. "_d")
		desc.TextColor3 = Ui.INK
		local stroke = desc:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke:Destroy()
		end
		local shade = Ui.frame({
			Size = UDim2.fromScale(0.94, 0.19),
			Position = UDim2.fromScale(0.5, 0.515),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Ui.INK,
			ZIndex = 2,
			Parent = card,
		}, { Ui.corner(0.35) })
		local preview = Ui.text({
			RichText = true,
			Size = UDim2.fromScale(0.95, 0.92),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 3,
			maxText = 20,
			Parent = shade,
		})
		local kind = def.id
		local button = Ui.button({
			parent = card,
			text = "",
			size = UDim2.fromScale(0.8, 0.25),
			position = UDim2.fromScale(0.5, 0.97),
			anchor = Vector2.new(0.5, 1),
			z = 3,
			onClick = function()
				on.buy(kind)
			end,
		})
		choices[def.id] = { root = card, preview = preview, button = button }
	end
end

--- El botón de comprar esa puerta.
function Sheets.button(kind: string): GuiObject
	return choices[kind].button.root
end

--- El desglose se vuelve a montar la próxima vez que se pinte.
function Sheets.forget()
	breakdownShown = ""
end

function Sheets.build(gui: Instance, events: Events)
	on = events
	buildCatalog(gui)
	Sheets.breakdown = sheet(gui, "Breakdown", Loc.t("bld_best"))
end

return Sheets
