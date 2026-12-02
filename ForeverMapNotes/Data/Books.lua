-- ForeverMapNotes - Data/Books.lua (WoW Forever only, hand-made)
-- Library books that can be turned in to the librarians (Garion Wendell in
-- Stormwind, Owen Thadd in Undercity). Positions from community guides
-- (foreverchanges.pro, warcrafttavern.com); some are player reports and the
-- addon also learns the real spot when you pick a book up.
-- spots = { { uiMapID, "XXXYYY" }, ... }  note = { enUS, ptBR, esES }
-- quest = turn-in quest ID when known; faction = only that faction can take it.
local _, ns = ...

ns.BookData = {
	librarians = {
		{ faction = "A", map = 1453, p = "376808", name = "Garion Wendell" },
		{ faction = "H", map = 1458, p = "734330", name = "Owen Thadd" },
	},
	books = {
		{ key = "theocritus", name = "Archmage Theocritus' Research Journal", spots = { { 1429, "654701" } }, note = {
			"Library Book on a low table at the top of the Tower of Azora.",
			"Library Book numa mesinha no topo da Tower of Azora.",
			"Library Book en una mesa baja en lo alto de la Tower of Azora.",
		} },
		{ key = "antonidas", name = "Archmage Antonidas: The Unabridged Autobiography", spots = { { 1455, "757105" } }, note = {
			"Library Book on a table in a small back room of the Hall of Explorers.",
			"Library Book numa mesa da salinha dos fundos do Hall of Explorers.",
			"Library Book en una mesa de la salita del fondo del Hall of Explorers.",
		} },
		{ key = "bewitchments", name = "Bewitchments and Glamours", spots = { { 1436, "454704" } }, note = {
			"Spellbook on a shelf in a house on Moonbrook's west edge.",
			"Livro de feitiços numa estante de uma casa no lado oeste de Moonbrook.",
			"Libro de hechizos en una estantería de una casa al oeste de Moonbrook.",
		} },
		{ key = "rumi", name = "Rumi of Gnomeregan: The Collected Works", spots = { { 1436, "527538" }, { 1432, "356489" } }, note = {
			"Gnomish Tome in the Sentinel Hill inn, or upstairs in the Thelsamar inn. Same book: it counts once.",
			"Gnomish Tome na estalagem de Sentinel Hill ou no andar de cima da estalagem de Thelsamar. É o mesmo livro: conta uma vez.",
			"Gnomish Tome en la posada de Sentinel Hill o arriba en la posada de Thelsamar. Es el mismo libro: cuenta una vez.",
		} },
		{ key = "anatomy", name = "Crimes Against Anatomy", spots = { { 1431, "067285" } }, note = {
			"Spellbook on a table in the last room of the Dawning Wood Catacombs (entrance at 16.0, 38.5). Level 27-28 undead.",
			"Livro de feitiços numa mesa da última sala das Dawning Wood Catacombs (entrada em 16.0, 38.5). Mortos-vivos nível 27-28.",
			"Libro de hechizos en una mesa de la última sala de las Dawning Wood Catacombs (entrada en 16.0, 38.5). No-muertos nivel 27-28.",
		} },
		{ key = "sorcererkings", name = "Runes of the Sorcerer-Kings", spots = { { 1432, "774140" } }, note = {
			"Scrolls in a small chamber of Mo'grosh Stronghold's middle cave (cave at 74.5, 19.6). Elite ogres.",
			"Pergaminhos numa câmara da caverna do meio de Mo'grosh Stronghold (caverna em 74.5, 19.6). Ogros elite.",
			"Pergaminos en una cámara de la cueva central de Mo'grosh Stronghold (cueva en 74.5, 19.6). Ogros élite.",
		} },
		{ key = "goaz", name = "Goaz Scrolls", spots = { { 1437, "336479" } }, note = {
			"Scrolls in a half-buried pot, west end of Whelgar's Excavation Site.",
			"Pergaminhos num vaso meio enterrado, no oeste de Whelgar's Excavation Site.",
			"Pergaminos en una vasija medio enterrada, al oeste de Whelgar's Excavation Site.",
		} },
		{ key = "dalaran", name = "The Dalaran Digest, Vol. 23", spots = { { 1421, "635631" } }, note = {
			"Small bookshelf in the back-left corner of Ambermill's town hall. Level 17-18 mobs.",
			"Estantezinha no canto do fundo à esquerda da prefeitura de Ambermill. Mobs nível 17-18.",
			"Estantería pequeña al fondo a la izquierda del ayuntamiento de Ambermill. Enemigos nivel 17-18.",
		} },
		{ key = "apothecary", name = "The Apothecary's Metaphysical Primer", spots = { { 1420, "594523" } }, note = {
			"Apothecary Society Primer on a corner shelf in Brill's alchemy shop.",
			"Apothecary Society Primer numa estante de canto na loja de alquimia de Brill.",
			"Apothecary Society Primer en una estantería de la tienda de alquimia de Brill.",
		} },
		{ key = "narthalas", name = "Nar'thalas Almanac, Vol. 74", spots = { { 1439, "598223" } }, note = {
			"Scrolls down the stairs in the Ruins of Mathystra. Level 19-21 naga.",
			"Pergaminhos descendo a escada nas Ruins of Mathystra. Nagas nível 19-21.",
			"Pergaminos bajando las escaleras en las Ruins of Mathystra. Nagas nivel 19-21.",
		} },
		{ key = "arcanic", name = "Arcanic Systems Manual", spots = { { 1413, "563088" } }, note = {
			"Manual on a chair in the control room atop the oil rig at The Sludge Fen.",
			"Manual numa cadeira na sala de controle no alto da plataforma de petróleo de The Sludge Fen.",
			"Manual en una silla de la sala de control en lo alto de la plataforma petrolera de The Sludge Fen.",
		} },
		{ key = "baxtan", name = "Baxtan: On Destructive Magics", spots = { { 1413, "627363" } }, note = {
			"Goblin Tome upstairs in Ratchet's engineering shop.",
			"Goblin Tome no andar de cima da loja de engenharia de Ratchet.",
			"Goblin Tome en el piso de arriba de la tienda de ingeniería de Ratchet.",
		} },
		{ key = "dreamers", name = "Secrets of the Dreamers", spots = { { 1413, "460365" } }, note = {
			"Scrolls inside the Cavern of Mists. The entrance is here, at Lushwater Oasis.",
			"Pergaminhos dentro da Cavern of Mists. A entrada é aqui, no Lushwater Oasis.",
			"Pergaminos dentro de la Cavern of Mists. La entrada está aquí, en el Lushwater Oasis.",
		} },
		{ key = "fury", name = "Fury of the Land", spots = { { 1442, "744857" } }, note = {
			"Scrolls on barrels in the smaller hut at Grimtotem Post.",
			"Pergaminhos sobre barris na cabana menor do Grimtotem Post.",
			"Pergaminos sobre barriles en la choza pequeña del Grimtotem Post.",
		} },
		{ key = "tazo", name = "The Lessons of Ta'zo", faction = "H", spots = { { 1454, "387784" } }, note = {
			"Ta'zo Mural near the mage trainer, Valley of Spirits. Horde only.",
			"Mural de Ta'zo perto do treinador de magos, Valley of Spirits. Só Horda.",
			"Mural de Ta'zo cerca del instructor de magos, Valley of Spirits. Solo Horda.",
		} },
		{ key = "basilisks", name = "Basilisks: Should Petrification be Feared?", spots = { { 1434, "414509" } }, note = {
			"Research Notes on a wooden platform outside the Crystalvein Mine.",
			"Research Notes numa plataforma de madeira fora da Crystalvein Mine.",
			"Research Notes en una plataforma de madera fuera de la Crystalvein Mine.",
		} },
		{ key = "geomancy", name = "Geomancy: The Stone-Cold Truth", spots = { { 1441, "344401" } }, note = {
			"Scrolls in the largest hut at Darkcloud Pinnacle (the path starts near 31, 37).",
			"Pergaminhos na maior cabana de Darkcloud Pinnacle (a trilha começa perto de 31, 37).",
			"Pergaminos en la choza más grande de Darkcloud Pinnacle (el camino empieza cerca de 31, 37).",
		} },
		{ key = "defensive", name = "Defensive Magics 101", spots = { { 1416, "484576" } }, note = {
			"Manual in the first tower of the ogre fortress (Gallows' Corner).",
			"Manual na primeira torre da fortaleza dos ogros (Gallows' Corner).",
			"Manual en la primera torre de la fortaleza ogra (Gallows' Corner).",
		} },
		{ key = "rwl", name = "RwlRwlRwlRwl!", spots = { { 1445, "572208" } }, note = {
			"Waterlogged Book on the east edge of the murloc camp.",
			"Waterlogged Book no lado leste do acampamento de murlocs.",
			"Waterlogged Book en el borde este del campamento múrloc.",
		} },
		{ key = "weboflies", name = "A Web of Lies: Debunking Myths and Legends", spots = { { 1417, "736652" } }, note = {
			"Scrolls outside a tent in Witherbark Village.",
			"Pergaminhos do lado de fora de uma tenda em Witherbark Village.",
			"Pergaminos fuera de una tienda en Witherbark Village.",
		} },
		{ key = "demons", name = "Demons and You", spots = { { 1443, "551262" } }, note = {
			"Mysterious Book on a bench in the large building at Thunder Axe Fortress.",
			"Mysterious Book num banco do prédio grande de Thunder Axe Fortress.",
			"Mysterious Book en un banco del edificio grande de Thunder Axe Fortress.",
		} },
		{ key = "mummies", name = "Mummies: A Guide to the Unsavory Undead", spots = { { 1418, "567399" } }, note = {
			"Inside the crypt on the south side of the butte (the path starts near 56, 45).",
			"Dentro da cripta no lado sul do morro (a trilha começa perto de 56, 45).",
			"Dentro de la cripta en el lado sur del cerro (el camino empieza cerca de 56, 45).",
		} },
		{ key = "sanguine", name = "Sanguine Sorcery", spots = { { 1435, "700510" } }, note = {
			"On top of the Sunken Temple, before the dungeon entrance. Not verified yet.",
			"No alto do Sunken Temple, antes da entrada da masmorra. Ainda não confirmado.",
			"En lo alto del Sunken Temple, antes de la entrada de la mazmorra. Sin confirmar.",
		} },
		{ key = "tidesages", name = "Legends of the Tidesages", spots = { { 1446, "727478" } }, note = {
			"Book on a bookshelf in a pirate building at Lost Rigger Cove.",
			"Livro numa estante de um prédio pirata em Lost Rigger Cove.",
			"Libro en una estantería de un edificio pirata en Lost Rigger Cove.",
		} },
		{ key = "stonewrought", name = "Stonewrought Design", spots = { { 1428, "290289" } }, note = {
			"On the tomb altar at Blackrock Mountain, outside the dungeon.",
			"No altar do túmulo em Blackrock Mountain, fora da masmorra.",
			"En el altar de la tumba en Blackrock Mountain, fuera de la mazmorra.",
		} },
		{ key = "magma", name = "Magma or Lava?", quest = 84396, approx = true, spots = { { 1428, "300260" } }, note = {
			"In the Blackrock Mountain mine passage toward Blackrock Depths. Don't enter the dungeon. Approximate position.",
			"Na passagem da mina de Blackrock Mountain rumo a Blackrock Depths. Não entre na masmorra. Posição aproximada.",
			"En el pasaje de la mina de Blackrock Mountain hacia Blackrock Depths. No entres en la mazmorra. Posición aproximada.",
		} },
		{ key = "northern", name = "Northern Kalimdor - A Comprehensive Guide", spots = { { 1448, "652033" } }, note = {
			"Book in the Timbermaw Hold tunnel, near the bridge.",
			"Livro no túnel de Timbermaw Hold, perto da ponte.",
			"Libro en el túnel de Timbermaw Hold, cerca del puente.",
		} },
		{ key = "necromancy", name = "Necromancy 101", spots = { { 1422, "694728" } }, note = {
			"Table upstairs in the Caer Darrow building, outside Scholomance (don't take the portal).",
			"Mesa no andar de cima do prédio de Caer Darrow, fora da Scholomance (não use o portal).",
			"Mesa en el piso de arriba del edificio de Caer Darrow, fuera de Scholomance (no uses el portal).",
		} },
		{ key = "potatoes", name = "Undead Potatoes", quest = 84395, spots = { { 1422, "382546" } }, note = {
			"Inside the house at Felstone Field.",
			"Dentro da casa de Felstone Field.",
			"Dentro de la casa de Felstone Field.",
		} },
		{ key = "studylight", name = "A Study of the Light", spots = { { 1423, "718482" } }, note = {
			"Inside Light's Hope Chapel.",
			"Dentro da Light's Hope Chapel.",
			"Dentro de la Light's Hope Chapel.",
		} },
		{ key = "knightlady", name = "The Knight and the Lady", spots = { { 1423, "544511" }, { 1423, "472423" } }, note = {
			"Near the small lake at Corin's Crossing (a second spot was also reported). It counts once.",
			"Perto do laguinho de Corin's Crossing (outro ponto também foi relatado). Conta uma vez.",
			"Cerca del lago pequeño de Corin's Crossing (también se reportó otro punto). Cuenta una vez.",
		} },
		{ key = "scourge", name = "Scourge: Undead Menace or Misunderstood?", quest = 84401, spots = { { 1423, "312210" } }, note = {
			"On a table before the bridge to Stratholme. Wait for the patrolling elite to move on.",
			"Numa mesa antes da ponte para Stratholme. Espere o elite que patrulha passar.",
			"En una mesa antes del puente a Stratholme. Espera a que pase el élite que patrulla.",
		} },
		{ key = "kaboom", name = "Ka-Boom!", spots = { { 1452, "607377" } }, note = {
			"Shelf behind the alchemy supplies vendor in Everlook.",
			"Estante atrás do vendedor de suprimentos de alquimia em Everlook.",
			"Estantería detrás del vendedor de suministros de alquimia en Everlook.",
		} },
		{ key = "luddite", name = "A Luddite's Guide to Caring for Your Demonic Pet", quest = 79953, spots = { { 1435, "614224" } }, note = {
			"In a cage at Fallow Sanctuary: loot it through the bars, or open it with a Rusted Cage Key from the Lost Ones.",
			"Numa jaula em Fallow Sanctuary: pegue pelas grades ou abra com uma Rusted Cage Key dos Lost Ones.",
			"En una jaula en Fallow Sanctuary: cógelo entre los barrotes o ábrela con una Rusted Cage Key de los Lost Ones.",
		} },
		{ key = "etiquette", name = "Everyday Etiquette", quest = 81952, spots = { { 1447, "207620" } }, note = {
			"On a crate beside a hut at Haldarr Encampment.",
			"Sobre um caixote ao lado de uma cabana em Haldarr Encampment.",
			"Sobre una caja junto a una choza en Haldarr Encampment.",
		} },
		{ key = "venomous", name = "Venomous Journeys", quest = 81954, spots = { { 1425, "360728" } }, note = {
			"At Shadra'Alor.",
			"Em Shadra'Alor.",
			"En Shadra'Alor.",
		} },
		{ key = "mindmetal", name = "A Mind of Metal", quest = 81955, spots = { { 1427, "378493" } }, note = {
			"In The Cauldron.",
			"Em The Cauldron.",
			"En The Cauldron.",
		} },
		{ key = "conjurer", name = "Conjurer's Codex", quest = 81956, spots = { { 1419, "554322" } }, note = {
			"Blasted Lands.",
			"Blasted Lands.",
			"Blasted Lands.",
		} },
	},
}
