extends Control
## VILLE in real 3D: the walled town (assets/models/town.glb) under a dusk sky, with fog, embers and torches.
## Buildings are picked with a raycast; signs and worker badges are 2D overlays projected from 3D.

var main: Control
var hovered := ""
var time := 0.0
var view := {}
var cam: Camera3D
var world: Node3D
var town: Node3D
var buildings := {}        # key -> Node3D (B_key)
var anchors := {}          # key -> {"bottom": Vector3, "top": Vector3}
var villagers: Array = []
var tip: PanelContainer
var overlay: Control

const AREA := Vector2i(1280, 572)
const LABELS := {"mine": "MINE", "hotel": "HÔTEL DE VILLE", "scierie": "SCIERIE", "forge": "FORGE", "porte": "PORTE"}
const INFO := {
	"mine": "Extrait pierre, fer et diamant. Ouvre de nouveaux filons et améliore-la avec les outils de la FORGE.",
	"hotel": "Invocations et fusion d'unités. Arbres de talent : dépense tes âmes en améliorations.",
	"scierie": "Produit chêne, bouleau et bois multicolore pour la FORGE.",
	"forge": "Fabrique l'équipement, les structures de défense et les outils uniques.",
	"porte": "Place tes défenseurs puis lance le combat. Gagner fait passer le tour.",
}


func _ready() -> void:
	var holder := Control.new()
	holder.position = Vector2.ZERO
	holder.size = Vector2(AREA)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	view = World3D_Kit.make_view(holder, AREA, "dusk")
	cam = view["camera"]
	world = view["root"]
	var meta: Dictionary = Art.meta().get("town3d", {})
	var c: Dictionary = meta.get("camera", {"tilt": 45, "ortho": 32.0, "target": [0, 1.6, 0]})
	World3D_Kit.setup_camera(cam, c["tilt"], c["ortho"], Vector3(c["target"][0], c["target"][1], c["target"][2]))
	town = World3D_Kit.load_model("res://assets/models/town.glb")
	world.add_child(town)
	World3D_Kit.dress_ground(town)
	World3D_Kit.dress_roads(town)
	World3D_Kit.add_fire_lights(town, 20)
	World3D_Kit.embers(world, Vector3(0, 1.5, 0), Vector3(15, 1.5, 9), 70)
	for k in LABELS:
		var n := town.find_child("B_" + k, true, false) as Node3D
		if n:
			buildings[k] = n
			_make_pickable(n, k)
			anchors[k] = _anchor(n)
	_smoke()
	var paths: Array = meta.get("paths", [])
	for i in 10:
		if paths.is_empty():
			break
		var path: Array = []
		for pt in paths[i % paths.size()]:
			path.append(World3D_Kit.to_godot(Vector3(pt[0], pt[1], 0)))
		# Six different townsfolk, each with its own clothes colour.
		var r := Rig3D.create("villager_%d" % (i % 6), "")
		var shirts := [Color("#8a2a20"), Color("#2a4a7a"), Color("#3a6a2a"), Color("#6a4a2a"), Color("#6a2a6a"), Color("#8a6a1a"),
			Color("#2a6a6a"), Color("#4a4a52"), Color("#9a4a2a"), Color("#3a3a7a")]
		World3D_Kit.apply_element(r.model, "", shirts[i % shirts.size()])
		r.scale = Vector3.ONE * randf_range(0.8, 0.92)
		world.add_child(r)
		var idx := randi() % path.size()
		r.position = path[idx]
		r.play("walk")
		villagers.append({"rig": r, "path": path, "target": (idx + 1) % path.size(), "speed": randf_range(0.7, 1.1), "pause": 0.0})
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	add_child(main.make_bottom_tabs())
	tip = UI.panel(UI.PANEL, Color.TRANSPARENT, 12)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.visible = false
	tip.custom_minimum_size.x = 300
	add_child(tip)
	var help: Button = main.help_button("ville")
	help.position = Vector2(1222, 10)
	add_child(help)
	GS.changed.connect(overlay.queue_redraw)


func _make_pickable(n: Node3D, key: String) -> void:
	for mi in World3D_Kit.meshes(n):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		# A box around each mesh is plenty for hover/click and is instant
		# (simplified convex hulls took ~8 s for the whole town).
		var aabb := m.mesh.get_aabb()
		if aabb.size.length() < 0.01:
			continue
		var body := StaticBody3D.new()
		body.set_meta("building", key)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = aabb.size.max(Vector3.ONE * 0.05)
		shape.shape = box
		shape.position = aabb.get_center()
		body.add_child(shape)
		m.add_child(body)


## Sign anchor: the building's main body. Starts from its biggest piece and only merges pieces nearby,
## so a stray piece grouped with the building (a far window, a part at the origin) cannot drag the sign away.
func _anchor(n: Node3D) -> Dictionary:
	var boxes: Array = []
	for mi in World3D_Kit.meshes(n):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		var b := m.global_transform * m.mesh.get_aabb()
		if b.size.length() > 0.05:
			boxes.append(b)
	if boxes.is_empty():
		return {"bottom": n.global_position, "top": n.global_position}
	boxes.sort_custom(func(a, b): return a.get_volume() > b.get_volume())
	var aabb: AABB = boxes[0]
	var c0: Vector3 = aabb.get_center()
	for b in boxes:
		var c: Vector3 = b.get_center()
		if Vector2(c.x - c0.x, c.z - c0.z).length() < 4.5:
			aabb = aabb.merge(b)
	return {"bottom": Vector3(aabb.get_center().x, aabb.position.y, aabb.end.z), "top": aabb.get_center() + Vector3(0, aabb.size.y / 2.0, 0)}


func _smoke() -> void:
	var sp = Art.meta().get("town3d", {}).get("smoke", [])
	if not (sp is Array) or sp.size() != 3:
		return
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 3.5
	p.direction = Vector3(0.3, 1, 0)
	p.spread = 12.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0.2, 0.1, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var mesh := SphereMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.28, 0.3, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.6))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	world.add_child(p)
	p.position = World3D_Kit.to_godot(Vector3(sp[0], sp[1], sp[2]))


func _process(delta: float) -> void:
	time += delta
	for v in villagers:
		var r: Rig3D = v["rig"]
		if v["pause"] > 0.0:
			v["pause"] -= delta
			if v["pause"] <= 0.0:
				r.play("walk")
			continue
		var target: Vector3 = v["path"][v["target"]]
		var to := target - r.position
		to.y = 0
		var step: float = v["speed"] * delta
		if to.length() <= step:
			r.position = target
			v["target"] = (v["target"] + 1) % v["path"].size()
			if randf() < 0.3:
				v["pause"] = randf_range(0.5, 2.5)
				r.play("idle")
		else:
			r.position += to.normalized() * step
			r.rotation.y = lerp_angle(r.rotation.y, atan2(to.x, to.z), 0.2)
	overlay.queue_redraw()


func _pick(p: Vector2) -> String:
	if cam == null:
		return ""
	var from := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 400.0)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return ""
	var col: Object = hit["collider"]
	return col.get_meta("building", "") if col else ""


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm:
		var h := _pick(mm.position) if mm.position.y < AREA.y else ""
		if h != hovered:
			if hovered != "" and buildings.has(hovered):
				World3D_Kit.highlight(buildings[hovered], false)
			hovered = h
			if h != "":
				World3D_Kit.highlight(buildings[h], true)
				Sfx.play("hover", -6.0)
				_fill_tip(h)
			tip.visible = h != ""
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h != "" else Control.CURSOR_ARROW
		if tip.visible:
			var pos := mm.position + Vector2(22, 18)
			pos.x = minf(pos.x, size.x - tip.size.x - 8)
			pos.y = minf(pos.y, size.y - 90 - tip.size.y)
			tip.position = pos
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var z := _pick(mb.position)
		if z != "":
			Sfx.play("click")
			main.show_screen(z)


func _fill_tip(k: String) -> void:
	UI.clear(tip)
	var v := UI.vbox(4)
	tip.add_child(v)
	var head := UI.hbox(8)
	head.add_child(Art.rect(Art.tex("town/" + k), 44))
	head.add_child(UI.label(LABELS[k] + ("  niv. %d" % GS.levels[k] if k in GS.levels else ""), 18, UI.ACCENT))
	v.add_child(head)
	var d := UI.label(INFO[k], 13)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 276
	v.add_child(d)
	if k in ["mine", "scierie", "forge"]:
		var row := UI.hbox(12)
		row.add_child(UI.icon_label(Art.unit("paysan"), "%d/%d" % [GS.units_with_job(k).size(), GS.worker_cap(k)], 14, UI.TEXT, 22))
		row.add_child(UI.icon_label(Art.icon("coin"), "-%d / tour" % GS.upkeep(k), 14, UI.TEXT, 22))
		if k != "forge":
			for r in (Data.MINE_TIERS if k == "mine" else Data.SAW_TIERS):
				row.add_child(UI.icon_label(Art.resource(r), str(GS.res[r]), 14, UI.TEXT, 22))
		v.add_child(row)
	elif k == "porte":
		v.add_child(UI.icon_label(Art.tex("structures/tour_2"), "Porte : %d PV" % GS.gate_max_hp(), 14, UI.TEXT, 22))
	elif k == "hotel":
		v.add_child(UI.icon_label(Art.icon("soul"), "%d âmes   -   invocation : %d pièces" % [GS.souls, GS.gacha_cost()], 14, UI.TEXT, 22))
		if GS.pearls + GS.free_pulls > 0:
			v.add_child(UI.icon_label(Art.icon("pearl"), "%d invocation(s) gratuite(s) disponible(s) !" % (GS.pearls + GS.free_pulls), 14, UI.GOOD, 22))


## Wooden signs and worker badges, placed where each building's base projects on screen.
func _draw_overlay() -> void:
	if cam == null:
		return
	var font := UI.font()
	for k in anchors:
		var a: Dictionary = anchors[k]
		var p := cam.unproject_position(a["bottom"])
		var hov: bool = k == hovered
		var text: String = LABELS[k]
		if k in GS.levels:
			text += "  niv.%d" % GS.levels[k]
		var fs := 18
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x + 36
		var y := p.y - 20.0 if k != "porte" else cam.unproject_position(a["top"]).y + 30.0
		y = minf(y, AREA.y - 40.0)
		var sign_rect := Rect2(roundf(p.x - tw / 2.0), y, roundf(tw), 34)
		overlay.draw_style_box(UI.plate(hov, 0), sign_rect)
		if hov:
			UI.draw_text(overlay, sign_rect.position + Vector2(0, 24), text, fs, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, tw)
		else:
			UI.draw_text(overlay, sign_rect.position + Vector2(0, 24), text, fs, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, tw)
		if k in ["mine", "scierie", "forge"]:
			var n := GS.units_with_job(k).size()
			var badge := Rect2(sign_rect.end.x - 8, sign_rect.position.y - 14, 74, 30)
			overlay.draw_style_box(UI.wood(true, 0), badge)
			overlay.draw_texture_rect(Art.unit("paysan"), Rect2(badge.position + Vector2(5, 3), Vector2(24, 24)), false)
			UI.draw_text(overlay, badge.position + Vector2(32, 21), "%d/%d" % [n, GS.worker_cap(k)], 15, UI.BAD if n == 0 else UI.ACCENT)
