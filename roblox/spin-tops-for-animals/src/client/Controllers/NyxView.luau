--!strict
--[[
	El estadio visto por el jugador: Nyx, las peonzas de todos, su barra de vida y,
	sobre todo, QUÉ intensidad está bloqueando. Recibe 12 fotos por segundo y las
	suaviza; si se pierde alguna no pasa nada.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Bowl = require(Shared.Util.Bowl)
local Config = require(Shared.Config)
local Contact = require(Shared.Util.Contact)
local Fmt = require(Shared.Kit.Fmt)
local Layout = require(Shared.Util.Layout)
local Loc = require(Shared.Kit.Loc)
local Make = require(Shared.Kit.Make)
local Net = require(Shared.Kit.Net)
local TopArt = require(Shared.Art.TopArt)

local Kit = script.Parent.Parent.Kit
local Fx = require(Kit.Fx)
local Panels = require(Kit.Panels)
local Preview = require(Kit.Preview)
local Sfx = require(Kit.Sfx)
local Store = require(Kit.Store)
local Toast = require(Kit.Toast)
local Ui = require(Kit.Ui)

local CameraRig = require(script.Parent.CameraRig)
local Hud = require(script.Parent.Hud)
local Launcher = require(script.Parent.Launcher)
local RunView = require(script.Parent.RunView)

type Body = {
	model: Model,
	root: BasePart,
	x: number,
	z: number,
	tx: number,
	tz: number,
	spin: number,
	--- 0 = de pie, 1 = tumbada del todo
	lying: number,
	sos: BillboardGui?,
	seen: number,
}

local NyxView = {}

local BANDS = { "soft", "medium", "hard" }
local OWN_RING: Make.Piece = {
	s = "cyl",
	z = Vector3.new(0.12, 4.6, 4.6),
	p = Vector3.new(0, 0.1, 0),
	r = Vector3.new(0, 0, 90),
	c = Ui.YELLOW,
	m = Enum.Material.Neon,
	t = 0.35,
	shadow = false,
}

local folder: Folder
local plots: Instance
local bodies: { [number]: Body } = {}
local gui: ScreenGui
local bar: any
local readText: TextLabel
local clockText: TextLabel
local endsAt = 0
local read = 0
local raging = false
--- desde cuándo está tumbada la peonza propia (0 = no lo está)
local downAt = 0
local angle = 0
local roots: { BasePart } = {}
local frames: { CFrame } = {}

local function fighting(): boolean
	return Store.get("fighting") == true
end

local function bodyOf(key: number, x: number, z: number): Body
	local body = bodies[key]
	if body then
		return body
	end
	local top = "lanegra"
	if key > 0 then
		local plot = plots:FindFirstChild(tostring(key))
		local owner = plot and plot:GetAttribute("Owner")
		top = if type(owner) == "number" then RunView.topOf(owner) else "wood"
		if key == Store.get("plot") then
			top = Store.get("top") or top
		end
	end
	local pieces = TopArt.pieces(top)
	-- tamaño dibujado = tamaño de choque
	local radius = Contact.topRadius(top, 1)
	local scale = (if key == 0 then Bowl.BOSS_RADIUS else Bowl.TOP_RADIUS) / radius
	if key == Store.get("plot") then
		-- aro amarillo (asoma por fuera): «ésta es la tuya»
		pieces = table.clone(pieces)
		local ring = table.clone(OWN_RING)
		ring.z = Vector3.new(0.12, (radius + 0.5) * 2, (radius + 0.5) * 2)
		table.insert(pieces, ring)
	end
	local model, root = Make.rig("Bowl" .. key, pieces, scale)
	model.Parent = folder
	local fresh: Body = {
		model = model,
		root = root,
		x = x,
		z = z,
		tx = x,
		tz = z,
		spin = 1,
		lying = 0,
		sos = nil,
		seen = os.clock(),
	}
	bodies[key] = fresh
	return fresh
end

--- Cartel de auxilio sobre una peonza caída.
local function setSos(body: Body, on: boolean)
	if on and not body.sos then
		local sos: BillboardGui = Ui.new("BillboardGui", {
			Size = UDim2.fromScale(6, 6),
			StudsOffsetWorldSpace = Vector3.new(0, 6, 0),
			AlwaysOnTop = true,
			LightInfluence = 0,
			MaxDistance = 220,
			Adornee = body.root,
			Parent = body.model,
		})
		Ui.pop(Ui.text({ Text = "🆘", stroke = false, maxText = 100, Parent = sos }), 1.6)
		body.sos = sos
	elseif not on and body.sos then
		body.sos:Destroy()
		body.sos = nil
	end
end

local function clear()
	for key, body in bodies do
		body.model:Destroy()
		bodies[key] = nil
	end
end

local function setRead(band: number)
	if band == read then
		return
	end
	read = band
	Launcher.setBlocked(band)
	if band > 0 then
		readText.Text = "🛡️ " .. Loc.t("nyx_read", { band = Loc.t("band_" .. BANDS[band]) })
		readText.TextColor3 = Ui.YELLOW
		Ui.pop(readText, 1.3)
		if fighting() then
			Sfx.play("read")
		end
	else
		readText.Text = Loc.t("nyx_learning")
		readText.TextColor3 = Ui.WHITE
	end
end

local function onState(data: buffer, maxHp: number)
	local clock = os.clock()
	local boss = bodyOf(0, 0, 0)
	boss.tx, boss.tz = buffer.readi16(data, 0) / 100, buffer.readi16(data, 2) / 100
	boss.seen = clock
	local hp = buffer.readf32(data, 4)
	bar.set(hp / maxHp, `😈 NYX  {Fmt.short(math.ceil(hp))}`)
	setRead(buffer.readu8(data, 8))
	local rage = buffer.readu8(data, 9) == 1
	if rage and not raging then
		Toast.show(Loc.t("nyx_rage"), "bad", "😡")
		Sfx.play("rage")
		Fx.shake(1.2)
	end
	raging = rage
	local mine = false
	for index = 1, buffer.readu8(data, 11) do
		local at = 13 + (index - 1) * 10
		local key = buffer.readu8(data, at)
		local x, z = buffer.readi16(data, at + 1) / 100, buffer.readi16(data, at + 3) / 100
		local body = bodyOf(key, x, z)
		body.tx, body.tz = x, z
		body.spin = buffer.readu8(data, at + 5) / 200
		body.seen = clock
		setSos(body, body.spin <= 0)
		if key == Store.get("plot") then
			mine = true
			if body.spin > 0 then
				downAt = 0
			elseif downAt == 0 then
				downAt = clock
				Sfx.play("fall")
			end
		end
	end
	if not mine then
		downAt = 0
	end
	if fighting() then
		-- tumbada: pasado un momento se puede lanzar otra sin esperar el rescate
		Launcher.setFlying(mine and (downAt == 0 or clock - downAt < Config.Nyx.relaunch))
	end
end

--- Alguien ha levantado la peonza de alguien.
local function onRescue(key: number, by: number, helper: string)
	local body = bodies[key]
	if not fighting() or not body then
		return
	end
	local at = body.root.Position + Vector3.new(0, 5, 0)
	local plot = Store.get("plot")
	Fx.burst(at, Ui.GREEN, 22, 1.4)
	if key == plot then
		Toast.show(Loc.t("rescued", { who = helper }), "good", "💚")
		Sfx.play("revive")
	elseif by == plot then
		Fx.number(at, Loc.t("rescue"), Ui.GREEN, 1.3)
		Sfx.play("revive")
	end
end

local function onHit(key: number, damage: number, weak: boolean, x: number, z: number)
	local center = Config.World.stadium
	local at = center + Vector3.new(x, Layout.bowlHeight(math.sqrt(x * x + z * z)) + 4, z)
	local mine = key == Store.get("plot")
	if not fighting() then
		return
	end
	if damage < 0.9 then
		Fx.number(at, "🛡️ " .. Loc.t("blocked"), Ui.GRAY, 0.9)
		Sfx.play("wall", 1.4, 0.4)
		return
	end
	local color = if weak then Ui.YELLOW else Ui.WHITE
	Fx.number(at, if weak and mine then Loc.t("weakspot") else "💥", color, if mine then 1.2 else 0.7)
	Fx.burst(at, color, if mine then 16 else 6, 1.2)
	Sfx.play(if weak then "crit" else "hit", nil, if mine then 1 else 0.35)
	if mine then
		Fx.shake(0.4)
	end
end

local function begin(at: number, _maxHp: number)
	Hud.nyxOpen = true
	endsAt = at
	read, raging, downAt = -1, false, 0
	setRead(0)
	Toast.show(Loc.t("nyx_here"), "bad", "😈")
	Sfx.play("nyx")
	-- cartel grande para entrar: es EL momento del servidor
	if not fighting() then
		Panels.open("nyx")
	end
end

local function finish(won: boolean, best: string)
	Hud.nyxOpen = false
	if Panels.current() == "nyx" then
		Panels.close()
	end
	if fighting() then
		Toast.show(Loc.t(if won then "nyx_win" else "nyx_lose"), if won then "gold" else "info", "😈")
		if best ~= "" then
			Toast.show(Loc.t("nyx_mvp", { who = best }), "epic", "🏆")
		end
		if won then
			Fx.confetti(70)
			Sfx.play("break")
		end
	end
	task.delay(1.5, clear)
end

local function step(dt: number)
	if next(bodies) == nil then
		return
	end
	local clock = os.clock()
	local center = Config.World.stadium
	local ease = 1 - math.exp(-16 * dt)
	table.clear(roots)
	table.clear(frames)
	for key, body in bodies do
		if clock - body.seen > 0.7 then
			-- ya no está en el cuenco
			body.model:Destroy()
			bodies[key] = nil
			continue
		end
		body.x += (body.tx - body.x) * ease
		body.z += (body.tz - body.z) * ease
		local radius = math.sqrt(body.x * body.x + body.z * body.z)
		local y = center.Y + Layout.bowlHeight(radius)
		local lean = if key == 0 then 0.06 else 0.06 + (1 - body.spin) * 0.5
		body.lying += ((if body.spin <= 0 then 1 else 0) - body.lying) * ease
		local turn = clock * (if key == 0 then 12 else 22)
		-- caída: deja de girar y se queda de lado
		local pose = CFrame.Angles(lean * math.cos(clock * 8 + key), 0, lean * math.sin(clock * 8 + key))
			* CFrame.Angles(0, turn, 0)
		if body.lying > 0.02 then
			pose = pose:Lerp(CFrame.new(0, 1.2, 0) * CFrame.Angles(0, key, 0) * CFrame.Angles(1.35, 0, 0), body.lying)
		end
		table.insert(roots, body.root)
		table.insert(frames, CFrame.new(center.X + body.x, y, center.Z + body.z) * pose)
	end
	Make.move(roots, frames)
	if fighting() then
		if not Fx.isCalm() then
			angle += dt * 0.12
		end
		CameraRig.stadium(center, angle)
		clockText.Text = Fmt.clock(math.max(0, endsAt - workspace:GetServerTimeNow()))
	end
end

local function build()
	gui = Ui.screen("Nyx", 15)
	gui.Enabled = false
	bar = Ui.bar({
		parent = gui,
		-- entre las gemas y la columna del cielo y «Salir» (que empieza en 0.715)
		size = UDim2.fromScale(0.33, 0.085),
		position = UDim2.fromScale(0.53, 0.02),
		anchor = Vector2.new(0.5, 0),
		color = Ui.RED,
	})
	clockText = Ui.text({
		Size = UDim2.fromScale(0.1, 0.06),
		Position = UDim2.fromScale(0.53, 0.115),
		AnchorPoint = Vector2.new(0.5, 0),
		maxText = 30,
		Parent = gui,
	})
	readText = Ui.text({
		Size = UDim2.fromScale(0.62, 0.075),
		Position = UDim2.fromScale(0.5, 0.7),
		AnchorPoint = Vector2.new(0.5, 1),
		stroke = 3,
		maxText = 40,
		Parent = gui,
	})
	Panels.add({
		name = "nyx",
		title = function()
			return Loc.t("nyx_here")
		end,
		color = Ui.RED,
		size = Vector2.new(0.42, 0.56),
		build = function(body: Frame)
			Preview.new(TopArt.pieces("lanegra"), {
				parent = body,
				size = UDim2.fromScale(0.8, 0.62),
				position = UDim2.fromScale(0.5, 0.02),
				anchor = Vector2.new(0.5, 0),
				spin = true,
			})
			Ui.button({
				parent = body,
				text = Loc.t("nyx_join"),
				color = Ui.GREEN,
				size = UDim2.fromScale(0.72, 0.28),
				position = UDim2.fromScale(0.5, 0.96),
				anchor = Vector2.new(0.5, 1),
				onClick = function()
					Net.fire("JoinNyx", true)
					Panels.close()
				end,
			})
		end,
	})
end

function NyxView.start()
	folder = Instance.new("Folder")
	folder.Name = "Stadium"
	folder.Parent = workspace
	plots = workspace:WaitForChild("Map"):WaitForChild("Plots")
	build()
	Net.on("Nyx", function(what: string, a: any, b: any, c: any)
		if what == "begin" then
			begin(a, b)
		elseif what == "rescue" then
			onRescue(a, b, c)
		else
			finish(a, b)
		end
	end)
	Net.on("NyxState", onState)
	Net.on("NyxHit", onHit)
	Store.on("fighting", function(on: boolean)
		gui.Enabled = on
		Launcher.setNyx(on)
		if on then
			Launcher.setBlocked(math.max(0, read))
		elseif not RunView.isPlaying() then
			CameraRig.release()
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return NyxView
