extends SceneTree
## Screenshots of the 0.15 screens: godot --path . --resolution 1280x720 --script res://tests/shots_v15.gd -- <out_dir> [names...]

var out := "user://shots15"
var main: Control
var gs: Node


func _initialize() -> void:
	_run.call_deferred()


func _snap(file: String, frames: int = 40) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(file))
	print("shot ", file)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	var only: Array = args.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	gs = root.get_node("GS")
	await _snap("0_title.png", 20)
	gs.new_game()
	main.game_running = true
	main.close_overlay()
	gs.coins = 500
	for r in gs.res:
		gs.res[r] = 30
	for t in ["archer", "mage", "chevalier", "heros", "paysan", "paysan", "sorcier"]:
		var u: Dictionary = gs.add_unit(t)
		u["level"] = randi_range(1, 6)
	gs.units[0]["name"] = "Bertrand"
	gs.assign_worker("mine")
	gs.assign_worker("scierie")
	gs.assign_worker("forge")
	var screens := ["town", "mine", "scierie", "forge", "hotel", "porte", "tour"]
	for s in screens:
		if not only.is_empty() and not only.has(s):
			continue
		if s == "tour" and not main.has_method("open_tower"):
			continue
		if s == "tour":
			main.open_tower()
		else:
			main.show_screen(s)
		await _snap("1_%s.png" % s)
	if only.is_empty() or only.has("citizens"):
		main.show_screen("town")
		main.open_citizens()
		await _snap("2_citizens.png")
		main.close_overlay()
	if only.is_empty() or only.has("chest"):
		main.open_chest()
		await _snap("2_chest.png")
		main.close_overlay()
	if only.is_empty() or only.has("guide"):
		main.open_tutorial(0)
		await _snap("3_guide.png")
		main.close_overlay()
	print("SHOTS DONE")
	quit()
