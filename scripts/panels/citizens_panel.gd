extends ScrollContainer
## CITOYEN: every unit with its portrait, job, element, stats and equipped items.

const JOBS := {"": "Disponible", "mine": "MINE", "scierie": "SCIERIE", "forge": "FORGE", "expedition": "En expédition"}


func _ready() -> void:
	custom_minimum_size = Vector2(940, 480)
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)
	for u in GS.units:
		grid.add_child(_card(u))


func _card(u: Dictionary) -> Control:
	var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 10)
	p.custom_minimum_size = Vector2(300, 0)
	var h := UI.hbox(8)
	p.add_child(h)
	var portrait := UI.slot(Art.unit_of(u), "", "", 64)
	h.add_child(portrait)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var el: Dictionary = Data.ELEMENTS[u["element"]]
	var head := UI.hbox(6)
	head.add_child(UI.label("%s  niv. %d" % [GS.unit_name(u), GS.unit_level(u)], 17))
	head.add_child(Art.rect(Art.element(u["element"]), 18))
	head.add_child(UI.label(el["name"], 13, el["color"].lightened(0.2)))
	v.add_child(head)
	var job: String = JOBS[u["job"]]
	if u["job"] == "" and GS.is_placed("unit", u["id"]):
		job = "En défense"
	v.add_child(UI.label(job, 13, UI.ACCENT if u["job"] != "" else UI.TEXT_DIM))
	if GS.unit_level(u) < Data.UNIT_MAX_LEVEL:
		var xb := UI.bar(u.get("xp", 0), Data.xp_to_next(GS.unit_level(u)), Color("#a68cff"), 200, 6)
		xb.tooltip_text = "Expérience : %d / %d (gagnée en défendant la porte)" % [u.get("xp", 0), Data.xp_to_next(GS.unit_level(u))]
		v.add_child(xb)
	else:
		v.add_child(UI.label("Niveau maximum", 11, UI.ACCENT))
	var s := GS.unit_stats(u)
	v.add_child(UI.stat_row(s, 13, 18))
	var items := UI.hbox(4)
	for i in GS.item_slots():
		if i < u["items"].size():
			var it := GS.get_item(u["items"][i])
			items.add_child(UI.slot(Art.item(it), "", "%s %s" % [it.get("name", "?"), UI.stats_text(it.get("stats", {}))], 26))
		else:
			items.add_child(UI.slot(null, "", "Emplacement vide", 26))
	var special: String = Data.UNIT_TYPES[u["type"]]["special"]
	items.add_child(UI.label("  " + (special if special != "" else "pas de spécial"), 11, UI.TEXT_DIM))
	v.add_child(items)
	return p
