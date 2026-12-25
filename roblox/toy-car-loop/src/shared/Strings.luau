--!strict
--[[
	Textos del juego: inglés (base) · español · portugués. Aquí los nombres de las cosas;
	los de la pista y la carrera están en StringsPlay y los de los menús, en StringsUi.
]]

local Loc = require(script.Parent.Kit.Loc)
local StringsPlay = require(script.Parent.StringsPlay)
local StringsUi = require(script.Parent.StringsUi)

local strings: Loc.Table = {}

local function add(key: string, en: string, es: string, pt: string)
	strings[key] = { en = en, es = es, pt = pt }
end

-- coches: Quackmobile, Patomóvil…
add("car_woody", "Woodmobile", "Tronquimóvil", "Troncomóvel")
add("car_brick", "Brickmobile", "Ladrillomóvil", "Tijolomóvel")
add("car_crayon", "Crayonmobile", "Ceramóvil", "Gizmóvel")
add("car_banana", "Bananamobile", "Platanomóvil", "Bananamóvel")
add("car_sneaker", "Sneakermobile", "Zapatimóvil", "Tenismóvel")
add("car_soap", "Soapmobile", "Jabonomóvil", "Sabãomóvel")
add("car_duck", "Quackmobile", "Patomóvil", "Patomóvel")
add("car_toaster", "Toastmobile", "Tostamóvil", "Torramóvel")
add("car_burger", "Burgermobile", "Burguermóvil", "Hamburguemóvel")
add("car_bathtub", "Tubmobile", "Bañeramóvil", "Banheiramóvel")
add("car_pizza", "Pizzamobile", "Pizzamóvil", "Pizzamóvel")
add("car_cactus", "Cactusmobile", "Cactusmóvil", "Cactomóvel")
add("car_cat", "Meowmobile", "Miaumóvil", "Miaumóvel")
add("car_shark", "Sharkmobile", "Tiburomóvil", "Tubaromóvel")
add("car_melon", "Melonmobile", "Sandiamóvil", "Melanciamóvel")
add("car_robot", "Robomobile", "Robomóvil", "Robomóvel")
add("car_piano", "Pianomobile", "Pianomóvil", "Pianomóvel")
add("car_frog", "Frogmobile", "Ranamóvil", "Sapomóvel")
add("car_dino", "Dinomobile", "Dinomóvil", "Dinomóvel")
add("car_unicorn", "Unimobile", "Unicornimóvil", "Unicórniomóvel")
add("car_toilet", "Toiletmobile", "Vátermóvil", "Privadamóvel")
add("car_icecream", "Conemobile", "Heladomóvil", "Sorvetemóvel")
add("car_rocket", "Rocketmobile", "Cohetemóvil", "Foguetemóvel")
add("car_penguin", "Pengumobile", "Pingüimóvil", "Pinguimóvel")
add("car_dragon", "Dragonmobile", "Dragomóvil", "Dragomóvel")
add("car_kraken", "Krakenmobile", "Krakenmóvil", "Krakenmóvel")
add("car_ufo", "UFOmobile", "Ovnimóvil", "Óvnimóvel")
add("car_volcano", "Lavamobile", "Lavamóvil", "Lavamóvel")
add("car_king", "Kingmobile", "Reymóvil", "Reimóvel")
add("car_phoenix", "Phoenixmobile", "Fénixmóvil", "Fênixmóvel")
add("car_moon", "Moonmobile", "Lunamóvil", "Luamóvel")
add("car_glitch", "Gl1tchm0b1le", "Gl1tchm0v1l", "Gl1tchm0v3l")
add("car_goldthrone", "Golden Throne", "Trono de Oro", "Trono de Ouro")
add("car_nyx", "Nyx's Limo", "Limusina de Nyx", "Limusine da Nyx")
-- la cifra es Config.Race.carFactor, escrita como se lee en cada idioma
add("car_nyx_rule", "Always ×1.5 your best car", "Siempre ×1,5 tu mejor coche", "Sempre ×1,5 o seu melhor carro")
add("car_galaxy", "Galaxymobile", "Galaxiamóvil", "Galáxiamóvel")
add("car_blackhole", "Black Holemobile", "Agujero Negromóvil", "Buraco Negromóvel")

-- tamaños y acabados
add("size_normal", "Normal", "Normal", "Normal")
add("size_big", "BIG", "GRANDE", "GRANDE")
add("size_giant", "GIANT", "GIGANTE", "GIGANTE")
add("size_colossal", "COLOSSAL", "COLOSAL", "COLOSSAL")
add("mut_normal", "Normal", "Normal", "Normal")
add("mut_gold", "Golden", "de Oro", "de Ouro")
add("mut_candy", "Candy", "de Caramelo", "de Doce")
add("mut_bubble", "Bubble", "de Burbuja", "de Bolha")
add("mut_glow", "Glow", "que Brilla", "que Brilha")
add("mut_disco", "Disco", "Disco", "Disco")

-- puertas
add("gate_add", "Plus", "Suma", "Soma")
add(
	"gate_add_d",
	"Adds to the car. Best BEFORE the ×!",
	"Suma al coche. ¡Mejor ANTES del ×!",
	"Soma no carro. Melhor ANTES do ×!"
)
add("gate_mult", "Times", "Multiplica", "Multiplica")
add(
	"gate_mult_d",
	"Multiplies the car. Best AFTER the +!",
	"Multiplica el coche. ¡Mejor DESPUÉS del +!",
	"Multiplica o carro. Melhor DEPOIS do +!"
)
add("gate_echo", "Echo", "Eco", "Eco")
add("gate_echo_d", "Repeats the gate before it", "Repite la puerta de antes", "Repete o portão anterior")
add("gate_chain", "Chain", "Cadena", "Corrente")
add(
	"gate_chain_d",
	"Stronger with every gate before it",
	"Más fuerte por cada puerta anterior",
	"Mais forte a cada portão anterior"
)
add("gate_convoy", "Convoy", "Convoy", "Comboio")
add(
	"gate_convoy_d",
	"Stronger with every car on your track",
	"Más fuerte por cada coche en tu pista",
	"Mais forte a cada carro na pista"
)
add("gate_pole", "Pole", "Salida", "Largada")
add("gate_pole_d", "HUGE if it is the FIRST gate", "ENORME si es la PRIMERA puerta", "ENORME se for o PRIMEIRO portão")
add("gate_photo", "Photo Finish", "Foto de Meta", "Foto de Chegada")
add("gate_photo_d", "HUGE if it is the LAST gate", "ENORME si es la ÚLTIMA puerta", "ENORME se for o ÚLTIMO portão")
add("gate_boost", "Wind", "Viento", "Vento")
add("gate_boost_d", "Your whole track goes faster", "Toda tu pista va más rápido", "Sua pista toda fica mais rápida")
add("gate_jackpot", "Party", "Fiesta", "Festa")
add(
	"gate_jackpot_d",
	"Every 5th lap pays a LOT",
	"Una de cada 5 vueltas paga MUCHÍSIMO",
	"A cada 5 voltas, uma paga MUITO"
)

-- combinaciones
add("combo_pair", "Pair", "Pareja", "Par")
add("combo_pair_d", "2 equal gates together", "2 puertas iguales juntas", "2 portões iguais juntos")
add("combo_trio", "Trio", "Trío", "Trio")
add("combo_trio_d", "3 equal gates together", "3 puertas iguales juntas", "3 portões iguais juntos")
add("combo_sandwich", "Sandwich", "Sándwich", "Sanduíche")
add("combo_sandwich_d", "× · anything · ×", "× · lo que sea · ×", "× · qualquer um · ×")
add("combo_ladder", "Ladder", "Escalera", "Escada")
add("combo_ladder_d", "4 different gates in a row", "4 puertas distintas seguidas", "4 portões diferentes seguidos")
add("combo_royal", "Royal Ladder", "Escalera Real", "Escada Real")
add("combo_royal_d", "6 different gates in a row", "6 puertas distintas seguidas", "6 portões diferentes seguidos")
add("combo_mirror", "Mirror", "Espejo", "Espelho")
add("combo_mirror_d", "Same order forwards and backwards", "Igual al derecho y al revés", "Igual de frente e de trás")

-- circuitos
add("track_oval", "Egg Loop", "El Huevo", "O Ovo")
add("track_eight", "Pretzel Eight", "El Ocho", "O Oito")
add("track_loop", "Loop de Loop", "El Rizo", "O Looping")
add("track_corkscrew", "Corkscrew", "El Sacacorchos", "O Saca-rolhas")
add("track_pretzel", "Mega Pretzel", "Mega Pretzel", "Mega Pretzel")
add("track_grand", "Grand Toy Prix", "Gran Premio Juguete", "Grande Prêmio")

-- lo que pasa en la habitación
add("room_golden", "Golden Hour", "Hora Dorada", "Hora Dourada")
add("room_sugar", "Sugar Rush", "Subidón de Azúcar", "Chuva de Doces")
add("room_bubbles", "Bubble Bath", "Baño de Burbujas", "Banho de Bolhas")
add("room_lights", "Lights Out", "Luces Fuera", "Luzes Apagadas")
add("room_disco", "Disco Fever", "Fiebre Disco", "Febre Disco")

-- mejoras y potenciadores
add("up_engine", "Engine", "Motor", "Motor")
add("up_speed", "Speed", "Velocidad", "Velocidade")
add("up_cars", "Cars", "Coches", "Carros")
add("boost_rush", "Turbo track", "Pista turbo", "Pista turbo")

-- misiones
add("quest_laps", "Finish {n} laps", "Completa {n} vueltas", "Complete {n} voltas")
add("quest_perfect", "Get {n} PERFECT turbos", "Haz {n} turbos PERFECTOS", "Faça {n} turbos PERFEITOS")
add("quest_buy", "Buy {n} cars from the parade", "Compra {n} coches del desfile", "Compre {n} carros do desfile")
add("quest_gate", "Place {n} gates", "Pon {n} puertas", "Coloque {n} portões")
add("quest_gateup", "Upgrade gates {n} times", "Mejora puertas {n} veces", "Melhore portões {n} vezes")
add("quest_upgrade", "Buy {n} upgrades", "Compra {n} mejoras", "Compre {n} melhorias")
add("quest_big", "Get {n} BIG cars", "Consigue {n} coches GRANDES", "Consiga {n} carros GRANDES")
add("quest_mutant", "Get {n} special cars", "Consigue {n} coches especiales", "Consiga {n} carros especiais")
add("quest_nyx", "Beat Nyx {n} times", "Gana a Nyx {n} veces", "Vença a Nyx {n} vezes")
add("quest_found", "Discover {n} new cars", "Descubre {n} coches nuevos", "Descubra {n} carros novos")

-- tienda
add("pass_x2cash", "x2 Cash", "x2 Dinero", "x2 Dinheiro")
add(
	"pass_x2cash_d",
	"Every lap pays double, forever",
	"Cada vuelta paga el doble, para siempre",
	"Cada volta paga o dobro, para sempre"
)
add("pass_fast", "Fast Track", "Pista Rápida", "Pista Rápida")
add(
	"pass_fast_d",
	"Your cars go 40% faster, forever",
	"Tus coches van un 40% más rápido, siempre",
	"Seus carros ficam 40% mais rápidos"
)
add("pass_nitro", "Super Nitro", "Súper Nitro", "Super Nitro")
add(
	"pass_nitro_d",
	"PERFECT bonus lasts twice as long",
	"El premio PERFECTO dura el doble",
	"O bônus PERFEITO dura o dobro"
)
add("pass_spots", "+2 Car Spots", "+2 Sitios de Coche", "+2 Vagas de Carro")
add("pass_spots_d", "Two more cars on your track", "Dos coches más en tu pista", "Mais dois carros na sua pista")
add("pass_vip", "VIP", "VIP", "VIP")
add("pass_vip_d", "+20% cash and a golden name", "+20% dinero y nombre dorado", "+20% dinheiro e nome dourado")
add("prod_starter", "Starter Pack", "Pack Inicial", "Pacote Inicial")
add(
	"prod_starter_d",
	"BIG golden Quackmobile + gems + x2",
	"Patomóvil GRANDE de oro + gemas + x2",
	"Patomóvel GRANDE de ouro + gemas + x2"
)
add("prod_server2x", "Server Party", "Fiesta en el Server", "Festa no Servidor")
add("prod_server2x_d", "x2 cash for EVERYONE, 15 min", "x2 dinero para TODOS, 15 min", "x2 dinheiro para TODOS, 15 min")
add("prod_speed15", "Turbo Track 15 min", "Pista Turbo 15 min", "Pista Turbo 15 min")
add(
	"prod_speed15_d",
	"All your cars go 50% faster",
	"Tus coches van un 50% más rápido",
	"Seus carros ficam 50% mais rápidos"
)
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

for _, more in { StringsPlay, StringsUi } do
	for key, entry in more do
		strings[key] = entry
	end
end

return strings
