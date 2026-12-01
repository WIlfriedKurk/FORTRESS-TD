extends SceneTree
## Undead, shields, wave events, fusion and auto placement.
## godot --headless --path . --script res://tests/undead_test.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var gs: Node = root.get_node("GS")
	gs.new_game()
	# --- Waves: factions and events
	gs.turn = 5
	var undead_early := 0
	for w in gs.build_waves():
		if w["faction"] == "undead":
			undead_early += 1
	_check("pas de morts-vivants au tour 5", undead_early == 0)
	var undead := 0
	var events := 0
	var types := {}
	for t in range(9, 22):
		gs.turn = t
		for w in gs.build_waves():
			if w["faction"] == "undead":
				undead += 1
			if w["event"] != "":
				events += 1
			for e in w["enemies"]:
				types[e["type"]] = true
	_check("des vagues mortes-vivantes dès le tour 9 (%d)" % undead, undead > 5)
	_check("des événements annoncés (%d)" % events, events > 5)
	for k in ["squelette", "vampire", "squelette_bouclier", "necromancien"]:
		_check("%s apparaît" % k, types.has(k))
	gs.turn = 3
	var same1: Array = gs.build_waves()
	var same2: Array = gs.build_waves()
	_check("prévision fixe (même tirage)", str(same1) == str(same2))
	# --- Fusion
	gs.new_game()
	var before: int = gs.units.size()
	var a: Dictionary = gs.add_unit("archer")
	var b: Dictionary = gs.add_unit("archer")
	var c: Dictionary = gs.add_unit("archer")
	b["level"] = 5
	_check("fusion possible", gs.can_merge("archer", 1))
	var m: Dictionary = gs.merge_units("archer", 1)
	_check("fusion : 2 étoiles", gs.unit_stars(m) == 2)
	_check("fusion : garde le meilleur niveau", m["level"] == 5)
	_check("fusion : 2 unités consommées", gs.units.size() == before + 1)
	var s1: Dictionary = gs.unit_stats({"type": "archer", "items": [], "level": 5, "stars": 1})
	var s2: Dictionary = gs.unit_stats(m)
	_check("étoiles : plus fort (%.0f > %.0f PV)" % [s2["hp"], s1["hp"]], s2["hp"] > s1["hp"])
	_check("plus de fusion avec 1 archer 2 étoiles", not gs.can_merge("archer", 2))
	# --- Auto placement
	gs.clear_formation()
	var n: int = gs.auto_place()
	var count := 0
	for zone in gs.formation:
		for x in gs.formation[zone]:
			if x != null:
				count += 1
	_check("placement auto (%d placés)" % n, n > 0 and count == n)
	var ranged_on_wall := true
	for x in gs.formation["field"]:
		if x != null and x["kind"] == "unit" and Data.UNIT_TYPES[gs.get_unit(x["id"])["type"]]["ranged"] and gs.open_slots("wall").size() > 6:
			ranged_on_wall = false
	_check("tireurs sur la muraille", ranged_on_wall)
	# --- Battle mechanics
	gs.turn = 14
	main.show_screen("porte")
	await process_frame
	var cs: Control = main.current
	cs._start_battle()
	cs.spawn_queue = []
	for e in cs.enemies.duplicate():
		cs._kill(e, false)
	cs._spawn({"type": "squelette_bouclier", "boss": false, "element": "feu"})
	var sb: Dictionary = cs.enemies[cs.enemies.size() - 1]
	_check("bouclier d'os", sb["shield"] > 0.0 and sb["shield"] == sb["max_shield"])
	var hp0: float = sb["hp"]
	cs.cur_src = {}
	cs._hit(sb, 10.0, "", false, false)
	_check("le bouclier absorbe (PV intacts)", sb["hp"] == hp0 and sb["shield"] < sb["max_shield"])
	var sh0: float = sb["shield"]
	cs.cur_src = {"type": "mage", "kind": "unit"}
	cs._hit(sb, 10.0, "", true, false)
	_check("la magie brise 2x (%.0f)" % (sh0 - sb["shield"]), absf((sh0 - sb["shield"]) - 20.0) < 0.01)
	cs._spawn({"type": "squelette", "boss": false, "element": "feu"})
	var sq: Dictionary = cs.enemies[cs.enemies.size() - 1]
	cs.cur_src = {}
	cs._hit(sq, 9999.0, "", false, false)
	_check("le squelette se relève", not sq["dead"] and sq["revived"] and sq["down_t"] > 0.0)
	cs._hit(sq, 9999.0, "", false, false)
	_check("puis meurt pour de bon", sq["dead"])
	cs._spawn({"type": "squelette", "boss": false, "element": "feu"})
	var sq2: Dictionary = cs.enemies[cs.enemies.size() - 1]
	cs.cur_src = {"type": "sorcier", "kind": "unit"}
	cs._hit(sq2, 9999.0, "", true, false)
	_check("achevé par la magie : ne se relève pas", sq2["dead"])
	cs._spawn({"type": "necromancien", "boss": false, "element": "bois"})
	var ne: Dictionary = cs.enemies[cs.enemies.size() - 1]
	var n_before: int = cs.enemies.size()
	cs._raise_dead(ne, 2, 25.0, 160.0)
	_check("le nécromancien relève 2 squelettes", cs.enemies.size() == n_before + 2)
	cs.cur_event = "orage"
	cs.event_t = 0.0
	var total_hp := 0.0
	for e in cs.enemies:
		total_hp += e["hp"] + e["shield"]
	cs._step_event(0.01)
	var total_hp2 := 0.0
	for e in cs.enemies:
		total_hp2 += e["hp"] + e["shield"]
	_check("l'orage frappe", total_hp2 < total_hp and cs.bolts.size() == 1)
	cs._spawn({"type": "liche", "boss": true, "element": "vent"})
	_check("la liche a 300+ de bouclier", cs.boss_ref["shield"] >= 300.0)
	# A whole fight at turn 14 runs to the end without errors.
	main.show_screen("town")
	await process_frame
	gs.turn = 14
	gs.objective_index = 3
	gs.auto_place()
	main.show_screen("porte")
	await process_frame
	cs = main.current
	var dg: Dictionary = cs.danger()
	print("   danger t14: ", dg["label"], " ", dg["ratio"])
	cs._start_battle()
	var steps := 0
	while cs.phase in ["battle", "won"] and steps < 30000:
		cs._process(0.05)
		steps += 1
	_check("combat du tour 14 terminé (%s, %d étapes)" % [cs.phase, steps], cs.phase == "done" or gs.is_over)
	print("UNDEAD DONE fails=%d" % fails)
	quit()
