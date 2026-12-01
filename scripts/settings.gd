class_name Settings
## Player options, saved to user://settings.cfg.

const PATH := "user://settings.cfg"
static var music_volume := 0.7
static var sfx_volume := 0.8
static var fullscreen := false
static var music_on := true
static var sfx_on := true
static var tutorial_seen := false
static var guide_each_game := true
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	music_volume = cf.get_value("audio", "music", music_volume)
	sfx_volume = cf.get_value("audio", "sfx", sfx_volume)
	fullscreen = cf.get_value("video", "fullscreen", fullscreen)
	music_on = cf.get_value("audio", "music_on", music_on)
	sfx_on = cf.get_value("audio", "sfx_on", sfx_on)
	tutorial_seen = cf.get_value("game", "tutorial_seen", tutorial_seen)
	guide_each_game = cf.get_value("game", "guide_each_game", guide_each_game)
	apply_video()


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "music", music_volume)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("audio", "music_on", music_on)
	cf.set_value("audio", "sfx_on", sfx_on)
	cf.set_value("game", "tutorial_seen", tutorial_seen)
	cf.set_value("game", "guide_each_game", guide_each_game)
	cf.save(PATH)


static func apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
