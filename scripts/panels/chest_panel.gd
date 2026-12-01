extends Control
## INVENTAIRE: one compact grid of icons with filters. Hover any slot for a card with everything
## about it (stats, who uses it, where it comes from, what it is for).

const FILTERS := [["all", "Tout", "icons/chest"], ["res", "Ressources", "res/pierre"], ["equip", "Équipement", "items/epee_2"],
	["structure", "Structures", "structures/tour_1"], ["unique", "Objets", "items/pioche_2"]]
const STAT_INFO := {"atk": ["stat_atk", "ATK", "dégâts de chaque coup"], "spd": ["stat_spd", "SPD", "vitesse et coups critiques"],
	"mag": ["stat_mag", "MAG", "recharge du spécial (et dégâts des mages)"]}
const RES_SOURCE := {"pierre": "MINE niv. 1", "fer": "MINE niv. 2", "diamant": "MINE niv. 3",
	"chene": "SCIERIE niv. 1", "bouleau": "SCIERIE niv. 2", "multicolore": "SCIERIE niv. 3"}

static var filter := "all"   # remembered between openings
static var only_free := false
static var sort_by := "tier"  # tier | type
var body: VBoxContainer
var grid: GridContainer
var card: PanelContainer
var hovered := {}


func _ready() -> void:
	custom_minimum_size = Vector2(940, 470)
	body = UI.vbox(10)
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(body)
	# The hover card lives outside the layout so it never stretches the window.
	card = UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 12)
	card.top_level = true
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	card.z_index = 10
	add_child(card)
	_build()


func _build() -> void:
	for c in body.get_children():
		c.queue_free()
	var top := UI.hbox(12)
	top.add_child(UI.tabs(FILTERS, filter, _set_filter, 15, 36))
	var free := GS.free_items().size()
	var fb := UI.button("Libres seulement" if only_free else "Tous les objets", _toggle_free, UI.GOOD if only_free else UI.PANEL_LIGHT, 13)
	fb.tooltip_text = "N'afficher que l'équipement que personne ne porte"
	top.add_child(fb)
	var sb := UI.button("Trier : " + ("rareté" if sort_by == "tier" else "type"), _toggle_sort, UI.PANEL_LIGHT, 13)
	top.add_child(sb)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	body.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(940, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 12
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	var entries := _entries()
	for e in entries:
		grid.add_child(_slot(e))
	if entries.is_empty():
		var l := UI.label("Rien ici pour l'instant. La FORGE fabrique équipements, structures et outils.", 15, UI.TEXT_DIM)
		grid.add_child(l)
	body.add_child(UI.label("%d objet(s), dont %d libre(s)  -  %d structure(s)  -  survole un objet pour voir ses détails." % [
		GS.items.size(), free, GS.structures.size()], 12, UI.TEXT_DIM))


func _toggle_free() -> void:
	only_free = not only_free
	_set_filter(filter)


func _toggle_sort() -> void:
	sort_by = "type" if sort_by == "tier" else "tier"
	_set_filter(filter)


func _set_filter(f: String) -> void:
	filter = f
	hovered = {}
	if card:
		card.visible = false
	_build()


## Every inventory line: {kind, tex, badge, ref}.
func _entries() -> Array:
	var out: Array = []
	if filter in ["all", "res"]:
		for r in Data.RES_NAMES:
			out.append({"kind": "res", "key": r, "tex": Art.resource(r), "badge": str(GS.res[r])})
	if filter in ["all", "equip"]:
		var eq: Array = GS.items.filter(func(it): return it["kind"] == "equip" and (not only_free or GS.item_owner(it["id"]).is_empty()))
		if sort_by == "tier":
			eq.sort_custom(func(a, b): return a.get("tier", 1) > b.get("tier", 1))
		else:
			eq.sort_custom(func(a, b): return a["key"] < b["key"] if a["key"] != b["key"] else a.get("tier", 1) > b.get("tier", 1))
		for it in eq:
			var main_stat := ""
			for k in it["stats"]:
				main_stat = "+%d" % it["stats"][k]
				break
			out.append({"kind": "equip", "ref": it, "tex": Art.item(it), "badge": main_stat})
	if filter in ["all", "structure"]:
		for st in GS.structures:
			out.append({"kind": "structure", "ref": st, "tex": Art.structure(st["type"], st["tier"]), "badge": ""})
	if filter in ["all", "unique"]:
		for it in GS.items:
			if it["kind"] == "unique":
				out.append({"kind": "unique", "ref": it, "tex": Art.item(it), "badge": ""})
	return out


func _slot(e: Dictionary) -> Control:
	var s := UI.slot(e["tex"], e["badge"], "", 64)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.mouse_default_cursor_shape = Control.CURSOR_HELP
	# Small marks: who wears it / placed at the gate.
	if e["kind"] == "equip":
		var owner := GS.item_owner(e["ref"]["id"])
		if not owner.is_empty():
			var mark := Art.rect(Art.unit_of(owner), 24)
			mark.position = Vector2(2, 2)
			UI.overlay_layer(s).add_child(mark)
		else:
			s.modulate = Color(1, 1, 1, 1)
		var tier: int = e["ref"].get("tier", 1)
		var sb := UI.box(Color("#1c1824"), 0, [Color("#a8743f"), Color("#9a9690"), Color("#7fb0d0")][clampi(tier - 1, 0, 2)], 4)
		sb.set_border_width_all(3)
		s.add_theme_stylebox_override("panel", sb)
	elif e["kind"] == "structure" and GS.is_placed("structure", e["ref"]["id"]):
		var ok := Art.rect(Art.icon("check"), 18)
		ok.position = Vector2(4, 4)
		UI.overlay_layer(s).add_child(ok)
	s.mouse_entered.connect(_hover.bind(e, s))
	s.mouse_exited.connect(_unhover.bind(e))
	return s


func _hover(e: Dictionary, slot: Control) -> void:
	hovered = e
	Sfx.play("hover", -12.0)
	UI.clear(card)
	var v := UI.vbox(4)
	card.add_child(v)
	var head := UI.hbox(10)
	head.add_child(UI.slot(e["tex"], "", "", 56))
	var hv := UI.vbox(0)
	head.add_child(hv)
	v.add_child(head)
	match e["kind"]:
		"res":
			var r: String = e["key"]
			hv.add_child(UI.label(Data.RES_NAMES[r], 18, Data.RES_COLORS[r].lightened(0.2)))
			hv.add_child(UI.label("Ressource  -  %d en stock" % GS.res[r], 13, UI.TEXT))
			v.add_child(UI.label("Produite par : " + RES_SOURCE[r], 13, UI.TEXT))
			var tier := (Data.MINE_TIERS.find(r) if r in Data.MINE_TIERS else Data.SAW_TIERS.find(r)) + 1
			v.add_child(UI.label("Sert à fabriquer les objets de rareté %d (%s) à la FORGE." % [tier, Data.TIER_NAMES[tier - 1]], 12, UI.TEXT_DIM))
			v.add_child(UI.label("Production estimée : +%.1f par tour" % GS.expected_production().get(r, 0.0), 12, UI.GOOD))
		"equip":
			var it: Dictionary = e["ref"]
			var tier2: int = it.get("tier", 1)
			hv.add_child(UI.label(it["name"], 18, [Color("#e0b080"), Color("#d8d4cc"), Color("#a8d8ff")][clampi(tier2 - 1, 0, 2)]))
			hv.add_child(UI.label("Équipement  -  rareté %d (%s)" % [tier2, Data.TIER_NAMES[tier2 - 1]], 13, UI.TEXT))
			for k in it["stats"]:
				var si: Array = STAT_INFO[k]
				v.add_child(UI.icon_label(Art.icon(si[0]), "+%d %s  : %s" % [it["stats"][k], si[1], si[2]], 14, UI.ACCENT, 20))
			var owner := GS.item_owner(it["id"])
			if owner.is_empty():
				v.add_child(UI.label("Libre : équipe-le à la PORTE (onglet Inventaire, glisse-le sur une unité).", 12, UI.GOOD))
			else:
				v.add_child(UI.icon_label(Art.unit_of(owner), "Équipé par %s niv.%d" % [GS.unit_name(owner), GS.unit_level(owner)], 13, UI.TEXT, 22))
		"structure":
			var st: Dictionary = e["ref"]
			var d: Dictionary = Data.STRUCTURES[st["type"]]
			hv.add_child(UI.label(GS.structure_name(st), 18, UI.ACCENT))
			hv.add_child(UI.label("Structure de défense", 13, UI.TEXT))
			v.add_child(UI.label(d["desc"], 13, UI.TEXT))
			var val := GS.structure_value(st)
			var what := "%d PV" % val if d.has("hp") else ("%d dégâts par tir" % val if d.has("atk") else "soigne %d PV/s" % val)
			v.add_child(UI.label(what, 14, UI.ACCENT))
			var zone := "sur la muraille" if d["zone"] == "wall" else ("sur le terrain" if d["zone"] == "field" else "muraille ou terrain")
			v.add_child(UI.label("Se place " + zone + ".", 12, UI.TEXT_DIM))
			v.add_child(UI.label("Placée en défense" if GS.is_placed("structure", st["id"]) else "En réserve", 12,
				UI.GOOD if GS.is_placed("structure", st["id"]) else UI.TEXT_DIM))
		"unique":
			var it2: Dictionary = e["ref"]
			hv.add_child(UI.label(it2["name"], 18, UI.ACCENT))
			hv.add_child(UI.label("Objet unique", 13, UI.TEXT))
			v.add_child(UI.label("Requis pour " + Data.UNIQUE_ITEMS[it2["key"]]["for"] + ".", 13, UI.TEXT))
			v.add_child(UI.label("Il est consommé lors de l'amélioration.", 12, UI.TEXT_DIM))
	# Long lines wrap at a fixed width; short icon lines stay on one line.
	for l in v.get_children():
		if l is Label:
			(l as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(l as Label).custom_minimum_size.x = 300
	card.custom_minimum_size = Vector2(324, 0)
	card.visible = true
	card.reset_size()
	_place_card()


func _unhover(e: Dictionary) -> void:
	if hovered == e:
		hovered = {}
		card.visible = false


func _process(_delta: float) -> void:
	if card and card.visible:
		_place_card()


## Keeps the card next to the mouse, inside the window.
func _place_card() -> void:
	var m := get_global_mouse_position()
	var size := card.size
	var at := m + Vector2(18, 18)
	var vp := get_viewport_rect().size
	if at.x + size.x > vp.x - 8:
		at.x = m.x - size.x - 18
	if at.y + size.y > vp.y - 8:
		at.y = vp.y - size.y - 8
	card.global_position = at
