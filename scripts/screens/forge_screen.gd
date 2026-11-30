extends Control
## FORGE: equipment (ATK/SPD/MAG), structures, unique upgrade items, craft queues, workers, upgrade.

var main: Control
var body: Control
var tab := "equip"
var superior := false
var message := ""


func _ready() -> void:
	add_child(UI.background("stone", Color(1.0, 0.85, 0.75)))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.offset_bottom = -90
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	body = UI.vbox(10)
	margin.add_child(body)
	add_child(main.make_bottom_tabs([UI.button("< Ville", main.show_screen.bind("town"), UI.PANEL_LIGHT, 20)]))
	GS.changed.connect(_build)
	_build()


const TIER_ICONS := ["res/chene", "res/pierre", "res/fer"]


func _build() -> void:
	if not is_inside_tree():
		return
	UI.clear(body)
	var lv: int = GS.levels["forge"]
	var workers := GS.units_with_job("forge").size()

	# Header: forge, blacksmith slots, upkeep.
	var head := UI.panel(UI.PANEL, Color.TRANSPARENT, 10)
	var hr := UI.hbox(14)
	head.add_child(hr)
	hr.add_child(Art.rect(Art.tex("town/forge"), 52))
	var t := UI.label("FORGE  niv. %d" % lv, 26, UI.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hr.add_child(t)
	hr.add_child(UI.label("Forgerons", 15, UI.TEXT_DIM))
	hr.add_child(_worker_slots())
	var up := UI.icon_label(Art.icon("coin"), "-%d / tour" % GS.upkeep("forge"), 16, UI.TEXT, 26)
	up.tooltip_text = "Entretien payé à chaque fin de tour"
	hr.add_child(up)
	hr.add_child(main.help_button("forge"))
	body.add_child(head)
	body.add_child(UI.resource_bar())

	var cols := UI.hbox(12)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)

	# Left: recipes, one row per rarity.
	var left := UI.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var tabs := UI.hbox(8)
	tabs.add_child(UI.tabs([["equip", "Équipement", "items/epee_1"], ["structure", "Structures", "structures/barricade_1"],
		["unique", "Objets uniques", "items/pioche_2"]], tab, _set_tab, 15, 36))
	var sup := CheckBox.new()
	sup.text = "Supérieure (x2 ressources, +1 stat bonus)"
	sup.button_pressed = superior
	sup.focus_mode = Control.FOCUS_NONE
	sup.add_theme_color_override("font_color", UI.TEXT)
	sup.add_theme_color_override("font_outline_color", UI.OUTLINE)
	sup.add_theme_constant_override("outline_size", 4)
	sup.toggled.connect(func(on: bool): superior = on; _build())
	sup.visible = tab != "unique"
	tabs.add_child(sup)
	left.add_child(tabs)

	if tab == "unique":
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		for key in Data.UNIQUE_ITEMS:
			g.add_child(_recipe_card("unique", key, Data.UNIQUE_ITEMS[key]["tier"]))
		left.add_child(g)
		left.add_child(UI.label("Ces outils servent à améliorer la MINE et la SCIERIE.", 13, UI.TEXT_DIM))
	else:
		var table: Dictionary = Data.EQUIP if tab == "equip" else Data.STRUCTURES
		for tier in [1, 2, 3]:
			var row := UI.hbox(8)
			row.add_child(_tier_banner(tier))
			for key in table:
				row.add_child(_recipe_card(tab, key, tier))
			left.add_child(row)
	var hint := "Bonus forgerons : +%d à la stat principale. Les commandes sont prêtes à la fin du tour." % mini(maxi(workers - 1, 0), lv)
	left.add_child(UI.label(message if message != "" else hint, 13, UI.ACCENT if message != "" else UI.TEXT_DIM))

	# Right: queues + upgrade.
	var right := UI.vbox(8)
	right.custom_minimum_size.x = 300
	cols.add_child(right)
	var qp := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	var qv := UI.vbox(6)
	qp.add_child(qv)
	qv.add_child(UI.header("Files de craft", "icons/hourglass"))
	var qrow := UI.hbox(6)
	qv.add_child(qrow)
	var qtext := ""
	for i in GS.queues.size():
		if GS.queue_unlocked[i]:
			var job = GS.queues[i]
			if job is Dictionary:
				qrow.add_child(UI.slot(Art.recipe(job["kind"], job["key"], job["tier"]), "", GS.job_name(job) + " : prêt à la fin du tour", 36))
				qtext += "%d. %s\n" % [i + 1, GS.job_name(job)]
			else:
				qrow.add_child(UI.slot(null, "", "File libre", 36))
		else:
			if GS.levels["forge"] < Data.QUEUE_FORGE_LEVEL[i]:
				var s := UI.slot(Art.icon("lock"), "", "", 36)
				s.tooltip_text = "FORGE niveau %d requise" % Data.QUEUE_FORGE_LEVEL[i]
				s.modulate = Color(0.6, 0.6, 0.6)
				qrow.add_child(s)
			else:
				var b2: Button = UI.card_button(Art.icon("lock"), "%d" % Data.QUEUE_PRICE[i], _buy_queue.bind(i), false,
					GS.coins >= Data.QUEUE_PRICE[i], Vector2(44, 58), 22)
				b2.tooltip_text = "Débloquer cette file : %d pièces" % Data.QUEUE_PRICE[i]
				qrow.add_child(b2)
	qv.add_child(UI.label(qtext.strip_edges() if qtext != "" else "Aucune commande en cours.", 12, UI.TEXT_DIM))
	right.add_child(qp)
	right.add_child(_upgrade_panel())


func _worker_slots() -> HBoxContainer:
	var h := UI.hbox(4)
	var crew := GS.units_with_job("forge")
	for i in GS.worker_cap("forge"):
		if i < crew.size():
			var b := UI.card_button(Art.unit_of(crew[i]), "", _unassign_id.bind(crew[i]["id"]), false, true, Vector2(48, 48), 36)
			b.tooltip_text = "%s (clic : retirer)" % GS.unit_name(crew[i])
			h.add_child(b)
		elif i == crew.size():
			var add := UI.button("+", main.open_worker_picker.bind("forge"), UI.GOOD, 22, not GS.units_free().is_empty())
			add.custom_minimum_size = Vector2(48, 48)
			add.tooltip_text = "Affecter un citoyen libre"
			h.add_child(add)
		else:
			h.add_child(UI.slot(null, "", "Place libre", 36))
	return h


func _tier_banner(tier: int) -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 8)
	p.custom_minimum_size = Vector2(96, 0)
	var v := UI.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var ic := Art.rect(Art.tex(TIER_ICONS[tier - 1]), 36)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	v.add_child(UI.label("Rareté %d" % tier, 13, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(Data.TIER_NAMES[tier - 1].capitalize(), 13, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	if tier > GS.levels["forge"]:
		v.add_child(UI.icon_label(Art.icon("lock"), "niv.%d" % tier, 12, UI.BAD, 16))
	return p


func _recipe_card(kind: String, key: String, tier: int) -> Control:
	var allowed: bool = tier <= GS.levels["forge"]
	var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 8)
	p.custom_minimum_size = Vector2(234, 0)
	if not allowed:
		p.modulate = Color(0.6, 0.6, 0.6)
	var outer := UI.hbox(6)
	p.add_child(outer)
	outer.add_child(UI.slot(Art.recipe(kind, key, tier), "", "", 44))
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(v)
	if kind == "unique":
		var u: Dictionary = Data.UNIQUE_ITEMS[key]
		v.add_child(UI.label(u["name"], 14))
		var note: String = "Pour " + u["for"]
		if GS.has_unique(key):
			v.add_child(UI.icon_label(Art.icon("check"), note + " (à l'inventaire)", 12, UI.GOOD, 14))
		else:
			v.add_child(UI.label(note, 12, UI.TEXT_DIM))
	elif kind == "equip":
		var d: Dictionary = Data.EQUIP[key]
		v.add_child(UI.label("%s %s" % [d["name"], Data.TIER_NAMES[tier - 1]], 14))
		var stats := {d["stat"]: d["values"][tier - 1]}
		v.add_child(UI.stat_row(stats, 13, 16, ["atk", "spd", "mag"]))
	else:
		var s: Dictionary = Data.STRUCTURES[key]
		v.add_child(UI.label("%s %s" % [s["name"], Data.TIER_NAMES[tier - 1]], 14))
		var val := ""
		var ic := "stat_hp"
		if s.has("hp"):
			val = "%d PV" % s["hp"][tier - 1]
		elif s.has("atk"):
			val = "%d dégâts" % s["atk"][tier - 1]
			ic = "stat_atk"
		else:
			val = "%d PV/s" % s["heal"][tier - 1]
		var where := "muraille" if s["zone"] == "wall" else ("terrain" if s["zone"] == "field" else "partout")
		v.add_child(UI.icon_label(Art.icon(ic), "%s  (%s)" % [val, where], 12, UI.TEXT, 16))
	var c := GS.recipe_cost(kind, key, tier, superior and kind != "unique")
	var afford := GS.can_afford(c["res"], c["coins"])
	v.add_child(UI.cost_row(c["res"], c["coins"]))
	if allowed:
		var b := UI.button("Fabriquer", _craft.bind(kind, key, tier), UI.ACCENT, 13,
			afford and GS.free_queue() >= 0 and GS.units_with_job("forge").size() > 0)
		if not afford:
			b.tooltip_text = "Ressources insuffisantes"
		elif GS.units_with_job("forge").is_empty():
			b.tooltip_text = "Il faut au moins 1 forgeron"
		elif GS.free_queue() < 0:
			b.tooltip_text = "Toutes les files sont occupées"
		v.add_child(b)
	return p

func _upgrade_panel() -> Control:
	var p := UI.panel(UI.PANEL)
	var v := UI.vbox(6)
	p.add_child(v)
	var info := GS.upgrade_info("forge")
	if info.is_empty():
		v.add_child(UI.label("Niveau maximum atteint", 18, UI.GOOD))
		return p
	v.add_child(UI.header("Niveau %d" % (GS.levels["forge"] + 1), "icons/stat_mag"))
	v.add_child(UI.label("La FORGE s'améliore toujours en dernier.", 13, UI.TEXT_DIM))
	for b in info["needs"]:
		var ok: bool = GS.levels[b] >= info["needs"][b]
		v.add_child(UI.icon_label(Art.tex("town/" + b), "%s niveau %d" % [b.to_upper(), info["needs"][b]], 14,
			UI.GOOD if ok else UI.BAD, 20))
	for r in info["res"]:
		var ok2: bool = GS.res[r] >= info["res"][r]
		v.add_child(UI.icon_label(Art.resource(r), "%s : %d/%d" % [Data.RES_NAMES[r], GS.res[r], info["res"][r]],
			14, UI.GOOD if ok2 else UI.BAD, 20))
	var okc: bool = GS.coins >= info["coins"]
	v.add_child(UI.icon_label(Art.icon("coin"), "Pièces : %d/%d" % [GS.coins, info["coins"]], 14,
		UI.GOOD if okc else UI.BAD, 20))
	v.add_child(UI.button("Améliorer", _upgrade, UI.ACCENT, 16, GS.upgrade_missing("forge").is_empty()))
	return p


func _set_tab(t: String) -> void:
	tab = t
	message = ""
	_build()


func _craft(kind: String, key: String, tier: int) -> void:
	var err := GS.craft(kind, key, tier, superior and kind != "unique")
	Sfx.play("anvil" if err == "" else "error")
	message = err if err != "" else "Commande lancée : prête à la fin du tour."
	_build()


func _buy_queue(i: int) -> void:
	if GS.buy_queue(i):
		Sfx.play("coin")


func _assign() -> void:
	Sfx.play("place" if GS.assign_worker("forge") else "error")


func _unassign_id(unit_id: int) -> void:
	Sfx.play("remove")
	GS.unassign_worker_id(unit_id)


func _unassign() -> void:
	Sfx.play("remove")
	GS.unassign_worker("forge")


func _upgrade() -> void:
	var ok := GS.upgrade("forge")
	Sfx.play("upgrade" if ok else "error")
	message = "FORGE améliorée !" if ok else ""
	_build()


# --- Keyboard (called by main) -------------------------------------------------------------
const TABS := ["equip", "structure", "unique"]


func handle_key(k: InputEventKey) -> bool:
	if k.keycode == KEY_TAB:
		_set_tab(UI.cycle(TABS, tab, -1 if k.shift_pressed else 1))
		return true
	return false
