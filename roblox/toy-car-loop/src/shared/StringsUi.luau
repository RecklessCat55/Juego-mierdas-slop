--!strict
--[[ Textos de los menús, el editor de puertas, el tutorial y los consejos. ]]

local Loc = require(script.Parent.Kit.Loc)

local strings: Loc.Table = {}

local function add(key: string, en: string, es: string, pt: string)
	strings[key] = { en = en, es = es, pt = pt }
end

-- ── marcador ──
add("builder", "Gates", "Puertas", "Portões")
add("tracks", "Tracks", "Pistas", "Pistas")
add("hud_can_rebirth", "You can REBIRTH! ♻️", "¡Ya puedes RENACER! ♻️", "Já dá pra RENASCER! ♻️")

-- ── editor de puertas ──
add("bld_done", "Done", "Listo", "Pronto")
add("bld_start", "START", "SALIDA", "LARGADA")
add("bld_finish", "FINISH", "META", "CHEGADA")
add("bld_new", "New gate", "Otra puerta", "Novo portão")
add("bld_free", "{a}/{b} gates", "{a}/{b} puertas", "{a}/{b} portões")
add("bld_lap", "Per lap:", "Por vuelta:", "Por volta:")
add("bld_lap_all", "All {n} cars, per lap:", "Tus {n} coches, por vuelta:", "Seus {n} carros, por volta:")
add("bld_sec", "Per second:", "Por segundo:", "Por segundo:")
add("bld_pick", "Tap 2 gates to swap them", "Toca 2 puertas para cambiarlas", "Toque 2 portões para trocar")
add("bld_pick2", "Now tap another gate to swap", "Ahora toca otra para cambiarlas", "Agora toque outro para trocar")
add("bld_upgrade", "Upgrade", "Subir", "Subir")
add("bld_remove", "Remove", "Quitar", "Tirar")
add("bld_sure", "Sure?", "¿Seguro?", "Certeza?")
add("bld_max", "MAX level", "Nivel MÁX", "Nível MÁX")
add("bld_best", "Best lap", "Mi vuelta", "Minha volta")
add("bld_idea", "Idea!", "¡Idea!", "Ideia!")
add("bld_no_idea", "Great order!", "¡Gran orden!", "Ótima ordem!")
add("bld_catalog", "Pick a new gate", "Elige una puerta", "Escolha um portão")
add("bld_back", "Back", "Volver", "Voltar")
add("bld_locked", "Rebirth {n}", "Renacer {n}", "Renascer {n}")
add("bld_full", "No room: remove one", "Sin sitio: quita una", "Sem vaga: tire um")
add("bld_limit", "You have the max", "Ya tienes el máximo", "Você já tem o máximo")
add("bld_near", "Almost {combo}! Add {gate}", "¡Casi {combo}! Pon {gate}", "Quase {combo}! Ponha {gate}")
add(
	"bld_near_change",
	"Almost {combo}! Change {from} for {gate}",
	"¡Casi {combo}! Cambia {from} por {gate}",
	"Quase {combo}! Troque {from} por {gate}"
)
add("bld_car", "Your best car", "Tu mejor coche", "Seu melhor carro")
add("bld_combos", "Combos", "Combos", "Combos")
add("bld_total", "One lap", "Una vuelta", "Uma volta")
add("bld_record", "Record: {cash}", "Récord: {cash}", "Recorde: {cash}")
add("bld_party", "Party lap (1 of 5): {cash}", "Vuelta fiesta (1 de 5): {cash}", "Volta festa (1 de 5): {cash}")
add("bld_speed", "speed", "rapidez", "rapidez")

-- ── álbum ──
add(
	"alb_count",
	"{a}/{b} cars · +{c}% cash forever",
	"{a}/{b} coches · +{c}% dinero siempre",
	"{a}/{b} carros · +{c}% dinheiro sempre"
)
add(
	"alb_new",
	"New car = +2% · New finish = +0.5%",
	"Coche nuevo = +2% · Acabado nuevo = +0,5%",
	"Carro novo = +2% · Acabamento novo = +0,5%"
)
add("alb_nyx", "Beat Nyx {a}/{b}", "Gana a Nyx {a}/{b}", "Vença a Nyx {a}/{b}")

-- ── circuitos ──
add("trk_use", "Use this", "Usar", "Usar")
add("trk_using", "Your track", "Tu pista", "Sua pista")
add("trk_locked", "🔒 Rebirth {n}", "🔒 Renacer {n}", "🔒 Renascer {n}")
add("trk_stunt", "{icon} {kmh} km/h = x{b}", "{icon} {kmh} km/h = x{b}", "{icon} {kmh} km/h = x{b}")
add("trk_flat", "Easy and flat", "Fácil y llano", "Fácil e plano")

-- ── renacer ──
add("rb_title", "Start again, but RICHER!", "¡Empieza de nuevo, pero más RICO!", "Comece de novo, mais RICO!")
add("rb_lose", "You lose", "Pierdes", "Você perde")
add("rb_get", "You get", "Ganas", "Você ganha")
add("rb_keep", "You keep", "Conservas", "Você mantém")
add("rb_lose_cash", "All your cash", "Todo tu dinero", "Todo o seu dinheiro")
add(
	"rb_lose_up",
	"Engine, speed, spare car spots",
	"Motor, velocidad y sitios de sobra",
	"Motor, velocidade e vagas de sobra"
)
add("rb_lose_gates", "Your gates (back to one +)", "Tus puertas (queda una +)", "Seus portões (fica um +)")
add(
	"rb_lose_cars",
	"Cars (only your best {n} stay)",
	"Coches (quedan los {n} mejores)",
	"Carros (ficam os {n} melhores)"
)
add(
	"rb_lose_price",
	"Upgrades and gates cost x{n}",
	"Mejoras y puertas cuestan x{n}",
	"Melhorias e portões custam x{n}"
)
add("rb_get_cash", "Cash x{a} → x{b}", "Dinero x{a} → x{b}", "Dinheiro x{a} → x{b}")
add("rb_get_slot", "+1 gate spot", "+1 sitio de puerta", "+1 vaga de portão")
add("rb_get_track", "New track: {name}", "Pista nueva: {name}", "Pista nova: {name}")
add("rb_get_gates", "New gates: {list}", "Puertas nuevas: {list}", "Portões novos: {list}")
add("rb_get_gems", "+{n} gems", "+{n} gemas", "+{n} gemas")
add(
	"rb_keep_all",
	"Album, gems, perks and Robux items",
	"Álbum, gemas, ventajas y compras",
	"Álbum, gemas, vantagens e compras"
)
add("rb_go", "Rebirth! ({cash})", "¡Renacer! ({cash})", "Renascer! ({cash})")
add("rb_sure", "Tap again to rebirth", "Toca otra vez para renacer", "Toque de novo p/ renascer")
add("rb_max", "MAX rebirths!", "¡Renaceres al MÁXIMO!", "Renascimentos no MÁXIMO!")

-- ── ventajas ──
add("perk_cash", "Cash +10%", "Dinero +10%", "Dinheiro +10%")
add("perk_turbo", "Perfect turbo +0.1x", "Turbo perfecto +0,1x", "Turbo perfeito +0,1x")
add("perk_sale", "Parade cars -3%", "Coches -3%", "Carros -3%")
add("perk_offline", "Away: +1 h and +5%", "Fuera: +1 h y +5%", "Fora: +1 h e +5%")

-- ── avisos ──
add("feed_new", "NEW CAR!", "¡COCHE NUEVO!", "CARRO NOVO!")
add("feed_got", "You got {what}", "¡Tienes {what}!", "Você ganhou {what}!")
add("feed_sold", "Slower car sold: +{cash}", "Coche peor vendido: +{cash}", "Carro pior vendido: +{cash}")
add("feed_album", "{what}: saved in your album", "{what}: guardado en tu álbum", "{what}: salvo no seu álbum")
add("feed_shout", "{who} got {what}!", "¡{who} tiene {what}!", "{who} pegou {what}!")
add("feed_combo", "{combo} combo! x{n}", "¡Combo {combo}! x{n}", "Combo {combo}! x{n}")

-- ── tutorial (como mucho 8 palabras) ──
add("tuto_turbo", "Hold to go FAST!", "¡Mantén pulsado y corre!", "Segure e acelere!")
add("tuto_green", "Let go on GREEN!", "¡Suelta en el VERDE!", "Solte no VERDE!")
add("tuto_engine", "Buy it: cars earn more!", "¡Cómpralo: ganas más!", "Compre: ganhe mais!")
add("tuto_builder", "Time for a new gate!", "¡Hora de otra puerta!", "Hora de um novo portão!")
add("tuto_add", "Tap here to add", "Toca aquí para añadir", "Toque aqui para adicionar")
add("tuto_times", "Get the ×2 gate!", "¡Coge la puerta ×2!", "Pegue o portão ×2!")
add("tuto_fix", "Wait… the order is wrong!", "Espera… ¡el orden está mal!", "Opa… a ordem tá errada!")
add("tuto_tap", "Tap this gate", "Toca esta puerta", "Toque neste portão")
add("tuto_swap", "Now this one: more money!", "Ahora esta: ¡más dinero!", "Agora este: mais dinheiro!")
add("tuto_back", "Great! Back to the track", "¡Bien! Vuelve a la pista", "Boa! Volte pra pista")
add("tuto_car", "Buy this car!", "¡Compra este coche!", "Compre este carro!")
add("tuto_more", "Keep upgrading!", "¡Sigue mejorando!", "Continue melhorando!")
add("tuto_quest", "A prize is waiting!", "¡Tienes un premio!", "Tem prêmio pra você!")

-- ── consejos de una sola vez ──
add("tip_green", "Release on green for bonus cash", "Suelta en verde y ganas más", "Solte no verde e ganhe mais")
add("tip_order", "A better gate order exists!", "¡Hay un orden de puertas mejor!", "Há uma ordem de portões melhor!")
add(
	"tip_combo",
	"Some gates together pay extra!",
	"¡Hay puertas que juntas pagan más!",
	"Portões juntos pagam mais!"
)
add("tip_spots", "More spots = more cars!", "¡Más sitios = más coches!", "Mais vagas = mais carros!")
add("tip_stunt", "Go faster: the loop pays!", "¡Ve más rápido: el rizo paga!", "Corra mais: o looping paga!")
add("tip_auto", "Auto turbo unlocked!", "¡Turbo automático listo!", "Turbo automático liberado!")
add(
	"tip_rebirth",
	"Rebirth: new track, more money",
	"Renacer: pista nueva y más dinero",
	"Renascer: pista nova e mais dinheiro"
)
add("tip_perks", "Gems buy perks forever", "Las gemas dan ventajas para siempre", "Gemas dão vantagens pra sempre")
add("tip_race", "Race against Nyx! Join in", "¡Carrera contra Nyx! Apúntate", "Corrida contra a Nyx! Entre")

return strings
