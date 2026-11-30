extends VBoxContainer
## EXPÉDITIONS: send spare units (no job, not at the gate) to explore for a few turns.
## Pick a destination, tick the units, see the success chance, send. Results arrive at the end of a turn.

var dest := "foret"
var picked: Array = []


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(980, 0)
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	# Running expeditions.
	if not GS.expeditions.is_empty():
		add_child(UI.header("En route", "icons/hourglass", 18))
		var run := UI.hbox(10)
		for x in GS.expeditions:
			var e := Data.expedition(x["key"])
			var p := UI.panel(UI.PANEL_DARK, Color.TRANSPARENT, 8)
			var h := UI.hbox(6)
			p.add_child(h)
			h.add_child(UI.slot(Art.tex(e["icon"]), "", "", 36))
			var v := UI.vbox(0)
			v.add_child(UI.label(e["name"], 15, UI.ACCENT))
			v.add_child(UI.label("Retour dans %d tour(s)  -  %d %% de réussite" % [x["left"], roundi(x["chance"] * 100)], 12))
			var ur := UI.hbox(2)
			for id in x["units"]:
				var u := GS.get_unit(id)
				if not u.is_empty():
					ur.add_child(UI.slot(Art.unit_of(u), "", "%s niv.%d" % [GS.unit_name(u), GS.unit_level(u)], 26))
			v.add_child(ur)
			h.add_child(v)
			run.add_child(p)
		add_child(run)
		add_child(UI.divider())
	# Destinations.
	var cards := UI.hbox(10)
	for e in Data.EXPEDITIONS:
		cards.add_child(_dest_card(e))
	add_child(cards)
	var e2 := Data.expedition(dest)
	# Unit picker.
	var head := UI.hbox(10)
	head.add_child(UI.label("Équipe pour « %s » : %d à %d unités" % [e2["name"], e2["min"], e2["max"]], 16, UI.TEXT))
	add_child(head)
	var cand := GS.expedition_candidates()
	picked = picked.filter(func(id): return cand.any(func(u): return u["id"] == id))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 132)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var row := UI.hbox(6)
	scroll.add_child(row)
	if cand.is_empty():
		row.add_child(UI.label("Aucune unité disponible : il faut des unités sans travail et hors de la Porte.", 14, UI.TEXT_DIM))
	for u in cand:
		var on: bool = u["id"] in picked
		var b := UI.card_button(Art.unit_of(u), "%s niv.%d" % [GS.unit_name(u), GS.unit_level(u)], _toggle.bind(u["id"]), on,
			true, Vector2(120, 120), 52)
		var badge := Art.rect(Art.element(u["element"]), 20)
		badge.position = Vector2(6, 6)
		b.add_child(badge)
		row.add_child(b)
	add_child(scroll)
	# Summary + send.
	var foot := UI.hbox(14)
	var chance := GS.expedition_chance(dest, picked)
	var col := UI.GOOD if chance >= 0.7 else (Color("#ffa040") if chance >= 0.45 else UI.BAD)
	foot.add_child(UI.label("Réussite : %d %%" % roundi(chance * 100), 20, col))
	foot.add_child(UI.label("Échec : chaque unité a %d %% de risque de ne pas revenir." % roundi(e2["loss"] * 100), 13, UI.TEXT_DIM))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var ok: bool = picked.size() >= e2["min"] and picked.size() <= e2["max"] and not GS.expedition_running(dest)
	var send := UI.button("Envoyer (%d)" % picked.size(), _send, UI.ACCENT, 18, ok)
	send.custom_minimum_size = Vector2(200, 46)
	if GS.expedition_running(dest):
		send.tooltip_text = "Une expédition est déjà en route vers ce lieu."
	foot.add_child(send)
	add_child(foot)


func _dest_card(e: Dictionary) -> Control:
	var sel: bool = e["key"] == dest
	var p := UI.panel(UI.PANEL_LIGHT if sel else UI.PANEL_DARK, Color.TRANSPARENT, 10)
	p.custom_minimum_size = Vector2(318, 0)
	var v := UI.vbox(4)
	p.add_child(v)
	var h := UI.hbox(8)
	h.add_child(UI.slot(Art.tex(e["icon"]), "", "", 44))
	var hv := UI.vbox(0)
	hv.add_child(UI.label(e["name"], 17, UI.ACCENT if sel else UI.TEXT))
	var stars := "★".repeat(clampi(roundi(e["danger"] / 1.5), 1, 3))
	hv.add_child(UI.label("%d tour(s)  -  danger %s" % [e["turns"], stars], 13, UI.TEXT_DIM))
	h.add_child(hv)
	v.add_child(h)
	var d := UI.label(e["desc"], 12)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 290
	v.add_child(d)
	var loot := UI.hbox(6)
	for k in e["rewards"]:
		var t: Texture2D
		match k:
			"coins": t = Art.icon("coin")
			"souls": t = Art.icon("soul")
			"pearls": t = Art.icon("pearl")
			"item": t = Art.tex("items/epee_2")
			_: t = Art.resource(k)
		var rr: Array = e["rewards"][k]
		loot.add_child(UI.icon_label(t, "%d-%d" % [rr[0], rr[1]] if rr[0] != rr[1] else "x%d" % rr[0], 12, UI.TEXT, 18))
	v.add_child(loot)
	var b := UI.button("Choisir" if not sel else "Sélectionné", _set_dest.bind(e["key"]), UI.ACCENT if sel else UI.PANEL_LIGHT, 14)
	if GS.expedition_running(e["key"]):
		b.text = "En route..."
		b.disabled = true
	v.add_child(b)
	return p


func _set_dest(key: String) -> void:
	dest = key
	_build()


func _toggle(id: int) -> void:
	if id in picked:
		picked.erase(id)
	else:
		var e := Data.expedition(dest)
		if picked.size() >= e["max"]:
			Sfx.play("error")
			return
		picked.append(id)
	_build()


func _send() -> void:
	var err := GS.send_expedition(dest, picked)
	if err != "":
		Sfx.play("error")
		return
	Sfx.play("horn", -4.0)
	picked = []
	_build()
