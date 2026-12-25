--!strict
--[[ Remotos que usa el kit. Cada juego los mezcla con los suyos en Remotes.luau. ]]

local Net = require(script.Parent.Net)
local V = require(script.Parent.Validators)

local calm = { perSecond = 2, burst = 5 }

local list: Net.RemoteList = {
	-- servidor → cliente
	State = { dir = "S2C" },
	Reward = { dir = "S2C" },
	Toast = { dir = "S2C" },
	-- cliente → servidor
	Ready = { dir = "C2S", args = {}, rate = { perSecond = 1, burst = 3 } },
	BuyPass = { dir = "C2S", args = { V.text(32) }, rate = calm },
	BuyProduct = { dir = "C2S", args = { V.text(32) }, rate = calm },
	WatchAd = { dir = "C2S", args = { V.text(32) }, rate = { perSecond = 0.5, burst = 2 } },
	ClaimQuest = { dir = "C2S", args = { V.integer(1, 3) }, rate = calm },
	ClaimDaily = { dir = "C2S", args = {}, rate = calm },
	ClaimGift = { dir = "C2S", args = {}, rate = calm },
	Redeem = { dir = "C2S", args = { V.text(24) }, rate = { perSecond = 0.5, burst = 4 } },
	InviteOpened = { dir = "C2S", args = {}, rate = calm },
	SetSetting = { dir = "C2S", args = { V.text(16), V.boolean }, rate = { perSecond = 3, burst = 6 } },
	Tip = { dir = "C2S", args = { V.text(24) }, rate = calm },
	Cheat = { dir = "C2S", args = { V.text(120) }, rate = calm },
}

return list
