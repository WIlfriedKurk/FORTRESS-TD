extends Control
## CITOYENS: every unit as a portrait in a grid, sorted and filtered (type, element, status).
## Hover a portrait to see its card; click it to keep it on the card and rename it.

const JOBS := {"": "Disponible", "mine": "À la MINE", "scierie": "À la SCIERIE", "forge": "À la FORGE",
	"expedition": "En expédition", "tour": "Repos (tour)"}
const STATUS := [["all", "Tous", ""], ["free", "Libres", "icons/check"], ["defense", "En défense", "structures/tour_1"],
	["work", "Au travail", "res/pierre"], ["rest", "Au repos", "icons/hourglass"]]
const ELEMS := [["all", "Tous", ""], ["feu", "Feu", "icons/elem_feu"], ["vent", "Vent", "icons/elem_vent"], ["bois", "Bois", "icons/elem_bois"]]
const SORTS := [["level", "Niveau"], ["power", "Puissance"], ["stars", "Étoiles"], ["type", "Type"], ["name", "Nom"]]

static var view := "units"     # units | teams
static var team_idx := 0
static var f_type := "all"
static var f_elem := "all"
static var f_status := "all"
static var sort_by := "level"

var grid: GridContainer
var detail: VBoxContainer
var count_label: Label
var selected := -1
var hovered := -1
var name_edit: LineEdit


func _ready() -> void:
	custom_minimum_size = Vector2(1000, 540)
	var root := UI.vbox(8)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UI.tabs([["units", "Citoyens", "units/paysan"], ["teams", "Équipes (%d)" % GS.teams.size(), "icons/star"]],
		view, _set_view, 16, 34))
	if view == "teams":
		_build_teams(root)
		return
	# Filters.
	var types := [["all", "Tous", ""]]
	for t in Data.UNIT_TYPES:
		types.append([t, Data.UNIT_TYPES[t]["name"], "units/" + t])
	root.add_child(UI.tabs(types, f_type, _set_type, 14, 32))
	var row2 := UI.hbox(10)
	row2.add_child(UI.tabs(ELEMS, f_elem, _set_elem, 13, 30))
	row2.add_child(UI.tabs(STATUS, f_status, _set_status, 13, 30))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(sp)
	var sb := UI.button("Trier : " + _sort_name(), _next_sort, UI.PANEL_LIGHT, 14)
	sb.tooltip_text = "Change l'ordre : niveau, puissance, étoiles, type ou nom"
	row2.add_child(sb)
	root.add_child(row2)
	var body := UI.hbox(12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var left := UI.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	count_label = UI.label("", 13, UI.TEXT_DIM)
	left.add_child(count_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 370)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	var card := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 12)
	card.custom_minimum_size = Vector2(330, 0)
	body.add_child(card)
	detail = UI.vbox(6)
	card.add_child(detail)
	_fill()


func _sort_name() -> String:
	for s in SORTS:
		if s[0] == sort_by:
			return s[1]
	return ""


func _status_of(u: Dictionary) -> String:
	if u["job"] == "":
		return "defense" if GS.is_placed("unit", u["id"]) else "free"
	if u["job"] in ["tour", "expedition"]:
		return "rest"
	return "work"


func _list() -> Array:
	var out: Array = GS.units.filter(func(u):
		return (f_type == "all" or u["type"] == f_type) and (f_elem == "all" or u["element"] == f_elem) \
			and (f_status == "all" or _status_of(u) == f_status))
	var order: Array = Data.UNIT_TYPES.keys()
	out.sort_custom(func(a, b):
		match sort_by:
			"power":
				return GS.unit_power(a) > GS.unit_power(b)
			"stars":
				if GS.unit_stars(a) != GS.unit_stars(b):
					return GS.unit_stars(a) > GS.unit_stars(b)
			"type":
				if a["type"] != b["type"]:
					return order.find(a["type"]) > order.find(b["type"])
			"name":
				return GS.unit_name(a).naturalnocasecmp_to(GS.unit_name(b)) < 0
		if GS.unit_level(a) != GS.unit_level(b):
			return GS.unit_level(a) > GS.unit_level(b)
		return GS.unit_power(a) > GS.unit_power(b))
	return out


func _fill() -> void:
	UI.clear(grid)
	var list := _list()
	count_label.text = "%d citoyen(s) affiché(s) sur %d  -  survole pour les détails, clique pour garder la fiche et le renommer" % [
		list.size(), GS.units.size()]
	for u in list:
		grid.add_child(_portrait(u))
	if list.is_empty():
		grid.add_child(UI.label("Aucun citoyen avec ces filtres.", 14, UI.TEXT_DIM))
	if selected < 0 and not list.is_empty():
		selected = list[0]["id"]
	_show(selected)


func _portrait(u: Dictionary, on_click: Callable = Callable()) -> Control:
	var cb: Callable = on_click if on_click.is_valid() else _select.bind(u["id"])
	var b := UI.card_button(Art.unit_of(u), "", cb, u["id"] == selected and not on_click.is_valid(), true, Vector2(70, 70), 54)
	var layer := UI.overlay_layer(b)
	var el := Art.rect(Art.element(u["element"]), 16)
	el.position = Vector2(50, 4)
	layer.add_child(el)
	var st := UI.stars(GS.unit_stars(u), 12)
	st.position = Vector2(4, 4)
	layer.add_child(st)
	var lv := UI.label(str(GS.unit_level(u)), 14, UI.ACCENT)
	lv.position = Vector2(54, 48)
	layer.add_child(lv)
	var status := _status_of(u)
	if status != "free":
		var ic: String = {"defense": "structures/tour_1", "work": "town/" + (u["job"] if u["job"] in ["mine", "scierie", "forge"] else "mine"),
			"rest": "icons/hourglass"}[status]
		var s := Art.rect(Art.tex(ic), 18)
		s.position = Vector2(4, 48)
		layer.add_child(s)
	b.mouse_entered.connect(_hover.bind(u["id"]))
	b.mouse_exited.connect(_unhover.bind(u["id"]))
	return b


func _hover(id: int) -> void:
	hovered = id
	_show(id)


func _unhover(id: int) -> void:
	if hovered == id:
		hovered = -1
		_show(selected)


func _select(id: int) -> void:
	selected = id
	hovered = -1
	_fill()


## The unit card: name, type, level, stars, element, job, stats, items, special, rename.
func _show(id: int) -> void:
	if detail == null or not is_instance_valid(detail):
		return
	UI.clear(detail)
	var u := GS.get_unit(id)
	if u.is_empty():
		detail.add_child(UI.label("Aucun citoyen sélectionné.", 14, UI.TEXT_DIM))
		return
	var t: Dictionary = Data.UNIT_TYPES[u["type"]]
	var head := UI.hbox(10)
	head.add_child(UI.slot(Art.unit_of(u), "", "", 64))
	var hv := UI.vbox(0)
	hv.add_child(UI.label(GS.unit_name(u), 20, UI.ACCENT))
	var sub := UI.hbox(6)
	var has_name: bool = u.get("name", "") != ""
	sub.add_child(UI.label(("%s  niv. %d" % [t["name"], GS.unit_level(u)]) if has_name else "niveau %d" % GS.unit_level(u), 14, UI.TEXT))
	sub.add_child(UI.stars(GS.unit_stars(u), 13))
	hv.add_child(sub)
	var el: Dictionary = Data.ELEMENTS[u["element"]]
	var beats: String = Data.ELEMENTS[Data.ELEMENT_BEATS[u["element"]]]["name"]
	hv.add_child(UI.icon_label(Art.element(u["element"]), "%s  (fort contre %s)" % [el["name"], beats], 13, el["color"].lightened(0.25), 16))
	head.add_child(hv)
	detail.add_child(head)
	var job: String = JOBS.get(u["job"], u["job"])
	if u["job"] == "" and GS.is_placed("unit", u["id"]):
		job = "En défense à la porte"
	if u["job"] == "tour":
		job = "Au repos après la tour : de retour au tour %d" % (GS.turn + u.get("rest", 1))
	detail.add_child(UI.label(job, 14, UI.GOOD if u["job"] == "" else UI.TEXT_DIM))
	if GS.unit_level(u) < Data.UNIT_MAX_LEVEL:
		var xb := UI.bar(u.get("xp", 0), Data.xp_to_next(GS.unit_level(u)), Color("#a68cff"), 300, 8)
		xb.tooltip_text = "Expérience : %d / %d" % [u.get("xp", 0), Data.xp_to_next(GS.unit_level(u))]
		detail.add_child(xb)
	else:
		detail.add_child(UI.label("Niveau maximum", 12, UI.ACCENT))
	var s := GS.unit_stats(u)
	detail.add_child(UI.stat_row(s, 15, 20))
	detail.add_child(UI.label(("Attaque spéciale : " + t["special"]) if t["special"] != "" else "Pas d'attaque spéciale", 13, UI.TEXT_DIM))
	detail.add_child(UI.label("Se place : %s" % ("muraille ou terrain" if t["ranged"] else "terrain (corps à corps)"), 13, UI.TEXT_DIM))
	var items := UI.hbox(4)
	items.add_child(UI.label("Objets :", 13, UI.TEXT_DIM))
	for i in GS.item_slots():
		if i < u["items"].size():
			var it := GS.get_item(u["items"][i])
			items.add_child(UI.slot(Art.item(it), "", "%s %s" % [it.get("name", "?"), UI.stats_text(it.get("stats", {}))], 26))
		else:
			items.add_child(UI.slot(null, "", "Emplacement vide (équipe à la PORTE)", 26))
	detail.add_child(items)
	if id == selected:
		detail.add_child(UI.divider())
		var rn := UI.hbox(6)
		name_edit = LineEdit.new()
		name_edit.placeholder_text = "Nouveau nom"
		name_edit.text = u.get("name", "")
		name_edit.max_length = 16
		name_edit.custom_minimum_size = Vector2(190, 34)
		name_edit.add_theme_font_override("font", UI.font())
		name_edit.add_theme_font_size_override("font_size", 15)
		name_edit.text_submitted.connect(func(_t): _rename())
		rn.add_child(name_edit)
		rn.add_child(UI.button("Renommer", _rename, UI.ACCENT, 14))
		detail.add_child(rn)
		detail.add_child(UI.label("Laisse vide pour reprendre le nom du type.", 11, UI.TEXT_DIM))


func _rename() -> void:
	var u := GS.get_unit(selected)
	if u.is_empty() or name_edit == null:
		return
	GS.rename_unit(u, name_edit.text)
	Sfx.play("click")
	_fill()


func _set_type(t: String) -> void:
	f_type = t
	_rebuild()


func _set_elem(e: String) -> void:
	f_elem = e
	_rebuild()


func _set_status(s: String) -> void:
	f_status = s
	_rebuild()


func _next_sort() -> void:
	var keys: Array = SORTS.map(func(x): return x[0])
	sort_by = keys[(keys.find(sort_by) + 1) % keys.size()]
	_rebuild()


func _set_view(v: String) -> void:
	view = v
	_rebuild()


# --- Teams ---------------------------------------------------------------------------------------
## Saved teams: build them here, place them in one click at the PORTE or in the TOUR.
func _build_teams(root: VBoxContainer) -> void:
	var body := UI.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var left := UI.vbox(6)
	left.custom_minimum_size.x = 260
	body.add_child(left)
	left.add_child(UI.label("Tes équipes", 15, UI.ACCENT))
	team_idx = clampi(team_idx, 0, maxi(0, GS.teams.size() - 1))
	for i in GS.teams.size():
		var t: Dictionary = GS.teams[i]
		var r: Array = GS.team_ready(t)
		var b := UI.button("%s   %d/%d prêts" % [t["name"], r[0], r[1]], _pick_team.bind(i), UI.ACCENT if i == team_idx else UI.PANEL_LIGHT, 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = "%d membre(s) disponible(s) sur %d" % [r[0], r[1]]
		left.add_child(b)
	var nb := UI.button("+ Nouvelle équipe", _new_team, UI.GOOD, 14, GS.teams.size() < GS.MAX_TEAMS)
	left.add_child(nb)
	var tip := UI.label("À la PORTE ou dans la TOUR, le bouton « Équipes » place une équipe d'un clic. Tu peux aussi y enregistrer la formation en place.", 12, UI.TEXT_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 250
	left.add_child(tip)
	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	if GS.teams.is_empty():
		right.add_child(UI.label("Aucune équipe pour l'instant : crée-en une à gauche.", 15, UI.TEXT_DIM))
		return
	var team: Dictionary = GS.teams[team_idx]
	var head := UI.hbox(8)
	name_edit = LineEdit.new()
	name_edit.text = team["name"]
	name_edit.max_length = 20
	name_edit.custom_minimum_size = Vector2(220, 34)
	name_edit.add_theme_font_override("font", UI.font())
	name_edit.add_theme_font_size_override("font_size", 15)
	name_edit.text_submitted.connect(func(_t): _rename_team())
	head.add_child(name_edit)
	head.add_child(UI.button("Renommer", _rename_team, UI.ACCENT, 14))
	head.add_child(UI.button("Supprimer", _delete_team, UI.BAD, 14))
	right.add_child(head)
	# Members and their availability.
	var r2: Array = GS.team_ready(team)
	right.add_child(UI.label("Membres : %d   -   prêts à combattre maintenant : %d" % [r2[1], r2[0]], 14, UI.GOOD if r2[0] == r2[1] else UI.TEXT))
	var legend := UI.hbox(14)
	legend.add_child(UI.icon_label(Art.icon("check"), "disponible", 12, UI.GOOD, 16))
	legend.add_child(UI.icon_label(Art.tex("town/mine"), "au travail", 12, UI.TEXT_DIM, 16))
	legend.add_child(UI.icon_label(Art.icon("hourglass"), "au repos (tour)", 12, UI.TEXT_DIM, 16))
	right.add_child(legend)
	right.add_child(UI.label("Clique un citoyen pour l'ajouter à l'équipe ou l'en retirer (bordure dorée = dans l'équipe) :", 13, UI.TEXT_DIM))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var g := GridContainer.new()
	g.columns = 9
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	scroll.add_child(g)
	var list: Array = GS.units.duplicate()
	list.sort_custom(func(a, b):
		var ia: bool = a["id"] in team["ids"]
		var ib: bool = b["id"] in team["ids"]
		if ia != ib:
			return ia
		return GS.unit_power(a) > GS.unit_power(b))
	for u in list:
		var p := _portrait(u, _toggle_member.bind(u["id"]))
		var inside: bool = u["id"] in team["ids"]
		if inside:
			var sb := UI.box(Color("#3a2a10"), 0, UI.ACCENT, 4)
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(7)
			p.add_theme_stylebox_override("normal", sb)
		elif u["job"] != "":
			p.modulate = Color(0.6, 0.6, 0.65)
		p.tooltip_text = "%s niv.%d - %s" % [GS.unit_name(u), GS.unit_level(u), JOBS.get(u["job"], "") if u["job"] != "" else "disponible"]
		g.add_child(p)


func _pick_team(i: int) -> void:
	team_idx = i
	_rebuild()


func _new_team() -> void:
	if not GS.new_team().is_empty():
		team_idx = GS.teams.size() - 1
		Sfx.play("click")
	_rebuild()


func _rename_team() -> void:
	if team_idx < GS.teams.size() and name_edit:
		var n := name_edit.text.strip_edges().left(20)
		if n != "":
			GS.teams[team_idx]["name"] = n
			GS.changed.emit()
	_rebuild()


func _delete_team() -> void:
	if team_idx < GS.teams.size():
		GS.teams.remove_at(team_idx)
		team_idx = 0
		GS.changed.emit()
		Sfx.play("remove")
	_rebuild()


func _toggle_member(id: int) -> void:
	if team_idx < GS.teams.size():
		GS.toggle_team_member(GS.teams[team_idx], id)
		Sfx.play("place")
	_rebuild()


## Filters live in the tab bars: rebuild the whole panel so they show the new choice.
func _rebuild() -> void:
	selected = -1
	UI.clear(self)
	_ready()
