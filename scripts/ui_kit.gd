class_name UIKit
extends RefCounted
## Cozy theme + small widget factory used by every screen.

const CREAM := Color("#fff4e0")
const CREAM_D := Color("#f3e2c4")
const WOOD := Color("#8a5a3a")
const WOOD_D := Color("#5e3a22")
const INK := Color("#4a2e1e")
const INK_SOFT := Color("#7a5a44")
const GOLD := Color("#e0a400")
const GREEN := Color("#5c9e3f")
const RED := Color("#c0504d")
const PURPLE := Color("#7a5cc7")
const BLUE := Color("#3d7bd9")

static var _tex_cache := {}
static var _fonts := {}


## The game's own pixel font (tools/gen_font.py). Falls back to Godot's font if missing.
static func font(bold := false) -> Font:
	var key := "bold" if bold else "regular"
	if not _fonts.has(key):
		var path := "res://assets/fonts/flora_pixel_bold.ttf" if bold else "res://assets/fonts/flora_pixel.ttf"
		var f: Font = load(path) if ResourceLoader.exists(path) else null
		if f is FontFile:
			var ff := f as FontFile
			ff.hinting = TextServer.HINTING_NONE
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_fonts[key] = f if f != null else ThemeDB.fallback_font
	return _fonts[key]


## Clean font for body text, numbers and buttons. Uses the operating system's UI font
## (Segoe UI on Windows) so small text stays sharp at any window size; nothing is bundled.
static func text_font(bold := false) -> Font:
	var key := "text_bold" if bold else "text"
	if not _fonts.has(key):
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Helvetica Neue", "Ubuntu", "Noto Sans", "DejaVu Sans", "Arial", "sans-serif"])
		sf.font_weight = 700 if bold else 500
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.hinting = TextServer.HINTING_LIGHT
		sf.fallbacks = [ThemeDB.fallback_font]
		_fonts[key] = sf
	return _fonts[key]


## Pixel-font sizes snapped to multiples of 10 px (the font is 10 px per em), so every
## font pixel covers whole screen pixels and stays crisp.
static func pixel_size(size: int) -> int:
	return maxi(20, roundi(size / 10.0) * 10)


static func italic() -> Font:
	if not _fonts.has("italic"):
		var v := FontVariation.new()
		v.base_font = text_font()
		v.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		_fonts["italic"] = v
	return _fonts["italic"]


static func tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


## The Palette autoload (dark theme), or null when it is not running (e.g. some tests).
static func pal() -> Node:
	var ml := Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null("Palette") if ml is SceneTree else null


static func set_rich(r: RichTextLabel, text: String) -> void:
	var p := pal()
	if p:
		p.set_rich(r, text)
	elif r.text != text:
		r.text = text


static func set_color(c: Control, name: String, color: Color) -> void:
	var p := pal()
	if p:
		p.set_color(c, name, color)
	else:
		c.add_theme_color_override(name, color)


static func box(bg: Color, border: Color = WOOD, bw: int = 3, radius: int = 12, shadow := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if shadow:
		s.shadow_color = Color(0.25, 0.12, 0.05, 0.28)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 3)
	return s


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = text_font()
	t.default_font_size = 16
	t.set_font("font", "Button", text_font(true))
	t.set_font("bold_font", "RichTextLabel", text_font(true))
	t.set_font("italics_font", "RichTextLabel", italic())
	t.set_font("bold_italics_font", "RichTextLabel", text_font(true))
	t.set_font("font", "TabContainer", font(true))
	t.set_font_size("font_size", "TabContainer", 20)

	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_stylebox("panel", "PanelContainer", box(CREAM))
	t.set_stylebox("panel", "Panel", box(CREAM))

	var bn := box(Color("#f7d9a8"), WOOD, 2, 10)
	bn.shadow_size = 2
	var bh := box(Color("#ffe8c2"), WOOD, 2, 10)
	bh.shadow_size = 3
	var bp := box(Color("#e9c48c"), WOOD_D, 2, 10, false)
	var bd := box(Color("#ece3d4"), Color("#b9a891"), 2, 10, false)
	var bf := box(Color(0, 0, 0, 0), Color("#ffcc4d"), 2, 10, false)
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("hover_pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	t.set_stylebox("focus", "Button", bf)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("#a89a8a"))

	var pb_bg := box(Color("#e6d5b8"), WOOD, 1, 6, false)
	pb_bg.set_content_margin_all(0)
	var pb_fill := box(GREEN, Color(0, 0, 0, 0), 0, 6, false)
	pb_fill.set_content_margin_all(0)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)
	t.set_color("font_color", "ProgressBar", INK)

	var tip := box(Color("#3b2a20"), Color("#ffcc4d"), 2, 8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	# dropdown lists (OptionButton popups): same paper look as the rest of the UI
	var pm := box(CREAM, WOOD, 2, 8, false)
	pm.set_content_margin_all(6)
	t.set_stylebox("panel", "PopupMenu", pm)
	var pmh := box(Color("#ffe9b8"), GOLD, 2, 6, false)
	pmh.set_content_margin_all(2)
	t.set_stylebox("hover", "PopupMenu", pmh)
	for nm in ["font_color", "font_hover_color", "font_accelerator_color", "font_separator_color"]:
		t.set_color(nm, "PopupMenu", INK)
	t.set_color("font_disabled_color", "PopupMenu", Color("#a89a8a"))
	t.set_font("font", "PopupMenu", text_font())
	t.set_font_size("font_size", "PopupMenu", 16)
	t.set_color("font_color", "TooltipLabel", Color.WHITE)

	t.set_stylebox("panel", "TabContainer", box(CREAM, WOOD, 3, 12))
	t.set_stylebox("tab_selected", "TabContainer", box(CREAM, WOOD, 3, 8, false))
	t.set_stylebox("tab_unselected", "TabContainer", box(CREAM_D, WOOD, 2, 8, false))
	t.set_stylebox("tab_hovered", "TabContainer", box(Color("#ffe8c2"), WOOD, 2, 8, false))
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_color("font_unselected_color", "TabContainer", INK_SOFT)
	t.set_color("font_hovered_color", "TabContainer", INK)

	var grab := box(GOLD, WOOD, 2, 8, false)
	t.set_stylebox("slider", "HSlider", box(Color("#e6d5b8"), WOOD, 1, 4, false))
	t.set_stylebox("grabber_area", "HSlider", box(GREEN, Color(0, 0, 0, 0), 0, 4, false))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(GREEN, Color(0, 0, 0, 0), 0, 4, false))
	return t


static func label(text: String, size := 16, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func title(text: String, size := 22, color := WOOD_D) -> Label:
	var l := label(text, pixel_size(size), color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", font(true))
	return l


static func rich(text: String = "", size := 16) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = text
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func icon(path: String, size := Vector2(32, 32)) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(path)
	r.custom_minimum_size = size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func button(text: String, min_size := Vector2(0, 40), font_size := 16) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	return b


static func panel(bg := CREAM, border := WOOD) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border))
	return p


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Full-screen dimmed overlay with a centred panel. Returns [overlay, content_vbox].
static func modal(parent: Control, w: float, h: float, heading: String) -> Array:
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.06, 0.04, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)
	var p := panel()
	p.position = Vector2((1600 - w) / 2.0, (900 - h) / 2.0)
	p.size = Vector2(w, h)
	p.custom_minimum_size = Vector2(w, h)
	ov.add_child(p)
	var v := vbox(10)
	p.add_child(v)
	if heading != "":
		v.add_child(title(heading, 28))
	parent.add_child(ov)
	return [ov, v, p]
