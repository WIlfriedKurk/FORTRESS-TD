extends SceneTree
## Measures how long each screen change takes (show_screen call + the next frames).
## Run windowed: godot --path . --script res://tests/perf_switch.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	root.get_node("GS").new_game()
	var order := ["town", "mine", "town", "forge", "town", "hotel", "town", "porte", "town", "scierie", "town", "title", "town"]
	for round in 2:
		for s in order:
			var t0 := Time.get_ticks_usec()
			main.show_screen(s)
			var t1 := Time.get_ticks_usec()
			var worst := 0
			var last := Time.get_ticks_usec()
			for f in 20:
				await process_frame
				var now := Time.get_ticks_usec()
				worst = maxi(worst, now - last)
				last = now
			print("PERF r%d %-8s build=%6.1fms  worst_frame=%6.1fms" % [round, s, (t1 - t0) / 1000.0, worst / 1000.0])
	quit()
