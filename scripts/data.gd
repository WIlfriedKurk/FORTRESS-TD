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
	"barricade": {"name": "Barricade", "hp": [80, 180, 360], "mine": 1, "saw": 4,
		"zone": "field", "desc": "Bloque les ennemis"},
	"tour": {"name": "Tourelle", "atk": [6, 12, 20], "mine": 4, "saw": 2,
		"zone": "wall", "desc": "Tire sur les ennemis"},
	"soin": {"name": "Soin", "heal": [3, 6, 10], "mine": 2, "saw": 2,
		"zone": "any", "desc": "Soigne sa grille"},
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
		"pos": Vector2(0.5, 0.64), "parent": "porte", "icon": "structures/barricade_2", "cost": 1.3},
	{"key": "veterans", "name": "Vétérans", "desc": "+30 % d'expérience gagnée par les unités, par niveau.", "max": 3,
		"pos": Vector2(0.5, 0.455), "parent": "epines", "icon": "icons/stat_atk", "cost": 1.5},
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
const XP_BOSS := 3          # bonus when the defence had a boss


## Experience needed to go from `level` to `level + 1`.
static func xp_to_next(level: int) -> int:
	return 6 + 5 * level


## Second tree: the economy (gold, souls, each building and the tavern), rooted on the royal purse.
const TALENT_TREE_ECO := [
	{"key": "or", "name": "Bourse royale", "desc": "+10 % pièces gagnées par ennemi, par niveau", "max": 5,
		"pos": Vector2(0.5, 0.86), "parent": "", "icon": "icons/coin", "cost": 1.0},
	{"key": "ames", "name": "Moisson d'âmes", "desc": "+10 % âmes gagnées par ennemi, par niveau", "max": 5,
		"pos": Vector2(0.5, 0.5), "parent": "or", "icon": "icons/soul", "cost": 1.3},
	{"key": "perle_luck", "name": "Chasseur de perles", "desc": "+2 % de chance qu'un ennemi lâche une perle", "max": 5,
		"pos": Vector2(0.5, 0.16), "parent": "ames", "icon": "icons/pearl", "cost": 1.8},
	{"key": "prod_mine", "name": "Mineurs experts", "desc": "MINE : +1 tirage de ressource par tour, par niveau", "max": 5,
		"pos": Vector2(0.22, 0.62), "parent": "or", "icon": "res/pierre", "cost": 1.2},
	{"key": "forge_eco", "name": "Maître forgeron", "desc": "FORGE : -8 % de ressources pour fabriquer, par niveau", "max": 5,
		"pos": Vector2(0.1, 0.26), "parent": "prod_mine", "icon": "items/epee_2", "cost": 1.6},
	{"key": "prod_scierie", "name": "Bûcherons experts", "desc": "SCIERIE : +1 tirage de ressource par tour, par niveau", "max": 5,
		"pos": Vector2(0.78, 0.62), "parent": "or", "icon": "res/chene", "cost": 1.2},
	{"key": "taverne_eco", "name": "Taverne réputée", "desc": "TAVERNE : -10 % sur le prix des tirages, par niveau", "max": 5,
		"pos": Vector2(0.9, 0.26), "parent": "prod_scierie", "icon": "icons/chest", "cost": 1.6},
	{"key": "ouvriers", "name": "Logements ouvriers", "desc": "+1 place d'ouvrier dans la MINE, la SCIERIE et la FORGE, par niveau", "max": 2,
		"pos": Vector2(0.31, 0.3), "parent": "prod_mine", "icon": "units/paysan", "cost": 2.0},
	{"key": "diplomatie", "name": "Diplomatie", "desc": "Le tribut royal coûte 6 % de moins, par niveau", "max": 3,
		"pos": Vector2(0.69, 0.3), "parent": "prod_scierie", "icon": "town/hotel", "cost": 2.0},
	{"key": "voie_marchand", "name": "Voie du Marchand", "desc": "VOIE : +25 % de pièces gagnées en combat et les tirages du gacha coûtent 15 % de moins.", "max": 1,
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
const ENEMY_ORDER := ["gobelin", "loup", "orc", "ogre"]
const ENEMIES := {
	"gobelin": {"name": "Gobelin", "hp": 24, "atk": 4, "speed": 40.0, "rate": 1.0, "coins": 3,
		"souls": 1, "from_turn": 1, "radius": 20.0, "color": Color("#5fae4a")},
	"loup": {"name": "Loup", "hp": 20, "atk": 3, "speed": 75.0, "rate": 0.7, "coins": 3,
		"souls": 1, "from_turn": 3, "radius": 16.0, "color": Color("#8a8f99")},
	"orc": {"name": "Orc", "hp": 70, "atk": 8, "speed": 30.0, "rate": 1.2, "coins": 7,
		"souls": 2, "from_turn": 6, "radius": 26.0, "color": Color("#4f7a3a")},
	"ogre": {"name": "Ogre", "hp": 200, "atk": 18, "speed": 22.0, "rate": 1.6, "coins": 16,
		"souls": 4, "from_turn": 10, "radius": 38.0, "color": Color("#9a6a4a")},
	# Special enemies: each one breaks a rule of the basic fight.
	"chaman": {"name": "Chaman gobelin", "hp": 30, "atk": 3, "speed": 28.0, "rate": 1.2, "coins": 6,
		"souls": 2, "from_turn": 5, "radius": 20.0, "special": "heal", "heal": 8.0,
		"desc": "Soigne les ennemis autour de lui. À abattre en premier !"},
	"bombardier": {"name": "Gobelin bombardier", "hp": 26, "atk": 45, "speed": 48.0, "rate": 1.0, "coins": 5,
		"souls": 2, "from_turn": 6, "radius": 20.0, "special": "explode",
		"desc": "Explose au contact : gros dégâts autour de lui."},
	"archer_gob": {"name": "Gobelin archer", "hp": 22, "atk": 5, "speed": 38.0, "rate": 1.6, "coins": 5,
		"souls": 2, "from_turn": 7, "radius": 20.0, "special": "ranged",
		"desc": "Tire de loin sur tes défenseurs ou sur la porte."},
	"bouclier": {"name": "Orc à bouclier", "hp": 110, "atk": 9, "speed": 24.0, "rate": 1.3, "coins": 9,
		"souls": 3, "from_turn": 9, "radius": 24.0, "special": "armor",
		"desc": "Son bouclier bloque 60 % des tirs (flèches, magie, tourelles)."},
}
const SPECIAL_ORDER := ["chaman", "bombardier", "archer_gob", "bouclier"]

## Bosses: one arrives at the end of every tribute turn (every 5 turns), in this order, then loops stronger.
const BOSS_ORDER := ["roi_gobelin", "alpha_loup", "chef_orc", "titan"]
const BOSSES := {
	"roi_gobelin": {"name": "Roi Gobelin", "hp": 260, "atk": 11, "speed": 18.0, "rate": 1.4, "coins": 60,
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
}


static func enemy_def(type: String) -> Dictionary:
	return BOSSES[type] if BOSSES.has(type) else ENEMIES[type]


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
const ELITE_FROM_TURN := 6
const ELITE_HP := 1.6
const ELITE_AFFIXES := {
	"enrage": {"name": "Enragé", "desc": "+40 % de dégâts et frappe 25 % plus vite.", "color": Color("#ff5a3a")},
	"epines": {"name": "Épineux", "desc": "Renvoie 30 % des coups de corps à corps à son agresseur.", "color": Color("#8aff6a")},
	"rapide": {"name": "Véloce", "desc": "Avance 60 % plus vite.", "color": Color("#7fd0ff")},
	"regen": {"name": "Régénérant", "desc": "Récupère 3 % de ses PV par seconde.", "color": Color("#6ad04a")},
	"colosse": {"name": "Colosse", "desc": "PV doublés, mais 25 % plus lent.", "color": Color("#c8a060")},
}


static func elite_chance(turn: int) -> float:
	if turn < ELITE_FROM_TURN:
		return 0.0
	return minf(0.2, 0.03 + 0.012 * (turn - ELITE_FROM_TURN))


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
	"perles": {"name": "Perles", "desc": "+3 perles (3 tirages gratuits).", "icon": "icons/pearl"},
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
