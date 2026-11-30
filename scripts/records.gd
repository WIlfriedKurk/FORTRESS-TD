class_name Records
## Best results across runs, saved to user://records.cfg (shown on the title and at game over).

const PATH := "user://records.cfg"
static var enabled := false       # only the real game writes records (not the tests)
static var best_turn := 0
static var runs := 0
static var bosses := 0
static var new_best := false      # the current run beat the record
static var _loaded := false


static func load_records() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	best_turn = cf.get_value("records", "best_turn", 0)
	runs = cf.get_value("records", "runs", 0)
	bosses = cf.get_value("records", "bosses", 0)


static func save() -> void:
	if not enabled:
		return
	var cf := ConfigFile.new()
	cf.set_value("records", "best_turn", best_turn)
	cf.set_value("records", "runs", runs)
	cf.set_value("records", "bosses", bosses)
	cf.save(PATH)


## Called when a turn is reached.
static func note_turn(turn: int) -> void:
	load_records()
	if turn > best_turn:
		best_turn = turn
		new_best = true
		save()


static func note_boss() -> void:
	load_records()
	bosses += 1
	save()


static func note_run_start() -> void:
	load_records()
	runs += 1
	new_best = false
	save()
