--!strict
--[[
	Pases y productos. Principios:
	· Sin azar de pago: lo que se compra se sabe exactamente (política de Roblox
	  sobre «paid random items»; así el juego vale para todos los países y edades).
	· ProcessReceipt idempotente: el id de compra se guarda en el perfil y sólo se
	  confirma cuando ese perfil YA está guardado. Ni cobros sin premio ni dobles.
	· Los ids los rellena la herramienta de publicación (ProductIds). Con id 0 el
	  botón no se ofrece en juegos publicados y en Studio la compra se simula.
]]

local AdService = game:GetService("AdService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Kit.Net)
local Signal = require(ReplicatedStorage.Shared.Kit.Signal)
local Try = require(ReplicatedStorage.Shared.Kit.Try)

local Analytics = require(script.Parent.Analytics)
local Data = require(script.Parent.Data)
local Pub = require(script.Parent.Pub)
local Rewards = require(script.Parent.Rewards)

export type Pass = { price: number, order: number }
export type Product = {
	price: number,
	order: number,
	--- Lista cerrada de premios: nunca aleatorios.
	rewards: { Rewards.Reward },
	--- Oferta única por jugador
	once: boolean?,
	--- Sólo se entrega viendo un anuncio (no aparece en la tienda)
	ad: boolean?,
}
export type Catalog = {
	passes: { [string]: Pass },
	products: { [string]: Product },
	ids: { passes: { [string]: number }, products: { [string]: number } },
}

local Market = {}

--- (jugador, clave del pase)
Market.PassGranted = Signal.new() :: Signal.Signal<Player, string>
--- (jugador, clave del producto)
Market.Bought = Signal.new() :: Signal.Signal<Player, string>

local RECEIPTS_KEPT = 60
--- esperas (s) entre consultas tras una compra: el «no» puede venir de la caché
local CONFIRM_WAITS = { 2, 4, 8, 15, 30, 60, 120 }
local catalog: Catalog
local productKeyById: { [number]: string } = {}
local passKeyById: { [number]: string } = {}
local owned: { [Player]: { [string]: boolean } } = {}
local confirming: { [Player]: { [string]: boolean? } } = {}

local function publish(player: Player)
	Pub.set(player, "passes", owned[player] or {})
end

function Market.owns(player: Player, passKey: string): boolean
	local mine = owned[player]
	return mine ~= nil and mine[passKey] == true
end

local function grantPass(player: Player, key: string, isNew: boolean)
	local mine = owned[player]
	if not mine or mine[key] then
		return
	end
	mine[key] = true
	-- atributo replicado: cualquier sistema (o cliente) puede adornar a quien tiene VIP
	if key == "vip" then
		player:SetAttribute("Vip", true)
	end
	publish(player)
	Market.PassGranted:Fire(player, key)
	if isNew then
		Net.send(player, "Reward", "pass", nil, key, "Shop")
		Analytics.event(player, "Pass_" .. key)
	end
end

--- Si Roblox dice que tiene el pase. nil = no se ha podido preguntar.
local function askPass(player: Player, id: number): boolean?
	local ok, has = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	if not ok then
		return nil
	end
	return has == true
end

--- Al entrar: un «no» vale, pero un error se reintenta mientras siga dentro.
local function loadPass(player: Player, key: string, id: number)
	local delay = 2
	while player.Parent == Players and not Market.owns(player, key) do
		local has = askPass(player, id)
		if has ~= nil then
			if has then
				grantPass(player, key, false)
			end
			return
		end
		task.wait(delay)
		delay = math.min(delay * 2, 60)
	end
end

--- La señal de compra la puede falsificar el cliente: sólo avisa de que hay que
--- preguntar. Una sola tanda a la vez por persona y pase.
local function confirmPurchase(player: Player, key: string, id: number)
	local mine = confirming[player]
	if not mine then
		mine = {}
		confirming[player] = mine
	end
	if mine[key] then
		return
	end
	mine[key] = true
	-- la primera consulta va enseguida y después se espera cada vez más
	for attempt = 1, #CONFIRM_WAITS + 1 do
		if attempt > 1 then
			task.wait(CONFIRM_WAITS[attempt - 1])
		end
		if player.Parent ~= Players or Market.owns(player, key) then
			break
		end
		if askPass(player, id) then
			grantPass(player, key, true)
			break
		end
	end
	mine[key] = nil
end

local function loadPasses(player: Player)
	owned[player] = {}
	publish(player)
	for key, id in catalog.ids.passes do
		if id > 0 then
			task.spawn(loadPass, player, key, id)
		end
	end
end

local function deliver(player: Player, data: any, key: string)
	local product = catalog.products[key]
	for index, reward in product.rewards do
		Rewards.grant(player, reward, "Purchase", index > 1)
	end
	data.stats.purchases = (data.stats.purchases or 0) + 1
	if product.once then
		data.once[key] = true
		Pub.set(player, "once", data.once)
	end
	Market.Bought:Fire(player, key)
	Analytics.event(player, "Buy_" .. key)
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local key = productKeyById[receipt.ProductId]
	if not player or not key then
		return later
	end
	-- Roblox sólo repite el recibo al volver a entrar o con otra compra: si el
	-- perfil aún está cargando, se espera aquí
	while not Data.profile(player) and player.Parent == Players do
		task.wait(0.5)
	end
	local profile = Data.profile(player)
	if not profile or not profile:IsActive() then
		return later
	end
	local purchaseId = tostring(receipt.PurchaseId)
	local receipts = profile.Data.receipts
	if not table.find(receipts, purchaseId) then
		local ok, err = Try(function()
			deliver(player, profile.Data, key)
		end)
		if not ok then
			warn(`[Market] no se pudo entregar {key}: {err}`)
			return later
		end
		while #receipts >= RECEIPTS_KEPT do
			table.remove(receipts, 1)
		end
		table.insert(receipts, purchaseId)
	end
	-- se confirma a Roblox sólo cuando la compra consta en el DataStore; hasta
	-- entonces se insiste con calma (una clave admite pocas escrituras seguidas)
	local deadline = os.clock() + 90
	local nextSave = 0
	while profile:IsActive() and os.clock() < deadline do
		local saved = profile.LastSavedData and profile.LastSavedData.receipts
		if saved and table.find(saved, purchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		if os.clock() >= nextSave then
			nextSave = os.clock() + 12
			profile:Save()
		end
		task.wait(0.5)
	end
	return later
end

local function promptPass(player: Player, key: string)
	if not catalog.passes[key] or Market.owns(player, key) then
		return
	end
	local id = catalog.ids.passes[key] or 0
	if id > 0 then
		MarketplaceService:PromptGamePassPurchase(player, id)
	elseif RunService:IsStudio() then
		grantPass(player, key, true)
	end
end

local function promptProduct(player: Player, key: string)
	local product = catalog.products[key]
	local data = Data.get(player)
	if not product or product.ad or not data or (product.once and data.once[key]) then
		return
	end
	local id = catalog.ids.products[key] or 0
	if id > 0 then
		MarketplaceService:PromptProductPurchase(player, id)
	elseif RunService:IsStudio() then
		deliver(player, data, key)
	end
end

--- Anuncio con premio (opcional para el jugador). El premio llega por ProcessReceipt.
local function showAd(player: Player, key: string)
	local product = catalog.products[key]
	local id = catalog.ids.products[key] or 0
	if not product or not product.ad or id == 0 then
		return
	end
	local ok, result = pcall(function()
		local reward = AdService:CreateAdRewardFromDevProductId(id)
		return AdService:ShowRewardedVideoAdAsync(player, reward)
	end)
	Analytics.event(player, if ok and result == Enum.ShowAdResult.ShowCompleted then "Ad_done" else "Ad_fail")
end

function Market.start(given: Catalog)
	catalog = given
	for key, id in given.ids.products do
		if id > 0 then
			productKeyById[id] = key
		end
	end
	for key, id in given.ids.passes do
		if id > 0 then
			passKeyById[id] = key
		end
	end
	Data.onLoad(15, function(player, data)
		loadPasses(player)
		Pub.set(player, "once", data.once)
	end)
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			owned[player] = nil
			confirming[player] = nil
		end)
	end)
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who: Instance, id: number, bought: boolean)
		local key = passKeyById[id]
		if bought and key and who:IsA("Player") then
			confirmPurchase(who, key, id)
		end
	end)
	Net.handle("BuyPass", promptPass)
	Net.handle("BuyProduct", promptProduct)
	Net.handle("WatchAd", showAd)
end

--- Para pruebas: entrega por el mismo camino que una compra real.
function Market.simulate(player: Player, key: string)
	local data = Data.get(player)
	if not data then
		return
	end
	if catalog.passes[key] then
		grantPass(player, key, true)
	elseif catalog.products[key] then
		deliver(player, data, key)
	end
end

return Market
