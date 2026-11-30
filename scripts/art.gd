class_name Art
## Loads the generated pixel-art textures (assets/sprites) and draws them pixel-perfect.

const SCALE := 4.0
static var _cache := {}
## Transform restored after flipped/rotated draws (lets a screen apply screen shake to everything).
static var base_xform := Transform2D.IDENTITY


const BUILDINGS := ["mine", "hotel", "scierie", "forge", "porte"]
static var _meta := {}


## Pixel sprites live in assets/sprites; units, enemies and buildings are 3D renders (assets/sprites3d),
## so their old paths are redirected to cropped portraits of the 3D models.
static func tex(path: String) -> Texture2D:
	if not _cache.has(path):
		var parts := path.split("/")
		if parts[0] == "units" or parts[0] == "enemies":
			_cache[path] = portrait(char3d(parts[1].trim_suffix("_1"), "feu", "", 0))
		elif parts[0] == "town" and parts[1] in BUILDINGS:
			_cache[path] = portrait(tex3d("town/" + parts[1]))
		else:
			_cache[path] = load("res://assets/sprites/%s.png" % path)
	return _cache[path]


static func tex3d(path: String) -> Texture2D:
	var key := "3d:" + path
	if not _cache.has(key):
		_cache[key] = load("res://assets/sprites3d/%s.png" % path)
	return _cache[key]


static func meta() -> Dictionary:
	if _meta.is_empty():
		var txt := FileAccess.get_file_as_string("res://assets/sprites3d/meta.json")
		var parsed = JSON.parse_string(txt)
		_meta = parsed if parsed is Dictionary else {"chars": {}}
	return _meta


static func char_info(name: String) -> Dictionary:
	return meta()["chars"].get(name, {"size": 44, "feet": 13.0, "anims": {"idle": 1}})


## The attack animation of a character ("atk" or "shoot").
static func attack_anim(name: String) -> String:
	var anims: Dictionary = char_info(name)["anims"]
	return "shoot" if anims.has("shoot") else "atk"


static func frames(name: String, anim: String) -> int:
	return int(char_info(name)["anims"].get(anim, 1))


## A 3D-rendered character frame. anim "" = its first animation (idle for units, walk for enemies).
static func char3d(name: String, element: String, anim: String, frame: int) -> Texture2D:
	var anims: Dictionary = char_info(name)["anims"]
	if anim == "" or not anims.has(anim):
		anim = "idle" if anims.has("idle") else "walk"
	frame = clampi(frame, 0, int(anims.get(anim, 1)) - 1)
	if element == "":
		element = "feu"
	var folder := "units" if Data.UNIT_TYPES.has(name) else "enemies"
	return tex3d("%s/%s_%s_%s%d" % [folder, name, element, anim, frame])


## Draws a 3D character with its feet at `feet_pos` (screen pixels), at pixel scale `scale`.
static func draw_char(ci: CanvasItem, name: String, element: String, anim: String, frame: int, feet_pos: Vector2,
		scale: float = 2.0, modulate: Color = Color.WHITE, flip: bool = false) -> void:
	var t := char3d(name, element, anim, frame)
	var feet: float = char_info(name)["feet"]
	draw(ci, t, feet_pos - Vector2(0, feet * scale), scale, modulate, flip)


## Texture cropped to its opaque pixels (square), for icons and portraits.
static func portrait(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	var img := t.get_image()
	var r := img.get_used_rect()
	var side := maxi(r.size.x, r.size.y) + 2
	var c := r.get_center()
	var region := Rect2i(c - Vector2i(side, side) / 2, Vector2i(side, side))
	var at := AtlasTexture.new()
	at.atlas = t
	at.region = Rect2(region)
	return at


## Unit portrait in its own element colours.
static func unit_of(u: Dictionary) -> Texture2D:
	var key := "pu:%s:%s" % [u.get("type", "paysan"), u.get("element", "feu")]
	if not _cache.has(key):
		_cache[key] = portrait(char3d(u.get("type", "paysan"), u.get("element", "feu"), "idle", 0))
	return _cache[key]


static func unit(type: String, _frame: int = 0) -> Texture2D:
	return tex("units/" + type)


static func enemy(type: String, _frame: int = 0) -> Texture2D:
	return tex("enemies/" + type)


static func structure(type: String, tier: int) -> Texture2D:
	return tex("structures/%s_%d" % [type, tier])


static func resource(r: String) -> Texture2D:
	if r == "coins":
		return tex("icons/coin")
	return tex("res/" + r)


static func icon(n: String) -> Texture2D:
	return tex("icons/" + n)


static func element(e: String) -> Texture2D:
	return tex("icons/elem_" + e)


static func item(it: Dictionary) -> Texture2D:
	if it.get("kind", "") == "unique":
		return tex("items/" + it["key"])
	return tex("items/%s_%d" % [it["key"], it.get("tier", 1)])


## Texture for a forge recipe (kind = equip / structure / unique).
static func recipe(kind: String, key: String, tier: int) -> Texture2D:
	match kind:
		"unique":
			return tex("items/" + key)
		"structure":
			return structure(key, tier)
	return tex("items/%s_%d" % [key, tier])


## Draws `t` centred on `center` at an integer scale.
static func draw(ci: CanvasItem, t: Texture2D, center: Vector2, scale: float = SCALE,
		modulate: Color = Color.WHITE, flip: bool = false) -> void:
	if t == null:
		return
	var sz := t.get_size() * scale
	var origin := (center - sz / 2.0).round()
	if flip:
		ci.draw_set_transform_matrix(base_xform * Transform2D(0.0, Vector2(-1, 1), 0.0, origin + Vector2(sz.x, 0)))
		ci.draw_texture_rect(t, Rect2(Vector2.ZERO, sz), false, modulate)
		ci.draw_set_transform_matrix(base_xform)
	else:
		ci.draw_texture_rect(t, Rect2(origin, sz), false, modulate)


static func draw_rotated(ci: CanvasItem, t: Texture2D, center: Vector2, angle: float, scale: float = 3.0,
		modulate: Color = Color.WHITE) -> void:
	ci.draw_set_transform_matrix(base_xform * Transform2D(angle, Vector2(scale, scale), 0.0, center))
	ci.draw_texture(t, -t.get_size() / 2.0, modulate)
	ci.draw_set_transform_matrix(base_xform)


## TextureRect showing a sprite scaled up to `px` pixels (nearest filtering is inherited from Main).
static func rect(t: Texture2D, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
