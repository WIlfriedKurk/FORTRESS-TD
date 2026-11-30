extends Control
## Roue des éléments: Feu -> Bois -> Vent -> Feu (each arrow = "bat", x1.5 damage; the other way x0.7).
## `highlight` pulses one element (e.g. the next wave's) and the wheel suggests its counter.

const POS := {"feu": -PI / 2.0, "bois": PI / 6.0, "vent": 5.0 * PI / 6.0}
var highlight := ""
var time := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(230, 190)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "Roue des éléments\nFeu brûle le Bois, le Bois brise le Vent, le Vent souffle le Feu.\nAvantage : dégâts x1.5 - désavantage : x0.7.\nVaut pour tes unités ET pour les ennemis."


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _point(e: String, r: float) -> Vector2:
	var c := Vector2(size.x / 2.0, 92)
	return c + Vector2(cos(POS[e]), sin(POS[e])) * r


func _draw() -> void:
	var c := Vector2(size.x / 2.0, 92)
	draw_circle(c, 70, UI.OUTLINE)
	draw_circle(c, 66, Color("#3a2618"))
	draw_circle(c, 40, Color("#2a1a10"))
	# Arrows: from each element to the one it beats (dotted pixel arc).
	for a in Data.ELEMENT_BEATS:
		var b: String = Data.ELEMENT_BEATS[a]
		var a0: float = POS[a]
		var a1: float = POS[b]
		if a1 < a0:
			a1 += TAU
		var col: Color = Data.ELEMENTS[a]["color"]
		var steps := 12
		for i in range(2, steps - 1):
			var t := a0 + (a1 - a0) * i / steps
			var p := c + Vector2(cos(t), sin(t)) * 53.0
			var s := 6.0 if i < steps - 2 else 9.0
			draw_rect(Rect2((p - Vector2(s, s) / 2.0).round(), Vector2(s, s)), col.lightened(0.15))
	UI.draw_text(self, c + Vector2(-30, -2), "x1.5", 16, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 60)
	UI.draw_text(self, c + Vector2(-30, 16), "bat", 12, UI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 60)
	for e in POS:
		var p := _point(e, 53.0)
		var hl: bool = e == highlight
		var r := 22.0 + (3.0 * sin(time * 6.0) if hl else 0.0)
		if hl:
			draw_circle(p, r + 8, Color(1, 0.85, 0.3, 0.45))
		draw_circle(p, r + 3, UI.OUTLINE)
		draw_circle(p, r, Data.ELEMENTS[e]["color"].darkened(0.35))
		Art.draw(self, Art.element(e), p, 4.0)
	if highlight != "":
		var counter := Data.counter_of(highlight)
		UI.draw_text(self, Vector2(0, 182), "Prochaine vague : %s  -  envoie du %s" % [Data.ELEMENTS[highlight]["name"],
			Data.ELEMENTS[counter]["name"]], 12, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
