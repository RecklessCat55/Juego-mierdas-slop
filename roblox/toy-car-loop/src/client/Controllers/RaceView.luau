--!strict
--[[
	La carrera contra Nyx vista por el jugador: el aviso, el circuito en alto, los coches,
	el semáforo, los carriles y el resultado. El servidor sólo avisa cuando algo cambia;
	entre mensajes cada coche avanza solo (d0, t0, velocidad) y el coche dibujado alcanza
	esa cuenta sin saltos ni marcha atrás. El marcador usa siempre la cuenta del servidor.
	Quien no corre la ve pasar por encima y sigue jugando.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.Shared
local CarArt = require(Shared.Art.CarArt)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Fmt = require(Shared.Kit.Fmt)
local Layout = require(Shared.Util.Layout)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Net = require(Shared.Kit.Net)
local RaceSim = require(Shared.Util.RaceSim)
local Signal = require(Shared.Kit.Signal)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local Road = require(script.Parent.Parent.Art.Road)
local CameraRig = require(script.Parent.CameraRig)
local ParadeView = require(script.Parent.ParadeView)

type Racer = {
	key: number,
	name: string,
	model: Model,
	root: BasePart,
	flame: BasePart,
	--- lo último que dijo el servidor
	d0: number,
	t0: number,
	rate: number,
	lane: number,
	mood: number,
	--- lo que se enseña: distancia, velocidad con la que se mueve y carril a medias
	d: number,
	pace: number,
	--- d más el hueco de la parrilla: donde se dibuja
	at: number,
	side: number,
	--- hasta cuándo manda el carril que se acaba de pedir sobre el que llegue
	hold: number,
}

type Race = {
	goAt: number,
	folder: Folder,
	racers: { [number]: Racer },
	--- cuenta atrás ya cantada (3, 2, 1, 0)
	said: number,
	over: boolean,
}

--- lo que se usa de los controles de Roblox (PlayerModule)
type Controls = { Disable: (self: Controls) -> (), Enable: (self: Controls) -> () }
type PlayerModule = { GetControls: (self: PlayerModule) -> Controls }

local RaceView = {}

--- El jugador pisa aceite (false) o un impulso (true).
RaceView.Hit = Signal.new() :: Signal.Signal<boolean>

local R = Config.Race
--- se puede entrar hasta este rato después de la salida (lo mismo que el servidor)
local LATE = 20
--- cuánto antes de salir se pasa a la cámara de carrera
local CAMERA_LEAD = 6
local NYX = 0
local SCALE = 1.2
--- hueco entre coches parados en la parrilla y lo que tarda en cerrarse al salir
local GRID_GAP = 12
local GRID_FADE = 1.5
--- cómo alcanza el coche dibujado la cuenta del servidor (≈0,4 s) y su paso mínimo
local CATCH = 11
local MIN_PACE = 0.15
--- más lejos que esto no se persigue: se coloca
local SNAP = 90
--- si el final no llega, los controles vuelven solos pasado este margen
local OVERTIME = 5

local PLAYER = Players.LocalPlayer :: Player
local ME = PLAYER.UserId

local race: Race? = nil
local mine: Racer? = nil
--- me he ido con la carrera en marcha: el servidor no deja volver
local quit = false
local asked = false
local askedAt = 0
local filming = false
local backTo: CameraRig.Mode = "walk"
--- voy en el coche: sin andar ni saltar
local seated = false
local stopped: Controls? = nil
local wasAhead = false
local rageAt = 0
local skidUntil = 0
local roots: { BasePart } = {}
local frames: { CFrame } = {}

local gui: ScreenGui
local modal: ScreenGui
local banner: Frame
local bannerText: TextLabel
local bannerTime: TextLabel
local join: Ui.Button
local hud: Frame
local placeText: TextLabel
local gapText: TextLabel
local timeText: TextLabel
local track: Frame
local nyxMark: TextLabel
local myMark: Frame
local otherMarks: { Frame } = {}
local hint: TextLabel
local lights: Frame
local lamps: { Frame } = {}
local big: TextLabel
local result: Frame?
local prizeCash = 0
local prizeGems = 0
local resultPrize: TextLabel?
local resultWins: TextLabel?

local function now(): number
	return workspace:GetServerTimeNow()
end

--- ¿Voy en la carrera?
function RaceView.isRacing(): boolean
	return mine ~= nil and race ~= nil and not race.over
end

-- ───────────────────────────── Coches ─────────────────────────────

--- La gata negra con antifaz, sentada encima del coche (frente a −Z).
local function cat(at: number): { Make.Piece }
	local black = Color3.fromRGB(28, 22, 40)
	local mask = Color3.fromRGB(190, 70, 255)
	local list: { Make.Piece } = {
		{ s = "ball", z = Vector3.new(2.4, 2.4, 2.4), p = Vector3.new(0, at + 0.9, 0.9), c = black },
		{ s = "ball", z = Vector3.new(2.3, 2.3, 2.3), p = Vector3.new(0, at + 2.5, 0.2), c = black },
		{
			z = Vector3.new(2.45, 0.7, 0.3),
			p = Vector3.new(0, at + 2.75, -0.95),
			c = mask,
			m = Enum.Material.Neon,
		},
		{
			z = Vector3.new(0.4, 0.34, 0.2),
			p = Vector3.new(-0.5, at + 2.75, -1.12),
			c = Color3.fromRGB(255, 232, 90),
			m = Enum.Material.Neon,
		},
		{
			z = Vector3.new(0.4, 0.34, 0.2),
			p = Vector3.new(0.5, at + 2.75, -1.12),
			c = Color3.fromRGB(255, 232, 90),
			m = Enum.Material.Neon,
		},
		{
			s = "cyl",
			z = Vector3.new(2.6, 0.5, 0.5),
			p = Vector3.new(0, at + 1.8, 2.3),
			r = Vector3.new(0, 0, 70),
			c = black,
		},
	}
	for _, x in { -0.75, 0.75 } do
		local ear: Make.Piece = {
			s = "wedge",
			z = Vector3.new(0.35, 1.1, 0.8),
			p = Vector3.new(x, at + 3.9, 0.2),
			c = black,
		}
		table.insert(list, ear)
	end
	return list
end

local function carPieces(car: number, mutation: number, key: number): { Make.Piece }
	local def = Cars.list[car] or Cars.list[1]
	local pieces = table.clone(CarArt.pieces(def.id, mutation))
	if key == NYX then
		local top = 0
		for _, piece in pieces do
			top = math.max(top, piece.p.Y + piece.z.Y / 2)
		end
		for _, piece in cat(math.min(top, 4) - 0.2) do
			table.insert(pieces, piece)
		end
	end
	return pieces
end

local function buildRacer(state: Race, key: number, name: string, car: number, mutation: number): Racer
	local pieces = carPieces(car, mutation, key)
	table.insert(
		pieces,
		{
			n = "Flame",
			z = Vector3.new(2.4, 1.1, 3.4),
			p = Vector3.new(0, 1.7, 5.4),
			c = Color3.fromRGB(255, 150, 40),
			m = Enum.Material.Neon,
			t = 1,
			shadow = false,
		} :: Make.Piece
	)
	if key == ME then
		-- aro amarillo: «ésta es la tuya»
		table.insert(
			pieces,
			{
				s = "cyl",
				z = Vector3.new(0.2, 8, 8),
				p = Vector3.new(0, 0.1, 0),
				r = Vector3.new(0, 0, 90),
				c = Ui.YELLOW,
				m = Enum.Material.Neon,
				t = 0.4,
				shadow = false,
			} :: Make.Piece
		)
	end
	local model, root = Make.rig("Racer" .. key, pieces, SCALE)
	if key ~= ME then
		local board: BillboardGui = Ui.new("BillboardGui", {
			Size = UDim2.new(9, 40, 2.4, 12),
			StudsOffsetWorldSpace = Vector3.new(0, if key == NYX then 10.5 else 7.5, 0),
			AlwaysOnTop = true,
			LightInfluence = 0,
			MaxDistance = 700,
			Adornee = root,
			Parent = model,
		})
		Ui.text({
			Text = if key == NYX then "😼 NYX" else name,
			TextColor3 = if key == NYX then Color3.fromRGB(214, 160, 255) else Ui.WHITE,
			maxText = 100,
			stroke = 3,
			Parent = board,
		})
	end
	model.Parent = state.folder
	return {
		key = key,
		name = name,
		model = model,
		root = root,
		flame = model:FindFirstChild("Flame") :: BasePart,
		d0 = 0,
		t0 = 0,
		rate = 0,
		lane = 0,
		mood = 0,
		d = 0,
		pace = 0,
		at = 0,
		side = 0,
		hold = 0,
	}
end

--- Recuadros de impulso (flechas) y manchas de aceite: los mismos que calcula el servidor.
local function buildItems(folder: Folder, seed: number)
	for _, item in RaceSim.items(seed, Layout.ring().length) do
		local pieces: { Make.Piece }
		if item.boost then
			local pad: Make.Piece = {
				z = Vector3.new(7, 0.16, 9),
				p = Vector3.new(0, -0.14, 0),
				c = Color3.fromRGB(40, 220, 120),
				m = Enum.Material.Neon,
				t = 0.25,
				shadow = false,
			}
			pieces = { pad }
			-- dos puntas de flecha hacia delante
			for _, z in { -1.6, 1.8 } do
				for _, side in { -1, 1 } do
					local stroke: Make.Piece = {
						z = Vector3.new(3.4, 0.12, 1),
						p = Vector3.new(side * 1.25, 0, z),
						r = Vector3.new(0, -side * 40, 0),
						c = Ui.WHITE,
						m = Enum.Material.Neon,
						shadow = false,
					}
					table.insert(pieces, stroke)
				end
			end
		else
			local oil = Color3.fromRGB(24, 16, 40)
			pieces = {}
			for _, blob in { { 0, 0, 7.4 }, { 2.4, 2.6, 3.6 }, { -2.2, -2.8, 2.8 } } do
				local puddle: Make.Piece = {
					s = "cyl",
					z = Vector3.new(0.14, blob[3], blob[3]),
					p = Vector3.new(blob[1], -0.12, blob[2]),
					r = Vector3.new(0, 0, 90),
					c = oil,
					m = Enum.Material.Glass,
					shadow = false,
				}
				table.insert(pieces, puddle)
			end
		end
		Make.static(if item.boost then "Boost" else "Oil", pieces, Layout.racer(item.s, item.lane), 1, folder)
	end
end

-- ──────────────────────────── Controles ───────────────────────────

local function playerControls(): Controls?
	local ok, found = pcall(function(): Controls?
		local scripts = PLAYER:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if not module or not module:IsA("ModuleScript") then
			return nil
		end
		return (require(module) :: PlayerModule):GetControls()
	end)
	return if ok then found else nil
end

--- Mientras se corre, A/D, flechas, mando, joystick y salto no mueven al muñeco.
local function takeControls()
	seated = true
	-- como en el editor de puertas: fuera el joystick y el botón de saltar
	GuiService.TouchControlsEnabled = false
	local controls = playerControls()
	if controls and pcall(controls.Disable, controls) then
		stopped = controls
	end
end

local function giveControls()
	if not seated then
		return
	end
	seated = false
	GuiService.TouchControlsEnabled = true
	local controls = stopped
	stopped = nil
	if controls then
		pcall(controls.Enable, controls)
	end
end

--- ¿Tiene que seguir el muñeco quieto? Se mira aparte, por si algo falla a medias.
local function riding(): boolean
	local state = race
	return filming
		and mine ~= nil
		and state ~= nil
		and not state.over
		and CameraRig.mode() == "race"
		and now() < state.goAt + R.duration + OVERTIME
end

local function guard()
	if not seated then
		return
	end
	if not riding() then
		giveControls()
	elseif GuiService.TouchControlsEnabled then
		GuiService.TouchControlsEnabled = false
	end
end

-- ───────────────────────────── Cámara ─────────────────────────────

--- La cámara de carrera (CameraRig) pide dónde va el coche y lo sigue suavizando; a estas
--- velocidades se quedaría muy atrás, así que se le da un punto adelantado lo que se retrasa.
local function cameraTarget(): CFrame?
	local me = mine
	if not me or not race then
		return nil
	end
	local lead = me.pace / (if Fx.isCalm() then 7.5 else 12)
	return Layout.racer(me.at + lead, me.side * 0.6)
end

local function film()
	if not filming then
		filming = true
		backTo = CameraRig.mode()
		CameraRig.race(cameraTarget)
		-- después: al cambiar de cámara el editor se cierra y devuelve el joystick
		takeControls()
	end
end

local function unfilm()
	giveControls()
	if filming then
		filming = false
		-- donde estaba: la vista de la pista o andando
		if CameraRig.mode() == "race" then
			if backTo == "track" then
				CameraRig.track()
			else
				CameraRig.walk()
			end
		end
	end
end

-- ─────────────────────────── Entrar y salir ───────────────────────

local function boarded(me: Racer)
	mine = me
	asked = false
	ParadeView.show(false)
	Sfx.play("horn")
	wasAhead = false
	hint.Text = Loc.t(if UserInputService.TouchEnabled then "race_swipe" else "race_keys")
		.. "\n"
		.. Loc.t("race_green")
	hint.Visible = true
end

local function unboard()
	if not mine then
		return
	end
	mine = nil
	unfilm()
	ParadeView.show(true)
	hud.Visible = false
	hint.Visible = false
	lights.Visible = false
	big.Visible = false
end

local function steer(side: number)
	local me = mine
	local state = race
	if not me or not state or state.over then
		return
	end
	local lane = math.clamp(me.lane + side, -1, 1)
	if lane == me.lane then
		return
	end
	-- se mueve ya: el servidor lo confirma después
	me.lane = lane
	me.hold = os.clock() + 0.5
	Net.fire("Lane", side)
	Sfx.play("place", 1.6, 0.35)
end

-- ─────────────────────────── Mensajes ─────────────────────────────

local function close()
	local state = race
	if state then
		state.folder:Destroy()
		race = nil
	end
	unboard()
end

local function closeResult()
	if result then
		result:Destroy()
		result = nil
		resultPrize = nil
		resultWins = nil
		if not mine then
			ParadeView.show(true)
		end
	end
end

local function open(goAt: number, seed: number)
	close()
	closeResult()
	local folder = Instance.new("Folder")
	folder.Name = "Race"
	Road.build(Layout.ring(), CFrame.identity, {
		road = Color3.fromRGB(62, 54, 92),
		rail = Color3.fromRGB(255, 96, 150),
		width = Config.World.laneWidth * 3 + 3,
	}, folder)
	buildItems(folder, seed)
	folder.Parent = workspace
	race = { goAt = goAt, folder = folder, racers = {}, said = 4, over = false }
	quit, asked = false, false
	prizeCash, prizeGems = 0, 0
	if now() < goAt then
		Sfx.play("nyx")
	end
end

local function onRacer(row: { any })
	local state = race
	if not state or state.over then
		return
	end
	local key: number = row[1]
	local racer = state.racers[key]
	if #row == 1 then
		if racer then
			racer.model:Destroy()
			state.racers[key] = nil
			if key == ME then
				if now() >= state.goAt then
					quit = true
				end
				unboard()
			end
		end
		return
	end
	local fresh = racer == nil
	local made = racer or buildRacer(state, key, row[2], row[3], row[4])
	state.racers[key] = made
	made.mood = row[9]
	made.d0, made.t0, made.rate = row[5], row[6], row[7]
	if os.clock() >= made.hold then
		made.lane = row[8]
	end
	if fresh then
		made.side = made.lane
		made.d = made.d0 + math.max(0, now() - made.t0) * made.rate
		made.pace = made.rate
		if key == ME then
			boarded(made)
		end
	end
end

--- Dónde va según el servidor.
local function truth(racer: Racer, clock: number): number
	return racer.d0 + math.max(0, clock - racer.t0) * racer.rate
end

--- El coche dibujado persigue esa distancia como un muelle que no rebota: tras un
--- cambio de velocidad la diferencia se reparte en unas décimas y nunca retrocede.
local function glide(racer: Racer, clock: number, dt: number)
	local target = truth(racer, clock)
	local gap = target - racer.rate * dt - racer.d
	if math.abs(gap) > SNAP then
		racer.d, racer.pace = target, racer.rate
		return
	end
	local speed = racer.rate - racer.pace
	local decay = math.exp(-CATCH * dt)
	local pull = (speed + CATCH * gap) * dt
	local drawn = target - (gap + pull) * decay
	local pace = racer.rate - (speed - CATCH * pull) * decay
	local least = racer.rate * MIN_PACE
	if drawn < racer.d + least * dt then
		drawn, pace = racer.d + least * dt, least
	end
	racer.d, racer.pace = drawn, pace
end

local function meters(studs: number): string
	return tostring(math.floor(math.abs(studs) + 0.5))
end

local function paintWins()
	local label = resultWins
	if not label then
		return
	end
	local left = R.winsForCar - Store.number("nyxWins")
	label.Text = if left <= 0
		then Loc.t("race_car_yours")
		elseif left == 1 then Loc.t("race_win_left")
		else Loc.t("race_wins_left", { n = left })
end

local function paintPrize()
	local label = resultPrize
	if label then
		local parts: { string } = {}
		if prizeCash > 0 then
			table.insert(parts, `💵 +{Fmt.cash(prizeCash)}`)
		end
		if prizeGems > 0 then
			table.insert(parts, `💎 +{prizeGems}`)
		end
		label.Text = table.concat(parts, "     ")
	end
end

--- La tabla final: quién ha llegado dónde, el premio y lo que falta para su coche.
local function showResult(rows: { { any } }, nyx: number)
	closeResult()
	ParadeView.show(false)
	local all: { { any } } = table.clone(rows)
	local hers: { any } = { NYX, "Nyx", nyx }
	table.insert(all, hers)
	table.sort(all, function(a: { any }, b: { any }): boolean
		return a[3] > b[3]
	end)
	local mineDistance = 0
	for _, row in rows do
		if row[1] == ME then
			mineDistance = row[3]
		end
	end
	local won = mineDistance > nyx
	local shownRows = math.min(#all, 7)
	-- el panel encoge por cada corredor que falta: `tall` es lo que queda del de siete
	local spare = (7 - shownRows) * 0.064
	local tall = 1 - spare
	local function spot(x: number, y: number): UDim2
		return UDim2.fromScale(x, y / tall)
	end
	local panel = Ui.frame({
		Name = "Result",
		Size = UDim2.fromScale(0.46, 0.8 * tall),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.PANEL,
		Active = true,
		Parent = modal,
	}, { Ui.corner(0.07), Ui.stroke(4), Ui.aspect(1.12 / tall) })
	result = panel
	local head = Ui.frame({
		Size = spot(0.94, 0.14),
		Position = spot(0.03, 0.025),
		BackgroundColor3 = if won then Ui.GREEN else Ui.PURPLE,
		Parent = panel,
	}, { Ui.corner(0.3), Ui.stroke(2.5) })
	Ui.text({
		Text = Loc.t(if won then "race_won" else "race_lost"),
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.94, 0.84),
		Position = UDim2.fromScale(0.03, 0.08),
		stroke = 3,
		maxText = 60,
		Parent = head,
	})
	for index = 1, shownRows do
		local row = all[index]
		local line = Ui.frame({
			Size = spot(0.9, 0.058),
			Position = spot(0.05, 0.185 + (index - 1) * 0.064),
			BackgroundColor3 = if row[1] == ME then Ui.YELLOW elseif row[1] == NYX then Ui.INK else Ui.SOFT,
			Parent = panel,
		}, { Ui.corner(0.3) })
		local color = if row[1] == NYX then Color3.fromRGB(214, 160, 255) else Ui.INK
		Ui.text({
			Text = `{index}.  {if row[1] == NYX then "😼 " else ""}{row[2]}`,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromScale(0.66, 0.86),
			Position = UDim2.fromScale(0.04, 0.07),
			stroke = false,
			maxText = 28,
			Parent = line,
		})
		Ui.text({
			Text = `{meters(row[3])} m`,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.fromScale(0.26, 0.86),
			Position = UDim2.fromScale(0.7, 0.07),
			stroke = false,
			maxText = 28,
			Parent = line,
		})
	end
	resultPrize = Ui.text({
		Size = spot(0.9, 0.085),
		Position = spot(0.05, 0.645 - spare),
		TextColor3 = Ui.GREEN,
		stroke = 3,
		maxText = 44,
		Parent = panel,
	})
	Preview.new(carPieces(Cars.indexOf.nyx, 1, NYX), {
		parent = panel,
		size = spot(0.24, 0.23),
		position = spot(0.03, 0.74 - spare),
		yaw = 40,
	})
	resultWins = Ui.text({
		TextColor3 = Ui.INK,
		Size = spot(0.44, 0.17),
		Position = spot(0.28, 0.77 - spare),
		stroke = false,
		maxText = 26,
		Parent = panel,
	})
	Ui.button({
		parent = panel,
		text = Loc.t("race_ok"),
		size = spot(0.22, 0.14),
		position = spot(0.75, 0.79 - spare),
		onClick = closeResult,
	})
	paintPrize()
	paintWins()
	Ui.pop(panel, 0.7)
	if won then
		Fx.confetti(70)
	end
	task.delay(14, function()
		if result == panel then
			closeResult()
		end
	end)
end

local function finish(rows: { { any } }, nyx: number)
	local state = race
	if not state then
		return
	end
	state.over = true
	local raced = false
	local winner = ""
	for _, row in rows do
		raced = raced or row[1] == ME
		if winner == "" and row[3] > nyx then
			winner = row[2]
		end
	end
	unboard()
	if raced then
		Sfx.play("finish")
		showResult(rows, nyx)
	elseif #rows > 0 then
		Toast.show(
			if winner == "" then Loc.t("race_nyx_wins") else Loc.t("race_beaten_by", { who = winner }),
			"info",
			"🏁"
		)
	end
	task.delay(3, function()
		if race == state then
			close()
		end
	end)
end

-- ───────────────────────────── Pantalla ───────────────────────────

local function paintBanner(state: Race, clock: number)
	local until_ = state.goAt - clock
	local open_ = not state.over and clock <= state.goAt + LATE
	if state.over or (mine and until_ <= 3) then
		banner.Visible = false
		return
	end
	banner.Visible = true
	local joined = mine ~= nil
	-- sin botón es sólo un dato: se aparta a lo alto
	local quiet = not joined and (quit or not open_)
	banner.Position = UDim2.fromScale(0.64, if quiet then 0.006 else 0.245)
	banner.Size = UDim2.fromScale(0.3, if quiet then 0.108 else 0.158)
	if joined then
		bannerText.Text = Loc.t("race_title")
		bannerTime.Text = Loc.t("race_ready", { t = Fmt.clock(math.max(0, until_)) })
		join.root.Visible = true
		join.setText(Loc.t("race_leave"))
		join.setColor(Ui.GRAY)
	else
		local can = open_ and not quit
		bannerText.Text = Loc.t("race_title")
		bannerTime.Text = if until_ > 0
			then Loc.t("race_starts", { t = Fmt.clock(until_) })
			elseif can then Loc.t("race_late", { t = Fmt.clock(state.goAt + LATE - clock) })
			else Loc.t("race_live", { t = Fmt.clock(state.goAt + R.duration - clock) })
		join.root.Visible = can
		join.setText(if asked then "…" else Loc.t("race_join"))
		join.setColor(Ui.GREEN)
	end
end

local function mark(index: number): Frame
	local dot = otherMarks[index]
	if not dot then
		dot = Ui.frame({
			Size = UDim2.fromScale(0.028, 0.9),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ui.WHITE,
			ZIndex = 3,
			Parent = track,
		}, { Ui.corner(0.5), Ui.stroke(1.5) })
		otherMarks[index] = dot
	end
	return dot
end

local function paintHud(state: Race, me: Racer, clock: number)
	hud.Visible = clock >= state.goAt - 3
	if not hud.Visible then
		return
	end
	local nyx = state.racers[NYX]
	local mineAt = truth(me, clock)
	local place, total, leader = 1, 0, R.nyxSpeed * R.duration
	for _, racer in state.racers do
		total += 1
		local distance = truth(racer, clock)
		if racer ~= me and distance > mineAt then
			place += 1
		end
		leader = math.max(leader, distance)
	end
	placeText.Text = Loc.t("race_place", { n = place, total = total })
	placeText.TextColor3 = if place == 1 then Ui.YELLOW else Ui.WHITE
	timeText.Text = Fmt.clock(math.max(0, state.goAt + R.duration - math.max(clock, state.goAt)))
	local function at(distance: number): UDim2
		return UDim2.fromScale(math.clamp(distance / leader, 0.02, 0.98), 0.5)
	end
	myMark.Position = at(mineAt)
	local used = 0
	for _, racer in state.racers do
		if racer ~= me and racer.key ~= NYX then
			used += 1
			local dot = mark(used)
			dot.Position = at(truth(racer, clock))
			dot.Visible = true
		end
	end
	for index = used + 1, #otherMarks do
		otherMarks[index].Visible = false
	end
	if clock < state.goAt then
		gapText.Text = ""
		nyxMark.Position = at(0)
	elseif nyx then
		local hers = truth(nyx, clock)
		nyxMark.Position = at(hers)
		local gap = mineAt - hers
		gapText.Text = Loc.t(if gap >= 0 then "race_ahead" else "race_behind", { m = meters(gap) })
		gapText.TextColor3 = if gap >= 0 then Ui.GREEN else Color3.fromRGB(255, 150, 160)
		local ahead = gap > 2
		if wasAhead and gap < -2 and clock > state.goAt + 4 and os.clock() - rageAt > 8 then
			rageAt = os.clock()
			Sfx.play("rage")
			Ui.pop(gapText, 1.4)
		end
		if math.abs(gap) > 2 then
			wasAhead = ahead
		end
	end
end

local function semaphore(state: Race, clock: number)
	local left = state.goAt - clock
	local step = math.ceil(left)
	if left > 3 or left < -0.9 then
		lights.Visible = false
		big.Visible = false
		return
	end
	lights.Visible = true
	big.Visible = true
	local on = math.clamp(4 - step, 1, 3)
	for index, lamp in lamps do
		lamp.BackgroundColor3 = if left <= 0 then Ui.GREEN elseif index <= on then Ui.RED else Color3.fromRGB(70, 56, 90)
	end
	local say = math.max(0, step)
	if say < state.said then
		state.said = say
		big.Text = if say == 0 then Loc.t("race_go") else tostring(say)
		big.TextColor3 = if say == 0 then Ui.GREEN else Ui.WHITE
		Ui.pop(big, 1.8)
		Sfx.play(if say == 0 then "go" else "count")
	end
end

-- ───────────────────────────── Fotograma ──────────────────────────

--- El servidor pone en el mismo punto a todos los de un carril. Parados en la parrilla
--- se taparían: se dibujan en fila (Nyx delante) y el hueco se cierra al arrancar.
local function gridGap(state: Race, racer: Racer, clock: number): number
	local left = 1 - (clock - state.goAt) / GRID_FADE
	if left <= 0 then
		return 0
	end
	local ahead = 0
	for key, other in state.racers do
		if key < racer.key and other.lane == racer.lane and math.abs(other.d - racer.d) < 6 then
			ahead += 1
		end
	end
	return -GRID_GAP * ahead * math.min(1, left)
end

local function step(dt: number)
	local state = race
	if not state then
		banner.Visible = false
		return
	end
	local clock = now()
	local fade = math.exp(-12 * dt)
	table.clear(roots)
	table.clear(frames)
	for _, racer in state.racers do
		if not state.over then
			glide(racer, clock, dt)
		end
		racer.side += (racer.lane - racer.side) * (1 - fade)
		racer.at = racer.d + gridGap(state, racer, clock)
		local pose = Layout.racer(racer.at, racer.side)
		-- inclinado al cambiar de carril y bailando en el aceite
		local lean = (racer.side - racer.lane) * 0.3
		local skid = if racer.mood == 2 or (racer == mine and os.clock() < skidUntil)
			then math.sin(os.clock() * 18) * 0.45
			else 0
		pose *= CFrame.Angles(0, lean * 0.6 + skid, 0)
		table.insert(roots, racer.root)
		table.insert(frames, pose)
		local burning = racer.mood == 1 and racer.rate > 0 and not state.over
		racer.flame.Transparency = if burning then 0.15 else 1
	end
	Make.move(roots, frames)

	paintBanner(state, clock)
	local me = mine
	if me and not state.over then
		if clock >= state.goAt - CAMERA_LEAD then
			film()
		end
		semaphore(state, clock)
		paintHud(state, me, clock)
		hint.Visible = clock >= state.goAt - CAMERA_LEAD and clock < state.goAt + 6
	end
	if asked and os.clock() - askedAt > 2 then
		asked = false
	end
end

local function build()
	gui = Ui.screen("Race", 18)
	-- por encima de los avisos de premio (repiten lo mismo) y de los bocadillos de ayuda
	modal = Ui.screen("RaceResult", 85)

	banner = Ui.frame({
		Name = "Banner",
		Size = UDim2.fromScale(0.3, 0.158),
		Position = UDim2.fromScale(0.64, 0.245),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(0.18), Ui.stroke(3, Ui.PURPLE) })
	bannerText = Ui.text({
		FontFace = Ui.TITLE,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.fromScale(0.54, 0.46),
		Position = UDim2.fromScale(0.03, 0.08),
		maxText = 34,
		Parent = banner,
	})
	bannerTime = Ui.text({
		Size = UDim2.fromScale(0.54, 0.34),
		Position = UDim2.fromScale(0.03, 0.58),
		maxText = 26,
		Parent = banner,
	})
	join = Ui.button({
		parent = banner,
		text = Loc.t("race_join"),
		size = UDim2.fromScale(0.39, 0.82),
		position = UDim2.fromScale(0.59, 0.09),
		onClick = function()
			if mine then
				Net.fire("JoinRace", false)
			else
				asked, askedAt = true, os.clock()
				Net.fire("JoinRace", true)
			end
		end,
	})

	hud = Ui.frame({
		Name = "Hud",
		Size = UDim2.fromScale(0.44, 0.108),
		Position = UDim2.fromScale(0.5, 0.004),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.INK,
		BackgroundTransparency = 0.25,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(0.2), Ui.stroke(2.5) })
	placeText = Ui.text({
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.3, 0.6),
		Position = UDim2.fromScale(0.03, 0.02),
		stroke = 3,
		maxText = 52,
		Parent = hud,
	})
	gapText = Ui.text({
		Size = UDim2.fromScale(0.62, 0.48),
		Position = UDim2.fromScale(0.35, 0.08),
		maxText = 30,
		Parent = hud,
	})
	Ui.button({
		parent = hud,
		text = "✕",
		color = Ui.RED,
		size = UDim2.fromScale(0.12, 0.92),
		position = UDim2.fromScale(1.02, 0.02),
		onClick = function()
			Net.fire("JoinRace", false)
		end,
	})
	track = Ui.frame({
		Size = UDim2.fromScale(0.73, 0.18),
		Position = UDim2.fromScale(0.04, 0.72),
		BackgroundColor3 = Color3.fromRGB(90, 76, 130),
		Parent = hud,
	}, { Ui.corner(0.5), Ui.stroke(2) })
	myMark = Ui.frame({
		Size = UDim2.fromScale(0.04, 1.4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Ui.YELLOW,
		ZIndex = 5,
		Parent = track,
	}, { Ui.corner(0.5), Ui.stroke(2, Ui.WHITE) })
	nyxMark = Ui.text({
		Text = "😼",
		Size = UDim2.fromScale(0.09, 2.1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 4,
		stroke = false,
		Parent = track,
	})
	timeText = Ui.text({
		Size = UDim2.fromScale(0.19, 0.42),
		Position = UDim2.fromScale(0.79, 0.57),
		maxText = 30,
		Parent = hud,
	})

	lights = Ui.frame({
		Name = "Lights",
		Size = UDim2.fromScale(0.18, 0.09),
		Position = UDim2.fromScale(0.17, 0.25),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Ui.INK,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(0.4), Ui.stroke(3, Ui.WHITE), Ui.aspect(3) })
	for index = 1, 3 do
		lamps[index] = Ui.frame({
			Size = UDim2.fromScale(0.26, 0.78),
			Position = UDim2.fromScale(0.05 + (index - 1) * 0.32, 0.11),
			Parent = lights,
		}, { Ui.corner(0.5), Ui.stroke(2), Ui.aspect(1) })
	end
	big = Ui.text({
		Name = "Count",
		FontFace = Ui.TITLE,
		Size = UDim2.fromScale(0.22, 0.17),
		Position = UDim2.fromScale(0.17, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		stroke = 5,
		maxText = 100,
		Visible = false,
		Parent = gui,
	})
	hint = Ui.text({
		Size = UDim2.fromScale(0.44, 0.13),
		Position = UDim2.fromScale(0.45, 0.985),
		AnchorPoint = Vector2.new(0.5, 1),
		stroke = 3,
		maxText = 30,
		Visible = false,
		Parent = gui,
	})
end

local function input()
	local keys: { [Enum.KeyCode]: number } = {
		[Enum.KeyCode.A] = -1,
		[Enum.KeyCode.Left] = -1,
		[Enum.KeyCode.DPadLeft] = -1,
		[Enum.KeyCode.D] = 1,
		[Enum.KeyCode.Right] = 1,
		[Enum.KeyCode.DPadRight] = 1,
	}
	local finger: InputObject? = nil
	local from = Vector2.zero

	local function swiped(object: InputObject)
		local dx = object.Position.X - from.X
		if math.abs(dx) > 36 and math.abs(dx) > math.abs(object.Position.Y - from.Y) then
			steer(if dx > 0 then 1 else -1)
			from = Vector2.new(object.Position.X, object.Position.Y)
			return true
		end
		return false
	end

	UserInputService.InputBegan:Connect(function(object: InputObject, handled: boolean)
		local side = keys[object.KeyCode]
		if side then
			-- las teclas de andar llegan como «ya usadas»; sólo se ignoran si se está escribiendo
			if not (handled and UserInputService:GetFocusedTextBox()) then
				steer(side)
			end
		elseif object.UserInputType == Enum.UserInputType.Touch and not handled and mine then
			local screen = gui.AbsoluteSize
			-- abajo a la izquierda está el joystick, salvo ya en el coche
			if seated or not (object.Position.X < screen.X * 0.3 and object.Position.Y > screen.Y * 0.55) then
				finger = object
				from = Vector2.new(object.Position.X, object.Position.Y)
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(object: InputObject)
		if object == finger then
			swiped(object)
		end
	end)
	UserInputService.InputEnded:Connect(function(object: InputObject)
		if object == finger then
			swiped(object)
			finger = nil
		end
	end)
end

function RaceView.start()
	build()
	input()
	Net.on("Race", function(what: string, a: any, b: any)
		if what == "open" then
			open(a, b)
		else
			finish(a, b)
		end
	end)
	Net.on("Racer", onRacer)
	Net.on("Hit", function(boost: boolean)
		local me = mine
		if not me then
			return
		end
		RaceView.Hit:Fire(boost)
		local at = me.root.Position + Vector3.new(0, 3, 0)
		Sfx.play(if boost then "boost" else "oil")
		Fx.burst(at, if boost then Ui.GREEN else Ui.PURPLE, if boost then 22 else 14, 1.4)
		if not boost then
			skidUntil = os.clock() + R.oilSeconds
			Fx.shake(0.6)
		end
	end)
	-- los premios llegan justo después de la tabla
	Net.on("Reward", function(kind: string, amount: any, _id: any, source: string)
		if source ~= "Nyx" or type(amount) ~= "number" then
			return
		end
		if kind == "cash" then
			prizeCash = amount
		elseif kind == "gems" then
			prizeGems = amount
		end
		paintPrize()
	end)
	Store.on("nyxWins", paintWins)
	RunService.Heartbeat:Connect(step)
	-- en su propia conexión: un error al dibujar no puede dejar al muñeco clavado
	RunService.Heartbeat:Connect(guard)
	PLAYER.CharacterAdded:Connect(function()
		-- el muñeco nuevo trae controles nuevos: se devuelven y, si sigo corriendo, se quitan
		giveControls()
		if riding() then
			takeControls()
		end
	end)
end

return RaceView
