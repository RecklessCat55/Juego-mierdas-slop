--!strict
--[[
	Duelos de animales entre jugadores (docs/DUELOS.md). Todo lo decide el servidor: el
	cliente pide retar, manda números de animales de su corral y una jugada. La jugada del
	rival no sale de aquí hasta que han elegido los dos (de él sólo se dice «ya ha
	elegido»). Nada se apuesta ni se pierde, y el premio de cada duelo se paga una vez.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local DuelBook = require(Shared.Util.DuelBook)
local DuelSim = require(Shared.Util.DuelSim)
local Net = require(Shared.Kit.Net)
local Rng = require(Shared.Kit.Rng)
local Types = require(Shared.Types)

local Kit = script.Parent.Parent.Kit
local Data = require(Kit.Data)
local ProfileStore = require(Kit.Vendor.ProfileStore) :: any
local Pub = require(Kit.Pub)
local Rewards = require(Kit.Rewards)
local Stats = require(Kit.Stats)

local Nyx = require(script.Parent.Nyx)
local Progress = require(script.Parent.Progress)
local Runs = require(script.Parent.Runs)

local Duels = {}

--- peonza del rival de la casa (las peonzas no cambian nada en el duelo)
local HOUSE_TOP = "rubber"

type Seat = {
	--- nil = la casa
	player: Player?,
	userId: number,
	name: string,
	top: string,
	picked: boolean,
	ids: { number }?,
	move: number?,
}
type Match = {
	seats: { Seat },
	--- animales por equipo
	count: number,
	--- "team" (eligiendo), "intro", "move", "reveal" u "over"
	phase: string,
	--- os.clock() en el que se acaba la fase y en el que empezó la pelea
	deadline: number,
	startedAt: number,
	sim: DuelSim.State?,
	--- un Rng.Rng (sin anotar: el analizador no empareja sus genéricos al copiar la lista)
	rng: any,
}
--- Quien busca rival: a una persona concreta (`target`) o a quien sea.
type Ask = { target: Player?, ends: number }
type Invite = { from: Player, ends: number }

local matchOf: { [Player]: Match } = {}
local matches: { Match } = {}
local asks: { [Player]: Ask } = {}
--- un reto a la vez por persona
local invites: { [Player]: Invite } = {}
--- cuándo se retó por última vez a alguien (por UserId) y cada pareja «de>a»
local invitedAt: { [number]: number } = {}
local pairAt: { [string]: number } = {}
--- el duelo que se enseña en el cuenco de la plaza y cuántas veces ha cambiado
local featured: Match? = nil
local shown = 0
local closing = false
local seeds = Rng.new(os.time() * 17 + math.random(1, 1e6))

local function profileOf(player: Player): any?
	return Data.get(player)
end

local function toast(player: Player, key: string, kind: string, args: any?)
	Net.send(player, "Toast", key, kind, args)
end

local function send(seat: Seat, what: string, payload: any?)
	local player = seat.player
	if player and player.Parent == Players then
		Net.send(player, "Duel", what, payload)
	end
end

local function noDuels(player: Player): boolean
	local data = profileOf(player)
	return data ~= nil and data.settings.noDuels == true
end

--- Jugando a mano una tirada (el automático se pausa, así que no cuenta).
local function inRun(player: Player): boolean
	local data = profileOf(player)
	return data ~= nil and not data.auto and Runs.running(player)
end

--- Puede entrar en un duelo: con datos, con algún animal en el corral y libre.
local function canDuel(player: Player): boolean
	local data = profileOf(player)
	return data ~= nil and #data.pets >= 1 and matchOf[player] == nil and not Nyx.isFighting(player)
end

--- Se le puede mandar un reto ahora.
local function available(player: Player): boolean
	return canDuel(player) and not noDuels(player) and not inRun(player) and not invites[player] and not asks[player]
end

--- ¿Está aún demasiado reciente el último reto a esta persona?
local function tooSoon(from: Player, to: Player): boolean
	local now = os.clock()
	local last = invitedAt[to.UserId]
	local same = pairAt[`{from.UserId}>{to.UserId}`]
	return (last ~= nil and now - last < Config.Duel.quiet) or (same ~= nil and now - same < Config.Duel.again)
end

local function uninvite(player: Player)
	if invites[player] then
		invites[player] = nil
		if player.Parent == Players then
			Net.send(player, "Duel", "uninvite")
		end
	end
end

--- Retira lo que alguien estaba pidiendo, con sus retos.
local function withdraw(player: Player)
	if asks[player] then
		asks[player] = nil
		if player.Parent == Players then
			Net.send(player, "Duel", "waitover")
		end
	end
	for other, invite in invites do
		if invite.from == player then
			uninvite(other)
		end
	end
end

local function invite(from: Player, to: Player)
	local now = os.clock()
	invites[to] = { from = from, ends = now + Config.Duel.inviteTime }
	invitedAt[to.UserId] = now
	pairAt[`{from.UserId}>{to.UserId}`] = now
	Net.send(to, "Duel", "invite", { from = from.UserId, name = from.DisplayName, secs = Config.Duel.inviteTime })
end

-- ──────────────────────────── La pelea ────────────────────────────

--- Lo que se ve de un lado: sólo el que está en el cuenco y cuántos le quedan.
local function view(match: Match, index: number): any
	local seat = match.seats[index]
	local sim = match.sim :: DuelSim.State
	local side = sim.sides[index]
	local slot = math.min(side.at, #side.team)
	local fighter = side.team[slot]
	local wins: number? = nil
	local data = if seat.player then profileOf(seat.player) else nil
	if data then
		for _, list in { data.pets, data.lodge } do
			for _, pet in list do
				if pet.id == fighter.id then
					wins = pet.wins
				end
			end
		end
	end
	return {
		name = seat.name,
		house = seat.player == nil,
		top = seat.top,
		s = fighter.s,
		z = fighter.z,
		m = fighter.m,
		wins = wins or 0,
		slot = slot,
		trait = fighter.trait,
		used = fighter.used,
		dizzy = fighter.dizzy,
		left = DuelSim.left(sim, index),
		count = #side.team,
	}
end

--- El cuenco de la plaza: lo ya revelado, para quien quiera mirar.
local function publish(match: Match, clash: any?)
	if featured == nil then
		featured = match
	end
	if featured ~= match then
		return
	end
	local map = workspace:FindFirstChild("Map")
	local home = map and map:FindFirstChild("Duel")
	if home then
		shown += 1
		home:SetAttribute(
			"Show",
			HttpService:JSONEncode({ n = shown, a = view(match, 1), b = view(match, 2), clash = clash })
		)
	end
end

local function unpublish(match: Match)
	if featured ~= match then
		return
	end
	-- se queda un momento a la vista; si nadie lo ocupa, se vacía
	local last = shown
	featured = nil
	task.delay(4, function()
		local map = workspace:FindFirstChild("Map")
		local home = map and map:FindFirstChild("Duel")
		if home and shown == last and featured == nil then
			home:SetAttribute("Show", "")
		end
	end)
end

--- Suelta a la gente del duelo. Sólo la primera vez devuelve true.
local function close(match: Match): boolean
	if match.phase == "over" then
		return false
	end
	match.phase = "over"
	local at = table.find(matches, match)
	if at then
		table.remove(matches, at)
	end
	for _, seat in match.seats do
		local player = seat.player
		if player then
			matchOf[player] = nil
			Pub.set(player, "dueling", false)
		end
	end
	unpublish(match)
	return true
end

--- Se deshace antes de empezar (o al cerrar el servidor): sin ganador ni premio.
local function cancel(match: Match, gone: number?)
	if not close(match) then
		return
	end
	for index, seat in match.seats do
		if index ~= gone then
			send(seat, "cancel")
		end
	end
end

local function publishBook(player: Player, data: any)
	DuelBook.roll(data.duels, os.time())
	Pub.set(player, "duels", { paid = data.duels.paid, cups = data.duels.cups })
end

--- Las victorias van en el propio animal (en el corral o en la casita).
local function reward(data: any, team: { DuelSim.Fighter }, fought: number): { any }
	local medals: { any } = {}
	for slot = 1, math.min(fought, #team) do
		for _, list in { data.pets, data.lodge } do
			for _, pet: Types.Pet in list do
				if pet.id == team[slot].id then
					local before = DuelBook.medal(pet.wins)
					pet.wins = (pet.wins or 0) + 1
					local medal = DuelBook.medal(pet.wins)
					if medal > before then
						table.insert(medals, { s = pet.s, z = pet.z, m = pet.m, medal = medal })
					end
				end
			end
		end
	end
	return medals
end

--- Acaba el duelo y paga, una sola vez. `winner` 0 = empate; `gone` es quien se ha ido
--- o se ha rendido: no cobra nada.
local function finish(match: Match, winner: number, gone: number?)
	local sim = match.sim
	if not sim or not close(match) then
		return
	end
	for index, seat in match.seats do
		local player = seat.player
		if not player or player.Parent ~= Players then
			continue
		end
		local data = profileOf(player)
		if not data then
			continue
		end
		if index == gone then
			send(seat, "end", { result = "lose", quit = true, cash = 0, paid = false, cup = false, medals = {} })
			continue
		end
		local other = match.seats[3 - index]
		local house = other.player == nil
		local result: DuelBook.Result = if winner == 0 then "draw" elseif winner == index then "win" else "lose"
		local rival: string? = if house then nil else tostring(other.userId)
		DuelBook.roll(data.duels, os.time())
		local paid = DuelBook.canPay(data.duels, rival)
		local cash, cup, medals = 0, false, {} :: { any }
		if paid then
			-- primero se apunta: pase lo que pase después, no se paga dos veces
			DuelBook.count(data.duels, rival)
			local minutes, earned = DuelBook.prize(result, house)
			cash, cup = Rewards.cashFor(player, minutes), earned
			Rewards.grant(player, { kind = "cash", n = minutes }, "Duel", true)
			if cup then
				data.duels.cups += 1
				Stats.add(player, "cups", 1)
			end
			if result == "win" then
				medals = reward(data, sim.sides[index].team, sim.sides[index].at)
				Stats.add(player, "duelWins", 1)
				Progress.touchPets(player)
			end
		end
		Stats.add(player, "duels", 1)
		publishBook(player, data)
		send(seat, "end", {
			result = result,
			house = house,
			left = gone ~= nil,
			cash = cash,
			cup = cup,
			paid = paid,
			medals = medals,
		})
	end
end

local function openRound(match: Match)
	local sim = match.sim :: DuelSim.State
	match.phase = "move"
	match.deadline = os.clock() + Config.Duel.moveTime
	for _, seat in match.seats do
		-- la casa elige al empezar el choque, sin saber qué hará nadie
		seat.move = if seat.player then nil else match.rng:int(1, 3)
	end
	for _, seat in match.seats do
		send(seat, "round", { n = sim.round, secs = Config.Duel.moveTime })
	end
end

local function resolve(match: Match)
	local sim, round = DuelSim.step(match.sim :: DuelSim.State, match.seats[1].move, match.seats[2].move, match.rng)
	match.sim = sim
	match.phase = "reveal"
	local fell = round.fell[1] or round.fell[2]
	match.deadline = os.clock() + Config.Duel.revealTime + (if fell then 0.8 else 0)
	local views = { view(match, 1), view(match, 2) }
	for index, seat in match.seats do
		local other = 3 - index
		send(seat, "clash", {
			n = round.round,
			mine = round.moves[index],
			theirs = round.moves[other],
			auto = round.auto[index],
			win = if round.clash == 0 then 0 elseif round.clash == index then 1 else -1,
			hit = { round.hit[index], round.hit[other] },
			used = { round.used[index], round.used[other] },
			fell = { round.fell[index], round.fell[other] },
			me = views[index],
			foe = views[other],
		})
	end
	publish(match, { moves = round.moves, fell = round.fell, hit = round.hit, used = round.used })
end

--- Se cierra la elección de equipo: copias de los corrales y a pelear.
local function begin(match: Match)
	local teams: { { Types.Pet } } = {}
	local count = match.count
	for index, seat in match.seats do
		local player = seat.player
		if player then
			local data = profileOf(player)
			if not data or #data.pets < 1 then
				cancel(match)
				return
			end
			count = math.min(count, #data.pets)
			teams[index] = DuelBook.team(data.pets, seat.ids or data.duels.team, match.count)
			seat.top = data.top
		end
	end
	for index, seat in match.seats do
		local player = seat.player
		if player then
			local ids: { number } = {}
			for slot = 1, count do
				ids[slot] = teams[index][slot].id :: number
			end
			(profileOf(player) :: any).duels.team = ids
		else
			local other = match.seats[3 - index].player :: Player
			teams[index] = DuelBook.houseTeam(teams[3 - index], (profileOf(other) :: any).zone, match.rng)
		end
	end
	local sim = DuelSim.new(teams[1], teams[2])
	match.sim = sim
	match.phase = "intro"
	match.startedAt = os.clock()
	match.deadline = match.startedAt + Config.Duel.introTime
	for index, seat in match.seats do
		send(seat, "start", { me = view(match, index), foe = view(match, 3 - index) })
	end
	publish(match, nil)
end

--- Empareja a dos (`second` = nil: contra la casa) y abre la elección de equipo.
local function pairUp(first: Player, second: Player?)
	local people: { Player } = { first }
	if second then
		table.insert(people, second)
	end
	local count = Config.Duel.team
	local seats: { Seat } = {}
	for index, player in people do
		withdraw(player)
		uninvite(player)
		count = math.min(count, #(profileOf(player) :: any).pets)
		seats[index] = {
			player = player,
			userId = player.UserId,
			name = player.DisplayName,
			top = "wood",
			picked = false,
		}
	end
	if not second then
		seats[2] = { player = nil, userId = 0, name = "", top = HOUSE_TOP, picked = true }
	end
	local match: Match = {
		seats = seats,
		count = count,
		phase = "team",
		deadline = os.clock() + Config.Duel.teamTime,
		startedAt = 0,
		sim = nil,
		rng = Rng.new(math.floor(seeds:range(1, 2 ^ 31))),
	}
	table.insert(matches, match)
	for index, seat in seats do
		local player = seat.player
		if player then
			matchOf[player] = match
			Pub.set(player, "dueling", true)
			player:SetAttribute("Duel", "busy")
			-- la tirada en curso se cobra entera; el automático vuelve solo al acabar
			Progress.settle(player)
			local data = profileOf(player) :: any
			local other = seats[3 - index]
			send(seat, "team", {
				foe = other.name,
				house = other.player == nil,
				count = count,
				secs = Config.Duel.teamTime,
				ids = DuelBook.defaultTeam(data.pets, data.duels.team, count),
			})
		end
	end
end

-- ──────────────────────────── Lo que se pide ────────────────────────────

local function quit(player: Player)
	local match = matchOf[player]
	if not match then
		return
	end
	local mine = if match.seats[1].player == player then 1 else 2
	if match.phase == "team" then
		cancel(match)
	else
		finish(match, 3 - mine, mine)
	end
end

local function search(player: Player, target: Player?)
	asks[player] = { target = target, ends = os.clock() + Config.Duel.searchTime }
	Net.send(player, "Duel", "wait", {
		secs = Config.Duel.searchTime,
		name = if target then target.DisplayName else nil,
	})
end

local function ask(player: Player, kind: string, userId: number?)
	if kind == "cancel" then
		withdraw(player)
		return
	elseif kind == "quit" then
		quit(player)
		return
	end
	local data = profileOf(player)
	if not data or matchOf[player] or asks[player] then
		return
	end
	if #data.pets < 1 then
		toast(player, "duel_no_pets", "info")
		return
	elseif Nyx.isFighting(player) then
		toast(player, "duel_self_busy", "info")
		return
	elseif inRun(player) then
		toast(player, "duel_in_run", "info")
		return
	end
	if kind == "player" then
		local target = if userId then Players:GetPlayerByUserId(userId) else nil
		if not target or target == player then
			return
		end
		-- si también estaba buscando, ya está: los dos quieren
		local theirs = asks[target]
		if theirs and (theirs.target == player or theirs.target == nil) and canDuel(target) then
			pairUp(target, player)
			return
		end
		if not available(target) then
			toast(player, "duel_not_now", "info", { who = target.DisplayName })
			return
		end
		if tooSoon(player, target) then
			toast(player, "duel_later", "info", { who = target.DisplayName })
			return
		end
		uninvite(player)
		search(player, target)
		invite(player, target)
		return
	end
	-- la campana: quien ya esté buscando (a quien sea o a mí) juega conmigo
	for other, theirs in asks do
		if (theirs.target == nil or theirs.target == player) and canDuel(other) then
			pairUp(other, player)
			return
		end
	end
	uninvite(player)
	search(player, nil)
	for _, other in Data.players() do
		if other ~= player and other.Parent == Players and available(other) and not tooSoon(player, other) then
			invite(player, other)
		end
	end
end

local function answer(player: Player, yes: boolean)
	local pending = invites[player]
	if not pending then
		return
	end
	invites[player] = nil
	local from = pending.from
	local theirs = asks[from]
	if not theirs or os.clock() > pending.ends then
		return
	end
	if not yes then
		if theirs.target == player then
			toast(from, "duel_declined", "info", { who = player.DisplayName })
			Net.send(from, "Duel", "wait", { secs = math.max(0, theirs.ends - os.clock()) })
		end
		return
	end
	if not canDuel(player) then
		toast(player, "duel_self_busy", "info")
	elseif canDuel(from) then
		pairUp(from, player)
	end
end

local function team(player: Player, first: number, second: number?, third: number?)
	local match = matchOf[player]
	local data = profileOf(player)
	if not match or not data or match.phase ~= "team" then
		return
	end
	local mine = if match.seats[1].player == player then 1 else 2
	local seat = match.seats[mine]
	local ids: { number } = { first }
	for _, id in { second or false, third or false } :: { any } do
		if id then
			table.insert(ids, id)
		end
	end
	-- sólo números distintos de su corral, y justo los que tocan
	if seat.picked or #ids ~= match.count or not DuelBook.owns(data.pets, ids) then
		return
	end
	seat.ids, seat.picked = ids, true
	local other = match.seats[3 - mine]
	if other.picked then
		begin(match)
	else
		send(other, "ready")
	end
end

local function move(player: Player, number: number, chosen: number)
	local match = matchOf[player]
	if not match or match.phase ~= "move" or (match.sim :: DuelSim.State).round ~= number then
		return
	end
	local mine = if match.seats[1].player == player then 1 else 2
	local seat, other = match.seats[mine], match.seats[3 - mine]
	-- la primera que se elige es la que vale
	if seat.move then
		return
	end
	seat.move = chosen
	if other.player and not other.move then
		-- sólo que ha elegido; nunca qué
		send(other, "picked")
	else
		resolve(match)
	end
end

-- ──────────────────────────── El reloj ────────────────────────────

local function advance(match: Match, now: number)
	if now < match.deadline then
		return
	end
	if match.phase == "team" then
		begin(match)
	elseif match.phase == "intro" then
		openRound(match)
	elseif match.phase == "move" then
		resolve(match)
	elseif match.phase == "reveal" then
		local sim = match.sim :: DuelSim.State
		if sim.winner == nil and now - match.startedAt >= Config.Duel.limit then
			sim = DuelSim.timeUp(sim)
			match.sim = sim
		end
		if sim.winner ~= nil then
			finish(match, sim.winner)
		else
			openRound(match)
		end
	end
end

local function tick()
	local now = os.clock()
	for _, match in table.clone(matches) do
		advance(match, now)
	end
	for player, pending in invites do
		if now >= pending.ends or noDuels(player) then
			uninvite(player)
		end
	end
	for player, theirs in asks do
		if not canDuel(player) then
			withdraw(player)
		elseif now >= theirs.ends then
			-- nadie quiere: el rival de la casa, y se dice que lo es
			pairUp(player, nil)
		end
	end
	for _, player in Players:GetPlayers() do
		local state = "free"
		if noDuels(player) then
			state = "off"
		elseif not canDuel(player) or inRun(player) then
			state = "busy"
		end
		if player:GetAttribute("Duel") ~= state then
			player:SetAttribute("Duel", state)
		end
	end
end

local function leave(player: Player)
	withdraw(player)
	uninvite(player)
	local match = matchOf[player]
	if not match then
		return
	end
	local mine = if match.seats[1].player == player then 1 else 2
	-- antes de empezar (o si se apaga el servidor) no hay ganador ni premio
	if match.phase == "team" or closing or ProfileStore.IsClosing then
		cancel(match, mine)
	else
		finish(match, 3 - mine, mine)
	end
end

function Duels.init()
	Runs.blocked = function(player: Player): boolean
		return matchOf[player] ~= nil
	end
	Nyx.blocked = Runs.blocked
	Net.handle("DuelAsk", ask)
	Net.handle("DuelAnswer", answer)
	Net.handle("DuelTeam", team)
	Net.handle("DuelMove", move)
	Data.onLoad(55, function(player, data)
		Pub.set(player, "dueling", false)
		publishBook(player, data)
	end)
	Players.PlayerRemoving:Connect(leave)
end

function Duels.start()
	game:BindToClose(function()
		closing = true
		for _, match in table.clone(matches) do
			cancel(match)
		end
	end)
	while true do
		task.wait(0.1)
		tick()
	end
end

return Duels
