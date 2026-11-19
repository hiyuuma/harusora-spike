extends RefCounted
## 共通のUI部品とスタイル。すべてコードから生成する。

const INK := Color("24324a")
const INK_SOFT := Color("5b6b86")
const SKY := Color("3fa9f5")
const SKY_DEEP := Color("1f6fc2")
const PINK := Color("ff6fa3")
const ORANGE := Color("ff9a3c")
const MINT := Color("3fb8af")
const GOLD := Color("f4b942")
const PAPER := Color(1, 1, 1, 0.92)
const PAPER_DIM := Color(0.96, 0.98, 1.0, 0.86)

static var _tex_cache: Dictionary = {}

static func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[path] = t
	return t

static func box(bg: Color, radius: int = 16, border: Color = Color(0, 0, 0, 0), border_w: int = 0, shadow: bool = false, pad: Vector4 = Vector4(14, 10, 14, 10)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	if shadow:
		sb.shadow_color = Color(0.08, 0.16, 0.3, 0.28)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	sb.anti_aliasing = true
	return sb

static func panel(bg: Color = PAPER, radius: int = 18, shadow: bool = true, pad: Vector4 = Vector4(16, 12, 16, 12)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, Color(1, 1, 1, 0.55), 2, shadow, pad))
	return p

static func label(text: String, size: int = 20, color: Color = INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap_label(text: String, size: int = 20, color: Color = INK) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func style_button(b: Button, base: Color = SKY, text_color: Color = Color.WHITE, size: int = 22, radius: int = 14) -> void:
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", text_color)
	b.add_theme_color_override("font_hover_color", text_color)
	b.add_theme_color_override("font_pressed_color", text_color)
	b.add_theme_color_override("font_focus_color", text_color)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.7))
	var n := box(base, radius, base.lightened(0.35), 2, true, Vector4(18, 10, 18, 12))
	var h := box(base.lightened(0.12), radius, Color.WHITE, 2, true, Vector4(18, 10, 18, 12))
	var p := box(base.darkened(0.12), radius, base.lightened(0.2), 2, false, Vector4(18, 12, 18, 10))
	var d := box(Color(0.62, 0.68, 0.76, 0.85), radius, Color(1, 1, 1, 0.3), 2, false, Vector4(18, 10, 18, 12))
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), radius, Color("ffe066"), 3, false))
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func button(text: String, base: Color = SKY, size: int = 22, min_size: Vector2 = Vector2(0, 52)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	style_button(b, base, Color.WHITE, size)
	return b

static func flat_button(text: String, size: int = 20, min_size: Vector2 = Vector2(0, 44)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	style_button(b, Color(1, 1, 1, 0.9), INK, size)
	b.add_theme_color_override("font_hover_color", SKY_DEEP)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.5, 0.6, 0.7))
	b.add_theme_stylebox_override("normal", box(Color(1, 1, 1, 0.88), 14, Color(0.75, 0.86, 0.97), 2, false, Vector4(16, 8, 16, 8)))
	b.add_theme_stylebox_override("hover", box(Color("e8f4ff"), 14, SKY, 2, false, Vector4(16, 8, 16, 8)))
	b.add_theme_stylebox_override("pressed", box(Color("d3e9fc"), 14, SKY_DEEP, 2, false, Vector4(16, 8, 16, 8)))
	b.add_theme_stylebox_override("disabled", box(Color(0.9, 0.93, 0.96, 0.7), 14, Color(0.8, 0.85, 0.9), 2, false, Vector4(16, 8, 16, 8)))
	return b

static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func margin(child: Control, l: int = 16, t: int = 16, r: int = 16, b: int = 16) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(child)
	return m

static func spacer(w: int = 0, h: int = 0, expand: bool = false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func face(id: String, size: int = 64, ring: Color = Color(0, 0, 0, 0)) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(size, size)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bgp := Panel.new()
	bgp.set_anchors_preset(Control.PRESET_FULL_RECT)
	bgp.add_theme_stylebox_override("panel", box(Color(1, 1, 1, 0.95), int(size / 2.0), ring if ring.a > 0.0 else Color(0.8, 0.88, 0.97), 3, false, Vector4(0, 0, 0, 0)))
	bgp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bgp)
	var path: String = "res://assets/characters/%s/%s_face.webp" % [id, id]
	var t: Texture2D = tex(path)
	if t != null:
		var tr := TextureRect.new()
		tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		var inset: float = 4.0
		tr.offset_left = inset
		tr.offset_top = inset
		tr.offset_right = -inset
		tr.offset_bottom = -inset
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
	return holder

static func chip(text: String, color: Color, size: int = 16, text_color: Color = Color.WHITE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, 999, Color(0, 0, 0, 0), 0, false, Vector4(12, 3, 12, 3)))
	var l := label(text, size, text_color)
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func fade_in(node: CanvasItem, dur: float = 0.25) -> void:
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 1.0, dur)

static func pop(node: Control, dur: float = 0.25) -> void:
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(0.86, 0.86)
	node.modulate.a = 0.0
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, dur * 0.7)

static func clear(container: Node) -> void:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()

static func make_bg(path: String, dim: float = 0.0) -> Control:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = tex(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.name = "Tex"
	holder.add_child(tr)
	if dim > 0.0:
		var cr := ColorRect.new()
		cr.color = Color(0.05, 0.1, 0.2, dim)
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(cr)
	return holder

## 能力値バー(0-100)。ランク文字付き。
static func stat_row(key_name: String, value: float, color: Color, delta: float = 0.0, compact: bool = false) -> Control:
	var Chars = load("res://scripts/data/chars.gd")
	var row := hbox(8)
	var nm := label(key_name, 15 if compact else 17, INK_SOFT)
	nm.custom_minimum_size = Vector2(76 if compact else 88, 0)
	row.add_child(nm)
	var bar := StatBar.new()
	bar.value = value
	bar.color = color
	bar.custom_minimum_size = Vector2(110 if compact else 160, 16)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var rk: String = Chars.rank_letter(value)
	var rl := label(rk, 17, Chars.rank_color(rk))
	rl.custom_minimum_size = Vector2(18, 0)
	row.add_child(rl)
	var vl := label("%d" % int(round(value)), 17, INK)
	vl.custom_minimum_size = Vector2(30, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(vl)
	if delta > 0.05:
		row.add_child(label("+%.1f" % delta, 15, Color("e0457b")))
	return row

class StatBar extends Control:
	var value := 0.0
	var color := Color.SKY_BLUE
	var max_value := 100.0
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.86, 0.9, 0.96), true)
		var w: float = clampf(value / max_value, 0.0, 1.0) * size.x
		if w > 0.0:
			draw_rect(Rect2(0, 0, w, size.y), color, true)
			draw_rect(Rect2(0, 0, w, size.y * 0.4), Color(1, 1, 1, 0.28), true)
		for i in range(1, 10):
			var x: float = size.x * float(i) / 10.0
			draw_line(Vector2(x, size.y * 0.65), Vector2(x, size.y), Color(1, 1, 1, 0.55), 1.0)

## 絆ゲージ: 小さな丸が並ぶ。100を10段階。
class BondMeter extends Control:
	var value := 0.0
	var color := Color("ff6fa3")
	func _draw() -> void:
		var n := 10
		var gap := 3.0
		var w: float = (size.x - gap * float(n - 1)) / float(n)
		for i in n:
			var x: float = float(i) * (w + gap)
			var filled: float = clampf((value - float(i) * 10.0) / 10.0, 0.0, 1.0)
			draw_rect(Rect2(x, 0, w, size.y), Color(0.86, 0.9, 0.96), true)
			if filled > 0.0:
				draw_rect(Rect2(x, 0, w * filled, size.y), color, true)

static func bond_meter(value: float, w: int = 140, h: int = 10, color: Color = PINK) -> Control:
	var m := BondMeter.new()
	m.value = value
	m.color = color
	m.custom_minimum_size = Vector2(w, h)
	return m
