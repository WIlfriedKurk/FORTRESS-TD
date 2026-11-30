extends SceneTree
## Checks that every building of the town can still be picked by a mouse ray.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	root.get_node("GS").new_game()
	main.show_screen("town")
	for i in 5:
		await physics_frame
	var town: Control = main.current
	var ok := 0
	for k in town.buildings:
		var n: Node3D = town.buildings[k]
		var a: Dictionary = town.anchors[k]
		var mid: Vector3 = (a["bottom"] + a["top"]) / 2.0
		var p: Vector2 = town.cam.unproject_position(mid)
		var got: String = town._pick(p)
		print("PICK %-8s at %s -> %s" % [k, p.round(), got])
		if got == k:
			ok += 1
	for p2 in [Vector2(640, 192), Vector2(640, 230), Vector2(640, 435), Vector2(640, 600), Vector2(640, 560)]:
		print("PICK at %s -> %s" % [p2, town._pick(p2)])
	print("PICK OK %d/%d" % [ok, town.buildings.size()])
	quit()
