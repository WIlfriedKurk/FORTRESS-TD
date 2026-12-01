extends SceneTree
## Plays whole runs like a typical player and reports how each turn went.
## The bot recruits with spare coins (keeping the tribute), places units on open cells,
## and spends souls on talents (slots first). godot --headless --path . --script res://tests/balance_probe.gd

const TURNS := 16
const RUNS := 4
const TALENT_PRIORITY := ["slots_champ", "slots_mur", "porte", "for_chevalier", "for_archer", "epines", "veterans",
	"for_mage", "dernier", "for_heros", "riposte", "volee", "affinite", "surcharge", "precision", "ceinturon"]


func _initialize() -> void:
	_run.call_deferred()


func _place_all(gs: Node) -> void:
	for u in gs.units:
		if u["job"] != "" or gs.is_placed("unit", u["id"]):
			continue
		var ranged: bool = Data.UNIT_TYPES[u["type"]]["ranged"]
		for zone in (["wall", "field"] if ranged else ["field"]):
			var placed := false
			for i in [7, 6, 8, 4, 3, 5, 1, 0, 2]:
				if gs.slot_open(zone, i) and gs.formation[zone][i] == null:
					gs.formation[zone][i] = {"kind": "unit", "id": u["id"]}
					placed = true
					break
			if placed:
				break


func _buy_talents(gs: Node) -> void:
	var bought := true
	while bought:
		bought = false
		for k in TALENT_PRIORITY:
			var n := Data.talent_node(k)
			if gs.buy_talent(k, n["max"]):
				bought = true
				break


func _run() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var gs: Node = root.get_node("GS")
	var survived_total := 0
	for run in RUNS:
		gs.new_game()
		var args := OS.get_cmdline_user_args()
		gs.difficulty = args[0] if not args.is_empty() else "normal"
		var line := "run %d:" % run
		var lost := 0
		for t in TURNS:
			_buy_talents(gs)
			var obj: Dictionary = gs.current_objective()
			var keep: float = obj["target"] * (0.9 if obj["deadline"] - gs.turn <= 1 else 0.5)
			while gs.coins - gs.gacha_cost() > keep:
				gs.gacha_pull()
			_place_all(gs)
			main.show_screen("porte")
			await process_frame
			var c: Control = main.current
			var dg: Dictionary = c.danger()
			var gate_before: float = c.gate_max
			c._start_battle()
			var steps := 0
			while c.phase in ["battle", "won"] and steps < 30000:
				c._process(0.05)
				steps += 1
			lost += c.fallen.size()
			var lv := 0
			for u in gs.units:
				lv = maxi(lv, u.get("level", 1))
			line += " t%d=%d%s" % [t + 1, int(c.gate_hp), ("x%d" % c.fallen.size()) if c.fallen.size() > 0 else ""]
			print("DANGER ratio=%.2f label=%s gate=%d/%d fallen=%d lost=%s" % [dg["ratio"], dg["label"], int(c.gate_hp), int(gate_before), c.fallen.size(), str(gs.is_over)])
			if gs.is_over:
				line += " PERDU au tour %d" % gs.turn
				break
			survived_total += 1
		line += " | pertes=%d unités=%d niv_max=%d âmes=%d talents=%s" % [lost, gs.units.size(),
			gs.units.map(func(u): return u.get("level", 1)).max(), gs.souls, str(gs.talents)]
		print(line)
	print("PROBE turns survived %d / %d" % [survived_total, RUNS * TURNS])
	quit(0)
