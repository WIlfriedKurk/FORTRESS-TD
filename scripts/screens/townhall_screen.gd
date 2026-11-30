extends Control
## HÔTEL DE VILLE: GACHA (animated draws paid with coins, free packs or pearls) and two talent trees.

var main: Control
var body: Control
var tab := "gacha"                 # gacha | combat | eco
var talent_selected := ""

const RARITY := {
	"paysan": ["Commun", Color("#c8c0b0")], "archer": ["Rare", Color("#6aa8f0")],
	"chevalier": ["Rare", Color("#6aa8f0")], "mage": ["Épique", Color("#c08cff")],
	"heros": ["Légendaire", Color("#f4c440")], "sorcier": ["Légendaire", Color("#f4c440")],
}

# Draw animation: idle -> shake (chest trembles) -> spin (portrait strip) -> reveal.
var phase := "idle"
var phase_t := 0.0
var roll_result := {}
var roll_names: Array = []
var roll_index := 0
var roll_delay := 0.04
var roll_timer := 0.0
var roll_label: Label
var roll_panel: PanelContainer
var chest: TextureRect
var strip_row: HBoxContainer
var strip: Array = []
var fx: Control
var time := 0.0
# Multi-summon (x10 / all): results revealed one by one, then a recap.
var multi: Array = []
var multi_shown := 0
var multi_timer := 0.0
var multi_mode := ""
var multi_cards: Array = []
var multi_grid: GridContainer
var multi_summary: Label
const RARITY_ORDER := ["Légendaire", "Épique", "Rare", "Commun"]


func _ready() -> void:
	add_child(UI.background("planks"))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	body = UI.vbox(12)
	margin.add_child(body)
	for t in Data.UNIT_TYPES:
		roll_names.append(t)
	GS.changed.connect(_on_changed)
	_build()


func _on_changed() -> void:
	# The talent trees refresh themselves; rebuilding would reset their selection.
	if phase == "idle" and tab == "gacha":
		_build()


## Anything moving in the gacha (single draw or multi reveal).
func is_animating() -> bool:
	return phase != "idle"


func _build() -> void:
	if not is_inside_tree():
		return
	UI.clear(body)
	var head := UI.hbox(10)
	head.add_child(UI.button("< Ville", main.show_screen.bind("town"), UI.PANEL_LIGHT, 18))
	var t := UI.label("HÔTEL DE VILLE", 24, UI.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UI.tabs([["gacha", "Gacha", "icons/chest"], ["combat", "Talents combat", "icons/elem_feu"],
		["eco", "Talents économie", "icons/coin"]], tab, _set_tab, 17, 40))
	head.add_child(main.help_button("taverne" if tab == "gacha" else "talents"))
	body.add_child(head)
	if tab == "gacha":
		_build_gacha()
	else:
		var tree := preload("res://scripts/panels/talent_tree.gd").new()
		tree.nodes = Data.TALENT_TREE if tab == "combat" else Data.TALENT_TREE_ECO
		tree.selected = talent_selected
		tree.tree_exiting.connect(func(): talent_selected = tree.selected)
		body.add_child(tree)


func _set_tab(t: String) -> void:
	if phase != "idle":
		return
	tab = t
	talent_selected = ""
	_build()


# --- Gacha ---------------------------------------------------------------------------------
func _build_gacha() -> void:
	var cols := UI.hbox(16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	var left := UI.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)

	roll_panel = UI.panel(UI.PANEL_DARK, UI.ACCENT, 18)
	roll_panel.custom_minimum_size = Vector2(0, 360)
	roll_panel.clip_contents = true
	left.add_child(roll_panel)
	fx = preload("res://scripts/panels/gacha_fx.gd").new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	roll_panel.add_child(fx)
	var rv := UI.vbox(6)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_panel.add_child(rv)
	if not multi.is_empty():
		_build_multi(rv)
	rv.visible = true
	var single := UI.vbox(6)
	single.alignment = BoxContainer.ALIGNMENT_CENTER
	single.mouse_filter = Control.MOUSE_FILTER_IGNORE
	single.visible = multi.is_empty()
	rv.add_child(single)
	rv = single
	rv.add_child(UI.label("GACHA", 30, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	chest = Art.rect(Art.icon("chest"), 150)
	chest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	chest.pivot_offset = Vector2(75, 75)
	rv.add_child(chest)
	strip_row = UI.hbox(10)
	strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_child(strip_row)
	strip = []
	for i in 5:
		var px: float = [56.0, 80.0, 140.0, 80.0, 56.0][i]
		var s := UI.slot(null, "", "", px)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if i == 2:
			s.add_theme_stylebox_override("panel", UI.tex_box("btn_gold_normal", 9, 6))
		else:
			s.modulate = Color(1, 1, 1, 0.5 if i % 4 == 0 else 0.8)
		strip_row.add_child(s)
		var tr := Art.rect(null, px)
		s.add_child(tr)
		strip.append(tr)
	roll_label = UI.label("Tente ta chance !", 30, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	rv.add_child(roll_label)
	var detail := UI.hbox(10)
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_child(detail)
	var showing := not roll_result.is_empty() and phase == "idle"
	chest.visible = not showing and phase in ["idle", "shake"]
	strip_row.visible = not chest.visible
	if showing:
		var type: String = roll_result["type"]
		_show_strip(roll_names.find(type))
		(strip[2] as TextureRect).texture = Art.unit_of(roll_result)
		roll_label.text = GS.unit_name(roll_result)
		var rar: Array = RARITY[type]
		roll_label.add_theme_color_override("font_color", rar[1])
		detail.add_child(UI.label(rar[0], 16, rar[1]))
		detail.add_child(Art.rect(Art.element(roll_result["element"]), 22))
		detail.add_child(UI.label(Data.ELEMENTS[roll_result["element"]]["name"], 15))
		detail.add_child(UI.stat_row(GS.unit_stats(roll_result), 15, 22))
		fx.show_rays(rar[1])

	# Ways to pay: coins (price rises), free pack, pearl.
	var buy := UI.hbox(12)
	buy.alignment = BoxContainer.ALIGNMENT_CENTER
	var b: Button = main.icon_button(Art.icon("coin"), "Tirage : %d" % GS.gacha_cost(), _pull.bind("coins"), 30, UI.ACCENT, 20)
	b.custom_minimum_size = Vector2(250, 60)
	b.disabled = GS.coins < GS.gacha_cost() or phase != "idle"
	buy.add_child(b)
	var fb: Button = main.icon_button(Art.icon("chest"), "Pack gratuit x%d" % GS.free_pulls, _pull.bind("free"), 30,
		UI.GOOD if GS.free_pulls > 0 else UI.PANEL_LIGHT, 18)
	fb.custom_minimum_size = Vector2(230, 60)
	fb.disabled = GS.free_pulls <= 0 or phase != "idle"
	fb.tooltip_text = "Un pack gratuit est offert à chaque tribut payé."
	buy.add_child(fb)
	var pb: Button = main.icon_button(Art.icon("pearl"), "Perle x1  (%d)" % GS.pearls, _pull.bind("pearl"), 30,
		Color("#b48cff") if GS.pearls > 0 else UI.PANEL_LIGHT, 18)
	pb.custom_minimum_size = Vector2(200, 60)
	pb.disabled = GS.pearls <= 0 or phase != "idle"
	pb.tooltip_text = "Les perles tombent parfois des ennemis vaincus. Une perle = un tirage."
	buy.add_child(pb)
	left.add_child(buy)
	# Several at once: x10 and everything, for pearls and free packs.
	var many := UI.hbox(10)
	many.alignment = BoxContainer.ALIGNMENT_CENTER
	var p10 := UI.button("Perles x10", _pull_many.bind("pearl", 10), Color("#b48cff"), 16, GS.pearls >= 10 and phase == "idle")
	p10.custom_minimum_size = Vector2(170, 42)
	p10.tooltip_text = "Utilise 10 perles d'un coup (il t'en faut au moins 10)."
	many.add_child(p10)
	var pall := UI.button("Toutes les perles (%d)" % GS.pearls, _pull_many.bind("pearl", GS.pearls), Color("#b48cff"), 16,
		GS.pearls >= 2 and phase == "idle")
	pall.custom_minimum_size = Vector2(230, 42)
	pall.tooltip_text = "Utilise toutes tes perles en une seule invocation."
	many.add_child(pall)
	var fall := UI.button("Tous les packs (%d)" % GS.free_pulls, _pull_many.bind("free", GS.free_pulls), UI.GOOD, 16,
		GS.free_pulls >= 2 and phase == "idle")
	fall.custom_minimum_size = Vector2(210, 42)
	many.add_child(fall)
	left.add_child(many)
	var hint := UI.label("Espace : invoquer  -  pendant l'animation, Espace la passe", 12, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	left.add_child(hint)

	# Right: odds and the current troop.
	var right := UI.vbox(10)
	right.custom_minimum_size.x = 340
	cols.add_child(right)
	var odds := UI.panel(UI.PANEL)
	var ov := UI.vbox(6)
	odds.add_child(ov)
	ov.add_child(UI.header("Taux de tirage", "icons/stat_mag"))
	var total := 0
	for o in Data.GACHA_ODDS:
		total += o[1]
	for o in Data.GACHA_ODDS:
		var r := UI.hbox(8)
		r.add_child(Art.rect(Art.unit(o[0]), 40))
		var nv := UI.vbox(0)
		nv.custom_minimum_size.x = 104
		nv.add_child(UI.label(Data.UNIT_TYPES[o[0]]["name"], 15))
		nv.add_child(UI.label(RARITY[o[0]][0], 11, RARITY[o[0]][1]))
		r.add_child(nv)
		var bar := UI.bar(o[1], total, RARITY[o[0]][1], 100, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(bar)
		r.add_child(UI.label("%d %%" % roundi(100.0 * o[1] / total), 15))
		ov.add_child(r)
	right.add_child(odds)
	var troop := UI.panel(UI.PANEL)
	var tv := UI.vbox(6)
	troop.add_child(tv)
	tv.add_child(UI.header("Ta troupe (%d)" % GS.units.size(), "units/chevalier"))
	var tg := UI.hbox(6)
	for t in Data.UNIT_TYPES:
		var n := 0
		for u in GS.units:
			if u["type"] == t:
				n += 1
		tg.add_child(UI.slot(Art.unit(t), "x%d" % n, Data.UNIT_TYPES[t]["name"], 40))
	tv.add_child(tg)
	right.add_child(troop)


func _show_strip(center: int) -> void:
	for i in 5:
		var idx := posmod(center + i - 2, roll_names.size())
		(strip[i] as TextureRect).texture = Art.unit(roll_names[idx])


func _pull(mode: String) -> void:
	if phase != "idle":
		return
	multi = []
	var u := GS.gacha_pull(mode)
	if u.is_empty():
		Sfx.play("error")
		return
	roll_result = {}
	phase = "shake"
	phase_t = 0.0
	_build()
	roll_result = u
	Sfx.play("hit", -6.0)


# --- Multi-summon ------------------------------------------------------------------------
func _pull_many(mode: String, n: int) -> void:
	if phase != "idle" or n <= 0:
		return
	phase = "multi"   # set first: each pull emits GS.changed, which must not rebuild the screen
	multi = []
	for i in n:
		var u := GS.gacha_pull(mode)
		if u.is_empty():
			break
		multi.append(u)
	if multi.is_empty():
		phase = "idle"
		Sfx.play("error")
		return
	# Best ones last, for a crescendo.
	multi.sort_custom(func(a, b): return _rank(a["type"]) > _rank(b["type"]))
	multi_mode = mode
	multi_shown = 0
	multi_timer = 0.0
	roll_result = {}
	_build()
	Sfx.play("reveal", -4.0)
	fx.burst(UI.ACCENT, 30, 1.0)


func _rank(type: String) -> int:
	return RARITY_ORDER.find(RARITY[type][0])


func _build_multi(rv: VBoxContainer) -> void:
	rv.add_child(UI.label("INVOCATION x%d" % multi.size(), 26, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 236)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	rv.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	multi_grid = GridContainer.new()
	multi_grid.columns = 10
	multi_grid.add_theme_constant_override("h_separation", 6)
	multi_grid.add_theme_constant_override("v_separation", 6)
	center.add_child(multi_grid)
	multi_cards = []
	var px := 64.0 if multi.size() <= 20 else 52.0
	for i in multi.size():
		var u: Dictionary = multi[i]
		var rar: Array = RARITY[u["type"]]
		var card := UI.slot(Art.unit_of(u), "", "%s (%s, %s)" % [GS.unit_name(u), rar[0], Data.ELEMENTS[u["element"]]["name"]], px)
		var sb := UI.box(Color("#1c1824"), 0, rar[1], 4)
		sb.set_border_width_all(3)
		card.add_theme_stylebox_override("panel", sb)
		var badge := Art.rect(Art.element(u["element"]), 16)
		badge.position = Vector2(2, 2)
		UI.overlay_layer(card).add_child(badge)
		card.modulate.a = 0.0 if i >= multi_shown else 1.0
		multi_grid.add_child(card)
		multi_cards.append(card)
	multi_summary = UI.label(_multi_summary() if multi_shown >= multi.size() else "...", 16, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	multi_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(multi_summary)


## "2 Légendaire, 1 Épique, ..." plus the count of each unit type.
func _multi_summary() -> String:
	var by_rar := {}
	var by_type := {}
	for u in multi:
		var r: String = RARITY[u["type"]][0]
		by_rar[r] = by_rar.get(r, 0) + 1
		by_type[u["type"]] = by_type.get(u["type"], 0) + 1
	var parts: Array = []
	for r in RARITY_ORDER:
		if by_rar.has(r):
			parts.append("%d %s" % [by_rar[r], r])
	var types: Array = []
	for t in Data.UNIT_TYPES:
		if by_type.has(t):
			types.append("%s x%d" % [Data.UNIT_TYPES[t]["name"], by_type[t]])
	return "  |  ".join(parts) + "\n" + ", ".join(types)


func _reveal_next() -> void:
	if multi_shown >= multi.size():
		return
	var card: Control = multi_cards[multi_shown]
	var u: Dictionary = multi[multi_shown]
	multi_shown += 1
	card.modulate.a = 1.0
	card.pivot_offset = card.size / 2.0
	card.scale = Vector2(0.1, 1.3)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var r: String = RARITY[u["type"]][0]
	if r == "Légendaire":
		Sfx.play("rare")
		fx.burst(RARITY[u["type"]][1], 50, 1.3)
	elif r == "Épique":
		Sfx.play("rare", -6.0)
		fx.burst(RARITY[u["type"]][1], 20, 0.9)
	else:
		Sfx.play("tick", -4.0, 0.15)
	if multi_shown >= multi.size():
		_finish_multi()


func _finish_multi() -> void:
	for i in multi_cards.size():
		(multi_cards[i] as Control).modulate.a = 1.0
	multi_shown = multi.size()
	phase = "idle"
	var best: String = multi[multi.size() - 1]["type"]
	fx.show_rays(RARITY[best][1])
	Sfx.play("reveal")
	_build()


## Space during an animation: jump straight to the result.
func skip_animation() -> void:
	match phase:
		"multi":
			while multi_shown < multi.size():
				var card: Control = multi_cards[multi_shown]
				card.modulate.a = 1.0
				multi_shown += 1
			_finish_multi()
		"shake", "spin":
			if roll_result.is_empty():
				return
			phase = "idle"
			var type: String = roll_result.get("type", "")
			Sfx.play("rare" if type in ["heros", "sorcier", "mage"] else "reveal")
			_build()
			fx.burst(RARITY[type][1], 40, 1.0)


func _process(delta: float) -> void:
	time += delta
	if chest and is_instance_valid(chest) and phase == "idle" and chest.visible:
		chest.rotation = sin(time * 2.0) * 0.04
	if phase == "multi":
		multi_timer += delta
		var step := 0.12 if multi.size() <= 10 else 0.06
		while multi_timer >= step and phase == "multi":
			multi_timer -= step
			_reveal_next()
		return
	if phase == "idle" or strip.is_empty():
		return
	phase_t += delta
	if phase == "shake":
		# The chest trembles harder and harder, then bursts open.
		var k := phase_t / 0.8
		chest.rotation = sin(phase_t * 50.0) * 0.12 * k
		chest.scale = Vector2.ONE * (1.0 + 0.12 * k)
		if int(phase_t * 12.0) != int((phase_t - delta) * 12.0):
			Sfx.play("tick", -6.0, 0.2)
		if phase_t >= 0.8:
			phase = "spin"
			phase_t = 0.0
			roll_delay = 0.04
			chest.visible = false
			strip_row.visible = true
			fx.burst(UI.ACCENT, 40, 1.2)
			Sfx.play("reveal", -4.0)
		return
	# Spin: the portrait strip slows down and stops exactly on the drawn unit.
	roll_timer += delta
	if roll_timer < roll_delay:
		return
	roll_timer = 0.0
	roll_delay = minf(roll_delay * 1.1, 0.3)
	roll_index = (roll_index + 1) % roll_names.size()
	_show_strip(roll_index)
	roll_label.text = Data.UNIT_TYPES[roll_names[roll_index]]["name"]
	Sfx.play("tick", -4.0, 0.0)
	if roll_delay >= 0.3 and roll_names[roll_index] == roll_result.get("type", ""):
		phase = "idle"
		var type: String = roll_result.get("type", "")
		var rare: bool = type in ["heros", "sorcier", "mage", "chevalier", "archer"]
		var col: Color = RARITY[type][1]
		Sfx.play("rare" if rare else "reveal")
		_build()
		fx.burst(col, 70 if type in ["heros", "sorcier", "mage"] else 36, 1.4 if type in ["heros", "sorcier"] else 1.0)
		var card: Control = strip[2].get_parent()
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2(0.05, 1.2)
		var tw := card.create_tween()
		tw.tween_property(card, "scale", Vector2(1.15, 1.15), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "scale", Vector2.ONE, 0.15)
		roll_label.pivot_offset = Vector2(roll_label.size.x / 2.0, 20)
		roll_label.scale = Vector2(1.6, 1.6)
		roll_label.create_tween().tween_property(roll_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)


# --- Keyboard (called by main) -------------------------------------------------------------
const TABS := ["gacha", "combat", "eco"]


func handle_key(k: InputEventKey) -> bool:
	var code := k.keycode
	if code == KEY_TAB:
		_set_tab(UI.cycle(TABS, tab, -1 if k.shift_pressed else 1))
		return true
	if tab == "gacha" and code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if phase != "idle":
			skip_animation()
			return true
		# Free packs first, then pearls, then coins.
		_pull("free" if GS.free_pulls > 0 else ("pearl" if GS.pearls > 0 else "coins"))
		return true
	return false
