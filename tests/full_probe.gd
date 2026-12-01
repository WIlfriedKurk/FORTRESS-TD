extends SceneTree
## Balance: a bot that plays like a good player and uses everything (workers, veins, upgrades, forge,
## equipment, structures, invocations, fusion, both talent trees, the tower, boss rewards).
## godot --headless --path . --script res://tests/full_probe.gd -- [difficulty] [runs] [max_turns]

var gs: Node
var main: Control
const COMBAT_PRIORITY := ["slots_champ", "slots_mur", "porte", "for_chevalier", "for_archer", "for_mage", "for_heros", "epines",
	"veterans", "voie_bastion", "dernier", "riposte", "volee", "affinite", "surcharge", "precision", "ceinturon", "voie_rage"]
const ECO_PRIORITY := ["or", "prod_mine", "prod_scierie", "taverne_eco", "diplomatie", "ouvriers", "forge_eco", "voie_marchand",
	"ames", "perle_luck", "voie_ames"]


func _initialize() -> void:
	_run.call_deferred()


func _reserve() -> float:
	var obj: Dictionary = gs.current_objective()
	var left: int = obj["deadline"] - gs.turn
	return obj["target"] * (1.0 if left <= 0 else (0.8 if left <= 1 else (0.55 if left <= 2 else 0.3)))


func _spare() -> int:
	return int(gs.coins - _reserve())


func _talents() -> void:
	var bought := true
	var guard := 0
	while bought and guard < 60:
		bought = false
		guard += 1
		# Alternate trees: combat first, economy when combat is out of reach.
		for k in COMBAT_PRIORITY + ECO_PRIORITY:
			var n := Data.talent_node(k)
			if gs.buy_talent(k, n["max"]):
				bought = true
				break


func _town() -> void:
	# Workers: miners and lumberjacks first, then a smith; keep fighters out of it.
	for b in ["forge", "mine", "scierie", "mine", "scierie", "forge", "mine", "scierie"]:
		if gs.units_with_job(b).size() < gs.worker_cap(b):
			var free_peasants: Array = gs.units.filter(func(u): return u["job"] == "" and u["type"] == "paysan")
			if not free_peasants.is_empty():
				gs.assign_worker(b)
	for b in ["mine", "scierie"]:
		while gs.veins[b] < gs.vein_cap(b) and _spare() > Data.VEIN_OPEN_COST[gs.veins[b]]:
			if not gs.open_vein(b):
				break
	for b in ["mine", "scierie", "forge"]:
		var info: Dictionary = gs.upgrade_info(b)
		if info.is_empty():
			continue
		if info["item"] != "" and not gs.has_unique(info["item"]):
			gs.craft("unique", info["item"], Data.UNIQUE_ITEMS[info["item"]]["tier"], false)
		if gs.upgrade_missing(b).is_empty() and _spare() > info["coins"]:
			gs.upgrade(b)
	for i in gs.queues.size():
		if not gs.queue_unlocked[i] and gs.levels["forge"] >= Data.QUEUE_FORGE_LEVEL[i] and _spare() > Data.QUEUE_PRICE[i] + 60:
			gs.buy_queue(i)


func _forge() -> void:
	var tier: int = gs.levels["forge"]
	var towers: int = gs.structures.filter(func(s): return s["type"] == "tour").size()
	var walls: int = gs.structures.filter(func(s): return s["type"] == "barricade").size()
	var heals: int = gs.structures.filter(func(s): return s["type"] == "soin").size()
	var guard := 0
	while gs.free_queue() >= 0 and guard < 6:
		guard += 1
		var job := []
		if towers < 2 + tier:
			job = ["structure", "tour"]
			towers += 1
		elif walls < 2:
			job = ["structure", "barricade"]
			walls += 1
		elif heals < 1:
			job = ["structure", "soin"]
			heals += 1
		else:
			var need := {"epee": 0, "baton": 0, "bottes": 0}
			for u in gs.units:
				if u["job"] == "" and u["items"].size() < gs.item_slots():
					need["baton" if u["type"] in ["mage", "sorcier"] else ("bottes" if u["type"] == "archer" else "epee")] += 1
			var best := "epee"
			for k in need:
				if need[k] > need[best]:
					best = k
			if need[best] == 0:
				break
			job = ["equip", best]
		var t := tier
		while t >= 1 and gs.craft(job[0], job[1], t, false) != "":
			t -= 1
		if t < 1:
			break


func _equip() -> void:
	var fighters: Array = gs.units.filter(func(u): return u["job"] == "" and u["type"] != "paysan")
	fighters.sort_custom(func(a, b): return gs.unit_power(a) > gs.unit_power(b))
	var items: Array = gs.free_items().filter(func(it): return it["kind"] == "equip")
	items.sort_custom(func(a, b): return a.get("tier", 1) > b.get("tier", 1))
	for it in items:
		var stat: String = Data.EQUIP[it["key"]]["stat"]
		for u in fighters:
			var wants: bool = ("mag" if u["type"] in ["mage", "sorcier"] else ("spd" if u["type"] == "archer" else "atk")) == stat
			if wants and u["items"].size() < gs.item_slots():
				gs.equip(u["id"], it["id"])
				break


func _invoke() -> void:
	while gs.free_pulls > 0:
		gs.gacha_pull("free")
	while gs.pearls > 0:
		gs.gacha_pull("pearl")
	var guard := 0
	while _spare() > gs.gacha_cost() + 20 and guard < 20:
		gs.gacha_pull()
		guard += 1
	# Fuse fighters only (peasants are the workforce), and keep an army of at least 8 fighters.
	var g2 := 0
	while g2 < 30:
		g2 += 1
		var fighters: int = gs.units.filter(func(u): return u["type"] != "paysan").size()
		var ms: Array = gs.merges_available().filter(func(m): return m["type"] != "paysan")
		if ms.is_empty() or fighters - 2 < 8:
			break
		gs.merge_units(ms[0]["type"], ms[0]["stars"])


func _fight(c: Control) -> void:
	c._start_battle()
	var steps := 0
	while c.phase in ["battle", "won"] and steps < 40000:
		c._process(0.05)
		steps += 1
	if not c.reward_choices.is_empty() and c.reward_done == "":
		c._pick_reward(c.reward_choices[0])


func _tower() -> String:
	if gs.tower_block_reason() != "" or gs.turn < 8:
		return ""
	# Bench = free fighters that are not on the gate grid; go up only with a decent bench.
	var bench: Array = gs.units.filter(func(u): return u["job"] == "" and not gs.is_placed("unit", u["id"]) and u["type"] != "paysan")
	if bench.size() < 4:
		return ""
	main.open_tower()
	await process_frame
	var c: Control = main.current
	gs.clear_formation()
	gs.auto_place()
	# Remove gate defenders the auto-placement grabbed: the tower uses the bench only.
	for zone in gs.formation:
		for i in gs.formation[zone].size():
			var x = gs.formation[zone][i]
			if x != null and not bench.any(func(u): return u["id"] == x["id"]):
				gs.formation[zone][i] = null
	var f: int = gs.tower_floor
	_fight(c)
	main.show_screen("town")
	await process_frame
	return "e%d%s" % [f, "+" if gs.tower_floor > f else "x"]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var level: String = args[0] if args.size() > 0 else "normal"
	var runs: int = int(args[1]) if args.size() > 1 else 4
	var max_turns: int = int(args[2]) if args.size() > 2 else 30
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	gs = root.get_node("GS")
	var total := 0
	for run in runs:
		gs.new_game()
		gs.difficulty = level
		main.game_running = true
		var line := "run %d:" % run
		var died := 0
		for t in max_turns:
			_talents()
			_town()
			_forge()
			_invoke()
			_equip()
			var tw: String = await _tower()
			main.show_screen("porte")
			await process_frame
			gs.auto_place()
			var c: Control = main.current
			var dg: Dictionary = c.danger()
			_fight(c)
			line += " %d:%s(%.1f)%s" % [gs.turn - (0 if gs.is_over else 1), int(c.gate_hp), dg["ratio"], (" " + tw) if tw != "" else ""]
			if c.phase != "done":
				line += "[combat non terminé]"
			main.close_overlay()
			main.show_screen("town")
			await process_frame
			if gs.is_over:
				died = gs.turn
				line += "  PERDU tour %d (danger %s %.1f)" % [gs.turn, dg["label"], dg["ratio"]]
				break
		total += died if died > 0 else max_turns
		var lv := 0
		for u in gs.units:
			lv = maxi(lv, gs.unit_level(u))
		print(line)
		print("   -> unités=%d niv_max=%d tour=%d reliques=%d succès=%d étoiles3=%d forge=%d" % [gs.units.size(), lv, gs.tower_best,
			gs.relics.size(), gs.achievements.size(), gs.units.filter(func(u): return gs.unit_stars(u) >= 3).size(), gs.levels["forge"]])
	print("FULL %s : tour moyen atteint %.1f" % [level, float(total) / runs])
	quit()
