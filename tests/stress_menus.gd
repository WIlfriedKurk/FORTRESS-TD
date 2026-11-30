extends SceneTree
## Menu-switching stress test: hops between every screen and overlay with random timing,
## moves the mouse over the 3D views, starts battles and leaves mid-fight.
## Run windowed: godot --path . --script res://tests/stress_menus.gd

const SCREENS := ["title", "town", "mine", "scierie", "forge", "hotel", "porte"]
var rng := RandomNumberGenerator.new()
var main: Control


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _mouse(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev)


func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev)
		await process_frame


func _run() -> void:
	rng.seed = 1234
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	var gs: Node = root.get_node("GS")
	gs.new_game()
	gs.coins = 2000
	gs.souls = 300
	for r in gs.res:
		gs.res[r] = 99
	var steps := 0
	_stats("start")
	for i in 160:
		var s: String = SCREENS[rng.randi() % SCREENS.size()]
		print("STEP %d %s orphans=%d" % [i, s, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
		main.show_screen(s)
		steps += 1
		# Sometimes switch again immediately (same frame / next frame).
		if rng.randf() < 0.25:
			main.show_screen(SCREENS[rng.randi() % SCREENS.size()])
		await _frames(rng.randi_range(0, 6))
		for k in rng.randi_range(0, 4):
			_mouse(Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)))
			await _frames(1)
		var r := rng.randf()
		if r < 0.12:
			print("  citizens")
			main.open_citizens()
		elif r < 0.22:
			print("  chest")
			main.open_chest()
		elif r < 0.28:
			print("  options")
			main.open_options()
		elif r < 0.34:
			print("  tutorial")
			main.open_tutorial(rng.randi() % 3)
		elif r < 0.40:
			print("  help")
			main.open_help("ville")
		elif r < 0.46 and main.current_name in ["mine", "scierie"]:
			main.open_worker_picker(main.current_name)
		elif r < 0.60:
			print("  click")
			await _click(Vector2(rng.randf_range(0, 1280), rng.randf_range(64, 720)))
		await _frames(rng.randi_range(0, 4))
		if rng.randf() < 0.5:
			main.close_overlay()
		# Start a fight and leave it in the middle.
		print("  after orphans=%d" % Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		if main.current_name == "porte" and rng.randf() < 0.6:
			var c: Control = main.current
			if c.has_method("_start_battle"):
				c.call("_start_battle")
			elif c.has_method("start_battle"):
				c.call("start_battle")
			await _frames(rng.randi_range(5, 90))
		if i % 40 == 39:
			await _frames(3)
			_stats("step %d" % i)
		if gs.get("game_over_flag") == true:
			gs.new_game()
	main.show_screen("title")
	await _frames(10)
	_stats("end")
	for id in Node.get_orphan_node_ids():
		var o := instance_from_id(id)
		if o is Node:
			print("ORPHAN %s (%s) children=%s script=%s" % [o.name, o.get_class(), (o as Node).get_children().map(func(x): return x.get_class() + ":" + str(x.get("text"))), o.get_script().resource_path if o.get_script() else ""])
	print("STRESS DONE steps=%d" % steps)
	quit()


func _stats(tag: String) -> void:
	print("STATS %s objects=%d nodes=%d orphans=%d mem=%.1fMB vmem=%.1fMB" % [tag,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
