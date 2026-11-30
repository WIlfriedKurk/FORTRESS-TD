class_name UI
## Wood / fantasy UI kit built from the generated pixel textures (assets/sprites/ui).

const BG := Color("#1a120c")
const PANEL := Color("#8a5a32")          # wood panel
const PANEL_DARK := Color("#1f1c2c")     # dark inset panel (any very dark colour maps to it)
const PANEL_LIGHT := Color("#4a4462")    # plain wood button
const ACCENT := Color("#f4c440")         # gold button / highlight text
const TEXT := Color("#f6ecd2")
const TEXT_DIM := Color("#dcc79c")
const GOOD := Color("#9be07a")
const BAD := Color("#ff8a6a")
const OUTLINE := Color("#1a1020")
const GRASS := Color("#6aa84f")
const ROAD := Color("#c8a878")


static var _font: Font
static var _title_font: Font


## Body text: Alegreya Sans Bold (SIL OFL, assets/fonts), readable at small sizes on wood.
static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/AlegreyaSans-Bold.ttf")
	return _font


## Big titles keep the pixel font (Pixelify Sans, SIL OFL).
static func title_font() -> Font:
	if _title_font == null:
		var v := FontVariation.new()
		v.base_font = load("res://assets/fonts/PixelifySans.ttf")
		var ts := TextServerManager.get_primary_interface()
		v.variation_opentype = {ts.name_to_tag("wght"): 550}
		v.opentype_features = {ts.name_to_tag("liga"): 0, ts.name_to_tag("clig"): 0}
		_title_font = v
	return _title_font


static func tex_box(name: String, margin: int, content: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = Art.tex("ui/" + name)
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.content_margin_left = content
	sb.content_margin_right = content
	sb.content_margin_top = content
	sb.content_margin_bottom = content
	return sb


## Flat pixel box (no rounded corners), used for bars and small backgrounds.
static func box(color: Color, _radius: int = 0, border: Color = Color.TRANSPARENT, margin: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(3)
	sb.set_content_margin_all(margin)
	return sb


static func wood(dark: bool = false, margin: int = 14) -> StyleBoxTexture:
	return tex_box("panel_dark" if dark else "panel_wood", 12, margin)


static func panel(color: Color = PANEL, _border: Color = Color.TRANSPARENT, margin: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", wood(color.get_luminance() < 0.13, margin))
	return p


static func label(text: String, size: int = 16, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", 4 if size < 24 else 7)
	if size >= 24:
		l.add_theme_font_override("font", title_font())
	l.horizontal_alignment = align
	return l


static func _style_button(b: Button, color: Color, size: int) -> void:
	var gold := color.is_equal_approx(ACCENT)
	var kind := "gold" if gold else "wood"
	var tint := Color.WHITE
	if not gold and color.s > 0.25 and not color.is_equal_approx(PANEL_LIGHT):
		tint = Color.WHITE.lerp(color.lightened(0.35), 0.5)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := tex_box("btn_%s_%s" % [kind, state], 9, 10)
		sb.content_margin_top = 7
		sb.content_margin_bottom = 9
		sb.modulate_color = tint
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", size)
	var fg := Color("#3a2408") if gold else TEXT
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.5))
	if not gold:
		b.add_theme_color_override("font_outline_color", OUTLINE)
		b.add_theme_constant_override("outline_size", 4)


static func button(text: String, callback: Callable, color: Color = PANEL_LIGHT, size: int = 16,
		enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	_style_button(b, color, size)
	b.disabled = not enabled
	b.pressed.connect(func(): Sfx.play("click"))
	b.pressed.connect(callback)
	b.mouse_entered.connect(_on_hover.bind(b))
	b.mouse_exited.connect(_bounce.bind(b, 1.0, 0.1))
	b.button_down.connect(_bounce.bind(b, 0.9, 0.05))
	b.button_up.connect(_bounce.bind(b, 1.06, 0.12))
	b.resized.connect(_center_pivot.bind(b))
	return b


static func _on_hover(b: Button) -> void:
	if is_instance_valid(b) and not b.disabled:
		Sfx.play("hover", -10.0)
		_bounce(b, 1.06, 0.1)


static func _center_pivot(c: Control) -> void:
	if is_instance_valid(c):
		c.pivot_offset = c.size / 2.0


## Springy scale animation used by every button (hover grows, press squishes).
static func _bounce(b: Control, s: float, dur: float) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	if b is BaseButton and (b as BaseButton).disabled:
		s = 1.0
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(s, s), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Button showing a sprite above a short text (cards in the combat menu, recipes...).
static func card_button(t: Texture2D, text: String, callback: Callable, selected: bool = false,
		enabled: bool = true, size: Vector2 = Vector2(132, 118), icon_px: float = 56.0) -> Button:
	var b := button("", callback, ACCENT if selected else PANEL_LIGHT, 13, enabled)
	b.custom_minimum_size = size
	var v := vbox(2)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 6
	v.offset_bottom = -6
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := Art.rect(t, icon_px)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := label(text, 12, Color("#3a2408") if selected else TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	if selected:
		l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.add_child(v)
	return b


## Inventory slot: sprite + optional count, with a tooltip.
static func slot(t: Texture2D, count: String = "", tooltip: String = "", px: float = 56.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", tex_box("slot", 9, 4))
	p.custom_minimum_size = Vector2(px + 8, px + 8)
	p.tooltip_text = tooltip
	if t:
		p.add_child(Art.rect(t, px))
	if count != "":
		var l := label(count, 14, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
	return p


static func icon_label(t: Texture2D, text: String, size: int = 16, color: Color = TEXT, icon_px: float = 24.0) -> HBoxContainer:
	var h := hbox(6)
	h.add_child(Art.rect(t, icon_px))
	var l := label(text, size, color)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


## Thin separator line.
static func divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.1, 0.06, 0.03, 0.45)
	r.custom_minimum_size = Vector2(0, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Section title: icon, gold text and a line running to the right edge.
static func header(text: String, icon: String = "", size: int = 17) -> HBoxContainer:
	var h := hbox(8)
	if icon != "":
		var ic := Art.rect(Art.tex(icon), 24)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var l := label(text, size, ACCENT)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var line := divider()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(line)
	return h


static func _flat(bg: Color, margin_h: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## Segmented tab bar: dark inset strip, flat tabs with icons, the current one on a gold plate.
## items: [[key, label, icon_path], ...]; callback receives the key.
## Segmented tab bar: dark enamelled metal with an aged-gold rim; the active tab is a wine-red plate
## with a gold underline and a soft glow. Hover lights the label up.
const TAB_BG := Color("#17131d")
const TAB_RIM := Color("#8a6a3a")
const TAB_ACTIVE := Color("#4a1c26")
const TAB_GOLD := Color("#f4c440")


static func tabs(items: Array, current: String, callback: Callable, size: int = 16, height: float = 40.0) -> PanelContainer:
	var p := PanelContainer.new()
	var strip := StyleBoxFlat.new()
	strip.bg_color = TAB_BG
	strip.border_color = TAB_RIM
	strip.set_border_width_all(2)
	strip.set_corner_radius_all(9)
	strip.set_content_margin_all(4)
	strip.shadow_color = Color(0, 0, 0, 0.45)
	strip.shadow_size = 4
	strip.shadow_offset = Vector2(0, 2)
	p.add_theme_stylebox_override("panel", strip)
	var h := hbox(3)
	p.add_child(h)
	for it in items:
		var key: String = it[0]
		var sel: bool = key == current
		var b := Button.new()
		b.text = it[1]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = height
		if it.size() > 2 and it[2] != "":
			b.icon = scaled_icon(Art.tex(it[2]), 22)
			b.add_theme_constant_override("h_separation", 8)
		b.add_theme_font_size_override("font_size", size)
		b.add_theme_color_override("font_outline_color", OUTLINE)
		b.add_theme_constant_override("outline_size", 4)
		if sel:
			var g := _tab_box(TAB_ACTIVE, true)
			for st in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(st, g)
			for k in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(k, TAB_GOLD)
		else:
			b.add_theme_stylebox_override("normal", _tab_box(Color(0, 0, 0, 0), false))
			b.add_theme_stylebox_override("hover", _tab_box(Color("#2a2234"), false))
			b.add_theme_stylebox_override("pressed", _tab_box(Color("#34283e"), false))
			b.add_theme_color_override("font_color", Color("#a89a88"))
			b.add_theme_color_override("font_hover_color", Color("#f0e6d2"))
			b.add_theme_color_override("font_pressed_color", TAB_GOLD)
			b.modulate = Color(1, 1, 1, 0.92)
			b.mouse_entered.connect(_tab_hover)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(_tab_click)
		b.pressed.connect(callback.bind(key))
		h.add_child(b)
	return p


static func _tab_box(color: Color, active: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	if active:
		sb.border_color = TAB_GOLD
		sb.border_width_bottom = 3
		sb.border_width_top = 1
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.shadow_color = Color(TAB_GOLD, 0.22)
		sb.shadow_size = 6
	return sb


## A free (non-container) layer on top of a slot/panel, so badges keep their own position and size.
static func overlay_layer(on: Control) -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(layer)
	return layer


## Next (dir 1) or previous (dir -1) entry of a tab list, wrapping around.
static func cycle(list: Array, current: String, dir: int) -> String:
	var i := list.find(current)
	return list[posmod(i + dir, list.size())]


static var _icon_cache := {}


## Pixel-crisp copy of a texture scaled to fit `px` (Button icons are drawn at native size).
static func scaled_icon(t: Texture2D, px: int) -> Texture2D:
	if t == null:
		return null
	var key := "%s:%d" % [t.get_instance_id(), px]
	if not _icon_cache.has(key):
		var img := t.get_image()
		if img.is_compressed():
			img.decompress()
		var k := float(px) / maxf(img.get_width(), img.get_height())
		img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_NEAREST)
		_icon_cache[key] = ImageTexture.create_from_image(img)
	return _icon_cache[key]


static func _tab_hover() -> void:
	Sfx.play("hover", -12.0)


static func _tab_click() -> void:
	Sfx.play("click")


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func bar(value: float, max_value: float, fill: Color, width: int = 160, height: int = 14) -> ProgressBar:
	var p := ProgressBar.new()
	p.min_value = 0
	p.max_value = max(max_value, 0.001)
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(width, height)
	p.add_theme_stylebox_override("background", box(Color("#2a1a10"), 0, OUTLINE, 0))
	var f := box(fill, 0, Color.TRANSPARENT, 0)
	f.border_color = fill.lightened(0.35)
	f.border_width_top = 3
	p.add_theme_stylebox_override("fill", f)
	return p


static func background(tile: String, tint: Color = Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Art.tex("bg/tile_" + tile)
	r.stretch_mode = TextureRect.STRETCH_TILE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


static func cost_text(cost: Dictionary, coin_cost: int = 0) -> String:
	var parts: Array = []
	for r in cost:
		parts.append("%d %s" % [cost[r], Data.RES_NAMES[r]])
	if coin_cost > 0:
		parts.append("%d pièces" % coin_cost)
	return ", ".join(parts)


## Cost as a row of icons showing "owned/needed"; green when affordable, red when missing.
static func cost_row(cost: Dictionary, coin_cost: int = 0) -> HBoxContainer:
	var h := hbox(10)
	for r in cost:
		var have: int = GS.res.get(r, 0)
		var ok: bool = have >= cost[r]
		var il := icon_label(Art.resource(r), "%d/%d" % [have, cost[r]], 13, GOOD if ok else BAD, 22)
		il.tooltip_text = "%s : tu en as %d, il en faut %d" % [Data.RES_NAMES[r], have, cost[r]]
		h.add_child(il)
	if coin_cost > 0:
		h.add_child(icon_label(Art.icon("coin"), str(coin_cost), 13, GOOD if GS.coins >= coin_cost else BAD, 22))
	return h


## Stats as icon badges: heart PV, sword ATK, bolt SPD, star MAG.
static func stat_row(stats: Dictionary, size: int = 13, icon_px: float = 18.0, keys: Array = ["hp", "atk", "spd", "mag"]) -> HBoxContainer:
	var h := hbox(8)
	var names := {"hp": "Points de vie", "atk": "Attaque", "spd": "Vitesse d'attaque", "mag": "Magie (recharge du spécial)"}
	for k in keys:
		if not stats.has(k):
			continue
		var v: float = stats[k]
		var il := icon_label(Art.icon("stat_" + k), ("+%d" if keys.size() < 4 else "%d") % roundi(v), size, TEXT, icon_px)
		il.tooltip_text = names[k]
		il.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(il)
	return h


## "Ton stock" strip: every resource with its icon and amount (plus coins).
static func resource_bar(keys: Array = [], with_coins: bool = true) -> PanelContainer:
	var p := panel(PANEL_DARK, Color.TRANSPARENT, 8)
	var h := hbox(14)
	p.add_child(h)
	h.add_child(label("Ton stock :", 14, TEXT_DIM))
	var list: Array = keys if not keys.is_empty() else Data.RES_NAMES.keys()
	for r in list:
		var il := icon_label(Art.resource(r), str(GS.res[r]), 16, TEXT, 28)
		il.tooltip_text = Data.RES_NAMES[r]
		h.add_child(il)
	if with_coins:
		h.add_child(icon_label(Art.icon("coin"), str(GS.coins), 16, ACCENT, 28))
	return p


static func stats_text(stats: Dictionary) -> String:
	var parts: Array = []
	for k in ["atk", "spd", "mag"]:
		if stats.has(k):
			parts.append("+%d %s" % [stats[k], k.to_upper()])
	return " ".join(parts)


## Text drawn on a CanvasItem with a dark outline, for labels over the pixel scenes.
static func draw_text(ci: CanvasItem, pos: Vector2, text: String, size: int, color: Color,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	var f := font()
	ci.draw_string_outline(f, pos, text, align, width, size, 5, OUTLINE)
	ci.draw_string(f, pos, text, align, width, size, color)
