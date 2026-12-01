extends SubViewportContainer
class_name TalentTree3D
## The talent tree as a 3D scene: trunk and curved branches from the root (the gate) to each talent,
## roots in a mossy mound, foliage around the crown, a glowing socket behind every talent and fireflies.
## The camera sways slowly; anchor_screen() gives where each talent is on screen, so the 2D medallions
## drawn on top follow the 3D tree exactly.

var nodes: Array = []
var vp: SubViewport
var root3d: Node3D
var cam: Camera3D
var anchors := {}       # key -> Vector3
var branch_mats := {}   # key -> StandardMaterial3D (the branch leading to that talent)
var socket_mats := {}   # key -> StandardMaterial3D (halo behind the medallion)
var foliage: Array = []
var time := 0.0
var size_px := Vector2i(900, 560)

const BARK := Color("#5a3a22")
const BARK_ACTIVE := Color("#8a5a32")


func setup(talent_nodes: Array, px: Vector2i) -> void:
	nodes = talent_nodes
	size_px = px
	stretch = true
	custom_minimum_size = Vector2(px)
	size = Vector2(px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.size = px
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	root3d = Node3D.new()
	vp.add_child(root3d)
	_environment()
	cam = Camera3D.new()
	cam.fov = 38.0
	root3d.add_child(cam)
	for n in nodes:
		anchors[n["key"]] = _anchor(n)
	_ground()
	for n in nodes:
		if n["parent"] != "":
			_branch(n)
	_roots()
	_crown()
	for n in nodes:
		_socket(n)
	_fireflies()
	_place_camera()
	refresh({})


func _anchor(n: Dictionary) -> Vector3:
	var p: Vector2 = n["pos"]
	var x := (p.x - 0.5) * 12.4
	return Vector3(x, (1.0 - p.y) * 9.0 - 0.2, -absf(x) * 0.18 - (0.6 if n.has("group") else 0.0))


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0e0b16")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#4a4466")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.2
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color("#1a1428")
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color("#ffd8a0")
	key.light_energy = 0.9
	key.rotation_degrees = Vector3(-35, -30, 0)
	key.shadow_enabled = true
	root3d.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("#7a8aff")
	rim.light_energy = 0.6
	rim.rotation_degrees = Vector3(-20, 150, 0)
	root3d.add_child(rim)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#a0ff8a")
	glow.light_energy = 1.2
	glow.omni_range = 9.0
	glow.position = Vector3(0, 5.5, 2.0)
	root3d.add_child(glow)


func _mat(col: Color, emit: float = 0.0, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m


## A tapered cylinder from a to b.
func _limb(a: Vector3, b: Vector3, r0: float, r1: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r0
	cm.height = a.distance_to(b)
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	root3d.add_child(mi)
	mi.position = (a + b) / 2.0
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	mi.basis = Basis(side, up, side.cross(up)).orthonormalized()


func _branch(n: Dictionary) -> void:
	var parent := Data.talent_node(n["parent"])
	var a: Vector3 = anchors[parent["key"]]
	var b: Vector3 = anchors[n["key"]]
	var trunk: bool = parent["parent"] == "" and absf(n["pos"].x - parent["pos"].x) < 0.02
	var r0 := 0.42 if trunk else (0.26 if parent["parent"] == "" else 0.17)
	if n.has("group"):
		r0 = 0.2
	var m := _mat(BARK)
	branch_mats[n["key"]] = m
	# Leave the parent sideways, then bend up to the child (quadratic curve), bark thinner at the tip.
	var ctrl := Vector3(b.x, a.y, (a.z + b.z) * 0.5 + 0.4)
	if absf(a.x - b.x) < 0.2:
		ctrl = (a + b) / 2.0
	var steps := 7
	var prev := a
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var p := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		_limb(prev, p, r0 * (1.0 - 0.45 * (t - 1.0 / steps)), r0 * (1.0 - 0.45 * t), m)
		var knot := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r0 * (1.0 - 0.45 * t) * 1.05
		sm.height = sm.radius * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		knot.mesh = sm
		knot.material_override = m
		knot.position = p
		root3d.add_child(knot)
		prev = p


func _ground() -> void:
	var mound := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 5.0
	sm.height = 2.4
	sm.radial_segments = 24
	sm.rings = 8
	mound.mesh = sm
	mound.material_override = _mat(Color("#2e4a2a"))
	mound.position = Vector3(0, -1.4, -0.5)
	root3d.add_child(mound)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 14:
		var rock := MeshInstance3D.new()
		var rm := SphereMesh.new()
		rm.radius = rng.randf_range(0.15, 0.35)
		rm.height = rm.radius * 1.4
		rm.radial_segments = 6
		rm.rings = 3
		rock.mesh = rm
		rock.material_override = _mat(Color("#4a4652"))
		var a := rng.randf_range(0, TAU)
		rock.position = Vector3(cos(a) * rng.randf_range(1.5, 4.4), -0.4, sin(a) * rng.randf_range(0.5, 2.0))
		root3d.add_child(rock)
	for i in 10:
		var shroom := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.12
		cm.height = 0.12
		shroom.mesh = cm
		shroom.material_override = _mat(Color("#7fd0ff"), 2.0)
		var a2 := rng.randf_range(0, TAU)
		shroom.position = Vector3(cos(a2) * rng.randf_range(1.2, 3.8), -0.25, sin(a2) * rng.randf_range(0.6, 1.6))
		root3d.add_child(shroom)


func _roots() -> void:
	var base: Vector3 = anchors[nodes[0]["key"]]
	var m := _mat(BARK)
	for dx in [-1.6, -0.9, 0.9, 1.6]:
		var mid := base + Vector3(dx * 0.5, -0.3, 0.3)
		_limb(base, mid, 0.34, 0.22, m)
		_limb(mid, base + Vector3(dx, -0.65, 0.5), 0.22, 0.06, m)


func _crown() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var shades := [Color("#2e6e3c"), Color("#3f8a4a"), Color("#4c9a50"), Color("#2a5a34")]
	for n in nodes:
		if n["pos"].y > 0.62:
			continue
		var at: Vector3 = anchors[n["key"]]
		for j in 3:
			var leaf := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = rng.randf_range(0.7, 1.1)
			sm.height = sm.radius * 1.6
			sm.radial_segments = 8
			sm.rings = 5
			leaf.mesh = sm
			leaf.material_override = _mat(shades[rng.randi() % shades.size()])
			leaf.position = at + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.2, 0.9), rng.randf_range(-1.4, -0.7))
			root3d.add_child(leaf)
			foliage.append([leaf, leaf.position, rng.randf() * TAU])


## A glowing ring behind each medallion; colour shows the talent's state.
func _socket(n: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	var keystone: bool = n.has("group")
	tm.inner_radius = 0.42 if not keystone else 0.5
	tm.outer_radius = 0.56 if not keystone else 0.68
	tm.rings = 24
	tm.ring_segments = 8
	mi.mesh = tm
	var m := _mat(Color("#5a5048"), 0.0, 0.4)
	mi.material_override = m
	socket_mats[n["key"]] = m
	mi.position = anchors[n["key"]] + Vector3(0, 0, -0.15)
	mi.rotation_degrees = Vector3(90, 0, 45 if keystone else 0)
	root3d.add_child(mi)


func _fireflies() -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(6, 3, 1.5)
	p.position = Vector3(0, 5.0, 0)
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3(0, 0.05, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.3
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.9, 1.0, 0.5)
	m.emission_enabled = true
	m.emission = Color(0.9, 1.0, 0.5)
	m.emission_energy_multiplier = 3.0
	qm.material = m
	p.mesh = qm
	root3d.add_child(p)


func _place_camera() -> void:
	var a := sin(time * 0.18) * 0.09
	var target := Vector3(0, 4.3, -0.6)
	cam.position = target + Vector3(sin(a) * 14.6, 0.6 + sin(time * 0.27) * 0.15, cos(a) * 14.6)
	cam.look_at(target, Vector3.UP)


## Branches and sockets light up with the talents bought. glows: key -> seconds of purchase flash.
func refresh(glows: Dictionary) -> void:
	for n in nodes:
		var key: String = n["key"]
		var lv := GS.talent_level(key)
		var maxed: bool = lv >= int(n["max"])
		var unlocked := GS.talent_unlocked(key)
		if branch_mats.has(key):
			var bm: StandardMaterial3D = branch_mats[key]
			var flash: float = clampf(glows.get(key, 0.0) / 0.8, 0.0, 1.0)
			bm.albedo_color = (BARK_ACTIVE if lv > 0 else BARK).lerp(Color("#f4d35e"), flash)
			bm.emission_enabled = lv > 0 or flash > 0.0
			bm.emission = Color("#6ad04a").lerp(Color("#f4d35e"), flash)
			bm.emission_energy_multiplier = 0.25 + 2.5 * flash
		var sm: StandardMaterial3D = socket_mats[key]
		var col := Color("#5a5048")
		var e := 0.0
		if maxed:
			col = Color("#f4c440")
			e = 2.2
		elif lv > 0:
			col = Color("#6ad04a")
			e = 1.6
		elif unlocked:
			col = Color("#c8a060")
			e = 0.5
		if n.has("group") and GS.talent_rival(key) != "":
			col = Color("#6a2a2a")
			e = 0.2
		sm.albedo_color = col
		sm.emission_enabled = e > 0.0
		sm.emission = col
		sm.emission_energy_multiplier = e


func step(delta: float, glows: Dictionary) -> void:
	time += delta
	_place_camera()
	for f in foliage:
		var leaf: MeshInstance3D = f[0]
		leaf.position = (f[1] as Vector3) + Vector3(sin(time * 1.1 + f[2]) * 0.05, sin(time * 0.8 + f[2]) * 0.03, 0)
	if not glows.is_empty():
		refresh(glows)


## Where a talent's anchor is on this view (pixels, same space as the parent Control).
func anchor_screen(key: String) -> Vector2:
	if cam == null or not anchors.has(key):
		return Vector2.ZERO
	return cam.unproject_position(anchors[key]).round()
