extends SceneTree
## Checks the GitHub version check and the title-screen popup.
## godot --path . --script res://tests/updater_test.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	var U: GDScript = load("res://scripts/updater.gd")
	_check("0.13 > 0.12", U.is_newer("0.13", "0.12"))
	_check("0.12.1 > 0.12", U.is_newer("0.12.1", "0.12"))
	_check("1.0 > 0.99", U.is_newer("1.0", "0.99"))
	_check("0.12 pas > 0.12", not U.is_newer("0.12", "0.12"))
	_check("0.9 pas > 0.12", not U.is_newer("0.9", "0.12"))
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	# Real request to GitHub.
	var up: Node = U.new()
	root.add_child(up)
	var n := 0
	while not U.done and n < 600:
		await process_frame
		n += 1
	print("   github: done=%s available=%s latest=%s url=%s" % [U.done, U.available, U.latest, U.download_url])
	_check("la vérification se termine", U.done)
	# Pretend a newer version exists and reopen the title screen.
	U.available = true
	U.latest = "9.9"
	U.download_url = "about:blank"
	U.notes = "Notes de test"
	U.asked = false
	main.show_screen("town")
	await process_frame
	main.show_screen("title")
	for i in 5:
		await process_frame
	_check("fenêtre MISE À JOUR ouverte", main.overlay_open)
	main.close_overlay()
	main.show_screen("town")
	await process_frame
	main.show_screen("title")
	for i in 5:
		await process_frame
	_check("une seule fois par lancement", not main.overlay_open)
	print("UPDATER DONE fails=%d" % fails)
	quit()
