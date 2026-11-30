extends SceneTree
## Builds the game icon (icon.png 256 px + icon.ico with 256/64/48/32/16) from the knight render:
## a dark violet medallion with an aged-gold rim and the knight in front.
## godot --headless --path . --script res://tools/make_icon.gd

func _initialize() -> void:
	var src := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites3d/units/chevalier_feu_idle0.png"))
	src.convert(Image.FORMAT_RGBA8)
	var used := src.get_used_rect()
	var knight := src.get_region(used)
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= 124.0:
				var col := Color("#2a1e3a").lerp(Color("#120c18"), clampf(d / 124.0, 0.0, 1.0))
				if d > 110.0:
					col = Color("#c8962e") if d < 118.0 else Color("#6a4a1e")
				img.set_pixel(x, y, col)
	# Knight scaled to fit the medallion (nearest neighbour keeps it crisp).
	var k := 196.0 / maxf(knight.get_width(), knight.get_height())
	knight.resize(roundi(knight.get_width() * k), roundi(knight.get_height() * k), Image.INTERPOLATE_NEAREST)
	var at := Vector2i((size - knight.get_width()) / 2, size - 34 - knight.get_height())
	img.blend_rect(knight, Rect2i(Vector2i.ZERO, knight.get_size()), at)
	img.save_png(ProjectSettings.globalize_path("res://icon.png"))
	for s in [128, 64, 48, 32, 16]:
		var small := img.duplicate()
		small.resize(s, s, Image.INTERPOLATE_LANCZOS)
		small.save_png(ProjectSettings.globalize_path("res://build/icon_%d.png" % s))
	print("ICON ok knight=", knight.get_size())
	quit()
