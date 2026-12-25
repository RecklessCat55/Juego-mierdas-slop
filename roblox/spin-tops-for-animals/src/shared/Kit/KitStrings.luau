--!strict
--[[ Textos comunes a los dos juegos (EN base · ES · PT). ]]

local Loc = require(script.Parent.Loc)

local strings: Loc.Table = {
	shop = { en = "Shop", es = "Tienda", pt = "Loja" },
	quests = { en = "Quests", es = "Misiones", pt = "Missões" },
	daily = { en = "Daily", es = "Diario", pt = "Diário" },
	daily_title = { en = "Daily Rewards", es = "Premio diario", pt = "Prêmio diário" },
	gifts = { en = "Gifts", es = "Regalos", pt = "Presentes" },
	gifts_title = { en = "Free Playtime Gifts", es = "Regalos por jugar", pt = "Presentes por jogar" },
	settings = { en = "Settings", es = "Ajustes", pt = "Ajustes" },
	invite = { en = "Invite", es = "Invitar", pt = "Convidar" },
	index = { en = "Index", es = "Álbum", pt = "Álbum" },
	rebirth = { en = "Rebirth", es = "Renacer", pt = "Renascer" },

	claim = { en = "Claim!", es = "¡Cobrar!", pt = "Pegar!" },
	claimed = { en = "Claimed", es = "Cobrado", pt = "Pego" },
	owned = { en = "Owned", es = "Ya es tuyo", pt = "É seu" },
	soon = { en = "Soon", es = "Pronto", pt = "Em breve" },
	day_n = { en = "Day {n}", es = "Día {n}", pt = "Dia {n}" },
	ready = { en = "Ready!", es = "¡Listo!", pt = "Pronto!" },
	max = { en = "MAX", es = "MÁX", pt = "MÁX" },
	all = { en = "ALL", es = "TODO", pt = "TUDO" },
	per_sec = { en = "{n}/s", es = "{n}/s", pt = "{n}/s" },
	close = { en = "Close", es = "Cerrar", pt = "Fechar" },
	yes = { en = "Yes!", es = "¡Sí!", pt = "Sim!" },

	music = { en = "Music", es = "Música", pt = "Música" },
	sfx = { en = "Sounds", es = "Sonidos", pt = "Sons" },
	voice = { en = "Announcer", es = "Presentador", pt = "Locutor" },
	low = { en = "Fewer effects", es = "Menos efectos", pt = "Menos efeitos" },
	on = { en = "ON", es = "SÍ", pt = "SIM" },
	off = { en = "OFF", es = "NO", pt = "NÃO" },
	code_hint = { en = "Type a code…", es = "Escribe un código…", pt = "Digite um código…" },
	redeem = { en = "Redeem", es = "Canjear", pt = "Resgatar" },
	code_bad = { en = "That code does not work", es = "Ese código no funciona", pt = "Esse código não funciona" },
	code_used = { en = "You already used it", es = "Ya lo has usado", pt = "Você já usou" },
	credits = { en = "A game by {who}", es = "Un juego de {who}", pt = "Um jogo de {who}" },

	invite_msg = {
		en = "Come play with me! We both get a gift 🎁",
		es = "¡Ven a jugar conmigo! Regalo para los dos 🎁",
		pt = "Vem jogar comigo! Presente para os dois 🎁",
	},
	invite_no = {
		en = "Invites are not available here",
		es = "Aquí no se puede invitar",
		pt = "Convites não disponíveis aqui",
	},
	friend_boost = {
		en = "Friends here: +{n}% cash",
		es = "Amigos aquí: +{n}% dinero",
		pt = "Amigos aqui: +{n}% dinheiro",
	},

	got = { en = "+{what}", es = "+{what}", pt = "+{what}" },
	got_pass = { en = "Unlocked: {what}!", es = "¡Desbloqueado: {what}!", pt = "Desbloqueado: {what}!" },
	gems_n = { en = "{n} gems", es = "{n} gemas", pt = "{n} gemas" },
	boost_n = { en = "{what} · {t}", es = "{what} · {t}", pt = "{what} · {t}" },
	watch_ad = { en = "Watch ad", es = "Ver anuncio", pt = "Ver anúncio" },
	ad_note = {
		en = "Optional: watch a short ad to get this reward",
		es = "Opcional: mira un anuncio corto y llévate esto",
		pt = "Opcional: veja um anúncio curto e ganhe isto",
	},
	no_cash = { en = "Not enough cash", es = "Te falta dinero", pt = "Falta dinheiro" },
	no_gems = { en = "Not enough gems", es = "Te faltan gemas", pt = "Faltam gemas" },
	best_value = { en = "BEST VALUE", es = "LA MEJOR OFERTA", pt = "MELHOR OFERTA" },
	-- progreso, gemas y tableros
	perks = { en = "Gems", es = "Gemas", pt = "Gemas" },
	level_n = { en = "Lv. {n}", es = "Nv. {n}", pt = "Nv. {n}" },
	offline = { en = "While you were away…", es = "Mientras no estabas…", pt = "Enquanto você estava fora…" },
	offline_d = { en = "You earned {cash}", es = "Has ganado {cash}", pt = "Você ganhou {cash}" },
	collect = { en = "Nice!", es = "¡Genial!", pt = "Legal!" },
	party_on = {
		en = "🎉 {who} started a PARTY: x2 cash for everyone!",
		es = "🎉 ¡{who} monta una FIESTA: x2 dinero para todos!",
		pt = "🎉 {who} fez uma FESTA: x2 dinheiro para todos!",
	},
	boost_x2cash = { en = "x2 cash", es = "x2 dinero", pt = "x2 dinheiro" },
	boost_party = { en = "Party x2", es = "Fiesta x2", pt = "Festa x2" },
	board_earned = { en = "TOP EARNERS", es = "LOS MÁS RICOS", pt = "MAIS RICOS" },
	board_rebirths = { en = "TOP REBIRTHS", es = "MÁS RENACERES", pt = "MAIS RENASCIMENTOS" },
	in_time = { en = "in {t}", es = "en {t}", pt = "em {t}" },
	r_Common = { en = "Common", es = "Común", pt = "Comum" },
	r_Rare = { en = "Rare", es = "Raro", pt = "Raro" },
	r_Epic = { en = "Epic", es = "Épico", pt = "Épico" },
	r_Legendary = { en = "Legendary", es = "Legendario", pt = "Lendário" },
	r_Mythic = { en = "Mythic", es = "Mítico", pt = "Mítico" },
	r_Secret = { en = "SECRET", es = "SECRETO", pt = "SECRETO" },
}

return strings
