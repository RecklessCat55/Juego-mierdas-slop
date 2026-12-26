--!nocheck
--[[ Lo que las partidas comunes necesitan saber de este juego. ]]
return {
	ventanas = {
		"shop",
		"tops",
		"pets",
		"quests",
		"gifts",
		"index",
		"rebirth",
		"perks",
		"daily",
		"duel",
		"settings",
		"zones",
		"offline",
	},
	gemas = "gems_s",
	codigo = "RELEASE",
	codigoGemas = 20,
	--- lo que puede ganar alguien en un rato sin hacer trampas (el premio diario da 500)
	dineroNormal = 1500,
	validas = {
		Upgrade = { "power", true },
		BuyTop = { "rubber" },
		SetStart = { 1 },
		Launch = { 0.9, 0 },
		SetSetting = { "music", true },
	},
}
