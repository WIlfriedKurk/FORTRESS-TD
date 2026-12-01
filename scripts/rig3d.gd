class_name Rig3D
extends Node3D
## A 3D character (glb exported from Blender) animated procedurally through its pivots:
## hips, torso, head, arm_l/arm_r, leg_l/leg_r (humanoids) or leg_fl.. / tail (wolves).

var kind := "humanoid"
var p := {}
var model: Node3D
var base_hips := 0.45
var t := 0.0
var anim := "idle"          # idle | walk | atk | shoot | dead
var anim_t := 0.0           # 0..1 progress of a one-shot attack
var speed := 1.0
var phase := 0.0


static func create(name: String, element: String) -> Rig3D:
	var r := Rig3D.new()
	r.model = World3D_Kit.load_model("res://assets/models/chars/%s.glb" % name)
	r.add_child(r.model)
	r.kind = "humanoid"
	if name in ["loup", "alpha_loup"]:
		r.kind = "wolf"
	elif name in ["slime", "petit_slime", "roi_slime"]:
		r.kind = "slime"
	elif name == "dragon":
		r.kind = "dragon"
	elif name in ["chauve_souris", "harpie"]:
		r.kind = "bat"
	r.base_hips = {"wolf": 0.42, "slime": 0.0, "dragon": 0.6}.get(r.kind, 0.45)
	r._collect(r.model)
	World3D_Kit.apply_element(r.model, element)
	r.phase = randf() * TAU
	return r


func _collect(n: Node) -> void:
	var nm := String(n.name)
	for key in ["hips", "torso", "head", "arm_l", "arm_r", "leg_l", "leg_r", "leg_fl", "leg_fr", "leg_bl", "leg_br", "tail"]:
		if nm == key or nm.begins_with(key + "_") or nm.begins_with(key + "."):
			if not p.has(key):
				p[key] = n
	for c in n.get_children():
		_collect(c)


func play(a: String) -> void:
	anim = a
	anim_t = 0.0


func _rot(key: String, x: float, y: float = 0.0, z: float = 0.0) -> void:
	if p.has(key):
		(p[key] as Node3D).rotation = Vector3(x, z, -y)


func _process(delta: float) -> void:
	t += delta * speed
	if anim in ["atk", "shoot"]:
		anim_t += delta * speed / 0.32
		if anim_t >= 1.0:
			anim = "idle"
	_pose()


func _pose() -> void:
	for k in p:
		(p[k] as Node3D).rotation = Vector3.ZERO
	var hips: Node3D = p.get("hips")
	if hips:
		hips.position.y = base_hips
	if anim == "dead":
		rotation.z = lerpf(rotation.z, PI / 2.0, 0.2)
		return
	if kind == "wolf":
		_pose_wolf()
		return
	if kind == "slime":
		_pose_slime()
		return
	if kind == "dragon":
		_pose_dragon()
		return
	if kind == "bat":
		var a := sin(t * 12.0 + phase)
		if p.has("arm_l"):
			(p["arm_l"] as Node3D).rotation = Vector3(0, 0, 0.9 * a)
		if p.has("arm_r"):
			(p["arm_r"] as Node3D).rotation = Vector3(0, 0, -0.9 * a)
		if hips:
			hips.position.y = base_hips + 0.06 * a
		return
	match anim:
		"walk":
			var a := sin(t * 9.0 + phase) * 0.6
			_rot("leg_l", a)
			_rot("leg_r", -a)
			_rot("arm_l", -a * 0.8)
			_rot("arm_r", a * 0.5)
			_rot("torso", 0.08, a * 0.08)
			if hips:
				hips.position.y = base_hips + absf(cos(t * 9.0 + phase)) * 0.05
		"atk":
			# wind-up then strike (smooth)
			var k := anim_t
			var swing := 2.4 * (1.0 - smoothstep(0.2, 0.5, k)) - 1.1 * smoothstep(0.2, 0.5, k) * (1.0 - smoothstep(0.7, 1.0, k))
			_rot("arm_r", swing)
			_rot("torso", lerpf(0.12, -0.22, smoothstep(0.2, 0.5, k)) * (1.0 - smoothstep(0.7, 1.0, k)), 0.0, 0.25 - 0.45 * smoothstep(0.2, 0.5, k))
			_rot("leg_l", -0.35 * smoothstep(0.2, 0.5, k) * (1.0 - smoothstep(0.7, 1.0, k)))
		"shoot":
			var k2 := anim_t
			_rot("arm_r", -1.45 * (1.0 - smoothstep(0.6, 1.0, k2)))
			_rot("arm_l", -1.35 * (1.0 - smoothstep(0.6, 1.0, k2)))
			_rot("torso", -0.1 * smoothstep(0.4, 0.55, k2) * (1.0 - smoothstep(0.7, 1.0, k2)))
		_:
			var b := sin(t * 2.2 + phase)
			if hips:
				hips.position.y = base_hips - 0.015 * (b + 1.0)
			_rot("arm_l", -0.06 * b)
			_rot("arm_r", 0.06 * b)
			_rot("head", 0.04 * b)


func _pose_wolf() -> void:
	var hips: Node3D = p.get("hips")
	match anim:
		"walk":
			var a := sin(t * 11.0 + phase) * 0.6
			_rot("leg_fl", a)
			_rot("leg_br", a)
			_rot("leg_fr", -a)
			_rot("leg_bl", -a)
			_rot("tail", a * 0.4)
			if hips:
				hips.position.y = base_hips + absf(cos(t * 11.0 + phase)) * 0.05
		"atk":
			var k := sin(anim_t * PI)
			_rot("head", 0.5 * k - 0.2)
			_rot("torso", -0.2 * k)
			_rot("leg_fl", -0.5 * k)
			_rot("leg_fr", -0.5 * k)
		_:
			_rot("tail", sin(t * 3.0 + phase) * 0.3)
			if hips:
				hips.position.y = base_hips - 0.01 * (sin(t * 2.0 + phase) + 1.0)


## Slimes squash and hop.
func _pose_slime() -> void:
	var body: Node3D = p.get("torso")
	var hips: Node3D = p.get("hips")
	if body == null:
		return
	var k := 0.0
	match anim:
		"walk":
			k = sin(t * 8.0 + phase)
			if hips:
				hips.position.y = base_hips + maxf(0.0, -k) * 0.22
		"atk":
			k = sin(anim_t * PI) * 1.2
		_:
			k = sin(t * 2.5 + phase) * 0.4
	body.scale = Vector3(1.0 + 0.12 * k, 1.0 - 0.16 * k, 1.0 + 0.12 * k)


## The dragon flaps its wings (arm pivots) and sways its tail.
func _pose_dragon() -> void:
	var hips: Node3D = p.get("hips")
	var a := sin(t * 4.0 + phase)
	_rot("arm_l", 0.0, 0.0, 0.0)
	if p.has("arm_l"):
		(p["arm_l"] as Node3D).rotation = Vector3(0, 0, 0.6 * a)
	if p.has("arm_r"):
		(p["arm_r"] as Node3D).rotation = Vector3(0, 0, -0.6 * a)
	_rot("tail", 0.0, 0.0, 0.3 * sin(t * 2.0 + phase))
	match anim:
		"walk":
			_rot("leg_l", 0.4 * a)
			_rot("leg_r", -0.4 * a)
		"atk":
			_rot("head", -0.5 * sin(anim_t * PI))
		_:
			pass
	if hips:
		hips.position.y = base_hips + 0.08 * absf(a)
