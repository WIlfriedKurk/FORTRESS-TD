extends Control
## ARBRE DE TALENT drawn as a real tree: the gate is the root, branches grow toward the unit
## and element talents, and two exclusive "voies" (keystones) sit on the roots: pick only one.
## Hover a medallion for a quick card, click to see it on the right, double-click to buy.
## Buying is juicy: souls fly into the medallion, it pops, sparks burst and the branch lights up.

const TREE_W := 900.0
const TREE_H := 560.0
const R := 34.0
const KR := 40.0   # keystone size

var nodes: Array = Data.TALENT_TREE
var selected := ""
var hovered := ""
var time := 0.0
var info: PanelContainer
var confirm_reset := false

# Effects.
var sparks: Array = []    # {pos, vel, t, life, col, size}
var orbs: Array = []      # souls flying to a medallion: {from, to, t, delay}
var pops := {}            # key -> time left of the "pop" scale
var glows := {}           # key -> time left of the lit branch
var rings: Array = []     # {pos, t, col}
var floats: Array = []    # {pos, text, t, col}


func _ready() -> void:
	if selected == "" or Data.talent_node(selected).is_empty() or not (Data.talent_node(selected) in nodes):
		selected = nodes[0]["key"]
	custom_minimum_size = Vector2(1248, TREE_H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	GS.changed.connect(_on_changed)
	_build_info()


func _on_changed() -> void:
	if is_inside_tree():
		_build_info()
		queue_redraw()


func _process(delta: float) -> void:
	time += delta
	for k in pops.keys():
		pops[k] -= delta
		if pops[k] <= 0.0:
			pops.erase(k)
	for k in glows.keys():
		glows[k] -= delta
		if glows[k] <= 0.0:
			glows.erase(k)
	for s in sparks:
		s["t"] += delta
		s["vel"].y += 260.0 * delta
		s["pos"] += s["vel"] * delta
	sparks = sparks.filter(func(s): return s["t"] < s["life"])
	for o in orbs:
		o["t"] += delta
	var arrived := orbs.filter(func(o): return o["t"] - o["delay"] >= 0.45)
	for o in arrived:
		_burst(o["to"], Color("#c8b8ff"), 4, 90.0)
	orbs = orbs.filter(func(o): return o["t"] - o["delay"] < 0.45)
	for r in rings:
		r["t"] += delta
	rings = rings.filter(func(r): return r["t"] < 0.7)
	for f in floats:
		f["t"] += delta
	floats = floats.filter(func(f): return f["t"] < 1.2)
	queue_redraw()


func node_pos(n: Dictionary) -> Vector2:
	var p: Vector2 = n["pos"]
	return Vector2(40 + p.x * (TREE_W - 80), 30 + p.y * (TREE_H - 70)).round()


func _radius(n: Dictionary) -> float:
	return KR if n.has("group") else R


func _node_at(p: Vector2) -> String:
	for n in nodes:
		if node_pos(n).distance_to(p) <= _radius(n) + 4:
			return n["key"]
	return ""


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm:
		var h := _node_at(mm.position)
		if h != hovered:
			hovered = h
			if h != "":
				Sfx.play("hover", -8.0)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h != "" else Control.CURSOR_ARROW
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var k := _node_at(mb.position)
		if k != "":
			Sfx.play("click")
			selected = k
			confirm_reset = false
			_build_info()
			if mb.double_click:
				_buy()


# --- Drawing ----------------------------------------------------------------------------------
func _draw() -> void:
	# Ground with roots under the gate.
	var ground := Rect2(0, TREE_H - 44, TREE_W, 44)
	draw_rect(ground, Color("#3e6a34"))
	draw_rect(Rect2(0, TREE_H - 44, TREE_W, 8), Color("#5a8a46"))
	for i in 40:
		draw_rect(Rect2(i * 23 % int(TREE_W), TREE_H - 40 + (i * 7) % 30, 8, 4), Color("#335a2c"))
	var root := node_pos(nodes[0])
	for dx in [-90, -50, 50, 90]:
		_branch(root + Vector2(0, 20), root + Vector2(dx, 64), 12.0, false, 0.0)
	# Branches first (parent -> child), thicker near the trunk.
	for n in nodes:
		if n["parent"] == "":
			continue
		var parent := Data.talent_node(n["parent"])
		var active := GS.talent_level(n["key"]) > 0
		var trunk: bool = parent["parent"] == "" and absf(n["pos"].x - parent["pos"].x) < 0.02
		var width := 26.0 if trunk else (16.0 if parent["parent"] == "" else 11.0)
		if n.has("group"):
			width = 14.0
		_branch(node_pos(parent), node_pos(n), width, active, glows.get(n["key"], 0.0))
	# Foliage behind the upper medallions.
	var leaves := Art.icon("leaves")
	var small := Art.icon("leaves_small")
	for n in nodes:
		var pos := node_pos(n)
		if n["pos"].y < 0.6:
			var sway := sin(time * 1.3 + pos.x * 0.05) * 1.5
			Art.draw(self, leaves, pos + Vector2(sway, -6), 4.0, Color(1, 1, 1, 0.95))
	for spot in [Vector2(0.5, 0.1), Vector2(0.3, 0.08), Vector2(0.7, 0.08), Vector2(0.16, 0.32), Vector2(0.84, 0.32),
			Vector2(0.5, 0.36)]:
		Art.draw(self, small, Vector2(40 + spot.x * (TREE_W - 80), 30 + spot.y * (TREE_H - 70)).round(), 4.0)
	# Fireflies drifting in the canopy.
	for i in 14:
		var fx := fmod(i * 97.0 + time * (8.0 + i % 5), TREE_W)
		var fy := 60.0 + fmod(i * 53.0, 300.0) + sin(time * 1.7 + i) * 12.0
		var a := 0.35 + 0.35 * sin(time * 3.0 + i * 1.7)
		draw_rect(Rect2(Vector2(fx, fy).snapped(Vector2(2, 2)), Vector2(4, 4)), Color(0.9, 1.0, 0.5, a))
	# Medallions.
	for n in nodes:
		if n.has("group"):
			_keystone(n)
		else:
			_medallion(n)
	_draw_fx()
	if hovered != "":
		_hover_card(Data.talent_node(hovered))


func _branch(a: Vector2, b: Vector2, width: float, active: bool, glow: float) -> void:
	# Quadratic curve that leaves the parent sideways then bends up to the child.
	var ctrl := Vector2(b.x, a.y)
	if absf(a.x - b.x) < 10.0:
		ctrl = (a + b) / 2.0
	var steps := int(a.distance_to(b) / 4.0) + 2
	var bark := Color("#8a5a32") if active else Color("#6e4a2a")
	if glow > 0.0:
		bark = bark.lerp(Color("#f4d35e"), clampf(glow / 0.8, 0.0, 1.0))
	for pass_i in 2:
		for i in steps + 1:
			var t := float(i) / steps
			var p := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
			var w := width * (1.0 - 0.35 * t)
			if pass_i == 0:
				w += 6.0
			var sq := Vector2(w, w)
			var col := UI.OUTLINE if pass_i == 0 else bark
			draw_rect(Rect2((p - sq / 2.0).snapped(Vector2(2, 2)), sq.snapped(Vector2(2, 2))), col)
			if pass_i == 1 and i % 5 == 0:
				draw_rect(Rect2((p - Vector2(2, w / 3.0)).snapped(Vector2(2, 2)), Vector2(4, 4)), bark.darkened(0.25))
	if active:
		# Glowing sparks travel along active branches (more of them right after a purchase).
		for j in (3 if glow > 0.0 else 1):
			var k := fmod(time * (0.6 + j * 0.3) + a.x * 0.01 + j * 0.33, 1.0)
			var sp := a.lerp(ctrl, k).lerp(ctrl.lerp(b, k), k)
			draw_rect(Rect2(sp.snapped(Vector2(2, 2)) - Vector2(3, 3), Vector2(6, 6)), Color(0.75, 1.0, 0.5, 0.9))


func _ring_color(key: String, lv: int, maxl: int, unlocked: bool) -> Color:
	if lv >= maxl:
		return UI.ACCENT
	if lv > 0:
		return Color("#6ad04a")
	if unlocked:
		return Color("#c8a060")
	return Color("#5a5048")


func _medallion(n: Dictionary) -> void:
	var key: String = n["key"]
	var pos := node_pos(n)
	var lv := GS.talent_level(key)
	var maxl: int = n["max"]
	var unlocked := GS.talent_unlocked(key)
	var pop: float = pops.get(key, 0.0)
	var r := R * (1.0 + 0.3 * sin(clampf(pop / 0.35, 0.0, 1.0) * PI))
	var ring := _ring_color(key, lv, maxl, unlocked)
	var affordable := unlocked and lv < maxl and GS.souls >= GS.talent_cost(key)
	if affordable:
		draw_circle(pos, r + 9 + 2.0 * sin(time * 4.0), Color(0.42, 0.82, 0.29, 0.22))
	if key == hovered:
		draw_circle(pos, r + 14, Color(1, 0.9, 0.4, 0.18))
	if key == selected:
		draw_circle(pos, r + 10, UI.ACCENT)
	draw_circle(pos, r + 5, UI.OUTLINE)
	draw_circle(pos, r, ring)
	draw_circle(pos, r - 6, Color("#2a1a10") if unlocked else Color("#1c1410"))
	var icon := Art.tex(n["icon"])
	# Fit any icon (small pixel icons or big 3D portraits) inside the medallion.
	var sc := (r * 1.45) / maxf(1.0, maxf(icon.get_width(), icon.get_height()))
	Art.draw(self, icon, pos, sc, Color.WHITE if unlocked else Color(0.35, 0.35, 0.35))
	if not unlocked:
		Art.draw(self, Art.icon("lock"), pos + Vector2(20, 20), 2.0)
	elif affordable:
		var bob := -2.0 if int(time * 3.0) % 2 == 0 else 0.0
		draw_circle(pos + Vector2(24, -24 + bob), 10, UI.OUTLINE)
		draw_circle(pos + Vector2(24, -24 + bob), 8, Color("#6ad04a"))
		UI.draw_text(self, pos + Vector2(14, -18 + bob), "+", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 20)
	_pips(pos, lv, maxl, R)
	UI.draw_text(self, Vector2(pos.x - 80, pos.y + R + 34), n["name"], 13, UI.TEXT if unlocked else UI.TEXT_DIM,
		HORIZONTAL_ALIGNMENT_CENTER, 160)


func _pips(pos: Vector2, lv: int, maxl: int, r: float) -> void:
	var pip_w := 8.0
	var total_w := maxl * (pip_w + 3) - 3
	var x0 := pos.x - total_w / 2.0
	for i in maxl:
		var pr := Rect2(Vector2(x0 + i * (pip_w + 3), pos.y + r + 8).round(), Vector2(pip_w, 8))
		draw_rect(pr.grow(2), UI.OUTLINE)
		draw_rect(pr, UI.ACCENT if i < lv else Color("#3a2a20"))


## Keystone path: a big diamond. Once one path of the group is chosen, the other one is sealed.
func _keystone(n: Dictionary) -> void:
	var key: String = n["key"]
	var pos := node_pos(n)
	var lv := GS.talent_level(key)
	var unlocked := GS.talent_unlocked(key)
	var sealed := GS.talent_rival(key) != ""
	var pop: float = pops.get(key, 0.0)
	var r := KR * (1.0 + 0.3 * sin(clampf(pop / 0.35, 0.0, 1.0) * PI))
	var col := UI.ACCENT if lv > 0 else (Color("#b04a3a") if unlocked else Color("#4a3a40"))
	if lv > 0:
		# Chosen path: slow golden aura.
		for i in 3:
			var rr := r + 10 + i * 6 + 3.0 * sin(time * 2.0 + i)
			_diamond(pos, rr, Color(1.0, 0.8, 0.3, 0.12))
	elif unlocked and GS.souls >= GS.talent_cost(key):
		_diamond(pos, r + 9 + 2.0 * sin(time * 4.0), Color(0.9, 0.35, 0.25, 0.25))
	if key == hovered:
		_diamond(pos, r + 14, Color(1, 0.9, 0.4, 0.18))
	if key == selected:
		_diamond(pos, r + 10, UI.ACCENT)
	_diamond(pos, r + 5, UI.OUTLINE)
	_diamond(pos, r, col)
	_diamond(pos, r - 7, Color("#1a1018"))
	var icon := Art.tex(n["icon"])
	var sc := (r * 1.2) / maxf(1.0, maxf(icon.get_width(), icon.get_height()))
	Art.draw(self, icon, pos, sc, Color(0.35, 0.35, 0.35) if sealed or not unlocked else Color.WHITE)
	if sealed:
		draw_line(pos + Vector2(-r * 0.6, -r * 0.6), pos + Vector2(r * 0.6, r * 0.6), UI.BAD, 5.0)
		draw_line(pos + Vector2(r * 0.6, -r * 0.6), pos + Vector2(-r * 0.6, r * 0.6), UI.BAD, 5.0)
	elif not unlocked:
		Art.draw(self, Art.icon("lock"), pos + Vector2(22, 22), 2.0)
	var tag := "VOIE CHOISIE" if lv > 0 else ("SCELLÉE" if sealed else "VOIE  (1 sur 2)")
	UI.draw_text(self, Vector2(pos.x - 70, pos.y - r - 12), tag, 11, UI.ACCENT if lv > 0 else UI.TEXT_DIM,
		HORIZONTAL_ALIGNMENT_CENTER, 140)
	UI.draw_text(self, Vector2(pos.x - 80, pos.y + r + 18), n["name"], 13, UI.ACCENT if lv > 0 else UI.TEXT,
		HORIZONTAL_ALIGNMENT_CENTER, 160)


func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


## Small floating card next to the hovered medallion.
func _hover_card(n: Dictionary) -> void:
	var key: String = n["key"]
	var lv := GS.talent_level(key)
	var maxl: int = n["max"]
	var lines: Array = []
	lines.append([n["name"] + "   %d/%d" % [lv, maxl], 15, UI.ACCENT])
	if lv > 0:
		lines.append(["Actuel : " + _effect(key, lv), 13, UI.GOOD])
	if lv < maxl:
		lines.append(["Prochain : " + _effect(key, lv + 1), 13, UI.TEXT])
	var reason := GS.talent_lock_reason(key)
	if reason != "":
		lines.append([reason, 12, UI.BAD])
	elif lv < maxl:
		var cost := GS.talent_cost(key)
		lines.append(["%d âmes  -  double-clic pour acheter" % cost, 12, UI.GOOD if GS.souls >= cost else UI.BAD])
	else:
		lines.append(["Maximum atteint", 12, UI.ACCENT])
	var w := 270.0
	var h := 14.0 + lines.size() * 20.0
	var pos := node_pos(n)
	var at := pos + Vector2(_radius(n) + 18, -h / 2.0)
	if at.x + w > TREE_W:
		at.x = pos.x - _radius(n) - 18 - w
	at.y = clampf(at.y, 4, TREE_H - h - 4)
	var rect := Rect2(at, Vector2(w, h))
	draw_rect(rect.grow(3), UI.OUTLINE)
	draw_rect(rect, Color("#1c1824", 0.96))
	draw_rect(Rect2(rect.position, Vector2(w, 3)), UI.ACCENT)
	var y := at.y + 20
	for l in lines:
		UI.draw_text(self, Vector2(at.x + 10, y), l[0], l[1], l[2], HORIZONTAL_ALIGNMENT_LEFT, w - 20)
		y += 20


func _draw_fx() -> void:
	for r in rings:
		if r["t"] < 0.0:
			continue
		var k: float = r["t"] / 0.7
		draw_arc(r["pos"], 30.0 + 90.0 * k, 0, TAU, 40, Color(r["col"], 1.0 - k), 6.0 * (1.0 - k) + 1.0)
	for o in orbs:
		var k2: float = clampf((o["t"] - o["delay"]) / 0.45, 0.0, 1.0)
		if o["t"] < o["delay"]:
			continue
		var mid: Vector2 = (o["from"] + o["to"]) / 2.0 + Vector2(0, -120)
		var p: Vector2 = (o["from"] as Vector2).lerp(mid, k2).lerp(mid.lerp(o["to"], k2), k2)
		draw_circle(p, 7.0, Color("#a68cff", 0.4))
		draw_circle(p, 4.0, Color("#e8e0ff"))
	for s in sparks:
		var a: float = 1.0 - s["t"] / s["life"]
		draw_rect(Rect2((s["pos"] as Vector2).snapped(Vector2(2, 2)), Vector2(s["size"], s["size"])), Color(s["col"], a))
	for f in floats:
		var a2: float = 1.0 - f["t"] / 1.2
		UI.draw_text(self, f["pos"] + Vector2(-100, -f["t"] * 40.0), f["text"], 18, Color(f["col"], a2),
			HORIZONTAL_ALIGNMENT_CENTER, 200)


func _burst(at: Vector2, col: Color, n: int, spd: float) -> void:
	for i in n:
		var a := randf() * TAU
		sparks.append({"pos": at, "vel": Vector2(cos(a), sin(a)) * randf_range(spd * 0.4, spd) + Vector2(0, -80),
			"t": 0.0, "life": randf_range(0.4, 0.8), "col": col, "size": float([4, 4, 6][i % 3])})


# --- Info panel -------------------------------------------------------------------------------
func _effect(key: String, lv: int) -> String:
	match key:
		"porte":
			return "+%d PV de porte" % (Data.GATE_HP_PER_LEVEL * lv)
		"or":
			return "+%d %% pièces" % (10 * lv)
		"ames":
			return "+%d %% âmes" % (10 * lv)
		"perle_luck":
			return "%d %% de chance de perle" % (4 + 2 * lv)
		"prod_mine", "prod_scierie":
			return "+%d tirage(s) par tour" % lv
		"forge_eco":
			return "-%d %% de ressources" % (8 * lv)
		"taverne_eco":
			return "-%d %% sur les tirages" % (10 * lv)
		"ouvriers":
			return "+%d place(s) d'ouvrier par bâtiment" % lv
		"diplomatie":
			return "tribut -%d %%" % (6 * lv)
		"slots_mur":
			return "%d / 9 cases sur la muraille" % mini(9, Data.START_SLOTS["wall"].size() + lv)
		"slots_champ":
			return "%d / 9 cases sur le terrain" % mini(9, Data.START_SLOTS["field"].size() + lv)
		"volee":
			return "Volée de %d flèches" % (4 + lv)
		"surcharge":
			return "spéciaux %d %% plus rapides" % (12 * lv)
		"riposte":
			return "renvoie %d %% des dégâts" % (20 * lv)
		"dernier":
			return "%d sauvetage(s) par combat" % lv
		"epines":
			return "%d dégâts par coup sur la porte" % (6 * lv)
		"veterans":
			return "+%d %% d'expérience" % (30 * lv)
		"affinite":
			return "élément favorable x%.1f" % (Data.ELEMENT_STRONG + 0.1 * lv)
		"precision":
			return "+%d %% de critique" % (4 * lv)
		"ceinturon":
			return "%d objets par unité" % (Data.BASE_ITEM_SLOTS + lv)
		"voie_rage":
			return "+25 % dégâts, +15 % vitesse, -15 % PV"
		"voie_bastion":
			return "porte +2 PV/s, structures +50 %"
		"voie_marchand":
			return "+25 % pièces, gacha -15 %"
		"voie_ames":
			return "+35 % âmes, +2 perles par boss"
	if key.begins_with("for_"):
		return "+%d %% dégâts et PV" % (10 * lv)
	return "niveau %d" % lv


func _build_info() -> void:
	if info:
		info.queue_free()
	info = UI.panel(UI.PANEL, Color.TRANSPARENT, 16)
	info.position = Vector2(TREE_W + 12, 0)
	info.custom_minimum_size = Vector2(1248 - TREE_W - 12, TREE_H)
	add_child(info)
	var v := UI.vbox(8)
	info.add_child(v)
	v.add_child(UI.icon_label(Art.icon("soul"), "%d âmes" % GS.souls, 22, Color("#c8b8ff"), 40))
	var n := Data.talent_node(selected)
	var key: String = n["key"]
	var lv := GS.talent_level(key)
	var maxl: int = n["max"]
	var head := UI.hbox(10)
	head.add_child(UI.slot(Art.tex(n["icon"]), "", "", 56))
	var hv := UI.vbox(0)
	hv.add_child(UI.label(n["name"], 20, UI.ACCENT))
	hv.add_child(UI.label(("Voie  -  " if n.has("group") else "") + "Niveau %d / %d" % [lv, maxl], 15))
	head.add_child(hv)
	v.add_child(head)
	var d := UI.label(n["desc"], 14)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 290
	v.add_child(d)
	v.add_child(UI.bar(lv, maxl, UI.ACCENT, 290, 14))
	var eff := UI.vbox(2)
	eff.add_child(UI.label("Actuel : " + (_effect(key, lv) if lv > 0 else "rien"), 15, UI.GOOD))
	if lv < maxl:
		eff.add_child(UI.label("Prochain : " + _effect(key, lv + 1), 15, UI.TEXT))
	v.add_child(eff)
	var reason := GS.talent_lock_reason(key)
	if reason != "":
		var rl := UI.icon_label(Art.icon("lock"), reason, 14, UI.BAD, 22)
		v.add_child(rl)
	elif lv >= maxl:
		v.add_child(UI.icon_label(Art.icon("check"), "Branche au maximum !", 16, UI.GOOD, 22))
	else:
		var cost := GS.talent_cost(key)
		v.add_child(UI.icon_label(Art.icon("soul"), "Coût : %d âmes" % cost, 16, UI.GOOD if GS.souls >= cost else UI.BAD, 26))
		var b := UI.button("Améliorer", _buy, UI.ACCENT, 18, GS.souls >= cost)
		b.custom_minimum_size = Vector2(290, 46)
		v.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	# Respec: try other builds for a few coins.
	var spent := GS.tree_spent(nodes)
	v.add_child(UI.label("Âmes investies dans cet arbre : %d" % spent, 13, UI.TEXT_DIM))
	if spent > 0:
		var txt := "Confirmer ? (-%d pièces)" % GS.respec_cost() if confirm_reset else "Réinitialiser l'arbre (%d pièces)" % GS.respec_cost()
		var rb := UI.button(txt, _reset, UI.BAD if confirm_reset else UI.PANEL_LIGHT, 14, GS.coins >= GS.respec_cost())
		rb.custom_minimum_size = Vector2(290, 36)
		rb.tooltip_text = "Rend toutes les âmes investies dans cet arbre pour essayer d'autres choix."
		v.add_child(rb)
	v.add_child(UI.label("Survol : aperçu  |  Double-clic : acheter\nLosange : VOIE, une seule des deux", 12, UI.TEXT_DIM))


func _buy() -> void:
	var n := Data.talent_node(selected)
	var before_souls := GS.souls
	if GS.buy_talent(selected, n["max"]):
		var pos := node_pos(n)
		var lv := GS.talent_level(selected)
		var maxed: bool = lv >= n["max"]
		pops[selected] = 0.35
		glows[selected] = 0.9
		for i in mini(10, 3 + (before_souls - GS.souls) / 5):
			orbs.append({"from": Vector2(TREE_W + 60, 24), "to": pos, "t": 0.0, "delay": i * 0.04})
		_burst(pos, Color("#f4d35e"), 18, 220.0)
		_burst(pos, Color("#6ad04a"), 10, 150.0)
		rings.append({"pos": pos, "t": 0.0, "col": UI.ACCENT if maxed else Color("#6ad04a")})
		if n.has("group"):
			floats.append({"pos": pos + Vector2(0, -60), "text": "VOIE CHOISIE !", "t": 0.0, "col": UI.ACCENT})
			rings.append({"pos": pos, "t": -0.15, "col": Color("#ff8040")})
			_burst(pos, Color("#ff8040"), 24, 260.0)
			Sfx.play("rare")
		elif maxed:
			floats.append({"pos": pos + Vector2(0, -50), "text": "MAX !", "t": 0.0, "col": UI.ACCENT})
			_burst(pos, Color.WHITE, 16, 260.0)
			Sfx.play("rare", -4.0)
		else:
			floats.append({"pos": pos + Vector2(0, -50), "text": "Niveau %d" % lv, "t": 0.0, "col": Color("#c8ffb0")})
		Sfx.play("talent")
	else:
		Sfx.play("error")
		pops[selected] = 0.12


func _reset() -> void:
	if not confirm_reset:
		confirm_reset = true
		Sfx.play("click")
		_build_info()
		return
	confirm_reset = false
	if GS.respec(nodes):
		Sfx.play("remove")
		for n in nodes:
			_burst(node_pos(n), Color("#a68cff"), 4, 120.0)
	else:
		Sfx.play("error")
