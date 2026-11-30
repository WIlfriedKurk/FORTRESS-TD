extends SceneTree
## Headless smoke test: godot --headless --path . --script res://tests/smoke_test.gd
## Opens every screen, crafts, recruits, and plays several full defences with simulated time.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var gs: Node = root.get_node("GS")

	for s in ["town", "mine", "scierie", "forge", "hotel", "porte", "title", "town"]:
		main.show_screen(s)
		await process_frame
		await process_frame
	print("screens ok")

	main.open_citizens()
	await process_frame
	main.open_chest()
	await process_frame
	main.close_overlay()

	gs.coins = 500
	var u: Dictionary = gs.gacha_pull()
	print("gacha -> ", u.get("type", "none"), " cost now ", gs.gacha_cost())
	gs.res["chene"] = 50
	gs.res["pierre"] = 50
	print("craft epee: '", gs.craft("equip", "epee", 1, false), "'")
	gs.buy_queue(1)
	print("craft barricade sup: '", gs.craft("structure", "barricade", 1, true), "'")

	# Legendary units so the Hero aura and the Sorcerer meteors are exercised.
	var hero: Dictionary = gs.add_unit("heros")
	var sorc: Dictionary = gs.add_unit("sorcier")
	gs.formation["field"][4] = {"kind": "unit", "id": hero["id"]}
	gs.formation["wall"][4] = {"kind": "unit", "id": sorc["id"]}
	var turns_played := 0
	for t in 10:
		main.show_screen("porte")
		await process_frame
		var combat: Control = main.current
		combat._start_battle()
		var steps := 0
		while combat.phase in ["battle", "won"] and steps < 20000:
			combat._process(0.05)
			steps += 1
		print("  units=%d fallen=%d" % [gs.units.size(), combat.fallen.size()])
		print("turn %d: phase=%s gate=%d/%d kills=%d coins+%d souls+%d steps=%d" % [gs.turn - (0 if combat.phase == "battle" else 1),
			combat.phase, combat.gate_hp, combat.gate_max, combat.kills, combat.earned_coins, combat.earned_souls, steps])
		await process_frame
		if gs.is_over:
			print("game over at turn ", gs.turn)
			break
		turns_played += 1
		print("  coins=%d souls=%d items=%d structures=%d res=%s" % [gs.coins, gs.souls, gs.items.size(),
			gs.structures.size(), str(gs.res)])
		# Act like a player: recruit while keeping enough for the tribute, place recruits.
		var obj: Dictionary = gs.current_objective()
		while gs.coins - gs.gacha_cost() > obj["target"] * 0.6:
			var nu: Dictionary = gs.gacha_pull()
			var ranged: bool = Data.UNIT_TYPES[nu["type"]]["ranged"]
			for zone in (["wall", "field"] if ranged else ["field"]):
				var placed := false
				for i in [8, 7, 6, 5, 4, 3, 2, 1, 0]:
					if gs.formation[zone][i] == null:
						gs.formation[zone][i] = {"kind": "unit", "id": nu["id"]}
						placed = true
						break
				if placed:
					break
			print("  recruited ", nu["type"])
		# Equip the first free item on the first placed unit.
		var free: Array = gs.free_items()
		if not free.is_empty():
			for c in gs.formation["field"]:
				if c != null and c["kind"] == "unit":
					print("  equip: ", gs.equip(c["id"], free[0]["id"]))
					break

	main.show_screen("hotel")
	await process_frame
	gs.souls = 100
	print("talent: ", gs.buy_talent("porte", 8), " gate max ", gs.gate_max_hp())
	print("SMOKE DONE turns_played=", turns_played)
	quit(0)
