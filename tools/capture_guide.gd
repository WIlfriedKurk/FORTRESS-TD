extends SceneTree
## Records the short looping clips of the illustrated guide (shown at first launch) from the real game.
## Run windowed: godot --path . --resolution 1280x720 --script res://tools/capture_guide.gd
## Writes assets/guide/<clip>/<n>.jpg (FRAMES frames per clip, 480x270).

const FRAMES := 24
const OUT := "res://assets/guide"
const STEP := 0.12     # seconds between frames

var main: Control
var gs: Node
## Part of the 1280x720 screen each clip shows (16:9), so details stay readable.
const CROPS := {
	"town": Rect2i(0, 0, 1280, 720),
	"mine": Rect2i(0, 0, 1280, 720),
	"forge": Rect2i(0, 0, 1280, 720),
	"tower": Rect2i(240, 270, 800, 450),
	"gacha": Rect2i(0, 40, 900, 506),
	"fusion": Rect2i(0, 40, 900, 506),
	"prep": Rect2i(330, 0, 700, 394),
	"battle": Rect2i(280, 315, 720, 405),
	"undead": Rect2i(280, 315, 720, 405),
	"talents": Rect2i(0, 50, 900, 506),
	"boss": Rect2i(280, 315, 720, 405),
}


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await process_frame
		t += root.get_process_delta_time() if root.get_process_delta_time() > 0.0 else 0.016


func _frame(clip: String, i: int) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var crop: Rect2i = CROPS.get(clip, Rect2i(0, 0, 1280, 720))
	var k := img.get_width() / 1280.0   # the window may be scaled (high DPI screen)
	img = img.get_region(Rect2i(Vector2i(Vector2(crop.position) * k), Vector2i(Vector2(crop.size) * k)))
	img.resize(480, 270, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.path_join(clip)))
	img.save_jpg(ProjectSettings.globalize_path(OUT.path_join(clip).path_join("%d.jpg" % i)), 0.82)


## Captures FRAMES frames, calling `step` (if valid) before frame i.
func _clip(clip: String, step: Callable = Callable()) -> void:
	for i in FRAMES:
		if step.is_valid():
			await step.call(i)
		await _wait(STEP)
		await _frame(clip, i)
	print("clip ", clip)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	gs = root.get_node("GS")
	Sfx.muted = true
	await _wait(0.5)
	gs.new_game()
	main.game_running = true
	main.close_overlay()

	# 1. The town (villagers walking, buildings).
	main.show_screen("town")
	await _wait(1.0)
	main.close_overlay()
	await _clip("town")

	# Mine: open a gallery, add a miner.
	main.show_screen("mine")
	gs.coins = 400
	await _wait(0.6)
	await _clip("mine", func(i):
		if i == 8:
			main.current._open_vein()
		if i == 16:
			gs.assign_worker("mine"))
	# Forge: craft a sword then a turret.
	main.show_screen("forge")
	for r in gs.res:
		gs.res[r] = 30
	await _wait(0.6)
	await _clip("forge", func(i):
		if i == 6:
			main.current._craft("equip", "epee", 1)
		if i == 12:
			main.current._set_tab("structure")
		if i == 18:
			main.current._craft("structure", "tour", 1))

	# 2. Gacha: ten pearls at once.
	main.show_screen("hotel")
	await _wait(0.6)
	main.current._set_tab("gacha")
	gs.pearls = 10
	await _wait(0.3)
	await _clip("gacha", func(i):
		if i == 2:
			main.current._pull_many("pearl", 10))

	# 3. Fusion: three archers become one with two stars.
	for k in 3:
		gs.add_unit("archer")
	main.current._set_tab("fusion")
	await _wait(0.4)
	await _clip("fusion", func(i):
		if i == 10:
			main.current._merge("archer", 1))

	# 4. Placing the defence: units drop on the grid one by one.
	main.show_screen("porte")
	await _wait(0.6)
	gs.clear_formation()
	gs.auto_place()
	var plan: Array = []
	for zone in gs.formation:
		for idx in gs.formation[zone].size():
			if gs.formation[zone][idx] != null:
				plan.append([zone, idx, gs.formation[zone][idx]])
	gs.clear_formation()
	await _wait(0.4)
	await _clip("prep", func(i):
		var k: int = i / 2
		if i % 2 == 0 and k < plan.size():
			var p: Array = plan[k]
			gs.formation[p[0]][p[1]] = p[2]
			gs.changed.emit())

	# 5. A fight.
	main.current._start_battle()
	await _wait(3.0)
	await _clip("battle")

	# 6. The undead, shields and a lightning storm.
	main.show_screen("town")
	await _wait(0.3)
	gs.turn = 14
	var strong: Array = []
	for t in ["chevalier", "chevalier", "mage", "sorcier", "heros", "archer"]:
		var u: Dictionary = gs.add_unit(t)
		u["level"] = 3
		strong.append(u["id"])
	gs.auto_place()
	main.show_screen("porte")
	await _wait(0.6)
	var c: Control = main.current
	var list: Array = []
	for t in ["squelette", "squelette_bouclier", "vampire", "squelette", "necromancien", "squelette_bouclier", "squelette", "vampire",
			"squelette", "squelette_bouclier", "squelette", "vampire", "necromancien", "squelette"]:
		list.append({"type": t, "boss": false, "element": "bois"})
	c.waves = [{"element": "bois", "enemies": list, "faction": "undead", "role": "Assaut", "event": "orage"}]
	c._start_battle()
	await _wait(2.5)
	await _clip("undead")

	# The tower: a floor assault with its own camera.
	main.show_screen("town")
	await _wait(0.3)
	gs.tower_floor = 6
	gs.tower_tried_turn = 0
	main.open_tower()
	await _wait(0.6)
	gs.auto_place()
	main.current._start_battle()
	await _wait(2.0)
	await _clip("tower")

	# 7. Talents: souls bought into the tree.
	main.show_screen("hotel")
	await _wait(0.4)
	gs.souls = 400
	main.current._set_tab("combat")
	await _wait(0.6)
	var buys := ["porte", "porte", "slots_mur", "slots_champ", "epines", "for_archer", "for_chevalier", "veterans"]
	await _clip("talents", func(i):
		var tree: Node = null
		for n in main.current.body.get_children():
			if n.has_method("node_pos"):
				tree = n
		if tree and i % 3 == 0 and i / 3 < buys.size():
			tree.selected = buys[i / 3]
			tree._buy())

	# 8. A boss.
	main.show_screen("town")
	await _wait(0.3)
	for id in strong:
		gs.lose_unit(id)
	gs.auto_place()
	gs.turn = 5
	main.show_screen("porte")
	await _wait(0.6)
	c = main.current
	c.waves = [{"element": "feu", "enemies": [{"type": "gobelin", "boss": false, "element": "feu"},
		{"type": "gobelin", "boss": false, "element": "feu"}, {"type": "roi_gobelin", "boss": true, "element": "feu"}],
		"faction": "green", "role": "Boss", "event": "", "boss": "roi_gobelin"}]
	c._start_battle()
	await _wait(1.2)
	await _clip("boss")
	print("GUIDE DONE")
	quit()
