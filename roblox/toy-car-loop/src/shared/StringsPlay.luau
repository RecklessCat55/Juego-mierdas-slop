--!strict
--[[ Textos de la pista, el desfile y la carrera. ]]

local Loc = require(script.Parent.Kit.Loc)

local strings: Loc.Table = {}

local function add(key: string, en: string, es: string, pt: string)
	strings[key] = { en = en, es = es, pt = pt }
end

add("race_soon", "🏁 Nyx race {t}", "🏁 Carrera {t}", "🏁 Corrida {t}")

-- Pista
add("turbo_btn", "TURBO", "TURBO", "TURBO")
add("turbo_hold", "HOLD", "MANTÉN", "SEGURE")
add("turbo_release", "RELEASE!", "¡SUELTA!", "SOLTE!")
add("turbo_perfect", "PERFECT!", "¡PERFECTO!", "PERFEITO!")
add("turbo_perfect_x", "PERFECT x{n}!", "¡PERFECTO x{n}!", "PERFEITO x{n}!")
add("turbo_good", "Nice!", "¡Bien!", "Boa!")
add("turbo_weak", "Too soon", "Muy pronto", "Cedo demais")
add("turbo_crash", "SKID!", "¡DERRAPE!", "DERRAPOU!")
add("turbo_auto", "AUTO", "AUTO", "AUTO")
add("turbo_bonus", "💵 x{x} · {s}s", "💵 x{x} · {s}s", "💵 x{x} · {s}s")

-- Desfile, carrera y habitación
add("parade_buy", "BUY", "COMPRAR", "COMPRAR")
add("parade_gain", "+{cash} per lap", "+{cash} por vuelta", "+{cash} por volta")
add("parade_album", "Album only", "Sólo para el álbum", "Só para o álbum")
add("parade_no_gain", "Doesn't improve your track", "No mejora tu pista", "Não melhora sua pista")
add("parade_short", "You need {cash} more", "Te faltan {cash}", "Faltam {cash}")
add("parade_again", "Tap again to buy", "Toca otra vez para comprar", "Toque de novo para comprar")
add("parade_new", "NEW!", "¡NUEVO!", "NOVO!")
add("parade_rare", "{what} is on the belt!", "¡Sale {what}!", "Saiu {what}!")
add("parade_lost", "{who} got it first!", "¡{who} se lo ha llevado!", "{who} levou primeiro!")
add("parade_to_album", "Into the album · {cash} back", "Al álbum · recuperas {cash}", "No álbum · volta {cash}")
add("parade_r_Common", "Common", "Común", "Comum")
add("parade_r_Rare", "Rare", "Raro", "Raro")
add("parade_r_Epic", "Epic", "Épico", "Épico")
add("parade_r_Legendary", "Legendary", "Legendario", "Lendário")
add("parade_r_Mythic", "Mythic", "Mítico", "Mítico")
add("parade_r_Secret", "Secret", "Secreto", "Secreto")
add("race_title", "RACE VS NYX", "CARRERA CONTRA NYX", "CORRIDA CONTRA NYX")
add("race_join", "RACE!", "¡CORRER!", "CORRER!")
add("race_leave", "Leave", "Salir", "Sair")
add("race_starts", "Starts in {t}", "Sale en {t}", "Larga em {t}")
add("race_ready", "You're on the grid! {t}", "¡En la parrilla! {t}", "No grid! {t}")
add("race_late", "Still time to join! {t}", "¡Aún puedes entrar! {t}", "Ainda dá tempo! {t}")
add("race_live", "Race on · {t}", "En carrera · {t}", "Corrida rolando · {t}")
add("race_go", "GO!", "¡YA!", "JÁ!")
add("race_place", "#{n} of {total}", "{n}.º de {total}", "{n}º de {total}")
add("race_ahead", "Nyx is {m} m behind", "Nyx va {m} m detrás", "Nyx está {m} m atrás")
add("race_behind", "Nyx is {m} m ahead", "Nyx va {m} m delante", "Nyx está {m} m na frente")
add(
	"race_swipe",
	"◀  swipe to change lane  ▶",
	"◀  desliza para cambiar de carril  ▶",
	"◀  deslize para trocar de faixa  ▶"
)
add("race_keys", "A / D  or  ← →", "A / D  o  ← →", "A / D  ou  ← →")
add("race_green", "Release the turbo on GREEN!", "¡Suelta el turbo en VERDE!", "Solte o turbo no VERDE!")
add("race_won", "YOU BEAT NYX!", "¡HAS GANADO A NYX!", "VOCÊ VENCEU A NYX!")
add("race_lost", "Nyx wins this time", "Esta vez gana Nyx", "Desta vez a Nyx venceu")
add(
	"race_wins_left",
	"{n} more wins for Nyx's car",
	"Te faltan {n} victorias para su coche",
	"Faltam {n} vitórias para o carro dela"
)
add(
	"race_win_left",
	"1 more win for Nyx's car!",
	"¡1 victoria más y su coche es tuyo!",
	"Mais 1 vitória e o carro dela é seu!"
)
add("race_car_yours", "Nyx's car is yours!", "¡El coche de Nyx es tuyo!", "O carro da Nyx é seu!")
add("race_ok", "OK", "VALE", "OK")
add("race_beaten_by", "{who} beat Nyx!", "¡{who} ha ganado a Nyx!", "{who} venceu a Nyx!")
add("race_nyx_wins", "Nyx won the race", "Nyx ha ganado la carrera", "A Nyx venceu a corrida")
add(
	"room_cars",
	"{what} cars on the belt · worth x{n}",
	"Salen coches {what} · valen x{n}",
	"Saem carros {what} · valem x{n}"
)
add("room_lasts", "Lasts {t}", "Dura {t}", "Dura {t}")
add("room_next", "COMING UP", "LO QUE VIENE", "VEM AÍ")
add("room_live", "NOW", "AHORA", "AGORA")
add("room_race", "Nyx race", "Carrera de Nyx", "Corrida da Nyx")
add("room_earned", "Top earners", "Los más ricos", "Os mais ricos")
add("room_rebirths", "Top rebirths", "Más renacidos", "Mais renascidos")
add("room_first", "Be the first!", "¡Sé el primero!", "Seja o primeiro!")

return strings
