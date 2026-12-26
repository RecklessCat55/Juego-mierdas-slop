--!strict
--[[
	Clasificaciones globales (OrderedDataStore). Las cifras de estos juegos se salen
	de un entero, así que se guarda su logaritmo: el orden se conserva exacto y se
	recupera el valor con 6 cifras buenas.
	El resultado se publica como atributos en ReplicatedStorage y el cliente dibuja
	los paneles: una sola lectura por servidor sirve a todos.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(script.Parent.Data)

--- fila publicada: nombre, valor, id
type Row = { any }

--- `weekly`: la tabla empieza de cero cada semana (cambia de almacén los lunes, UTC);
--- `value` debe dar 0 a quien no haya hecho nada esta semana.
export type Board = { id: string, value: (player: Player, data: any) -> number, weekly: boolean? }

local Boards = {}

local REFRESH = 120
local TOP = 10
local SCALE = 1e12
local names: { [number]: string } = {}

function Boards.encode(value: number): number
	return math.floor(math.log10(math.max(0, value) + 1) * SCALE)
end

function Boards.decode(stored: number): number
	return 10 ^ (stored / SCALE) - 1
end

local function row(name: string, value: number, userId: number): Row
	local cells: Row = { name }
	cells[2] = value
	cells[3] = userId
	return cells
end

local function nameOf(userId: number): string
	local known = names[userId]
	if known then
		return known
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(name) == "string" then
		names[userId] = name
		return name
	end
	return "???"
end

local function refresh(board: Board, store: OrderedDataStore, folder: Folder)
	for _, player in Data.players() do
		local data = Data.get(player)
		if data then
			local encoded = Boards.encode(board.value(player, data))
			if encoded > 0 then
				pcall(function()
					store:SetAsync(tostring(player.UserId), encoded)
				end)
			end
		end
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, TOP)
	end)
	if not ok then
		return
	end
	local rows: { Row } = {}
	for _, entry in pages:GetCurrentPage() do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(rows, row(nameOf(userId), Boards.decode(entry.value), userId))
		end
	end
	folder:SetAttribute(board.id, HttpService:JSONEncode(rows))
end

function Boards.start(boards: { Board }, version: string)
	local folder = Instance.new("Folder")
	folder.Name = "Boards"
	folder.Parent = ReplicatedStorage
	if RunService:IsStudio() then
		-- en Studio, con los jugadores presentes basta para ver el panel vivo
		task.spawn(function()
			while true do
				for _, board in boards do
					local rows: { Row } = {}
					for _, player in Data.players() do
						local data = Data.get(player)
						if data then
							table.insert(rows, row(player.Name, board.value(player, data), player.UserId))
						end
					end
					table.sort(rows, function(a: Row, b: Row): boolean
						return a[2] > b[2]
					end)
					folder:SetAttribute(board.id, HttpService:JSONEncode(rows))
				end
				task.wait(10)
			end
		end)
		return
	end
	for index, board in boards do
		task.spawn(function()
			local function open(suffix: string): OrderedDataStore?
				local ok, store = pcall(function()
					return DataStoreService:GetOrderedDataStore(`Top_{board.id}_{version}{suffix}`)
				end)
				return if ok then store else nil
			end
			--- el jueves 1/1/1970 fue el día 0: con +3 la semana empieza en lunes
			local function suffixNow(): string
				return if board.weekly then `_{(os.time() // 86400 + 3) // 7}` else ""
			end
			local suffix = suffixNow()
			local store = open(suffix)
			if not store then
				return
			end
			-- escalonadas para no gastar el presupuesto de golpe
			task.wait(5 + index * 7)
			while true do
				local now = suffixNow()
				if now ~= suffix then
					suffix = now
					store = open(suffix) or store
				end
				refresh(board, store :: OrderedDataStore, folder)
				task.wait(REFRESH)
			end
		end)
	end
end

return Boards
