class_name World3D_Kit
## Shared 3D helpers: a SubViewport scene with dark-fantasy lighting, an orthographic camera that matches
## the old 2D layout pixel for pixel, model loading with element/tier recolouring, and particle bursts.

const ELEMENT_COLORS := {"feu": Color("#d8402a"), "vent": Color("#3a8ae0"), "bois": Color("#3aa040"), "": Color("#8a8a8a")}
const ELEMENT_GLOW := {"feu": Color("#ff7a30"), "vent": Color("#7fd0ff"), "bois": Color("#8aff6a"), "": Color("#ffd080")}
const TIER_COLORS := [Color("#7a5230"), Color("#8e8a84"), Color("#7e8fa0")]

static var _scenes := {}
static var _highlights := {}
# Generated textures are shared between screens so coming back to a screen does not regenerate them.
static var _ground_mat: StandardMaterial3D
static var _road_mat: StandardMaterial3D


## Builds a SubViewportContainer (full rect) holding a 3D world; returns {container, viewport, root, camera, env}.
static func make_view(parent: Control, size: Vector2i, mood: String = "dusk") -> Dictionary:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	parent.move_child(c, 0)
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	c.add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := _environment(mood)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	match mood:
		"night":
			sun.light_color = Color("#9aa8ff")
			sun.light_energy = 0.55
			sun.rotation_degrees = Vector3(-55, -30, 0)
		"title":
			sun.light_color = Color("#ff9a60")
			sun.light_energy = 1.1
			sun.rotation_degrees = Vector3(-18, -150, 0)
		_:
			sun.light_color = Color("#f0b890")
			sun.light_energy = 1.0
			sun.rotation_degrees = Vector3(-48, -35, 0)
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#4a5aaa")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-30, 140, 0)
	root.add_child(fill)
	var cam := Camera3D.new()
	root.add_child(cam)
	return {"container": c, "viewport": vp, "root": root, "camera": cam, "env": env, "sun": sun}


static func _environment(mood: String) -> Environment:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	if mood == "title":
		sky_mat.sky_top_color = Color("#2a1e4a")
		sky_mat.sky_horizon_color = Color("#d86a4a")
		sky_mat.ground_horizon_color = Color("#3a2a3a")
		sky_mat.ground_bottom_color = Color("#140e18")
		sky_mat.sun_angle_max = 30.0
	else:
		sky_mat.sky_top_color = Color("#1e1a3a")
		sky_mat.sky_horizon_color = Color("#6a4a6a")
		sky_mat.ground_horizon_color = Color("#2a2430")
		sky_mat.ground_bottom_color = Color("#100c14")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_color = Color("#4a4a66")
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.88
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_light_color = Color("#1e1a2e")
	env.fog_density = 0.006 if mood != "title" else 0.006
	env.fog_sky_affect = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.9
	env.adjustment_contrast = 1.12
	env.adjustment_brightness = 0.9
	return env


## A building interior behind a menu: the room model (assets/models/rooms/<name>.glb) seen through a
## perspective camera at `cam_b` looking at `target_b` (Blender coordinates). Returns make_view's dict
## plus "room", "cam_base" and "target" (for drift()).
static func room_view(parent: Control, name: String, cam_b: Vector3, target_b: Vector3, fov: float = 52.0,
		mood: String = "night", ambient: float = 0.6) -> Dictionary:
	var v := make_view(parent, Vector2i(1280, 720), mood)
	var room := load_model("res://assets/models/rooms/%s.glb" % name)
	(v["root"] as Node3D).add_child(room)
	add_fire_lights(room, 18)
	var env: Environment = v["env"]
	env.ambient_light_energy = ambient
	env.fog_density = 0.012
	var cam: Camera3D = v["camera"]
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.near = 0.1
	cam.far = 200.0
	cam.position = to_godot(cam_b)
	cam.look_at(to_godot(target_b), Vector3.UP)
	v["room"] = room
	v["cam_base"] = cam.position
	v["target"] = to_godot(target_b)
	return v


## Slow breathing camera motion for room_view scenes.
static func drift(v: Dictionary, t: float, amount: float = 0.25) -> void:
	var cam: Camera3D = v.get("camera")
	if cam == null or not is_instance_valid(cam):
		return
	cam.position = (v["cam_base"] as Vector3) + Vector3(sin(t * 0.21) * amount, sin(t * 0.33) * amount * 0.4, 0)
	cam.look_at(v["target"], Vector3.UP)


## Orthographic camera reproducing the Blender renders: `tilt` degrees from vertical, `ortho` world units wide.
## `target` is in Blender coordinates (x, y forward, z up).
static func setup_camera(cam: Camera3D, tilt: float, ortho: float, target_b: Vector3) -> void:
	var t := deg_to_rad(tilt)
	var target := to_godot(target_b)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = ortho
	cam.near = 0.5
	cam.far = 300.0
	cam.position = target + Vector3(0, cos(t), sin(t)) * 60.0
	cam.look_at(target, Vector3.UP)


## Blender (x, y, z-up) -> Godot (x, y-up, -z forward).
static func to_godot(b: Vector3) -> Vector3:
	return Vector3(b.x, b.z, -b.y)


static func load_model(path: String) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var ps: PackedScene = _scenes[path]
	return ps.instantiate() if ps else Node3D.new()


static func meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(meshes(c))
	return out


## Recolours the materials named accent* (cloth) and glow* (eyes, orbs) to an element.
static func apply_element(node: Node3D, element: String, accent_override: Color = Color.TRANSPARENT) -> void:
	var acc: Color = accent_override if accent_override.a > 0.0 else ELEMENT_COLORS.get(element, ELEMENT_COLORS[""])
	var glow: Color = ELEMENT_GLOW.get(element, ELEMENT_GLOW[""])
	_recolor(node, "accent", acc, 0.0)
	_recolor(node, "glow", glow, 3.0)


static func apply_tier(node: Node3D, tier: int) -> void:
	_recolor(node, "tier", TIER_COLORS[clampi(tier - 1, 0, 2)], 0.0)


static func _recolor(node: Node3D, prefix: String, col: Color, emit: float) -> void:
	for mi in meshes(node):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(s)
			if base == null or not base.resource_name.begins_with(prefix):
				continue
			var nm: StandardMaterial3D = (base as StandardMaterial3D).duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()
			nm.albedo_color = col
			if emit > 0.0:
				nm.emission_enabled = true
				nm.emission = col
				nm.emission_energy_multiplier = emit
			m.set_surface_override_material(s, nm)


## Sets a highlight overlay (hover) on every mesh of a node, or clears it.
static func highlight(node: Node3D, on: bool, col: Color = Color(1.0, 0.8, 0.4)) -> void:
	if node == null or not is_instance_valid(node):
		return
	var mat: StandardMaterial3D = null
	if on:
		# One shared material per colour: no new GPU material on every hover or hit flash.
		var key := col.to_html()
		if not _highlights.has(key):
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = Color(col, 0.28)
			_highlights[key] = m
		mat = _highlights[key]
	for mi in meshes(node):
		(mi as MeshInstance3D).material_overlay = mat


## Grass / dirt look for the flat ground exported from Blender.
static func dress_ground(root: Node, names: Array = ["ground"]) -> void:
	for mi in meshes(root):
		var m: MeshInstance3D = mi
		var nm := String(m.name).to_lower()
		for n in names:
			if nm.begins_with(n):
				if _ground_mat:
					m.material_override = _ground_mat
					break
				var mat := StandardMaterial3D.new()
				_ground_mat = mat
				var tex := NoiseTexture2D.new()
				tex.width = 512
				tex.height = 512
				tex.seamless = true
				var noise := FastNoiseLite.new()
				noise.frequency = 0.03
				tex.noise = noise
				var grad := Gradient.new()
				grad.set_color(0, Color("#2e4a2a"))
				grad.set_color(1, Color("#4e6a38"))
				tex.color_ramp = grad
				mat.albedo_texture = tex
				mat.uv1_scale = Vector3(18, 18, 1)
				mat.roughness = 1.0
				m.material_override = mat


## Cobbles / dirt look for the road planes (darker, textured).
static func dress_roads(root: Node) -> void:
	for mi in meshes(root):
		var m: MeshInstance3D = mi
		if not String(m.name).to_lower().begins_with("road"):
			continue
		var c := Color("#5a5048")
		if m.mesh and m.mesh.get_surface_count() > 0 and m.mesh.surface_get_material(0) is StandardMaterial3D:
			c = (m.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color
		if c.b > c.r:
			continue  # the river
		if _road_mat:
			m.material_override = _road_mat
			continue
		var mat := StandardMaterial3D.new()
		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.frequency = 0.08
		tex.noise = noise
		var grad := Gradient.new()
		grad.set_color(0, Color("#3a322c"))
		grad.set_color(1, Color("#6e6050"))
		tex.color_ramp = grad
		mat.albedo_texture = tex
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.6, 0.6, 0.6)
		mat.roughness = 1.0
		_road_mat = mat
		m.material_override = mat


## One-shot particle burst (sparks, smoke, embers) at a world position.
static func burst(parent: Node3D, at: Vector3, col: Color, amount: int = 16, speed: float = 3.0, life: float = 0.6,
		size: float = 0.12, gravity: float = -6.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## Continuous floating embers over a scene (dark fantasy ambience).
static func embers(parent: Node3D, center: Vector3, extent: Vector3, amount: int = 60) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extent
	p.direction = Vector3(0.3, 1, 0)
	p.spread = 25.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, 0.15, 0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.06
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ff8a3a")
	mat.emission_enabled = true
	mat.emission = Color("#ff7a2a")
	mat.emission_energy_multiplier = 4.0
	mesh.material = mat
	p.mesh = mesh
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	parent.add_child(p)
	p.position = center
	return p


## Warm point lights at every emissive orange/yellow mesh (torches, windows, forge, braziers).
static func add_fire_lights(root: Node3D, max_lights: int = 24) -> void:
	var n := 0
	for mi in meshes(root):
		var m: MeshInstance3D = mi
		if m.mesh == null or n >= max_lights:
			continue
		for s in m.mesh.get_surface_count():
			var mat = m.mesh.surface_get_material(s)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled:
				var e: Color = (mat as StandardMaterial3D).emission
				if e.r > 0.6 and e.g > 0.3 and e.b < 0.6:
					var l := OmniLight3D.new()
					l.light_color = Color("#ff9a50")
					l.light_energy = 1.6
					l.omni_range = 4.0
					l.shadow_enabled = false
					root.add_child(l)
					l.global_position = m.global_position + Vector3(0, 0.3, 0)
					n += 1
					break
