extends Control
## Effects layer for the gacha: rotating light rays behind the result and sparkle bursts.

var rays_color := Color.TRANSPARENT
var rays_alpha := 0.0
var time := 0.0
var sparks: Array = []
var flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_rays(c: Color) -> void:
	rays_color = c
	var tw := create_tween()
	tw.tween_property(self, "rays_alpha", 1.0, 0.25)


func burst(c: Color, n: int, strength: float = 1.0) -> void:
	var center := size / 2.0 + Vector2(0, -20)
	for i in n:
		var a := randf() * TAU
		var sp := randf_range(120, 420) * strength
		sparks.append({"pos": center, "vel": Vector2(cos(a), sin(a)) * sp, "t": 0.0, "life": randf_range(0.5, 1.1),
			"color": c.lightened(randf() * 0.4), "size": 4.0 * randi_range(1, 3)})
	flash = 0.6 * strength


func _process(delta: float) -> void:
	time += delta
	flash = maxf(0.0, flash - delta * 1.5)
	for s in sparks.duplicate():
		s["t"] += delta
		s["pos"] += s["vel"] * delta
		s["vel"] = s["vel"] * 0.94 + Vector2(0, 240) * delta
		if s["t"] > s["life"]:
			sparks.erase(s)
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, -20)
	if rays_alpha > 0.0:
		for i in 12:
			var a := time * 0.6 + i * TAU / 12.0
			var pts := PackedVector2Array([c, c + Vector2(cos(a - 0.12), sin(a - 0.12)) * 420.0,
				c + Vector2(cos(a + 0.12), sin(a + 0.12)) * 420.0])
			draw_colored_polygon(pts, Color(rays_color, 0.16 * rays_alpha))
		draw_circle(c, 90, Color(rays_color, 0.22 * rays_alpha))
	for s in sparks:
		var al: float = 1.0 - s["t"] / s["life"]
		draw_rect(Rect2((s["pos"] as Vector2).snapped(Vector2(2, 2)), Vector2(s["size"], s["size"])), Color(s["color"], al))
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.95, 0.8, flash * 0.5))
