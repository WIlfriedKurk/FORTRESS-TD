extends Control
## FORGE, inside the smithy. A workshop layout:
## left, the workbench (building card, what to make, blacksmiths); centre, the recipe table
## (one column per object, one row per rarity); right, the furnaces (craft queues) and the upgrade.

var main: Control
var root: Control
var tab := "equip"
var superior := false
var message := ""
var view := {}
var time := 0.0

const TIER_ICONS := ["res/chene", "res/pierre", "res/fer"]
const CATEGORIES := [["equip", "Équipement", "items/epee_2", "Armes, bottes et bâtons pour tes unités"],
	["structure", "Défenses", "structures/tour_1", "Barricades, tourelles et totems pour la porte"],
	["unique", "Outils", "items/pioche_2", "Pioches et haches pour améliorer la mine et la scierie"]]


func _ready() -> void:
	view = World3D_Kit.room_view(self, "forge", Vector3(0, -4.5, 3.2), Vector3(0, 8, 1.4), 60.0, "night", 0.35)
	World3D_Kit.embers(view["root"], World3D_Kit.to_godot(Vector3(0, 9, 1.5)), Vector3(3, 2, 2), 40)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 16
	root.offset_right = -16
	root.offset_top = 16
	root.offset_bottom = -100
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	add_child(main.make_bottom_tabs([UI.button("< Ville", main.show_screen.bind("town"), UI.PANEL_LIGHT, 20)]))
	GS.changed.connect(_build)
	_build()


func _process(delta: float) -> void:
	time += delta
	World3D_Kit.drift(view, time, 0.12)


func _build() -> void:
	if not is_inside_tree():
		return
	UI.clear(root)
	var cols := UI.hbox(12)
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cols)
	var bench := _bench()
	bench.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cols.add_child(bench)
	var center := UI.vbox(8)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(center)
	center.add_child(UI.resource_bar())
	center.add_child(_recipes())
	var right := UI.vbox(10)
	right.custom_minimum_size.x = 260
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cols.add_child(right)
	right.add_child(_furnaces())
	right.add_child(_upgrade_panel())


# --- Left: the workbench -----------------------------------------------------------------------
func _bench() -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	p.custom_minimum_size.x = 230
	var v := UI.vbox(8)
	p.add_child(v)
	var h := UI.hbox(8)
	h.add_child(Art.rect(Art.tex("town/forge"), 40))
	var tv := UI.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label("FORGE", 24, UI.ACCENT))
	var pips := UI.hbox(3)
	for i in Data.MAX_LEVEL:
		var star := Art.rect(Art.icon("star"), 14)
		star.modulate = Color.WHITE if i < GS.levels["forge"] else Color(0.3, 0.28, 0.32)
		pips.add_child(star)
	tv.add_child(pips)
	h.add_child(tv)
	h.add_child(main.help_button("forge"))
	v.add_child(h)
	v.add_child(UI.label("Que veux-tu fabriquer ?", 13, UI.TEXT_DIM))
	for c in CATEGORIES:
		var b: Button = main.icon_button(Art.tex(c[2]), c[1], _set_tab.bind(c[0]), 26, UI.ACCENT if tab == c[0] else UI.PANEL_LIGHT, 16)
		b.custom_minimum_size = Vector2(0, 46)
		b.tooltip_text = c[3]
		v.add_child(b)
	if tab != "unique":
		var sup := UI.button("Qualité supérieure : %s" % ("OUI" if superior else "non"), _toggle_superior,
			UI.GOOD if superior else UI.PANEL_LIGHT, 14)
		sup.tooltip_text = "Coûte 2 fois plus de ressources, +1 à la caractéristique."
		v.add_child(sup)
	v.add_child(UI.divider())
	var crew := GS.units_with_job("forge")
	v.add_child(UI.label("Forgerons  %d/%d" % [crew.size(), GS.worker_cap("forge")], 15, UI.ACCENT))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	for i in GS.worker_cap("forge"):
		if i < crew.size():
			var b2 := UI.card_button(Art.unit_of(crew[i]), "", _unassign_id.bind(crew[i]["id"]), false, true, Vector2(46, 46), 34)
			b2.tooltip_text = "%s niv.%d\nClic : le renvoyer" % [GS.unit_name(crew[i]), GS.unit_level(crew[i])]
			g.add_child(b2)
		elif i == crew.size():
			var add := UI.button("+", main.open_worker_picker.bind("forge"), UI.GOOD, 22, not GS.units_free().is_empty())
			add.custom_minimum_size = Vector2(46, 46)
			add.tooltip_text = "Affecter un citoyen libre"
			g.add_child(add)
		else:
			g.add_child(UI.slot(null, "", "Place libre", 34))
	v.add_child(g)
	var bonus := mini(maxi(crew.size() - 1, 0), GS.levels["forge"])
	var bl := UI.label("Bonus des forgerons : +%d" % bonus if not crew.is_empty() else "Il faut au moins 1 forgeron", 12,
		UI.TEXT_DIM if not crew.is_empty() else UI.BAD)
	bl.tooltip_text = "Chaque forgeron après le premier ajoute +1 à la caractéristique (max = niveau de la forge)."
	bl.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(bl)
	var upk := UI.icon_label(Art.icon("coin"), "Entretien -%d/tour" % GS.upkeep("forge"), 12, UI.TEXT_DIM, 18)
	v.add_child(upk)
	return p


# --- Centre: the recipe table ------------------------------------------------------------------
func _recipes() -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 10)
	var v := UI.vbox(6)
	p.add_child(v)
	if tab == "unique":
		v.add_child(UI.header("Outils d'amélioration", "items/pioche_2", 15))
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		for key in Data.UNIQUE_ITEMS:
			g.add_child(_recipe_card("unique", key, Data.UNIQUE_ITEMS[key]["tier"]))
		v.add_child(g)
		v.add_child(UI.label("Un outil est consommé quand tu améliores la MINE ou la SCIERIE.", 12, UI.TEXT_DIM))
	else:
		var table: Dictionary = Data.EQUIP if tab == "equip" else Data.STRUCTURES
		var g2 := GridContainer.new()
		g2.columns = table.size() + 1
		g2.add_theme_constant_override("h_separation", 6)
		g2.add_theme_constant_override("v_separation", 6)
		g2.add_child(Control.new())
		for key in table:
			g2.add_child(UI.label(table[key]["name"], 15, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
		for tier in [1, 2, 3]:
			g2.add_child(_tier_label(tier))
			for key in table:
				g2.add_child(_recipe_card(tab, key, tier))
		v.add_child(g2)
	if message != "":
		v.add_child(UI.label(message, 13, UI.ACCENT))
	return p


func _tier_label(tier: int) -> Control:
	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.x = 58
	var ic := Art.rect(Art.tex(TIER_ICONS[tier - 1]), 28)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	v.add_child(UI.label(Data.TIER_NAMES[tier - 1].capitalize(), 13, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	if tier > GS.levels["forge"]:
		v.add_child(UI.icon_label(Art.icon("lock"), "niv.%d" % tier, 11, UI.BAD, 14))
	v.tooltip_text = "Rareté %d (%s)" % [tier, Data.TIER_NAMES[tier - 1]]
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	return v


func _recipe_card(kind: String, key: String, tier: int) -> Control:
	var allowed: bool = tier <= GS.levels["forge"]
	var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 6)
	p.custom_minimum_size = Vector2(214, 0)
	if not allowed:
		p.modulate = Color(0.55, 0.55, 0.6)
	var outer := UI.hbox(6)
	p.add_child(outer)
	outer.add_child(UI.slot(Art.recipe(kind, key, tier), "", "", 38))
	var v := UI.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(v)
	if kind == "unique":
		var u: Dictionary = Data.UNIQUE_ITEMS[key]
		v.add_child(UI.label(u["name"], 14))
		if GS.has_unique(key):
			v.add_child(UI.icon_label(Art.icon("check"), "Déjà dans l'inventaire", 11, UI.GOOD, 14))
		else:
			v.add_child(UI.label("Pour " + u["for"], 11, UI.TEXT_DIM))
	elif kind == "equip":
		var d: Dictionary = Data.EQUIP[key]
		v.add_child(UI.stat_row({d["stat"]: d["values"][tier - 1] + (1 if superior else 0)}, 13, 16, ["atk", "spd", "mag"]))
	else:
		var s: Dictionary = Data.STRUCTURES[key]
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
		var il := UI.icon_label(Art.icon(ic), val, 12, UI.TEXT, 16)
		il.tooltip_text = "%s - se place : %s" % [s["desc"], where]
		il.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(il)
	var c := GS.recipe_cost(kind, key, tier, superior and kind != "unique")
	var afford := GS.can_afford(c["res"], c["coins"])
	v.add_child(UI.cost_row(c["res"], c["coins"]))
	if allowed:
		var b := UI.button("Fabriquer", _craft.bind(kind, key, tier), UI.ACCENT, 12,
			afford and GS.free_queue() >= 0 and GS.units_with_job("forge").size() > 0)
		if not afford:
			b.tooltip_text = "Ressources insuffisantes"
		elif GS.units_with_job("forge").is_empty():
			b.tooltip_text = "Il faut au moins 1 forgeron"
		elif GS.free_queue() < 0:
			b.tooltip_text = "Tous les fours sont occupés"
		v.add_child(b)
	return p


# --- Right: furnaces and upgrade ---------------------------------------------------------------
func _furnaces() -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	var v := UI.vbox(6)
	p.add_child(v)
	v.add_child(UI.header("Les fours", "icons/hourglass", 15))
	v.add_child(UI.label("Chaque commande sort à la fin du tour.", 11, UI.TEXT_DIM))
	for i in GS.queues.size():
		var row := UI.hbox(8)
		if GS.queue_unlocked[i]:
			var job = GS.queues[i]
			if job is Dictionary:
				row.add_child(UI.slot(Art.recipe(job["kind"], job["key"], job["tier"]), "", "", 30))
				var jl := UI.label(GS.job_name(job), 13, UI.TEXT)
				jl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(jl)
			else:
				row.add_child(UI.slot(null, "", "", 30))
				var fl := UI.label("Four %d libre" % (i + 1), 13, UI.TEXT_DIM)
				fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(fl)
		elif GS.levels["forge"] < Data.QUEUE_FORGE_LEVEL[i]:
			var s := UI.slot(Art.icon("lock"), "", "", 30)
			s.modulate = Color(0.6, 0.6, 0.6)
			row.add_child(s)
			var ll := UI.label("FORGE niveau %d" % Data.QUEUE_FORGE_LEVEL[i], 12, UI.TEXT_DIM)
			ll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(ll)
		else:
			var b: Button = main.icon_button(Art.icon("coin"), "Construire un four  %d" % Data.QUEUE_PRICE[i], _buy_queue.bind(i), 18,
				UI.ACCENT, 12)
			b.disabled = GS.coins < Data.QUEUE_PRICE[i]
			b.custom_minimum_size = Vector2(230, 34)
			row.add_child(b)
		v.add_child(row)
	return p


func _upgrade_panel() -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	var v := UI.vbox(5)
	p.add_child(v)
	var info := GS.upgrade_info("forge")
	if info.is_empty():
		v.add_child(UI.header("Amélioration", "icons/star", 15))
		v.add_child(UI.label("Niveau maximum atteint", 15, UI.GOOD))
		return p
	v.add_child(UI.header("Passer au niveau %d" % (GS.levels["forge"] + 1), "icons/star", 15))
	v.add_child(UI.label("La forge s'améliore après la mine et la scierie.", 11, UI.TEXT_DIM))
	for b in info["needs"]:
		var ok: bool = GS.levels[b] >= info["needs"][b]
		v.add_child(UI.icon_label(Art.tex("town/" + b), "%s niveau %d" % [b.to_upper(), info["needs"][b]], 13,
			UI.GOOD if ok else UI.BAD, 18))
	var cost := UI.hbox(8)
	for r in info["res"]:
		var ok2: bool = GS.res[r] >= info["res"][r]
		var il := UI.icon_label(Art.resource(r), "%d/%d" % [GS.res[r], info["res"][r]], 12, UI.GOOD if ok2 else UI.BAD, 18)
		il.tooltip_text = Data.RES_NAMES[r]
		cost.add_child(il)
	cost.add_child(UI.icon_label(Art.icon("coin"), "%d/%d" % [GS.coins, info["coins"]], 12, UI.GOOD if GS.coins >= info["coins"] else UI.BAD, 18))
	v.add_child(cost)
	v.add_child(UI.button("Améliorer", _upgrade, UI.ACCENT, 15, GS.upgrade_missing("forge").is_empty()))
	return p


func _toggle_superior() -> void:
	superior = not superior
	_build()


func _set_tab(t: String) -> void:
	tab = t
	message = ""
	_build()


func _craft(kind: String, key: String, tier: int) -> void:
	var err := GS.craft(kind, key, tier, superior and kind != "unique")
	Sfx.play("anvil" if err == "" else "error")
	message = err if err != "" else "Commande lancée : elle sortira du four à la fin du tour."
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
