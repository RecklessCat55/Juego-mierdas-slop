--!strict
--[[
	Ventanas comunes a los dos juegos: tienda, misiones, diario, regalos, ajustes
	con códigos, e invitar. Cada juego sólo aporta su catálogo, sus iconos y cómo
	se describe un premio.
]]

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Fmt = require(ReplicatedStorage.Shared.Kit.Fmt)
local Loc = require(ReplicatedStorage.Shared.Kit.Loc)
local Net = require(ReplicatedStorage.Shared.Kit.Net)

local Fx = require(script.Parent.Fx)
local Panels = require(script.Parent.Panels)
local Sfx = require(script.Parent.Sfx)
local Store = require(script.Parent.Store)
local Toast = require(script.Parent.Toast)
local Ui = require(script.Parent.Ui)

export type Reward = { kind: string, n: number?, id: string?, min: number? }
export type View = { icon: string, text: string, color: Color3 }
export type ItemLook = { icon: string, color: Color3 }
export type Config = {
	author: string,
	catalog: {
		passes: { [string]: { price: number, order: number } },
		products: {
			[string]: { price: number, order: number, rewards: { Reward }, once: boolean?, ad: boolean? },
		},
		ids: { passes: { [string]: number }, products: { [string]: number } },
	},
	looks: { [string]: ItemLook },
	days: { Reward },
	gifts: { { minutes: number, reward: Reward } },
	quests: { { id: string, reward: Reward } },
	--- Premios propios del juego (los comunes ya están resueltos)
	describe: ((reward: Reward, detail: any) -> View?)?,
	--- Elemento al que vuelan las monedas
	cashTarget: () -> GuiObject?,
}

local Common = {}

local ROBUX = utf8.char(0xE002)
local config: Config
local prices: { [string]: number } = {}

--- Icono, texto y color de un premio. `detail` es lo que dijo el servidor.
function Common.describe(reward: Reward, detail: any?): View
	if config.describe then
		local own = config.describe(reward, detail)
		if own then
			return own
		end
	end
	if reward.kind == "cash" then
		local minutes = reward.n or 1
		local amount = if type(detail) == "number"
			then detail
			-- `base`, no `cps`: los premios por minutos no llevan pases ni potenciadores
			else math.floor(math.max(reward.min or 50 * minutes, Store.number("base") * 60 * minutes))
		return { icon = "💵", text = Fmt.cash(amount), color = Ui.GREEN }
	elseif reward.kind == "gems" then
		local n = if type(detail) == "number" then detail else reward.n or 1
		return { icon = "💎", text = Loc.t("gems_n", { n = Fmt.short(n) }), color = Ui.TEAL }
	elseif reward.kind == "boost" then
		local id = reward.id or "x2cash"
		return {
			icon = "⚡",
			text = Loc.t("boost_n", { what = Loc.t("boost_" .. id), t = Fmt.span(reward.n or 300) }),
			color = Ui.YELLOW,
		}
	elseif reward.kind == "pass" then
		return { icon = "⭐", text = Loc.t("pass_" .. (reward.id or "")), color = Ui.PURPLE }
	end
	return { icon = "🎁", text = reward.kind, color = Ui.PINK }
end

-- ───────────────────────────── Tienda ─────────────────────────────

type Card = { button: Ui.Button, key: string, isPass: boolean, price: number }

local function priceText(card: Card): string
	return ROBUX .. " " .. tostring(prices[card.key] or card.price)
end

local function paintCard(card: Card)
	if card.isPass then
		local passes = Store.get("passes") or {}
		local has = passes[card.key] == true
		card.button.setText(if has then Loc.t("owned") else priceText(card))
		card.button.setEnabled(not has)
	else
		card.button.setText(priceText(card))
	end
end

--- El precio puede variar por país (precios regionales): se pregunta a Roblox.
local function fetchPrices(cards: { Card })
	for _, card in cards do
		local ids = if card.isPass then config.catalog.ids.passes else config.catalog.ids.products
		local id = ids[card.key] or 0
		if id > 0 then
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(
						id,
						if card.isPass then Enum.InfoType.GamePass else Enum.InfoType.Product
					)
				end)
				if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
					prices[card.key] = info.PriceInRobux
					paintCard(card)
				end
			end)
		end
	end
end

local function buildShop(body: Frame)
	local list = Panels.scroller(body, 3, Vector2.new(0.315, 1.02))
	local cards: { Card } = {}
	type Entry = { key: string, price: number, order: number, isPass: boolean, once: boolean }
	local entries: { Entry } = {}
	for key, pass in config.catalog.passes do
		table.insert(entries, { key = key, price = pass.price, order = pass.order, isPass = true, once = false })
	end
	for key, product in config.catalog.products do
		if not product.ad then
			table.insert(entries, {
				key = key,
				price = product.price,
				order = product.order,
				isPass = false,
				once = product.once == true,
			})
		end
	end
	table.sort(entries, function(a: Entry, b: Entry)
		return a.order < b.order
	end)
	for index, entry in entries do
		local look = config.looks[entry.key] or { icon = "🎁", color = Ui.BLUE }
		local prefix = if entry.isPass then "pass_" else "prod_"
		local root = Ui.frame({
			BackgroundColor3 = Ui.lighter(look.color, 0.72),
			LayoutOrder = index,
			Parent = list,
		}, { Ui.corner(0.09), Ui.stroke(2.5) })
		Ui.text({
			Text = look.icon,
			stroke = false,
			Size = UDim2.fromScale(0.6, 0.34),
			Position = UDim2.fromScale(0.5, 0.03),
			AnchorPoint = Vector2.new(0.5, 0),
			maxText = 90,
			Parent = root,
		})
		Ui.text({
			Text = Loc.t(prefix .. entry.key),
			Size = UDim2.fromScale(0.94, 0.15),
			Position = UDim2.fromScale(0.5, 0.375),
			AnchorPoint = Vector2.new(0.5, 0),
			TextColor3 = Ui.WHITE,
			stroke = 2.5,
			maxText = 34,
			Parent = root,
		})
		Ui.text({
			Text = Loc.t(prefix .. entry.key .. "_d"),
			stroke = false,
			TextColor3 = Ui.INK,
			Size = UDim2.fromScale(0.9, 0.18),
			Position = UDim2.fromScale(0.5, 0.54),
			AnchorPoint = Vector2.new(0.5, 0),
			maxText = 20,
			Parent = root,
		})
		if entry.once then
			Ui.text({
				Text = Loc.t("best_value"),
				BackgroundTransparency = 0,
				BackgroundColor3 = Ui.RED,
				Size = UDim2.fromScale(0.62, 0.1),
				Position = UDim2.fromScale(0.02, -0.03),
				Rotation = -4,
				ZIndex = 4,
				maxText = 18,
				Parent = root,
			})
		end
		local card: Card
		local button = Ui.button({
			parent = root,
			text = "",
			color = Ui.GREEN,
			size = UDim2.fromScale(0.82, 0.2),
			position = UDim2.fromScale(0.5, 0.965),
			anchor = Vector2.new(0.5, 1),
			onClick = function()
				Net.fire(if entry.isPass then "BuyPass" else "BuyProduct", entry.key)
			end,
		})
		card = { button = button, key = entry.key, isPass = entry.isPass, price = entry.price }
		table.insert(cards, card)
		paintCard(card)
		if entry.once then
			Store.on("once", function(once: { [string]: boolean })
				root.Visible = not once[entry.key]
			end)
		end
	end
	Store.on("passes", function()
		for _, card in cards do
			paintCard(card)
		end
	end)
	fetchPrices(cards)
end

-- ──────────────────────────── Misiones ────────────────────────────

local function buildQuests(body: Frame)
	local rows: { { title: TextLabel, bar: any, reward: TextLabel, button: Ui.Button, root: Frame } } = {}
	for index = 1, 3 do
		local root = Ui.frame({
			Size = UDim2.fromScale(0.95, 0.29),
			Position = UDim2.fromScale(0.5, 0.035 + (index - 1) * 0.32),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Ui.CARD,
			Parent = body,
		}, { Ui.corner(0.14), Ui.stroke(2.5) })
		local title = Ui.text({
			Size = UDim2.fromScale(0.62, 0.36),
			Position = UDim2.fromScale(0.03, 0.08),
			TextXAlignment = Enum.TextXAlignment.Left,
			maxText = 34,
			Parent = root,
		})
		local bar = Ui.bar({
			parent = root,
			size = UDim2.fromScale(0.62, 0.3),
			position = UDim2.fromScale(0.03, 0.55),
			color = Ui.GREEN,
		})
		local reward = Ui.text({
			Size = UDim2.fromScale(0.29, 0.36),
			Position = UDim2.fromScale(0.68, 0.08),
			TextColor3 = Ui.YELLOW,
			maxText = 28,
			Parent = root,
		})
		local button = Ui.button({
			parent = root,
			text = Loc.t("claim"),
			color = Ui.YELLOW,
			size = UDim2.fromScale(0.27, 0.46),
			position = UDim2.fromScale(0.69, 0.48),
			onClick = function()
				Net.fire("ClaimQuest", index)
			end,
		})
		rows[index] = { title = title, bar = bar, reward = reward, button = button, root = root }
	end
	local rewards: { [string]: Reward } = {}
	for _, quest in config.quests do
		rewards[quest.id] = quest.reward
	end
	Store.on("quests", function(active: { { id: string, goal: number, have: number } })
		for index, row in rows do
			local quest = active[index]
			row.root.Visible = quest ~= nil
			if quest then
				local view = Common.describe(rewards[quest.id] or { kind = "cash", n = 1 })
				row.title.Text = Loc.t("quest_" .. quest.id, { n = Fmt.short(quest.goal) })
				row.bar.set(quest.have / quest.goal, `{Fmt.short(quest.have)}/{Fmt.short(quest.goal)}`)
				row.reward.Text = `{view.icon} {view.text}`
				row.button.setEnabled(quest.have >= quest.goal)
			end
		end
	end)
end

-- ─────────────────────── Diario y regalos ─────────────────────────

local function rewardCard(
	parent: Instance,
	order: number
): { root: Frame, top: TextLabel, icon: TextLabel, text: TextLabel }
	local root = Ui.frame({ BackgroundColor3 = Ui.CARD, LayoutOrder = order, Parent = parent }, {
		Ui.corner(0.12),
		Ui.stroke(2.5),
	})
	local top = Ui.text({
		Size = UDim2.fromScale(0.94, 0.22),
		Position = UDim2.fromScale(0.5, 0.03),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 24,
		Parent = root,
	})
	local icon = Ui.text({
		stroke = false,
		Size = UDim2.fromScale(0.7, 0.42),
		Position = UDim2.fromScale(0.5, 0.26),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 70,
		Parent = root,
	})
	local text = Ui.text({
		Size = UDim2.fromScale(0.92, 0.24),
		Position = UDim2.fromScale(0.5, 0.97),
		AnchorPoint = Vector2.new(0.5, 1),
		maxText = 24,
		Parent = root,
	})
	return { root = root, top = top, icon = icon, text = text }
end

local function buildDaily(body: Frame)
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.96, 0.72),
		Position = UDim2.fromScale(0.5, 0.03),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = body,
	})
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromScale(0.235, 0.47),
		CellPadding = UDim2.fromScale(0.018, 0.04),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local cards = {}
	for index, reward in config.days do
		local card = rewardCard(holder, index)
		local view = Common.describe(reward)
		card.top.Text = Loc.t("day_n", { n = index })
		card.icon.Text = view.icon
		card.text.Text = view.text
		cards[index] = card
	end
	local button = Ui.button({
		parent = body,
		text = Loc.t("claim"),
		color = Ui.GREEN,
		size = UDim2.fromScale(0.4, 0.17),
		position = UDim2.fromScale(0.5, 0.97),
		anchor = Vector2.new(0.5, 1),
		onClick = function()
			Net.fire("ClaimDaily")
		end,
	})
	Store.on("daily", function(daily: { ready: boolean, day: number, streak: number })
		for index, card in cards do
			local view = Common.describe(config.days[index])
			local isNext = index == daily.day
			local past = index < daily.day
			card.text.Text = view.text
			card.root.BackgroundColor3 = if past
				then Ui.lighter(Ui.GREEN, 0.55)
				elseif isNext then Ui.lighter(Ui.YELLOW, 0.35)
				else Ui.SOFT
			card.icon.Text = if past then "✅" else view.icon
		end
		button.setEnabled(daily.ready)
		button.setText(if daily.ready then Loc.t("claim") else Loc.t("claimed"))
	end)
end

local function buildGifts(body: Frame)
	local holder = Ui.frame({
		Size = UDim2.fromScale(0.96, 0.94),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = body,
	})
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromScale(0.235, 0.47),
		CellPadding = UDim2.fromScale(0.018, 0.04),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local cards = {}
	for index, gift in config.gifts do
		local card = rewardCard(holder, index)
		local view = Common.describe(gift.reward)
		card.icon.Text = view.icon
		card.text.Text = view.text
		cards[index] = card
		local hit = Ui.new("TextButton", {
			Text = "",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			Parent = card.root,
		})
		hit.Activated:Connect(function()
			Net.fire("ClaimGift")
		end)
	end
	local function paint()
		local state = Store.get("gifts")
		if not state then
			return
		end
		for index, card in cards do
			local gift = config.gifts[index]
			local left = gift.minutes * 60 - state.secs
			if index <= state.claimed then
				card.top.Text = Loc.t("claimed")
				card.icon.Text = "✅"
				card.root.BackgroundColor3 = Ui.lighter(Ui.GREEN, 0.55)
			else
				local isReady = left <= 0
				card.top.Text = if isReady then Loc.t("ready") else Fmt.clock(left)
				card.icon.Text = Common.describe(gift.reward).icon
				card.text.Text = Common.describe(gift.reward).text
				card.root.BackgroundColor3 = if isReady then Ui.lighter(Ui.YELLOW, 0.35) else Ui.SOFT
			end
		end
	end
	Store.on("gifts", paint)
end

--- ¿Hay algún regalo por cobrar? (para el globo rojo del menú)
function Common.giftReady(): boolean
	local state = Store.get("gifts")
	if not state then
		return false
	end
	local gift = config.gifts[state.claimed + 1]
	return gift ~= nil and state.secs >= gift.minutes * 60
end

function Common.questReady(): boolean
	local active = Store.get("quests")
	if not active then
		return false
	end
	for _, quest in active do
		if quest.have >= quest.goal then
			return true
		end
	end
	return false
end

-- ───────────────────── Ajustes, códigos, invitar ──────────────────

local function buildSettings(body: Frame)
	for index, key in { "music", "sfx", "voice", "low" } do
		local y = 0.03 + (index - 1) * 0.135
		Ui.text({
			Text = Loc.t(key),
			Size = UDim2.fromScale(0.5, 0.11),
			Position = UDim2.fromScale(0.05, y),
			TextXAlignment = Enum.TextXAlignment.Left,
			maxText = 36,
			Parent = body,
		})
		local button = Ui.button({
			parent = body,
			text = "",
			size = UDim2.fromScale(0.24, 0.12),
			position = UDim2.fromScale(0.7, y),
			onClick = function()
				local settings = Store.get("settings") or {}
				Net.fire("SetSetting", key, not settings[key])
			end,
		})
		Store.on("settings", function(settings: { [string]: boolean })
			local on = settings[key] == true
			button.setText(Loc.t(if on then "on" else "off"))
			button.setColor(if on then Ui.GREEN else Ui.RED)
		end)
	end
	local box: TextBox = Ui.new("TextBox", {
		Size = UDim2.fromScale(0.56, 0.15),
		Position = UDim2.fromScale(0.05, 0.6),
		BackgroundColor3 = Ui.WHITE,
		TextColor3 = Ui.INK,
		PlaceholderColor3 = Ui.GRAY,
		PlaceholderText = Loc.t("code_hint"),
		Text = "",
		FontFace = Ui.FONT,
		TextScaled = true,
		ClearTextOnFocus = false,
		Parent = body,
	}, {
		Ui.corner(0.25),
		Ui.stroke(2.5),
		Ui.pad(0.05, 0.16),
		Ui.new("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 7 }),
	})
	Ui.button({
		parent = body,
		text = Loc.t("redeem"),
		color = Ui.BLUE,
		size = UDim2.fromScale(0.3, 0.16),
		position = UDim2.fromScale(0.65, 0.595),
		onClick = function()
			local code = string.sub(string.gsub(box.Text, "%s", ""), 1, 24)
			if #code > 0 then
				Net.fire("Redeem", code)
				box.Text = ""
			end
		end,
	})
	Ui.text({
		Text = Loc.t("credits", { who = config.author }),
		stroke = false,
		TextColor3 = Ui.INK,
		Size = UDim2.fromScale(0.9, 0.09),
		Position = UDim2.fromScale(0.5, 0.96),
		AnchorPoint = Vector2.new(0.5, 1),
		maxText = 24,
		Parent = body,
	})
end

--- Abre la ventana oficial de invitar amigos.
function Common.invite()
	local player = Players.LocalPlayer :: Player
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if not ok or not can then
			Toast.show(Loc.t("invite_no"), "info")
			return
		end
		Net.fire("InviteOpened")
		local options = Instance.new("ExperienceInviteOptions")
		options.PromptMessage = Loc.t("invite_msg")
		pcall(function()
			SocialService:PromptGameInvite(player, options)
		end)
	end)
end

function Common.start(given: Config)
	config = given
	Panels.add({
		name = "shop",
		title = function()
			return Loc.t("shop")
		end,
		color = Ui.GREEN,
		size = Vector2.new(0.7, 0.84),
		build = buildShop,
	})
	Panels.add({
		name = "quests",
		title = function()
			return Loc.t("quests")
		end,
		color = Ui.ORANGE,
		size = Vector2.new(0.58, 0.72),
		build = buildQuests,
	})
	Panels.add({
		name = "daily",
		title = function()
			return Loc.t("daily_title")
		end,
		color = Ui.BLUE,
		size = Vector2.new(0.62, 0.8),
		build = buildDaily,
	})
	Panels.add({
		name = "gifts",
		title = function()
			return Loc.t("gifts_title")
		end,
		color = Ui.PINK,
		size = Vector2.new(0.62, 0.74),
		build = buildGifts,
	})
	Panels.add({
		name = "settings",
		title = function()
			return Loc.t("settings")
		end,
		color = Ui.PURPLE,
		size = Vector2.new(0.5, 0.7),
		build = buildSettings,
	})
	Store.on("settings", function(settings: { [string]: boolean })
		Sfx.setEnabled(settings.sfx == true)
		Sfx.setMusic(settings.music == true)
		Sfx.setAnnouncer(settings.voice ~= false)
		Fx.setLow(settings.low == true)
	end)
	-- celebración de cualquier premio que entregue el servidor
	Net.on("Reward", function(kind: string, detail: any, id: string?, source: string?)
		local view =
			Common.describe({ kind = kind, id = id, n = if type(detail) == "number" then detail else nil }, detail)
		Toast.show(Loc.t(if kind == "pass" then "got_pass" else "got", { what = view.text }), "gold", view.icon)
		Sfx.play("reward")
		if source == "Shop" or source == "Purchase" or source == "Daily" then
			Fx.confetti()
		end
		local target = config.cashTarget()
		if target and (kind == "cash" or kind == "gems") then
			local camera = workspace.CurrentCamera
			local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
			Fx.fly(view.icon, Vector2.new(size.X / 2, size.Y * 0.45), target)
		end
	end)
	-- la ventana de compra de Roblox tapa la nuestra: se cierra sola al pagar
	GuiService.MenuOpened:Connect(Panels.close)
end

return Common
