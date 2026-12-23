--!strict
--[[
	Ventanas propias del juego: peonzas, zonas, álbum, renacer, gemas y el aviso de
	«mientras no estabas». Las comunes (tienda, misiones…) las pone Kit/Common.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnimalArt = require(Shared.Art.AnimalArt)
local Config = require(Shared.Config)
local Economy = require(Shared.Util.Economy)
local Fmt = require(Shared.Kit.Fmt)
local Goals = require(Shared.Goals)
local Loc = require(Shared.Kit.Loc)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Products = require(Shared.Products)
local Species = require(Shared.Species)
local TopArt = require(Shared.Art.TopArt)
local Tops = require(Shared.Tops)
local Zones = require(Shared.Zones)

local Kit = script.Parent.Parent.Kit
local Common = require(Kit.Common)
local Panels = require(Kit.Panels)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Ui = require(Kit.Ui)

local Hud = require(script.Parent.Hud)

local Menus = {}

-- ───────────────────────────── Peonzas ────────────────────────────

local function buildTops(body: Frame)
	local list = Panels.scroller(body, 3, Vector2.new(0.315, 1.05))
	local cards: { { top: Tops.Top, button: Ui.Button, root: Frame } } = {}
	for index, top in Tops.list do
		local color = Color3.fromHex(top.colors[1])
		local root = Ui.frame({
			BackgroundColor3 = Ui.lighter(color, 0.7),
			LayoutOrder = index,
			Parent = list,
		}, { Ui.corner(0.09), Ui.stroke(2.5) })
		Preview.new(TopArt.pieces(top.id), {
			parent = root,
			size = UDim2.fromScale(0.86, 0.42),
			position = UDim2.fromScale(0.5, 0.01),
			anchor = Vector2.new(0.5, 0),
			yaw = 20,
		})
		Ui.text({
			Text = `💪x{Fmt.short(top.power)}`,
			TextColor3 = Ui.YELLOW,
			Size = UDim2.fromScale(0.4, 0.1),
			Position = UDim2.fromScale(0.03, 0.03),
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
			Parent = root,
		})
		Ui.text({
			Text = Loc.t("top_" .. top.id),
			Size = UDim2.fromScale(0.94, 0.13),
			Position = UDim2.fromScale(0.5, 0.43),
			AnchorPoint = Vector2.new(0.5, 0),
			stroke = 2.5,
			maxText = 32,
			Parent = root,
		})
		Ui.text({
			Text = Loc.t("top_" .. top.id .. "_d", { n = Config.Nyx.winsForTop }),
			stroke = false,
			TextColor3 = Ui.INK,
			Size = UDim2.fromScale(0.9, 0.17),
			Position = UDim2.fromScale(0.5, 0.57),
			AnchorPoint = Vector2.new(0.5, 0),
			maxText = 20,
			Parent = root,
		})
		local button = Ui.button({
			parent = root,
			text = "",
			size = UDim2.fromScale(0.84, 0.19),
			position = UDim2.fromScale(0.5, 0.965),
			anchor = Vector2.new(0.5, 1),
			onClick = function()
				local tops = Store.get("tops") or {}
				if tops[top.id] then
					Net.fire("EquipTop", top.id)
					Sfx.play("equip")
				elseif top.how == "starter" then
					Panels.open("shop")
				else
					Net.fire("BuyTop", top.id)
				end
			end,
		})
		cards[index] = { top = top, button = button, root = root }
	end
	local function paint()
		local tops = Store.get("tops") or {}
		local cash, zone = Store.number("cash"), Store.number("zone")
		for _, card in cards do
			local top = card.top
			local button = card.button
			if tops[top.id] then
				local on = Store.get("top") == top.id
				button.setText(Loc.t(if on then "equipped" else "equip"))
				button.setColor(Ui.BLUE)
				button.setEnabled(not on)
			elseif top.how == "nyx" then
				button.setText(Loc.t("needs_nyx", { a = Store.number("nyxWins"), b = Config.Nyx.winsForTop }))
				button.setEnabled(false)
			elseif top.how == "starter" then
				button.setText(Loc.t("in_shop"))
				button.setColor(Ui.YELLOW)
			elseif top.zone > zone then
				local need = Zones[top.zone]
				button.setText(Loc.t("needs_zone", { zone = `{need.icon} {Loc.t("zone_" .. need.id)}` }))
				button.setEnabled(false)
			else
				button.setText("💵 " .. Fmt.cash(top.price))
				button.setColor(Ui.GREEN)
				button.setEnabled(cash >= top.price)
			end
		end
	end
	for _, key in { "tops", "top", "zone", "cash", "nyxWins" } do
		Store.on(key, paint)
	end
end

-- ────────────────────────────── Zonas ─────────────────────────────

local function buildZones(body: Frame)
	local list = Panels.scroller(body)
	local rows: { { button: Ui.Button, title: TextLabel, icons: TextLabel } } = {}
	local home = Panels.row(list, body, 0.17, 0, Ui.lighter(Ui.BLUE, 0.6))
	Ui.text({
		Text = "🏡 " .. Loc.t("home"),
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(0.6, 0.66),
		Position = UDim2.fromScale(0.03, 0.17),
		maxText = 40,
		Parent = home,
	})
	Ui.button({
		parent = home,
		text = Loc.t("go_here"),
		color = Ui.BLUE,
		size = UDim2.fromScale(0.24, 0.72),
		position = UDim2.fromScale(0.98, 0.5),
		anchor = Vector2.new(1, 0.5),
		onClick = function()
			Net.fire("SetStart", 0)
			Panels.close()
		end,
	})
	for index, zone in Zones do
		local row = Panels.row(list, body, 0.17, index, Ui.lighter(zone.ground, 0.45))
		local title = Ui.text({
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.42, 0.66),
			Position = UDim2.fromScale(0.03, 0.17),
			maxText = 40,
			Parent = row,
		})
		local icons = Ui.text({
			Size = UDim2.fromScale(0.26, 0.5),
			Position = UDim2.fromScale(0.46, 0.25),
			maxText = 26,
			Parent = row,
		})
		local button = Ui.button({
			parent = row,
			text = "",
			color = Ui.GREEN,
			size = UDim2.fromScale(0.24, 0.72),
			position = UDim2.fromScale(0.98, 0.5),
			anchor = Vector2.new(1, 0.5),
			onClick = function()
				Net.fire("SetStart", index)
				Panels.close()
			end,
		})
		rows[index] = { button = button, title = title, icons = icons }
	end
	local function paint()
		local reached, start = Store.number("zone"), Store.number("start")
		local seen = Store.get("index") or {}
		for index, row in rows do
			local zone = Zones[index]
			local open = index <= reached
			row.title.Text = if open then `{zone.icon} {Loc.t("zone_" .. zone.id)}` else "🔒 ???"
			local found = 0
			for _, species in Species.byZone[index] do
				if seen[species.id] then
					found += 1
				end
			end
			row.icons.Text = if open then `📖 {found}/{#Species.byZone[index]}` else ""
			row.button.setText(
				if index == start then Loc.t("you_are_here") elseif open then Loc.t("go_here") else Loc.t("locked")
			)
			row.button.setEnabled(open and index ~= start)
		end
	end
	for _, key in { "zone", "start", "index" } do
		Store.on(key, paint)
	end
end

-- ────────────────────────────── Álbum ─────────────────────────────

local function buildIndex(body: Frame)
	local page = 1
	local header = Ui.text({
		Size = UDim2.fromScale(0.94, 0.1),
		Position = UDim2.fromScale(0.5, 0.015),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 32,
		Parent = body,
	})
	local title = Ui.text({
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.6, 0.12),
		Position = UDim2.fromScale(0.5, 0.13),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		maxText = 48,
		Parent = body,
	})
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.97, 0.7),
		Position = UDim2.fromScale(0.5, 0.98),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Parent = body,
	})
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.012, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local cards: { Frame } = {}

	--- puntos encendidos: qué tamaños o acabados has visto
	local function dots(parent: Instance, y: number, icons: { string }, lit: { boolean })
		local width = 0.94 / #icons
		for index, icon in icons do
			Ui.text({
				Text = icon,
				stroke = false,
				TextTransparency = if lit[index] then 0 else 0.8,
				Size = UDim2.fromScale(width, 0.085),
				Position = UDim2.fromScale(0.03 + (index - 1) * width, y),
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
		header.Text = Loc.t("index_count", {
			a = found,
			b = #Species.list,
			c = math.floor((Economy.indexBonus(index) - 1) * 100 + 0.5),
		})
		local zone = Zones[page]
		title.Text = `{zone.icon} {Loc.t("zone_" .. zone.id)}`
		for _, card in cards do
			card:Destroy()
		end
		table.clear(cards)
		local count = #Species.byZone[page]
		for order, species in Species.byZone[page] do
			local seen = index[species.id]
			local color = Ui.RARITY[species.rarity]
			local card = Ui.frame({
				Size = UDim2.fromScale((0.985 - 0.012 * count) / count, 1),
				BackgroundColor3 = if seen then Ui.lighter(color, 0.6) else Ui.SOFT,
				LayoutOrder = order,
				Parent = holder,
			}, { Ui.corner(0.08), Ui.stroke(2.5, if seen then color else Ui.GRAY) })
			-- los secretos ni siquiera enseñan la silueta: que se rumoree
			if seen or species.rarity ~= "Secret" then
				Preview.new(AnimalArt.pieces(species, 1), {
					parent = card,
					size = UDim2.fromScale(0.98, 0.46),
					position = UDim2.fromScale(0.01, 0.02),
					shadow = not seen,
				})
			else
				Ui.text({
					Text = "❓",
					stroke = false,
					Size = UDim2.fromScale(0.8, 0.4),
					Position = UDim2.fromScale(0.1, 0.05),
					Parent = card,
				})
			end
			Ui.text({
				Text = if seen then Loc.t("sp_" .. species.id) else "???",
				Size = UDim2.fromScale(0.94, 0.13),
				Position = UDim2.fromScale(0.03, 0.49),
				maxText = 28,
				Parent = card,
			})
			Ui.text({
				Text = Loc.t("r_" .. species.rarity),
				TextColor3 = if species.rarity == "Secret" then Ui.PINK else color,
				Size = UDim2.fromScale(0.94, 0.1),
				Position = UDim2.fromScale(0.03, 0.62),
				maxText = 22,
				Parent = card,
			})
			local sizes: { boolean }, finishes: { boolean } = {}, {}
			for key in seen or {} do
				local parts = string.split(key, "_")
				sizes[tonumber(parts[1]) or 1] = true
				finishes[tonumber(parts[2]) or 1] = true
			end
			dots(card, 0.76, { "S", "M", "L", "XL" }, sizes)
			local icons: { string } = {}
			for mutation, def in Species.MUTATIONS do
				icons[mutation] = if mutation == 1 then "⚪" else def.icon
			end
			dots(card, 0.88, icons, finishes)
			cards[order] = card
		end
	end
	local function turn(step: number)
		page = (page - 1 + step) % #Zones + 1
		paint()
	end
	Ui.button({
		parent = body,
		text = "◀",
		color = Ui.BLUE,
		size = UDim2.fromScale(0.09, 0.14),
		position = UDim2.fromScale(0.03, 0.12),
		onClick = function()
			turn(-1)
		end,
	})
	Ui.button({
		parent = body,
		text = "▶",
		color = Ui.BLUE,
		size = UDim2.fromScale(0.09, 0.14),
		position = UDim2.fromScale(0.97, 0.12),
		anchor = Vector2.new(1, 0),
		onClick = function()
			turn(1)
		end,
	})
	page = math.max(1, Store.number("start"))
	Store.on("index", paint)
end

-- ───────────────────────────── Renacer ────────────────────────────

local function buildRebirth(body: Frame)
	Ui.text({
		Text = Loc.t("rebirth_t"),
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.92, 0.13),
		Position = UDim2.fromScale(0.5, 0.03),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		maxText = 44,
		Parent = body,
	})
	local gain = Ui.text({
		TextColor3 = Ui.GREEN,
		Size = UDim2.fromScale(0.9, 0.36),
		Position = UDim2.fromScale(0.5, 0.18),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 38,
		Parent = body,
	})
	Ui.text({
		Text = Loc.t("rebirth_keep", { n = Config.Rebirth.keep }),
		stroke = false,
		TextColor3 = Ui.INK,
		Size = UDim2.fromScale(0.9, 0.12),
		Position = UDim2.fromScale(0.5, 0.555),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 24,
		Parent = body,
	})
	local need = Ui.bar({
		parent = body,
		size = UDim2.fromScale(0.8, 0.08),
		position = UDim2.fromScale(0.5, 0.69),
		anchor = Vector2.new(0.5, 0),
		color = Ui.YELLOW,
	})
	local button = Ui.button({
		parent = body,
		text = "",
		color = Ui.RED,
		size = UDim2.fromScale(0.64, 0.17),
		position = UDim2.fromScale(0.5, 0.975),
		anchor = Vector2.new(0.5, 1),
		onClick = function()
			Net.fire("Rebirth")
			Panels.close()
		end,
	})
	local function paint()
		local r = Store.number("rebirths")
		local cfg = Config.Rebirth
		gain.Text = Loc.t("rebirth_gain", {
			a = 1 + cfg.cashStep * r,
			b = 1 + cfg.cashStep * (r + 1),
			c = 1 + cfg.powerStep * r,
			d = 1 + cfg.powerStep * (r + 1),
			g = cfg.gems,
		})
		local zone = Economy.rebirthZone(r)
		local cost = Economy.rebirthCost(r)
		local cash = Store.number("cash")
		if Store.number("zone") < zone then
			local look = Zones[zone]
			need.set(
				Store.number("zone") / zone,
				Loc.t("rebirth_need_zone", { zone = `{look.icon} {Loc.t("zone_" .. look.id)}` })
			)
		else
			need.set(cash / cost, `{Fmt.cash(math.min(cash, cost))} / {Fmt.cash(cost)}`)
		end
		button.setText(Loc.t("rebirth_go", { cash = Fmt.cash(cost) }))
		button.setEnabled(Hud.canRebirth())
	end
	for _, key in { "rebirths", "zone", "cash" } do
		Store.on(key, paint)
	end
end

-- ────────────────────────────── Gemas ─────────────────────────────

local PERKS = {
	{ id = "cash", icon = "💵", color = Ui.GREEN },
	{ id = "power", icon = "💪", color = Ui.RED },
	{ id = "bounty", icon = "🎯", color = Ui.ORANGE },
	{ id = "offline", icon = "🌙", color = Ui.PURPLE },
}

local function buildPerks(body: Frame)
	local rows: { [string]: { level: TextLabel, button: Ui.Button } } = {}
	for index, perk in PERKS do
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
		local gems = Store.number("gems")
		for id, row in rows do
			local level = perks[id]
			row.level.Text = Loc.t("level_n", { n = level })
			if level >= (Config.Perks :: any)[id].max then
				row.button.setText(Loc.t("max"))
				row.button.setEnabled(false)
			else
				local cost = Economy.perkCost(id, level)
				row.button.setText("💎 " .. tostring(cost))
				row.button.setEnabled(gems >= cost)
			end
		end
	end
	Store.on("perks", paint)
	Store.on("gems", paint)
end

-- ──────────────────────── Mientras no estabas ─────────────────────

local function buildOffline(body: Frame)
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

local LOOKS: { [string]: Common.ItemLook } = {
	x2cash = { icon = "💵", color = Ui.GREEN },
	x2power = { icon = "💪", color = Ui.RED },
	fast = { icon = "⏩", color = Ui.BLUE },
	pens = { icon = "🏡", color = Ui.TEAL },
	vip = { icon = "👑", color = Ui.YELLOW },
	starter = { icon = "🎁", color = Ui.PINK },
	server2x = { icon = "🎉", color = Ui.PURPLE },
	power15 = { icon = "⚡", color = Ui.ORANGE },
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
			if reward.kind == "top" then
				local top = Tops.byId[reward.id or ""]
				return {
					icon = if top then top.icon else "🌀",
					text = Loc.t("top_" .. (reward.id or "")),
					color = Ui.BLUE,
				}
			elseif reward.kind == "pet" then
				local parts = string.split(reward.id or "", "/")
				return {
					icon = "🐾",
					text = Names.pet(parts[1], tonumber(parts[2]) or 1, tonumber(parts[3]) or 1),
					color = Ui.ORANGE,
				}
			elseif reward.kind == "server" then
				return { icon = "🎉", text = Loc.t("prod_server2x"), color = Ui.PURPLE }
			end
			return nil
		end,
	})
	Panels.add({
		name = "tops",
		title = function()
			return Loc.t("tops")
		end,
		color = Ui.BLUE,
		size = Vector2.new(0.7, 0.86),
		build = buildTops,
	})
	Panels.add({
		name = "zones",
		title = function()
			return Loc.t("zones")
		end,
		color = Ui.GREEN,
		size = Vector2.new(0.52, 0.82),
		build = buildZones,
	})
	Panels.add({
		name = "index",
		title = function()
			return Loc.t("index")
		end,
		color = Ui.PURPLE,
		size = Vector2.new(0.76, 0.84),
		build = buildIndex,
	})
	Panels.add({
		name = "rebirth",
		title = function()
			return Loc.t("rebirth")
		end,
		color = Ui.RED,
		size = Vector2.new(0.52, 0.78),
		build = buildRebirth,
	})
	Panels.add({
		name = "perks",
		title = function()
			return "💎 " .. Loc.t("perks")
		end,
		color = Ui.TEAL,
		size = Vector2.new(0.56, 0.76),
		build = buildPerks,
	})
	Panels.add({
		name = "offline",
		title = function()
			return Loc.t("offline")
		end,
		color = Ui.PURPLE,
		size = Vector2.new(0.46, 0.5),
		build = buildOffline,
	})
	-- al entrar: primero lo ganado sin estar; si no, el premio diario
	Store.Loaded:Connect(function()
		task.wait(1.5)
		if Store.get("offline") then
			Panels.open("offline")
		elseif Store.number("launches") > 5 then
			local daily = Store.get("daily")
			if daily and daily.ready then
				Panels.open("daily")
			end
		end
	end)
end

return Menus
