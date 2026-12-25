--!strict
--[[
	Ventanas propias del juego: álbum de coches, circuitos, renacer, ventajas y el aviso
	de «mientras no estabas». Las comunes (tienda, misiones…) las pone Kit/Common.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CarArt = require(Shared.Art.CarArt)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Gates = require(Shared.Gates)
local Goals = require(Shared.Goals)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Products = require(Shared.Products)
local TrackPath = require(Shared.Util.TrackPath)
local Tracks = require(Shared.Tracks)

local Kit = script.Parent.Parent.Kit
local Common = require(Kit.Common)
local Extras = require(Kit.Extras)
local Panels = require(Kit.Panels)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Hud = require(script.Parent.Hud)

local Menus = {}

--- Texto oscuro y sin contorno, para leer sobre fondos claros.
local function ink(props: { [string]: any }): TextLabel
	props.stroke = false
	props.TextColor3 = props.TextColor3 or Ui.INK
	return Ui.text(props)
end

-- ────────────────────────────── Álbum ─────────────────────────────

local function buildIndex(body: Frame)
	local page = 1
	local header = ink({
		Size = UDim2.fromScale(0.94, 0.085),
		Position = UDim2.fromScale(0.5, 0.012),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 30,
		Parent = body,
	})
	ink({
		Text = Loc.t("alb_new"),
		TextColor3 = Ui.darker(Ui.PURPLE, 0.25),
		Size = UDim2.fromScale(0.94, 0.06),
		Position = UDim2.fromScale(0.5, 0.095),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 20,
		Parent = body,
	})
	local title = Ui.text({
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.6, 0.11),
		Position = UDim2.fromScale(0.5, 0.16),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		maxText = 44,
		Parent = body,
	})
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.97, 0.7),
		Position = UDim2.fromScale(0.5, 0.985),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Parent = body,
	})
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromScale(0.322, 0.485),
		CellPadding = UDim2.fromScale(0.014, 0.03),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local cards: { Frame } = {}

	--- marcas encendidas: qué tamaños o acabados has visto
	local function dots(parent: Instance, y: number, icons: { string }, lit: { boolean })
		local width = 0.52 / #icons
		for index, icon in icons do
			ink({
				Text = icon,
				TextTransparency = if lit[index] then 0 else 0.82,
				Size = UDim2.fromScale(width, 0.26),
				Position = UDim2.fromScale(0.465 + (index - 1) * width, y),
				Parent = parent,
			})
		end
	end

	local function paint()
		local index = Store.get("index") or {}
		local found = 0
		for _ in index do
			found += 1
		end
		header.Text = Loc.t("alb_count", {
			a = found,
			b = #Cars.list,
			c = math.floor((Economy.indexBonus(index) - 1) * 100 + 0.5),
		})
		local rarity = Cars.RARITIES[page]
		title.Text = Loc.t("r_" .. rarity)
		title.TextColor3 = if rarity == "Secret" then Ui.PINK else Ui.RARITY[rarity]
		for _, card in cards do
			card:Destroy()
		end
		table.clear(cards)
		for order, car in Cars.byRarity[rarity] do
			local seen = index[car.id]
			local color = Ui.RARITY[rarity]
			local card = Ui.frame({
				BackgroundColor3 = if seen then Ui.lighter(color, 0.68) else Ui.SOFT,
				LayoutOrder = order,
				Parent = holder,
			}, { Ui.corner(0.1), Ui.stroke(2.5, if seen then color else Ui.GRAY) })
			-- los secretos ni siquiera enseñan la silueta: que se rumoree
			if seen or rarity ~= "Secret" then
				Preview.new(CarArt.pieces(car.id, 1), {
					parent = card,
					size = UDim2.fromScale(0.46, 0.96),
					position = UDim2.fromScale(0.005, 0.02),
					shadow = not seen,
					yaw = 40,
				})
			else
				ink({
					Text = "❓",
					Size = UDim2.fromScale(0.42, 0.6),
					Position = UDim2.fromScale(0.02, 0.2),
					Parent = card,
				})
			end
			ink({
				Text = if seen then Loc.t("car_" .. car.id) else "???",
				Size = UDim2.fromScale(0.52, 0.36),
				Position = UDim2.fromScale(0.465, 0.05),
				maxText = 24,
				Parent = card,
			})
			if car.id == Cars.SPECIAL.nyx then
				-- no tiene tamaños ni acabados: su regla y, si falta, cómo ganarlo
				ink({
					Text = Loc.t("car_nyx_rule"),
					Size = UDim2.fromScale(0.52, if seen then 0.45 else 0.27),
					Position = UDim2.fromScale(0.465, if seen then 0.48 else 0.43),
					maxText = 22,
					Parent = card,
				})
				if not seen then
					ink({
						Text = "🏁 " .. Loc.t("alb_nyx", { a = Store.number("nyxWins"), b = Config.Race.winsForCar }),
						TextColor3 = Ui.darker(Ui.PURPLE, 0.3),
						Size = UDim2.fromScale(0.52, 0.26),
						Position = UDim2.fromScale(0.465, 0.71),
						maxText = 22,
						Parent = card,
					})
				end
			else
				local sizes: { boolean }, finishes: { boolean } = {}, {}
				for key in seen or {} do
					local parts = string.split(key, "_")
					sizes[tonumber(parts[1]) or 1] = true
					finishes[tonumber(parts[2]) or 1] = true
				end
				dots(card, 0.43, { "S", "M", "L", "XL" }, sizes)
				local icons: { string } = {}
				for mutation, def in Cars.MUTATIONS do
					icons[mutation] = if mutation == 1 then "⚪" else def.icon
				end
				dots(card, 0.71, icons, finishes)
			end
			cards[order] = card
		end
	end
	local function turn(step: number)
		page = (page - 1 + step) % #Cars.RARITIES + 1
		paint()
	end
	local function arrow(text: string, step: number, x: number)
		Ui.button({
			parent = body,
			text = text,
			color = Ui.BLUE,
			size = UDim2.fromScale(0.12, 0.12),
			position = UDim2.fromScale(x, 0.155),
			onClick = function()
				turn(step)
			end,
		})
	end
	arrow("◀", -1, 0.03)
	arrow("▶", 1, 0.85)
	Store.on("index", paint)
end

-- ───────────────────────────── Circuitos ──────────────────────────

--- proporción del recuadro donde se dibuja cada planta
local MAP_ASPECT = 1.35

--- La planta del circuito, vista desde arriba con la meta abajo (como se ve jugando).
local function drawPlan(parent: Instance, index: number)
	local track = Tracks[index]
	local path = TrackPath.get(index)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, frame in path.frames do
		low = low:Min(frame.Position)
		high = high:Max(frame.Position)
	end
	local center = (low + high) / 2
	local wide = math.max(high.X - low.X + 8, (high.Z - low.Z + 8) * MAP_ASPECT)
	local tall = wide / MAP_ASPECT
	local function point(position: Vector3): Vector2
		return Vector2.new(0.5 - (position.X - center.X) / wide, 0.5 - (position.Z - center.Z) / tall)
	end
	local road = Color3.fromHex(track.road)
	local top = math.max(high.Y - low.Y, 1)
	local every = 4
	local count = #path.frames
	for k = 1, count, every do
		local a = path.frames[k].Position
		local b = path.frames[(k + every - 1) % count + 1].Position
		local from, to = point(a), point(b)
		local delta = Vector2.new((to.X - from.X) * wide, (to.Y - from.Y) * tall)
		-- lo alto, más claro: así se ven los puentes
		local lift = (a.Y - low.Y) / top
		Ui.frame({
			Size = UDim2.fromScale((delta.Magnitude + 3.6) / wide, 5.2 / tall),
			Position = UDim2.fromScale((from.X + to.X) / 2, (from.Y + to.Y) / 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = math.deg(math.atan2(delta.Y, delta.X)),
			BackgroundColor3 = road:Lerp(Ui.WHITE, lift * 0.5),
			ZIndex = 2 + math.floor(lift * 3),
			Parent = parent,
		}, { Ui.corner(0.5) })
	end
	local function mark(at: Vector2, icon: string)
		Ui.text({
			Text = icon,
			stroke = false,
			Size = UDim2.fromScale(0.2, 0.26),
			Position = UDim2.fromScale(at.X, at.Y),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 7,
			Parent = parent,
		})
	end
	mark(point(path.frames[1].Position), "🏁")
	for _, stunt in path.stunts do
		mark(point(TrackPath.at(path, stunt.s).Position), if stunt.kind == "loop" then "➰" else "🌀")
	end
end

local function buildTracks(body: Frame)
	local list = Panels.scroller(body, 3, Vector2.new(0.318, 1.04))
	type Row = { button: Ui.Button, stunts: TextLabel, root: Frame }
	local rows: { Row } = {}
	for index, track in Tracks do
		local root = Ui.frame({
			BackgroundColor3 = Color3.fromHex(track.rug),
			LayoutOrder = index,
			Parent = list,
		}, { Ui.corner(0.09), Ui.stroke(2.5) })
		Ui.text({
			Text = `{track.icon} {Loc.t("track_" .. track.id)}`,
			Size = UDim2.fromScale(0.95, 0.14),
			Position = UDim2.fromScale(0.5, 0.015),
			AnchorPoint = Vector2.new(0.5, 0),
			stroke = 2.5,
			maxText = 28,
			Parent = root,
		})
		local map = Ui.frame({
			Size = UDim2.fromScale(0.94, 0.5),
			Position = UDim2.fromScale(0.5, 0.165),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Parent = root,
		}, { Ui.aspect(MAP_ASPECT) })
		drawPlan(map, index)
		local stunts = ink({
			Size = UDim2.fromScale(0.95, 0.13),
			Position = UDim2.fromScale(0.5, 0.665),
			AnchorPoint = Vector2.new(0.5, 0),
			maxText = 20,
			Parent = root,
		})
		local button = Ui.button({
			parent = root,
			text = "",
			size = UDim2.fromScale(0.86, 0.19),
			position = UDim2.fromScale(0.5, 0.975),
			anchor = Vector2.new(0.5, 1),
			onClick = function()
				Net.fire("SetLayout", index)
				Sfx.play("equip")
				Panels.close()
			end,
		})
		rows[index] = { button = button, stunts = stunts, root = root }
	end
	local function paint()
		local open = Economy.layouts(Store.number("rebirths"))
		local mine = math.max(1, Store.number("layout"))
		local up = Store.get("up")
		local speed = Config.Lap.speed
			* Economy.upgradeValue("speed", if up then up.speed else 0)
			* LapSim.speed(Store.get("gates") or {})
		for index, row in rows do
			if index > open then
				row.button.setText(Loc.t("trk_locked", { n = index - 1 }))
				row.button.setEnabled(false)
			else
				row.button.setEnabled(index ~= mine)
				row.button.setColor(Ui.GREEN)
				row.button.setText(Loc.t(if index == mine then "trk_using" else "trk_use"))
			end
			local stunts = TrackPath.get(index).stunts
			local needs: { string } = {}
			local slow = false
			for _, stunt in stunts do
				slow = slow or speed * Config.Lap.kmh < stunt.need
				table.insert(needs, `{if stunt.kind == "loop" then "➰" else "🌀"} {stunt.need}`)
			end
			-- con dos piruetas no caben los premios: se leen las velocidades
			if #stunts == 0 then
				row.stunts.Text = Loc.t("trk_flat")
			elseif #stunts == 1 then
				row.stunts.Text = Loc.t("trk_stunt", {
					icon = if stunts[1].kind == "loop" then "➰" else "🌀",
					kmh = stunts[1].need,
					b = stunts[1].bonus,
				})
			else
				row.stunts.Text = table.concat(needs, "  ") .. " km/h"
			end
			row.stunts.TextColor3 = if slow and index <= open then Ui.darker(Ui.RED, 0.3) else Ui.INK
		end
	end
	for _, key in { "rebirths", "layout", "up", "gates" } do
		Store.on(key, paint)
	end
end

-- ───────────────────────────── Renacer ────────────────────────────

local function buildRebirth(body: Frame)
	ink({
		Text = Loc.t("rb_title"),
		FontFace = Ui.TITLE,
		TextColor3 = Ui.darker(Ui.RED, 0.15),
		Size = UDim2.fromScale(0.94, 0.09),
		Position = UDim2.fromScale(0.5, 0.015),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 34,
		Parent = body,
	})
	local function column(x: number, title: string, color: Color3): Frame
		local root = Ui.frame({
			Size = UDim2.fromScale(0.475, 0.52),
			Position = UDim2.fromScale(x, 0.115),
			BackgroundColor3 = Ui.lighter(color, 0.75),
			Parent = body,
		}, { Ui.corner(0.08), Ui.stroke(2.5, color) })
		Ui.text({
			Text = title,
			FontFace = Ui.TITLE,
			TextColor3 = color,
			Size = UDim2.fromScale(0.94, 0.15),
			Position = UDim2.fromScale(0.5, 0.02),
			AnchorPoint = Vector2.new(0.5, 0),
			stroke = 2.5,
			maxText = 30,
			Parent = root,
		})
		local list = Ui.frame({
			Size = UDim2.fromScale(0.92, 0.8),
			Position = UDim2.fromScale(0.5, 0.18),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Parent = root,
		})
		Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
		return list
	end
	local lose = column(0.018, Loc.t("rb_lose"), Ui.RED)
	local get = column(0.507, Loc.t("rb_get"), Ui.darker(Ui.GREEN, 0.2))
	local function lines(list: Frame): { TextLabel }
		local all: { TextLabel } = {}
		for index = 1, 5 do
			all[index] = ink({
				Size = UDim2.fromScale(1, 0.2),
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = index,
				maxText = 22,
				Parent = list,
			})
		end
		return all
	end
	local lost, won = lines(lose), lines(get)
	ink({
		Text = `{Loc.t("rb_keep")}: {Loc.t("rb_keep_all")}`,
		TextColor3 = Ui.darker(Ui.BLUE, 0.35),
		Size = UDim2.fromScale(0.95, 0.085),
		Position = UDim2.fromScale(0.5, 0.645),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 22,
		Parent = body,
	})
	local need = Ui.bar({
		parent = body,
		size = UDim2.fromScale(0.8, 0.075),
		position = UDim2.fromScale(0.5, 0.74),
		anchor = Vector2.new(0.5, 0),
		color = Ui.GREEN,
	})
	local sure = false
	local paint: () -> ()
	local button = Ui.button({
		parent = body,
		text = "",
		color = Ui.RED,
		size = UDim2.fromScale(0.66, 0.155),
		position = UDim2.fromScale(0.5, 0.985),
		anchor = Vector2.new(0.5, 1),
		onClick = function()
			if not sure then
				-- se pierde mucho: dos toques
				sure = true
				paint()
				task.delay(3, function()
					sure = false
					paint()
				end)
				return
			end
			sure = false
			Net.fire("Rebirth")
			Sfx.play("jackpot")
			Panels.close()
		end,
	})
	paint = function()
		local r = Store.number("rebirths")
		local cfg = Config.Rebirth
		local losing = {
			"💵 " .. Loc.t("rb_lose_cash"),
			"⚙️ " .. Loc.t("rb_lose_up"),
			"🧩 " .. Loc.t("rb_lose_gates"),
			"🚗 " .. Loc.t("rb_lose_cars", { n = cfg.keep }),
			"🏷️ " .. Loc.t("rb_lose_price", { n = cfg.prices }),
		}
		for index, label in lost do
			label.Text = losing[index]
		end
		local winning: { string } = {
			"💵 " .. Loc.t("rb_get_cash", { a = 1 + cfg.cashStep * r, b = 1 + cfg.cashStep * (r + 1) }),
		}
		if Config.Gates.slots + r < Config.Gates.maxSlots then
			table.insert(winning, "🧩 " .. Loc.t("rb_get_slot"))
		end
		if r + 2 <= #Tracks then
			local track = Tracks[r + 2]
			table.insert(winning, `{track.icon} {Loc.t("rb_get_track", { name = Loc.t("track_" .. track.id) })}`)
		end
		local fresh: { string } = {}
		for _, gate in Gates.list do
			if gate.rebirths == r + 1 then
				table.insert(fresh, `{gate.icon} {Loc.t("gate_" .. gate.id)}`)
			end
		end
		if #fresh > 0 then
			table.insert(winning, Loc.t("rb_get_gates", { list = table.concat(fresh, ", ") }))
		end
		table.insert(winning, "💎 " .. Loc.t("rb_get_gems", { n = cfg.gems }))
		for index, label in won do
			label.Text = winning[index] or ""
		end
		local cost = Economy.rebirthCost(r)
		local cash = Store.number("cash")
		if r >= cfg.max then
			need.set(1, Loc.t("rb_max"))
			button.setText(Loc.t("max"))
			button.setEnabled(false)
			return
		end
		need.set(cash / cost, `{Fmt.cash(math.min(cash, cost))} / {Fmt.cash(cost)}`)
		button.setEnabled(Hud.canRebirth())
		button.setColor(if sure then Ui.ORANGE else Ui.RED)
		button.setText(if sure then Loc.t("rb_sure") else Loc.t("rb_go", { cash = Fmt.cash(cost) }))
	end
	for _, key in { "rebirths", "cash" } do
		Store.on(key, function()
			paint()
		end)
	end
end

local PERKS: { Extras.Perk } = {
	{ id = "cash", icon = "💵", color = Ui.GREEN },
	{ id = "turbo", icon = "⚡", color = Ui.ORANGE },
	{ id = "sale", icon = "🏷️", color = Ui.PINK },
	{ id = "offline", icon = "🌙", color = Ui.PURPLE },
}

local LOOKS: { [string]: Common.ItemLook } = {
	x2cash = { icon = "💵", color = Ui.GREEN },
	fast = { icon = "⏩", color = Ui.BLUE },
	nitro = { icon = "🔥", color = Ui.ORANGE },
	spots = { icon = "🚗", color = Ui.TEAL },
	vip = { icon = "👑", color = Ui.YELLOW },
	starter = { icon = "🎁", color = Ui.PINK },
	server2x = { icon = "🎉", color = Ui.PURPLE },
	speed15 = { icon = "💨", color = Ui.BLUE },
	cash_s = { icon = "🪙", color = Ui.GREEN },
	cash_m = { icon = "🐷", color = Ui.GREEN },
	cash_l = { icon = "💰", color = Ui.GREEN },
	gems_s = { icon = "💎", color = Ui.TEAL },
	gems_l = { icon = "💎", color = Ui.BLUE },
}

function Menus.start()
	Common.start({
		author = Config.AUTHOR,
		catalog = Products,
		looks = LOOKS,
		days = Goals.days,
		gifts = Goals.gifts,
		quests = Goals.quests :: any,
		cashTarget = Hud.cashTarget,
		describe = function(reward: Common.Reward): Common.View?
			if reward.kind == "car" then
				local parts = string.split(reward.id or "", "/")
				local id = if Cars.byId[parts[1]] then parts[1] else "duck"
				return {
					icon = "🚗",
					text = Names.car(id, tonumber(parts[2]) or 1, tonumber(parts[3]) or 1),
					color = Ui.ORANGE,
				}
			elseif reward.kind == "server" then
				return { icon = "🎉", text = Loc.t("prod_server2x"), color = Ui.PURPLE }
			end
			return nil
		end,
	})
	Panels.add({
		name = "index",
		title = function()
			return Loc.t("index")
		end,
		color = Ui.PURPLE,
		size = Vector2.new(0.78, 0.9),
		build = buildIndex,
	})
	Panels.add({
		name = "tracks",
		title = function()
			return Loc.t("tracks")
		end,
		color = Ui.BLUE,
		size = Vector2.new(0.76, 0.86),
		build = buildTracks,
	})
	Panels.add({
		name = "rebirth",
		title = function()
			return Loc.t("rebirth")
		end,
		color = Ui.RED,
		size = Vector2.new(0.72, 0.9),
		build = buildRebirth,
	})
	Extras.perks(PERKS, function(id: string, level: number): number?
		return if level < (Config.Perks :: any)[id].max then Economy.perkCost(id, level) else nil
	end)
	Extras.offline(function(): boolean
		return Store.number("step") >= #Goals.steps
	end)
end

return Menus
