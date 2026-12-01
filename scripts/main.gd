extends Control
## Root: permanent wooden top HUD + one active screen + overlay panels + sound.

const SCREENS := {
	"title": preload("res://scripts/screens/title_screen.gd"),
	"town": preload("res://scripts/screens/town_screen.gd"),
	"mine": preload("res://scripts/screens/resource_screen.gd"),
	"scierie": preload("res://scripts/screens/resource_screen.gd"),
	"forge": preload("res://scripts/screens/forge_screen.gd"),
	"hotel": preload("res://scripts/screens/townhall_screen.gd"),
	"porte": preload("res://scripts/screens/combat_screen.gd"),
	"tour": preload("res://scripts/screens/combat_screen.gd"),
}
const HUD_HEIGHT := 64

var hud: PanelContainer
var hud_turn: Label
var hud_coins: Label
var hud_souls: Label
var hud_pearls: Label
var hud_prod: GridContainer
var tut_page := 0
var ledger_panel: PanelContainer
var hud_obj: Label
var hud_obj_bar: ProgressBar
var mute_btn: Button
var screen_root: Control
var overlay_root: Control
var current: Control
var current_name := ""
var fade: ColorRect
var shown := {"coins": -1.0, "souls": -1.0}
var overlay_open := false
var overlay_close := Callable()   # what closing the current window does (X, Échap)
var overlay_kind := ""            # "pause", "tutorial", ... to route keys
var overlay_pauses := false       # this window froze the game (pause menu, any window during a fight)
var game_running := false         # a run is in progress (the title shows "Continuer")
var pause_label: PanelContainer
var save_dirty := false
var save_timer := 0.0

## Keyboard shortcuts, shown in the pause menu ("Raccourcis").
const SHORTCUTS := [
	["Échap", "Fermer la fenêtre, revenir à la ville, ou ouvrir le menu pause"],
	["Retour", "Revenir à la ville"],
	["V  M  S  F  H  P", "Ville, Mine, Scierie, Forge, Hôtel de ville, Porte"],
	["T  /  G", "Talents  /  Invocations"],
	["C  /  I  /  E", "Citoyens  /  Inventaire  /  La tour"],
	["Tab", "Onglet suivant (Maj + Tab : précédent)"],
	["Espace / Entrée", "Porte : lancer le combat, puis pause  |  Invocations : invoquer"],
	["1  2  3  4", "Vitesse du combat"],
	["A", "Porte : placement automatique des défenseurs"],
	["F1", "Aide de l'écran"],
	["N", "Couper / remettre le son"],
	["F11", "Plein écran"],
]
const SCREEN_KEYS := {KEY_V: "town", KEY_M: "mine", KEY_S: "scierie", KEY_F: "forge", KEY_H: "hotel", KEY_P: "porte"}
const HELP_OF := {"town": "ville", "mine": "mine", "scierie": "scierie", "forge": "forge", "hotel": "taverne",
	"porte": "porte", "tour": "tour"}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Pixel art everywhere: every child inherits nearest-neighbour filtering.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("Hold The Fortress")
	var th := Theme.new()
	th.default_font = UI.font()
	th.default_font_size = 16
	theme = th
	add_child(Sfx.new())
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	screen_root = Control.new()
	screen_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_root.offset_top = HUD_HEIGHT
	screen_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(screen_root)

	_build_hud()

	overlay_root = Control.new()
	overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay_root)

	fade = ColorRect.new()
	fade.color = Color(0.05, 0.03, 0.02, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)

	_build_pause_label()
	# Only the real game saves (the test scripts build this scene by hand).
	var real_game := get_tree().current_scene == self
	GS.save_enabled = real_game
	Records.enabled = real_game
	Records.load_records()
	if real_game and not Updater.done:
		updater = Updater.new()
		add_child(updater)
	GS.changed.connect(_refresh_hud)
	GS.changed.connect(func(): save_dirty = true)
	GS.game_over.connect(_on_game_over)
	GS.achievement.connect(_toast_achievement)
	show_screen("title")


var updater: Updater


func _build_hud() -> void:
	hud = PanelContainer.new()
	var sb := UI.wood(false, 8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	hud.add_theme_stylebox_override("panel", sb)
	hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud.custom_minimum_size.y = HUD_HEIGHT
	add_child(hud)
	var row := UI.hbox(12)
	hud.add_child(row)
	hud_turn = UI.label("", 24)
	hud_coins = UI.label("", 24, UI.ACCENT)
	hud_souls = UI.label("", 24, Color("#c8b8ff"))
	row.add_child(_hud_cell(Art.icon("hourglass"), "TOUR", hud_turn))
	var coin_cell := _hud_cell(Art.icon("coin"), "PIÈCES", hud_coins)
	coin_cell.mouse_filter = Control.MOUSE_FILTER_STOP
	coin_cell.mouse_default_cursor_shape = Control.CURSOR_HELP
	coin_cell.mouse_entered.connect(_show_ledger.bind(coin_cell))
	coin_cell.mouse_exited.connect(_hide_ledger)
	row.add_child(coin_cell)
	row.add_child(_hud_cell(Art.icon("soul"), "ÂMES", hud_souls))
	hud_pearls = UI.label("", 24, Color("#f0e0f8"))
	var pc := _hud_cell(Art.icon("pearl"), "PERLES", hud_pearls)
	pc.tooltip_text = "Perles : une invocation gratuite chacune. Invocations offertes : une par tribut payé."
	row.add_child(pc)
	# Resources gained per turn (last turn's real production; tooltip shows the estimate).
	var prod_cell := UI.hbox(4)
	prod_cell.mouse_filter = Control.MOUSE_FILTER_STOP
	prod_cell.mouse_default_cursor_shape = Control.CURSOR_HELP
	var pv := UI.vbox(-2)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(UI.label("PAR TOUR", 12, UI.TEXT_DIM))
	hud_prod = GridContainer.new()
	hud_prod.columns = 3
	hud_prod.add_theme_constant_override("h_separation", 10)
	hud_prod.add_theme_constant_override("v_separation", -6)
	hud_prod.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(hud_prod)
	prod_cell.add_child(pv)
	prod_cell.mouse_entered.connect(_show_production.bind(prod_cell))
	prod_cell.mouse_exited.connect(_hide_ledger)
	row.add_child(prod_cell)
	var obj := UI.vbox(2)
	obj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_obj = UI.label("", 15, UI.TEXT)
	hud_obj_bar = UI.bar(0, 1, Color("#e8b030"), 300, 16)
	hud_obj_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obj.add_child(hud_obj)
	obj.add_child(hud_obj_bar)
	row.add_child(obj)
	mute_btn = icon_button(Art.icon("speaker"), "", _toggle_mute, 28)
	mute_btn.custom_minimum_size = Vector2(52, 44)
	mute_btn.tooltip_text = "Couper / remettre le son (N)"
	row.add_child(mute_btn)
	var opt := icon_button(Art.icon("gear"), "", open_pause, 28)
	opt.custom_minimum_size = Vector2(52, 44)
	opt.tooltip_text = "Menu (Échap)"
	row.add_child(opt)


func _hud_cell(t: Texture2D, title: String, value: Label) -> Control:
	var h := UI.hbox(6)
	h.custom_minimum_size.x = 100
	var ic := Art.rect(t, 40)
	h.add_child(ic)
	var v := UI.vbox(-4)
	v.add_child(UI.label(title, 12, UI.TEXT_DIM))
	v.add_child(value)
	h.add_child(v)
	return h


func _toggle_mute() -> void:
	Sfx.toggle_mute()
	var ic := mute_btn.find_children("*", "TextureRect", true, false)
	if not ic.is_empty():
		(ic[0] as TextureRect).texture = Art.icon("speaker_off" if Sfx.muted else "speaker")
	mute_btn.tooltip_text = ("Remettre le son" if Sfx.muted else "Couper le son") + " (N)"


func _refresh_hud() -> void:
	hud_turn.text = str(GS.turn)
	_fill_hud_production()
	hud_pearls.text = "%d" % GS.pearls + ("  +%d offerte" % GS.free_pulls if GS.free_pulls > 0 else "")
	_count("coins", hud_coins, GS.coins)
	_count("souls", hud_souls, GS.souls)
	var o := GS.current_objective()
	var left: int = o["deadline"] - GS.turn
	hud_obj.text = "OBJECTIF : %d pièces avant la fin du tour %d   (%s)" % [o["target"], o["deadline"],
		"dernier tour !" if left == 0 else "%d tour(s) restant(s)" % (left + 1)]
	hud_obj_bar.max_value = o["target"]
	hud_obj_bar.value = min(GS.coins, o["target"])


## Hovering the coins shows where they came from and where they went (this turn and the last one).
func _show_ledger(anchor: Control) -> void:
	_hide_ledger()
	ledger_panel = UI.panel(UI.PANEL, Color.TRANSPARENT, 14)
	ledger_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ledger_panel.custom_minimum_size.x = 380
	var v := UI.vbox(6)
	ledger_panel.add_child(v)
	v.add_child(UI.icon_label(Art.icon("coin"), "Trésor : %d pièces" % GS.coins, 18, UI.ACCENT, 28))
	for pair in [[GS.turn, "Ce tour (%d)" % GS.turn], [GS.turn - 1, "Tour précédent (%d)" % (GS.turn - 1)]]:
		if pair[0] < 1:
			continue
		var s := GS.ledger_summary(pair[0])
		var gain := 0
		var spend := 0
		for k in s["gains"]:
			gain += s["gains"][k]
		for k in s["spend"]:
			spend += s["spend"][k]
		var head := UI.hbox(10)
		var hl := UI.label(pair[1], 15, UI.TEXT)
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hl)
		head.add_child(UI.label("+%d" % gain, 15, UI.GOOD))
		head.add_child(UI.label("%d" % spend, 15, UI.BAD))
		v.add_child(UI.divider())
		v.add_child(head)
		if gain == 0 and spend == 0:
			v.add_child(UI.label("  Aucun mouvement", 13, UI.TEXT_DIM))
		for k in s["gains"]:
			v.add_child(_ledger_line(k, s["gains"][k]))
		for k in s["spend"]:
			v.add_child(_ledger_line(k, s["spend"][k]))
	var o := GS.current_objective()
	v.add_child(UI.divider())
	v.add_child(UI.label("Tribut : %d pièces à la fin du tour %d" % [o["target"], o["deadline"]], 13, UI.TEXT_DIM))
	add_child(ledger_panel)
	ledger_panel.position = Vector2(anchor.global_position.x, HUD_HEIGHT + 4)


func _fill_hud_production() -> void:
	if hud_prod == null:
		return
	UI.clear(hud_prod)
	var est := GS.expected_production()
	for r in ["pierre", "fer", "diamant", "chene", "bouleau", "multicolore"]:
		var n: int = GS.last_production.get(r, 0)
		var shown := n if not GS.last_production.is_empty() else roundi(est.get(r, 0.0))
		var il := UI.icon_label(Art.resource(r), "+%d" % shown, 15, UI.GOOD if shown > 0 else UI.TEXT_DIM, 24)
		il.add_theme_constant_override("separation", 3)
		il.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_prod.add_child(il)


## Hovering the production shows last turn's real gains, the estimate for next turn and the stock.
func _show_production(anchor: Control) -> void:
	_hide_ledger()
	ledger_panel = UI.panel(UI.PANEL, Color.TRANSPARENT, 14)
	ledger_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ledger_panel.custom_minimum_size.x = 360
	var v := UI.vbox(6)
	ledger_panel.add_child(v)
	v.add_child(UI.header("Ressources par tour", "icons/hourglass"))
	var est := GS.expected_production()
	var head := UI.hbox(8)
	for txt in [["Ressource", 130], ["Dernier tour", 90], ["Estimé", 70], ["Stock", 60]]:
		var l := UI.label(txt[0], 12, UI.TEXT_DIM)
		l.custom_minimum_size.x = txt[1]
		head.add_child(l)
	v.add_child(head)
	for r in Data.RES_NAMES:
		var h := UI.hbox(8)
		var name_l := UI.icon_label(Art.resource(r), Data.RES_NAMES[r], 14, UI.TEXT, 20)
		name_l.custom_minimum_size.x = 130
		h.add_child(name_l)
		var last: int = GS.last_production.get(r, 0)
		for cell in [["+%d" % last, 90, UI.GOOD if last > 0 else UI.TEXT_DIM], ["+%.1f" % est.get(r, 0.0), 70, UI.TEXT],
				[str(GS.res[r]), 60, UI.ACCENT]]:
			var l2 := UI.label(cell[0], 14, cell[2])
			l2.custom_minimum_size.x = cell[1]
			h.add_child(l2)
		v.add_child(h)
	v.add_child(UI.divider())
	v.add_child(UI.label("Affecte des ouvriers à la MINE et à la SCIERIE pour produire plus.", 12, UI.TEXT_DIM))
	add_child(ledger_panel)
	ledger_panel.position = Vector2(minf(anchor.global_position.x, 1280 - 380), HUD_HEIGHT + 4)


func _ledger_line(label: String, amount: int) -> HBoxContainer:
	var h := UI.hbox(8)
	var l := UI.label("   " + label, 13, UI.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UI.label(("+%d" if amount > 0 else "%d") % amount, 13, UI.GOOD if amount > 0 else UI.BAD))
	return h


func _hide_ledger() -> void:
	if ledger_panel and is_instance_valid(ledger_panel):
		ledger_panel.queue_free()
	ledger_panel = null


## HUD numbers roll toward their new value and the label pops.
func _count(key: String, label: Label, target: int) -> void:
	if shown[key] < 0.0 or not is_inside_tree():
		shown[key] = float(target)
		label.text = str(target)
		return
	if roundi(shown[key]) == target:
		return
	var up: bool = target > shown[key]
	var tw := create_tween()
	tw.tween_method(func(v: float): shown[key] = v; label.text = str(roundi(v)), shown[key], float(target), 0.45)
	label.pivot_offset = label.size / 2.0
	var tw2 := create_tween()
	label.modulate = Color(1.6, 1.5, 0.9) if up else Color(1.5, 0.7, 0.7)
	tw2.tween_property(label, "scale", Vector2(1.3, 1.3), 0.08)
	tw2.tween_property(label, "scale", Vector2.ONE, 0.2)
	tw2.parallel().tween_property(label, "modulate", Color.WHITE, 0.3)


func show_screen(screen: String) -> void:
	# Leaving during an invocation reveals it first (the draw is already paid): press again to leave.
	if current and is_instance_valid(current) and screen != current_name and current.has_method("is_animating") 			and current.is_animating():
		current.skip_animation()
		return
	# Quick fade from dark into the new screen.
	if fade and is_inside_tree():
		fade.color.a = 0.85
		var tw := create_tween()
		tw.tween_property(fade, "color:a", 0.0, 0.28)
	close_overlay()
	_hide_ledger()
	set_battle_pause(false)
	if current and is_instance_valid(current):
		_retire_screen(current)
	current_name = screen
	current = Control.new()
	current.set_script(SCREENS[screen])
	current.set_anchors_preset(Control.PRESET_FULL_RECT)
	current.set("main", self)
	if screen == "mine" or screen == "scierie":
		current.set("building", screen)
	if screen == "tour":
		current.set("mode", "tower")
	screen_root.add_child(current)
	hud.visible = screen != "title"
	screen_root.offset_top = 0 if screen == "title" else HUD_HEIGHT
	if screen != "porte" and screen != "tour":
		Sfx.music_play("music_town")
	if mute_btn:
		var ic := mute_btn.find_children("*", "TextureRect", true, false)
		if not ic.is_empty():
			(ic[0] as TextureRect).texture = Art.icon("speaker_off" if Sfx.muted else "speaker")
	_refresh_hud()


## Takes the old screen out of play right away (no more _process, input, signals or 3D rendering),
## then frees it at the end of the frame. Freeing a screen while its own button callback or its
## SubViewport is still running is what made screen changes crash.
func _retire_screen(old: Control) -> void:
	old.process_mode = Node.PROCESS_MODE_DISABLED
	old.visible = false
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in GS.changed.get_connections():
		var cb: Callable = c["callable"]
		var obj := cb.get_object()
		if obj and (obj == old or (obj is Node and old.is_ancestor_of(obj))):
			GS.changed.disconnect(cb)
	for vp in old.find_children("*", "SubViewport", true, false):
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	old.queue_free()


## Wooden button with a sprite on the left of its text.
func icon_button(t: Texture2D, text: String, callback: Callable, icon_px: float = 36.0,
		color: Color = UI.PANEL_LIGHT, size: int = 20) -> Button:
	var b := UI.button("", callback, color, size)
	var h := UI.hbox(8)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Art.rect(t, icon_px)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	if text != "":
		var l := UI.label(text, size, Color("#3a2408") if color.is_equal_approx(UI.ACCENT) else UI.TEXT)
		if color.is_equal_approx(UI.ACCENT):
			l.add_theme_constant_override("outline_size", 0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
	b.add_child(h)
	return b


# --- Overlays (CITOYEN / INVENTAIRE / reports) -----------------------------------------------
func close_overlay() -> void:
	UI.clear(overlay_root)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_open = false
	overlay_close = Callable()
	if overlay_pauses:
		overlay_pauses = false
		get_tree().paused = pause_label.visible
	overlay_kind = ""


## Shows `content` in a centered wooden window with a close button.
func open_overlay(title: String, content: Control, on_close: Callable = Callable(), kind: String = "") -> void:
	close_overlay()
	overlay_open = true
	overlay_close = on_close
	overlay_kind = kind
	if _in_battle() or kind == "pause":
		# Any window opened during a fight freezes it (options, help, shortcuts...).
		overlay_pauses = true
		get_tree().paused = true
	overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.add_child(center)
	var win := UI.panel(UI.PANEL, UI.ACCENT, 22)
	center.add_child(win)
	var v := UI.vbox(12)
	win.add_child(v)
	var head := UI.hbox(12)
	var t := UI.label(title, 26, UI.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := UI.button("X", _close_and_call.bind(on_close), UI.BAD, 18)
	close.custom_minimum_size = Vector2(44, 40)
	close.tooltip_text = "Fermer (Echap)"
	head.add_child(close)
	v.add_child(head)
	v.add_child(UI.divider())
	v.add_child(content)
	# Pop-in animation.
	Sfx.play("place", -8.0)
	win.modulate.a = 0.0
	win.scale = Vector2(0.88, 0.88)
	win.resized.connect(func(): win.pivot_offset = win.size / 2.0)
	var tw := win.create_tween().set_parallel(true)
	tw.tween_property(win, "modulate:a", 1.0, 0.15)
	tw.tween_property(win, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.2)


# --- Saving ------------------------------------------------------------------------------
## Autosave shortly after any change, but never in the middle of a fight.
func _process(delta: float) -> void:
	if not save_dirty or not game_running or _in_battle():
		return
	save_timer += delta
	if save_timer >= 1.0:
		save_timer = 0.0
		save_dirty = false
		GS.save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and game_running and not _in_battle():
		GS.save_game()


# --- Keyboard ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if _handle_key(k):
		get_viewport().set_input_as_handled()


## Digit 1-9 from the top row (any keyboard layout) or the numpad; -1 otherwise.
static func key_digit(k: InputEventKey) -> int:
	if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9:
		return k.physical_keycode - KEY_0
	if k.keycode >= KEY_KP_1 and k.keycode <= KEY_KP_9:
		return k.keycode - KEY_KP_0
	return -1


func _in_battle() -> bool:
	return current_name in ["porte", "tour"] and current and current.get("phase") in ["battle", "won"]


func _handle_key(k: InputEventKey) -> bool:
	var code := k.keycode
	if code == KEY_ESCAPE or code == KEY_BACKSPACE:
		return _on_back(code == KEY_ESCAPE)
	if code == KEY_F11:
		Settings.fullscreen = not Settings.fullscreen
		Settings.apply_video()
		Settings.save()
		return true
	if overlay_open:
		if overlay_kind == "tutorial":
			if code == KEY_LEFT and tut_page > 0:
				open_tutorial(tut_page - 1)
				return true
			if code in [KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				if tut_page < Help.TUTORIAL.size() - 1:
					open_tutorial(tut_page + 1)
				else:
					_end_tutorial()
				return true
		elif code in [KEY_ENTER, KEY_KP_ENTER]:
			_close_and_call(overlay_close)
			return true
		return false
	if current_name == "title":
		if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and current.has_method("primary_action"):
			current.primary_action()
			return true
		return false
	# The current screen gets the first look (combat, gacha, tabs...).
	if current and current.has_method("handle_key") and current.handle_key(k):
		return true
	if code == KEY_N:
		_toggle_mute()
		return true
	if code == KEY_F1:
		open_help(_help_section())
		return true
	if _in_battle():
		return false
	if SCREEN_KEYS.has(code):
		_go(SCREEN_KEYS[code])
		return true
	match code:
		KEY_T:
			_go("hotel", "combat")
			return true
		KEY_G:
			_go("hotel", "gacha")
			return true
		KEY_C:
			open_citizens()
			return true
		KEY_I:
			open_chest()
			return true
		KEY_E:
			open_tower()
			return true
	return false


## Goes to a screen (and optionally one of its tabs) unless we are already there.
func _go(screen: String, tab: String = "") -> void:
	if current_name != screen:
		Sfx.play("click")
		show_screen(screen)
	if tab != "" and current.has_method("_set_tab") and current.get("tab") != tab:
		current._set_tab(tab)


func _help_section() -> String:
	if current_name == "hotel" and current.get("tab") != "gacha":
		return "talents"
	return HELP_OF.get(current_name, "ville")


## Échap / Retour: close the window, else step back toward the town, else open the pause menu.
func _on_back(is_escape: bool) -> bool:
	if overlay_open:
		_close_and_call(overlay_close)
		return true
	if current_name == "title":
		return false
	if _in_battle():
		if is_escape:
			open_pause()
		return true
	if current_name != "town":
		Sfx.play("click")
		show_screen("town")
		return true
	if is_escape:
		open_pause()
		return true
	return false


# --- Pause ------------------------------------------------------------------------------
func _build_pause_label() -> void:
	pause_label = UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 14)
	var l := UI.label("PAUSE  -  Espace pour reprendre", 22, UI.ACCENT)
	l.add_theme_font_override("font", UI.title_font())
	pause_label.add_child(l)
	pause_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_label.visible = false
	add_child(pause_label)
	pause_label.position = Vector2(440, 330)


## Space during a battle: freeze everything except the HUD and windows.
func set_battle_pause(on: bool) -> void:
	if pause_label == null:
		return
	pause_label.visible = on
	get_tree().paused = on or overlay_pauses
	if on:
		pause_label.reset_size()
		pause_label.position = Vector2((1280 - pause_label.size.x) / 2.0, 330)


func toggle_battle_pause() -> void:
	set_battle_pause(not pause_label.visible)
	Sfx.play("click")


func open_pause() -> void:
	var v := UI.vbox(10)
	v.custom_minimum_size.x = 360
	var in_battle := _in_battle()
	if in_battle:
		v.add_child(UI.label("Le combat est en pause.", 15, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var items := [
		["Reprendre", close_overlay, UI.ACCENT, true, ""],
		["Options", open_options, UI.PANEL_LIGHT, true, ""],
		["Raccourcis clavier", open_shortcuts, UI.PANEL_LIGHT, true, ""],
		["Aide de cet écran", open_help.bind(_help_section()), UI.PANEL_LIGHT, true, ""],
		["Guide illustré", open_tutorial, UI.PANEL_LIGHT, true, ""],
		["Succès (%d/%d)" % [GS.achievements.size(), Data.ACHIEVEMENTS.size()], open_achievements, UI.PANEL_LIGHT, true, ""],
		["Menu principal", _to_title, UI.PANEL_LIGHT, not in_battle, "Termine d'abord le combat."],
		["Quitter le jeu", _quit, UI.BAD, true, ""],
	]
	for it in items:
		var b := UI.button(it[0], it[1], it[2], 18, it[3])
		b.custom_minimum_size = Vector2(360, 46)
		if not it[3]:
			b.tooltip_text = it[4]
		v.add_child(b)
	v.add_child(UI.label("Sauvegarde automatique à chaque changement (hors combat).", 12, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	open_overlay("MENU", v, Callable(), "pause")


func _quit() -> void:
	if game_running and not _in_battle():
		GS.save_game()
	get_tree().quit()


func _to_title() -> void:
	GS.save_game()
	show_screen("title")


func open_shortcuts() -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	for sc in SHORTCUTS:
		var cap := PanelContainer.new()
		var sb := UI.box(Color("#1c1824"), 0, Color("#8a6a3a"), 6)
		sb.set_border_width_all(2)
		sb.border_width_bottom = 4
		sb.set_corner_radius_all(5)
		cap.add_theme_stylebox_override("panel", sb)
		cap.custom_minimum_size.x = 190
		var kl := UI.label(sc[0], 16, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
		cap.add_child(kl)
		g.add_child(cap)
		var d := UI.label(sc[1], 16)
		d.custom_minimum_size.x = 470
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(d)
	open_overlay("RACCOURCIS CLAVIER", g, open_pause)


func _close_and_call(on_close: Callable) -> void:
	close_overlay()
	if on_close.is_valid():
		on_close.call()


func open_citizens() -> void:
	var p := preload("res://scripts/panels/citizens_panel.gd").new()
	open_overlay("CITOYENS", p)


func open_tower() -> void:
	if GS.tower_done():
		Sfx.play("error")
		return
	show_screen("tour")


func open_chest() -> void:
	var p := preload("res://scripts/panels/chest_panel.gd").new()
	open_overlay("INVENTAIRE", p)


## Bottom bar with CITOYEN and INVENTAIRE (doc: kept on the town and building screens).
func make_bottom_tabs(extra: Array = []) -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.wood(true, 10))
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.custom_minimum_size.y = 84
	bar.offset_top = -84
	var row := UI.hbox(24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(row)
	for b in extra:
		row.add_child(b)
	var c := icon_button(Art.unit("paysan"), "CITOYEN", open_citizens, 40)
	c.custom_minimum_size = Vector2(240, 58)
	row.add_child(c)
	var k := icon_button(Art.icon("chest"), "INVENTAIRE", open_chest, 40)
	k.custom_minimum_size = Vector2(240, 58)
	k.tooltip_text = "Inventaire (I)"
	row.add_child(k)
	var tw := icon_button(Art.enemy("slime"), "LA TOUR", open_tower, 36)
	tw.custom_minimum_size = Vector2(240, 58)
	tw.tooltip_text = "La tour aux 30 étages (E)
Étage %d / %d" % [mini(GS.tower_floor, Data.TOWER_FLOORS), Data.TOWER_FLOORS]
	var why := GS.tower_block_reason()
	if why != "":
		tw.tooltip_text += "
" + why
	row.add_child(tw)
	return bar


## Achievements list (from the pause menu).
func open_achievements() -> void:
	var v := UI.vbox(6)
	v.custom_minimum_size = Vector2(640, 0)
	v.add_child(UI.label("%d succès sur %d dans cette partie. Chacun rapporte une petite récompense." % [GS.achievements.size(),
		Data.ACHIEVEMENTS.size()], 14, UI.TEXT_DIM))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	for a in Data.ACHIEVEMENTS:
		var done: bool = a["key"] in GS.achievements
		var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 8)
		p.custom_minimum_size.x = 310
		var h := UI.hbox(8)
		p.add_child(h)
		h.add_child(Art.rect(Art.icon("check" if done else "lock"), 22))
		var tv := UI.vbox(0)
		tv.add_child(UI.label(a["name"], 15, UI.ACCENT if done else UI.TEXT))
		var d := UI.label(a["desc"] + "  -  " + GS.reward_text(a["reward"]), 12, UI.GOOD if done else UI.TEXT_DIM)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 260
		tv.add_child(d)
		h.add_child(tv)
		g.add_child(p)
	v.add_child(g)
	open_overlay("SUCCÈS", v)


## Small golden notice at the top when an achievement is unlocked.
func _toast_achievement(key: String) -> void:
	var a: Dictionary = GS.achievement_def(key)
	if a.is_empty() or not is_inside_tree():
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.plate(true, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UI.hbox(10)
	p.add_child(h)
	h.add_child(Art.rect(Art.icon("star"), 28))
	h.add_child(UI.label("SUCCÈS : %s  (%s)" % [a["name"], GS.reward_text(a["reward"])], 17, UI.ACCENT))
	add_child(p)
	p.position = Vector2(640 - 260, 560)
	p.modulate.a = 0.0
	Sfx.play("rare", -4.0)
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func _on_game_over(reason: String) -> void:
	game_running = false
	Records.note_turn(GS.turn)
	set_battle_pause(false)
	Sfx.play("defeat")
	var v := UI.vbox(12)
	v.custom_minimum_size = Vector2(600, 0)
	var l := UI.label(reason, 18)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	v.add_child(UI.label("Tours survécus : %d  (difficulté %s)" % [GS.turn, GS.diff()["name"]], 18, UI.TEXT_DIM))
	v.add_child(_run_summary())
	if Records.new_best:
		v.add_child(UI.icon_label(Art.icon("check"), "NOUVEAU RECORD : tour %d !" % Records.best_turn, 20, UI.ACCENT, 28))
	else:
		v.add_child(UI.label("Record : tour %d" % Records.best_turn, 16, UI.TEXT_DIM))
	v.add_child(UI.button("Recommencer", restart, UI.ACCENT, 20))
	v.add_child(UI.button("Menu principal", show_screen.bind("title")))
	# Defer so the screen that triggered it can finish its frame first.
	open_overlay.call_deferred("FIN DE PARTIE", v, show_screen.bind("title"))


## End-of-game summary: what this game was.
func _run_summary() -> Control:
	var st: Dictionary = GS.stats
	var box := UI.vbox(6)
	box.add_child(UI.header("Bilan de la partie", "icons/star", 16))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 4)
	var rows := [
		["Ennemis vaincus", str(st.get("kills", 0))], ["Boss vaincus", str(st.get("bosses", 0))],
		["Tributs payés", str(GS.objective_index - 1)], ["Unités recrutées", str(st.get("recruited", 0))],
		["Unités perdues", str(st.get("lost", 0))], ["Fusions", str(st.get("merges", 0))],
		["Objets fabriqués", str(st.get("crafted", 0))], ["Étage de la tour", "%d / %d" % [GS.tower_best, Data.TOWER_FLOORS]],
		["Reliques", str(GS.relics.size())], ["Succès", "%d / %d" % [GS.achievements.size(), Data.ACHIEVEMENTS.size()]],
	]
	for r in rows:
		g.add_child(UI.label(r[0], 14, UI.TEXT_DIM))
		g.add_child(UI.label(r[1], 14, UI.ACCENT))
	box.add_child(g)
	var best: Dictionary = st.get("best", {})
	if not best.is_empty():
		box.add_child(UI.icon_label(Art.unit_of({"type": best["type"], "element": best["element"]}),
			"Meilleure unité : %s niv.%d, %d ennemis vaincus" % [best["name"], best["level"], best["kills"]], 15, UI.TEXT, 34))
	return box


func restart() -> void:
	GS.new_game()
	game_running = true
	Records.note_run_start()
	GS.save_game()
	show_screen("town")


## Small "?" button that opens the recap of a section (Help.SECTIONS).
func help_button(section: String) -> Button:
	var b := UI.button("?", open_help.bind(section), UI.ACCENT, 22)
	b.custom_minimum_size = Vector2(44, 44)
	b.tooltip_text = "Aide (F1)"
	return b


func open_help(section: String) -> void:
	var s: Dictionary = Help.SECTIONS[section]
	var v := UI.vbox(10)
	v.custom_minimum_size.x = 640
	for line in s["lines"]:
		var h := UI.hbox(12)
		h.add_child(UI.slot(Art.tex(line[0]), "", "", 44))
		var l := UI.label(line[1], 16)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 560
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		v.add_child(h)
	if section == "ville":
		v.add_child(UI.button("Revoir le guide", open_tutorial, UI.PANEL_LIGHT, 16))
	if Help.GUIDE_OF.has(section):
		var gb := UI.button("Voir la page du guide illustré", open_tutorial.bind(Help.GUIDE_OF[section]), UI.ACCENT, 15)
		gb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(gb)
	open_overlay("? " + s["title"], v)


## The illustrated guide: chapter list on the left (click to jump), the page on the right.
func open_tutorial(page: int = 0) -> void:
	tut_page = clampi(page, 0, Help.TUTORIAL.size() - 1)
	var p: Dictionary = Help.TUTORIAL[tut_page]
	var root := UI.hbox(16)
	# Chapters.
	var idx := UI.vbox(4)
	idx.custom_minimum_size.x = 190
	idx.add_child(UI.label("Chapitres", 15, UI.TEXT_DIM))
	for i in Help.TUTORIAL.size():
		var b := UI.button("%d. %s" % [i + 1, Help.TUTORIAL[i]["chapter"]], open_tutorial.bind(i),
			UI.ACCENT if i == tut_page else UI.PANEL_LIGHT, 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 32
		idx.add_child(b)
	root.add_child(idx)
	# Page.
	var v := UI.vbox(10)
	v.custom_minimum_size = Vector2(560, 0)
	root.add_child(v)
	if p.has("anim"):
		var clip := preload("res://scripts/panels/guide_clip.gd").new()
		clip.clip = p["anim"]
		clip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(clip)
	else:
		var ic := Art.rect(Art.tex(p["icon"]), 150)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
	v.add_child(UI.label(p["title"], 26, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var l := UI.label(p["text"], 17, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 550
	v.add_child(l)
	var nav := UI.hbox(10)
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_child(UI.button("< Précédent", open_tutorial.bind(tut_page - 1), UI.PANEL_LIGHT, 16, tut_page > 0))
	if tut_page < Help.TUTORIAL.size() - 1:
		nav.add_child(UI.button("Suivant >", open_tutorial.bind(tut_page + 1), UI.ACCENT, 16))
	else:
		nav.add_child(UI.button("C'est parti !", _end_tutorial, UI.ACCENT, 16))
	nav.add_child(UI.button("Fermer le guide", _end_tutorial, UI.PANEL_LIGHT, 14))
	v.add_child(nav)
	var opt := UI.button("Au début de chaque partie : %s" % ("afficher" if Settings.guide_each_game else "ne pas afficher"),
		_toggle_guide_each_game, UI.PANEL_LIGHT, 12)
	opt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(opt)
	v.add_child(UI.label("Flèches : page précédente / suivante  -  Échap : fermer  -  retrouve le guide dans le menu (Échap)", 11,
		UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	open_overlay("GUIDE  %d / %d" % [tut_page + 1, Help.TUTORIAL.size()], root, _end_tutorial, "tutorial")


func _toggle_guide_each_game() -> void:
	Settings.guide_each_game = not Settings.guide_each_game
	Settings.save()
	open_tutorial(tut_page)


func _end_tutorial() -> void:
	Settings.tutorial_seen = true
	Settings.save()
	close_overlay()


func open_options() -> void:
	var v := UI.vbox(14)
	v.custom_minimum_size.x = 460
	v.add_child(UI.header("Son", "icons/speaker"))
	for pair in [["Musique", "music_volume", "music_on"], ["Effets sonores", "sfx_volume", "sfx_on"]]:
		var h := UI.hbox(12)
		var on := CheckBox.new()
		on.text = pair[0]
		on.button_pressed = Settings.music_on if pair[2] == "music_on" else Settings.sfx_on
		on.add_theme_color_override("font_color", UI.TEXT)
		on.add_theme_color_override("font_hover_color", UI.ACCENT)
		on.add_theme_color_override("font_pressed_color", UI.TEXT)
		on.add_theme_font_size_override("font_size", 18)
		on.custom_minimum_size.x = 190
		on.tooltip_text = "Activer / couper " + pair[0].to_lower()
		on.toggled.connect(_on_audio_toggle.bind(pair[2]))
		h.add_child(on)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = Settings.music_volume if pair[1] == "music_volume" else Settings.sfx_volume
		s.custom_minimum_size = Vector2(240, 24)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(_on_volume.bind(pair[1]))
		h.add_child(s)
		v.add_child(h)
	var fs := CheckBox.new()
	fs.text = "Plein écran"
	fs.button_pressed = Settings.fullscreen
	fs.add_theme_color_override("font_color", UI.TEXT)
	fs.add_theme_font_size_override("font_size", 18)
	fs.toggled.connect(func(on: bool): Settings.fullscreen = on; Settings.apply_video())
	v.add_child(fs)
	v.add_child(UI.button("Revoir le guide", open_tutorial, UI.PANEL_LIGHT, 16))
	v.add_child(UI.button("Enregistrer", _save_options, UI.ACCENT, 18))
	open_overlay("OPTIONS", v, Settings.save)


func _on_audio_toggle(on: bool, key: String) -> void:
	if key == "music_on":
		Settings.music_on = on
	else:
		Settings.sfx_on = on
	if Sfx.inst:
		Sfx.inst.apply_volume()
	Sfx.play("click")


func _on_volume(value: float, key: String) -> void:
	if key == "music_volume":
		Settings.music_volume = value
	else:
		Settings.sfx_volume = value
	if Sfx.inst:
		Sfx.inst.apply_volume()
	Sfx.play("click")


func _save_options() -> void:
	Settings.save()
	close_overlay()


## Lets the player pick exactly which free citizen goes to work in `building`.
func open_worker_picker(building: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var free := GS.units_free()
	free.sort_custom(func(a, b): return int(a["type"] != "paysan") < int(b["type"] != "paysan"))
	for u in free:
		var s := GS.unit_stats(u)
		var note := "en défense" if GS.is_placed("unit", u["id"]) else "libre"
		var b := UI.card_button(Art.unit_of(u), "%s niv.%d - %s
ATK %d SPD %d MAG %d" % [GS.unit_name(u), GS.unit_level(u), note,
			s["atk"], s["spd"], s["mag"]], _pick_worker.bind(building, u["id"]), false, true, Vector2(200, 120), 56)
		var badge := Art.rect(Art.element(u["element"]), 22)
		badge.position = Vector2(8, 8)
		b.add_child(badge)
		grid.add_child(b)
	if free.is_empty():
		grid.add_child(UI.label("Aucun citoyen libre. Invoque des unités à l'hôtel de ville ou retire une unité d'un bâtiment.", 16, UI.TEXT_DIM))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(850, 420)
	scroll.add_child(grid)
	open_overlay("CHOISIS UN OUVRIER", scroll)


func _pick_worker(building: String, unit_id: int) -> void:
	if GS.assign_worker_id(building, unit_id):
		Sfx.play("place")
	close_overlay()
