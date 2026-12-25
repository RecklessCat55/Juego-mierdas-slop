--!strict
--[[
	Qué has conseguido. Lo normal, en un aviso corto; un coche nuevo en el álbum, con una
	tarjeta 3D en el centro: ese es el momento que se recuerda. Las combinaciones recién
	montadas también se celebran.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CarArt = require(Shared.Art.CarArt)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Fmt = require(Shared.Kit.Fmt)
local Gates = require(Shared.Gates)
local LapSim = require(Shared.Util.LapSim)
local Loc = require(Shared.Kit.Loc)
local Names = require(Shared.Util.Names)
local Net = require(Shared.Kit.Net)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local Hud = require(script.Parent.Hud)

type Catch = { car: Cars.Car, size: number, mutation: number }

local Feed = {}

local gui: ScreenGui
local queue: { Catch } = {}
local showing = false

local function colorOf(car: Cars.Car, mutation: number): Color3
	return Cars.MUTATIONS[mutation].color or Ui.RARITY[car.rarity]
end

--- Tarjeta 3D: entra botando, brilla y se va sola. No tapa los toques.
local function reveal(catch: Catch)
	local color = colorOf(catch.car, catch.mutation)
	local card: CanvasGroup = Ui.new("CanvasGroup", {
		Size = UDim2.fromScale(0.3, 0.52),
		Position = UDim2.fromScale(0.5, 0.42),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.lighter(color, 0.3),
		GroupTransparency = 1,
		Parent = gui,
	}, { Ui.corner(0.08), Ui.stroke(4, Ui.WHITE), Ui.aspect(0.95) })
	Ui.new("UIGradient", {
		Color = ColorSequence.new(Ui.lighter(color, 0.6), color),
		Rotation = 90,
		Parent = card,
	})
	Ui.text({
		Text = Loc.t("feed_new"),
		FontFace = Ui.TITLE,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.94, 0.15),
		Position = UDim2.fromScale(0.5, 0.02),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		ZIndex = 4,
		Parent = card,
	})
	Preview.new(CarArt.pieces(catch.car.id, catch.mutation), {
		parent = card,
		size = UDim2.fromScale(0.96, 0.56),
		position = UDim2.fromScale(0.5, 0.15),
		anchor = Vector2.new(0.5, 0),
		spin = true,
	})
	Ui.text({
		Text = Names.car(catch.car.id, catch.size, catch.mutation),
		Size = UDim2.fromScale(0.94, 0.15),
		Position = UDim2.fromScale(0.5, 0.71),
		AnchorPoint = Vector2.new(0.5, 0),
		stroke = 3,
		ZIndex = 4,
		Parent = card,
	})
	Ui.text({
		Text = `{Loc.t("r_" .. catch.car.rarity)}  +{Config.Index.gemsPerCar} 💎`,
		Size = UDim2.fromScale(0.94, 0.11),
		Position = UDim2.fromScale(0.5, 0.87),
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 4,
		Parent = card,
	})
	Ui.tween(card, Ui.FAST, { GroupTransparency = 0 })
	Ui.pop(card, 0.5)
	local big = catch.car.rarity == "Secret" or catch.car.rarity == "Mythic" or catch.car.rarity == "Legendary"
	Sfx.play(if big or catch.size == #Cars.SIZES then "jackpot" else "reveal")
	if big then
		Fx.confetti()
	end
	task.wait(if #queue > 1 then 0.8 else 1.6)
	Ui.tween(card, Ui.SMOOTH, { GroupTransparency = 1, Position = card.Position - UDim2.fromScale(0, 0.12) })
	task.wait(0.25)
	card:Destroy()
end

local function pump()
	showing = true
	while #queue > 0 do
		reveal(table.remove(queue, 1) :: Catch)
	end
	showing = false
end

local function onBought(index: number, size: number, mutation: number, stays: boolean, cash: number, isNew: boolean)
	local car = Cars.list[index]
	if not car then
		return
	end
	local what = Names.car(car.id, size, mutation)
	if isNew and #queue < 4 then
		table.insert(queue, { car = car, size = size, mutation = mutation })
		if not showing then
			task.spawn(pump)
		end
	elseif stays then
		Toast.show(Loc.t("feed_got", { what = what }), "good")
	else
		Toast.show(Loc.t("feed_album", { what = what }), "info")
	end
	if cash > 0 then
		local target = Hud.cashTarget()
		local camera = workspace.CurrentCamera
		if target and camera then
			Fx.fly("💵", Vector2.new(camera.ViewportSize.X * 0.5, camera.ViewportSize.Y * 0.6), target, 4)
		end
		Sfx.play("cash")
		-- sólo merece contarse si el que sale es uno que ya rodaba
		if stays then
			Toast.show(Loc.t("feed_sold", { cash = Fmt.cash(cash) }), "gold")
		end
	end
end

function Feed.start()
	gui = Ui.screen("Feed", 25)
	Net.on("Bought", onBought)
	Net.on("Shout", function(who: string, index: number, size: number, mutation: number)
		local car = Cars.list[index]
		if car then
			Toast.show(Loc.t("feed_shout", { who = who, what = Names.car(car.id, size, mutation) }), "epic")
		end
	end)
	Store.on("gates", function(gates: { Types.Gate }, old: any)
		if not old then
			return
		end
		local before: { [string]: boolean } = {}
		for _, id in LapSim.combos(old) do
			before[id] = true
		end
		for _, id in LapSim.combos(gates) do
			if not before[id] then
				local combo = Gates.comboById[id]
				local name = `{combo.icon} {Loc.t("combo_" .. id)}`
				Toast.show(Loc.t("feed_combo", { combo = name, n = combo.mult }), "epic")
				Sfx.play("reveal")
				break
			end
		end
	end)
end

return Feed
