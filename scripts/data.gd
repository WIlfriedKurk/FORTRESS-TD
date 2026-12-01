class_name Data
## Static game tables, taken from the design doc "HOW TO HOLD A FORTRESS".

# --- Resources -------------------------------------------------------------
const RES_NAMES := {
	"pierre": "Pierre", "fer": "Fer", "diamant": "Diamant",
	"chene": "Chêne", "bouleau": "Bouleau", "multicolore": "Multicolore",
}
const RES_COLORS := {
	"pierre": Color("#9a9690"), "fer": Color("#5f7d8c"), "diamant": Color("#7fe0f0"),
	"chene": Color("#a8743f"), "bouleau": Color("#e6dcc0"), "multicolore": Color("#d86fd0"),
	"coins": Color("#e8b030"),
}
## Tier N of each building produces this resource (index 0 = tier 1).
const MINE_TIERS := ["pierre", "fer", "diamant"]
const SAW_TIERS := ["chene", "bouleau", "multicolore"]

# --- Buildings ---------------------------------------------------------------
const MAX_LEVEL := 3
const WORKER_CAP := {"mine": [3, 5, 7], "scierie": [3, 5, 7], "forge": [2, 3, 4]}
const UPKEEP_PER_WORKER := {"mine": 2, "scierie": 2, "forge": 3}
const DRAWS_PER_WORKER := 2
## Number of veins that can be open at each level (doc: 2 / 4 / 6).
const VEINS_MAX := [2, 4, 6]
const VEIN_OPEN_COST := [0, 40, 100, 160, 260, 400]

const MINE_VEINS := [
	{"name": "Veine commune", "drops": {"pierre": 75, "coins": 20, "fer": 5}},
	{"name": "Veine riche", "drops": {"pierre": 40, "coins": 50, "fer": 10}},
	{"name": "Galerie de fer", "drops": {"fer": 55, "pierre": 35, "coins": 7, "diamant": 3}},
	{"name": "Poche dorée", "drops": {"coins": 70, "fer": 25, "pierre": 5}},
	{"name": "Cœur de cristal", "drops": {"diamant": 45, "fer": 40, "coins": 15}},
	{"name": "Faille ancienne", "drops": {"coins": 50, "diamant": 25, "fer": 25}},
]
const SAW_VEINS := [
	{"name": "Bosquet de chênes", "drops": {"chene": 75, "coins": 20, "bouleau": 5}},
	{"name": "Clairière", "drops": {"chene": 40, "coins": 50, "bouleau": 10}},
	{"name": "Forêt de bouleaux", "drops": {"bouleau": 55, "chene": 35, "coins": 7, "multicolore": 3}},
	{"name": "Vieux chêne creux", "drops": {"coins": 70, "bouleau": 25, "chene": 5}},
	{"name": "Bois enchanté", "drops": {"multicolore": 45, "bouleau": 40, "coins": 15}},
	{"name": "Arbre-monde", "drops": {"coins": 50, "multicolore": 25, "bouleau": 25}},
]

## Upgrade requirements to reach level 2 and 3 (index 0 = level 2).
## Order from the doc: MINE first, then SCIERIE, FORGE always last.
const UPGRADES := {
	"mine": [
		{"item": "pioche_2", "res": {"chene": 10}, "coins": 80, "needs": {}},
		{"item": "pioche_3", "res": {"bouleau": 10}, "coins": 200, "needs": {}},
	],
	"scierie": [
		{"item": "hache_2", "res": {"pierre": 10, "fer": 3}, "coins": 80, "needs": {"mine": 2}},
		{"item": "hache_3", "res": {"fer": 8, "diamant": 3}, "coins": 200, "needs": {"mine": 3}},
	],
	"forge": [
		{"item": "", "res": {"fer": 8, "bouleau": 8}, "coins": 150, "needs": {"mine": 2, "scierie": 2}},
		{"item": "", "res": {"diamant": 8, "multicolore": 8}, "coins": 350, "needs": {"mine": 3, "scierie": 3}},
	],
}

## Craft queues: price to unlock each one and the forge level it needs.
const QUEUE_PRICE := [0, 60, 150, 300, 600]
const QUEUE_FORGE_LEVEL := [1, 1, 2, 2, 3]

# --- Forge recipes ------------------------------------------------------------
const TIER_NAMES := ["bois", "pierre", "fer"]
const EQUIP := {
	"epee": {"name": "Épée", "stat": "atk", "values": [2, 5, 9], "mine": 3, "saw": 2},
	"bottes": {"name": "Bottes", "stat": "spd", "values": [2, 5, 9], "mine": 1, "saw": 3},
	"baton": {"name": "Bâton", "stat": "mag", "values": [2, 5, 9], "mine": 1, "saw": 4},
}
const STRUCTURES := {
	"barricade": {"name": "Barricade", "hp": [130, 300, 600], "mine": 1, "saw": 4,
		"zone": "field", "desc": "Bloque les ennemis et leur renvoie 25 % des coups"},
	"tour": {"name": "Tourelle", "atk": [12, 24, 42], "mine": 4, "saw": 2,
		"zone": "wall", "desc": "Tire sur les ennemis (perce les armures, touche les volants)"},
	"soin": {"name": "Soin", "heal": [5, 10, 16], "mine": 2, "saw": 2,
		"zone": "any", "desc": "Soigne sa grille et répare un peu la porte"},
}
const UNIQUE_ITEMS := {
	"pioche_2": {"name": "Pioche renforcée", "tier": 1, "res": {"pierre": 6, "chene": 6}, "coins": 30,
		"for": "MINE niv. 2"},
	"hache_2": {"name": "Hache renforcée", "tier": 1, "res": {"pierre": 6, "chene": 6}, "coins": 30,
		"for": "SCIERIE niv. 2"},
	"pioche_3": {"name": "Pioche d'acier", "tier": 2, "res": {"fer": 6, "bouleau": 6}, "coins": 80,
		"for": "MINE niv. 3"},
	"hache_3": {"name": "Hache d'acier", "tier": 2, "res": {"fer": 6, "bouleau": 6}, "coins": 80,
		"for": "SCIERIE niv. 3"},
}

# --- Units ---------------------------------------------------------------------
const UNIT_TYPES := {
	"paysan": {"name": "Paysan", "hp": 45, "atk": 4, "spd": 2, "mag": 1, "ranged": false,
		"special": "", "color": Color("#a2754a")},
	"chevalier": {"name": "Chevalier", "hp": 90, "atk": 9, "spd": 2, "mag": 2, "ranged": false,
		"special": "Grande taillade", "color": Color("#7d93b8")},
	"archer": {"name": "Archer", "hp": 40, "atk": 5, "spd": 6, "mag": 2, "ranged": true,
		"special": "Volée de flèches", "color": Color("#5c9a4a")},
	"mage": {"name": "Mage", "hp": 35, "atk": 2, "spd": 2, "mag": 8, "ranged": true,
		"special": "Boule de magie", "color": Color("#7a5cc4")},
	"heros": {"name": "Héros", "hp": 150, "atk": 15, "spd": 5, "mag": 6, "ranged": false,
		"special": "Aura héroïque", "color": Color("#e0b030")},
	"sorcier": {"name": "Sorcier", "hp": 70, "atk": 3, "spd": 3, "mag": 14, "ranged": true,
		"special": "Pluie de météores", "color": Color("#3a2a6a")},
}
const GACHA_ODDS := [["paysan", 44], ["archer", 22], ["chevalier", 20], ["mage", 10], ["heros", 2], ["sorcier", 2]]
const GACHA_BASE_COST := 30
const GACHA_COST_STEP := 15

const ELEMENTS := {
	"feu": {"name": "Feu", "color": Color("#e0503a")},
	"vent": {"name": "Vent", "color": Color("#4aa0e0")},
	"bois": {"name": "Bois", "color": Color("#4caf50")},
}

# --- Talent tree (paid in souls) ---------------------------------------------------
const TALENT_MAX := 5
const GATE_TALENT_MAX := 8
## The combat tree: the gate is the root; a node opens once its parent has at least 1 level.
## Left branch = the wall and ranged units, right branch = the field and melee units, trunk = the gate
## and the tricks that change how a fight plays. pos is in 0..1 of the tree area. "cost" scales the price.
const TALENT_TREE := [
	{"key": "porte", "name": "Porte renforcée", "desc": "+25 PV max de la porte par niveau.", "max": 8,
		"pos": Vector2(0.5, 0.88), "parent": "", "icon": "structures/tour_2", "cost": 1.0},
	# Left: the wall.
	{"key": "slots_mur", "name": "Remparts élargis", "desc": "Ouvre une case de plus sur la MURAILLE par niveau.", "max": 5,
		"pos": Vector2(0.27, 0.72), "parent": "porte", "icon": "structures/tour_1", "cost": 1.4},
	{"key": "for_archer", "name": "Œil de faucon", "desc": "Archers : +10 % dégâts et +10 % PV par niveau.", "max": 5,
		"pos": Vector2(0.08, 0.5), "parent": "slots_mur", "icon": "units/archer", "cost": 1.0},
	{"key": "for_mage", "name": "Arcanes", "desc": "Mages et Sorciers : +10 % dégâts et +10 % PV par niveau.", "max": 5,
		"pos": Vector2(0.28, 0.46), "parent": "slots_mur", "icon": "units/mage", "cost": 1.2},
	{"key": "volee", "name": "Pluie de flèches", "desc": "La Volée des archers tire 1 flèche de plus par niveau.", "max": 3,
		"pos": Vector2(0.06, 0.2), "parent": "for_archer", "icon": "items/epee_1", "cost": 1.8},
	{"key": "surcharge", "name": "Surcharge arcanique", "desc": "Toutes les attaques spéciales reviennent 12 % plus vite par niveau.", "max": 3,
		"pos": Vector2(0.27, 0.16), "parent": "for_mage", "icon": "items/baton_2", "cost": 2.0},
	# Right: the field.
	{"key": "slots_champ", "name": "Terrain dégagé", "desc": "Ouvre une case de plus sur le TERRAIN par niveau.", "max": 5,
		"pos": Vector2(0.73, 0.72), "parent": "porte", "icon": "structures/barricade_1", "cost": 1.4},
	{"key": "for_chevalier", "name": "Lames aiguisées", "desc": "Chevaliers et Paysans : +10 % dégâts et +10 % PV par niveau.", "max": 5,
		"pos": Vector2(0.92, 0.5), "parent": "slots_champ", "icon": "units/chevalier", "cost": 1.0},
	{"key": "for_heros", "name": "Légende vivante", "desc": "Héros : +10 % dégâts et +10 % PV par niveau.", "max": 5,
		"pos": Vector2(0.72, 0.46), "parent": "slots_champ", "icon": "units/heros", "cost": 1.4},
	{"key": "riposte", "name": "Riposte", "desc": "Les unités du terrain renvoient 20 % des dégâts reçus par niveau à leur agresseur.", "max": 3,
		"pos": Vector2(0.94, 0.2), "parent": "for_chevalier", "icon": "items/epee_2", "cost": 1.8},
	{"key": "dernier", "name": "Dernier rempart", "desc": "Par niveau, une unité par combat qui devait mourir survit à 1 PV et devient invulnérable 2 s.", "max": 3,
		"pos": Vector2(0.73, 0.16), "parent": "for_heros", "icon": "icons/check", "cost": 2.2},
	# Trunk: the gate and fight-changing tricks.
	{"key": "epines", "name": "Porte à pointes", "desc": "Chaque ennemi qui frappe la porte subit 6 dégâts par niveau.", "max": 3,
		"pos": Vector2(0.5, 0.665), "parent": "porte", "icon": "structures/barricade_2", "cost": 1.3},
	{"key": "veterans", "name": "Vétérans", "desc": "+30 % d'expérience gagnée par les unités, par niveau.", "max": 3,
		"pos": Vector2(0.5, 0.435), "parent": "epines", "icon": "icons/stat_atk", "cost": 1.5},
	{"key": "affinite", "name": "Maîtrise des éléments", "desc": "Un élément favorable inflige +10 % de plus par niveau (x1,5 devient x1,6, x1,7...).", "max": 3,
		"pos": Vector2(0.5, 0.215), "parent": "veterans", "icon": "icons/elem_feu", "cost": 1.8},
	{"key": "precision", "name": "Coups précis", "desc": "+4 % de chance de coup critique par niveau (dégâts x2).", "max": 3,
		"pos": Vector2(0.39, 0.04), "parent": "affinite", "icon": "icons/stat_spd", "cost": 2.0},
	{"key": "ceinturon", "name": "Ceinturon", "desc": "Chaque unité peut porter 1 objet de plus par niveau (2 au départ).", "max": 2,
		"pos": Vector2(0.61, 0.04), "parent": "affinite", "icon": "items/bottes_2", "cost": 2.4},
	# Keystones: choose ONE path. Open once the gate talent reaches level 3.
	{"key": "voie_rage", "name": "Voie de la Rage", "desc": "VOIE : toutes tes unités font +25 % de dégâts et attaquent 15 % plus vite, mais ont 15 % de PV en moins.", "max": 1,
		"pos": Vector2(0.1, 0.86), "parent": "porte", "req": 3, "group": "voie_combat", "icon": "icons/elem_feu", "cost": 3.0},
	{"key": "voie_bastion", "name": "Voie du Bastion", "desc": "VOIE : la porte se répare de 2 PV par seconde pendant les combats et les structures sont 50 % plus fortes.", "max": 1,
		"pos": Vector2(0.9, 0.86), "parent": "porte", "req": 3, "group": "voie_combat", "icon": "structures/tour_3", "cost": 3.0},
]

## Grid cells open from the start; the slot talents open the others in this order.
const START_SLOTS := {"wall": [6, 7, 8, 4], "field": [6, 7, 8, 4]}
const SLOT_UNLOCK_ORDER := [3, 5, 1, 0, 2]
const BASE_ITEM_SLOTS := 2

# --- Unit levels ----------------------------------------------------------------------
const UNIT_MAX_LEVEL := 10
const LEVEL_HP := 0.10      # +10 % PV per level above 1
const LEVEL_DMG := 0.08     # +8 % dégâts per level above 1
const XP_SURVIVE := 2       # surviving a defence
const XP_KILL := 1          # each kill
## Kills are shared: each survivor gets this part of all the kills of the fight (split between them),
## the one who finished the enemy keeps a small bonus. So area damage dealers no longer take all the XP.
const XP_SHARE := 0.7
const XP_OWN := 0.3
const XP_BOSS := 3          # bonus when the defence had a boss


## Experience needed to go from `level` to `level + 1`.
static func xp_to_next(level: int) -> int:
	return 6 + 5 * level


## Second tree: the economy (gold, souls, each building and the tavern), rooted on the royal purse.
const TALENT_TREE_ECO := [
	{"key": "or", "name": "Bourse royale", "desc": "+10 % pièces gagnées par ennemi, par niveau", "max": 5,
		"pos": Vector2(0.5, 0.86), "parent": "", "icon": "icons/coin", "cost": 1.0},
	{"key": "ames", "name": "Moisson d'âmes", "desc": "+5 % âmes gagnées par ennemi, par niveau. S'ouvre quand la Bourse royale est au maximum.", "max": 5,
		"pos": Vector2(0.5, 0.5), "parent": "or", "req": 5, "icon": "icons/soul", "cost": 2.2},
	{"key": "perle_luck", "name": "Chasseur de perles", "desc": "+1 % de chance qu'un ennemi lâche une perle, par niveau. Demande Moisson d'âmes niveau 3.", "max": 5,
		"pos": Vector2(0.5, 0.16), "parent": "ames", "req": 3, "icon": "icons/pearl", "cost": 2.8},
	{"key": "prod_mine", "name": "Mineurs experts", "desc": "MINE : +1 tirage de ressource par tour, par niveau", "max": 5,
		"pos": Vector2(0.22, 0.62), "parent": "or", "icon": "res/pierre", "cost": 1.2},
	{"key": "forge_eco", "name": "Maître forgeron", "desc": "FORGE : -8 % de ressources pour fabriquer, par niveau", "max": 5,
		"pos": Vector2(0.1, 0.26), "parent": "prod_mine", "icon": "items/epee_2", "cost": 1.6},
	{"key": "prod_scierie", "name": "Bûcherons experts", "desc": "SCIERIE : +1 tirage de ressource par tour, par niveau", "max": 5,
		"pos": Vector2(0.78, 0.62), "parent": "or", "icon": "res/chene", "cost": 1.2},
	{"key": "taverne_eco", "name": "Recruteurs réputés", "desc": "HÔTEL DE VILLE : les invocations coûtent 10 % de moins, par niveau", "max": 5,
		"pos": Vector2(0.9, 0.26), "parent": "prod_scierie", "icon": "icons/chest", "cost": 1.6},
	{"key": "ouvriers", "name": "Logements ouvriers", "desc": "+1 place d'ouvrier dans la MINE, la SCIERIE et la FORGE, par niveau", "max": 2,
		"pos": Vector2(0.31, 0.3), "parent": "prod_mine", "icon": "units/paysan", "cost": 2.0},
	{"key": "diplomatie", "name": "Diplomatie", "desc": "Le tribut royal coûte 6 % de moins, par niveau", "max": 3,
		"pos": Vector2(0.69, 0.3), "parent": "prod_scierie", "icon": "town/hotel", "cost": 2.0},
	{"key": "voie_marchand", "name": "Voie du Marchand", "desc": "VOIE : +25 % de pièces gagnées en combat et les invocations coûtent 15 % de moins.", "max": 1,
		"pos": Vector2(0.1, 0.86), "parent": "or", "req": 3, "group": "voie_eco", "icon": "icons/coin", "cost": 3.0},
	{"key": "voie_ames", "name": "Pacte des âmes", "desc": "VOIE : +35 % d'âmes gagnées et chaque boss lâche 2 perles de plus.", "max": 1,
		"pos": Vector2(0.9, 0.86), "parent": "or", "req": 3, "group": "voie_eco", "icon": "icons/soul", "cost": 3.0},
]


static func talent_node(key: String) -> Dictionary:
	for n in TALENT_TREE + TALENT_TREE_ECO:
		if n["key"] == key:
			return n
	return {}
const GATE_HP_BASE := 150
const GATE_HP_PER_LEVEL := 25

# --- Enemies (doc order: gobelin, loup, orc, ogre) ------------------------------------
const ENEMY_ORDER := ["gobelin", "loup", "squelette", "orc", "vampire", "ogre"]
const ENEMIES := {
	"gobelin": {"name": "Gobelin", "hp": 24, "atk": 4, "speed": 40.0, "rate": 1.0, "coins": 3,
		"souls": 1, "from_turn": 1, "radius": 20.0, "color": Color("#5fae4a")},
	"loup": {"name": "Loup", "hp": 20, "atk": 3, "speed": 75.0, "rate": 0.7, "coins": 3,
		"souls": 1, "from_turn": 3, "radius": 16.0, "color": Color("#8a8f99")},
	"orc": {"name": "Orc", "hp": 70, "atk": 8, "speed": 30.0, "rate": 1.2, "coins": 7,
		"souls": 2, "from_turn": 6, "radius": 26.0, "color": Color("#4f7a3a")},
	"ogre": {"name": "Ogre", "hp": 200, "atk": 18, "speed": 22.0, "rate": 1.6, "coins": 16,
		"souls": 4, "from_turn": 10, "radius": 38.0, "color": Color("#9a6a4a")},
	# The undead arrive once the greenskins are all out (from turn 9).
	"squelette": {"name": "Squelette", "hp": 24, "atk": 6, "speed": 42.0, "rate": 1.0, "coins": 4,
		"souls": 1, "from_turn": 9, "radius": 20.0, "special": "reassemble", "faction": "undead",
		"desc": "Se relève une fois après sa mort (à moitié de ses PV), sauf s'il est achevé par la magie."},
	"vampire": {"name": "Vampire", "hp": 62, "atk": 8, "speed": 58.0, "rate": 0.9, "coins": 8,
		"souls": 2, "from_turn": 11, "radius": 22.0, "special": "lifesteal", "faction": "undead",
		"desc": "Rapide. Se soigne de 60 % des dégâts qu'il inflige."},
	# Special enemies: each one breaks a rule of the basic fight.
	"chaman": {"name": "Chaman gobelin", "hp": 30, "atk": 3, "speed": 28.0, "rate": 1.2, "coins": 6,
		"souls": 2, "from_turn": 5, "radius": 20.0, "special": "heal", "heal": 8.0,
		"desc": "Soigne les ennemis autour de lui. À abattre en premier !"},
	"bombardier": {"name": "Gobelin bombardier", "hp": 26, "atk": 45, "speed": 48.0, "rate": 1.0, "coins": 5,
		"souls": 2, "from_turn": 7, "radius": 20.0, "special": "explode",
		"desc": "Explose au contact : gros dégâts autour de lui."},
	"archer_gob": {"name": "Gobelin archer", "hp": 22, "atk": 5, "speed": 38.0, "rate": 1.6, "coins": 5,
		"souls": 2, "from_turn": 7, "radius": 20.0, "special": "ranged",
		"desc": "Tire de loin sur tes défenseurs ou sur la porte."},
	"bouclier": {"name": "Orc à bouclier", "hp": 110, "atk": 9, "speed": 24.0, "rate": 1.3, "coins": 9,
		"souls": 3, "from_turn": 9, "radius": 24.0, "special": "armor",
		"desc": "Son bouclier bloque 60 % des tirs (flèches, magie, tourelles)."},
	# Flyers: over the field, straight to the gate. Only shooters, turrets and magic reach them.
	"harpie": {"name": "Harpie", "hp": 40, "atk": 7, "speed": 50.0, "rate": 1.0, "coins": 6, "souls": 2, "from_turn": 7,
		"radius": 20.0, "special": "flying", "desc": "Vole au-dessus du terrain : seuls les tireurs, les mages et les tourelles la touchent. Elle frappe la porte directement."},
	"chauve_souris": {"name": "Chauve-souris géante", "hp": 26, "atk": 5, "speed": 72.0, "rate": 0.8, "coins": 4, "souls": 1,
		"from_turn": 10, "radius": 18.0, "special": "flying", "faction": "undead",
		"desc": "Vole très vite au-dessus du terrain : seuls les tireurs, les mages et les tourelles la touchent."},
	"squelette_bouclier": {"name": "Squelette à bouclier", "hp": 40, "atk": 7, "speed": 32.0, "rate": 1.2, "coins": 7,
		"souls": 2, "from_turn": 10, "radius": 22.0, "shield": 50, "faction": "undead",
		"desc": "Bouclier d'os de 50 points : il absorbe les dégâts avant les PV. La magie le brise 2x plus vite."},
	"necromancien": {"name": "Nécromancien", "hp": 45, "atk": 5, "speed": 26.0, "rate": 1.4, "coins": 10,
		"souls": 3, "from_turn": 12, "radius": 22.0, "special": "raise", "faction": "undead",
		"desc": "Reste en retrait. Relève 2 squelettes toutes les 7 s et donne un bouclier d'os aux morts-vivants proches. À abattre en premier !"},
}
const SPECIAL_ORDER := ["chaman", "bombardier", "archer_gob", "bouclier", "harpie", "squelette_bouclier", "necromancien", "chauve_souris"]
## Tower-only creatures (never in the gate waves).
const TOWER_ENEMIES := {
	"slime": {"name": "Slime", "hp": 34, "atk": 4, "speed": 32.0, "rate": 1.0, "coins": 3, "souls": 1, "radius": 22.0,
		"special": "split", "faction": "tower", "desc": "Se divise en 2 petits slimes quand il meurt."},
	"petit_slime": {"name": "Petit slime", "hp": 12, "atk": 2, "speed": 48.0, "rate": 0.8, "coins": 1, "souls": 0,
		"radius": 14.0, "faction": "tower", "desc": "Petit, rapide et fragile."},
	"homme_lezard": {"name": "Homme-lézard", "hp": 50, "atk": 7, "speed": 55.0, "rate": 0.8, "coins": 5, "souls": 1,
		"radius": 20.0, "special": "dodge", "faction": "tower", "desc": "Agile : esquive 30 % des tirs (flèches, magie, tourelles)."},
	"golem": {"name": "Golem", "hp": 170, "atk": 14, "speed": 16.0, "rate": 1.6, "coins": 10, "souls": 3, "radius": 34.0,
		"special": "stone", "faction": "tower", "desc": "Peau de pierre : chaque coup perd 5 dégâts, sauf la magie."},
}
## Shields: magic damage breaks them this much faster.
const SHIELD_MAGIC := 2.0
const NECRO_SHIELD := 25.0


static func is_undead(type: String) -> bool:
	return enemy_def(type).get("faction", "") == "undead"

## Bosses: one arrives at the end of every tribute turn (every 5 turns), in this order, then loops stronger.
const BOSS_ORDER := ["roi_gobelin", "alpha_loup", "chef_orc", "titan", "liche"]
const BOSSES := {
	"roi_gobelin": {"name": "Roi Gobelin", "hp": 200, "atk": 11, "speed": 18.0, "rate": 1.4, "coins": 60,
		"souls": 25, "radius": 44.0, "ability": "summon", "cd": 6.0,
		"desc": "Appelle deux gobelins en renfort toutes les 6 s."},
	"alpha_loup": {"name": "Alpha des Loups", "hp": 560, "atk": 18, "speed": 30.0, "rate": 0.9, "coins": 90,
		"souls": 35, "radius": 40.0, "ability": "dash", "cd": 5.0,
		"desc": "Bondit en avant et fait hurler la meute (loups plus rapides)."},
	"chef_orc": {"name": "Chef de guerre Orc", "hp": 950, "atk": 26, "speed": 16.0, "rate": 1.4, "coins": 140,
		"souls": 50, "radius": 44.0, "ability": "warcry", "cd": 8.0,
		"desc": "Cri de guerre : tous les ennemis accélèrent, il se protège 3 s."},
	"titan": {"name": "Ogre Titan", "hp": 1700, "atk": 40, "speed": 12.0, "rate": 2.0, "coins": 220,
		"souls": 80, "radius": 48.0, "ability": "slam", "cd": 6.0,
		"desc": "Frappe le sol : blesse et étourdit les défenseurs proches."},
	"liche": {"name": "Seigneur Liche", "hp": 2300, "atk": 34, "speed": 13.0, "rate": 1.5, "coins": 300,
		"souls": 110, "radius": 46.0, "ability": "raise", "cd": 7.0, "shield": 300, "faction": "undead",
		"desc": "Bouclier d'os de 300 points. Relève 4 squelettes et protège tous les morts-vivants toutes les 7 s."},
	# Tower bosses (every 5 floors).
	"roi_slime": {"name": "Roi Slime", "hp": 520, "atk": 12, "speed": 14.0, "rate": 1.4, "coins": 80, "souls": 30,
		"radius": 48.0, "ability": "slimes", "cd": 7.0, "special": "split", "faction": "tower",
		"desc": "Crache 2 slimes toutes les 7 s et se divise en 3 en mourant."},
	"chef_lezard": {"name": "Chef des lézards", "hp": 900, "atk": 20, "speed": 24.0, "rate": 0.9, "coins": 120, "souls": 45,
		"radius": 40.0, "ability": "frenzy", "cd": 7.0, "special": "dodge", "faction": "tower",
		"desc": "Esquive les tirs. Frénésie : tous les ennemis foncent 3 s et il appelle 2 hommes-lézards."},
	"golem_ancien": {"name": "Golem ancien", "hp": 1800, "atk": 34, "speed": 10.0, "rate": 2.0, "coins": 180, "souls": 70,
		"radius": 50.0, "ability": "slam", "cd": 6.0, "special": "stone", "shield": 300, "faction": "tower",
		"desc": "Peau de pierre et bouclier de cristal. Frappe le sol : blesse et étourdit les défenseurs proches."},
	"dragon": {"name": "Dragon", "hp": 6000, "atk": 45, "speed": 9.0, "rate": 1.8, "coins": 500, "souls": 200,
		"radius": 60.0, "ability": "breath", "cd": 6.0, "shield": 600, "faction": "tower",
		"desc": "Le maître de la tour. Souffle de feu sur toute une colonne : brûle les défenseurs et l'étendard."},
}

# --- The tower --------------------------------------------------------------------------------
## 30 floors, a boss every 5. One assault per turn. The units that went up then rest for one whole
## turn: unusable for the rest of this turn and all of the next one. Knocked out = wounded: one more turn.
const TOWER_FLOORS := 30
const TOWER_BOSSES := {5: "roi_slime", 10: "chef_lezard", 15: "golem_ancien", 20: "roi_slime", 25: "golem_ancien", 30: "dragon"}
const TOWER_REST := 2    # counted down at each end of turn: back at the start of turn + 2
const TOWER_WOUND := 3


## Floor f is clearly harder than gate turn f: 30 % more HP, 25 % more damage, more enemies.
static func tower_hp_mult(f: int) -> float:
	return 1.3 * (1.0 + 0.06 * (f - 1) + 0.011 * (f - 1) * (f - 1))


static func tower_boss_mult(f: int) -> float:
	return 1.3 * (1.0 + 0.05 * (f - 1))


static func tower_atk_mult(f: int) -> float:
	return 1.25 * (1.0 + 0.08 * (f - 1))


## Relics: what only the tower gives. Each boss floor leaves one, a permanent bonus for the whole game.
const TOWER_RELICS := {
	5: {"key": "gelee", "name": "Gelée royale", "desc": "+10 % de PV pour toutes tes unités.", "icon": "enemies/roi_slime"},
	10: {"key": "oeil", "name": "Œil du chef lézard", "desc": "+5 % de chances de coup critique pour tes unités.", "icon": "enemies/chef_lezard"},
	15: {"key": "coeur", "name": "Cœur de golem", "desc": "+100 PV max pour la porte.", "icon": "enemies/golem_ancien"},
	20: {"key": "couronne", "name": "Couronne gluante", "desc": "+1 perle à chaque fin de tour.", "icon": "icons/pearl"},
	25: {"key": "cristal", "name": "Cristal ancien", "desc": "Tes structures sont 30 % plus fortes.", "icon": "structures/tour_3"},
	30: {"key": "ecaille", "name": "Écaille de dragon", "desc": "Toutes tes unités infligent +20 % de dégâts.", "icon": "enemies/dragon"},
}


static func relic(key: String) -> Dictionary:
	for f in TOWER_RELICS:
		if TOWER_RELICS[f]["key"] == key:
			return TOWER_RELICS[f]
	return {}


static func enemy_def(type: String) -> Dictionary:
	if BOSSES.has(type):
		return BOSSES[type]
	if TOWER_ENEMIES.has(type):
		return TOWER_ENEMIES[type]
	return ENEMIES[type]


# --- Element wheel ------------------------------------------------------------------------
## Each element beats the next: Feu brûle le Bois, le Bois brise le Vent, le Vent souffle le Feu.
const ELEMENT_BEATS := {"feu": "bois", "bois": "vent", "vent": "feu"}
const ELEMENT_STRONG := 1.5
const ELEMENT_WEAK := 0.7


static func element_mult(attacker: String, defender: String) -> float:
	if attacker == "" or defender == "":
		return 1.0
	if ELEMENT_BEATS.get(attacker, "") == defender:
		return ELEMENT_STRONG
	if ELEMENT_BEATS.get(defender, "") == attacker:
		return ELEMENT_WEAK
	return 1.0


## The element that beats `e` (what the player should bring against it).
static func counter_of(e: String) -> String:
	for k in ELEMENT_BEATS:
		if ELEMENT_BEATS[k] == e:
			return k
	return ""

## Objective k (1-based): own `target` coins at the end of turn `deadline`; it is then paid.
static func objective(k: int) -> Dictionary:
	return {"deadline": 5 * k, "target": 140 * k * k}

static func tier_res(building: String, tier: int) -> String:
	if building == "mine":
		return MINE_TIERS[tier - 1]
	return SAW_TIERS[tier - 1]


# --- Elite enemies -------------------------------------------------------------------------
## From turn 6 some enemies are elites: tougher, worth double, with one affix.
const ELITE_FROM_TURN := 7
const ELITE_HP := 1.6
const ELITE_AFFIXES := {
	"enrage": {"name": "Enragé", "desc": "+40 % de dégâts et frappe 25 % plus vite.", "color": Color("#ff5a3a")},
	"epines": {"name": "Épineux", "desc": "Renvoie 30 % des coups de corps à corps à son agresseur.", "color": Color("#8aff6a")},
	"rapide": {"name": "Véloce", "desc": "Avance 60 % plus vite.", "color": Color("#7fd0ff")},
	"regen": {"name": "Régénérant", "desc": "Récupère 3 % de ses PV par seconde.", "color": Color("#6ad04a")},
	"colosse": {"name": "Colosse", "desc": "PV doublés, mais 25 % plus lent.", "color": Color("#c8a060")},
	"protege": {"name": "Protégé", "desc": "Bouclier magique égal à la moitié de ses PV (la magie le brise 2x plus vite).", "color": Color("#7fc8ff")},
}


# --- Wave events -----------------------------------------------------------------------------
## Something that happens during one wave. They are announced in the forecast before the fight.
## good = helps the player. "needs" = only rolled if the wave has that kind of enemy.
const WAVE_EVENTS := {
	"brouillard": {"name": "Brouillard", "good": false, "icon": "icons/leaves",
		"desc": "La portée des tireurs (muraille, tourelles) est réduite de moitié."},
	"pluie": {"name": "Pluie battante", "good": false, "icon": "icons/elem_vent",
		"desc": "Le Feu inflige 30 % de dégâts en moins, pour tout le monde."},
	"renforts": {"name": "Renforts ennemis", "good": false, "icon": "icons/stat_atk",
		"desc": "Au milieu de la vague, 4 ennemis de plus arrivent."},
	"ruee": {"name": "Ruée", "good": false, "icon": "icons/stat_spd",
		"desc": "Les ennemis sortent deux fois plus vite."},
	"lune": {"name": "Lune de sang", "good": false, "icon": "icons/soul", "needs": "undead",
		"desc": "Les morts-vivants avancent et frappent 30 % plus fort."},
	"orage": {"name": "Orage", "good": true, "icon": "icons/stat_mag",
		"desc": "La foudre frappe un ennemi au hasard toutes les 3 s (40 dégâts, x2 sur les boucliers)."},
	"ravitaillement": {"name": "Ravitaillement", "good": true, "icon": "icons/stat_hp",
		"desc": "La porte récupère 20 % de ses PV au début de la vague."},
	"benediction": {"name": "Bénédiction", "good": true, "icon": "icons/check",
		"desc": "Tes unités infligent +25 % de dégâts pendant cette vague."},
}
const EVENT_FROM_TURN := 3


static func event_chance(turn: int) -> float:
	if turn < EVENT_FROM_TURN:
		return 0.0
	return minf(0.45, 0.18 + 0.02 * (turn - EVENT_FROM_TURN))


# --- Achievements ---------------------------------------------------------------------------------
## Goals of one game, each with a small reward. "stat" is checked by GS.check_achievements().
const ACHIEVEMENTS := [
	{"key": "premier_boss", "name": "Tueur de rois", "desc": "Vaincre un premier boss.", "reward": {"pearls": 2}},
	{"key": "tour_10", "name": "Tenir bon", "desc": "Atteindre le tour 10.", "reward": {"pearls": 3}},
	{"key": "tour_20", "name": "Forteresse imprenable", "desc": "Atteindre le tour 20.", "reward": {"pearls": 3, "souls": 60}},
	{"key": "tribut_3", "name": "Sujet modèle", "desc": "Payer 3 tributs au roi.", "reward": {"coins": 120}},
	{"key": "armee", "name": "Une vraie armée", "desc": "Avoir 20 unités en même temps.", "reward": {"pearls": 2}},
	{"key": "fusion", "name": "Alchimiste", "desc": "Faire une première fusion.", "reward": {"pearls": 1}},
	{"key": "etoiles", "name": "Trois étoiles", "desc": "Obtenir une unité à 3 étoiles.", "reward": {"pearls": 3}},
	{"key": "niveau_max", "name": "Vétéran", "desc": "Monter une unité au niveau 10.", "reward": {"pearls": 2}},
	{"key": "forgeron", "name": "Maître de la forge", "desc": "Fabriquer 10 objets.", "reward": {"coins": 80}},
	{"key": "sans_perte", "name": "Aucune perte", "desc": "Gagner un combat à partir du tour 5 sans perdre d'unité.", "reward": {"souls": 40}},
	{"key": "ville_max", "name": "Bâtisseur", "desc": "Mine, scierie et forge au niveau 3.", "reward": {"pearls": 3}},
	{"key": "talents", "name": "Sage", "desc": "Terminer un arbre de talent.", "reward": {"pearls": 2}},
	{"key": "tour_5", "name": "Grimpeur", "desc": "Conquérir l'étage 5 de la tour.", "reward": {"pearls": 2}},
	{"key": "relique", "name": "Collectionneur", "desc": "Obtenir une relique de la tour.", "reward": {"souls": 30}},
	{"key": "tour_15", "name": "Sommet en vue", "desc": "Conquérir l'étage 15 de la tour.", "reward": {"pearls": 4}},
	{"key": "dragon", "name": "Tueur de dragon", "desc": "Vaincre le dragon au sommet de la tour.", "reward": {"pearls": 10}},
]


# --- Difficulty ---------------------------------------------------------------------------------
## Chosen at the start of a game. hp/atk multiply every enemy (gate and tower), elite = extra elite chance.
const DIFFICULTIES := {
	"facile": {"name": "Facile", "hp": 0.65, "atk": 0.8, "elite": -0.05, "gate": 75,
		"desc": "Pour découvrir le jeu : ennemis moins solides et porte plus résistante."},
	"normal": {"name": "Normal", "hp": 1.0, "atk": 1.0, "elite": 0.0, "desc": "Le défi prévu : il faut utiliser toute la ville."},
	"difficile": {"name": "Difficile", "hp": 1.3, "atk": 1.2, "elite": 0.06, "desc": "Pour les vétérans : chaque erreur se paie."},
}


# --- Unit fusion -----------------------------------------------------------------------------
## Three units of the same type and the same star level merge into one with one more star.
const MAX_STARS := 3
const STAR_BONUS := 0.35   # +35 % PV and dégâts per star above 1
const MERGE_COUNT := 3


static func elite_chance(turn: int) -> float:
	if turn < ELITE_FROM_TURN:
		return 0.0
	return minf(0.35, 0.03 + 0.014 * (turn - ELITE_FROM_TURN))


# --- Boss rewards -----------------------------------------------------------------------------
## After a boss falls the player picks 1 of 3 of these.
const BOSS_REWARDS := {
	"recrue": {"name": "Recrue d'élite", "desc": "Un Chevalier, un Archer ou un Mage déjà niveau 3.", "icon": "units/chevalier"},
	"legende": {"name": "Légende", "desc": "Un Héros ou un Sorcier niveau 2 rejoint ta ville.", "icon": "units/heros", "rare": true},
	"arme": {"name": "Arme de fer", "desc": "Un équipement de fer supérieur (ATK, SPD ou MAG).", "icon": "items/epee_3"},
	"rempart": {"name": "Rempart royal", "desc": "Une tourelle ou une barricade de pierre supérieure.", "icon": "structures/tour_2"},
	"entrainement": {"name": "Entraînement", "desc": "+1 niveau pour chaque unité en défense.", "icon": "icons/stat_atk"},
	"tresor": {"name": "Trésor du boss", "desc": "Un coffre de pièces (grandit avec les tributs).", "icon": "icons/coin"},
	"ames": {"name": "Moisson d'âmes", "desc": "+40 âmes pour l'arbre de talent.", "icon": "icons/soul"},
	"perles": {"name": "Perles", "desc": "+3 perles (3 invocations gratuites).", "icon": "icons/pearl"},
	"case": {"name": "Case offerte", "desc": "Ouvre gratuitement une case de la Porte (muraille ou terrain).", "icon": "icons/lock"},
}


# --- Expeditions ---------------------------------------------------------------------------
## Spare units can explore for a few turns. Success depends on their power vs the danger.
## Failure can cost units (permadeath), success brings rewards and experience.
const EXPEDITIONS := [
	{"key": "foret", "name": "Forêt sombre", "turns": 1, "min": 1, "max": 2, "danger": 1.0, "loss": 0.15,
		"icon": "res/chene", "desc": "Une courte battue dans les bois. Peu de risques.",
		"rewards": {"chene": [3, 6], "bouleau": [1, 3], "coins": [10, 25]}},
	{"key": "mines", "name": "Mines abandonnées", "turns": 2, "min": 2, "max": 3, "danger": 2.4, "loss": 0.25,
		"icon": "res/fer", "desc": "Des galeries oubliées, du fer et des pierres précieuses.",
		"rewards": {"fer": [3, 6], "diamant": [1, 3], "coins": [25, 50]}},
	{"key": "ruines", "name": "Ruines elfiques", "turns": 3, "min": 2, "max": 4, "danger": 4.5, "loss": 0.35,
		"icon": "icons/pearl", "desc": "Un temple ancien gardé par des esprits. Gros butin.",
		"rewards": {"multicolore": [2, 5], "pearls": [1, 3], "souls": [15, 30], "item": [1, 1]}},
]
const EXPEDITION_POWER := {"paysan": 0.6, "archer": 1.0, "chevalier": 1.2, "mage": 1.1, "heros": 2.2, "sorcier": 2.2}


static func expedition(key: String) -> Dictionary:
	for e in EXPEDITIONS:
		if e["key"] == key:
			return e
	return {}
