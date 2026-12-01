extends Control
## Accueil: the 3D castle at a dark-fantasy sunset (embers, torchlight, slow camera drift),
## the styled HOLD THE FORTRESS title, and the main menu.

var main: Control
var time := 0.0
var view := {}
var cam: Camera3D
var title_big: Label
var title_small: Label
var sound_btn: Button


func _ready() -> void:
	view = World3D_Kit.make_view(self, Vector2i(1280, 720), "title")
	cam = view["camera"]
	World3D_Kit.setup_camera(cam, 80.0, 40.0, Vector3(0, 10, 7))
	var scene := World3D_Kit.load_model("res://assets/models/title.glb")
	(view["root"] as Node3D).add_child(scene)
	World3D_Kit.dress_ground(scene, ["ground", "hill"])
	World3D_Kit.add_fire_lights(scene, 10)
	World3D_Kit.embers(view["root"], World3D_Kit.to_godot(Vector3(0, 8, 2)), Vector3(22, 3, 8), 110)
	# Vignette for mood.
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; void fragment(){ vec2 d = UV - 0.5; COLOR = vec4(0.03,0.01,0.04, smoothstep(0.35, 0.85, length(d * vec2(1.2, 1.0))) * 0.75); }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	vig.material = sm
	add_child(vig)
	_build_title()
	var menu := UI.vbox(12)
	menu.position = Vector2(490, 420)
	menu.custom_minimum_size = Vector2(300, 0)
	add_child(menu)
	if can_continue():
		menu.position.y = 396
		var cont := UI.button("Continuer", _continue, UI.ACCENT, 24)
		cont.custom_minimum_size = Vector2(300, 58)
		var summary: Dictionary = GS.save_summary() if not main.game_running else {"turn": GS.turn, "units": GS.units.size()}
		cont.tooltip_text = "Reprendre la partie (tour %d, %d unités)  -  Entrée" % [summary.get("turn", 1), summary.get("units", 0)]
		menu.add_child(cont)
	var play := UI.button("Nouvelle partie", _new_game, UI.PANEL_LIGHT if can_continue() else UI.ACCENT, 22 if can_continue() else 24)
	play.custom_minimum_size = Vector2(300, 50 if can_continue() else 58)
	if not can_continue():
		play.tooltip_text = "Entrée"
	new_btn = play
	menu.add_child(play)
	var row := UI.hbox(12)
	var opt: Button = main.icon_button(Art.icon("gear"), "Options", main.open_options, 26, UI.PANEL_LIGHT, 18)
	opt.custom_minimum_size = Vector2(194, 50)
	row.add_child(opt)
	sound_btn = main.icon_button(Art.icon("speaker_off" if Sfx.muted else "speaker"), "", _toggle_sound, 28)
	sound_btn.custom_minimum_size = Vector2(94, 50)
	sound_btn.tooltip_text = "Son"
	row.add_child(sound_btn)
	menu.add_child(row)
	var dl: Button = main.icon_button(Art.icon("hourglass"), "Nouveautés", _open_devlog, 26, UI.PANEL_LIGHT, 18)
	dl.custom_minimum_size = Vector2(300, 46)
	menu.add_child(dl)
	if Records.best_turn > 0:
		var rec := UI.label("Record : tour %d   |   %d partie(s)   |   %d boss vaincus" % [Records.best_turn, Records.runs, Records.bosses],
			15, UI.TEXT_DIM)
		rec.position = Vector2(20, 684)
		add_child(rec)
	var ver := UI.label("Version " + Devlog.VERSION, 16, UI.TEXT)
	ver.position = Vector2(1120, 684)
	add_child(ver)
	var quit := UI.button("Quitter", func(): get_tree().quit(), UI.PANEL_LIGHT, 18)
	quit.custom_minimum_size = Vector2(300, 46)
	menu.add_child(quit)
	# Very first launch of the real game: the illustrated guide.
	if GS.save_enabled and not Settings.tutorial_seen and not main.overlay_open:
		main.open_tutorial.call_deferred()
	# New version on GitHub: banner + one popup per launch.
	if Updater.done:
		_show_update.call_deferred()
	elif main.updater:
		main.updater.checked.connect(_show_update)


func _show_update() -> void:
	if not Updater.available or not is_inside_tree():
		return
	var banner := UI.panel(UI.PANEL_DARK, UI.ACCENT, 10)
	banner.position = Vector2(930, 20)
	var h := UI.hbox(10)
	banner.add_child(h)
	h.add_child(UI.label("Version %s disponible !" % Updater.latest, 16, UI.ACCENT))
	var b := UI.button("Télécharger", _download, UI.GOOD, 15)
	b.tooltip_text = "Ouvre le téléchargement de la nouvelle version dans ton navigateur."
	h.add_child(b)
	add_child(banner)
	if not Updater.asked and not main.overlay_open:
		Updater.asked = true
		_ask_update()


func _ask_update() -> void:
	var v := UI.vbox(12)
	v.custom_minimum_size = Vector2(560, 0)
	v.add_child(UI.label("Une nouvelle version du jeu est sortie : %s (tu as la %s)." % [Updater.latest, Devlog.VERSION], 18, UI.ACCENT))
	var n := Updater.notes.strip_edges()
	if n != "":
		var l := UI.label(n.left(600), 14, UI.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 540
		v.add_child(l)
	var tip := UI.label("Télécharge le nouvel exe et remplace l'ancien. Ta sauvegarde et tes records sont conservés.", 13, UI.TEXT_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 540
	v.add_child(tip)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var dl := UI.button("Télécharger", _download, UI.GOOD, 18)
	dl.custom_minimum_size = Vector2(200, 46)
	row.add_child(dl)
	var later := UI.button("Plus tard", main.close_overlay, UI.PANEL_LIGHT, 18)
	later.custom_minimum_size = Vector2(160, 46)
	row.add_child(later)
	v.add_child(row)
	main.open_overlay("MISE À JOUR", v)


func _download() -> void:
	Sfx.play("click")
	Updater.open_download()
	if main.overlay_open:
		main.close_overlay()


## "HOLD THE" over a huge "FORTRESS": gold gradient with a moving shine, dark outline and drop shadow.
func _build_title() -> void:
	var shader: Shader = load("res://assets/title_gold.gdshader")
	title_small = _title_label("HOLD THE", 46, Vector2(0, 34), 70.0, shader)
	title_big = _title_label("FORTRESS", 104, Vector2(0, 82), 140.0, shader)
	var sub := UI.label("Défends la porte, fais tourner la ville, paie le tribut à temps.", 20, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(0, 224)
	sub.size = Vector2(1280, 30)
	add_child(sub)


func _title_label(text: String, size_px: int, pos: Vector2, h: float, shader: Shader) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(1280, h)
	l.add_theme_font_override("font", UI.title_font())
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("#1a0a10"))
	l.add_theme_constant_override("outline_size", int(size_px * 0.2))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", int(size_px * 0.09))
	l.add_theme_constant_override("shadow_outline_size", int(size_px * 0.2))
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("height", h)
	m.set_shader_parameter("width", 1280.0)
	l.material = m
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _process(delta: float) -> void:
	time += delta
	if cam:
		World3D_Kit.setup_camera(cam, 80.0 + sin(time * 0.2) * 1.5, 40.0, Vector3(sin(time * 0.12) * 1.5, 10, 7))
	if title_big:
		title_big.position.y = 82 + roundf(sin(time * 1.4) * 3.0)
		title_small.position.y = 34 + roundf(sin(time * 1.4 + 0.6) * 2.0)


func _toggle_sound() -> void:
	Sfx.toggle_mute()
	var ic := sound_btn.find_children("*", "TextureRect", true, false)
	if not ic.is_empty():
		(ic[0] as TextureRect).texture = Art.icon("speaker_off" if Sfx.muted else "speaker")


func can_continue() -> bool:
	return (main.game_running and not GS.is_over) or GS.has_save()


## Entrée / Espace on the title screen.
func primary_action() -> void:
	if can_continue():
		_continue()
	else:
		_new_game()


func _continue() -> void:
	if not main.game_running:
		if not GS.load_game():
			Sfx.play("error")
			return
		main.game_running = true
	Sfx.play("click")
	main.show_screen("town")


var confirm_new := false
var new_btn: Button


func _new_game() -> void:
	# Starting over erases the save: ask once.
	if can_continue() and not confirm_new:
		confirm_new = true
		Sfx.play("click")
		if new_btn:
			new_btn.text = "Écraser la sauvegarde ?"
		return
	_choose_difficulty()


## A new game starts with the choice of difficulty.
func _choose_difficulty() -> void:
	var v := UI.vbox(12)
	v.custom_minimum_size = Vector2(560, 0)
	v.add_child(UI.label("Choisis la difficulté de cette partie :", 18, UI.TEXT))
	for k in Data.DIFFICULTIES:
		var d: Dictionary = Data.DIFFICULTIES[k]
		var row := UI.hbox(12)
		var b := UI.button(d["name"], _start_game.bind(k), UI.ACCENT if k == "normal" else UI.PANEL_LIGHT, 20)
		b.custom_minimum_size = Vector2(180, 50)
		row.add_child(b)
		var l := UI.label(d["desc"], 14, UI.TEXT_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 340
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		v.add_child(row)
	main.open_overlay("NOUVELLE PARTIE", v)


func _start_game(level: String) -> void:
	main.close_overlay()
	Sfx.play("horn")
	GS.new_game()
	GS.difficulty = level
	main.game_running = true
	Records.note_run_start()
	GS.save_game()
	main.show_screen("town")
	if not Settings.tutorial_seen or Settings.guide_each_game:
		main.open_tutorial.call_deferred()


func _open_devlog() -> void:
	var tabs_box := UI.vbox(10)
	tabs_box.custom_minimum_size = Vector2(760, 0)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(UI.header("À venir", "icons/lock", 20))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	for f in Devlog.UPCOMING:
		var card := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 10)
		card.custom_minimum_size.x = 360
		var h := UI.hbox(10)
		card.add_child(h)
		h.add_child(UI.slot(Art.tex(f[0]), "", "", 40))
		var cv := UI.vbox(0)
		cv.add_child(UI.label(f[1], 16, UI.ACCENT))
		var d := UI.label(f[2], 13, UI.TEXT_DIM)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 270
		cv.add_child(d)
		h.add_child(cv)
		grid.add_child(card)
	v.add_child(grid)
	for ver in Devlog.VERSIONS:
		var current: bool = ver["v"] == Devlog.VERSION
		v.add_child(UI.header("Version %s - %s%s" % [ver["v"], ver["title"], "  (actuelle)" if current else ""],
			"icons/check" if current else "icons/hourglass", 19))
		for line in ver["items"]:
			var l := UI.label("  -  " + line, 15, UI.TEXT)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 720
			v.add_child(l)
	tabs_box.add_child(scroll)
	main.open_overlay("DEVLOG", tabs_box)
