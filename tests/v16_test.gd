extends SceneTree
## Teams, achievements, difficulty, flyers, shared XP, structures.
## godot --path . --resolution 1280x720 --script res://tests/v16_test.gd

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
	main.game_running = true
	# Difficulty.
	gs.turn = 8
	var hp_n: float = gs.enemy_hp_mult()
	gs.difficulty = "difficile"
	_check("Difficile : ennemis plus solides", gs.enemy_hp_mult() > hp_n)
	gs.difficulty = "facile"
	_check("Facile : ennemis moins solides", gs.enemy_hp_mult() < hp_n)
	gs.difficulty = "normal"
	gs.turn = 1
	# Teams.
	var t: Dictionary = gs.team_from_formation("Porte")
	_check("équipe depuis la formation", not t.is_empty() and t["ids"].size() >= 3)
	var placed_before := 0
	for z in gs.formation:
		for x in gs.formation[z]:
			if x != null and x["kind"] == "unit":
				placed_before += 1
	gs.clear_formation()
	var res: Array = gs.apply_team(t)
	_check("équipe replacée (%d/%d)" % [res[0], placed_before], res[0] == placed_before)
	var u0: Dictionary = gs.get_unit(t["ids"][0])
	u0["job"] = "tour"
	_check("membre au repos compté indisponible", gs.team_ready(t)[0] == t["ids"].size() - 1)
	res = gs.apply_team(t)
	_check("le membre au repos n'est pas placé", res[1] == 1 and not gs.is_placed("unit", u0["id"]))
	u0["job"] = ""
	main.open_citizens()
	await process_frame
	var cp: Array = main.overlay_root.find_children("*", "Control", true, false).filter(func(n): return n.get_script() == load("res://scripts/panels/citizens_panel.gd"))
	_check("menu citoyens ouvert", not cp.is_empty())
	if not cp.is_empty():
		cp[0]._set_view("teams")
		await process_frame
		_check("onglet Équipes", cp[0].get("view") == "teams")
		cp[0]._set_view("units")
	main.close_overlay()
	# Achievements.
	var pearls: int = gs.pearls
	gs.stats["bosses"] = 1
	var got: Array = gs.check_achievements()
	_check("succès premier boss débloqué", "premier_boss" in got and gs.pearls == pearls + 2)
	_check("pas de double récompense", gs.check_achievements().is_empty())
	# Flyers and shared XP in a fight.
	gs.turn = 9
	main.show_screen("porte")
	await process_frame
	var cs: Control = main.current
	cs._start_battle()
	cs.spawn_queue = []
	for e in cs.enemies.duplicate():
		cs._kill(e, false)
	cs._spawn({"type": "harpie", "boss": false, "element": "feu"})
	var h: Dictionary = cs.enemies[-1]
	var melee: Array = cs.defenders.filter(func(d): return not d["ranged"] and d["kind"] == "unit")
	if not melee.is_empty():
		_check("le corps à corps ne touche pas les volants", cs._enemies_in_reach(melee[0], [0, 1, 2]).is_empty())
	var y0: float = h["pos"].y
	for i in 40:
		cs._step_enemies(0.05)
	_check("les tireurs voient les volants", h["dead"] or not cs._front_enemies(Vector2(640, 120), 2000.0).is_empty())
	_check("la harpie avance malgré les bloqueurs", h["dead"] or h["pos"].y < y0)
	var s_tower := {"id": 999, "type": "tour", "tier": 3, "superior": false}
	var v1: float = gs.structure_value(s_tower)
	gs.levels["forge"] = 3
	_check("structures plus fortes avec la forge", gs.structure_value(s_tower) > v1)
	print("V16 DONE fails=%d" % fails)
	quit()
