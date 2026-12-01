extends PanelContainer
## A looping clip of the illustrated guide (frames recorded from the game by tools/capture_guide.gd).

const FRAMES := 24
const FPS := 8.0

var clip := ""
var frames: Array = []
var view: TextureRect
var t := 0.0
var idx := 0


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.box(Color("#120e16"), 0, UI.ACCENT, 3))
	view = TextureRect.new()
	view.custom_minimum_size = Vector2(480, 270)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(view)
	for i in FRAMES:
		var path := "res://assets/guide/%s/%d.jpg" % [clip, i]
		if ResourceLoader.exists(path):
			frames.append(load(path))
	if not frames.is_empty():
		view.texture = frames[0]


func _process(delta: float) -> void:
	if frames.size() < 2:
		return
	t += delta
	if t >= 1.0 / FPS:
		t = 0.0
		idx = (idx + 1) % frames.size()
		view.texture = frames[idx]
