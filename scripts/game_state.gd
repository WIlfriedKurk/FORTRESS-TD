extends Node
## Autoload "GS": the whole run's state plus the rules that change it.

signal changed
signal game_over(reason: String)

var turn := 1
var coins := 0
var souls := 0
var objective_index := 1
var gacha_pulls := 0
var free_pulls := 0     # free tavern packs (one per tribute paid)
var pearls := 0         # dropped by enemies; one pearl = one tavern pull
var ledger: Array = []  # every coin change: {turn, label, amount}
var last_production := {}  # resources produced at the end of the last turn
var is_over := false

var res := {}                    # resource id -> amount
var levels := {}                 # "mine" / "scierie" / "forge" -> 1..3
var veins := {}                  # "mine" / "scierie" -> number of open veins
var units: Array = []            # Array of Dictionary
var items: Array = []            # equipment + unique items
var structures: Array = []       # structures built at the forge
var queues: Array = []           # forge craft queues: null (idle) or job Dictionary
var queue_unlocked: Array = []   # bool per queue
var talents := {}                # talent key -> level
var formation := {"wall": [], "field": []}
var expeditions: Array = []      # {key, units: [ids], left, chance}

var _next_id := 1
var save_enabled := false        # only the real game (not the tests) writes the save file

var save_path := "user://savegame.dat"   # tests point this elsewhere
const SAVE_VERSION := 1
## Everything that makes up a run, saved as-is.
const SAVED := ["turn", "coins", "souls", "objective_index", "gacha_pulls", "free_pulls", "pearls", "ledger",
	"last_production", "res", "levels", "veins", "units", "items", "structures", "queues", "queue_unlocked",
	"talents", "formation", "expeditions", "_next_id"]
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	new_game()


func new_game() -> void:
	rng.randomize()
	turn = 1
	coins = 60
	souls = 0
	objective_index = 1
	gacha_pulls = 0
	free_pulls = 1
	pearls = 0
	ledger = []
	last_production = {}
	is_over = false
	res = {}
	for r in Data.RES_NAMES:
		res[r] = 0
	res["pierre"] = 6
	res["chene"] = 6
	levels = {"mine": 1, "scierie": 1, "forge": 1}
	veins = {"mine": 1, "scierie": 1}
	units = []
	items = []
	structures = []
	queues = [null, null, null, null, null]
	queue_unlocked = [true, false, false, false, false]
	talents = {}
	expeditions = []
	formation = {"wall": [], "field": []}
	for i in 9:
		formation["wall"].append(null)
		formation["field"].append(null)
	for t in ["paysan", "paysan", "paysan", "paysan", "chevalier", "archer", "archer"]:
		add_unit(t)
	# Starting jobs and a starting defence.
	units[0]["job"] = "mine"
	units[1]["job"] = "scierie"
	units[2]["job"] = "forge"
	formation["field"][7] = {"kind": "unit", "id": units[4]["id"]}
	formation["field"][6] = {"kind": "unit", "id": units[3]["id"]}
	formation["wall"][6] = {"kind": "unit", "id": units[5]["id"]}
	formation["wall"][8] = {"kind": "unit", "id": units[6]["id"]}
	var b := _add_structure("barricade", 1)
	formation["field"][8] = {"kind": "structure", "id": b["id"]}
	changed.emit()


# --- Save / load ------------------------------------------------------------------------
func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> void:
	if not save_enabled or is_over:
		return
	var data := {"version": SAVE_VERSION}
	for k in SAVED:
		data[k] = get(k)
	var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(var_to_str(data))
	f.close()
	# Write then rename, so a crash mid-write never leaves a broken save.
	DirAccess.rename_absolute(save_path + ".tmp", save_path)


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var data = str_to_var(f.get_as_text())
	f.close()
	if not (data is Dictionary) or not data.has("turn"):
		return false
	new_game()
	for k in SAVED:
		if data.has(k):
			set(k, data[k])
	is_over = false
	changed.emit()
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(save_path)


## Summary for the title screen: {"turn", "units", "coins"}.
func save_summary() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return {}
	var data = str_to_var(f.get_as_text())
	f.close()
	if not (data is Dictionary):
		return {}
	return {"turn": data.get("turn", 1), "units": (data.get("units", []) as Array).size(), "coins": data.get("coins", 0)}


func new_id() -> int:
	_next_id += 1
	return _next_id


# --- Units ---------------------------------------------------------------------
func add_unit(type: String) -> Dictionary:
	var elements: Array = Data.ELEMENTS.keys()
	var u := {
		"id": new_id(), "type": type,
		"element": elements[rng.randi() % elements.size()],
		"items": [], "job": "", "level": 1, "xp": 0,
	}
	units.append(u)
	return u


func get_unit(id: int) -> Dictionary:
	for u in units:
		if u["id"] == id:
			return u
	return {}


## A unit that died in defence: gone for good; its items go back to the chest.
func lose_unit(id: int) -> void:
	var u := get_unit(id)
	if u.is_empty():
		return
	remove_from_formation("unit", id)
	u["items"] = []
	units.erase(u)
	changed.emit()


func unit_name(u: Dictionary) -> String:
	return Data.UNIT_TYPES[u["type"]]["name"]


## Talent branch that boosts a unit type (one branch covers two close types).
const TYPE_TALENT := {"paysan": "for_chevalier", "chevalier": "for_chevalier", "archer": "for_archer",
	"mage": "for_mage", "sorcier": "for_mage", "heros": "for_heros"}


## Final stats with level, items and talents applied.
func unit_stats(u: Dictionary) -> Dictionary:
	var base: Dictionary = Data.UNIT_TYPES[u["type"]]
	var s := {"hp": float(base["hp"]), "atk": float(base["atk"]), "spd": float(base["spd"]),
		"mag": float(base["mag"])}
	for iid in u["items"]:
		var it := get_item(iid)
		if it.is_empty():
			continue
		for k in it["stats"]:
			s[k] += it["stats"][k]
	var lv: int = u.get("level", 1)
	var tl := talent_level(TYPE_TALENT.get(u["type"], ""))
	var rage := talent_level("voie_rage") > 0
	s["hp"] *= (1.0 + Data.LEVEL_HP * (lv - 1)) * (1.0 + 0.10 * tl) * (0.85 if rage else 1.0)
	s["dmg_mult"] = (1.0 + Data.LEVEL_DMG * (lv - 1)) * (1.0 + 0.10 * tl) * (1.25 if rage else 1.0)
	s["level"] = lv
	return s


# --- Unit levels ------------------------------------------------------------------------
func unit_level(u: Dictionary) -> int:
	return u.get("level", 1)


func xp_mult() -> float:
	return 1.0 + 0.3 * talent_level("veterans")


## Gives experience to a unit; returns how many levels it gained.
func give_xp(u: Dictionary, amount: int) -> int:
	if u.is_empty() or amount <= 0:
		return 0
	var gained := 0
	u["xp"] = u.get("xp", 0) + amount
	while u.get("level", 1) < Data.UNIT_MAX_LEVEL and u["xp"] >= Data.xp_to_next(u.get("level", 1)):
		u["xp"] -= Data.xp_to_next(u["level"])
		u["level"] = u.get("level", 1) + 1
		gained += 1
	if u.get("level", 1) >= Data.UNIT_MAX_LEVEL:
		u["xp"] = 0
	return gained


# --- Formation slots --------------------------------------------------------------------
## Grid cells that can hold a defender: the starting ones plus those opened by the slot talents.
func open_slots(zone: String) -> Array:
	var out: Array = Data.START_SLOTS[zone].duplicate()
	var extra := talent_level("slots_mur" if zone == "wall" else "slots_champ")
	for i in mini(extra, Data.SLOT_UNLOCK_ORDER.size()):
		out.append(Data.SLOT_UNLOCK_ORDER[i])
	return out


func slot_open(zone: String, idx: int) -> bool:
	return idx in open_slots(zone)


## Which slot-talent level opens this cell (0 if it is open from the start).
func slot_talent_level(idx: int) -> int:
	return Data.SLOT_UNLOCK_ORDER.find(idx) + 1


func item_slots() -> int:
	return Data.BASE_ITEM_SLOTS + talent_level("ceinturon")


func units_free() -> Array:
	var out: Array = []
	for u in units:
		if u["job"] == "":
			out.append(u)
	return out


func units_with_job(job: String) -> Array:
	var out: Array = []
	for u in units:
		if u["job"] == job:
			out.append(u)
	return out


func is_placed(kind: String, id: int) -> bool:
	for zone in formation:
		for c in formation[zone]:
			if c != null and c["kind"] == kind and c["id"] == id:
				return true
	return false


func remove_from_formation(kind: String, id: int) -> void:
	for zone in formation:
		for i in 9:
			var c = formation[zone][i]
			if c != null and c["kind"] == kind and c["id"] == id:
				formation[zone][i] = null


func assign_worker_id(building: String, unit_id: int) -> bool:
	var u := get_unit(unit_id)
	if u.is_empty() or u["job"] != "" or units_with_job(building).size() >= worker_cap(building):
		return false
	remove_from_formation("unit", unit_id)
	u["job"] = building
	changed.emit()
	return true


func unassign_worker_id(unit_id: int) -> void:
	var u := get_unit(unit_id)
	if not u.is_empty():
		u["job"] = ""
		changed.emit()


func assign_worker(building: String) -> bool:
	var cap: int = worker_cap(building)
	if units_with_job(building).size() >= cap:
		return false
	# Prefer peasants that are not on the battlefield, then any free peasant, then anyone free.
	var pick := {}
	for pass_i in 3:
		for u in units:
			if u["job"] != "":
				continue
			if pass_i == 0 and (u["type"] != "paysan" or is_placed("unit", u["id"])):
				continue
			if pass_i == 1 and u["type"] != "paysan":
				continue
			pick = u
			break
		if not pick.is_empty():
			break
	if pick.is_empty():
		return false
	remove_from_formation("unit", pick["id"])
	pick["job"] = building
	changed.emit()
	return true


func unassign_worker(building: String) -> bool:
	var list := units_with_job(building)
	if list.is_empty():
		return false
	list[list.size() - 1]["job"] = ""
	changed.emit()
	return true


func worker_cap(building: String) -> int:
	return Data.WORKER_CAP[building][levels[building] - 1] + talent_level("ouvriers")


func upkeep(building: String) -> int:
	return units_with_job(building).size() * Data.UPKEEP_PER_WORKER[building] * levels[building]


# --- Items / structures ------------------------------------------------------------------
func get_item(id: int) -> Dictionary:
	for it in items:
		if it["id"] == id:
			return it
	return {}


func get_structure(id: int) -> Dictionary:
	for s in structures:
		if s["id"] == id:
			return s
	return {}


func item_owner(id: int) -> Dictionary:
	for u in units:
		if id in u["items"]:
			return u
	return {}


func free_items() -> Array:
	var out: Array = []
	for it in items:
		if it["kind"] == "equip" and item_owner(it["id"]).is_empty():
			out.append(it)
	return out


func has_unique(key: String) -> bool:
	for it in items:
		if it["kind"] == "unique" and it["key"] == key:
			return true
	return false


func equip(unit_id: int, item_id: int) -> bool:
	var u := get_unit(unit_id)
	if u.is_empty() or u["items"].size() >= item_slots() or not item_owner(item_id).is_empty():
		return false
	u["items"].append(item_id)
	changed.emit()
	return true


func unequip(unit_id: int, item_id: int) -> void:
	var u := get_unit(unit_id)
	if not u.is_empty():
		u["items"].erase(item_id)
		changed.emit()


func _add_structure(type: String, tier: int) -> Dictionary:
	var s := {"id": new_id(), "type": type, "tier": tier, "superior": false}
	structures.append(s)
	return s


func structure_name(s: Dictionary) -> String:
	var n: String = Data.STRUCTURES[s["type"]]["name"] + " " + Data.TIER_NAMES[s["tier"] - 1]
	if s["superior"]:
		n += " +"
	return n


func structure_value(s: Dictionary) -> float:
	var d: Dictionary = Data.STRUCTURES[s["type"]]
	var v := 0.0
	for k in ["hp", "atk", "heal"]:
		if d.has(k):
			v = float(d[k][s["tier"] - 1])
	if s["superior"]:
		v *= 1.5
	if talent_level("voie_bastion") > 0:
		v *= 1.5
	return v


# --- Resources --------------------------------------------------------------------------
func can_afford(cost: Dictionary, coin_cost: int = 0) -> bool:
	if coins < coin_cost:
		return false
	for r in cost:
		if res.get(r, 0) < cost[r]:
			return false
	return true


## Adds (or removes) coins and records why, for the HUD ledger.
func log_coins(amount: int, label: String) -> void:
	if amount == 0:
		return
	coins += amount
	ledger.append({"turn": turn, "label": label, "amount": amount})
	if ledger.size() > 500:
		ledger = ledger.slice(ledger.size() - 400)


## {"gains": {label: sum}, "spend": {label: sum}} for one turn.
func ledger_summary(for_turn: int) -> Dictionary:
	var gains := {}
	var spend := {}
	for e in ledger:
		if e["turn"] != for_turn:
			continue
		var bucket: Dictionary = gains if e["amount"] > 0 else spend
		bucket[e["label"]] = bucket.get(e["label"], 0) + e["amount"]
	return {"gains": gains, "spend": spend}


func pay(cost: Dictionary, coin_cost: int = 0, label: String = "Achat") -> void:
	log_coins(-coin_cost, label)
	for r in cost:
		res[r] -= cost[r]


# --- Veins / upgrades ---------------------------------------------------------------------
func vein_list(building: String) -> Array:
	return Data.MINE_VEINS if building == "mine" else Data.SAW_VEINS


func vein_cap(building: String) -> int:
	return Data.VEINS_MAX[levels[building] - 1]


func open_vein(building: String) -> bool:
	var n: int = veins[building]
	if n >= vein_cap(building) or n >= 6:
		return false
	var price: int = Data.VEIN_OPEN_COST[n]
	if coins < price:
		return false
	log_coins(-price, "Nouveau filon (%s)" % building.to_upper())
	veins[building] = n + 1
	changed.emit()
	return true


func upgrade_info(building: String) -> Dictionary:
	var lv: int = levels[building]
	if lv >= Data.MAX_LEVEL:
		return {}
	return Data.UPGRADES[building][lv - 1]


func upgrade_missing(building: String) -> Array:
	var info := upgrade_info(building)
	var miss: Array = []
	if info.is_empty():
		return ["Niveau maximum"]
	for b in info["needs"]:
		if levels[b] < info["needs"][b]:
			miss.append("%s niv. %d" % [b.to_upper(), info["needs"][b]])
	if info["item"] != "" and not has_unique(info["item"]):
		miss.append(Data.UNIQUE_ITEMS[info["item"]]["name"])
	for r in info["res"]:
		if res[r] < info["res"][r]:
			miss.append("%d %s" % [info["res"][r] - res[r], Data.RES_NAMES[r]])
	if coins < info["coins"]:
		miss.append("%d pièces" % (info["coins"] - coins))
	return miss


func upgrade(building: String) -> bool:
	if not upgrade_missing(building).is_empty():
		return false
	var info := upgrade_info(building)
	pay(info["res"], info["coins"], "Amélioration " + building.to_upper())
	if info["item"] != "":
		for it in items:
			if it["kind"] == "unique" and it["key"] == info["item"]:
				items.erase(it)
				break
	levels[building] += 1
	changed.emit()
	return true


# --- Forge ---------------------------------------------------------------------------------
func recipe_cost(kind: String, key: String, tier: int, superior: bool) -> Dictionary:
	var cost := {}
	var coin_cost := 0
	if kind == "unique":
		var u: Dictionary = Data.UNIQUE_ITEMS[key]
		cost = u["res"].duplicate()
		coin_cost = u["coins"]
	else:
		var d: Dictionary = Data.EQUIP[key] if kind == "equip" else Data.STRUCTURES[key]
		var mult := tier + 1
		cost[Data.tier_res("mine", tier)] = d["mine"] * mult
		cost[Data.tier_res("scierie", tier)] = d["saw"] * mult
		if superior:
			for r in cost:
				cost[r] *= 2
			coin_cost = 20 * tier
	var cut := 1.0 - 0.08 * talent_level("forge_eco")
	if kind != "unique" and cut < 1.0:
		for r in cost:
			cost[r] = maxi(1, roundi(cost[r] * cut))
	return {"res": cost, "coins": coin_cost}


func free_queue() -> int:
	for i in queues.size():
		if queue_unlocked[i] and not (queues[i] is Dictionary):
			return i
	return -1


func craft(kind: String, key: String, tier: int, superior: bool) -> String:
	if units_with_job("forge").is_empty():
		return "Il faut au moins 1 unité dans la FORGE."
	if tier > levels["forge"]:
		return "La FORGE doit être niveau %d." % tier
	var q := free_queue()
	if q < 0:
		return "Aucune file de craft libre."
	var c := recipe_cost(kind, key, tier, superior)
	if not can_afford(c["res"], c["coins"]):
		return "Ressources insuffisantes."
	pay(c["res"], c["coins"], "Fabrication à la forge")
	# More forge workers = stronger construction (capped by the forge level).
	var bonus: int = mini(units_with_job("forge").size() - 1, levels["forge"])
	queues[q] = {"kind": kind, "key": key, "tier": tier, "superior": superior, "bonus": bonus}
	changed.emit()
	return ""


func buy_queue(i: int) -> bool:
	if queue_unlocked[i]:
		return false
	if levels["forge"] < Data.QUEUE_FORGE_LEVEL[i] or coins < Data.QUEUE_PRICE[i]:
		return false
	log_coins(-Data.QUEUE_PRICE[i], "File de craft")
	queue_unlocked[i] = true
	changed.emit()
	return true


func job_name(job: Dictionary) -> String:
	if job["kind"] == "unique":
		return Data.UNIQUE_ITEMS[job["key"]]["name"]
	var base: String
	if job["kind"] == "equip":
		base = Data.EQUIP[job["key"]]["name"]
	else:
		base = Data.STRUCTURES[job["key"]]["name"]
	return base + " " + Data.TIER_NAMES[job["tier"] - 1] + (" +" if job["superior"] else "")


func _finish_job(job: Dictionary) -> String:
	if job["kind"] == "unique":
		items.append({"id": new_id(), "kind": "unique", "key": job["key"],
			"name": Data.UNIQUE_ITEMS[job["key"]]["name"], "stats": {}})
	elif job["kind"] == "equip":
		var d: Dictionary = Data.EQUIP[job["key"]]
		var stat: String = d["stat"]
		var stats := {stat: d["values"][job["tier"] - 1] + job["bonus"]}
		if job["superior"]:
			var others: Array = ["atk", "spd", "mag"]
			others.erase(stat)
			stats[others[rng.randi() % 2]] = ceili(stats[stat] / 2.0)
		items.append({"id": new_id(), "kind": "equip", "key": job["key"], "tier": job["tier"],
			"name": job_name(job), "stats": stats})
	else:
		var s := _add_structure(job["key"], job["tier"])
		s["superior"] = job["superior"]
	return job_name(job)


# --- Town hall ------------------------------------------------------------------------
func gacha_cost() -> int:
	var base := Data.GACHA_BASE_COST + Data.GACHA_COST_STEP * gacha_pulls
	return roundi(base * (1.0 - 0.1 * talent_level("taverne_eco")) * (0.85 if talent_level("voie_marchand") > 0 else 1.0))


## mode: "coins" (price rises each time), "free" (free pack) or "pearl".
func gacha_pull(mode: String = "coins") -> Dictionary:
	match mode:
		"free":
			if free_pulls <= 0:
				return {}
			free_pulls -= 1
		"pearl":
			if pearls <= 0:
				return {}
			pearls -= 1
		_:
			var cost := gacha_cost()
			if coins < cost:
				return {}
			log_coins(-cost, "Gacha")
			gacha_pulls += 1
	var total := 0
	for o in Data.GACHA_ODDS:
		total += o[1]
	var roll := rng.randi() % total
	var type: String = Data.GACHA_ODDS[0][0]
	for o in Data.GACHA_ODDS:
		if roll < o[1]:
			type = o[0]
			break
		roll -= o[1]
	var u := add_unit(type)
	changed.emit()
	return u


func talent_level(key: String) -> int:
	return talents.get(key, 0)


func talent_cost(key: String) -> int:
	var node := Data.talent_node(key)
	var mult: float = node.get("cost", 1.0)
	return roundi((5 + 6 * talent_level(key)) * mult)


## A talent can be bought once its parent branch has enough levels ("req", 1 by default),
## and, for a keystone path, if no other path of its group was chosen.
func talent_unlocked(key: String) -> bool:
	return talent_lock_reason(key) == ""


## Why a talent cannot be bought yet ("" if it can).
func talent_lock_reason(key: String) -> String:
	var node := Data.talent_node(key)
	if node.is_empty():
		return "?"
	var rival := talent_rival(key)
	if rival != "":
		return "Tu as déjà choisi « %s » (une seule voie possible)." % Data.talent_node(rival)["name"]
	if node["parent"] == "":
		return ""
	var req: int = node.get("req", 1)
	if talent_level(node["parent"]) < req:
		var par := Data.talent_node(node["parent"])
		return "« %s » niveau %d requis." % [par["name"], req]
	return ""


## The other keystone of the same group that was already bought, if any.
func talent_rival(key: String) -> String:
	var node := Data.talent_node(key)
	var group: String = node.get("group", "")
	if group == "":
		return ""
	for n in Data.TALENT_TREE + Data.TALENT_TREE_ECO:
		if n.get("group", "") == group and n["key"] != key and talent_level(n["key"]) > 0:
			return n["key"]
	return ""


## Souls spent on a talent so far (what a reset gives back).
func talent_spent(key: String) -> int:
	var node := Data.talent_node(key)
	var mult: float = node.get("cost", 1.0)
	var total := 0
	for l in talent_level(key):
		total += roundi((5 + 6 * l) * mult)
	return total


func tree_spent(nodes: Array) -> int:
	var total := 0
	for n in nodes:
		total += talent_spent(n["key"])
	return total


func respec_cost() -> int:
	return 20 + 10 * turn


## Gives back every soul spent in one tree, for a few coins. Units on cells that close again go back to the bench.
func respec(nodes: Array) -> bool:
	var refund := tree_spent(nodes)
	if refund <= 0 or coins < respec_cost():
		return false
	log_coins(-respec_cost(), "Réinitialisation des talents")
	for n in nodes:
		talents.erase(n["key"])
	souls += refund
	for zone in formation:
		for i in 9:
			if formation[zone][i] != null and not slot_open(zone, i):
				formation[zone][i] = null
	for u in units:
		while u["items"].size() > item_slots():
			u["items"].pop_back()
	changed.emit()
	return true


func buy_talent(key: String, max_level: int) -> bool:
	var lv := talent_level(key)
	if lv >= max_level or souls < talent_cost(key) or not talent_unlocked(key):
		return false
	souls -= talent_cost(key)
	talents[key] = lv + 1
	changed.emit()
	return true


func gate_max_hp() -> int:
	return Data.GATE_HP_BASE + Data.GATE_HP_PER_LEVEL * talent_level("porte")


# --- Turn flow --------------------------------------------------------------------------
func current_objective() -> Dictionary:
	var o := Data.objective(objective_index)
	o["target"] = roundi(o["target"] * (1.0 - 0.06 * talent_level("diplomatie")))
	return o


func coin_multiplier() -> float:
	return (1.0 + 0.12 * (turn - 1)) * (1.0 + 0.1 * talent_level("or")) * (1.25 if talent_level("voie_marchand") > 0 else 1.0)


func soul_multiplier() -> float:
	return (1.0 + 0.1 * talent_level("ames")) * (1.35 if talent_level("voie_ames") > 0 else 1.0)


func pearl_chance() -> float:
	return 0.04 + 0.02 * talent_level("perle_luck")


## Waves for the current turn. Each wave: {"element": main element, "enemies": [{type, boss, element}]}.
## Every wave leans on one element (70 %) so the element wheel lets the player plan a counter.
func build_waves() -> Array:
	var n_waves: int = mini(3 + (turn - 1) / 3, 8)
	var unlocked: Array = []
	for e in Data.ENEMY_ORDER:
		if Data.ENEMIES[e]["from_turn"] <= turn:
			unlocked.append(e)
	var specials: Array = []
	for e in Data.SPECIAL_ORDER:
		if Data.ENEMIES[e]["from_turn"] <= turn:
			specials.append(e)
	var elements: Array = Data.ELEMENTS.keys()
	var waves: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(turn * 7919 + objective_index)
	for w in n_waves:
		var main_el: String = elements[r.randi() % elements.size()]
		var count: int = 2 + int(turn * 0.6) + int(w * 1.5)
		var list: Array = []
		for i in count:
			var type: String
			if not specials.is_empty() and w > 0 and r.randf() < 0.24:
				type = specials[r.randi() % specials.size()]
			else:
				# Later waves lean toward the stronger, later enemy types.
				var max_idx: int = mini(unlocked.size() - 1, int(float(w + 1) / n_waves * unlocked.size()))
				type = unlocked[r.randi_range(0, max_idx)]
			var el: String = main_el if r.randf() < 0.7 else elements[r.randi() % elements.size()]
			var entry := {"type": type, "boss": false, "element": el}
			# Only roll when elites exist, so early waves stay exactly as balanced.
			if Data.elite_chance(turn) > 0.0 and r.randf() < Data.elite_chance(turn):
				var affixes: Array = Data.ELITE_AFFIXES.keys()
				entry["elite"] = affixes[r.randi() % affixes.size()]
			list.append(entry)
		waves.append({"element": main_el, "enemies": list})
	if turn == current_objective()["deadline"]:
		var boss: String = Data.BOSS_ORDER[(objective_index - 1) % Data.BOSS_ORDER.size()]
		var last: Dictionary = waves[waves.size() - 1]
		last["enemies"].append({"type": boss, "boss": true, "element": last["element"]})
		last["boss"] = boss
	return waves


## Boss strength grows each time the boss cycle loops.
func boss_mult() -> float:
	return 1.0 + 0.6 * ((objective_index - 1) / Data.BOSS_ORDER.size()) + 0.05 * (turn - 1)


func enemy_hp_mult() -> float:
	return 1.0 + 0.06 * (turn - 1) + 0.011 * (turn - 1) * (turn - 1)


## Called after a won defence. Returns a report for the summary screen.
func end_turn(earned_coins: int, earned_souls: int, earned_pearls: int = 0) -> Dictionary:
	var report := {"coins": earned_coins, "souls": earned_souls, "pearls": earned_pearls, "lines": []}
	log_coins(earned_coins, "Butin du combat")
	last_production = {}
	souls += earned_souls
	pearls += earned_pearls

	# Objective check at the end of its deadline turn.
	var obj := current_objective()
	if turn == obj["deadline"]:
		if coins >= obj["target"]:
			log_coins(-obj["target"], "Tribut royal")
			report["lines"].append("Objectif atteint ! %d pièces versées. Un pack gratuit t'attend à la taverne !" % obj["target"])
			objective_index += 1
			free_pulls += 1
		else:
			is_over = true
			if save_enabled:
				delete_save()
			report["lines"].append("Objectif manqué : %d / %d pièces." % [coins, obj["target"]])
			game_over.emit("Le tribut de %d pièces n'a pas été payé avant la fin du tour %d."
				% [obj["target"], obj["deadline"]])
			changed.emit()
			return report

	# Buildings: pay upkeep, then produce.
	for b in ["mine", "scierie"]:
		var cost := upkeep(b)
		var workers := units_with_job(b).size()
		if workers == 0:
			continue
		if coins < cost:
			report["lines"].append("%s : entretien impayé (%d), pas de production." % [b.to_upper(), cost])
			continue
		log_coins(-cost, "Entretien " + b.to_upper())
		var gained := _produce(b, workers)
		report["lines"].append("%s : -%d pièces d'entretien, %s" % [b.to_upper(), cost, gained])

	var fcost := upkeep("forge")
	var has_jobs := false
	for q in queues:
		if q is Dictionary:
			has_jobs = true
	if has_jobs:
		if units_with_job("forge").is_empty() or coins < fcost:
			report["lines"].append("FORGE : en pause (entretien ou ouvriers manquants).")
		else:
			log_coins(-fcost, "Entretien FORGE")
			var done: Array = []
			for i in queues.size():
				if queues[i] is Dictionary:
					done.append(_finish_job(queues[i]))
					queues[i] = null
			report["lines"].append("FORGE : -%d pièces, terminé : %s" % [fcost, ", ".join(done)])

	_resolve_expeditions(report)
	turn += 1
	Records.note_turn(turn)
	changed.emit()
	save_game()
	return report


## Average resources per turn with the current workers and veins (coins excluded).
func expected_production() -> Dictionary:
	var out := {}
	for b in ["mine", "scierie"]:
		var draws := units_with_job(b).size() * Data.DRAWS_PER_WORKER
		if draws > 0:
			draws += talent_level("prod_" + b)
		var list := vein_list(b)
		var open: int = veins[b]
		for d in draws:
			var drops: Dictionary = list[d % open]["drops"]
			for k in drops:
				if k != "coins":
					out[k] = out.get(k, 0.0) + drops[k] / 100.0
	return out


func _produce(building: String, workers: int) -> String:
	var draws := workers * Data.DRAWS_PER_WORKER + talent_level("prod_" + building)
	var list := vein_list(building)
	var open: int = veins[building]
	var got := {}
	for d in draws:
		var vein: Dictionary = list[d % open]
		var roll := rng.randi() % 100
		for k in vein["drops"]:
			if roll < vein["drops"][k]:
				if k == "coins":
					var amount: int = 2 + levels[building]
					log_coins(amount, "Filons de la " + building.to_upper())
					got["coins"] = got.get("coins", 0) + amount
				else:
					res[k] += 1
					got[k] = got.get(k, 0) + 1
					last_production[k] = last_production.get(k, 0) + 1
				break
			roll -= vein["drops"][k]
	var parts: Array = []
	for k in got:
		parts.append("+%d %s" % [got[k], "pièces" if k == "coins" else Data.RES_NAMES[k]])
	return ", ".join(parts) if not parts.is_empty() else "rien trouvé"


# --- Boss rewards ------------------------------------------------------------------------
## Three different rewards to choose from (the legendary one is rarer).
func roll_boss_rewards() -> Array:
	var pool: Array = []
	for k in Data.BOSS_REWARDS:
		if k == "case" and open_slots("wall").size() >= 9 and open_slots("field").size() >= 9:
			continue
		if Data.BOSS_REWARDS[k].get("rare", false) and rng.randf() > 0.35:
			continue
		pool.append(k)
	pool.shuffle()
	return pool.slice(0, 3)


func reward_amount(key: String) -> int:
	match key:
		"tresor":
			return 80 + 60 * objective_index
		"ames":
			return 40
		"perles":
			return 3
	return 0


## Applies a boss reward; returns a short description of what was gained.
func apply_reward(key: String) -> String:
	var out := ""
	match key:
		"recrue":
			var u := add_unit(["chevalier", "archer", "mage"][rng.randi() % 3])
			u["level"] = 3
			out = "%s niveau 3 recruté !" % unit_name(u)
		"legende":
			var u2 := add_unit(["heros", "sorcier"][rng.randi() % 2])
			u2["level"] = 2
			out = "%s niveau 2 rejoint la ville !" % unit_name(u2)
		"arme":
			var key2: String = ["epee", "bottes", "baton"][rng.randi() % 3]
			_finish_job({"kind": "equip", "key": key2, "tier": 3, "superior": true, "bonus": 1})
			out = "%s fer + ajouté à l'inventaire." % Data.EQUIP[key2]["name"]
		"rempart":
			var st: String = ["tour", "barricade"][rng.randi() % 2]
			var s2 := _add_structure(st, 2)
			s2["superior"] = true
			out = "%s ajoutée." % structure_name(s2)
		"entrainement":
			var n := 0
			for zone in formation:
				for c in formation[zone]:
					if c != null and c["kind"] == "unit":
						var u3 := get_unit(c["id"])
						if not u3.is_empty() and u3.get("level", 1) < Data.UNIT_MAX_LEVEL:
							u3["level"] = u3.get("level", 1) + 1
							n += 1
			out = "%d unité(s) gagnent un niveau." % n
		"tresor":
			log_coins(reward_amount(key), "Trésor du boss")
			out = "+%d pièces." % reward_amount(key)
		"ames":
			souls += reward_amount(key)
			out = "+%d âmes." % reward_amount(key)
		"perles":
			pearls += reward_amount(key)
			out = "+%d perles." % reward_amount(key)
		"case":
			var zone2 := "slots_champ" if open_slots("field").size() <= open_slots("wall").size() else "slots_mur"
			if talent_level(zone2) >= 5:
				zone2 = "slots_mur" if zone2 == "slots_champ" else "slots_champ"
			talents[zone2] = talent_level(zone2) + 1
			out = "Une case de plus sur %s !" % ("le terrain" if zone2 == "slots_champ" else "la muraille")
	changed.emit()
	return out


# --- Expeditions ---------------------------------------------------------------------------
func expedition_power(ids: Array) -> float:
	var p := 0.0
	for id in ids:
		var u := get_unit(id)
		if not u.is_empty():
			p += Data.EXPEDITION_POWER.get(u["type"], 1.0) * (1.0 + 0.35 * (u.get("level", 1) - 1))
	return p


func expedition_chance(key: String, ids: Array) -> float:
	var e := Data.expedition(key)
	if e.is_empty() or ids.is_empty():
		return 0.0
	var danger: float = e["danger"] * (1.0 + 0.08 * (turn - 1))
	return clampf(0.2 + 0.6 * expedition_power(ids) / danger, 0.1, 0.95)


func expedition_running(key: String) -> bool:
	for x in expeditions:
		if x["key"] == key:
			return true
	return false


## Units that can leave: no job and not placed at the gate.
func expedition_candidates() -> Array:
	return units.filter(func(u): return u["job"] == "" and not is_placed("unit", u["id"]))


func send_expedition(key: String, ids: Array) -> String:
	var e := Data.expedition(key)
	if e.is_empty():
		return "?"
	if expedition_running(key):
		return "Une expédition est déjà en route vers ce lieu."
	if ids.size() < e["min"] or ids.size() > e["max"]:
		return "Il faut entre %d et %d unités." % [e["min"], e["max"]]
	for id in ids:
		var u := get_unit(id)
		if u.is_empty() or u["job"] != "":
			return "Une unité n'est pas disponible."
	var chance := expedition_chance(key, ids)
	for id in ids:
		remove_from_formation("unit", id)
		get_unit(id)["job"] = "expedition"
	expeditions.append({"key": key, "units": ids.duplicate(), "left": e["turns"], "chance": chance})
	changed.emit()
	return ""


func _resolve_expeditions(report: Dictionary) -> void:
	var still: Array = []
	for x in expeditions:
		x["left"] -= 1
		if x["left"] > 0:
			still.append(x)
			continue
		var e := Data.expedition(x["key"])
		var ok: bool = rng.randf() < float(x["chance"])
		var lost: Array = []
		var gains: Array = []
		for id in x["units"]:
			var u := get_unit(id)
			if u.is_empty():
				continue
			u["job"] = ""
			if not ok and rng.randf() < e["loss"]:
				lost.append(unit_name(u))
				lose_unit(id)
			elif ok:
				give_xp(u, roundi(3 * e["turns"] * xp_mult()))
		if ok:
			var scale := 1.0 + 0.1 * (turn - 1)
			for k in e["rewards"]:
				var rr: Array = e["rewards"][k]
				var n := roundi(rng.randi_range(rr[0], rr[1]) * (scale if k in ["coins", "souls"] else 1.0))
				match k:
					"coins":
						log_coins(n, "Expédition")
						gains.append("+%d pièces" % n)
					"souls":
						souls += n
						gains.append("+%d âmes" % n)
					"pearls":
						pearls += n
						gains.append("+%d perle(s)" % n)
					"item":
						var key2: String = ["epee", "bottes", "baton"][rng.randi() % 3]
						gains.append(_finish_job({"kind": "equip", "key": key2, "tier": 2, "superior": rng.randf() < 0.5, "bonus": 0}))
					_:
						res[k] = res.get(k, 0) + n
						gains.append("+%d %s" % [n, Data.RES_NAMES[k]])
			report["lines"].append("EXPÉDITION %s : réussite ! %s" % [e["name"], ", ".join(gains)])
		else:
			report["lines"].append("EXPÉDITION %s : échec%s" % [e["name"],
				(" - perdus : " + ", ".join(lost)) if not lost.is_empty() else ", tout le monde est rentré."])
		report.get_or_add("expeditions", []).append({"key": x["key"], "ok": ok, "gains": gains, "lost": lost})
	expeditions = still


func lose(reason: String) -> void:
	is_over = true
	if save_enabled:
		delete_save()
	game_over.emit(reason)
