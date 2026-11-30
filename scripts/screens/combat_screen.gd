extends Control
## PORTE / MENU COMBAT: preparation on two 3x3 grids (muraille + terrain), then automatic waves.
## Elements (Feu > Bois > Vent > Feu), special enemies, bosses with abilities, and lots of juice:
## hit flashes, knockback, crits, hit-stop, slow motion, screen shake, flying coins, kill streaks.

var main: Control

const S := 4.0                 # art pixel -> screen pixel (background is 320x164 art pixels)
const CELL := 64.0
const GRID_X := 544.0
const WALL_Y := 12.0
const FIELD_Y := 252.0
const GATE_Y := 248.0          # front edge of the wall, where enemies hit the gate
const SPAWN_Y := 700.0
const COIN_TARGET := Vector2(60, 214)

var phase := "prep"            # prep | battle | won | done
var sel := {}                  # selected occupant to place / move
var sel_unit := -1             # unit shown in the equipment panel
var tab := "citoyen"
var hover_cell := {}
var message := ""

var bottom: PanelContainer
var left_panel: PanelContainer
var right_panel: PanelContainer
var chest_side: PanelContainer
var wheel: Control
var left_col: VBoxContainer

# Battle state.
var waves: Array = []
var wave_idx := 0
var spawn_queue: Array = []
var spawn_timer := 0.0
var pause_timer := 0.0
var defenders: Array = []
var enemies: Array = []
var shots: Array = []
var texts: Array = []
var particles: Array = []
var coins_fx: Array = []
var banners: Array = []
var boss_ref := {}
var gate_hp := 100.0
var gate_max := 100.0
var earned_coins := 0
var earned_souls := 0
var earned_pearls := 0
var gate_hits := 0
var wave_total := 0
var wave_killed := 0
var wave_sig := ""
var inspect := {}          # pinned info target {kind, ref}
var tip: PanelContainer
var gate_panel: PanelContainer
var wave_panel: PanelContainer
var wave_box: VBoxContainer
var kills := 0
var fallen: Array = []     # units killed this battle (lost for good): {id, type, element, name}
var cur_src := {}          # defender whose attack is being resolved (gets the kill and its XP)
var saves_left := 0        # "Dernier rempart" rescues left in this battle
var boss_killed := false
var victory := {}          # report + level-ups kept while the boss reward is being chosen
var reward_choices: Array = []
var reward_done := ""
var streak: Array = []
var speed := 1.0
var time := 0.0
var battle_time := 0.0
var shake := 0.0
var hitstop := 0.0
var slowmo := 0.0
var won_timer := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	_setup_3d()
	waves = GS.build_waves()
	gate_max = GS.gate_max_hp()
	gate_hp = gate_max
	tip = UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.visible = false
	tip.custom_minimum_size.x = 330
	add_child(tip)
	GS.changed.connect(_rebuild_ui)
	_rebuild_ui()


# =============================================================================================
# Geometry
# =============================================================================================
func cell_rect(zone: String, idx: int) -> Rect2:
	var col := idx % 3
	var row := idx / 3
	var y0 := WALL_Y if zone == "wall" else FIELD_Y
	return Rect2(GRID_X + col * CELL, y0 + row * CELL, CELL, CELL)


func cell_at(p: Vector2) -> Dictionary:
	for zone in ["wall", "field"]:
		for i in 9:
			if cell_rect(zone, i).has_point(p):
				return {"zone": zone, "idx": i}
	return {}


func lane_x(col: int) -> float:
	return GRID_X + (col + 0.5) * CELL


# =============================================================================================
# UI: gate panel and wave panel (separate), right panel, bottom cards, drag and drop, tooltips
# =============================================================================================
const SPECIAL_DESC := {
	"chevalier": "Grande taillade : x2 dégâts à tous les ennemis proches, sur 3 couloirs.",
	"heros": "Aura héroïque : les alliés à 1 case (et lui-même) gagnent +40 % de dégâts, +40 % de vitesse, -30 % de dégâts subis pendant 5 s et récupèrent 20 % de PV.",
	"sorcier": "Pluie de météores : 5 météores frappent les ennemis (x2.2 dégâts, petite zone).",
	"archer": "Volée : 4 flèches à la fois (x1.2 dégâts chacune).",
	"mage": "Boule de magie : x2 dégâts dans une zone.",
}


func _rebuild_ui() -> void:
	if not is_inside_tree():
		return
	for n in [bottom, left_col, right_panel]:
		if n:
			n.queue_free()
	bottom = null
	if phase == "prep":
		_build_bottom()
	_build_left()
	_build_right()
	if phase == "prep":
		_sync_prep_models()
	queue_redraw()


func _build_left() -> void:
	left_col = UI.vbox(8)
	left_col.position = Vector2(14, 10)
	left_col.custom_minimum_size = Vector2(310, 0)
	add_child(left_col)
	# Gate.
	gate_panel = UI.panel(Color(UI.PANEL, 0.95), Color.TRANSPARENT, 12)
	left_col.add_child(gate_panel)
	var gv := UI.vbox(4)
	gate_panel.add_child(gv)
	var gh := UI.hbox(8)
	gh.add_child(Art.rect(Art.tex("town/porte"), 40))
	var gt := UI.label("PORTE", 20, UI.ACCENT)
	gt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gh.add_child(gt)
	var hp_l := UI.label("", 22)
	hp_l.name = "GateHP"
	hp_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gh.add_child(hp_l)
	gv.add_child(gh)
	var gbar := UI.bar(gate_hp, gate_max, Color("#e05040"), 284, 20)
	gbar.name = "GateBar"
	gv.add_child(gbar)
	var gi := UI.hbox(12)
	var lv := GS.talent_level("porte")
	var tl := UI.icon_label(Art.tex("structures/tour_2"), "Renfort +%d" % (lv * Data.GATE_HP_PER_LEVEL), 13, UI.TEXT_DIM, 20)
	tl.tooltip_text = "Talent « Porte renforcée » niveau %d" % lv
	gi.add_child(tl)
	var hits := UI.icon_label(Art.icon("stat_atk"), "", 13, UI.TEXT_DIM, 18)
	hits.name = "GateHits"
	gi.add_child(hits)
	var lost := UI.icon_label(Art.icon("stat_hp"), "", 13, UI.TEXT_DIM, 18)
	lost.name = "Lost"
	lost.tooltip_text = "Unités mortes pendant ce combat (perdues définitivement)"
	gi.add_child(lost)
	gv.add_child(gi)
	# Waves.
	wave_panel = UI.panel(Color(UI.PANEL, 0.95), Color.TRANSPARENT, 12)
	left_col.add_child(wave_panel)
	wave_box = UI.vbox(5)
	wave_panel.add_child(wave_box)
	wave_sig = ""
	_fill_wave_panel()
	_update_battle_labels()


func _fill_wave_panel() -> void:
	UI.clear(wave_box)
	if phase == "prep":
		wave_box.add_child(UI.header("Vagues (%d)" % waves.size(), "enemies/gobelin"))
		for w in waves.size():
			wave_box.add_child(_wave_row(w, waves[w]))
		return
	var w: int = mini(wave_idx, waves.size() - 1)
	var el: String = waves[w]["element"]
	var head := UI.hbox(8)
	head.add_child(UI.label("VAGUE %d / %d" % [w + 1, waves.size()], 20, UI.ACCENT))
	head.add_child(Art.rect(Art.element(el), 22))
	head.add_child(UI.label(Data.ELEMENTS[el]["name"], 15, Data.ELEMENTS[el]["color"].lightened(0.3)))
	wave_box.add_child(head)
	var prog := UI.bar(wave_killed, maxi(1, wave_total), UI.GOOD, 284, 12)
	prog.tooltip_text = "%d / %d ennemis vaincus dans cette vague" % [wave_killed, wave_total]
	wave_box.add_child(prog)
	# What is still coming (on the field + not spawned yet).
	var left := {}
	for e in enemies:
		left[e["type"]] = left.get(e["type"], 0) + 1
	for e in spawn_queue:
		left[e["type"]] = left.get(e["type"], 0) + 1
	var row := UI.hbox(3)
	row.add_child(UI.label("Restants", 12, UI.TEXT_DIM))
	for k in left:
		row.add_child(UI.slot(Art.enemy(k), "x%d" % left[k], Data.enemy_def(k)["name"], 22))
	wave_box.add_child(row)
	if w + 1 < waves.size():
		var nxt := _wave_row(w + 1, waves[w + 1])
		nxt.modulate = Color(1, 1, 1, 0.7)
		wave_box.add_child(UI.label("Ensuite :", 12, UI.TEXT_DIM))
		wave_box.add_child(nxt)
	var loot := UI.hbox(10)
	loot.add_child(UI.icon_label(Art.icon("coin"), "+%d" % earned_coins, 15, UI.ACCENT, 22))
	loot.add_child(UI.icon_label(Art.icon("soul"), "+%d" % earned_souls, 15, Color("#c8b8ff"), 22))
	loot.add_child(UI.icon_label(Art.icon("pearl"), "+%d" % earned_pearls, 15, Color("#f0e0f8"), 22))
	loot.add_child(UI.icon_label(Art.enemy("gobelin"), "%d" % kills, 15, UI.TEXT, 22))
	wave_box.add_child(loot)


func _update_battle_labels() -> void:
	if gate_panel == null or not is_instance_valid(gate_panel):
		return
	var hp := gate_panel.find_child("GateHP", true, false) as Label
	if hp:
		hp.text = "%d / %d" % [maxi(0, ceili(gate_hp)), int(gate_max)]
		hp.add_theme_color_override("font_color", UI.BAD if gate_hp < gate_max * 0.3 else UI.TEXT)
	var bar := gate_panel.find_child("GateBar", true, false) as ProgressBar
	if bar:
		bar.value = gate_hp
	var hits := gate_panel.find_child("GateHits", true, false)
	if hits:
		var ls := hits.find_children("*", "Label", true, false)
		if not ls.is_empty():
			(ls[0] as Label).text = "%d coups subis" % gate_hits
	var lost := gate_panel.find_child("Lost", true, false)
	if lost:
		var ll := lost.find_children("*", "Label", true, false)
		if not ll.is_empty():
			(ll[0] as Label).text = "%d mort(s)" % fallen.size()
			(ll[0] as Label).add_theme_color_override("font_color", UI.BAD if not fallen.is_empty() else UI.TEXT_DIM)
	if phase != "prep":
		var sig := "%d|%d|%d|%d|%d|%d" % [wave_idx, enemies.size(), spawn_queue.size(), earned_coins, earned_pearls, wave_total]
		if sig != wave_sig:
			wave_sig = sig
			_fill_wave_panel()


## One wave: element badge, enemy sprites with counts, boss in gold.
func _wave_row(w: int, wave: Dictionary) -> HBoxContainer:
	var h := UI.hbox(3)
	var l := UI.label("V%d" % (w + 1), 13, UI.TEXT_DIM)
	l.custom_minimum_size.x = 24
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var el: String = wave["element"]
	var eb := Art.rect(Art.element(el), 20)
	eb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(eb)
	var counts := {}
	var boss := ""
	for e in wave["enemies"]:
		if e["boss"]:
			boss = e["type"]
		else:
			counts[e["type"]] = counts.get(e["type"], 0) + 1
	for k in Data.ENEMY_ORDER + Data.SPECIAL_ORDER:
		if counts.has(k):
			var d: Dictionary = Data.ENEMIES[k]
			var tip_txt: String = d["name"] + ("\n" + d["desc"] if d.has("desc") else "")
			var s := UI.slot(Art.enemy(k), "x%d" % counts[k], tip_txt, 24)
			if d.has("special"):
				s.add_theme_stylebox_override("panel", UI.tex_box("btn_wood_hover", 9, 4))
			h.add_child(s)
	var elites: Array = wave["enemies"].filter(func(x): return x.get("elite", "") != "")
	if not elites.is_empty():
		var names: Array = []
		for x in elites:
			names.append("%s %s : %s" % [Data.enemy_def(x["type"])["name"], Data.ELITE_AFFIXES[x["elite"]]["name"],
				Data.ELITE_AFFIXES[x["elite"]]["desc"]])
		var es := UI.label("+%d élite%s" % [elites.size(), "s" if elites.size() > 1 else ""], 12, Color("#ff8a5a"))
		es.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		es.tooltip_text = "Élites (PV x1,6, butin x2) :\n" + "\n".join(names)
		es.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(es)
	if boss != "":
		var bd: Dictionary = Data.BOSSES[boss]
		var bs := UI.slot(Art.enemy(boss), "", "BOSS : %s\n%s" % [bd["name"], bd["desc"]], 24)
		bs.add_theme_stylebox_override("panel", UI.tex_box("btn_gold_normal", 9, 4))
		h.add_child(bs)
	return h


func _build_right() -> void:
	right_panel = UI.panel(Color(UI.PANEL, 0.95), Color.TRANSPARENT, 12)
	right_panel.position = Vector2(1000, 10)
	right_panel.custom_minimum_size = Vector2(266, 0)
	add_child(right_panel)
	var v := UI.vbox(6)
	right_panel.add_child(v)
	var top := UI.hbox(6)
	if phase == "prep":
		var back := UI.button("< Ville", main.show_screen.bind("town"), UI.PANEL_LIGHT, 18)
		back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(back)
	else:
		for s in [1.0, 2.0, 3.0]:
			var sb := UI.button("x%d" % int(s), _set_speed.bind(s), UI.ACCENT if speed == s else UI.PANEL_LIGHT)
			sb.tooltip_text = "Vitesse x%d (touche %d)  -  Espace : pause" % [int(s), int(s)]
			top.add_child(sb)
		var ch: Button = main.icon_button(Art.icon("chest"), "", _toggle_chest, 26)
		ch.custom_minimum_size = Vector2(48, 40)
		ch.tooltip_text = "Inventaire"
		top.add_child(ch)
	top.add_child(main.help_button("porte"))
	v.add_child(top)
	if phase == "prep":
		v.add_child(UI.icon_label(Art.icon("hourglass"), "Tour %d" % GS.turn, 17, UI.ACCENT, 24))
		var mult := UI.icon_label(Art.icon("coin"), "x%.2f par ennemi" % GS.coin_multiplier(), 14, UI.TEXT, 22)
		v.add_child(mult)
		var last: Dictionary = waves[waves.size() - 1]
		if last.has("boss"):
			var bd: Dictionary = Data.BOSSES[last["boss"]]
			var bb := UI.icon_label(Art.enemy(last["boss"]), "BOSS : " + bd["name"], 15, UI.BAD, 36)
			bb.tooltip_text = bd["desc"]
			bb.mouse_filter = Control.MOUSE_FILTER_PASS
			v.add_child(bb)
		var dg := danger()
		var dbox := UI.vbox(2)
		var dh := UI.hbox(6)
		dh.add_child(UI.label("Danger :", 15, UI.TEXT))
		dh.add_child(UI.label(dg["label"], 16, dg["color"]))
		dbox.add_child(dh)
		var dbar := UI.bar(clampf(dg["ratio"], 0.0, 4.5), 4.5, dg["color"], 240, 8)
		dbox.add_child(dbar)
		dbox.tooltip_text = "Estimation : ta puissance de feu (%d dégâts/s) face aux %d PV ennemis de ce tour.\nPlace plus d'unités, forge ou recrute pour faire baisser le danger." % [
			roundi(dg["dps"]), roundi(dg["enemy_hp"])]
		dbox.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(dbox)
		if message != "":
			var m := UI.label(message, 13, UI.ACCENT)
			m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			m.custom_minimum_size.x = 240
			v.add_child(m)
	wheel = preload("res://scripts/panels/element_wheel.gd").new()
	wheel.highlight = waves[mini(wave_idx, waves.size() - 1)]["element"]
	v.add_child(wheel)


## Rough estimate of how hard this turn is with the current formation.
## ratio = damage the defence can deal while the waves come in / total enemy HP (higher = safer).
func danger() -> Dictionary:
	var dps := 0.0
	var tank := 0.0
	for zone in ["wall", "field"]:
		for i in 9:
			var c = GS.formation[zone][i]
			if c == null or not GS.slot_open(zone, i):
				continue
			var d := _make_defender(c, zone, i)
			if d.is_empty():
				continue
			if d["dmg"] > 0.0:
				var crit: float = 1.0 + 0.07 + d.get("spd", 0.0) * 0.01
				dps += d["dmg"] / d["rate"] * crit * (1.3 if d.get("special", "") != "" else 1.0)
			if zone == "field":
				tank += d["hp"]
	var enemy_hp := 0.0
	var duration := 0.0
	var spawn := maxf(0.35, 1.0 - GS.turn * 0.03)
	for w in waves:
		duration += w["enemies"].size() * spawn + 9.0
		for x in w["enemies"]:
			var t := Data.enemy_def(x["type"])
			var hp: float = t["hp"] * (GS.boss_mult() if x["boss"] else GS.enemy_hp_mult())
			if x.get("elite", "") != "":
				hp *= Data.ELITE_HP * (2.0 if x["elite"] == "colosse" else 1.0)
			enemy_hp += hp
	var ratio := dps * duration / maxf(1.0, enemy_hp) * (1.0 + minf(0.3, tank / 1500.0))
	var label := "Mortel"
	var col := Color("#ff4a3a")
	if ratio >= DANGER_EASY:
		label = "Facile"
		col = UI.GOOD
	elif ratio >= DANGER_OK:
		label = "Équilibré"
		col = Color("#c8e04a")
	elif ratio >= DANGER_RISKY:
		label = "Risqué"
		col = Color("#ffa040")
	return {"ratio": ratio, "label": label, "color": col, "dps": dps, "enemy_hp": enemy_hp}


# Calibrated with tests/balance_probe.gd (losses happened between 1.1 and 2.4, every fight above 3.1 was safe).
const DANGER_EASY := 3.6
const DANGER_OK := 3.0
const DANGER_RISKY := 2.3


func _set_speed(s: float) -> void:
	speed = s
	_rebuild_ui()


## During the battle the chest opens on the side and stays open without hiding the field.
func _toggle_chest() -> void:
	if chest_side:
		chest_side.queue_free()
		chest_side = null
		return
	chest_side = UI.panel(Color(UI.PANEL, 0.95), UI.ACCENT, 12)
	chest_side.position = Vector2(1000, 290)
	chest_side.custom_minimum_size = Vector2(266, 0)
	add_child(chest_side)
	var v := UI.vbox(4)
	chest_side.add_child(v)
	var head := UI.hbox(6)
	var t := UI.label("INVENTAIRE", 18, UI.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UI.button("X", _toggle_chest, UI.PANEL_LIGHT, 14))
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	v.add_child(grid)
	for r in Data.RES_NAMES:
		grid.add_child(UI.slot(Art.resource(r), str(GS.res[r]), Data.RES_NAMES[r], 32))
	for it in GS.items:
		grid.add_child(UI.slot(Art.item(it), "", "%s %s" % [it["name"], UI.stats_text(it["stats"])], 32))
	for st in GS.structures:
		grid.add_child(UI.slot(Art.structure(st["type"], st["tier"]), "", GS.structure_name(st), 32))


func _build_bottom() -> void:
	bottom = PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", UI.wood(true, 12))
	bottom.position = Vector2(0, 466)
	bottom.custom_minimum_size = Vector2(1280, 190)
	bottom.set_drag_forwarding(Callable(), _can_drop_bottom, _drop_bottom)
	add_child(bottom)
	var row := UI.hbox(12)
	bottom.add_child(row)

	var leftv := UI.vbox(8)
	leftv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(leftv)
	var tabs := UI.hbox(8)
	tabs.add_child(UI.tabs([["citoyen", "Citoyens", "units/paysan"], ["structures", "Structures", "structures/barricade_1"],
		["coffre", "Inventaire", "icons/chest"]], tab, _set_tab, 15, 34))
	var counter := Data.counter_of(waves[0]["element"])
	var hint := UI.hbox(2)
	hint.add_child(Art.rect(Art.element(counter), 22))
	hint.add_child(Art.rect(Art.icon("check"), 18))
	hint.tooltip_text = "Les unités %s sont efficaces contre la vague 1 (%s)." % [Data.ELEMENTS[counter]["name"],
		Data.ELEMENTS[waves[0]["element"]]["name"]]
	hint.mouse_filter = Control.MOUSE_FILTER_PASS
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tabs.add_child(hint)
	leftv.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 122)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	leftv.add_child(scroll)
	var cards := UI.hbox(8)
	scroll.add_child(cards)
	match tab:
		"citoyen":
			for u in GS.units_free():
				if GS.is_placed("unit", u["id"]):
					continue
				var s := GS.unit_stats(u)
				var txt := "%s niv.%d\nATK %d SPD %d MAG %d" % [GS.unit_name(u), GS.unit_level(u), s["atk"], s["spd"], s["mag"]]
				var occ := {"kind": "unit", "id": u["id"]}
				var c := _card(Art.unit_of(u), txt, occ)
				var badge := Art.rect(Art.element(u["element"]), 22)
				badge.position = Vector2(8, 8)
				c.add_child(badge)
				if u["element"] == counter:
					var ok := Art.rect(Art.icon("check"), 20)
					ok.position = Vector2(110, 8)
					c.add_child(ok)
				c.tooltip_text = _unit_tooltip_text(u)
				cards.add_child(c)
		"structures":
			for st in GS.structures:
				if GS.is_placed("structure", st["id"]):
					continue
				var d: Dictionary = Data.STRUCTURES[st["type"]]
				var c2 := _card(Art.structure(st["type"], st["tier"]), GS.structure_name(st), {"kind": "structure", "id": st["id"]})
				c2.tooltip_text = "%s\n%s (%s)" % [GS.structure_name(st), d["desc"], "muraille" if d["zone"] == "wall" else ("terrain" if d["zone"] == "field" else "partout")]
				cards.add_child(c2)
		"coffre":
			for it in GS.free_items():
				var ib := UI.card_button(Art.item(it), "%s\n%s" % [it["name"], UI.stats_text(it["stats"])],
					_equip.bind(it["id"]), false, true, Vector2(140, 118))
				ib.set_drag_forwarding(_drag_item.bind(ib, it), Callable(), Callable())
				ib.tooltip_text = "Glisse sur une unité placée pour l'équiper"
				cards.add_child(ib)

	# Selected unit: 3 item slots and stats.
	var eq := UI.vbox(6)
	eq.custom_minimum_size.x = 300
	row.add_child(eq)
	var u := GS.get_unit(sel_unit)
	if not u.is_empty():
		var s2 := GS.unit_stats(u)
		var head := UI.hbox(6)
		head.add_child(Art.rect(Art.unit_of(u), 40))
		head.add_child(Art.rect(Art.element(u["element"]), 20))
		head.add_child(UI.label("%s  niv. %d" % [GS.unit_name(u), GS.unit_level(u)], 16))
		eq.add_child(head)
		if GS.unit_level(u) < Data.UNIT_MAX_LEVEL:
			var xb := UI.bar(u.get("xp", 0), Data.xp_to_next(GS.unit_level(u)), Color("#a68cff"), 280, 8)
			xb.tooltip_text = "Expérience : %d / %d" % [u.get("xp", 0), Data.xp_to_next(GS.unit_level(u))]
			eq.add_child(xb)
		var slots := UI.hbox(6)
		for i in GS.item_slots():
			if i < u["items"].size():
				var it := GS.get_item(u["items"][i])
				var sb := UI.card_button(Art.item(it), "", _unequip.bind(it.get("id", -1)), false, true, Vector2(52, 52), 36)
				sb.tooltip_text = "%s %s (clic : retirer)" % [it.get("name", "?"), UI.stats_text(it.get("stats", {}))]
				slots.add_child(sb)
			else:
				slots.add_child(UI.slot(null, "", "Emplacement vide", 36))
		eq.add_child(slots)
		eq.add_child(UI.stat_row(s2, 15, 20))
	else:
		var sp := Control.new()
		sp.custom_minimum_size.y = 60
		eq.add_child(sp)
	var go := UI.button("LANCER LE COMBAT", _start_battle, UI.ACCENT, 20)
	go.tooltip_text = "Espace ou Entrée"
	go.custom_minimum_size = Vector2(280, 52)
	eq.add_child(go)


func _card(t: Texture2D, text: String, occupant: Dictionary) -> Button:
	var selected: bool = not sel.is_empty() and sel["kind"] == occupant["kind"] and sel["id"] == occupant["id"]
	var b := UI.card_button(t, text, _select.bind(occupant), selected, true, Vector2(140, 118))
	b.set_drag_forwarding(_drag_card.bind(b, occupant, t), Callable(), Callable())
	return b


func _set_tab(t: String) -> void:
	tab = t
	_rebuild_ui()


func _select(occupant: Dictionary) -> void:
	if not sel.is_empty() and sel["kind"] == occupant["kind"] and sel["id"] == occupant["id"]:
		sel = {}
	else:
		sel = occupant
		if occupant["kind"] == "unit":
			sel_unit = occupant["id"]
	message = ""
	_rebuild_ui()


func _equip(item_id: int) -> void:
	if sel_unit < 0:
		Sfx.play("error")
		return
	if GS.equip(sel_unit, item_id):
		Sfx.play("anvil", -6.0)
	else:
		Sfx.play("error")
		message = "%d objets maximum par unité (talent « Ceinturon » pour plus)." % GS.item_slots()
		_rebuild_ui()


func _unequip(item_id: int) -> void:
	Sfx.play("remove")
	GS.unequip(sel_unit, item_id)


func _allowed(occ: Dictionary, zone: String) -> bool:
	if occ["kind"] == "unit":
		var u := GS.get_unit(occ["id"])
		return zone == "field" or Data.UNIT_TYPES[u["type"]]["ranged"]
	var st := GS.get_structure(occ["id"])
	var z: String = Data.STRUCTURES[st["type"]]["zone"]
	return z == "any" or z == zone


func _place(occ: Dictionary, zone: String, idx: int) -> bool:
	if not GS.slot_open(zone, idx):
		Sfx.play("error")
		message = "Case verrouillée : débloque-la avec « %s » (niv. %d) dans l'arbre de talent." % [
			"Remparts élargis" if zone == "wall" else "Terrain dégagé", GS.slot_talent_level(idx)]
		_rebuild_ui()
		return false
	if not _allowed(occ, zone):
		Sfx.play("error")
		message = "Corps à corps : terrain uniquement." if occ["kind"] == "unit" else "Cette structure ne va pas ici."
		_rebuild_ui()
		return false
	Sfx.play("place")
	_burst(cell_rect(zone, idx).get_center(), Color("#f4e8c0"), 8, 80.0)
	GS.remove_from_formation(occ["kind"], occ["id"])
	GS.formation[zone][idx] = occ.duplicate()
	if occ["kind"] == "unit":
		sel_unit = occ["id"]
	sel = {}
	message = ""
	GS.changed.emit()
	return true


# --- Drag and drop -----------------------------------------------------------------------------
func _preview(t: Texture2D) -> Control:
	var c := Control.new()
	var r := Art.rect(t, 72)
	r.position = Vector2(-36, -50)
	r.modulate = Color(1, 1, 1, 0.85)
	c.add_child(r)
	return c


func _drag_card(_at: Vector2, card: Control, occupant: Dictionary, t: Texture2D) -> Variant:
	card.set_drag_preview(_preview(t))
	Sfx.play("click")
	return {"drag": "occupant", "occ": occupant}


func _drag_item(_at: Vector2, card: Control, it: Dictionary) -> Variant:
	card.set_drag_preview(_preview(Art.item(it)))
	return {"drag": "item", "id": it["id"]}


func _get_drag_data(at_position: Vector2) -> Variant:
	if phase != "prep":
		return null
	var cell := cell_at(at_position)
	if cell.is_empty():
		return null
	var occ = GS.formation[cell["zone"]][cell["idx"]]
	if occ == null:
		return null
	var t: Texture2D
	if occ["kind"] == "unit":
		t = Art.unit_of(GS.get_unit(occ["id"]))
	else:
		var st := GS.get_structure(occ["id"])
		t = Art.structure(st["type"], st["tier"])
	set_drag_preview(_preview(t))
	return {"drag": "occupant", "occ": occ.duplicate()}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if phase != "prep" or not (data is Dictionary):
		return false
	var cell := cell_at(at_position)
	hover_cell = cell
	if cell.is_empty() or not GS.slot_open(cell["zone"], cell["idx"]):
		return false
	if data["drag"] == "item":
		var occ = GS.formation[cell["zone"]][cell["idx"]]
		return occ != null and occ["kind"] == "unit"
	return _allowed(data["occ"], cell["zone"])


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var cell := cell_at(at_position)
	if cell.is_empty():
		return
	if data["drag"] == "item":
		var occ = GS.formation[cell["zone"]][cell["idx"]]
		if occ != null and occ["kind"] == "unit":
			sel_unit = occ["id"]
			_equip(data["id"])
			_burst(cell_rect(cell["zone"], cell["idx"]).get_center(), UI.ACCENT, 10, 100.0)
		return
	_place(data["occ"], cell["zone"], cell["idx"])


func _can_drop_bottom(_at: Vector2, data: Variant) -> bool:
	return phase == "prep" and data is Dictionary and data.get("drag", "") == "occupant" \
		and GS.is_placed(data["occ"]["kind"], data["occ"]["id"])


func _drop_bottom(_at: Vector2, data: Variant) -> void:
	Sfx.play("remove")
	GS.remove_from_formation(data["occ"]["kind"], data["occ"]["id"])
	GS.changed.emit()


# --- Input, hover info, pinned info ------------------------------------------------------------
func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm:
		var c := cell_at(mm.position)
		if c != hover_cell:
			hover_cell = c
		_update_tip(mm.position)
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if phase != "prep":
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var target := _target_at(mb.position)
			inspect = {} if target.is_empty() or (not inspect.is_empty() and is_same(inspect.get("ref"), target.get("ref"))) else target
			Sfx.play("click")
		return
	var cell := cell_at(mb.position)
	if cell.is_empty():
		return
	var zone: String = cell["zone"]
	var idx: int = cell["idx"]
	var occ = GS.formation[zone][idx]
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if occ != null:
			Sfx.play("remove")
			GS.formation[zone][idx] = null
			sel = {}
			GS.changed.emit()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not sel.is_empty():
		if occ != null and occ["kind"] == sel["kind"] and occ["id"] == sel["id"]:
			sel = {}
			_rebuild_ui()
			return
		_place(sel, zone, idx)
	elif occ != null:
		Sfx.play("click")
		if occ["kind"] == "unit":
			sel_unit = occ["id"]
		_rebuild_ui()


## What is under the mouse: {kind: "unit"/"structure"/"enemy", ref: dictionary}.
func _target_at(p: Vector2) -> Dictionary:
	if phase == "prep":
		var cell := cell_at(p)
		if cell.is_empty():
			return {}
		var occ = GS.formation[cell["zone"]][cell["idx"]]
		if occ == null:
			return {}
		if occ["kind"] == "unit":
			return {"kind": "unit", "ref": GS.get_unit(occ["id"])}
		return {"kind": "structure", "ref": GS.get_structure(occ["id"])}
	for e in enemies:
		var info := Art.char_info(e["type"])
		var h: float = info["size"] * 1.4
		var feet: Vector2 = e["pos"] + Vector2(0, e["radius"] * 0.55)
		if Rect2(feet - Vector2(h * 0.35, h), Vector2(h * 0.7, h)).has_point(p):
			return {"kind": "enemy", "ref": e}
	for d in defenders:
		if cell_rect(d["zone"], d["idx"]).has_point(p):
			return {"kind": "defender", "ref": d}
	return {}


func _update_tip(p: Vector2) -> void:
	var target := _target_at(p)
	if target.is_empty():
		if inspect.is_empty():
			tip.visible = false
		return
	_fill_tip(target)
	tip.visible = true
	tip.move_to_front()
	var pos := p + Vector2(26, 10)
	pos.x = minf(pos.x, size.x - tip.size.x - 6)
	pos.y = clampf(pos.y, 4, size.y - tip.size.y - 6)
	tip.position = pos


func _stat_line(icon: String, value: String, expl: String) -> HBoxContainer:
	var h := UI.hbox(8)
	h.add_child(Art.rect(Art.icon(icon), 20))
	var v := UI.label(value, 15)
	v.custom_minimum_size.x = 64
	h.add_child(v)
	var e := UI.label(expl, 12, UI.TEXT_DIM)
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	e.custom_minimum_size.x = 220
	h.add_child(e)
	return h


func _matchup(el: String) -> String:
	if el == "":
		return "Neutre : aucun bonus d'élément."
	var beats: String = Data.ELEMENT_BEATS[el]
	var weak := Data.counter_of(el)
	return "Fort contre %s (x1.5) - faible contre %s (x0.7)" % [Data.ELEMENTS[beats]["name"], Data.ELEMENTS[weak]["name"]]


func _unit_tooltip_text(u: Dictionary) -> String:
	var s := GS.unit_stats(u)
	var rate: float = 1.6 / (1.0 + s["spd"] * 0.08)
	return "%s niv. %d (%s)\nPV %d - ATK %d - SPD %d - MAG %d\n1 attaque / %.1f s, spécial toutes les %.1f s\n%s" % [
		GS.unit_name(u), GS.unit_level(u), Data.ELEMENTS[u["element"]]["name"], s["hp"], s["atk"], s["spd"], s["mag"], rate,
		maxf(2.5, 12.0 - s["mag"] * 0.6), _matchup(u["element"])]


func _fill_tip(target: Dictionary) -> void:
	UI.clear(tip)
	var v := UI.vbox(4)
	tip.add_child(v)
	var kind: String = target["kind"]
	var ref: Dictionary = target["ref"]
	if kind == "unit" or (kind == "defender" and ref["kind"] == "unit"):
		var u: Dictionary = ref if kind == "unit" else {"type": ref["type"], "element": ref["element"]}
		var s: Dictionary
		var items: Array = []
		if kind == "unit":
			s = GS.unit_stats(u)
			items = u["items"]
		else:
			s = {"hp": ref["max_hp"], "atk": ref["dmg"], "spd": ref["spd"], "mag": maxf(0.0, (12.0 - ref.get("special_time", 12.0)) / 0.6)}
		var head := UI.hbox(8)
		head.add_child(Art.rect(Art.unit_of(u), 44))
		var hv := UI.vbox(0)
		var ulv: int = GS.unit_level(u) if kind == "unit" else ref.get("level", 1)
		hv.add_child(UI.label("%s  niv. %d" % [Data.UNIT_TYPES[u["type"]]["name"], ulv], 18, UI.ACCENT))
		hv.add_child(UI.icon_label(Art.element(u["element"]), Data.ELEMENTS[u["element"]]["name"], 13, UI.TEXT, 16))
		head.add_child(hv)
		v.add_child(head)
		var rate: float = 1.6 / (1.0 + s["spd"] * 0.08)
		var hp_txt := "%d" % s["hp"] if kind == "unit" else "%d/%d" % [maxi(0, roundi(ref["hp"])), roundi(ref["max_hp"])]
		v.add_child(_stat_line("stat_hp", hp_txt, "Points de vie. À 0, l'unité meurt et est perdue définitivement."))
		v.add_child(_stat_line("stat_atk", "%d" % s["atk"], "Dégâts de chaque coup (le mage frappe avec sa MAG)."))
		v.add_child(_stat_line("stat_spd", "%d" % s["spd"], "1 attaque toutes les %.1f s, %d %% de critique (x2)." % [rate, roundi(7 + s["spd"])]))
		v.add_child(_stat_line("stat_mag", "%d" % roundi(s["mag"]), "Attaque spéciale toutes les %.1f s." % maxf(2.5, 12.0 - s["mag"] * 0.6)))
		var sp: String = SPECIAL_DESC.get(u["type"], "Pas d'attaque spéciale.")
		var spl := UI.label(sp, 12, UI.GOOD)
		spl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		spl.custom_minimum_size.x = 300
		v.add_child(spl)
		v.add_child(UI.label(_matchup(u["element"]), 12, UI.TEXT))
		var zl := "Tireur : muraille ou terrain" if Data.UNIT_TYPES[u["type"]]["ranged"] else "Corps à corps : terrain, bloque les ennemis"
		v.add_child(UI.label(zl, 12, UI.TEXT_DIM))
		if not items.is_empty():
			var ir := UI.hbox(4)
			for iid in items:
				var it := GS.get_item(iid)
				ir.add_child(UI.slot(Art.item(it), "", "", 24))
				ir.add_child(UI.label(UI.stats_text(it.get("stats", {})), 12, UI.ACCENT))
			v.add_child(ir)
	elif kind == "structure" or kind == "defender":
		var type: String = ref["type"]
		var tier: int = ref["tier"]
		var d: Dictionary = Data.STRUCTURES[type]
		var head2 := UI.hbox(8)
		head2.add_child(Art.rect(Art.structure(type, tier), 40))
		head2.add_child(UI.label("%s %s" % [d["name"], Data.TIER_NAMES[tier - 1]], 18, UI.ACCENT))
		v.add_child(head2)
		v.add_child(UI.label(d["desc"], 13))
		if kind == "defender":
			v.add_child(_stat_line("stat_hp", "%d/%d" % [maxi(0, roundi(ref["hp"])), roundi(ref["max_hp"])], "Solidité"))
	else:
		var bd := Data.enemy_def(ref["type"])
		var head3 := UI.hbox(8)
		head3.add_child(Art.rect(Art.enemy(ref["type"]), 44))
		var hv3 := UI.vbox(0)
		hv3.add_child(UI.label(("BOSS : " if ref["boss"] else "") + bd["name"], 18, UI.BAD if ref["boss"] else UI.ACCENT))
		if ref["element"] != "":
			hv3.add_child(UI.icon_label(Art.element(ref["element"]), Data.ELEMENTS[ref["element"]]["name"], 13, UI.TEXT, 16))
		head3.add_child(hv3)
		v.add_child(head3)
		v.add_child(_stat_line("stat_hp", "%d/%d" % [maxi(0, roundi(ref["hp"])), roundi(ref["max_hp"])], "Points de vie"))
		v.add_child(_stat_line("stat_atk", "%d" % roundi(ref["atk"]), "Dégâts par coup sur un défenseur ou la porte"))
		v.add_child(_stat_line("stat_spd", "%d" % roundi(ref["speed"]), "Vitesse de marche"))
		if ref.get("elite", "") != "":
			var ad2: Dictionary = Data.ELITE_AFFIXES[ref["elite"]]
			var el2 := UI.label("ÉLITE %s : %s" % [ad2["name"], ad2["desc"]], 13, ad2["color"])
			el2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			el2.custom_minimum_size.x = 300
			v.add_child(el2)
		if bd.has("desc"):
			var dl := UI.label(bd["desc"], 12, UI.GOOD)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dl.custom_minimum_size.x = 300
			v.add_child(dl)
		v.add_child(UI.label(_matchup(ref["element"]), 12, UI.TEXT))


var _inspect_t := 0.0


## A clicked unit/enemy stays shown (bottom-left) and refreshes while the battle runs.
func _tick_inspect(delta: float) -> void:
	if inspect.is_empty() or phase == "prep":
		return
	var ref: Dictionary = inspect["ref"]
	if ref.get("dead", false):
		inspect = {}
		tip.visible = false
		return
	_inspect_t -= delta
	if _inspect_t > 0.0:
		return
	_inspect_t = 0.25
	_fill_tip(inspect)
	tip.visible = true
	tip.move_to_front()
	tip.position = Vector2(14, size.y - tip.size.y - 10)

# =============================================================================================
# Battle setup
# =============================================================================================
func _start_battle() -> void:
	var count := 0
	for zone in GS.formation:
		for c in GS.formation[zone]:
			if c != null:
				count += 1
	if count == 0:
		Sfx.play("error")
		message = "Place au moins une unité ou une structure !"
		_rebuild_ui()
		return
	Sfx.play("horn")
	Sfx.music_play("music_battle")
	phase = "battle"
	saves_left = GS.talent_level("dernier")
	sel = {}
	hover_cell = {}
	defenders = []
	for zone in ["wall", "field"]:
		for i in 9:
			var c = GS.formation[zone][i]
			if c == null or not GS.slot_open(zone, i):
				continue
			var d := _make_defender(c, zone, i)
			if not d.is_empty():
				defenders.append(d)
				_make_defender_node(d)
	_clear_prep_models()
	wave_idx = 0
	_load_wave()
	_rebuild_ui()


func _make_defender(c: Dictionary, zone: String, idx: int) -> Dictionary:
	var d := {"zone": zone, "idx": idx, "col": idx % 3, "row": idx / 3, "pos": cell_rect(zone, idx).get_center(),
		"cd": rng.randf() * 0.5, "alive": true, "flash": 0.0, "stun": 0.0, "lunge": 0.0, "dir": Vector2.ZERO,
		"spd": 0.0, "phase": rng.randf() * 3.0, "atk_t": 0.0, "buff_t": 0.0, "uid": c["id"]}
	if c["kind"] == "unit":
		var u := GS.get_unit(c["id"])
		if u.is_empty():
			return {}
		var s := GS.unit_stats(u)
		var t: Dictionary = Data.UNIT_TYPES[u["type"]]
		d.merge({"kind": "unit", "type": u["type"], "element": u["element"], "hp": s["hp"], "max_hp": s["hp"],
			"ranged": t["ranged"], "special": u["type"] if t["special"] != "" else "",
			"dmg": (s["mag"] * 1.3 if u["type"] in ["mage", "sorcier"] else s["atk"]) * s["dmg_mult"],
			"spd": s["spd"], "rate": 1.6 / (1.0 + s["spd"] * 0.08) / (1.15 if GS.talent_level("voie_rage") > 0 else 1.0),
			"special_time": maxf(2.5, 12.0 - s["mag"] * 0.6) * (1.0 - 0.12 * GS.talent_level("surcharge")),
			"level": s["level"], "kills": 0, "invuln": 0.0})
		d["special_cd"] = d["special_time"]
	else:
		var st := GS.get_structure(c["id"])
		if st.is_empty():
			return {}
		var v := GS.structure_value(st)
		d.merge({"kind": "structure", "type": st["type"], "tier": st["tier"], "element": "", "special": ""})
		match st["type"]:
			"barricade":
				d.merge({"hp": v, "max_hp": v, "ranged": false, "dmg": 0.0, "rate": 999.0})
			"tour":
				d.merge({"hp": 60.0 * st["tier"], "max_hp": 60.0 * st["tier"], "ranged": true, "dmg": v, "rate": 1.2})
			"soin":
				d.merge({"hp": 40.0 * st["tier"], "max_hp": 40.0 * st["tier"], "ranged": false, "dmg": 0.0,
					"rate": 999.0, "heal": v})
	return d


func _load_wave() -> void:
	spawn_queue = waves[wave_idx]["enemies"].duplicate()
	spawn_queue.shuffle()
	# The boss always comes last.
	for i in spawn_queue.size():
		if spawn_queue[i]["boss"]:
			var b = spawn_queue[i]
			spawn_queue.remove_at(i)
			spawn_queue.push_front(b)
			break
	spawn_timer = 0.5
	pause_timer = 0.0
	wave_total = spawn_queue.size()
	wave_killed = 0
	if wheel:
		wheel.highlight = waves[wave_idx]["element"]


func _spawn(e: Dictionary, at: Vector2 = Vector2.ZERO) -> void:
	var t := Data.enemy_def(e["type"])
	var boss: bool = e["boss"]
	var col := 1 if boss else rng.randi_range(0, 2)
	if at != Vector2.ZERO:
		col = clampi(int((at.x - GRID_X) / CELL), 0, 2)
	var mult := GS.boss_mult() if boss else GS.enemy_hp_mult()
	var hp: float = t["hp"] * mult
	var coins: float = t["coins"] * GS.coin_multiplier()
	var en := {"type": e["type"], "boss": boss, "col": col, "element": e.get("element", ""),
		"pos": at if at != Vector2.ZERO else Vector2(lane_x(col) + rng.randf_range(-12, 12), SPAWN_Y),
		"hp": hp, "max_hp": hp, "atk": t["atk"] * (1.0 + 0.08 * (GS.turn - 1)), "speed": t["speed"],
		"rate": t["rate"], "cd": 0.0, "radius": t["radius"], "coins": roundi(coins), "souls": t["souls"],
		"flash": 0.0, "special": t.get("special", ""), "ability": t.get("ability", ""),
		"ability_cd": t.get("cd", 0.0), "buff_t": 0.0, "buff_mult": 1.0, "shield_t": 0.0, "heal_t": 1.0,
		"dead": false, "phase": rng.randf() * 3.0, "moving": true, "atk_t": 0.0}
	var elite: String = e.get("elite", "")
	en["elite"] = elite
	if elite != "":
		var hm := Data.ELITE_HP * (2.0 if elite == "colosse" else 1.0)
		en["hp"] *= hm
		en["max_hp"] = en["hp"]
		en["coins"] *= 2
		en["souls"] *= 2
		match elite:
			"enrage":
				en["atk"] *= 1.4
				en["rate"] /= 1.25
			"rapide":
				en["speed"] *= 1.6
			"colosse":
				en["speed"] *= 0.75
	enemies.append(en)
	_make_enemy_node(en)
	if elite != "" and en.has("node"):
		(en["node"] as Node3D).scale *= 1.45 if elite == "colosse" else 1.25
	if boss:
		boss_ref = en
		Sfx.play("horn")
		Sfx.play("rare", -4.0)
		shake = 10.0
		_banner("BOSS : " + t["name"], t["desc"], UI.BAD)


# =============================================================================================
# Battle loop
# =============================================================================================
func _process(delta: float) -> void:
	time += delta
	queue_redraw()
	_sync_3d(delta)
	_tick_inspect(delta)
	if phase == "prep" or phase == "done":
		return
	shake = maxf(0.0, shake - delta * 30.0)
	slowmo = maxf(0.0, slowmo - delta)
	var dt := delta * speed * (0.3 if slowmo > 0.0 else 1.0)
	if hitstop > 0.0:
		hitstop -= delta
		dt = 0.0
	_step_fx(delta, dt)
	if phase == "won":
		won_timer -= delta
		if won_timer <= 0.0:
			_victory()
		return
	battle_time += dt
	if GS.talent_level("voie_bastion") > 0 and gate_hp > 0.0:
		gate_hp = minf(gate_max, gate_hp + 2.0 * dt)
	_step_spawns(dt)
	_step_defenders(dt)
	_step_enemies(dt)
	_update_battle_labels()
	if gate_hp <= 0.0:
		phase = "done"
		shake = 16.0
		GS.lose("La porte est tombée pendant le tour %d (vague %d)." % [GS.turn, wave_idx + 1])
		return
	if spawn_queue.is_empty() and enemies.is_empty():
		pause_timer += dt
		if pause_timer > 1.2:
			wave_idx += 1
			if wave_idx >= waves.size():
				phase = "won"
				won_timer = 1.8
				slowmo = 1.0
				Sfx.play("victory")
				_banner("VICTOIRE !", "La porte a tenu", UI.ACCENT)
			else:
				_load_wave()
				Sfx.play("horn", -4.0)
				_banner("VAGUE %d" % (wave_idx + 1), "Élément : " + Data.ELEMENTS[waves[wave_idx]["element"]]["name"],
					Data.ELEMENTS[waves[wave_idx]["element"]]["color"].lightened(0.3))


func _step_spawns(dt: float) -> void:
	if spawn_queue.is_empty():
		return
	spawn_timer -= dt
	if spawn_timer <= 0.0:
		_spawn(spawn_queue.pop_back())
		spawn_timer = maxf(0.35, 1.0 - GS.turn * 0.03)


func _enemies_in_reach(d: Dictionary, lanes: Array) -> Array:
	var r := cell_rect(d["zone"], d["idx"])
	var out: Array = []
	for e in enemies:
		if e["col"] in lanes and e["pos"].y >= r.position.y - 10 and e["pos"].y - e["radius"] <= r.end.y + 75:
			out.append(e)
	return out


func _front_enemies(from: Vector2, max_range: float) -> Array:
	var list: Array = []
	for e in enemies:
		if e["pos"].distance_to(from) <= max_range and e["pos"].y < SPAWN_Y - 20:
			list.append(e)
	list.sort_custom(_target_order)
	return list


## Shamans first (they heal the others), then whoever is closest to the gate.
func _target_order(a: Dictionary, b: Dictionary) -> bool:
	var pa: float = a["pos"].y - (200.0 if a["special"] == "heal" else 0.0)
	var pb: float = b["pos"].y - (200.0 if b["special"] == "heal" else 0.0)
	return pa < pb


func _roll(d: Dictionary) -> Array:
	var crit: bool = rng.randf() < 0.07 + d["spd"] * 0.01 + 0.04 * GS.talent_level("precision")
	return [d["dmg"] * (2.0 if crit else 1.0), crit]


func _step_defenders(dt: float) -> void:
	for d in defenders:
		if not d["alive"]:
			continue
		d["flash"] = maxf(0.0, d["flash"] - dt)
		d["lunge"] = maxf(0.0, d["lunge"] - dt)
		d["atk_t"] = maxf(0.0, d["atk_t"] - dt)
		d["buff_t"] = maxf(0.0, d["buff_t"] - dt)
		d["invuln"] = maxf(0.0, d.get("invuln", 0.0) - dt)
		cur_src = d
		var haste: float = 1.4 if d["buff_t"] > 0.0 else 1.0
		if d["stun"] > 0.0:
			d["stun"] -= dt
			continue
		if d.has("heal"):
			for o in defenders:
				if o["alive"] and o["zone"] == d["zone"] and not is_same(o, d) and o["hp"] < o["max_hp"]:
					o["hp"] = minf(o["max_hp"], o["hp"] + d["heal"] * dt)
					if rng.randf() < dt * 2.0:
						_particle(o["pos"] + Vector2(rng.randf_range(-16, 16), 10), Color("#6ad04a"), 30.0, Vector2(0, -40))
			continue
		if d["dmg"] <= 0.0:
			continue
		d["cd"] -= dt * haste
		if d["special"] != "":
			d["special_cd"] -= dt * haste
			if d["special_cd"] <= 0.0 and _special(d):
				d["special_cd"] = d["special_time"]
		if d["cd"] > 0.0:
			continue
		var target := {}
		if d["ranged"]:
			var list := _front_enemies(d["pos"], 460.0)
			if not list.is_empty():
				target = list[0]
		else:
			var near := _enemies_in_reach(d, [d["col"]])
			near.sort_custom(func(a, b): return a["pos"].y < b["pos"].y)
			if not near.is_empty():
				target = near[0]
		if target.is_empty():
			continue
		d["cd"] = d["rate"]
		d["lunge"] = 0.14
		d["atk_t"] = 0.3
		d["dir"] = (target["pos"] - d["pos"]).normalized()
		_shoot(d, target)
		var r := _roll(d)
		_hit(target, r[0] * (1.4 if d["buff_t"] > 0.0 else 1.0), d["element"], d["ranged"], r[1])
	cur_src = {}


func _special(d: Dictionary) -> bool:
	match d["special"]:
		"heros":
			# Heroic aura: buffs every ally within one cell (same grid), himself included.
			if enemies.is_empty():
				return false
			for o in defenders:
				if o["alive"] and o["zone"] == d["zone"] and absi(o["col"] - d["col"]) <= 1 and absi(o["row"] - d["row"]) <= 1:
					o["buff_t"] = 5.0
					o["hp"] = minf(o["max_hp"], o["hp"] + o["max_hp"] * 0.2)
					_burst(o["pos"], UI.ACCENT, 8, 90.0)
			shots.append({"kind": "aura", "from": d["pos"], "to": d["pos"], "t": 0.0, "dur": 0.6})
			Sfx.play("talent")
			Sfx.play("horn", -8.0)
			_float_text(d["pos"] + Vector2(0, -60), "AURA HÉROÏQUE !", UI.ACCENT, 16)
			return true
		"sorcier":
			var list3 := _front_enemies(d["pos"], 900.0)
			if list3.is_empty():
				return false
			for i in 5:
				var e3: Dictionary = list3[i % list3.size()]
				var at: Vector2 = e3["pos"] + Vector2(rng.randf_range(-14, 14), rng.randf_range(-8, 8))
				shots.append({"kind": "meteor", "from": at + Vector2(-120, -420), "to": at, "t": -i * 0.12, "dur": 0.4})
				for e4 in enemies.duplicate():
					if e4["pos"].distance_to(at) < 50.0:
						_hit(e4, d["dmg"] * 2.2, d["element"], true, false)
			Sfx.play("fireball")
			shake = maxf(shake, 9.0)
			_float_text(d["pos"] + Vector2(0, -60), "PLUIE DE MÉTÉORES !", Color("#ff9a40"), 16)
			return true
		"chevalier":
			var hit := _enemies_in_reach(d, [d["col"] - 1, d["col"], d["col"] + 1])
			if hit.is_empty():
				return false
			shots.append({"kind": "slash", "from": d["pos"], "to": d["pos"] + Vector2(0, 50), "t": 0.0, "dur": 0.35})
			Sfx.play("slash")
			shake = maxf(shake, 4.0)
			_float_text(d["pos"] + Vector2(0, -40), "GRANDE TAILLADE !", UI.ACCENT, 14)
			for e in hit:
				_hit(e, d["dmg"] * 2.0, d["element"], false, false)
			return true
		"archer":
			var list := _front_enemies(d["pos"], 460.0)
			if list.is_empty():
				return false
			for i in 4 + GS.talent_level("volee"):
				if list.is_empty():
					break
				var tgt: Dictionary = list[i % list.size()]
				shots.append({"kind": "arrow", "from": d["pos"] + Vector2(i * 6 - 9, 0), "to": tgt["pos"], "t": 0.0, "dur": 0.25})
				_hit(tgt, d["dmg"] * 1.2, d["element"], true, false)
				list = list.filter(func(x): return not x["dead"])
			Sfx.play("arrow", 2.0, 0.15)
			_float_text(d["pos"] + Vector2(0, -40), "VOLÉE !", UI.GOOD, 14)
			return true
		"mage":
			var list2 := _front_enemies(d["pos"], 460.0)
			if list2.is_empty():
				return false
			var center: Vector2 = list2[0]["pos"]
			shots.append({"kind": "fireball", "from": d["pos"], "to": center, "t": 0.0, "dur": 0.45})
			Sfx.play("fireball")
			shake = maxf(shake, 6.0)
			_burst(center, Color("#f08030"), 14, 160.0)
			_burst(center, Color("#f4d35e"), 8, 110.0)
			for e in enemies.duplicate():
				if e["pos"].distance_to(center) < 70.0:
					_hit(e, d["dmg"] * 2.0, d["element"], true, false)
			_float_text(d["pos"] + Vector2(0, -40), "BOULE DE MAGIE !", Color("#7fe0f0"), 14)
			return true
	return false


func _shoot(d: Dictionary, e: Dictionary) -> void:
	var kind := "melee"
	if d["ranged"]:
		kind = "magic" if d["type"] in ["mage", "sorcier"] else "arrow"
	match kind:
		"arrow": Sfx.play("arrow", -6.0, 0.12)
		"magic": Sfx.play("magic", -8.0)
		_: Sfx.play("hit", -6.0, 0.15)
	shots.append({"kind": kind, "from": d["pos"], "to": e["pos"], "t": 0.0, "dur": 0.18 if kind != "melee" else 0.12})


func _hit(e: Dictionary, dmg: float, element: String, ranged: bool, crit: bool) -> void:
	if e["dead"]:
		return
	var mult := Data.element_mult(element, e["element"])
	if mult > 1.0:
		mult += 0.1 * GS.talent_level("affinite")
	dmg *= mult
	if ranged and e["special"] == "armor":
		dmg *= 0.4
	if e["shield_t"] > 0.0:
		dmg *= 0.5
	if e.get("elite", "") == "epines" and not ranged and not cur_src.is_empty() and cur_src.get("alive", false) \
			and cur_src.get("kind", "") == "unit":
		_damage_defender(cur_src, dmg * 0.3, "")
	e["hp"] -= dmg
	e["flash"] = 0.1
	if not e["boss"] and e["pos"].y < SPAWN_Y - 30:
		e["pos"].y += 4.0 if not crit else 10.0
	var p: Vector2 = e["pos"] + Vector2(rng.randf_range(-10, 10), -e["radius"] - 8)
	if crit:
		_float_text(p, "CRIT %d" % roundi(dmg), UI.ACCENT, 20)
		hitstop = maxf(hitstop, 0.035)
		_burst(e["pos"], Color.WHITE, 5, 90.0)
	elif mult > 1.0:
		_float_text(p, "%d !" % roundi(dmg), Color("#ffb040"), 18)
	elif mult < 1.0 or (ranged and e["special"] == "armor"):
		_float_text(p, str(roundi(dmg)), Color("#a8a0a0"), 12)
	else:
		_float_text(p, str(roundi(dmg)), Color.WHITE, 14)
	if e["hp"] <= 0.0:
		_kill(e)


func _kill(e: Dictionary, rewarded: bool = true) -> void:
	e["dead"] = true
	enemies.erase(e)
	if e.has("node") and is_instance_valid(e["node"]):
		World3D_Kit.burst(world3d, (e["node"] as Node3D).position + Vector3(0, 0.6, 0), Color("#2a1a2a"), 14, 3.0, 0.8, 0.18, -2.0)
		(e["node"] as Node).queue_free()
	if not rewarded:
		return
	if not cur_src.is_empty() and cur_src.get("kind", "") == "unit":
		cur_src["kills"] = cur_src.get("kills", 0) + 1
	kills += 1
	wave_killed += 1
	earned_coins += e["coins"]
	earned_souls += roundi(e["souls"] * GS.soul_multiplier())
	if e["boss"]:
		boss_killed = true
		Records.note_boss()
	if e["boss"] or rng.randf() < GS.pearl_chance() + (0.25 if e.get("elite", "") != "" else 0.0):
		var pearls := 3 if e["boss"] and GS.talent_level("voie_ames") > 0 else 1
		earned_pearls += pearls
		_float_text(e["pos"] + Vector2(0, -50), "+%d PERLE%s" % [pearls, "S" if pearls > 1 else ""], Color("#f0e0f8"), 18)
		Sfx.play("rare", -8.0)
		for i in 10:
			_particle(e["pos"], Color("#f4eef4"), 160.0)
	Sfx.play("die", -3.0, 0.12)
	var col: Color = Data.ELEMENTS[e["element"]]["color"] if e["element"] != "" else Color("#e6e0d6")
	_burst(e["pos"], col, 10, 140.0)
	_burst(e["pos"], Color("#a68cff"), 4, 60.0)
	for i in mini(6, 1 + e["coins"] / 4):
		var a := rng.randf_range(-PI, 0.0)
		coins_fx.append({"pos": e["pos"], "vel": Vector2(cos(a), sin(a)) * rng.randf_range(120, 220), "t": 0.0})
	# Kill streaks.
	streak.append(battle_time)
	while not streak.is_empty() and battle_time - streak[0] > 1.4:
		streak.pop_front()
	if streak.size() >= 3:
		var words := ["", "", "", "TRIPLE !", "QUADRUPLE !", "CARNAGE !", "MASSACRE !"]
		var wtxt: String = words[mini(streak.size(), words.size() - 1)]
		_float_text(Vector2(640, 420), wtxt, Color("#ff8040"), 22 + streak.size() * 2)
	if e["boss"]:
		boss_ref = {}
		hitstop = 0.3
		slowmo = 1.4
		shake = 18.0
		Sfx.play("rare")
		for i in 4:
			_burst(e["pos"] + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30)), Color("#f4d35e"), 12, 220.0)
		_banner("BOSS VAINCU !", "+%d pièces  +%d âmes" % [e["coins"], e["souls"]], UI.ACCENT)
	elif not e["boss"] and spawn_queue.is_empty() and enemies.is_empty() and wave_idx == waves.size() - 1:
		slowmo = 0.9


func _blocker(col: int) -> Dictionary:
	var best := {}
	for d in defenders:
		if d["alive"] and d["zone"] == "field" and d["col"] == col:
			if best.is_empty() or d["row"] > best["row"]:
				best = d
	return best


func _damage_defender(b: Dictionary, amount: float, element: String, attacker: Dictionary = {}) -> void:
	if not b["alive"] or b.get("invuln", 0.0) > 0.0:
		return
	var dmg := amount * Data.element_mult(element, b["element"]) * (0.7 if b.get("buff_t", 0.0) > 0.0 else 1.0)
	b["hp"] -= dmg
	b["flash"] = 0.12
	# Riposte: field units hit back.
	var rip := GS.talent_level("riposte")
	if rip > 0 and b["zone"] == "field" and not attacker.is_empty() and not attacker["dead"]:
		var prev := cur_src
		cur_src = b
		_hit(attacker, dmg * 0.2 * rip, "", false, false)
		cur_src = prev
	# Last stand: a unit that should die survives once (per talent level, per battle).
	if b["hp"] <= 0.0 and b["kind"] == "unit" and saves_left > 0:
		saves_left -= 1
		b["hp"] = 1.0
		b["invuln"] = 2.0
		Sfx.play("talent")
		shake = maxf(shake, 6.0)
		_burst(b["pos"], Color.WHITE, 14, 140.0)
		_float_text(b["pos"] + Vector2(0, -50), "DERNIER REMPART !", Color.WHITE, 18)
		return
	if b["hp"] <= 0.0 and b["alive"]:
		b["alive"] = false
		Sfx.play("ko")
		shake = maxf(shake, 5.0)
		_burst(b["pos"], Color("#c8c0b0"), 10, 120.0)
		if b["kind"] == "unit":
			# Fallen in defence: this unit is lost for good.
			var u := GS.get_unit(b["uid"])
			fallen.append({"id": b["uid"], "type": b["type"], "element": b["element"],
				"name": GS.unit_name(u) if not u.is_empty() else Data.UNIT_TYPES[b["type"]]["name"]})
			_float_text(b["pos"], "MORT", UI.BAD, 20)
			_burst(b["pos"], Color("#a68cff"), 8, 70.0)
		else:
			_float_text(b["pos"], "DÉTRUIT", UI.BAD, 16)


func _step_enemies(dt: float) -> void:
	for e in enemies.duplicate():
		if e["dead"]:
			continue
		e["flash"] = maxf(0.0, e["flash"] - dt)
		e["buff_t"] = maxf(0.0, e["buff_t"] - dt)
		e["shield_t"] = maxf(0.0, e["shield_t"] - dt)
		e["cd"] -= dt
		e["atk_t"] = maxf(0.0, e["atk_t"] - dt)
		if e.get("elite", "") == "regen" and e["hp"] < e["max_hp"]:
			e["hp"] = minf(e["max_hp"], e["hp"] + e["max_hp"] * 0.03 * dt)
		var b := _blocker(e["col"])
		var stop_y := GATE_Y
		if not b.is_empty():
			stop_y = cell_rect("field", b["idx"]).end.y
		if e["special"] == "ranged":
			stop_y += 150.0
		if e["special"] == "heal":
			_enemy_heal(e, dt)
		if e["ability"] != "":
			e["ability_cd"] -= dt
			if e["ability_cd"] <= 0.0:
				e["ability_cd"] = _boss_ability(e, b, stop_y)
		var top: float = e["pos"].y - e["radius"]
		var spd: float = e["speed"] * (e["buff_mult"] if e["buff_t"] > 0.0 else 1.0)
		if top > stop_y:
			e["moving"] = true
			e["pos"].y -= minf(spd * dt, top - stop_y)
			continue
		e["moving"] = false
		if e["special"] == "explode":
			_explode(e, b)
			continue
		if e["cd"] > 0.0:
			continue
		e["cd"] = e["rate"]
		e["atk_t"] = 0.3
		if e["special"] == "ranged":
			var to: Vector2 = Vector2(e["pos"].x, GATE_Y) if b.is_empty() else b["pos"]
			shots.append({"kind": "enemy_arrow", "from": e["pos"], "to": to, "t": 0.0, "dur": 0.3})
			Sfx.play("arrow", -10.0, 0.2)
		if b.is_empty():
			gate_hp -= e["atk"]
			gate_hits += 1
			shake = maxf(shake, 6.0 if e["boss"] else 3.0)
			Sfx.play("gate", -2.0, 0.1)
			_float_text(Vector2(e["pos"].x, GATE_Y - 10), "-%d" % roundi(e["atk"]), UI.BAD, 16)
			_burst(Vector2(e["pos"].x, GATE_Y), Color("#8a5a32"), 4, 80.0)
			var thorns := GS.talent_level("epines")
			if thorns > 0 and e["special"] != "ranged":
				cur_src = {}
				_hit(e, 6.0 * thorns, "", false, false)
		else:
			Sfx.play("hit", -10.0, 0.2)
			_damage_defender(b, e["atk"], e["element"], e)


func _enemy_heal(e: Dictionary, dt: float) -> void:
	e["heal_t"] -= dt
	if e["heal_t"] > 0.0:
		return
	e["heal_t"] = 1.0
	for o in enemies:
		if not o["dead"] and o["pos"].distance_to(e["pos"]) < 110.0 and o["hp"] < o["max_hp"]:
			o["hp"] = minf(o["max_hp"], o["hp"] + Data.ENEMIES["chaman"]["heal"])
			_float_text(o["pos"] + Vector2(0, -o["radius"] - 8), "+%d" % int(Data.ENEMIES["chaman"]["heal"]), UI.GOOD, 12)
	_burst(e["pos"], Color("#6ad04a"), 6, 70.0)


func _explode(e: Dictionary, b: Dictionary) -> void:
	Sfx.play("fireball")
	shake = maxf(shake, 9.0)
	hitstop = maxf(hitstop, 0.06)
	_burst(e["pos"], Color("#f08030"), 18, 200.0)
	_burst(e["pos"], Color("#3a3a3a"), 10, 120.0)
	_float_text(e["pos"] + Vector2(0, -30), "BOUM !", Color("#ff8040"), 22)
	if b.is_empty():
		gate_hp -= e["atk"]
	else:
		for d in defenders:
			if d["alive"] and d["zone"] == "field" and d["pos"].distance_to(b["pos"]) < 100.0:
				_damage_defender(d, e["atk"] * (1.0 if is_same(d, b) else 0.5), e["element"])
	_kill(e, false)


## Boss ability; returns the cooldown until the next use.
func _boss_ability(e: Dictionary, b: Dictionary, stop_y: float) -> float:
	var bd := Data.enemy_def(e["type"])
	match e["ability"]:
		"summon":
			# First cycle: 2 reinforcements, then 3 once the bosses loop.
			var n_summon := 2 if GS.objective_index <= Data.BOSS_ORDER.size() else 3
			for i in n_summon:
				var at: Vector2 = e["pos"] + Vector2((i - 0.5 * (n_summon - 1)) * 50.0, rng.randf_range(10, 40))
				at.x = clampf(at.x, GRID_X + 8, GRID_X + CELL * 3 - 8)
				_spawn({"type": "gobelin", "boss": false, "element": e["element"]}, at)
				wave_total += 1
				_burst(at, Color("#6ad04a"), 8, 90.0)
			Sfx.play("horn", -6.0)
			_float_text(e["pos"] + Vector2(0, -70), "AUX ARMES !", UI.BAD, 18)
		"dash":
			var top: float = e["pos"].y - e["radius"]
			if top > stop_y + 4:
				e["pos"].y -= minf(90.0, top - stop_y)
				_burst(e["pos"] + Vector2(0, 30), Color("#c8a878"), 12, 130.0)
				Sfx.play("slash")
			for o in enemies:
				if o["type"] == "loup":
					o["buff_t"] = 3.0
					o["buff_mult"] = 1.6
			_float_text(e["pos"] + Vector2(0, -70), "HURLEMENT !", UI.BAD, 18)
		"warcry":
			for o in enemies:
				o["buff_t"] = 4.0
				o["buff_mult"] = 1.4
			e["shield_t"] = 3.0
			shake = maxf(shake, 6.0)
			Sfx.play("horn")
			_float_text(e["pos"] + Vector2(0, -70), "CRI DE GUERRE !", UI.BAD, 18)
		"slam":
			if e["pos"].y - e["radius"] > stop_y + 6:
				return 1.0  # waits until it reaches the defence
			shake = 16.0
			hitstop = 0.12
			Sfx.play("gate")
			Sfx.play("fireball", -4.0)
			_burst(e["pos"] + Vector2(0, 30), Color("#8a7a5a"), 20, 220.0)
			_float_text(e["pos"] + Vector2(0, -70), "SÉISME !", UI.BAD, 22)
			if b.is_empty():
				gate_hp -= e["atk"] * 0.5
			for d in defenders:
				if d["alive"] and d["zone"] == "field" and absf(d["pos"].x - e["pos"].x) < 150.0:
					_damage_defender(d, e["atk"] * 0.6, e["element"])
					d["stun"] = 1.5
	return bd.get("cd", 6.0)


# =============================================================================================
# Effects
# =============================================================================================
func _step_fx(real: float, dt: float) -> void:
	for s in shots.duplicate():
		s["t"] += dt
		if s["t"] >= s["dur"]:
			_free_shot(s)
			shots.erase(s)
	for t in texts.duplicate():
		t["t"] += real
		t["pos"].y -= 34.0 * real
		if t["t"] > 0.9:
			texts.erase(t)
	for p in particles.duplicate():
		p["t"] += real
		p["pos"] += p["vel"] * real
		p["vel"] = p["vel"] * 0.9 + p.get("grav", Vector2(0, 200)) * real
		if p["t"] > p["life"]:
			particles.erase(p)
	for c in coins_fx.duplicate():
		c["t"] += real
		if c["t"] < 0.3:
			c["pos"] += c["vel"] * real
			c["vel"] *= 0.88
		else:
			var to: Vector2 = COIN_TARGET - c["pos"]
			c["pos"] += to.normalized() * minf(to.length(), (600.0 + c["t"] * 1400.0) * real)
			if to.length() < 12.0:
				coins_fx.erase(c)
				Sfx.play("coin", -16.0, 0.2)
	for b in banners.duplicate():
		b["t"] += real
		if b["t"] > b["dur"]:
			banners.erase(b)


## Particles are 3D now: positions given in screen space are lifted to the ground (or the wall top).
func _particle(at: Vector2, c: Color, spd: float, vel: Vector2 = Vector2.ZERO) -> void:
	if world3d == null:
		return
	World3D_Kit.burst(world3d, _w(at, _shot_h(at) - 0.4), c, 2, maxf(1.0, spd / 40.0), 0.5, 0.08,
		1.0 if vel != Vector2.ZERO else -6.0)


func _burst(at: Vector2, c: Color, n: int, spd: float) -> void:
	if world3d == null:
		return
	World3D_Kit.burst(world3d, _w(at, _shot_h(at) - 0.4), c, n, maxf(1.0, spd / 40.0), 0.6, 0.12)


func _float_text(p: Vector2, s: String, c: Color, size_px: int) -> void:
	texts.append({"pos": p, "text": s, "color": c, "size": size_px, "t": 0.0})


func _banner(title: String, sub: String, c: Color) -> void:
	banners.append({"title": title, "sub": sub, "color": c, "t": 0.0, "dur": 1.4})


## Recap of the units that died in this battle (they are gone for good).
func _losses_panel() -> Control:
	var box := UI.vbox(6)
	if fallen.is_empty():
		box.add_child(UI.icon_label(Art.icon("check"), "Aucune perte : toute ta troupe est rentrée !", 16, UI.GOOD, 22))
		return box
	box.add_child(UI.header("Pertes (%d)" % fallen.size(), "icons/soul"))
	var row := UI.hbox(8)
	for f in fallen:
		var s := UI.slot(Art.unit_of({"type": f["type"], "element": f["element"]}), "", "%s (%s) - mort au combat" % [
			f["name"], Data.ELEMENTS[f["element"]]["name"]], 44)
		s.modulate = Color(0.75, 0.6, 0.6)
		var cell := UI.vbox(0)
		cell.add_child(s)
		cell.add_child(UI.label(f["name"], 12, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(cell)
	box.add_child(row)
	box.add_child(UI.label("Leurs objets sont revenus à l'inventaire.", 13, UI.TEXT_DIM))
	return box


## Survivors earn experience: surviving, each kill, and a bonus after a boss fight.
func _award_xp() -> Array:
	var boss_fight := false
	for w in waves:
		if w.has("boss"):
			boss_fight = true
	var ups: Array = []
	for d in defenders:
		if d["kind"] != "unit" or not d["alive"]:
			continue
		var u := GS.get_unit(d["uid"])
		if u.is_empty():
			continue
		var xp := roundi((Data.XP_SURVIVE + Data.XP_KILL * d.get("kills", 0) + (Data.XP_BOSS if boss_fight else 0)) * GS.xp_mult())
		var gained := GS.give_xp(u, xp)
		if gained > 0:
			ups.append({"unit": u, "gained": gained})
	return ups


func _levels_panel(ups: Array) -> Control:
	var box := UI.vbox(6)
	if ups.is_empty():
		return box
	box.add_child(UI.header("Montées de niveau (%d)" % ups.size(), "icons/stat_atk"))
	var row := UI.hbox(8)
	for up in ups:
		var u: Dictionary = up["unit"]
		var lv := GS.unit_level(u)
		var cell := UI.vbox(0)
		cell.add_child(UI.slot(Art.unit_of(u), "", "%s : niveau %d (+%d %% PV, +%d %% dégâts au total)" % [GS.unit_name(u),
			lv, roundi(Data.LEVEL_HP * 100 * (lv - 1)), roundi(Data.LEVEL_DMG * 100 * (lv - 1))], 44))
		cell.add_child(UI.label("niv. %d" % lv, 12, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(cell)
	box.add_child(row)
	return box


func _victory() -> void:
	phase = "done"
	for f in fallen:
		GS.lose_unit(f["id"])
	var ups := _award_xp()
	var report := GS.end_turn(earned_coins, earned_souls, earned_pearls)
	if GS.is_over:
		return
	victory = {"report": report, "ups": ups}
	reward_choices = GS.roll_boss_rewards() if boss_killed else []
	reward_done = ""
	_show_victory()


## Rebuilt each time (choosing the reward updates it). Closing is refused until a reward is picked.
func _show_victory() -> void:
	var report: Dictionary = victory["report"]
	var ups: Array = victory["ups"]
	var v := UI.vbox(8)
	v.custom_minimum_size = Vector2(620, 0)
	v.add_child(UI.label("La porte a tenu ! Elle revient à 100 % de sa vie.", 18, UI.GOOD))
	var gains := UI.hbox(26)
	gains.alignment = BoxContainer.ALIGNMENT_CENTER
	gains.add_child(UI.icon_label(Art.icon("coin"), "+%d" % report["coins"], 26, UI.ACCENT, 48))
	gains.add_child(UI.icon_label(Art.icon("soul"), "+%d" % report["souls"], 26, Color("#c8b8ff"), 48))
	if report["pearls"] > 0:
		gains.add_child(UI.icon_label(Art.icon("pearl"), "+%d" % report["pearls"], 26, Color("#f0e0f8"), 48))
	gains.add_child(UI.icon_label(Art.enemy("gobelin"), "%d vaincus" % kills, 22, UI.TEXT, 48))
	v.add_child(gains)
	if not reward_choices.is_empty():
		v.add_child(_reward_panel())
	v.add_child(_losses_panel())
	v.add_child(_levels_panel(ups))
	v.add_child(UI.label("Bilan de la ville :", 16, UI.ACCENT))
	for line in report["lines"]:
		var l := UI.label(line, 15)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	v.add_child(UI.label("Début du tour %d." % GS.turn, 16, UI.TEXT_DIM))
	var pending := not reward_choices.is_empty() and reward_done == ""
	var back := UI.button("Choisis d'abord ta récompense" if pending else "Retour à la ville", _leave_victory, UI.ACCENT, 20, not pending)
	v.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, mini(560, 380 + (150 if not reward_choices.is_empty() else 0)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(v)
	main.open_overlay("VICTOIRE - TOUR %d TERMINÉ" % (GS.turn - 1), scroll, _leave_victory)


func _leave_victory() -> void:
	if not reward_choices.is_empty() and reward_done == "":
		Sfx.play("error")
		_show_victory.call_deferred()
		return
	main.show_screen("town")


func _reward_panel() -> Control:
	var box := UI.vbox(6)
	box.add_child(UI.header("Récompense du boss : choisis-en une", "icons/chest"))
	var row := UI.hbox(10)
	for k in reward_choices:
		var r: Dictionary = Data.BOSS_REWARDS[k]
		var txt := "%s\n%s" % [r["name"], r["desc"]]
		if GS.reward_amount(k) > 0:
			txt = "%s\n%s (+%d)" % [r["name"], r["desc"], GS.reward_amount(k)]
		var chosen: bool = reward_done == k
		var b := UI.card_button(Art.tex(r["icon"]), txt, _pick_reward.bind(k), chosen, reward_done == "", Vector2(200, 140), 48)
		if reward_done != "" and not chosen:
			b.modulate = Color(0.5, 0.5, 0.5)
		for l in b.find_children("*", "Label", true, false):
			(l as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(l as Label).custom_minimum_size.x = 180
		row.add_child(b)
	box.add_child(row)
	if reward_done != "":
		box.add_child(UI.icon_label(Art.icon("check"), victory.get("reward_text", ""), 16, UI.GOOD, 22))
	return box


func _pick_reward(key: String) -> void:
	if reward_done != "":
		return
	reward_done = key
	victory["reward_text"] = GS.apply_reward(key)
	Sfx.play("rare")
	_show_victory()


# =============================================================================================
# 3D battlefield. The camera reproduces the old 2D projection exactly, so the game logic keeps its
# screen-space coordinates; _w() turns them into 3D positions. The 2D overlay (bars, numbers,
# banners) is this Control's own drawing, shown above the 3D view (show_behind_parent).
# =============================================================================================
const PPU := 40.0
const CY := 328.0
const WALL_H := 1.63
var view3d := {}
var cam3d: Camera3D
var world3d: Node3D
var tiles := {}
var tile_mats := {}
var prep_nodes: Array = []
var _mats := {}


func _w(p: Vector2, h: float = 0.0) -> Vector3:
	var t := deg_to_rad(40.0)
	var yb := ((CY - p.y) / PPU - h * sin(t)) / cos(t)
	return Vector3((p.x - 640.0) / PPU, h, -yb)


func _feet(zone: String, idx: int) -> Vector2:
	var r := cell_rect(zone, idx)
	return Vector2(r.get_center().x, r.end.y - 8)


func _zone_h(zone: String) -> float:
	return WALL_H if zone == "wall" else 0.0


func _setup_3d() -> void:
	view3d = World3D_Kit.make_view(self, Vector2i(1280, 656), "dusk")
	(view3d["container"] as Control).show_behind_parent = true
	cam3d = view3d["camera"]
	world3d = view3d["root"]
	World3D_Kit.setup_camera(cam3d, 40.0, 32.0, Vector3.ZERO)
	var field := World3D_Kit.load_model("res://assets/models/combat.glb")
	world3d.add_child(field)
	World3D_Kit.dress_ground(field)
	World3D_Kit.dress_roads(field)
	World3D_Kit.add_fire_lights(field, 12)
	World3D_Kit.embers(world3d, Vector3(0, 1.2, -1), Vector3(15, 1.5, 9), 70)
	var tex := _tile_texture()
	for zone in ["wall", "field"]:
		for i in 9:
			var r := cell_rect(zone, i).grow(-3)
			var h := _zone_h(zone)
			var a := _w(r.position, h)
			var b := _w(r.end, h)
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(absf(b.x - a.x), absf(b.z - a.z))
			mi.mesh = pm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = tex
			m.albedo_color = Color(1, 1, 1, 0.3)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = (a + b) / 2.0 + Vector3(0, 0.04, 0)
			world3d.add_child(mi)
			tiles["%s:%d" % [zone, i]] = mi
			tile_mats["%s:%d" % [zone, i]] = m


func _tile_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var edge := x < 2 or y < 2 or x > 29 or y > 29
			img.set_pixel(x, y, Color(1, 1, 1, 0.9 if edge else 0.18))
	return ImageTexture.create_from_image(img)


func _make_unit_node(type: String, element: String) -> Node3D:
	var r := Rig3D.create(type, element)
	r.rotation.y = deg_to_rad(12)
	world3d.add_child(r)
	return r


func _make_structure_node(type: String, tier: int) -> Node3D:
	var n := World3D_Kit.load_model("res://assets/models/structures/%s.glb" % type)
	World3D_Kit.apply_tier(n, tier)
	world3d.add_child(n)
	return n


func _clear_prep_models() -> void:
	for n in prep_nodes:
		if is_instance_valid(n):
			n.queue_free()
	prep_nodes = []


## Models standing on the grids while the player builds the formation.
func _sync_prep_models() -> void:
	if world3d == null:
		return
	_clear_prep_models()
	for zone in ["wall", "field"]:
		for i in 9:
			var c = GS.formation[zone][i]
			if c == null or not GS.slot_open(zone, i):
				continue
			var n: Node3D
			if c["kind"] == "unit":
				var u := GS.get_unit(c["id"])
				if u.is_empty():
					continue
				n = _make_unit_node(u["type"], u["element"])
			else:
				var st := GS.get_structure(c["id"])
				if st.is_empty():
					continue
				n = _make_structure_node(st["type"], st["tier"])
			n.position = _w(_feet(zone, i), _zone_h(zone))
			n.set_meta("cell", "%s:%d" % [zone, i])
			prep_nodes.append(n)


func _make_defender_node(d: Dictionary) -> void:
	var n: Node3D
	if d["kind"] == "unit":
		n = _make_unit_node(d["type"], d["element"])
	else:
		n = _make_structure_node(d["type"], d["tier"])
	n.position = _w(_feet(d["zone"], d["idx"]), _zone_h(d["zone"]))
	d["node"] = n
	d["_prev_atk"] = 0.0


func _make_enemy_node(e: Dictionary) -> void:
	var r := Rig3D.create(e["type"], e["element"])
	r.rotation.y = PI
	r.play("walk")
	world3d.add_child(r)
	r.position = _w(_enemy_feet(e))
	e["node"] = r
	e["_prev_atk"] = 0.0


func _enemy_feet(e: Dictionary) -> Vector2:
	return (e["pos"] as Vector2) + Vector2(0, e["radius"] * 0.55)


func _set_flash(d: Dictionary, on: bool, col: Color = Color(1, 1, 1)) -> void:
	if d.get("_fl", false) == on or not d.has("node") or not is_instance_valid(d["node"]):
		return
	d["_fl"] = on
	World3D_Kit.highlight(d["node"], on, col)


func _mat(key: String, col: Color, emit: float) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = emit
		if col.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[key] = m
	return _mats[key]


func _shot_node(s: Dictionary) -> Node3D:
	var mi := MeshInstance3D.new()
	match s["kind"]:
		"arrow", "enemy_arrow":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.025
			cm.bottom_radius = 0.025
			cm.height = 0.7
			mi.mesh = cm
			mi.material_override = _mat(s["kind"], Color("#ff6a4a") if s["kind"] == "enemy_arrow" else Color("#e8dcc0"), 0.6)
		"magic":
			var sm := SphereMesh.new()
			sm.radius = 0.16
			sm.height = 0.32
			mi.mesh = sm
			mi.material_override = _mat("orb", Color("#7fe0ff"), 4.0)
		"fireball", "meteor":
			var sm2 := SphereMesh.new()
			sm2.radius = 0.32 if s["kind"] == "fireball" else 0.42
			sm2.height = sm2.radius * 2.0
			mi.mesh = sm2
			mi.material_override = _mat("fire", Color("#ff7a20"), 5.0)
		"slash", "aura":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.7
			tm.outer_radius = 0.82
			mi.mesh = tm
			mi.material_override = _mat(s["kind"], Color(1, 0.85, 0.4, 0.8) if s["kind"] == "aura" else Color(1, 1, 1, 0.8), 3.0)
		_:
			var sm3 := SphereMesh.new()
			sm3.radius = 0.18
			sm3.height = 0.36
			mi.mesh = sm3
			mi.material_override = _mat("melee", Color(1, 1, 1, 0.7), 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.add_child(mi)
	return mi


func _shot_h(p: Vector2) -> float:
	return WALL_H + 0.9 if p.y < GATE_Y else 0.9


## Keeps every 3D node in step with the game state (called every frame).
func _sync_3d(_delta: float) -> void:
	if world3d == null:
		return
	if shake > 0.0:
		cam3d.h_offset = randf_range(-1, 1) * shake / 120.0
		cam3d.v_offset = randf_range(-1, 1) * shake / 120.0
	else:
		cam3d.h_offset = 0.0
		cam3d.v_offset = 0.0
	for key in tile_mats:
		var parts: PackedStringArray = key.split(":")
		var hl: bool = phase == "prep" and hover_cell.get("zone", "") == parts[0] and hover_cell.get("idx", -1) == int(parts[1])
		var m: StandardMaterial3D = tile_mats[key]
		if not GS.slot_open(parts[0], int(parts[1])):
			m.albedo_color = Color(0.1, 0.05, 0.08, 0.55 if phase == "prep" else 0.0)
		elif hl:
			m.albedo_color = Color(1, 0.8, 0.3, 0.75 + 0.2 * sin(time * 8.0))
		else:
			m.albedo_color = Color(1, 1, 1, 0.3 if phase == "prep" else 0.07)
	if phase == "prep":
		return
	for d in defenders:
		if not d.has("node") or not is_instance_valid(d["node"]):
			continue
		var n: Node3D = d["node"]
		var off := Vector2.ZERO
		if d["lunge"] > 0.0 and not d["ranged"]:
			off = d["dir"] * 8.0 * sin(d["lunge"] / 0.14 * PI)
		n.position = _w(_feet(d["zone"], d["idx"]) + off, _zone_h(d["zone"]))
		if n is Rig3D:
			var r: Rig3D = n
			if not d["alive"]:
				if r.anim != "dead":
					r.play("dead")
			elif d["atk_t"] > d["_prev_atk"] + 0.01:
				r.play(Art.attack_anim(d["type"]))
			r.speed = 0.0 if d["stun"] > 0.0 else (1.4 if d.get("buff_t", 0.0) > 0.0 else 1.0)
		d["_prev_atk"] = d["atk_t"]
		_set_flash(d, d["flash"] > 0.0 and d["alive"])
		if not d["alive"] and d["kind"] == "structure" and n.visible:
			n.visible = false
			World3D_Kit.burst(world3d, n.position + Vector3(0, 0.5, 0), Color("#8a6a4a"), 20, 4.0)
	for e in enemies:
		if not e.has("node") or not is_instance_valid(e["node"]):
			continue
		var r2: Rig3D = e["node"]
		r2.position = _w(_enemy_feet(e))
		if e["atk_t"] > e["_prev_atk"] + 0.01:
			r2.play(Art.attack_anim(e["type"]))
		elif e["moving"] and r2.anim != "walk" and r2.anim not in ["atk", "shoot"]:
			r2.play("walk")
		elif not e["moving"] and r2.anim == "walk":
			r2.play("idle")
		r2.speed = e["buff_mult"] if e["buff_t"] > 0.0 else 1.0
		e["_prev_atk"] = e["atk_t"]
		_set_flash(e, e["flash"] > 0.0)
		if (e["shield_t"] > 0.0) != e.get("_sh", false):
			e["_sh"] = e["shield_t"] > 0.0
			if not e["_sh"]:
				World3D_Kit.highlight(r2, false)
			else:
				World3D_Kit.highlight(r2, true, Color(0.4, 0.7, 1.0))
	for s in shots:
		if not s.has("node"):
			s["node"] = _shot_node(s)
		var node: Node3D = s["node"]
		var k: float = clampf(s["t"] / s["dur"], 0.0, 1.0)
		node.visible = s["t"] >= 0.0
		var from: Vector2 = s["from"]
		var to: Vector2 = s["to"]
		match s["kind"]:
			"slash", "aura":
				node.position = _w(from, _shot_h(from) - 0.7)
				node.scale = Vector3.ONE * (0.6 + k * (2.4 if s["kind"] == "aura" else 1.2))
				(node as MeshInstance3D).transparency = k
			"meteor":
				var a3 := _w(to, 9.0) + Vector3(-2.5, 0, 0)
				node.position = a3.lerp(_w(to, 0.3), k)
				if k > 0.95 and not s.get("_boom", false):
					s["_boom"] = true
					World3D_Kit.burst(world3d, _w(to, 0.3), Color("#ff8a30"), 26, 6.0)
			_:
				var a := _w(from, _shot_h(from))
				var b := _w(to, 0.8)
				var pos := a.lerp(b, k)
				if s["kind"] in ["arrow", "enemy_arrow"]:
					pos.y += sin(k * PI) * 1.2
					var nxt := a.lerp(b, minf(1.0, k + 0.05))
					nxt.y += sin(minf(1.0, k + 0.05) * PI) * 1.2
					node.position = pos
					if nxt.distance_to(pos) > 0.001:
						node.look_at(nxt, Vector3.UP)
						node.rotate_object_local(Vector3.RIGHT, PI / 2.0)
				else:
					node.position = pos


func _free_shot(s: Dictionary) -> void:
	if s.has("node") and is_instance_valid(s["node"]):
		(s["node"] as Node).queue_free()


# --- 2D overlay above the 3D view ----------------------------------------------------------
func _screen(p3: Vector3) -> Vector2:
	return cam3d.unproject_position(p3) if cam3d else Vector2.ZERO


func _top_of(n: Node3D, extra: float = 0.0) -> Vector2:
	var h: float = n.get_meta("h", -1.0)
	if h < 0.0:
		var aabb := AABB()
		var first := true
		for mi in World3D_Kit.meshes(n):
			var m: MeshInstance3D = mi
			if m.mesh == null:
				continue
			var bb := (n.global_transform.affine_inverse() * m.global_transform) * m.mesh.get_aabb()
			aabb = bb if first else aabb.merge(bb)
			first = false
		h = aabb.end.y * n.scale.y if not first else 1.6
		n.set_meta("h", h)
	return _screen(n.global_position + Vector3(0, h + extra, 0))


func _draw() -> void:
	var off := Vector2.ZERO
	if shake > 0.0:
		off = Vector2(roundf(randf_range(-1, 1) * shake / 4.0) * 2.0, roundf(randf_range(-1, 1) * shake / 4.0) * 2.0)
	Art.base_xform = Transform2D(0.0, off)
	draw_set_transform_matrix(Art.base_xform)
	if phase == "prep":
		for zone in ["wall", "field"]:
			for i in 9:
				if not GS.slot_open(zone, i):
					var cr := cell_rect(zone, i)
					Art.draw(self, Art.icon("lock"), cr.get_center() + Vector2(0, -4), 3.0, Color(1, 1, 1, 0.8))
					UI.draw_text(self, Vector2(cr.position.x, cr.end.y - 16), "talent %d" % GS.slot_talent_level(i), 11,
						UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, CELL)
		for n in prep_nodes:
			if not is_instance_valid(n):
				continue
			var cell: String = n.get_meta("cell", "")
			var parts := cell.split(":")
			var c = GS.formation[parts[0]][int(parts[1])]
			if c == null:
				continue
			var top := _top_of(n, 0.15)
			var picked: bool = not sel.is_empty() and sel["kind"] == c["kind"] and sel["id"] == c["id"]
			if picked or (c["kind"] == "unit" and c["id"] == sel_unit):
				draw_rect(cell_rect(parts[0], int(parts[1])).grow(-2), UI.ACCENT, false, 3.0)
			if c["kind"] == "unit":
				var u := GS.get_unit(c["id"])
				if not u.is_empty():
					Art.draw(self, Art.element(u["element"]), top + Vector2(0, -8), 2.0)
					_level_badge(top + Vector2(-26, -16), GS.unit_level(u))
					for k in u["items"].size():
						draw_rect(Rect2(top + Vector2(10 + k * 8, -10), Vector2(5, 5)), UI.ACCENT)
	else:
		_draw_battle_overlay()
	var font := UI.font()
	for t in texts:
		var a2: float = 1.0 - t["t"] / 0.9
		var pop: float = 1.0 + 0.7 * maxf(0.0, 1.0 - t["t"] / 0.12)
		var fs := int(t["size"] * pop)
		draw_string_outline(font, t["pos"] + Vector2(-80, 0), t["text"], HORIZONTAL_ALIGNMENT_CENTER, 160, fs, 6,
			Color(UI.OUTLINE, a2))
		draw_string(font, t["pos"] + Vector2(-80, 0), t["text"], HORIZONTAL_ALIGNMENT_CENTER, 160, fs, Color(t["color"], a2))
	for c2 in coins_fx:
		Art.draw(self, Art.icon("coin"), c2["pos"], 2.0)
	Art.base_xform = Transform2D.IDENTITY
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if not boss_ref.is_empty():
		_draw_boss_bar()
	for b in banners:
		_draw_banner(b)


## Small plate showing a unit's level.
func _level_badge(at: Vector2, lv: int) -> void:
	var r := Rect2(at, Vector2(22, 14))
	draw_rect(r.grow(2), UI.OUTLINE)
	draw_rect(r, UI.ACCENT if lv >= Data.UNIT_MAX_LEVEL else Color("#4a3a6a"))
	UI.draw_text(self, at + Vector2(0, 11), str(lv), 11, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 22)


func _draw_battle_overlay() -> void:
	for d in defenders:
		if not d.has("node") or not is_instance_valid(d["node"]) or not d["alive"]:
			continue
		var n: Node3D = d["node"]
		var top := _top_of(n, 0.15)
		var feet := _screen(n.global_position)
		if d.get("buff_t", 0.0) > 0.0:
			draw_set_transform_matrix(Art.base_xform * Transform2D(0.0, Vector2(1.0, 0.35), 0.0, feet))
			draw_arc(Vector2.ZERO, 30.0 + 2.0 * sin(time * 8.0), 0, TAU, 24, Color(1.0, 0.85, 0.3, 0.9), 4.0)
			draw_set_transform_matrix(Art.base_xform)
		_hp_bar(top + Vector2(-24, -6), 48, d["hp"] / d["max_hp"], UI.GOOD)
		if d["special"] != "":
			var ratio: float = 1.0 - clampf(d["special_cd"] / d["special_time"], 0.0, 1.0)
			_hp_bar(top + Vector2(-24, 1), 48, ratio, Color("#7fe0f0") if ratio < 1.0 else UI.ACCENT, 4.0)
		if d["kind"] == "unit":
			Art.draw(self, Art.element(d["element"]), top + Vector2(-34, -2), 2.0)
			_level_badge(top + Vector2(26, -12), d.get("level", 1))
			if d.get("invuln", 0.0) > 0.0:
				draw_arc(top + Vector2(0, 30), 26.0, 0, TAU, 24, Color(1, 1, 1, 0.7), 3.0)
		if d["stun"] > 0.0:
			for k in 3:
				var a := time * 6.0 + k * TAU / 3.0
				draw_rect(Rect2(top + Vector2(cos(a) * 18, -16 + sin(a) * 5), Vector2(6, 6)), UI.ACCENT)
		if not inspect.is_empty() and is_same(inspect["ref"], d):
			draw_rect(cell_rect(d["zone"], d["idx"]).grow(-2), UI.ACCENT, false, 3.0)
	for e in enemies:
		if not e.has("node") or not is_instance_valid(e["node"]):
			continue
		var top2 := _top_of(e["node"], 0.15)
		var r: float = 22.0 if not e["boss"] else 44.0
		if not e["boss"]:
			_hp_bar(top2 + Vector2(-r, -6), r * 2.0, e["hp"] / e["max_hp"], UI.BAD, 4.0)
		if e["element"] != "":
			Art.draw(self, Art.element(e["element"]), top2 + Vector2(r + 10, -4), 2.0)
		if e.get("elite", "") != "":
			var ad: Dictionary = Data.ELITE_AFFIXES[e["elite"]]
			var ef := _screen((e["node"] as Node3D).global_position)
			draw_set_transform_matrix(Art.base_xform * Transform2D(0.0, Vector2(1.0, 0.4), 0.0, ef))
			draw_arc(Vector2.ZERO, 30.0 + 3.0 * sin(time * 6.0), 0, TAU, 24, Color(ad["color"], 0.85), 4.0)
			draw_set_transform_matrix(Art.base_xform)
			UI.draw_text(self, top2 + Vector2(-60, -12), "ÉLITE " + ad["name"], 11, ad["color"], HORIZONTAL_ALIGNMENT_CENTER, 120)
		if not inspect.is_empty() and is_same(inspect["ref"], e):
			var f := _screen((e["node"] as Node3D).global_position)
			draw_arc(f + Vector2(0, -6), 30.0, 0, TAU, 24, UI.ACCENT, 3.0)


func _hp_bar(p: Vector2, width: float, ratio: float, c: Color, height: float = 6.0) -> void:
	p = p.snapped(Vector2(2, 2))
	draw_rect(Rect2(p - Vector2(2, 2), Vector2(width + 4, height + 4)), UI.OUTLINE)
	draw_rect(Rect2(p, Vector2(width, height)), Color("#3a2a20"))
	draw_rect(Rect2(p, Vector2(snappedf(width * clampf(ratio, 0.0, 1.0), 2.0), height)), c)


func _draw_boss_bar() -> void:
	var bd := Data.enemy_def(boss_ref["type"])
	var rect := Rect2(400, 6, 480, 46)
	draw_style_box(UI.wood(true, 0), rect)
	draw_texture_rect(Art.enemy(boss_ref["type"]), Rect2(rect.position + Vector2(8, 4), Vector2(38, 38)), false)
	UI.draw_text(self, rect.position + Vector2(60, 20), bd["name"], 16, UI.BAD)
	if boss_ref["element"] != "":
		Art.draw(self, Art.element(boss_ref["element"]), rect.position + Vector2(456, 14), 2.0)
	var ratio: float = clampf(boss_ref["hp"] / boss_ref["max_hp"], 0.0, 1.0)
	var bar := Rect2(rect.position + Vector2(60, 26), Vector2(400, 12))
	draw_rect(bar.grow(2), UI.OUTLINE)
	draw_rect(bar, Color("#3a1a14"))
	draw_rect(Rect2(bar.position, Vector2(snappedf(bar.size.x * ratio, 2.0), bar.size.y)), Color("#e03a2a"))
	draw_rect(Rect2(bar.position, Vector2(snappedf(bar.size.x * ratio, 2.0), 3)), Color("#ff8a6a"))


func _draw_banner(b: Dictionary) -> void:
	var t: float = b["t"]
	var d: float = b["dur"]
	var a := clampf(minf(t / 0.15, (d - t) / 0.3), 0.0, 1.0)
	var pop := 1.0 + 0.5 * maxf(0.0, 1.0 - t / 0.18)
	var cy := 360.0
	draw_rect(Rect2(0, cy - 46, size.x, 92), Color(0, 0, 0, 0.35 * a))
	draw_rect(Rect2(0, cy - 46, size.x, 4), Color(b["color"], a))
	draw_rect(Rect2(0, cy + 42, size.x, 4), Color(b["color"], a))
	var font := UI.title_font()
	var fs := int(44 * pop)
	draw_string_outline(font, Vector2(0, cy + 8), b["title"], HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 10, Color(UI.OUTLINE, a))
	draw_string(font, Vector2(0, cy + 8), b["title"], HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(b["color"], a))
	var f2 := UI.font()
	draw_string_outline(f2, Vector2(0, cy + 34), b["sub"], HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, 5, Color(UI.OUTLINE, a))
	draw_string(f2, Vector2(0, cy + 34), b["sub"], HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color(UI.TEXT, a))


# --- Keyboard (called by main) -------------------------------------------------------------
const TABS := ["citoyen", "structures", "coffre"]


func handle_key(k: InputEventKey) -> bool:
	var code := k.keycode
	if code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if phase == "prep":
			_start_battle()
			return true
		if phase == "battle":
			main.toggle_battle_pause()
			return true
		return false
	var dg: int = main.key_digit(k)
	if phase in ["battle", "won"] and dg >= 1 and dg <= 3:
		_set_speed(float(dg))
		return true
	if code == KEY_TAB and phase == "prep":
		_set_tab(UI.cycle(TABS, tab, -1 if k.shift_pressed else 1))
		return true
	return false
