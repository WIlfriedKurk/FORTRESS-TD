extends SceneTree
## Renders each screen and saves PNGs: godot --path . --script res://tests/screenshots.gd -- <out_dir>

func _initialize() -> void:
	_run.call_deferred()


func _snap(out: String, file: String) -> void:
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(file))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _snap(out, "0_title.png")
	main.current._open_devlog()
	await _snap(out, "0_devlog.png")
	main.close_overlay()
	var gs: Node = root.get_node("GS")
	gs.new_game()
	# Give the chest something to show: craft a few things and finish a turn.
	gs.coins = 400
	for r in gs.res:
		gs.res[r] = 40
	gs.levels["forge"] = 3
	for i in 4:
		gs.queue_unlocked[i] = true
	gs.craft("equip", "epee", 2, false)
	gs.craft("equip", "bottes", 1, true)
	gs.craft("structure", "tour", 3, false)
	gs.craft("unique", "pioche_2", 1, false)
	gs.end_turn(0, 12)
	gs.levels["forge"] = 1
	gs.souls = 60
	gs.talents = {"porte": 3, "for_chevalier": 2, "slots_mur": 1, "slots_champ": 2, "epines": 1, "veterans": 1, "for_archer": 1}
	for s in ["town", "mine", "forge", "hotel", "porte"]:
		main.show_screen(s)
		await _snap(out, "1_%s.png" % s)
		if s == "town":
			main._show_ledger(main.hud_coins)
			await _snap(out, "1_ledger.png")
			main._hide_ledger()
			main._show_production(main.hud_prod)
			await _snap(out, "1_production.png")
			main._hide_ledger()
			main.open_tutorial(0)
			await _snap(out, "1_tutorial.png")
			main.open_options()
			await _snap(out, "1_options.png")
			main.close_overlay()
		if s == "mine":
			main.open_worker_picker("mine")
			await _snap(out, "1_picker.png")
			main.close_overlay()
		if s == "hotel":
			main.current._set_tab("combat")
			await _snap(out, "1_talents.png")
			var tree: Control = null
			for ch in main.current.find_children("*", "Control", true, false):
				if ch.has_method("_hover_card"):
					tree = ch
			if tree:
				gs.souls = 200
				tree.selected = "slots_mur"
				tree._buy()
				tree.hovered = "voie_rage"
				for i in 8:
					await process_frame
				await _snap(out, "1_talents_fx.png")
				tree.hovered = ""
			main.current._set_tab("eco")
			await _snap(out, "1_talents_eco.png")
			main.current._set_tab("gacha")
			main.current._pull("free")
			for i in 400:
				main.current._process(0.05)
			await _snap(out, "1_tavern_result.png")
			gs.pearls = 12
			main.current._pull_many("pearl", 12)
			for i in 6:
				main.current._process(0.05)
			await _snap(out, "1_gacha_multi_mid.png")
			main.current.skip_animation()
			print("SKIP phase=", main.current.phase, " shown=", main.current.multi_shown, "/", main.current.multi.size())
			await _snap(out, "1_gacha_multi.png")
	var hero: Dictionary = gs.add_unit("heros")
	var sorc: Dictionary = gs.add_unit("sorcier")
	gs.formation["field"][4] = {"kind": "unit", "id": hero["id"]}
	gs.formation["wall"][4] = {"kind": "unit", "id": sorc["id"]}
	main.show_screen("porte")
	await _snap(out, "1_porte.png")
	var combat: Control = main.current
	combat._start_battle()
	for i in 200:
		combat._process(0.05)
	await _snap(out, "2_battle.png")
	# Later turn: special enemies in the wave preview; then a boss fight.
	gs.turn = 9
	main.show_screen("porte")
	await _snap(out, "2_prep_t9.png")
	gs.turn = 5
	main.show_screen("porte")
	var c2: Control = main.current
	c2._start_battle()
	var n := 0
	while c2.boss_ref.is_empty() and n < 8000 and c2.phase == "battle":
		c2._process(0.05)
		n += 1
	for i in 12:
		c2._process(0.05)
	await _snap(out, "2_boss.png")
	gs.turn = 2
	# Victory recap with a fallen unit.
	main.show_screen("porte")
	var c3: Control = main.current
	c3._start_battle()
	for d in c3.defenders:
		if d["kind"] == "unit":
			c3._damage_defender(d, 99999.0, "")
			break
	c3.enemies.clear()
	c3.spawn_queue.clear()
	c3.boss_killed = true
	c3._victory()
	await _snap(out, "2_recap.png")
	main.close_overlay()
	main.show_screen("town")
	main.open_pause()
	await _snap(out, "5_pause.png")
	main.open_shortcuts()
	await _snap(out, "5_shortcuts.png")
	main.close_overlay()
	main.open_options()
	await _snap(out, "1_options.png")
	main.close_overlay()
	main.open_chest()
	await _snap(out, "3_chest.png")
	var inv: Control = null
	for ch in main.overlay_root.find_children("*", "Control", true, false):
		if ch.has_method("_set_filter"):
			inv = ch
	if inv:
		inv._set_filter("equip")
		await process_frame
		await process_frame
		var slots: Array = inv.grid.get_children()
		var es: Array = inv._entries()
		if not slots.is_empty() and not es.is_empty():
			Input.warp_mouse(slots[0].global_position + Vector2(40, 40))
			inv._hover(es[0], slots[0])
		await _snap(out, "3_inventory_hover.png")
		inv._set_filter("all")
	main.open_citizens()
	await _snap(out, "4_citizens.png")
	for i in 3:
		gs.add_unit(["archer", "chevalier", "mage"][i])
	main.open_expeditions()
	await _snap(out, "6_expeditions.png")
	main.close_overlay()
	gs.turn = 12
	main.show_screen("porte")
	await _snap(out, "6_prep_t12.png")
	var c4: Control = main.current
	c4._start_battle()
	var m := 0
	while m < 3000 and c4.enemies.filter(func(e): return e.get("elite", "") != "").is_empty():
		c4._process(0.05)
		m += 1
	for i in 30:
		c4._process(0.05)
	await _snap(out, "6_elite.png")
	main.game_running = true
	main.show_screen("title")
	await _snap(out, "6_title.png")
	quit(0)
