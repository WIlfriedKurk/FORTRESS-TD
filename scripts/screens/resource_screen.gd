extends Control
## MINE and SCIERIE: workers, veins (filons) with drop rates, upkeep and upgrade.

var main: Control
var building := "mine"
var body: Control
var message := ""


func _ready() -> void:
	add_child(UI.background("cave" if building == "mine" else "planks"))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.offset_bottom = -90
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	body = UI.vbox(12)
	margin.add_child(body)
	add_child(main.make_bottom_tabs([UI.button("< Ville", main.show_screen.bind("town"), UI.PANEL_LIGHT, 20)]))
	GS.changed.connect(_build)
	_build()


func _build() -> void:
	if not is_inside_tree():
		return
	UI.clear(body)
	var title := "MINE" if building == "mine" else "SCIERIE"
	var lv: int = GS.levels[building]
	var tiers: Array = Data.MINE_TIERS if building == "mine" else Data.SAW_TIERS

	# Header: building, level stars, upkeep, and the stock of what it produces.
	var head := UI.panel(UI.PANEL, Color.TRANSPARENT, 10)
	var hr := UI.hbox(14)
	head.add_child(hr)
	hr.add_child(Art.rect(Art.tex("town/" + building), 52))
	var t := UI.label("%s  niv. %d" % [title, lv], 26, UI.ACCENT)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hr.add_child(t)
	for i in Data.MAX_LEVEL:
		var star := Art.rect(Art.icon("stat_mag"), 22)
		star.modulate = Color.WHITE if i < lv else Color(0.25, 0.22, 0.2)
		hr.add_child(star)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(spacer)
	var stock := UI.hbox(12)
	stock.add_child(UI.label("Stock :", 14, UI.TEXT_DIM))
	for r in tiers:
		stock.add_child(UI.icon_label(Art.resource(r), str(GS.res[r]), 17, UI.TEXT, 30))
	hr.add_child(stock)
	var up := UI.icon_label(Art.icon("coin"), "-%d / tour" % GS.upkeep(building), 16, UI.TEXT, 26)
	up.tooltip_text = "Entretien : 2 pièces par ouvrier et par niveau, payé en fin de tour"
	hr.add_child(up)
	hr.add_child(main.help_button(building))
	body.add_child(head)

	var cols := UI.hbox(12)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)

	# Left column: worker slots, expected production, upgrade.
	var left := UI.vbox(8)
	left.custom_minimum_size.x = 330
	cols.add_child(left)
	var wp := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	var wv := UI.vbox(6)
	wp.add_child(wv)
	wv.add_child(UI.header("Ouvriers  %d/%d" % [GS.units_with_job(building).size(), GS.worker_cap(building)], "units/paysan"))
	var slots := GridContainer.new()
	slots.columns = 5
	slots.add_theme_constant_override("h_separation", 4)
	slots.add_theme_constant_override("v_separation", 4)
	var crew := GS.units_with_job(building)
	for i in GS.worker_cap(building):
		if i < crew.size():
			var b := UI.card_button(Art.unit_of(crew[i]), "", _unassign_id.bind(crew[i]["id"]), false, true, Vector2(52, 52), 40)
			b.tooltip_text = "%s (clic : retirer)" % GS.unit_name(crew[i])
			slots.add_child(b)
		elif i == crew.size():
			var add := UI.button("+", main.open_worker_picker.bind(building), UI.GOOD, 24, not GS.units_free().is_empty())
			add.custom_minimum_size = Vector2(52, 52)
			add.tooltip_text = "Affecter un citoyen libre (les paysans d'abord)"
			slots.add_child(add)
		else:
			slots.add_child(UI.slot(null, "", "Place libre", 40))
	wv.add_child(slots)
	left.add_child(wp)

	var pp := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 10)
	var pv := UI.vbox(4)
	pp.add_child(pv)
	pv.add_child(UI.header("Production / tour", "icons/hourglass", 15))
	var yields := _expected()
	var prow := UI.hbox(12)
	if yields.is_empty():
		prow.add_child(UI.label("Aucune : affecte un ouvrier !", 14, UI.BAD))
	for k in yields:
		prow.add_child(UI.icon_label(Art.resource(k), "%.1f" % yields[k], 15, UI.GOOD, 24))
	pv.add_child(prow)
	left.add_child(pp)
	left.add_child(_upgrade_panel())
	if message != "":
		left.add_child(UI.label(message, 14, UI.ACCENT))

	# Right: veins.
	var right := UI.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UI.header("Filons  %d/%d ouverts  -  max %d au niveau %d" % [GS.veins[building], 6,
		GS.vein_cap(building), lv], "res/" + tiers[0]))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	var list := GS.vein_list(building)
	for i in list.size():
		grid.add_child(_vein_card(i, list[i]))


## Average yield per turn with the current workers and open veins.
func _expected() -> Dictionary:
	var out := {}
	var draws := GS.units_with_job(building).size() * Data.DRAWS_PER_WORKER
	var list := GS.vein_list(building)
	var open: int = GS.veins[building]
	for d in draws:
		var drops: Dictionary = list[d % open]["drops"]
		for k in drops:
			var amount: float = (2.0 + GS.levels[building]) if k == "coins" else 1.0
			out[k] = out.get(k, 0.0) + drops[k] / 100.0 * amount
	return out


func _vein_card(i: int, vein: Dictionary) -> Control:
	var open: bool = i < GS.veins[building]
	var p := UI.panel(UI.PANEL_DARK if open else UI.PANEL, Color.TRANSPARENT, 10)
	p.custom_minimum_size = Vector2(286, 0)
	if not open:
		p.modulate = Color(0.75, 0.72, 0.7)
	var v := UI.vbox(3)
	p.add_child(v)
	var main_res: String = vein["drops"].keys()[0]
	var head := UI.hbox(6)
	head.add_child(Art.rect(Art.resource(main_res), 30))
	var hv := UI.vbox(-2)
	hv.add_child(UI.label("Filon %d" % (i + 1), 11, UI.TEXT_DIM))
	hv.add_child(UI.label(vein["name"], 15, UI.TEXT))
	head.add_child(hv)
	if open:
		var s := Control.new()
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(s)
		head.add_child(Art.rect(Art.icon("check"), 20))
	v.add_child(head)
	# Drop rates are always shown (doc page 9).
	for k in vein["drops"]:
		var row := UI.hbox(6)
		row.add_child(Art.rect(Art.resource(k), 18))
		var name_l := UI.label("Pièces" if k == "coins" else Data.RES_NAMES[k], 12, UI.TEXT_DIM)
		name_l.custom_minimum_size.x = 80
		row.add_child(name_l)
		var bar := UI.bar(vein["drops"][k], 100, Data.RES_COLORS[k], 100, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		row.add_child(UI.label("%d %%" % vein["drops"][k], 12))
		v.add_child(row)
	if not open:
		var n: int = GS.veins[building]
		if i == n and n < GS.vein_cap(building):
			var price: int = Data.VEIN_OPEN_COST[n]
			var b: Button = main.icon_button(Art.icon("coin"), "Ouvrir : %d" % price, _open_vein, 20, UI.ACCENT, 14)
			b.disabled = GS.coins < price
			b.custom_minimum_size.y = 34
			v.add_child(b)
		elif i == n:
			v.add_child(UI.icon_label(Art.icon("lock"), "%s niveau %d requis" % ["MINE" if building == "mine" else "SCIERIE",
				GS.levels[building] + 1], 12, UI.BAD, 18))
		else:
			v.add_child(UI.icon_label(Art.icon("lock"), "Ouvre d'abord le filon précédent", 12, UI.TEXT_DIM, 18))
	return p

func _upgrade_panel() -> Control:
	var p := UI.panel(UI.PANEL)
	var v := UI.vbox(6)
	p.add_child(v)
	var info := GS.upgrade_info(building)
	if info.is_empty():
		v.add_child(UI.label("Niveau maximum atteint", 18, UI.GOOD))
		return p
	v.add_child(UI.header("Niveau %d" % (GS.levels[building] + 1), "icons/stat_mag"))
	if info["item"] != "":
		var has: bool = GS.has_unique(info["item"])
		v.add_child(UI.icon_label(Art.tex("items/" + info["item"]), "%s (FORGE)" % Data.UNIQUE_ITEMS[info["item"]]["name"],
			14, UI.GOOD if has else UI.BAD, 22))
	for b in info["needs"]:
		var ok: bool = GS.levels[b] >= info["needs"][b]
		v.add_child(UI.icon_label(Art.tex("town/" + b), "%s niveau %d" % [b.to_upper(), info["needs"][b]], 14,
			UI.GOOD if ok else UI.BAD, 22))
	for r in info["res"]:
		var ok2: bool = GS.res[r] >= info["res"][r]
		v.add_child(UI.icon_label(Art.resource(r), "%s : %d/%d" % [Data.RES_NAMES[r], GS.res[r], info["res"][r]],
			14, UI.GOOD if ok2 else UI.BAD, 22))
	var okc: bool = GS.coins >= info["coins"]
	v.add_child(UI.icon_label(Art.icon("coin"), "Pièces : %d/%d" % [GS.coins, info["coins"]], 14,
		UI.GOOD if okc else UI.BAD, 22))
	v.add_child(UI.button("Améliorer", _upgrade, UI.ACCENT, 16, GS.upgrade_missing(building).is_empty()))
	return p


func _assign() -> void:
	var ok := GS.assign_worker(building)
	Sfx.play("place" if ok else "error")
	message = "" if ok else "Aucune unité libre."
	_build()


func _unassign_id(unit_id: int) -> void:
	message = ""
	Sfx.play("remove")
	GS.unassign_worker_id(unit_id)


func _unassign() -> void:
	message = ""
	Sfx.play("remove")
	GS.unassign_worker(building)


func _open_vein() -> void:
	var ok := GS.open_vein(building)
	if ok:
		Sfx.play("pickaxe" if building == "mine" else "hit")
		Sfx.play("coin", -6.0)
	message = "Nouveau filon ouvert !" if ok else ""
	_build()


func _upgrade() -> void:
	var ok := GS.upgrade(building)
	Sfx.play("upgrade" if ok else "error")
	message = "Bâtiment amélioré !" if ok else ""
	_build()
