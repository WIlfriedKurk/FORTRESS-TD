extends SceneTree
## Screenshots of the 0.16 windows: godot --path . --resolution 1280x720 --script res://tests/shots_v16.gd -- <out_dir>

var out := "user://shots16"


func _initialize() -> void:
	_run.call_deferred()


func _snap(file: String, frames: int = 30) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(file))
	print("shot ", file)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var gs: Node = root.get_node("GS")
	await _snap("0_title.png", 20)
	main.current._choose_difficulty()
	await _snap("1_difficulty.png")
	main.close_overlay()
	gs.new_game()
	main.game_running = true
	for t in ["archer", "mage", "chevalier", "heros"]:
		gs.add_unit(t)
	var t1: Dictionary = gs.team_from_formation("Défense porte")
	var t2: Dictionary = gs.new_team("Tour")
	for u in gs.units.slice(5, 10):
		gs.toggle_team_member(t2, u["id"])
	gs.units[6]["job"] = "tour"
	main.show_screen("town")
	main.open_citizens()
	await process_frame
	for n in main.overlay_root.find_children("*", "Control", true, false):
		if n.get_script() == load("res://scripts/panels/citizens_panel.gd"):
			n._set_view("teams")
			break
	await _snap("2_teams.png")
	main.close_overlay()
	main.show_screen("porte")
	await _snap("3_porte.png")
	main.current._open_teams()
	await _snap("4_team_popup.png")
	main.close_overlay()
	gs.stats["bosses"] = 1
	gs.check_achievements()
	await _snap("5_toast.png", 20)
	main.open_achievements()
	await _snap("6_achievements.png")
	main.close_overlay()
	gs.stats["kills"] = 412
	gs.stats["best"] = {"name": "Bertrand", "type": "chevalier", "element": "feu", "kills": 87, "level": 7}
	gs.lose("La porte est tombée pendant le tour 14 (vague 5).")
	await _snap("7_game_over.png", 40)
	print("SHOTS DONE")
	quit()
