extends SceneTree
## Tower balance: a team of a given level attacks floors in a row (no rest).
## godot --headless --path . --script res://tests/tower_probe.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var gs: Node = root.get_node("GS")
	for setup in [[3, ["chevalier", "archer", "archer", "mage"]], [6, ["chevalier", "chevalier", "archer", "mage", "heros", "sorcier"]]]:
		var line := "niv %d :" % setup[0]
		for f in [1, 2, 3, 4, 5, 7, 10, 12, 15, 20, 25, 30]:
			gs.new_game()
			gs.talents = {"slots_mur": 2, "slots_champ": 2}
			for t in setup[1]:
				gs.add_unit(t)
			for u in gs.units:
				u["job"] = ""
				u["level"] = setup[0] + f / 4
			gs.tower_floor = f
			main.open_tower()
			await process_frame
			var cs: Control = main.current
			gs.auto_place()
			cs._start_battle()
			var steps := 0
			while cs.phase in ["battle", "won"] and steps < 40000:
				cs._process(0.05)
				steps += 1
			line += " e%d=%s" % [f, ("OK(%d%%)" % roundi(cs.gate_hp / cs.gate_max * 100.0)) if gs.tower_floor > f else "X"]
			main.show_screen("town")
			await process_frame
		print(line)
	quit()
