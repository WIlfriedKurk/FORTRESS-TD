extends Control
## MINE and SCIERIE, each in its own place and with its own layout:
## - MINE: inside a lit tunnel. Left, the shaft: galleries (veins) listed from the surface down.
##   Right, the building card, the miners' crew and the upgrade.
## - SCIERIE: a forest clearing. Top, the building, the lumberjacks and the upgrade side by side.
##   Bottom, the plots (veins) in a row, like fields around the sawmill.

var main: Control
var building := "mine"
var root: Control
var message := ""
var view := {}
var time := 0.0


func _ready() -> void:
	if building == "mine":
		view = World3D_Kit.room_view(self, "mine", Vector3(0, -5.5, 2.3), Vector3(0, 9, 1.4), 58.0, "night", 0.35)
	else:
		view = World3D_Kit.room_view(self, "sawmill", Vector3(0, -7.5, 3.4), Vector3(0, 7, 1.0), 55.0, "dusk", 0.6)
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
	World3D_Kit.drift(view, time, 0.18)


func _build() -> void:
	if not is_inside_tree():
		return
	UI.clear(root)
	if building == "mine":
		_build_mine()
	else:
		_build_sawmill()


func _name() -> String:
	return "MINE" if building == "mine" else "SCIERIE"


func _tiers() -> Array:
	return Data.MINE_TIERS if building == "mine" else Data.SAW_TIERS


# --- MINE --------------------------------------------------------------------------------------
func _build_mine() -> void:
	var cols := UI.hbox(12)
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cols)
	# The shaft: galleries from the surface down.
	var shaft := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	shaft.custom_minimum_size.x = 450
	shaft.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cols.add_child(shaft)
	var sv := UI.vbox(6)
	shaft.add_child(sv)
	sv.add_child(UI.header("Le puits  -  %d/%d galeries ouvertes" % [GS.veins[building], GS.vein_cap(building)], "res/pierre"))
	sv.add_child(UI.label("Chaque mineur creuse 2 fois par tour dans les galeries ouvertes.", 12, UI.TEXT_DIM))
	var list := GS.vein_list(building)
	for i in list.size():
		sv.add_child(_gallery_row(i, list[i]))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(sp)
	var right := UI.vbox(10)
	right.custom_minimum_size.x = 330
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cols.add_child(right)
	right.add_child(_title_card())
	right.add_child(_crew_card("Équipe de mineurs", 5))
	right.add_child(_upgrade_panel())
	if message != "":
		right.add_child(_message())


func _gallery_row(i: int, vein: Dictionary) -> Control:
	var open: bool = i < GS.veins[building]
	var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 8)
	if not open:
		p.modulate = Color(0.7, 0.68, 0.72)
	var h := UI.hbox(8)
	p.add_child(h)
	var depth := UI.label("-%d" % (i + 1), 18, UI.ACCENT)
	depth.custom_minimum_size.x = 28
	depth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	depth.tooltip_text = "Profondeur de la galerie"
	depth.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(depth)
	h.add_child(Art.rect(Art.resource(vein["drops"].keys()[0]), 34))
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label(vein["name"], 15))
	v.add_child(_drop_chips(vein["drops"]))
	h.add_child(_vein_state(i))
	return p


# --- SCIERIE -----------------------------------------------------------------------------------
func _build_sawmill() -> void:
	var v := UI.vbox(10)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(v)
	var top := UI.hbox(12)
	v.add_child(top)
	var tc := _title_card()
	tc.custom_minimum_size.x = 330
	top.add_child(tc)
	var cc := _crew_card("Bûcherons", 7)
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cc)
	var up := _upgrade_panel()
	up.custom_minimum_size.x = 300
	top.add_child(up)
	if message != "":
		v.add_child(_message())
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	var plots := UI.panel(UI.PANEL, Color.TRANSPARENT, 10)
	v.add_child(plots)
	var pv := UI.vbox(6)
	plots.add_child(pv)
	pv.add_child(UI.header("Les parcelles  -  %d/%d exploitées" % [GS.veins[building], GS.vein_cap(building)], "res/chene"))
	var row := UI.hbox(8)
	pv.add_child(row)
	var list := GS.vein_list(building)
	for i in list.size():
		row.add_child(_plot_card(i, list[i]))


func _plot_card(i: int, vein: Dictionary) -> Control:
	var open: bool = i < GS.veins[building]
	var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 8)
	p.custom_minimum_size = Vector2(194, 0)
	if not open:
		p.modulate = Color(0.7, 0.68, 0.72)
	var v := UI.vbox(4)
	p.add_child(v)
	var head := UI.hbox(6)
	head.add_child(Art.rect(Art.resource(vein["drops"].keys()[0]), 30))
	var name := UI.label(vein["name"], 14)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size.x = 130
	head.add_child(name)
	v.add_child(head)
	for k in vein["drops"]:
		var r := UI.hbox(4)
		r.add_child(Art.rect(Art.resource(k), 16))
		var bar := UI.bar(vein["drops"][k], 100, Data.RES_COLORS[k], 110, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(bar)
		r.add_child(UI.label("%d %%" % vein["drops"][k], 11, UI.TEXT_DIM))
		r.tooltip_text = "%s : %d %% des coupes" % ["Pièces" if k == "coins" else Data.RES_NAMES[k], vein["drops"][k]]
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(r)
	v.add_child(_vein_state(i))
	return p


# --- Shared pieces -----------------------------------------------------------------------------
func _title_card() -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	var v := UI.vbox(6)
	p.add_child(v)
	var h := UI.hbox(10)
	h.add_child(Art.rect(Art.tex("town/" + building), 46))
	var tv := UI.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(_name(), 26, UI.ACCENT))
	var pips := UI.hbox(4)
	for i in Data.MAX_LEVEL:
		var star := Art.rect(Art.icon("star"), 16)
		star.modulate = Color.WHITE if i < GS.levels[building] else Color(0.3, 0.28, 0.32)
		pips.add_child(star)
	pips.add_child(UI.label("niveau %d" % GS.levels[building], 13, UI.TEXT_DIM))
	tv.add_child(pips)
	h.add_child(tv)
	h.add_child(main.help_button(building))
	v.add_child(h)
	var stock := UI.hbox(12)
	for r in _tiers():
		var il := UI.icon_label(Art.resource(r), str(GS.res[r]), 16, UI.TEXT, 26)
		il.tooltip_text = "%s en stock" % Data.RES_NAMES[r]
		il.mouse_filter = Control.MOUSE_FILTER_PASS
		stock.add_child(il)
	var upk := UI.icon_label(Art.icon("coin"), "-%d/tour" % GS.upkeep(building), 14, UI.TEXT_DIM, 20)
	upk.tooltip_text = "Entretien : 2 pièces par ouvrier, payé à la fin du tour"
	upk.mouse_filter = Control.MOUSE_FILTER_PASS
	stock.add_child(upk)
	v.add_child(stock)
	return p


func _crew_card(title: String, columns: int) -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	var v := UI.vbox(6)
	p.add_child(v)
	var crew := GS.units_with_job(building)
	v.add_child(UI.header("%s  %d/%d" % [title, crew.size(), GS.worker_cap(building)], "units/paysan", 15))
	var slots := GridContainer.new()
	slots.columns = columns
	slots.add_theme_constant_override("h_separation", 4)
	slots.add_theme_constant_override("v_separation", 4)
	for i in GS.worker_cap(building):
		if i < crew.size():
			var b := UI.card_button(Art.unit_of(crew[i]), "", _unassign_id.bind(crew[i]["id"]), false, true, Vector2(52, 52), 40)
			b.tooltip_text = "%s niv.%d\nClic : le renvoyer" % [GS.unit_name(crew[i]), GS.unit_level(crew[i])]
			slots.add_child(b)
		elif i == crew.size():
			var add := UI.button("+", main.open_worker_picker.bind(building), UI.GOOD, 24, not GS.units_free().is_empty())
			add.custom_minimum_size = Vector2(52, 52)
			add.tooltip_text = "Affecter un citoyen libre (les paysans d'abord)"
			slots.add_child(add)
		else:
			slots.add_child(UI.slot(null, "", "Place libre", 40))
	v.add_child(slots)
	var yields := _expected()
	var prow := UI.hbox(10)
	prow.add_child(UI.label("Par tour :", 13, UI.TEXT_DIM))
	if yields.is_empty():
		prow.add_child(UI.label("rien, affecte un ouvrier", 13, UI.BAD))
	for k in yields:
		prow.add_child(UI.icon_label(Art.resource(k), "+%.1f" % yields[k], 14, UI.GOOD, 20))
	v.add_child(prow)
	return p


func _drop_chips(drops: Dictionary) -> HBoxContainer:
	var h := UI.hbox(10)
	for k in drops:
		var il := UI.icon_label(Art.resource(k), "%d %%" % drops[k], 12, UI.TEXT_DIM, 16)
		il.tooltip_text = "%s : %d %% des tirages" % ["Pièces" if k == "coins" else Data.RES_NAMES[k], drops[k]]
		il.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(il)
	return h


## Open mark, "Ouvrir" button, or why it is locked.
func _vein_state(i: int) -> Control:
	var n: int = GS.veins[building]
	if i < n:
		var ok := UI.icon_label(Art.icon("check"), "Ouverte" if building == "mine" else "Exploitée", 12, UI.GOOD, 18)
		ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return ok
	if i == n and n < GS.vein_cap(building):
		var price: int = Data.VEIN_OPEN_COST[n]
		var b: Button = main.icon_button(Art.icon("coin"), "Ouvrir  %d" % price, _open_vein, 18, UI.ACCENT, 13)
		b.disabled = GS.coins < price
		b.custom_minimum_size = Vector2(110, 32)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return b
	var why := "%s niv. %d" % [_name(), GS.levels[building] + 1] if i == n else "Ouvre la précédente"
	var l := UI.icon_label(Art.icon("lock"), why, 11, UI.BAD if i == n else UI.TEXT_DIM, 16)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _message() -> Control:
	var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 8)
	p.add_child(UI.label(message, 14, UI.ACCENT))
	return p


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


func _upgrade_panel() -> Control:
	var p := UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	var v := UI.vbox(5)
	p.add_child(v)
	var info := GS.upgrade_info(building)
	if info.is_empty():
		v.add_child(UI.header("Amélioration", "icons/star", 15))
		v.add_child(UI.label("Niveau maximum atteint", 15, UI.GOOD))
		return p
	v.add_child(UI.header("Passer au niveau %d" % (GS.levels[building] + 1), "icons/star", 15))
	if info["item"] != "":
		var has: bool = GS.has_unique(info["item"])
		v.add_child(UI.icon_label(Art.tex("items/" + info["item"]), "%s (fabriqué à la FORGE)" % Data.UNIQUE_ITEMS[info["item"]]["name"],
			13, UI.GOOD if has else UI.BAD, 20))
	for b in info["needs"]:
		var ok: bool = GS.levels[b] >= info["needs"][b]
		v.add_child(UI.icon_label(Art.tex("town/" + b), "%s niveau %d" % [b.to_upper(), info["needs"][b]], 13,
			UI.GOOD if ok else UI.BAD, 20))
	var cost := UI.hbox(10)
	for r in info["res"]:
		var ok2: bool = GS.res[r] >= info["res"][r]
		var il := UI.icon_label(Art.resource(r), "%d/%d" % [GS.res[r], info["res"][r]], 13, UI.GOOD if ok2 else UI.BAD, 20)
		il.tooltip_text = Data.RES_NAMES[r]
		cost.add_child(il)
	cost.add_child(UI.icon_label(Art.icon("coin"), "%d/%d" % [GS.coins, info["coins"]], 13,
		UI.GOOD if GS.coins >= info["coins"] else UI.BAD, 20))
	v.add_child(cost)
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
	message = ("Nouvelle galerie ouverte !" if building == "mine" else "Nouvelle parcelle exploitée !") if ok else ""
	_build()


func _upgrade() -> void:
	var ok := GS.upgrade(building)
	Sfx.play("upgrade" if ok else "error")
	message = "Bâtiment amélioré !" if ok else ""
	_build()
