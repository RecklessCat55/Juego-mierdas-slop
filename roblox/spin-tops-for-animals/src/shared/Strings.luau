--!strict
--[[ Textos del juego: inglés (base) · español · portugués. ]]

local Loc = require(script.Parent.Kit.Loc)

local strings: Loc.Table = {}

local function add(key: string, en: string, es: string, pt: string)
	strings[key] = { en = en, es = es, pt = pt }
end

-- zonas
add("zone_meadow", "Meadow", "Pradera", "Campina")
add("zone_forest", "Forest", "Bosque", "Floresta")
add("zone_beach", "Beach", "Playa", "Praia")
add("zone_desert", "Desert", "Desierto", "Deserto")
add("zone_jungle", "Jungle", "Jungla", "Selva")
add("zone_savanna", "Savanna", "Sabana", "Savana")
add("zone_snow", "Snow Land", "Tierra Helada", "Terra Gelada")
add("zone_swamp", "Swamp", "Pantano", "Pântano")
add("zone_candy", "Candy Land", "Reino Caramelo", "Terra dos Doces")
add("zone_volcano", "Volcano", "Volcán", "Vulcão")
add("zone_space", "Space", "Espacio", "Espaço")
add("zone_void", "The Void", "El Vacío", "O Vazio")

-- animales
add("sp_chick", "Chick", "Pollito", "Pintinho")
add("sp_bunny", "Bunny", "Conejito", "Coelhinho")
add("sp_piggy", "Piggy", "Cerdito", "Porquinho")
add("sp_cow", "Cow", "Vaca", "Vaca")
add("sp_squirrel", "Squirrel", "Ardilla", "Esquilo")
add("sp_fox", "Fox", "Zorro", "Raposa")
add("sp_raccoon", "Raccoon", "Mapache", "Guaxinim")
add("sp_bear", "Bear", "Oso", "Urso")
add("sp_disco_cow", "Disco Cow", "Vaca Disco", "Vaca Disco")
add("sp_crab", "Crab", "Cangrejo", "Caranguejo")
add("sp_seagull", "Seagull", "Gaviota", "Gaivota")
add("sp_turtle", "Turtle", "Tortuga", "Tartaruga")
add("sp_flamingo", "Flamingo", "Flamenco", "Flamingo")
add("sp_gecko", "Gecko", "Geco", "Lagartixa")
add("sp_fennec", "Fennec", "Fénec", "Feneco")
add("sp_camel", "Camel", "Camello", "Camelo")
add("sp_scorpion", "Scorpion", "Escorpión", "Escorpião")
add("sp_taco_cat", "Taco Cat", "Gato Taco", "Gato Taco")
add("sp_frog", "Frog", "Rana", "Sapo")
add("sp_parrot", "Parrot", "Loro", "Papagaio")
add("sp_monkey", "Monkey", "Mono", "Macaco")
add("sp_tiger", "Tiger", "Tigre", "Tigre")
add("sp_meerkat", "Meerkat", "Suricata", "Suricato")
add("sp_zebra", "Zebra", "Cebra", "Zebra")
add("sp_giraffe", "Giraffe", "Jirafa", "Girafa")
add("sp_lion", "Lion", "León", "Leão")
add("sp_banana_duck", "Banana Duck", "Pato Plátano", "Pato Banana")
add("sp_penguin", "Penguin", "Pingüino", "Pinguim")
add("sp_seal", "Seal", "Foca", "Foca")
add("sp_polar_bear", "Polar Bear", "Oso Polar", "Urso Polar")
add("sp_mammoth", "Mammoth", "Mamut", "Mamute")
add("sp_duck", "Duck", "Pato", "Pato")
add("sp_beaver", "Beaver", "Castor", "Castor")
add("sp_crocodile", "Crocodile", "Cocodrilo", "Crocodilo")
add("sp_capybara", "Capybara", "Capibara", "Capivara")
add("sp_king_capybara", "King Capybara", "Rey Capibara", "Rei Capivara")
add("sp_gummy_bear", "Gummy Bear", "Osito de Goma", "Urso de Goma")
add("sp_cotton_sheep", "Cotton Sheep", "Oveja de Algodón", "Ovelha Algodão")
add("sp_donut_cat", "Donut Cat", "Gato Dónut", "Gato Donut")
add("sp_choco_moose", "Choco Moose", "Alce de Choco", "Alce de Choco")
add("sp_magma_slug", "Magma Slug", "Babosa de Magma", "Lesma de Magma")
add("sp_fire_fox", "Blaze Fox", "Zorro de Fuego", "Raposa de Fogo")
add("sp_lava_turtle", "Lava Turtle", "Tortuga de Lava", "Tartaruga de Lava")
add("sp_baby_dragon", "Baby Dragon", "Dragoncito", "Dragãozinho")
add("sp_robo_rex", "Robo Rex", "Robo Rex", "Robô Rex")
add("sp_alien_blob", "Alien Blob", "Bicho Alien", "Bicho Alien")
add("sp_moon_bunny", "Moon Bunny", "Conejo Lunar", "Coelho Lunar")
add("sp_astro_dog", "Astro Dog", "Perro Astronauta", "Cão Astronauta")
add("sp_space_whale", "Space Whale", "Ballena Espacial", "Baleia Espacial")
add("sp_shadow_cat", "Shadow Cat", "Gato Sombra", "Gato Sombra")
add("sp_glitch_goose", "Glitch Goose", "Ganso Glitch", "Ganso Glitch")
add("sp_void_axolotl", "Void Axolotl", "Ajolote del Vacío", "Axolote do Vazio")
add("sp_cosmic_unicorn", "Cosmic Unicorn", "Unicornio Cósmico", "Unicórnio Cósmico")
add("sp_galaxy_cat", "Galaxy Cat", "Gato Galaxia", "Gato Galáxia")
add("sp_queen_bee", "Queen Bee", "Abeja Reina", "Abelha Rainha")
add("sp_owl", "Owl", "Búho", "Coruja")
add("sp_flying_fish", "Flying Fish", "Pez Volador", "Peixe-Voador")
add("sp_goggle_vulture", "Goggle Vulture", "Buitre con Gafas", "Urubu de Óculos")
add("sp_toucan", "Toucan", "Tucán", "Tucano")
add("sp_bat", "Bat", "Murciélago", "Morcego")
add("sp_snow_dragon", "Snow Dragon", "Dragón de Nieve", "Dragão de Neve")
add("sp_dragonfly", "Dragonfly", "Libélula", "Libélula")
add("sp_gummy_fairy", "Gummy Fairy", "Hada Gominola", "Fada de Goma")
add("sp_drone", "Drone", "Dron", "Drone")
add("sp_phoenix", "Phoenix", "Fénix", "Fênix")
add("sp_star_whale", "Star Whale", "Ballena Estelar", "Baleia Estelar")
add("r_Flyer", "🪽 Flyer", "🪽 Volador", "🪽 Voador")
add("pop_air", "Air hit!", "¡En el aire!", "No ar!")
add("tip_flyer", "Jump off the ramp!", "¡Salta por la rampa!", "Pule pela rampa!")

add("size_1", "", "", "")
add("size_2", "Big", "Grande", "Grande")
add("size_3", "Huge", "Enorme", "Enorme")
add("size_4", "TITAN", "TITÁN", "TITÃ")
add("mut_1", "", "", "")
add("mut_2", "Golden", "de Oro", "de Ouro")
add("mut_3", "Frozen", "de Hielo", "de Gelo")
add("mut_4", "Shocked", "de Rayos", "de Raios")
add("mut_5", "Candy", "de Caramelo", "de Doce")
add("mut_6", "Rainbow", "Arcoíris", "Arco-íris")
add("mut_7", "Shadow", "de Sombra", "das Sombras")

-- peonzas
add("top_wood", "Wooden Top", "Peonza de Madera", "Pião de Madeira")
add("top_wood_d", "Grandpa's classic", "La clásica del abuelo", "O clássico do vovô")
add("top_rubber", "Bouncy Top", "Peonza Saltarina", "Pião Saltador")
add("top_rubber_d", "Hits cost 30% less spin", "Golpear gasta un 30% menos de giro", "Bater gasta 30% menos giro")
add("top_saw", "Saw Top", "Peonza Sierra", "Pião Serra")
add("top_saw_d", "45% chance to hit twice", "45% de golpear dos veces", "45% de bater duas vezes")
add("top_hammer", "Hammer Top", "Peonza Martillo", "Pião Martelo")
add("top_hammer_d", "Crits hit x5", "Los críticos pegan x5", "Críticos batem x5")
add("top_magnet", "Magnet Top", "Peonza Imán", "Pião Ímã")
add("top_magnet_d", "+70% magnet reach", "+70% de alcance del imán", "+70% de alcance do ímã")
add("top_drill", "Drill Top", "Peonza Taladro", "Pião Broca")
add("top_drill_d", "x3 damage to walls", "x3 de daño a los muros", "x3 de dano nos muros")
add("top_comet", "Comet Top", "Peonza Cometa", "Pião Cometa")
add(
	"top_comet_d",
	"Faster, and the first hit is x2.5",
	"Más rápida y el primer golpe x2.5",
	"Mais rápido e o 1º golpe x2.5"
)
add("top_storm", "Storm Top", "Peonza Tormenta", "Pião Tempestade")
add("top_storm_d", "Every KO zaps 2 more animals", "Cada KO electrocuta a 2 más", "Cada KO eletrocuta mais 2")
add("top_twin", "Twin Top", "Peonza Gemela", "Pião Gêmeo")
add("top_twin_d", "Every hit lands twice", "Todos los golpes son dobles", "Todos os golpes são duplos")
add("top_gravity", "Black Hole Top", "Peonza Agujero Negro", "Pião Buraco Negro")
add("top_gravity_d", "Hits everything nearby", "Golpea a todos los de alrededor", "Acerta todos por perto")
add("top_phoenix", "Phoenix Top", "Peonza Fénix", "Pião Fênix")
add(
	"top_phoenix_d",
	"Comes back once with 50% spin",
	"Renace una vez con 50% de giro",
	"Renasce uma vez com 50% de giro"
)
add("top_star", "Star Top", "Peonza Estrella", "Pião Estrela")
add("top_star_d", "Chains and x4 crits", "Cadenas y críticos x4", "Correntes e críticos x4")
add("top_crown", "Royal Top", "Peonza Real", "Pião Real")
add(
	"top_crown_d",
	"+10% cash. Starter Pack only",
	"+10% dinero. Sólo en el Pack Inicial",
	"+10% dinheiro. Só no Pacote Inicial"
)
add("top_lanegra", "La Negra", "La Negra", "La Negra")
add(
	"top_lanegra_d",
	"Beat Nyx {n} times to claim her top",
	"Gana a Nyx {n} veces y llévate su peonza",
	"Vença a Nyx {n} vezes e leve o pião dela"
)

-- especiales de peonza, racha y último tirón (docs/PARTIDA.md §12)
add("special_wood", "WHIRL!", "¡REMOLINO!", "REDEMOINHO!")
add("special_rubber", "SUPER BOUNCE!", "¡SUPERBOTE!", "SUPERPULO!")
add("special_saw", "BUZZ SAW!", "¡SIERRA!", "SERRA!")
add("special_hammer", "HAMMER!", "¡MARTILLAZO!", "MARTELADA!")
add("special_magnet", "VACUUM!", "¡IMANTAR!", "IMANTAR!")
add("special_drill", "MOLE!", "¡TOPO!", "TOUPEIRA!")
add("special_comet", "COMET!", "¡COMETA!", "COMETA!")
add("special_storm", "STORM!", "¡TORMENTA!", "TEMPESTADE!")
add("special_twin", "TWINS!", "¡GEMELAS!", "GÊMEOS!")
add("special_gravity", "BLACK HOLE!", "¡AGUJERO!", "BURACO!")
add("special_phoenix", "REBORN!", "¡RENACER!", "RENASCER!")
add("special_star", "STAR RAIN!", "¡ESTRELLAS!", "ESTRELAS!")
add("special_crown", "DECREE! x3", "¡DECRETO! x3", "DECRETO! x3")
add("special_lanegra", "CLAWS!", "¡ZARPAZO!", "GARRAS!")
add("tip_special", "Special ready! Tap it!", "¡Especial cargado! ¡Púlsalo!", "Especial pronto! Toque nele!")
add("pull", "PULL!", "¡TIRÓN!", "PUXÃO!")
add("pop_pull", "ONE MORE PUSH!", "¡ÚLTIMO TIRÓN!", "MAIS UM GÁS!")
add("tip_pull", "Press before the ring closes!", "¡Pulsa antes de que cierre el aro!", "Aperte antes do anel fechar!")
add("gold_launch", "GOLDEN LAUNCH!", "¡LANZAMIENTO DE ORO!", "LANÇAMENTO DE OURO!")

-- interfaz
add("launch", "LAUNCH!", "¡LANZA!", "LANÇAR!")
add("stop", "NOW!", "¡YA!", "JÁ!")
add("perfect", "PERFECT!", "¡PERFECTO!", "PERFEITO!")
add("good", "Good!", "¡Bien!", "Boa!")
add("weak", "Weak…", "Flojo…", "Fraco…")
add("combo", "COMBO x{n}", "COMBO x{n}", "COMBO x{n}")
add("auto", "AUTO", "AUTO", "AUTO")
add("auto_buy", "Auto-buy", "Auto-compra", "Auto-compra")
-- durante la tirada
add("dash", "DASH!", "¡EMBISTE!", "INVESTIR!")
add(
	"tip_dash",
	"Tap the field: your top DASHES there!",
	"¡Toca el campo y tu peonza EMBISTE hacia ahí!",
	"Toque no campo: o pião INVESTE para lá!"
)
add(
	"tip_dash_auto",
	"AUTO plays alone… but YOU can still DASH!",
	"El AUTO juega solo… ¡pero TÚ puedes EMBESTIR!",
	"O AUTO joga sozinho… mas VOCÊ pode INVESTIR!"
)
add("pop_smash", "SMASH!", "¡GOLPAZO!", "PANCADA!")
add("pop_crack", "CRACK!", "¡CRAC!", "CRAC!")
add("pop_dodge", "DODGED!", "¡ESQUIVA!", "DESVIOU!")
add("pop_boing", "BOING!", "¡BOING!", "BOING!")
add("pop_boom", "BOOM!", "¡PUM!", "BUM!")
add("pop_carom", "CAROM!", "¡CARAMBOLA!", "CARAMBOLA!")
add("pop_strike", "STRIKE!", "¡PLENO!", "STRIKE!")
add("pop_battery", "MORE SPIN!", "¡MÁS GIRO!", "MAIS GIRO!")
add("pop_giant", "GIANT!", "¡GIGANTE!", "GIGANTE!")
add("pop_bomb", "BOMB!", "¡BOMBA!", "BOMBA!")
add("pop_coins", "COIN RAIN!", "¡MONEDAS!", "MOEDAS!")
add("pop_clones", "CLONES!", "¡CLONES!", "CLONES!")
add("pop_charge", "+1 DASH!", "¡+1 EMBESTIDA!", "+1 INVESTIDA!")
add("pop_tackle", "TACKLE!", "¡PLACAJE!", "ENCONTRÃO!")
add("pop_mud", "MUD!", "¡BARRO!", "LAMA!")
add("pop_jump", "JUMP!", "¡SALTO!", "PULO!")
add("steer_hint", "DRAG!", "¡ARRASTRA!", "ARRASTE!")
add("up_power", "Power", "Fuerza", "Força")
add("up_spin", "Spin", "Giro", "Giro")
add("up_magnet", "Magnet", "Imán", "Ímã")
add("up_pen", "Pen", "Corral", "Curral")
add("tops", "Tops", "Peonzas", "Piões")
add("zones", "Zones", "Zonas", "Zonas")
add("home", "Home", "Casa", "Casa")
add("locked", "Locked", "Cerrado", "Fechado")
add(
	"offline_d",
	"Your dizzy animals earned {cash}",
	"Tus animales mareados ganaron {cash}",
	"Seus animais tontos ganharam {cash}"
)
add("equip", "Equip", "Equipar", "Equipar")
add("equipped", "Equipped", "Equipada", "Equipado")
add("needs_zone", "Reach {zone}", "Llega a {zone}", "Chegue em {zone}")
add("needs_nyx", "Beat Nyx {a}/{b}", "Gana a Nyx {a}/{b}", "Vença a Nyx {a}/{b}")
add("in_shop", "Starter Pack", "Pack Inicial", "Pacote Inicial")
add("wall_left", "Wall: {n}", "Muro: {n}", "Muro: {n}")
add("wall_down", "{zone} UNLOCKED!", "¡{zone} ABIERTA!", "{zone} ABERTA!")
add("go_here", "Go!", "¡Ir!", "Ir!")
add("you_are_here", "Here", "Aquí", "Aqui")
add("sold", "Sold {what} +{cash}", "Vendido: {what} +{cash}", "Vendido: {what} +{cash}")
add("caught", "{what} is dizzy! +{cash}", "¡{what} se ha mareado! +{cash}", "{what} ficou tonto! +{cash}")
add("new_animal", "NEW ANIMAL!", "¡ANIMAL NUEVO!", "ANIMAL NOVO!")
add("shout", "🎉 {who} caught {what}!", "🎉 ¡{who} ha conseguido {what}!", "🎉 {who} pegou {what}!")
add("target_tip", "Tap an animal to aim at it", "Toca un animal para apuntarle", "Toque num animal para mirar nele")
add("target_wall", "Aiming at the wall", "Apuntando al muro", "Mirando no muro")
add("boost_x2power", "x2 power", "x2 fuerza", "x2 força")

add("rebirth_t", "Start over, but STRONGER", "Empieza otra vez, pero MÁS FUERTE", "Recomece, mas MAIS FORTE")
add(
	"rebirth_gain",
	"Cash x{a} → x{b}\nPower x{c} → x{d}\n{slot}+{g} 💎",
	"Dinero x{a} → x{b}\nFuerza x{c} → x{d}\n{slot}+{g} 💎",
	"Dinheiro x{a} → x{b}\nForça x{c} → x{d}\n{slot}+{g} 💎"
)
add("rebirth_slot", "+1 pen spot · ", "+1 hueco de corral · ", "+1 vaga no curral · ")
add(
	"rebirth_keep",
	"You keep tops, gems, index and:",
	"Conservas peonzas, gemas, álbum y:",
	"Você mantém piões, gemas, álbum e:"
)
add(
	"rebirth_sleep",
	"{n} more go to sleep in the lodge: nobody is lost",
	"Otros {n} van a la casita: no pierdes a ninguno",
	"Mais {n} vão para a casinha: você não perde nenhum"
)
add("rebirth_need_zone", "Reach {zone} first", "Primero llega a {zone}", "Primeiro chegue em {zone}")
add("rebirth_go", "REBIRTH · {cash}", "RENACER · {cash}", "RENASCER · {cash}")

add("perk_cash", "+10% cash forever", "+10% dinero para siempre", "+10% dinheiro para sempre")
add("perk_power", "+10% power forever", "+10% fuerza para siempre", "+10% força para sempre")
add("perk_bounty", "+20% cash per KO", "+20% dinero por KO", "+20% dinheiro por KO")
add("perk_offline", "+1 h and +5% while away", "+1 h y +5% sin estar", "+1 h e +5% ausente")
add(
	"index_count",
	"{a}/{b} found · +{c}% cash",
	"{a}/{b} encontrados · +{c}% dinero",
	"{a}/{b} achados · +{c}% dinheiro"
)

-- cielo
add("sky_clear", "Clear sky", "Cielo despejado", "Céu limpo")
add("sky_golden", "Golden Hour", "Hora Dorada", "Hora Dourada")
add("sky_blizzard", "Blizzard", "Ventisca", "Nevasca")
add("sky_thunder", "Thunderstorm", "Tormenta", "Tempestade")
add("sky_sugar", "Sugar Rain", "Lluvia de Azúcar", "Chuva de Açúcar")
add("sky_rainbow", "Rainbow", "Arcoíris", "Arco-íris")
add("sky_eclipse", "Eclipse", "Eclipse", "Eclipse")
add(
	"sky_now",
	"{sky}! Animals are mutating",
	"¡{sky}! Los animales están mutando",
	"{sky}! Os animais estão mutando"
)
add("forecast", "FORECAST", "PRONÓSTICO", "PREVISÃO")

-- Nyx
add("nyx_soon", "NYX arrives in {t}", "NYX llega en {t}", "NYX chega em {t}")
add("nyx_here", "NYX IS HERE!", "¡NYX ESTÁ AQUÍ!", "A NYX CHEGOU!")
add("nyx_join", "FIGHT NYX", "RETAR A NYX", "ENFRENTAR NYX")
add("nyx_leave", "Leave", "Salir", "Sair")
add(
	"nyx_read",
	"She read you! She blocks {band} shots",
	"¡Os ha leído! Bloquea los tiros {band}",
	"Ela leu vocês! Bloqueia tiros {band}"
)
add("nyx_learning", "Nyx is studying your shots…", "Nyx estudia vuestros tiros…", "Nyx estuda seus tiros…")
add("band_soft", "SOFT", "SUAVES", "FRACOS")
add("band_medium", "MEDIUM", "MEDIOS", "MÉDIOS")
add("band_hard", "HARD", "FUERTES", "FORTES")
add("nyx_rage", "NYX IS FURIOUS!", "¡NYX ESTÁ FURIOSA!", "A NYX ESTÁ FURIOSA!")
add("nyx_win", "NYX DEFEATED!", "¡NYX DERROTADA!", "NYX DERROTADA!")
add("nyx_lose", "Nyx escaped… next time!", "Nyx se escapa… ¡a la próxima!", "A Nyx fugiu… na próxima!")
add("nyx_mvp", "Best hitter: {who}", "Más golpes: {who}", "Mais golpes: {who}")
add("rescue", "RESCUED!", "¡RESCATE!", "RESGATE!")
add("rescued", "{who} picked your top up!", "¡{who} ha levantado tu peonza!", "{who} levantou seu pião!")
add("weakspot", "WEAK SPOT!", "¡PUNTO DÉBIL!", "PONTO FRACO!")
add("blocked", "blocked", "bloqueado", "bloqueado")

-- misiones
add("quest_launch", "Launch {n} times", "Lanza {n} veces", "Lance {n} vezes")
add("quest_knock", "Make {n} animals dizzy", "Marea a {n} animales", "Deixe {n} animais tontos")
add(
	"quest_perfect",
	"Get {n} PERFECT launches",
	"Clava {n} lanzamientos PERFECTOS",
	"Acerte {n} lançamentos PERFEITOS"
)
add("quest_upgrade", "Buy {n} upgrades", "Compra {n} mejoras", "Compre {n} melhorias")
add("quest_wall", "Break {n} walls", "Rompe {n} muros", "Quebre {n} muros")
add("quest_big", "Catch {n} BIG animals", "Consigue {n} animales GRANDES", "Pegue {n} animais GRANDES")
add("quest_mutant", "Catch {n} mutant animals", "Consigue {n} animales mutantes", "Pegue {n} animais mutantes")
add("quest_epic", "Catch {n} Epic or better", "Consigue {n} Épicos o mejores", "Pegue {n} Épicos ou melhores")
add("quest_nyx", "Beat Nyx {n} times", "Derrota a Nyx {n} veces", "Vença a Nyx {n} vezes")
add("quest_found", "Find {n} new species", "Descubre {n} especies nuevas", "Descubra {n} espécies novas")

-- tienda
add("pass_x2cash", "x2 Cash", "x2 Dinero", "x2 Dinheiro")
add(
	"pass_x2cash_d",
	"Forever: x2 from your animals while you play",
	"Siempre x2 lo que dan tus animales jugando",
	"Sempre x2 o que seus animais dão jogando"
)
add("pass_x2power", "x2 Power", "x2 Fuerza", "x2 Força")
add(
	"pass_x2power_d",
	"Your tops hit twice as hard forever",
	"Tus peonzas pegan el doble para siempre",
	"Seus piões batem o dobro para sempre"
)
add("pass_fast", "Fast Spin", "Giro Rápido", "Giro Rápido")
add("pass_fast_d", "Runs are 60% faster", "Las tiradas van un 60% más rápido", "As jogadas ficam 60% mais rápidas")
add("pass_pens", "+6 Pen Spots", "+6 Huecos de Corral", "+6 Vagas no Curral")
add(
	"pass_pens_d",
	"Room for 6 more dizzy animals",
	"Sitio para 6 animales mareados más",
	"Espaço para mais 6 animais tontos"
)
add("pass_vip", "VIP", "VIP", "VIP")
add("pass_vip_d", "+20% cash and a golden name", "+20% dinero y nombre dorado", "+20% dinheiro e nome dourado")
add("prod_starter", "Starter Pack", "Pack Inicial", "Pacote Inicial")
add(
	"prod_starter_d",
	"Royal Top + 40 gems + 20 min x2 cash",
	"Peonza Real + 40 gemas + 20 min x2 dinero",
	"Pião Real + 40 gemas + 20 min x2 dinheiro"
)
add("prod_server2x", "Server Party", "Fiesta en el Server", "Festa no Servidor")
add("prod_server2x_d", "x2 cash for EVERYONE, 15 min", "x2 dinero para TODOS, 15 min", "x2 dinheiro para TODOS, 15 min")
add("prod_power15", "x2 Power 15 min", "x2 Fuerza 15 min", "x2 Força 15 min")
add("prod_power15_d", "Break that wall now", "Rompe ese muro ya", "Quebre esse muro já")
add("prod_cash_s", "Pocket Money", "Propina", "Trocado")
add("prod_cash_s_d", "30 minutes of your income", "30 minutos de tus ingresos", "30 minutos da sua renda")
add("prod_cash_m", "Piggy Bank", "Hucha", "Cofrinho")
add("prod_cash_m_d", "2.5 hours of your income", "2,5 horas de tus ingresos", "2,5 horas da sua renda")
add("prod_cash_l", "Treasure Chest", "Cofre del Tesoro", "Baú do Tesouro")
add("prod_cash_l_d", "10 hours of your income", "10 horas de tus ingresos", "10 horas da sua renda")
add("prod_gems_s", "60 Gems", "60 Gemas", "60 Gemas")
add("prod_gems_s_d", "For permanent perks", "Para ventajas permanentes", "Para vantagens permanentes")
add("prod_gems_l", "300 Gems", "300 Gemas", "300 Gemas")
add("prod_gems_l_d", "23% more value", "Un 23% más de valor", "23% mais valor")

-- consejos de una sola vez
add(
	"tip_green",
	"Stop the needle in the GREEN: +25% power",
	"Para la aguja en lo VERDE: +25% de fuerza",
	"Pare a agulha no VERDE: +25% de força"
)
add(
	"tip_wall",
	"Tap here to send your tops straight at the wall",
	"Toca aquí para lanzar directo contra el muro",
	"Toque aqui para lançar direto no muro"
)
add(
	"tip_pens",
	"Pen full! Make room: the weakest goes to the lodge",
	"¡Corral lleno! Amplíalo: el más flojo se va a la casita",
	"Curral cheio! Aumente: o mais fraco vai para a casinha"
)
add(
	"tip_auto",
	"AUTO unlocked: it launches by itself",
	"AUTO desbloqueado: lanza solo",
	"AUTO liberado: lança sozinho"
)
add(
	"tip_rebirth",
	"You can REBIRTH: more cash forever",
	"Ya puedes RENACER: más dinero para siempre",
	"Você já pode RENASCER: mais dinheiro para sempre"
)
add(
	"tip_perks",
	"Gems buy upgrades you never lose",
	"Las gemas compran mejoras que no se pierden",
	"Gemas compram melhorias que não se perdem"
)
add(
	"tip_nyx",
	"Blocked! Stop the needle on another color",
	"¡Bloqueado! Para la aguja en otro color",
	"Bloqueado! Pare a agulha em outra cor"
)

-- el corral y la casita (docs/CORRAL.md)
add("pets_btn", "Animals", "Animales", "Animais")
add("pets_t", "My animals", "Mis animales", "Meus animais")
add("pets_pen", "Pen {a}/{b} · ❤️ {c}/{d}", "Corral {a}/{b} · ❤️ {c}/{d}", "Curral {a}/{b} · ❤️ {c}/{d}")
add("pets_lodge", "Lodge {a}/{b}", "Casita {a}/{b}", "Casinha {a}/{b}")
add(
	"pets_lodge_empty",
	"Whoever loses their spot sleeps here",
	"Quien pierde su sitio duerme aquí",
	"Quem perde o lugar dorme aqui"
)
add("pet_fav", "❤️ Pin", "❤️ Fijar", "❤️ Fixar")
add("pet_unfav", "💔 Unpin", "💔 Desfijar", "💔 Soltar")
add("pet_to_pen", "⬆️ Take out", "⬆️ Sacar", "⬆️ Tirar")
add("pet_to_lodge", "🏠 Store", "🏠 Guardar", "🏠 Guardar")
add("pet_sell", "Sell {cash}", "Vender {cash}", "Vender {cash}")
add("pet_sure_sell", "Sure? Sell", "¿Seguro? Vender", "Certeza? Vender")
add("pet_sure_store", "Sure? It'll sleep", "¿Seguro? Dormirá", "Certeza? Vai dormir")
add("pet_earns", "Earns {cash}/s", "Gana {cash}/s", "Ganha {cash}/s")
add("pet_would", "Would earn {cash}/s", "Ganaría {cash}/s", "Ganharia {cash}/s")
add("pet_in_pen", "In the pen", "En el corral", "No curral")
add("pet_in_lodge", "In the lodge", "En la casita", "Na casinha")
add("pet_asleep", "💤 Sleeps until {zone}", "💤 Duerme hasta abrir {zone}", "💤 Dorme até abrir {zone}")
add(
	"pet_hint_fav",
	"Pinned: never leaves, never sold",
	"Fijado: no sale solo ni se vende",
	"Fixado: não sai nem é vendido"
)
add(
	"pet_hint_limit",
	"You can only pin {n} for now",
	"De momento solo puedes fijar {n}",
	"Por enquanto só dá para fixar {n}"
)
add("pet_hint_full", "The lodge is full", "La casita está llena", "A casinha está cheia")
add("pet_hint_pen", "Your whole pen is pinned", "Todo tu corral está fijado", "Seu curral todo está fixado")
add("tip_fav", "Tap it to pin it", "Tócalo para fijarlo", "Toque nele para fixar")
add("lodge_warn", "Lodge almost full: {n}/{max}", "Casita casi llena: {n}/{max}", "Casinha quase cheia: {n}/{max}")
add(
	"lodge_full",
	"Lodge full: the cheapest ones will be sold",
	"Casita llena: se venderán los que menos valen",
	"Casinha cheia: os mais baratos serão vendidos"
)
add(
	"lodge_sold",
	"Lodge full: one of the cheapest was sold",
	"Casita llena: vendido uno barato",
	"Casinha cheia: um dos baratos foi vendido"
)

-- tutorial
add("tuto_launch", "Tap to launch your top!", "¡Toca para lanzar tu peonza!", "Toque para lançar seu pião!")
add("tuto_power", "Stop it in the GREEN!", "¡Páralo en lo VERDE!", "Pare no VERDE!")
add("tuto_upgrade", "Upgrade your power!", "¡Mejora tu fuerza!", "Melhore sua força!")
add(
	"tuto_wall",
	"Break the wall to open the next zone",
	"Rompe el muro para abrir la siguiente zona",
	"Quebre o muro para abrir a próxima zona"
)
add("tuto_top", "You can buy a new top!", "¡Puedes comprar otra peonza!", "Você pode comprar outro pião!")

-- la Fiebre y el recuento
add("hype_1", "Warming up!", "¡Calienta!", "Esquentando!")
add("hype_2", "Heating up!", "¡Se enciende!", "Pegando fogo!")
add("hype_3", "On fire!", "¡Arde!", "Em chamas!")
add("hype_4", "Crazy!", "¡Locura!", "Loucura!")
add("hype_5", "FEVER!", "¡FIEBRE!", "FEBRE!")
add("hype_drive", "You drive!", "¡Conduce tú!", "Dirija você!")
add("tally_record", "RECORD!", "¡RÉCORD!", "RECORDE!")
add("tally_combo", "Caroms ×{n}", "Carambolas ×{n}", "Carambolas ×{n}")
add("tally_fever", "Fever ×{n}", "Fiebre ×{n}", "Febre ×{n}")
add("levels_up", "+{n} LEVELS", "+{n} NIVELES", "+{n} NÍVEIS")

-- duelos de animales (docs/DUELOS.md)
add("duel_btn", "Duel", "Duelo", "Duelo")
add("duel_t", "Animal duels", "Duelos de animales", "Duelos de animais")
add("duel_any", "🔔 Challenge anyone", "🔔 Retar a quien sea", "🔔 Desafiar alguém")
add("duel_ask", "⚔️ Challenge", "⚔️ Retar", "⚔️ Desafiar")
add("duel_busy", "Busy", "Ocupado", "Ocupado")
add("duel_off", "🔕 Quiet", "🔕 No molestar", "🔕 Não perturbe")
add("duel_quiet_on", "🔕 Do not disturb: ON", "🔕 No molestar: SÍ", "🔕 Não perturbe: SIM")
add("duel_quiet_off", "🔔 Do not disturb: OFF", "🔔 No molestar: NO", "🔔 Não perturbe: NÃO")
add("duel_alone", "No one else here yet", "Aún no hay nadie más", "Ainda não há mais ninguém")
add("duel_today", "Prizes today {n}/{max}", "Premios hoy {n}/{max}", "Prêmios hoje {n}/{max}")
add("duel_cups", "🏆 {n} this week", "🏆 {n} esta semana", "🏆 {n} nesta semana")
add("duel_invite", "{who}: duel?", "{who}: ¿Duelo?", "{who}: duelo?")
add("duel_searching", "Finding a rival… {n}", "Buscando rival… {n}", "Procurando rival… {n}")
add("duel_waiting", "Waiting for {who}… {n}", "Esperando a {who}… {n}", "Esperando {who}… {n}")
add("duel_house", "🏠 House rival", "🏠 Rival de la casa", "🏠 Rival da casa")
add("duel_house_note", "It's the game, not a person", "Es el juego, no una persona", "É o jogo, não uma pessoa")
add("duel_pick", "Pick {n} · vs {who}", "Elige {n} · contra {who}", "Escolha {n} · contra {who}")
add("duel_go", "⚔️ Fight!", "⚔️ ¡A luchar!", "⚔️ Lutar!")
add("duel_ready", "Ready! Waiting…", "¡Listo! Esperando…", "Pronto! Esperando…")
add("duel_foe_ready", "Rival is ready", "El rival ya está listo", "O rival está pronto")
add("duel_ram", "Charge", "Embestir", "Investir")
add("duel_plant", "Stand firm", "Plantarse", "Firmar")
add("duel_aim", "Aim", "Apuntar", "Mirar")
add("duel_beats", "beats {x}", "gana a {x}", "vence {x}")
add("duel_choose", "Choose! {n}", "¡Elige! {n}", "Escolha! {n}")
add("duel_chosen", "✔ Chosen", "✔ Elegido", "✔ Escolhido")
add("duel_foe_chosen", "Rival has chosen", "El rival ya ha elegido", "O rival já escolheu")
add("duel_random", "Too slow: random!", "Sin elegir: ¡al azar!", "Sem escolher: sorteado!")
add("duel_push", "You push!", "¡Empujas tú!", "Você empurra!")
add("duel_pushed", "You get pushed!", "¡Te empujan!", "Empurraram você!")
add("duel_tie", "Crash! Both dizzy", "¡Chocan! Los dos se marean", "Bateram! Os dois ficam tontos")
add("duel_t_dodge", "Dodge", "Esquiva", "Esquiva")
add("duel_t_shell", "Shell", "Caparazón", "Casco")
add("duel_t_bouncy", "Bounce", "Rebota", "Quica")
add("duel_t_boom", "Boom", "Explota", "Explode")
add("duel_t_heavy", "Heavy", "Pesado", "Pesado")
add("duel_t_grit", "Stubborn", "Terco", "Teimoso")
add("duel_t_fly", "Flies", "Vuela", "Voa")
add("duel_over", "Flies over!", "¡Pasa por encima!", "Passa por cima!")
add("duel_d_dodge", "Dodges one lost clash", "Esquiva un choque perdido", "Esquiva uma batida perdida")
add("duel_d_shell", "Takes half of one lost clash", "Aguanta la mitad de un choque", "Aguenta metade de uma batida")
add("duel_d_bouncy", "Bounces one push back", "Devuelve un empujón", "Devolve um empurrão")
add("duel_d_boom", "Dizzies the rival when it falls", "Marea al rival al caer", "Deixa o rival tonto ao cair")
add(
	"duel_d_heavy",
	"First push is stronger: double if standing firm",
	"Su primer empujón es fuerte: doble si se planta",
	"O primeiro empurrão é forte: dobro se firmar"
)
add("duel_d_grit", "Wins its first tie", "Gana su primer empate", "Ganha o primeiro empate")
add(
	"duel_d_fly",
	"Flies over one Stand firm (one per team)",
	"Salta un Plantarse (uno por equipo)",
	"Salta um Firmar (um por equipe)"
)
add("duel_win", "VICTORY!", "¡VICTORIA!", "VITÓRIA!")
add("duel_lose", "Defeat", "Derrota", "Derrota")
add("duel_draw", "Draw", "Empate", "Empate")
add("duel_nopay", "No prize: today's limit", "Sin premio: límite de hoy", "Sem prêmio: limite de hoje")
add("duel_left", "Your rival left", "El rival se ha ido", "O rival saiu")
add("duel_sure_quit", "Give up?", "¿Rendirse?", "Desistir?")
add("duel_wins", "⚔️ Duel wins: {n}", "⚔️ Duelos ganados: {n}", "⚔️ Duelos vencidos: {n}")
add("duel_medal", "{icon} {who}!", "¡{icon} para {who}!", "{icon} para {who}!")
add("duel_no_pets", "Catch an animal first", "Caza un animal primero", "Pegue um animal primeiro")
add("duel_in_run", "Finish your launch first", "Termina primero tu tirada", "Termine primeiro o lançamento")
add("duel_not_now", "{who} can't right now", "{who} ahora no puede", "{who} não pode agora")
add("duel_self_busy", "Not right now", "Ahora no puedes", "Agora não dá")
add(
	"duel_later",
	"Wait a bit before asking {who} again",
	"Espera un poco antes de retar otra vez a {who}",
	"Espere um pouco para desafiar {who} de novo"
)
add("duel_declined", "{who} said no", "{who} ha dicho que no", "{who} disse não")
add("duel_cancel", "Duel cancelled", "Duelo cancelado", "Duelo cancelado")
add("board_cups", "🏆 Duel cups this week", "🏆 Copas de la semana", "🏆 Taças da semana")

return strings
