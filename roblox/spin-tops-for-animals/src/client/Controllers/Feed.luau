--!strict
--[[
	Qué has conseguido. Lo normal, en una lista discreta; lo nuevo o lo raro, con
	una tarjeta 3D en el centro: ese es el momento que se recuerda (y se comparte).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Fmt = require(Shared.Kit.Fmt)
local Loc = require(Shared.Kit.Loc)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Species = require(Shared.Species)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Sfx = require(Kit.Sfx)
local Tally = require(Kit.Tally)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local Specials = require(script.Parent.Specials)

local Hud = require(script.Parent.Hud)
local RunView = require(script.Parent.RunView)

type Catch = {
	species: Species.Species,
	size: number,
	mutation: number,
	cash: number,
	isNew: boolean,
	held: boolean?,
}

local Feed = {}

-- un aviso a la vez: el mismo bicho suma en su línea y otro la sustituye
local LINES = 1
--- segundos que se queda una línea desde la última captura que suma
local KEEP = 3.5
type Line = { label: TextLabel, key: string, count: number, cash: number, dies: number }
local gui: ScreenGui
local holder: Frame
local lines: { Line } = {}
local queue: { Catch } = {}
local showing = false
local order = 0

local function colorOf(species: Species.Species, mutation: number): Color3
	return Species.MUTATIONS[mutation].color or Ui.RARITY[species.rarity]
end

--- La línea viva de ese bicho o, si no la hay, la siguiente en blanco.
local function lineFor(key: string, now: number): Line
	for _, line in lines do
		if line.key == key and line.dies > now then
			return line
		end
	end
	order += 1
	local line = lines[order % LINES + 1]
	line.key, line.count, line.cash = key, 0, 0
	line.label.LayoutOrder = order
	return line
end

--- Las capturas seguidas del mismo bicho se suman en una línea: «Bicho Alien ×3  +$53M».
local function addLine(catch: Catch)
	local now = os.clock()
	local entry = lineFor(`{catch.species.id}:{catch.mutation}`, now)
	entry.count += 1
	entry.cash += catch.cash
	entry.dies = now + KEEP
	local label = entry.label
	label.Text = if entry.count == 1
		then Loc.t("caught", {
			what = Names.pet(catch.species.id, catch.size, catch.mutation),
			cash = Fmt.cash(catch.cash),
		})
		else `{Names.pet(catch.species.id, 1, catch.mutation)} ×{entry.count}  +{Fmt.cash(entry.cash)}`
	label.TextColor3 = colorOf(catch.species, catch.mutation):Lerp(Ui.WHITE, 0.25)
	label.TextTransparency = 0
	Ui.pop(label, 1.12)
	local dies = entry.dies
	task.delay(KEEP, function()
		if entry.dies == dies then
			Ui.tween(label, Ui.SMOOTH, { TextTransparency = 1 })
		end
	end)
end

--- lo nuevo visto a media tirada: al acabar sale en grande
local later: Catch? = nil
--- recién acabada la tirada: el recuento aún está por salir
local counting = false

--- Tarjeta 3D: entra botando, brilla y se va sola.
local function reveal(catch: Catch)
	showing = true
	-- un aviso a la vez: con la ficha en pantalla, la línea espera
	holder.Visible = false
	local color = colorOf(catch.species, catch.mutation)
	-- con la peonza en marcha, la tarjeta se aparta: que no tape la jugada
	local aside = RunView.isPlaying()
	if aside and not catch.held then
		later = catch
	end
	local card: CanvasGroup = Ui.new("CanvasGroup", {
		Size = if aside then UDim2.fromScale(0.14, 0.27) else UDim2.fromScale(0.24, 0.5),
		-- durante la tirada, pequeña abajo a la izquierda
		Position = if aside then UDim2.fromScale(0.012, 0.985) else UDim2.fromScale(0.5, 0.42),
		AnchorPoint = if aside then Vector2.new(0, 1) else Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.lighter(color, 0.35),
		GroupTransparency = 1,
		Parent = gui,
	}, { Ui.corner(0.08), Ui.stroke(4, Ui.WHITE), Ui.aspect(0.95) })
	Ui.new("UIGradient", {
		Color = ColorSequence.new(Ui.lighter(color, 0.6), color),
		Rotation = 90,
		Parent = card,
	})
	if catch.isNew then
		Ui.text({
			Text = Loc.t("new_animal"),
			FontFace = Ui.TITLE,
			TextColor3 = Ui.YELLOW,
			Size = UDim2.fromScale(0.94, 0.14),
			Position = UDim2.fromScale(0.5, 0.02),
			AnchorPoint = Vector2.new(0.5, 0),
			stroke = 3,
			ZIndex = 4,
			Parent = card,
		})
	end
	Specials.preview({
		parent = card,
		size = UDim2.fromScale(0.96, 0.6),
		position = UDim2.fromScale(0.5, 0.13),
		anchor = Vector2.new(0.5, 0),
		spin = true,
	}, catch.species, catch.mutation)
	Ui.text({
		Text = Names.pet(catch.species.id, catch.size, catch.mutation),
		Size = UDim2.fromScale(0.96, 0.16),
		Position = UDim2.fromScale(0.5, 0.68),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		ZIndex = 4,
		Parent = card,
	})
	Ui.text({
		Text = `{Loc.t("r_" .. catch.species.rarity)}  +{Fmt.cash(catch.cash)}`,
		TextColor3 = Ui.WHITE,
		Size = UDim2.fromScale(0.96, 0.14),
		Position = UDim2.fromScale(0.5, 0.84),
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 4,
		Parent = card,
	})
	Ui.tween(card, Ui.FAST, { GroupTransparency = 0 })
	Ui.pop(card, 0.5)
	local rarity = catch.species.rarity
	local big = rarity == "Secret" or rarity == "Legendary" or rarity == "Flyer" or catch.size == 4
	Sfx.play(if big then "jackpot" else "reveal")
	if big then
		Fx.confetti()
	end
	task.wait(if #queue > 2 then 0.8 else 1.7)
	Ui.tween(card, Ui.SMOOTH, { GroupTransparency = 1, Position = card.Position - UDim2.fromScale(0, 0.15) })
	task.wait(0.25)
	card:Destroy()
	holder.Visible = true
	showing = false
end

local function pump()
	while #queue > 0 do
		-- primero el recuento y luego la tarjeta grande, nunca a la vez
		while not RunView.isPlaying() and (counting or Tally.active()) do
			task.wait(0.05)
		end
		reveal(table.remove(queue, 1) :: Catch)
	end
end

local function onCatch(
	speciesIndex: number,
	size: number,
	mutation: number,
	_kept: boolean,
	cash: number,
	isNew: boolean,
	_combo: number
)
	local species = Species.list[speciesIndex]
	if not species then
		return
	end
	local catch: Catch = { species = species, size = size, mutation = mutation, cash = cash, isNew = isNew }
	addLine(catch)
	local target = Hud.cashTarget()
	if target then
		local screen = workspace.CurrentCamera.ViewportSize
		Fx.fly("💵", Vector2.new(screen.X * 0.5, screen.Y * 0.5), target, 3)
		Sfx.play("cash")
	end
	local rarity = species.rarity
	local special = isNew
		or rarity == "Legendary"
		or rarity == "Secret"
		or rarity == "Flyer"
		or size == 4
		-- los corrientes, por mutados o grandes que sean, sólo en la línea: con la partida
		-- avanzada saldría una ficha por captura
		or (rarity == "Epic" and (size >= 3 or mutation >= 2))
	if special and #queue < 5 then
		table.insert(queue, catch)
		if not showing then
			task.spawn(pump)
		end
	end
end

function Feed.start()
	gui = Ui.screen("Feed", 25)
	holder = Ui.frame({
		Size = UDim2.fromScale(0.3, 0.15),
		Position = UDim2.fromScale(0.012, 0.985),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Ui.new("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	for index = 1, LINES do
		local label = Ui.text({
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(1, 1 / LINES),
			TextTransparency = 1,
			maxText = 22,
			Parent = holder,
		})
		lines[index] = { label = label, key = "", count = 0, cash = 0, dies = 0 }
	end
	Hud.tidy(holder, false)
	RunView.Ended:Connect(function()
		local held = later
		later = nil
		counting = true
		task.delay(Config.Run.lag + 0.25, function()
			counting = false
		end)
		if held then
			held.held = true
			table.insert(queue, 1, held)
			if not showing then
				task.spawn(pump)
			end
		end
	end)
	Net.on("Catch", onCatch)
	Net.on("Shout", function(who: string, id: string, size: number, mutation: number)
		Toast.show(Loc.t("shout", { who = who, what = Names.pet(id, size, mutation) }), "epic")
	end)
end

return Feed
