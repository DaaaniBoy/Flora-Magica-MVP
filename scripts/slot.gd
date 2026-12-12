class_name GardenSlot
extends Control
## One square of the garden: soil patch, vase, flower (3 growth stages), pest, highlights.

signal pressed(idx: int)
signal hovered(idx: int)
signal unhovered(idx: int)

var idx := 0
var slot_size := 180.0
var highlight := Color(0, 0, 0, 0)   # aura / placement preview colour
var marker := ""                     # small text drawn in the corner of highlighted cells

var _vase: TextureRect
var _flower: TextureRect
var _pest: TextureRect
var _bar: ProgressBar
var _time: Label
var _marker_lbl: Label
var _cur_type := -2
var _cur_stage := -1
var _has_vase := false
var _is_ready := false
var _pest_on := false
var _hover := false
var _t := 0.0


func setup(i: int, s: float) -> void:
	idx = i
	slot_size = s
	custom_minimum_size = Vector2(s, s)
	size = Vector2(s, s)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var d := s * 0.95
	var vy := s - d * 0.97
	_vase = _sprite(UIKit.tex("res://assets/sprites/vase.png"), Vector2((s - d) / 2.0, vy), d)
	_flower = _sprite(null, Vector2((s - d) / 2.0, vy - d * 0.0625), d)
	_pest = _sprite(UIKit.tex("res://assets/sprites/pest.png"), Vector2(s * 0.5 - s * 0.17, s * 0.28), s * 0.34)
	_pest.visible = false
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.position = Vector2(s * 0.16, s - 12)
	_bar.size = Vector2(s * 0.68, 8)
	_bar.custom_minimum_size = Vector2(0, 8)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_time = UIKit.label("", 13 if s < 130 else 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_time.add_theme_constant_override("outline_size", 5)
	_time.add_theme_color_override("font_outline_color", Color("#3b2a20"))
	_time.position = Vector2(0, 4)
	_time.size = Vector2(s, 20)
	add_child(_time)
	_marker_lbl = UIKit.label("", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_marker_lbl.add_theme_constant_override("outline_size", 6)
	_marker_lbl.add_theme_color_override("font_outline_color", Color("#3b2a20"))
	_marker_lbl.position = Vector2(0, s * 0.5 - 12)
	_marker_lbl.size = Vector2(s, 24)
	_marker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker_lbl.visible = false
	add_child(_marker_lbl)
	mouse_entered.connect(func(): _hover = true; hovered.emit(idx); queue_redraw())
	mouse_exited.connect(func(): _hover = false; unhovered.emit(idx); queue_redraw())


func _sprite(t: Texture2D, pos: Vector2, d: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.position = pos
	r.size = Vector2(d, d)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.pivot_offset = Vector2(d / 2.0, d)
	add_child(r)
	return r


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(idx)
		accept_event()


## Sync visuals with the model cell. `time_left` is real seconds until bloom.
func refresh(cell: Dictionary, time_left: float) -> void:
	var t: int = cell["type"]
	var has_vase: bool = cell["vase"]
	var growth: float = cell["growth"]
	if has_vase != _has_vase:
		_has_vase = has_vase
		_vase.visible = has_vase
		queue_redraw()
	var stage := 0
	if t >= 0:
		stage = 1 if growth < 0.34 else (2 if growth < 0.67 else 3)
	if t != _cur_type or stage != _cur_stage:
		if t >= 0 and _cur_type == t and stage > _cur_stage:
			_pop(_flower)
		_cur_type = t
		_cur_stage = stage
		_flower.texture = UIKit.tex(FM.sprite_path(t, stage)) if t >= 0 else null
	var ready := t >= 0 and growth >= 1.0
	if ready != _is_ready:
		_is_ready = ready
		queue_redraw()
	var pest_on: bool = t >= 0 and cell["pest"] >= 0.0
	if pest_on != _pest_on:
		_pest_on = pest_on
		_pest.visible = pest_on
		_flower.modulate = Color("#c9a6e0") if pest_on else Color.WHITE
		queue_redraw()
	_bar.visible = t >= 0 and not ready
	_bar.value = growth
	if t < 0:
		_time.text = ""
	elif pest_on:
		_time.text = "PEST! %.0fs" % cell["pest"]
		_time.add_theme_color_override("font_color", Color("#e7b3ff"))
	elif ready:
		_time.text = "HARVEST!"
		_time.add_theme_color_override("font_color", Color("#ffe066"))
	else:
		_time.text = FM.fmt_time(time_left)
		_time.add_theme_color_override("font_color", Color.WHITE)


func _pop(node: Control) -> void:
	var tw := create_tween()
	node.scale = Vector2(1.15, 0.85)
	tw.tween_property(node, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func squish() -> void:
	var tw := create_tween()
	_flower.scale = Vector2(1.12, 0.88)
	tw.tween_property(_flower, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_highlight(c: Color, m := "") -> void:
	if c != highlight or m != marker:
		highlight = c
		marker = m
		_marker_lbl.text = m
		_marker_lbl.visible = m != "" and c.a > 0.0
		_marker_lbl.add_theme_color_override("font_color", c.lightened(0.3))
		queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _is_ready:
		_flower.rotation = sin(_t * 3.0) * 0.04
		queue_redraw()
	elif _flower.rotation != 0.0:
		_flower.rotation = 0.0
	if _pest_on:
		_pest.position.x = slot_size * 0.33 + sin(_t * 6.0) * slot_size * 0.05
		_pest.rotation = sin(_t * 9.0) * 0.2
		_pest.pivot_offset = _pest.size / 2.0


func _draw() -> void:
	var s := slot_size
	var r := Rect2(Vector2(3, 3), Vector2(s - 6, s - 6))
	var soil := StyleBoxFlat.new()
	soil.set_corner_radius_all(14)
	if _has_vase:
		soil.bg_color = Color("#7a5636")
		soil.border_color = Color("#5e4029")
		soil.set_border_width_all(3)
	else:
		soil.bg_color = Color(0.36, 0.25, 0.16, 0.45)
		soil.border_color = Color(0.36, 0.25, 0.16, 0.6)
		soil.set_border_width_all(2)
	draw_style_box(soil, r)
	if _has_vase:
		# little soil speckles
		var rng := RandomNumberGenerator.new()
		rng.seed = idx * 977 + 3
		for k in 14:
			var p := Vector2(rng.randf_range(10, s - 10), rng.randf_range(10, s - 10))
			draw_rect(Rect2(p, Vector2(3, 3)), Color("#6b4a2f"))
	else:
		var c := Color(1, 1, 1, 0.25)
		draw_line(Vector2(s / 2 - 10, s / 2), Vector2(s / 2 + 10, s / 2), c, 3)
		draw_line(Vector2(s / 2, s / 2 - 10), Vector2(s / 2, s / 2 + 10), c, 3)
	if _is_ready:
		var a := 0.35 + 0.15 * sin(_t * 4.0)
		draw_circle(Vector2(s / 2, s * 0.42), s * 0.36, Color(1.0, 0.86, 0.3, a))
		for k in 4:
			var ang := _t * 1.5 + k * PI / 2.0
			var p := Vector2(s / 2, s * 0.42) + Vector2(cos(ang), sin(ang)) * s * 0.34
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("#fff6a8"))
	if _pest_on:
		draw_circle(Vector2(s / 2, s * 0.45), s * 0.4, Color(0.55, 0.2, 0.75, 0.22))
	if highlight.a > 0.0:
		var hb := StyleBoxFlat.new()
		hb.set_corner_radius_all(14)
		hb.bg_color = Color(highlight.r, highlight.g, highlight.b, highlight.a * 0.35)
		hb.border_color = highlight
		hb.set_border_width_all(4)
		draw_style_box(hb, r)
	if _hover:
		var hv := StyleBoxFlat.new()
		hv.set_corner_radius_all(14)
		hv.draw_center = false
		hv.border_color = Color(1, 1, 1, 0.8)
		hv.set_border_width_all(3)
		draw_style_box(hv, r)
