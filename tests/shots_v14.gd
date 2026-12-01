extends SceneTree
## Screenshots of the 0.14 features: godot --path . --resolution 1280x720 --script res://tests/shots_v14.gd -- <out_dir>

var out := "user://shots14"


func _initialize() -> void:
	_run.call_deferred()


func _snap(file: String, frames: int = 30) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(file))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var gs: Node = root.get_node("GS")
	await _snap("0_title.png")
	main.open_tutorial(6)
	await _snap("1_guide.png", 40)
	main.close_overlay()
	gs.new_game()
	main.game_running = true
	for i in 3:
		gs.add_unit("archer")
	for i in 4:
		gs.add_unit("paysan")
	main.show_screen("hotel")
	main.current._set_tab("fusion")
	await _snap("2_fusion.png")
	gs.turn = 12
	gs.objective_index = 3
	for t in ["chevalier", "mage", "sorcier", "heros"]:
		var u: Dictionary = gs.add_unit(t)
		u["level"] = 5
	gs.merge_units("archer", 1)
	gs.auto_place()
	main.show_screen("porte")
	await _snap("3_forecast.png")
	var c: Control = main.current
	var list: Array = []
	for t in ["squelette_bouclier", "squelette", "vampire", "necromancien", "squelette_bouclier", "squelette", "vampire"]:
		list.append({"type": t, "boss": false, "element": "bois", "elite": "protege" if t == "vampire" else ""})
	c.waves = [{"element": "bois", "enemies": list, "faction": "undead", "role": "Assaut", "event": "orage"}]
	c._start_battle()
	for i in 6:
		await _snap("4_battle_%d.png" % i, 50)
	c.speed = 4.0
	var n := 0
	while c.phase in ["battle", "won"] and n < 3000:
		await process_frame
		n += 1
	await _snap("5_victory.png", 20)
	print("SHOTS DONE ", out)
	quit()
