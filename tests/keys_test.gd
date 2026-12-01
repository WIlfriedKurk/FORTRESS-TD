extends SceneTree
## Presses real key events through the viewport and checks where the game ends up.
## Run windowed: godot --path . --script res://tests/keys_test.gd

var main: Control
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _key(code: Key, shift := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		ev.shift_pressed = shift
		root.push_input(ev)
		await process_frame
	await process_frame


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	await _key(KEY_ENTER)
	_check("Entrée sur l'accueil -> ville", main.current_name == "town")
	if main.overlay_open:
		await _key(KEY_ESCAPE)  # tutorial
	_check("tutoriel fermé", not main.overlay_open)
	await _key(KEY_ESCAPE)
	_check("Échap en ville -> menu pause", main.overlay_open and main.overlay_kind == "pause" and paused)
	await _key(KEY_ESCAPE)
	_check("Échap -> reprend", not main.overlay_open and not paused)
	await _key(KEY_M)
	_check("M -> mine", main.current_name == "mine")
	await _key(KEY_ESCAPE)
	_check("Échap dans la mine -> ville", main.current_name == "town")
	await _key(KEY_F)
	_check("F -> forge", main.current_name == "forge")
	await _key(KEY_TAB)
	_check("Tab -> onglet structures", main.current.tab == "structure")
	await _key(KEY_TAB, true)
	_check("Maj+Tab -> onglet équipement", main.current.tab == "equip")
	await _key(KEY_T)
	_check("T -> talents combat", main.current_name == "hotel" and main.current.tab == "combat")
	await _key(KEY_TAB)
	_check("Tab -> talents économie", main.current.tab == "eco")
	await _key(KEY_G)
	_check("G -> gacha", main.current.tab == "gacha")
	root.get_node("GS").free_pulls += 1   # the test may run on any save: make sure a draw is possible
	await _key(KEY_SPACE)
	_check("Espace -> tirage (invocation offerte)", main.current.phase != "idle")
	await _key(KEY_V)
	_check("V pendant l'invocation : révèle au lieu de partir", main.current_name == "hotel")
	if main.current.has_method("is_animating") and main.current.is_animating():
		await _key(KEY_SPACE)
	_check("Espace révèle l'invocation", main.current.has_method("is_animating") and not main.current.is_animating())
	for i in 30:
		await process_frame
	await _key(KEY_C)
	_check("C -> citoyens", main.overlay_open)
	await _key(KEY_ESCAPE)
	await _key(KEY_I)
	_check("I -> coffre", main.overlay_open)
	await _key(KEY_ESCAPE)
	await _key(KEY_F1)
	_check("F1 -> aide", main.overlay_open)
	await _key(KEY_ESCAPE)
	await _key(KEY_P)
	_check("P -> porte", main.current_name == "porte" and main.current.phase == "prep")
	await _key(KEY_SPACE)
	_check("Espace -> combat lancé", main.current.phase == "battle")
	await _key(KEY_2)
	_check("2 -> vitesse x2", main.current.speed == 2.0)
	await _key(KEY_V)
	_check("V pendant le combat ne quitte pas", main.current_name == "porte")
	await _key(KEY_SPACE)
	_check("Espace -> pause", paused and main.pause_label.visible)
	var t0: float = main.current.battle_time
	for i in 20:
		await process_frame
	_check("le combat ne bouge plus en pause", main.current.battle_time == t0)
	await _key(KEY_SPACE)
	_check("Espace -> reprend", not paused)
	await _key(KEY_ESCAPE)
	_check("Échap en combat -> menu + pause", main.overlay_kind == "pause" and paused)
	await _key(KEY_ESCAPE)
	_check("Échap -> reprend le combat", not paused and not main.overlay_open)
	await _key(KEY_N)
	_check("N -> son coupé", Sfx.muted)
	await _key(KEY_N)
	# Let the battle end and check the victory window closes with Entrée back to the town.
	var c: Control = main.current
	var n := 0
	while c.phase in ["battle", "won"] and n < 12000:
		await process_frame
		n += 1
	if not root.get_node("GS").is_over:
		_check("fenêtre de victoire", main.overlay_open)
		print("   avant Entrée: kind=%s open=%s screen=%s phase=%s boss=%s" % [main.overlay_kind, main.overlay_open, main.current_name, c.phase, c.boss_killed])
		if not c.reward_choices.is_empty():
			c._pick_reward(c.reward_choices[0])   # a boss reward must be chosen first
			await process_frame
		await _key(KEY_ENTER)
		print("   après Entrée: open=%s screen=%s paused=%s" % [main.overlay_open, main.current_name, paused])
		_check("Entrée -> retour à la ville", main.current_name == "town")
	await _key(KEY_ESCAPE)
	_check("menu pause", main.overlay_kind == "pause")
	main.show_screen("title")
	for i in 5:
		await process_frame
	_check("l'accueil propose Continuer", main.current.can_continue())
	print("KEYS DONE fails=%d" % fails)
	quit()
