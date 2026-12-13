extends Node
## Dark theme (autoload "Palette").
##
## The UI is written with a light "paper & ink" palette. When the dark theme is on, every
## Control under a node tagged with the meta "palette_root" is converted at runtime:
## pale surfaces become dark, dark ink becomes light, bright accents stay bright.
## Subtrees tagged "palette_skip" (garden, sprites, tooltip, floating text) are left alone,
## and nodes tagged "palette_night" get a night tint.

var dark := false

const COLOR_NAMES := ["font_color", "default_color", "font_hover_color", "font_pressed_color",
	"font_focus_color", "font_hover_pressed_color", "font_disabled_color", "font_outline_color",
	"font_selected_color", "font_unselected_color", "font_hovered_color"]
const BOX_NAMES := ["panel", "normal", "hover", "pressed", "hover_pressed", "disabled", "focus",
	"background", "fill", "tab_selected", "tab_unselected", "tab_hovered", "slider",
	"grabber_area", "grabber_area_highlight"]
const NIGHT_TINT := Color(0.46, 0.44, 0.6)

var _tracked: Array[Control] = []
var _bb := RegEx.new()


func _ready() -> void:
	# run after every screen's _process, so a light colour set this frame is converted
	# before the frame is drawn (otherwise it flashes for one frame)
	process_priority = 1000
	_bb.compile("\\[color=#([0-9a-fA-F]{6})\\]")
	dark = SaveManager.dark_theme or "--dark" in OS.get_cmdline_user_args()
	get_tree().node_added.connect(_on_node_added)


## Light-palette colour -> dark-palette colour (identity when the dark theme is off).
func col(c: Color) -> Color:
	if not dark:
		return c
	var l := c.ok_hsl_l
	if c.v >= 0.8 and c.s < 0.45:
		# paper, cream and pale fills -> warm dark surfaces
		return Color.from_ok_hsl(c.ok_hsl_h, c.ok_hsl_s * 0.55, 0.2 + (1.0 - l) * 0.9, c.a)
	if c.v < 0.62:
		# ink, wood and deep accents -> light text and borders
		return Color.from_ok_hsl(c.ok_hsl_h, minf(c.ok_hsl_s, 0.75), maxf(l, 0.95 - l * 0.6), c.a)
	# bright accents (gold, green, red...) stay, but never too dark to read
	return Color.from_ok_hsl(c.ok_hsl_h, c.ok_hsl_s, maxf(l, 0.66), c.a)


## Sets a RichTextLabel's BBCode only when it changed, already in the active palette.
func set_rich(r: RichTextLabel, text: String) -> void:
	var t := map_bbcode(text)
	if r.text != t:
		r.text = t
	r.set_meta("pc_text", t)


## Sets a colour override only when it changed, already in the active palette.
func set_color(c: Control, name: String, color: Color) -> void:
	var m := col(color)
	if not c.has_theme_color_override(name) or c.get_theme_color(name) != m:
		c.add_theme_color_override(name, m)
	c.set_meta("pc_" + name, m)


func map_bbcode(text: String) -> String:
	if not dark or not text.contains("[color=#"):
		return text
	var out := ""
	var last := 0
	for m in _bb.search_all(text):
		out += text.substr(last, m.get_start() - last)
		out += "[color=#%s]" % col(Color("#" + m.get_string(1))).to_html(false)
		last = m.get_end()
	return out + text.substr(last)


func _on_node_added(n: Node) -> void:
	if not dark or not n is Control:
		return
	if n is TabBar and _inside_tab_container(n):
		return   # its colours are copied from the (already converted) TabContainer
	var root: Node = null
	var p: Node = n
	while p != null:
		if p is Window and p != get_tree().root:
			return   # popups (OptionButton lists...) are styled by the converted theme instead;
			         # their internal nodes use the engine's shared default styleboxes
		if p.has_meta("palette_skip"):
			return
		if p.has_meta("palette_root"):
			root = p
			break
		p = p.get_parent()
	if root == null:
		return
	_tracked.append(n)
	_apply_now.call_deferred(n)   # same frame, after the builder has set its colours


func _inside_tab_container(n: Node) -> bool:
	var p := n.get_parent()
	for i in 3:
		if p == null:
			return false
		if p is TabContainer:
			return true
		p = p.get_parent()
	return false


## Call at the start of a screen's _ready(), before building its children.
func register_root(n: Control) -> void:
	n.set_meta("palette_root", true)
	if dark and not _tracked.has(n):
		_tracked.append(n)


func _process(_delta: float) -> void:
	if not dark:
		return
	for i in range(_tracked.size() - 1, -1, -1):
		var c := _tracked[i]
		if not is_instance_valid(c) or not c.is_inside_tree():
			_tracked.remove_at(i)
			continue
		_apply(c)


func _apply_now(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree():
		_apply(c)


func _apply(c: Control) -> void:
	if c.theme != null and not c.theme.has_meta("palette_done"):
		_map_theme(c.theme)
	if c.has_meta("palette_night") and c.modulate != NIGHT_TINT:
		c.modulate = NIGHT_TINT
	for nm: String in COLOR_NAMES:
		if c.has_theme_color_override(nm):
			var cur := c.get_theme_color(nm)
			var key: String = "pc_" + nm
			if not c.has_meta(key) or cur != c.get_meta(key):
				var m := col(cur)
				c.add_theme_color_override(nm, m)
				c.set_meta(key, m)
	for nm: String in BOX_NAMES:
		if c.has_theme_stylebox_override(nm):
			_map_box(c.get_theme_stylebox(nm))
	if c is RichTextLabel:
		var r := c as RichTextLabel
		if r.text != str(r.get_meta("pc_text", "")):
			r.text = map_bbcode(r.text)
			r.set_meta("pc_text", r.text)


func _map_box(sb: StyleBox) -> void:
	if not dark:
		return
	if sb is StyleBoxFlat and not sb.has_meta("palette_done"):
		var f := sb as StyleBoxFlat
		f.bg_color = col(f.bg_color)
		f.border_color = col(f.border_color)
		f.set_meta("palette_done", true)


func _map_theme(th: Theme) -> void:
	th.set_meta("palette_done", true)
	for type in th.get_type_list():
		for nm in th.get_color_list(type):
			th.set_color(nm, type, col(th.get_color(nm, type)))
		for nm in th.get_stylebox_list(type):
			_map_box(th.get_stylebox(nm, type))
