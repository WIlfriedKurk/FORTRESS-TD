extends Node
## Autoload "GS": the whole run's state plus the rules that change it.

signal changed
signal game_over(reason: String)
signal achievement(key: String)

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
# The tower: next floor to climb, best floor reached, turn of the last assault, its own formation.
var tower_floor := 1
var tower_best := 0
var tower_tried_turn := 0
var tower_formation := {"wall": [], "field": []}
var relics: Array = []           # keys of Data.TOWER_RELICS won in the tower
var difficulty := "normal"        # key of Data.DIFFICULTIES
var teams: Array = []             # saved teams: {name, ids: [unit ids], layout: {id: [zone, idx]}}
var achievements: Array = []      # keys of Data.ACHIEVEMENTS unlocked in this game
var stats := {}                   # run statistics for the end-of-game summary
var _gate_formation := {}
var tower_active := false
var expeditions: Array = []      # {key, units: [ids], left, chance}

var _next_id := 1
var save_enabled := false        # only the real game (not the tests) writes the save file

var save_path := "user://savegame.dat"   # tests point this elsewhere
const SAVE_VERSION := 1
## Everything that makes up a run, saved as-is.
const SAVED := ["turn", "coins", "souls", "objective_index", "gacha_pulls", "free_pulls", "pearls", "ledger",
	"last_production", "res", "levels", "veins", "units", "items", "structures", "queues", "queue_unlocked",
	"talents", "formation", "expeditions", "_next_id", "tower_floor", "tower_best", "tower_tried_turn", "tower_formation", "relics", "difficulty", "teams", "achievements", "stats"]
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
	tower_formation = {"wall": [], "field": []}
	for i in 9:
		formation["wall"].append(null)
		formation["field"].append(null)
		tower_formation["wall"].append(null)
		tower_formation["field"].append(null)
	tower_floor = 1
	tower_best = 0
	tower_tried_turn = 0
	tower_active = false
	relics = []
	difficulty = "normal"
	teams = []
	achievements = []
	stats = {"kills": 0, "bosses": 0, "recruited": 0, "lost": 0, "merges": 0, "crafted": 0, "flawless": false, "best": {}}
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
	if tower_active:
		# The tower screen swaps the formations; always save each one in its own slot.
		data["formation"] = _gate_formation
		data["tower_formation"] = formation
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
		"items": [], "job": "", "level": 1, "xp": 0, "stars": 1,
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
	stat_add("lost")
	changed.emit()


## The unit's own name if the player gave one, else its type.
func unit_name(u: Dictionary) -> String:
	var n: String = u.get("name", "")
	return n if n != "" else Data.UNIT_TYPES[u["type"]]["name"]


func type_name(u: Dictionary) -> String:
	return Data.UNIT_TYPES[u["type"]]["name"]


## Empty name = back to the type name. 16 characters max.
func rename_unit(u: Dictionary, new_name: String) -> void:
	var n := new_name.strip_edges().left(16)
	if n == "" or n == type_name(u):
		u.erase("name")
	else:
		u["name"] = n
	changed.emit()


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
	var star := 1.0 + Data.STAR_BONUS * (unit_stars(u) - 1)
	if has_relic("gelee"):
		s["hp"] *= 1.1
	s["hp"] *= (1.0 + Data.LEVEL_HP * (lv - 1)) * (1.0 + 0.10 * tl) * (0.85 if rage else 1.0) * star
	s["dmg_mult"] = (1.0 + Data.LEVEL_DMG * (lv - 1)) * (1.0 + 0.10 * tl) * (1.25 if rage else 1.0) * star
	if has_relic("ecaille"):
		s["dmg_mult"] *= 1.2
	s["level"] = lv
	s["stars"] = unit_stars(u)
	return s


# --- Fusion (stars) ---------------------------------------------------------------------
func unit_stars(u: Dictionary) -> int:
	return u.get("stars", 1)


## Units that can go into a fusion of `type` at `stars` (not the ones away on an expedition).
func merge_candidates(type: String, stars: int) -> Array:
	return units.filter(func(u): return u["type"] == type and unit_stars(u) == stars and not (u["job"] in ["expedition", "tour"]))


func can_merge(type: String, stars: int) -> bool:
	return stars < Data.MAX_STARS and merge_candidates(type, stars).size() >= Data.MERGE_COUNT


## Every fusion that is possible right now: [{type, stars, count}].
func merges_available() -> Array:
	var out: Array = []
	for t in Data.UNIT_TYPES:
		for st in range(1, Data.MAX_STARS):
			var n := merge_candidates(t, st).size()
			if n >= Data.MERGE_COUNT:
				out.append({"type": t, "stars": st, "count": n})
	return out


## Merges three units into the one kept (by default the highest level, placed ones first).
## It gains a star and the best level of the three; the two others leave (their items go back
## to the inventory). Returns the merged unit, or {} if not possible.
func merge_units(type: String, stars: int, keep_id: int = -1) -> Dictionary:
	if not can_merge(type, stars):
		return {}
	var c := merge_candidates(type, stars)
	c.sort_custom(func(a, b):
		var pa := 1 if is_placed("unit", a["id"]) else 0
		var pb := 1 if is_placed("unit", b["id"]) else 0
		if unit_level(a) != unit_level(b):
			return unit_level(a) > unit_level(b)
		return pa > pb)
	var keep: Dictionary = c[0]
	for u in c:
		if u["id"] == keep_id:
			keep = u
	var others: Array = c.filter(func(u): return u["id"] != keep["id"])
	# Used up first: idle units before workers, then the weakest.
	others.sort_custom(func(a, b):
		if (a["job"] == "") != (b["job"] == ""):
			return a["job"] == ""
		return unit_level(a) < unit_level(b))
	var best: int = unit_level(keep)
	for i in Data.MERGE_COUNT - 1:
		var o: Dictionary = others[i]
		best = maxi(best, unit_level(o))
		remove_from_formation("unit", o["id"])
		o["items"] = []
		units.erase(o)
	if best > unit_level(keep):
		keep["level"] = best
		keep["xp"] = 0
	keep["stars"] = stars + 1
	stat_add("merges")
	check_achievements()
	changed.emit()
	return keep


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


# --- Auto formation ----------------------------------------------------------------------
const FRONT_FIRST := [7, 6, 8, 4, 3, 5, 1, 0, 2]
const BACK_FIRST := [1, 0, 2, 4, 3, 5, 7, 6, 8]


## Rough strength of a unit, to place the best ones first.
func unit_power(u: Dictionary) -> float:
	var st := unit_stats(u)
	return (st["atk"] + st["mag"] + st["spd"]) * st["dmg_mult"] + st["hp"] * 0.1


func _first_free(zone: String, order: Array) -> int:
	for i in order:
		if slot_open(zone, i) and formation[zone][i] == null:
			return i
	return -1


## Fills empty open cells: ranged units on the wall, melee in front on the field, then
## turrets on the wall, barricades in front and healers behind. Returns how many were placed.
func auto_place() -> int:
	var placed := 0
	var free: Array = units_free().filter(func(u): return not is_placed("unit", u["id"]))
	free.sort_custom(func(a, b): return unit_power(a) > unit_power(b))
	for u in free:
		var ranged: bool = Data.UNIT_TYPES[u["type"]]["ranged"]
		var zone := "wall" if ranged else "field"
		var i := _first_free(zone, FRONT_FIRST)
		if i < 0 and ranged:
			zone = "field"
			i = _first_free(zone, BACK_FIRST)
		if i >= 0:
			formation[zone][i] = {"kind": "unit", "id": u["id"]}
			placed += 1
	for st in structures:
		if is_placed("structure", st["id"]):
			continue
		var z: String = Data.STRUCTURES[st["type"]]["zone"]
		var zone2 := "wall" if z == "wall" else "field"
		var j := _first_free(zone2, BACK_FIRST if st["type"] == "soin" else FRONT_FIRST)
		if j < 0 and z == "any":
			zone2 = "wall"
			j = _first_free(zone2, BACK_FIRST)
		if j >= 0:
			formation[zone2][j] = {"kind": "structure", "id": st["id"]}
			placed += 1
	if placed > 0:
		changed.emit()
	return placed


# --- Saved teams -------------------------------------------------------------------------
const MAX_TEAMS := 6


## Members of a team that still exist (dead units drop out).
func team_members(team: Dictionary) -> Array:
	var out: Array = []
	for id in team.get("ids", []):
		var u := get_unit(id)
		if not u.is_empty():
			out.append(u)
	return out


## [free to fight now, total]
func team_ready(team: Dictionary) -> Array:
	var m := team_members(team)
	return [m.filter(func(u): return u["job"] == "").size(), m.size()]


func new_team(name: String = "") -> Dictionary:
	if teams.size() >= MAX_TEAMS:
		return {}
	var t := {"name": name if name != "" else "Équipe %d" % (teams.size() + 1), "ids": [], "layout": {}}
	teams.append(t)
	changed.emit()
	return t


func toggle_team_member(team: Dictionary, id: int) -> void:
	if id in team["ids"]:
		team["ids"].erase(id)
		team["layout"].erase(id)
	else:
		team["ids"].append(id)
	changed.emit()


## The units on the grid right now become a team, with their exact cells.
func team_from_formation(name: String) -> Dictionary:
	var t := new_team(name)
	if t.is_empty():
		return t
	for zone in formation:
		for i in formation[zone].size():
			var c = formation[zone][i]
			if c != null and c["kind"] == "unit":
				t["ids"].append(c["id"])
				t["layout"][c["id"]] = [zone, i]
	changed.emit()
	return t


## Puts a team on the grid: the units already there leave (structures stay); each free member goes back
## to its saved cell, the others are placed automatically. Returns [placed, unavailable].
func apply_team(team: Dictionary) -> Array:
	for zone in formation:
		for i in formation[zone].size():
			var c = formation[zone][i]
			if c != null and c["kind"] == "unit":
				formation[zone][i] = null
	var placed := 0
	var missing := 0
	var later: Array = []
	for u in team_members(team):
		if u["job"] != "":
			missing += 1
			continue
		var cell: Array = team["layout"].get(u["id"], [])
		if cell.size() == 2 and slot_open(cell[0], cell[1]) and formation[cell[0]][cell[1]] == null:
			formation[cell[0]][cell[1]] = {"kind": "unit", "id": u["id"]}
			placed += 1
		else:
			later.append(u)
	later.sort_custom(func(a, b): return unit_power(a) > unit_power(b))
	for u in later:
		var ranged: bool = Data.UNIT_TYPES[u["type"]]["ranged"]
		var zone := "wall" if ranged else "field"
		var i := _first_free(zone, FRONT_FIRST)
		if i < 0 and ranged:
			zone = "field"
			i = _first_free(zone, BACK_FIRST)
		if i >= 0:
			formation[zone][i] = {"kind": "unit", "id": u["id"]}
			placed += 1
	changed.emit()
	return [placed, missing]


func clear_formation() -> void:
	for zone in formation:
		for i in formation[zone].size():
			formation[zone][i] = null
	changed.emit()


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
	if has_relic("cristal"):
		v *= 1.3
	# Structures follow the forge: +15 % per forge level above 1.
	v *= 1.0 + 0.15 * (levels.get("forge", 1) - 1)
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
		return "Tous les fours sont occupés."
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
	log_coins(-Data.QUEUE_PRICE[i], "Nouveau four")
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
	stat_add("crafted")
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
			log_coins(-cost, "Invocation")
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
	stat_add("recruited")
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


# --- Run statistics and achievements -----------------------------------------------------
func stat_add(key: String, n: int = 1) -> void:
	stats[key] = stats.get(key, 0) + n


## Remembers the unit with the most kills of the game.
func note_unit_kills(u: Dictionary, n: int) -> void:
	if u.is_empty() or n <= 0:
		return
	u["kills_total"] = u.get("kills_total", 0) + n
	var best: Dictionary = stats.get("best", {})
	if u["kills_total"] > best.get("kills", 0):
		stats["best"] = {"name": unit_name(u), "type": u["type"], "element": u["element"], "kills": u["kills_total"],
			"level": unit_level(u)}


func _achieved(key: String) -> bool:
	match key:
		"premier_boss": return stats.get("bosses", 0) >= 1
		"tour_10": return turn >= 10
		"tour_20": return turn >= 20
		"tribut_3": return objective_index >= 4
		"armee": return units.size() >= 20
		"fusion": return stats.get("merges", 0) >= 1
		"etoiles": return units.any(func(u): return unit_stars(u) >= 3)
		"niveau_max": return units.any(func(u): return unit_level(u) >= Data.UNIT_MAX_LEVEL)
		"forgeron": return stats.get("crafted", 0) >= 10
		"sans_perte": return stats.get("flawless", false)
		"ville_max": return levels["mine"] >= 3 and levels["scierie"] >= 3 and levels["forge"] >= 3
		"talents": return tree_complete(Data.TALENT_TREE) or tree_complete(Data.TALENT_TREE_ECO)
		"tour_5": return tower_best >= 5
		"relique": return not relics.is_empty()
		"tour_15": return tower_best >= 15
		"dragon": return tower_best >= Data.TOWER_FLOORS
	return false


## Unlocks (and pays) every achievement newly reached. Returns the keys unlocked now.
func check_achievements() -> Array:
	var got: Array = []
	for a in Data.ACHIEVEMENTS:
		if a["key"] in achievements or not _achieved(a["key"]):
			continue
		achievements.append(a["key"])
		var rw: Dictionary = a["reward"]
		pearls += rw.get("pearls", 0)
		souls += rw.get("souls", 0)
		if rw.get("coins", 0) > 0:
			log_coins(rw["coins"], "Succès : " + a["name"])
		got.append(a["key"])
		achievement.emit(a["key"])
	return got


static func achievement_def(key: String) -> Dictionary:
	for a in Data.ACHIEVEMENTS:
		if a["key"] == key:
			return a
	return {}


static func reward_text(rw: Dictionary) -> String:
	var parts: Array = []
	if rw.get("pearls", 0) > 0:
		parts.append("+%d perle%s" % [rw["pearls"], "s" if rw["pearls"] > 1 else ""])
	if rw.get("souls", 0) > 0:
		parts.append("+%d âmes" % rw["souls"])
	if rw.get("coins", 0) > 0:
		parts.append("+%d pièces" % rw["coins"])
	return ", ".join(parts)


## Every talent of the tree at its maximum (the sealed "voie" does not count).
func tree_complete(tree: Array) -> bool:
	for n in tree:
		if talent_rival(n["key"]) != "":
			continue
		if talent_level(n["key"]) < int(n["max"]):
			return false
	return true


const OFFERING_SOULS := 40


## Once a tree is complete, spare souls can be offered: 40 souls -> 1 pearl.
func soul_offering() -> bool:
	if souls < OFFERING_SOULS:
		return false
	souls -= OFFERING_SOULS
	pearls += 1
	changed.emit()
	return true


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
	return Data.GATE_HP_BASE + Data.GATE_HP_PER_LEVEL * talent_level("porte") + (100 if has_relic("coeur") else 0) 		+ int(diff().get("gate", 0))


# --- Turn flow --------------------------------------------------------------------------
func current_objective() -> Dictionary:
	var o := Data.objective(objective_index)
	o["target"] = roundi(o["target"] * (1.0 - 0.06 * talent_level("diplomatie")))
	return o


func coin_multiplier() -> float:
	return (1.0 + 0.12 * (turn - 1)) * (1.0 + 0.1 * talent_level("or")) * (1.25 if talent_level("voie_marchand") > 0 else 1.0)


func soul_multiplier() -> float:
	return (1.0 + 0.05 * talent_level("ames")) * (1.35 if talent_level("voie_ames") > 0 else 1.0)


func pearl_chance() -> float:
	return 0.04 + 0.01 * talent_level("perle_luck")


## Waves for the current turn. Each wave: {"element": main element, "enemies": [{type, boss, element}]}.
## Every wave leans on one element (70 %) so the element wheel lets the player plan a counter.
## The defence of this turn, fixed for the turn (same seed) so the forecast is exactly what comes.
## Each wave belongs to one faction (greenskins, or the undead from turn 9), has a role
## (scouts, assault, final assault) and may carry one event.
func build_waves() -> Array:
	var n_waves: int = mini(3 + (turn - 1) / 3, 8)
	var pools := {"green": {"basic": [], "special": []}, "undead": {"basic": [], "special": []}}
	for e in Data.ENEMY_ORDER:
		if Data.ENEMIES[e]["from_turn"] <= turn:
			pools[Data.ENEMIES[e].get("faction", "green")]["basic"].append(e)
	for e in Data.SPECIAL_ORDER:
		if Data.ENEMIES[e]["from_turn"] <= turn:
			pools[Data.ENEMIES[e].get("faction", "green")]["special"].append(e)
	var undead_share := 0.0
	if not pools["undead"]["basic"].is_empty():
		undead_share = clampf(0.35 + 0.08 * (turn - 9), 0.35, 0.75)
	var elements: Array = Data.ELEMENTS.keys()
	var waves: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(turn * 7919 + objective_index)
	var events_left := 2
	for w in n_waves:
		var main_el: String = elements[r.randi() % elements.size()]
		var faction := "green"
		if undead_share > 0.0 and r.randf() < undead_share:
			faction = "undead"
		var basics: Array = pools[faction]["basic"]
		var specials: Array = pools[faction]["special"]
		var count: int = 2 + int(turn * 0.6) + int(w * 1.5)
		var list: Array = []
		for i in count:
			var type: String
			if not specials.is_empty() and w > 0 and r.randf() < 0.24:
				type = specials[r.randi() % specials.size()]
			else:
				# Later waves lean toward the stronger, later enemy types.
				var max_idx: int = mini(basics.size() - 1, int(float(w + 1) / n_waves * basics.size()))
				type = basics[r.randi_range(0, max_idx)]
			var el: String = main_el if r.randf() < 0.7 else elements[r.randi() % elements.size()]
			var entry := {"type": type, "boss": false, "element": el}
			# Only roll when elites exist, so early waves stay exactly as balanced.
			if Data.elite_chance(turn) > 0.0 and r.randf() < maxf(0.0, Data.elite_chance(turn) + diff()["elite"]):
				var affixes: Array = Data.ELITE_AFFIXES.keys()
				entry["elite"] = affixes[r.randi() % affixes.size()]
			list.append(entry)
		var role := "Éclaireurs" if w == 0 else ("Assaut final" if w == n_waves - 1 else "Assaut")
		var wave := {"element": main_el, "enemies": list, "faction": faction, "role": role, "event": ""}
		if w > 0 and events_left > 0 and Data.event_chance(turn) > 0.0 and r.randf() < Data.event_chance(turn):
			var pool: Array = []
			for k in Data.WAVE_EVENTS:
				var need: String = Data.WAVE_EVENTS[k].get("needs", "")
				if need == "" or need == faction:
					pool.append(k)
			wave["event"] = pool[r.randi() % pool.size()]
			events_left -= 1
		waves.append(wave)
	if turn == current_objective()["deadline"]:
		var boss: String = Data.BOSS_ORDER[(objective_index - 1) % Data.BOSS_ORDER.size()]
		var last: Dictionary = waves[waves.size() - 1]
		# The boss comes with a smaller escort.
		for i in 3:
			if last["enemies"].size() > 3:
				last["enemies"].pop_back()
		last["enemies"].append({"type": boss, "boss": true, "element": last["element"]})
		last["boss"] = boss
		last["role"] = "Boss"
	return waves


## Total HP a wave brings (shields, skeletons that get up again and elites included).
func wave_hp(wave: Dictionary) -> float:
	var total := 0.0
	for x in wave["enemies"]:
		var t := Data.enemy_def(x["type"])
		var m: float = wave.get("boss_mult", boss_mult()) if x["boss"] else wave.get("hp_mult", enemy_hp_mult())
		if t.get("special", "") == "split":
			m *= 1.35
		var hp: float = (t["hp"] + t.get("shield", 0)) * m
		if t.get("special", "") == "reassemble":
			hp *= 1.5
		var el: String = x.get("elite", "")
		if el != "":
			hp *= Data.ELITE_HP * (2.0 if el == "colosse" else 1.0) * (1.5 if el == "protege" else 1.0)
		total += hp
	if wave.get("event", "") == "renforts":
		total *= 1.0 + 4.0 / maxf(1.0, wave["enemies"].size())
	return total


# --- The tower -------------------------------------------------------------------------------
## The tower screen uses its own formation: swap it in while the tower is open.
func use_tower_formation(on: bool) -> void:
	if on == tower_active:
		return
	if on:
		_gate_formation = formation
		formation = tower_formation
	else:
		tower_formation = formation
		formation = _gate_formation
		_gate_formation = {}
	tower_active = on


func tower_done() -> bool:
	return tower_floor > Data.TOWER_FLOORS


## "" if an assault is possible this turn, otherwise why not.
func tower_block_reason() -> String:
	if tower_done():
		return "La tour est conquise !"
	if tower_tried_turn == turn:
		return "Un seul assaut par tour : reviens au prochain tour."
	return ""


func has_relic(key: String) -> bool:
	return key in relics


func tower_banner_hp() -> float:
	return 100.0 + 8.0 * tower_floor


## The enemies of a floor, fixed for that floor. Slimes first, lizardmen from floor 3, golems from 7.
func tower_waves(f: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(f * 131 + 7)
	var pool: Array = ["slime"]
	if f >= 3:
		pool.append("homme_lezard")
	if f >= 7:
		pool.append("golem")
	var n_waves := mini(3 + (f - 1) / 3, 8)
	var elements: Array = Data.ELEMENTS.keys()
	var waves: Array = []
	for w in n_waves:
		var el: String = elements[r.randi() % elements.size()]
		var count := 4 + int(f * 0.7) + w * 2
		var list: Array = []
		for i in count:
			var max_idx: int = mini(pool.size() - 1, int(float(w + 1) / n_waves * pool.size()))
			var type: String = pool[r.randi_range(0, max_idx)]
			list.append({"type": type, "boss": false, "element": el if r.randf() < 0.7 else elements[r.randi() % elements.size()]})
		var wave := {"element": el, "enemies": list, "faction": "tower", "event": "",
			"role": "Éclaireurs" if w == 0 else ("Garde de l'étage" if w == n_waves - 1 else "Assaut"),
			"hp_mult": Data.tower_hp_mult(f) * diff()["hp"], "boss_mult": Data.tower_boss_mult(f) * diff()["hp"],
			"atk_mult": Data.tower_atk_mult(f) * diff()["atk"]}
		if w > 0 and f >= 4 and r.randf() < 0.3:
			var evs: Array = Data.WAVE_EVENTS.keys().filter(func(k): return Data.WAVE_EVENTS[k].get("needs", "") == "")
			wave["event"] = evs[r.randi() % evs.size()]
		waves.append(wave)
	if Data.TOWER_BOSSES.has(f):
		var boss: String = Data.TOWER_BOSSES[f]
		var last: Dictionary = waves[waves.size() - 1]
		for i in 3:
			if last["enemies"].size() > 3:
				last["enemies"].pop_back()
		last["enemies"].append({"type": boss, "boss": true, "element": last["element"]})
		last["boss"] = boss
		last["role"] = "Boss"
	return waves


## What a floor gives when it is cleared: gold, souls, a chest of resources matching its height,
## pearls every other floor, equipment every 3rd floor, and a relic + a big haul on boss floors.
func tower_reward(f: int) -> Dictionary:
	var low := 0 if f < 10 else (1 if f < 20 else 2)
	var res := {}
	res[Data.MINE_TIERS[low]] = 4 + f / 3
	res[Data.SAW_TIERS[low]] = 4 + f / 3
	if low < 2:
		res[Data.MINE_TIERS[low + 1]] = 1 + f / 6
		res[Data.SAW_TIERS[low + 1]] = 1 + f / 6
	var rw := {"coins": 30 + 15 * f, "souls": 8 + 4 * f, "pearls": 1 if f % 2 == 0 else 0, "res": res}
	if f % 3 == 0:
		rw["item_tier"] = clampi(1 + f / 10, 1, 3)
	if Data.TOWER_BOSSES.has(f):
		rw["pearls"] = 3 + f / 5
		rw["souls"] += 25 + 8 * f
		rw["coins"] += 50 * (f / 5)
		rw["item_tier"] = clampi(1 + f / 10, 1, 3)
		rw["relic"] = Data.TOWER_RELICS[f]["key"]
	if f == Data.TOWER_FLOORS:
		rw["legend"] = true
	return rw


## The reward as short lines for the tower screen (before the assault).
func tower_reward_lines(f: int) -> Array:
	var rw := tower_reward(f)
	var out: Array = ["%d pièces, %d âmes%s" % [rw["coins"], rw["souls"], (", %d perle(s)" % rw["pearls"]) if rw["pearls"] > 0 else ""]]
	var parts: Array = []
	for r in rw["res"]:
		parts.append("%d %s" % [rw["res"][r], Data.RES_NAMES[r]])
	out.append("Coffre : " + ", ".join(parts))
	if rw.has("item_tier"):
		out.append("Un équipement %s supérieur" % Data.TIER_NAMES[rw["item_tier"] - 1])
	if rw.has("relic"):
		var rl := Data.relic(rw["relic"])
		out.append("RELIQUE : %s (%s)" % [rl["name"], rl["desc"]])
	if rw.has("legend"):
		out.append("Une légende rejoint ta ville")
	return out


## End of an assault. ids = units that went up, ko = those knocked out. Returns {won, lines}.
func tower_finish(won: bool, ids: Array, ko: Array) -> Dictionary:
	var lines: Array = []
	var f := tower_floor
	for id in ids:
		var u := get_unit(id)
		if u.is_empty():
			continue
		u["job"] = "tour"
		u["rest"] = Data.TOWER_WOUND if id in ko else Data.TOWER_REST
		# Off both grids: a resting unit cannot be placed anywhere.
		for f2 in [formation, _gate_formation, tower_formation]:
			for zone in f2:
				for i in f2[zone].size():
					var c = f2[zone][i]
					if c != null and c["kind"] == "unit" and c["id"] == id:
						f2[zone][i] = null
	if won:
		var rw := tower_reward(f)
		log_coins(rw["coins"], "Tour : étage %d" % f)
		souls += rw["souls"]
		pearls += rw["pearls"]
		lines.append("+%d pièces, +%d âmes%s" % [rw["coins"], rw["souls"], (", +%d perle(s)" % rw["pearls"]) if rw["pearls"] > 0 else ""])
		var parts: Array = []
		for r in rw["res"]:
			res[r] += rw["res"][r]
			parts.append("+%d %s" % [rw["res"][r], Data.RES_NAMES[r]])
		lines.append("Coffre de l'étage : " + ", ".join(parts))
		if rw.has("relic") and not has_relic(rw["relic"]):
			relics.append(rw["relic"])
			var rl := Data.relic(rw["relic"])
			lines.append("RELIQUE obtenue : %s - %s" % [rl["name"], rl["desc"]])
		if rw.has("item_tier"):
			var keys: Array = Data.EQUIP.keys()
			var key: String = keys[rng.randi() % keys.size()]
			_finish_job({"kind": "equip", "key": key, "tier": rw["item_tier"], "superior": true, "bonus": 1})
			lines.append("Trésor du boss : %s %s supérieure, à l'inventaire" % [Data.EQUIP[key]["name"], Data.TIER_NAMES[rw["item_tier"] - 1]])
		if rw.has("legend"):
			var lu := add_unit("heros" if rng.randf() < 0.5 else "sorcier")
			lu["level"] = 6
			lu["stars"] = 2
			lines.append("Une légende te rejoint : %s niveau 6, 2 étoiles !" % unit_name(lu))
		tower_best = maxi(tower_best, f)
		tower_floor = f + 1
		check_achievements()
	lines.append("Tes %d unité(s) se reposent pendant tout le prochain tour : de retour au tour %d%s." % [ids.size(),
		turn + Data.TOWER_REST, (" (les blessées au tour %d)" % (turn + Data.TOWER_WOUND)) if not ko.is_empty() else ""])
	changed.emit()
	return {"won": won, "floor": f, "lines": lines}


## Boss strength grows each time the boss cycle loops.
func diff() -> Dictionary:
	return Data.DIFFICULTIES.get(difficulty, Data.DIFFICULTIES["normal"])


func boss_mult() -> float:
	return (1.0 + 0.6 * ((objective_index - 1) / Data.BOSS_ORDER.size()) + 0.05 * (turn - 1)) * diff()["hp"]


func enemy_hp_mult() -> float:
	# After turn 12 an extra cubic term keeps the late game dangerous for a big, fused, equipped army.
	var t := float(turn - 1)
	var late := maxf(0.0, float(turn - 12))
	return (1.0 + 0.06 * t + 0.011 * t * t + 0.002 * late * late * late) * diff()["hp"]


func enemy_atk_mult() -> float:
	return (1.0 + 0.08 * (turn - 1)) * diff()["atk"]


## Called after a won defence. Returns a report for the summary screen.
func end_turn(earned_coins: int, earned_souls: int, earned_pearls: int = 0) -> Dictionary:
	var report := {"coins": earned_coins, "souls": earned_souls, "pearls": earned_pearls, "lines": []}
	log_coins(earned_coins, "Butin du combat")
	last_production = {}
	souls += earned_souls
	pearls += earned_pearls
	# Units back from the tower after their rest.
	var back := 0
	for u in units:
		if u["job"] == "tour":
			u["rest"] = u.get("rest", 1) - 1
			if u["rest"] <= 0:
				u["job"] = ""
				u.erase("rest")
				back += 1
	if back > 0:
		report["lines"].append("%d unité(s) reviennent de la tour, reposées." % back)
	if has_relic("couronne"):
		pearls += 1
		report["lines"].append("Couronne gluante : +1 perle.")

	# Objective check at the end of its deadline turn.
	var obj := current_objective()
	if turn == obj["deadline"]:
		if coins >= obj["target"]:
			log_coins(-obj["target"], "Tribut royal")
			report["lines"].append("Objectif atteint ! %d pièces versées. Une invocation offerte t'attend à l'hôtel de ville !" % obj["target"])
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
	for k in check_achievements():
		var a := achievement_def(k)
		report["lines"].append("SUCCÈS : %s (%s)" % [a["name"], reward_text(a["reward"])])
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
			p += Data.EXPEDITION_POWER.get(u["type"], 1.0) * (1.0 + 0.35 * (u.get("level", 1) - 1)) 				* (1.0 + Data.STAR_BONUS * (unit_stars(u) - 1))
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
