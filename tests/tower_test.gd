extends SceneTree
## The tower: floors, its own formation, one assault per turn, rest, rewards, camera mapping.
## godot --path . --resolution 1280x720 --script res://tests/tower_test.gd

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
	gs.save_path = "user://test_tower_save.dat"
	gs.save_enabled = true
	gs.new_game()
	main.game_running = true
	# Floors.
	var bosses := 0
	var types := {}
	for f in range(1, 31):
		var ws: Array = gs.tower_waves(f)
		for w in ws:
			for e in w["enemies"]:
				types[e["type"]] = true
				if e["boss"]:
					bosses += 1
	_check("6 boss sur 30 étages (%d)" % bosses, bosses == 6)
	for k in ["slime", "homme_lezard", "golem", "roi_slime", "chef_lezard", "golem_ancien", "dragon"]:
		_check("%s présent" % k, types.has(k))
	_check("dragon au 30e", gs.tower_waves(30)[-1].get("boss", "") == "dragon")
	# Own formation.
	var gate_before: String = str(gs.formation)
	var gate_dict: Dictionary = gs.formation.duplicate(true)
	main.open_tower()
	for i in 3:
		await process_frame
	var cs: Control = main.current
	_check("écran tour", main.current_name == "tour" and cs.mode == "tower")
	_check("formation de la tour vide au départ", gs.formation["field"].all(func(x): return x == null))
	# Screen <-> battle coordinates round trip.
	var p: Vector2 = cs.cell_rect("field", 7).get_center()
	var back: Vector2 = cs.to_logic(cs._sp(p, 0.0))
	_check("projection terrain aller-retour (%s -> %s)" % [p, back], back.distance_to(p) < 2.0)
	var pw: Vector2 = cs.cell_rect("wall", 4).get_center()
	var backw: Vector2 = cs.to_logic(cs._sp(pw, cs.WALL_H))
	_check("projection muraille aller-retour (%s -> %s)" % [pw, backw], backw.distance_to(pw) < 2.0)
	_check("clic sur une case du terrain", cs.cell_at(cs._sp(p, 0.0)).get("idx", -1) == 7)
	gs.auto_place()
	var n_placed := 0
	for z in gs.formation:
		for x in gs.formation[z]:
			if x != null:
				n_placed += 1
	_check("placement auto dans la tour (%d)" % n_placed, n_placed > 0)
	gs.save_game()
	var f := FileAccess.open(gs.save_path, FileAccess.READ)
	var data = str_to_var(f.get_as_text())
	f.close()
	_check("la sauvegarde garde la formation de la porte", data["formation"] == gate_dict)
	# Assault.
	for u in gs.units:
		u["level"] = 8
	cs._start_battle()
	var ids: Array = cs.climbers.duplicate()
	var ko: Array = []
	var steps := 0
	while cs.phase in ["battle", "won"] and steps < 30000:
		cs._process(0.05)
		steps += 1
	ko = cs.fallen.map(func(f): return f["id"])
	print("   étage 1 : phase=%s étage suivant=%d porte=%d" % [cs.phase, gs.tower_floor, int(cs.gate_hp)])
	_check("étage 1 conquis", gs.tower_floor == 2)
	_check("les unités se reposent", ids.all(func(id): return gs.get_unit(id)["job"] == "tour"))
	_check("un seul assaut par tour", gs.tower_block_reason() != "")
	main.show_screen("town")
	await process_frame
	var expected: Dictionary = gate_dict.duplicate(true)
	for z in expected:
		for i in expected[z].size():
			var c = expected[z][i]
			if c != null and c["kind"] == "unit" and c["id"] in ids:
				expected[z][i] = null
	_check("formation de la porte rendue (sans les unités au repos)", gs.formation == expected)
	_check("au repos : retirées de la formation de la porte", ids.all(func(id): return not gs.is_placed("unit", id)))
	gs.end_turn(0, 0)
	_check("toujours au repos le tour suivant", ids.all(func(id): return gs.get_unit(id)["job"] == "tour"))
	gs.end_turn(0, 0)
	_check("retour après un tour entier de repos", ids.all(func(id): return id in ko or gs.get_unit(id)["job"] == ""))
	gs.end_turn(0, 0)
	_check("les blessées reviennent un tour plus tard", ids.all(func(id): return gs.get_unit(id)["job"] == ""))
	_check("nouvel assaut possible", gs.tower_block_reason() == "")
	# A boss floor runs to the end without errors.
	gs.tower_floor = 5
	main.open_tower()
	await process_frame
	cs = main.current
	gs.auto_place()
	cs._start_battle()
	steps = 0
	while cs.phase in ["battle", "won"] and steps < 40000:
		cs._process(0.05)
		steps += 1
	print("   étage 5 : phase=%s étage suivant=%d" % [cs.phase, gs.tower_floor])
	_check("combat de boss terminé", cs.phase == "done")
	main.show_screen("town")
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.save_path))
	print("TOWER DONE fails=%d" % fails)
	quit()
