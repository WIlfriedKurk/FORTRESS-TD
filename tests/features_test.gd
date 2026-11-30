extends SceneTree
## Checks save/load, expeditions, boss rewards, elites and the danger estimate.
## godot --headless --path . --script res://tests/features_test.gd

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
	gs.save_path = "user://test_save.dat"
	gs.save_enabled = true
	gs.new_game()
	# --- Save / load
	gs.coins = 777
	gs.talents = {"porte": 2, "slots_champ": 1}
	var u: Dictionary = gs.add_unit("mage")
	u["level"] = 4
	u["xp"] = 5
	gs.save_game()
	_check("fichier de sauvegarde écrit", gs.has_save())
	gs.new_game()
	_check("nouvelle partie remet à zéro", gs.coins != 777)
	_check("chargement", gs.load_game())
	var u2: Dictionary = gs.get_unit(u["id"])
	_check("pièces restaurées", gs.coins == 777)
	_check("talents restaurés", gs.talent_level("slots_champ") == 1)
	_check("unité et niveau restaurés", not u2.is_empty() and u2["level"] == 4 and u2["xp"] == 5)
	_check("ids continuent", gs.new_id() > u["id"])
	_check("résumé", gs.save_summary().get("coins", 0) == 777)
	# --- Expeditions
	gs.new_game()
	var a: Dictionary = gs.add_unit("chevalier")
	var b: Dictionary = gs.add_unit("archer")
	var err: String = gs.send_expedition("mines", [a["id"], b["id"]])
	_check("expédition envoyée", err == "" and a["job"] == "expedition")
	_check("unités en expédition non libres", not gs.units_free().has(a))
	_check("même lieu refusé", gs.send_expedition("mines", [gs.units[0]["id"], gs.units[1]["id"]]) != "")
	var rep1: Dictionary = gs.end_turn(0, 0)
	_check("toujours en route après 1 tour", gs.expeditions.size() == 1)
	var rep2: Dictionary = gs.end_turn(0, 0)
	_check("revenue après 2 tours", gs.expeditions.is_empty() and rep2.has("expeditions"))
	print("   ", rep2["lines"].filter(func(l): return l.begins_with("EXPÉDITION")))
	# --- Boss rewards
	gs.new_game()
	var picks: Array = gs.roll_boss_rewards()
	_check("3 récompenses différentes", picks.size() == 3 and picks[0] != picks[1] and picks[1] != picks[2])
	for k in Data.BOSS_REWARDS:
		var n_units: int = gs.units.size()
		var txt: String = gs.apply_reward(k)
		_check("récompense %s : %s" % [k, txt], txt != "")
	# --- Elites
	gs.turn = 12
	var elites := 0
	for w in gs.build_waves():
		for e in w["enemies"]:
			if e.get("elite", "") != "":
				elites += 1
	_check("des élites au tour 12 (%d)" % elites, elites > 0)
	gs.turn = 1
	var none := 0
	for w in gs.build_waves():
		for e in w["enemies"]:
			if e.get("elite", "") != "":
				none += 1
	_check("pas d'élite au tour 1", none == 0)
	# --- Danger + a full battle with elites
	gs.new_game()
	gs.turn = 12
	main.show_screen("porte")
	await process_frame
	var c: Control = main.current
	var d: Dictionary = c.danger()
	_check("danger estimé (%s, %.2f)" % [d["label"], d["ratio"]], d["ratio"] > 0.0)
	c._start_battle()
	var steps := 0
	while c.phase in ["battle", "won"] and steps < 30000:
		c._process(0.05)
		steps += 1
	_check("combat avec élites terminé", c.phase == "done")
	gs.delete_save()
	print("FEATURES DONE fails=%d" % fails)
	quit()
