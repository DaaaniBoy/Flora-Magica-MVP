extends Control
## Title screen in the style of classic handheld RPGs:
## "PRESS START" -> menu box with a cursor (CONTINUE / NEW GAME / OPTIONS),
## a save summary next to CONTINUE, a YES/NO box before overwriting a save,
## and an options box for the volumes. Keyboard (arrows, Enter/Z, Esc/X) or mouse.

const GAME_SCENE := "res://scenes/main.tscn"
const INK_GB := Color("#3b2a20")
const PAPER := Color("#fff8e8")
const CURSOR := "▶"

enum Phase { START, MENU, CONFIRM, OPTIONS, LEAVING }

var phase := Phase.START
var save_data := {}
var settings := {"music": 0.7, "sfx": 0.8, "ambience": 0.5}

var menu_items: Array[String] = []       # ids: continue / new / options
var menu_idx := 0
var confirm_idx := 1                     # 0 = YES, 1 = NO (safe default)
var options_idx := 0
const OPTION_KEYS := ["resolution", "theme", "music", "sfx", "ambience", "back"]
const OPTION_NAMES := {"resolution": "WINDOW", "theme": "THEME", "music": "MUSIC", "sfx": "SOUND FX", "ambience": "AMBIENCE", "back": "BACK"}

var logo: Label
var logo_shadow: Label
var subtitle: Label
var press_start: Label
var footer: Label
var mage: TextureRect
var flowers: Array[TextureRect] = []
var petals: Array[Dictionary] = []
var fx_layer: Control

var menu_box: PanelContainer
var menu_rows: Array[HBoxContainer] = []
var info_box: PanelContainer
var info_grid: GridContainer
var confirm_box: PanelContainer
var confirm_rows: Array[HBoxContainer] = []
var options_box: PanelContainer
var options_rows: Array[HBoxContainer] = []
var fade: ColorRect

var t := 0.0
var shot_path := ""
var shot_overlay := ""


func _ready() -> void:
	theme = UIKit.make_theme()
	theme.default_font = UIKit.font()   # the title screen keeps the pixel font, at crisp sizes
	Palette.register_root(self)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a == "--demo" or a == "--fresh":
			# test/showcase runs skip the title screen
			get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
			return
		elif a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--overlay="):
			shot_overlay = a.substr(10)

	save_data = SaveManager.load_data()
	var st: Dictionary = save_data.get("settings", {})
	for k in settings.keys():
		settings[k] = float(st.get(k, settings[k]))
	for k in SaveManager.pending_settings:   # volumes changed here before a reload
		settings[k] = float(SaveManager.pending_settings[k])
	Sfx.set_volumes(settings["music"], settings["sfx"], settings["ambience"])
	Sfx.start_background()

	_build_scene()
	_build_menu()
	_build_info()
	_build_confirm()
	_build_options()
	fade = ColorRect.new()
	fade.color = Color(0.12, 0.07, 0.1, 1.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	create_tween().tween_property(fade, "color:a", 0.0, 0.8)
	_set_phase(Phase.START)
	if SaveManager.reopen_options:
		SaveManager.reopen_options = false
		fade.color.a = 0.0
		options_idx = OPTION_KEYS.find("theme")
		_set_phase(Phase.OPTIONS)
	if shot_path != "":
		_screenshot_later()


# =============================================================================================
# BUILD
# =============================================================================================
func _build_scene() -> void:
	var bg := UIKit.icon("res://assets/sprites/background.png", Vector2(1600, 900))
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(1600, 900)
	bg.set_meta("palette_night", true)
	add_child(bg)
	var tint := ColorRect.new()
	tint.color = Color(0.17, 0.09, 0.2, 0.42)
	tint.size = Vector2(1600, 900)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

	fx_layer = Control.new()
	fx_layer.size = Vector2(1600, 900)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)
	for i in 26:
		_spawn_petal(true)

	# a little shelf of vases with grown flowers
	var shelf := ColorRect.new()
	shelf.color = Color("#5e3a22")
	shelf.position = Vector2(0, 806)
	shelf.size = Vector2(1600, 94)
	add_child(shelf)
	var shelf_top := ColorRect.new()
	shelf_top.color = Color("#8a5a3a")
	shelf_top.position = Vector2(0, 796)
	shelf_top.size = Vector2(1600, 14)
	add_child(shelf_top)
	var kinds := [FM.E.FIRE, FM.E.WATER, FM.E.EARTH, FM.E.AIR, FM.E.LAVA, FM.E.ICE]
	var xs := [70, 210, 1250, 1390, 350, 1110]
	for i in kinds.size():
		var vase := UIKit.icon("res://assets/sprites/vase.png", Vector2(130, 130))
		vase.size = Vector2(130, 130)
		vase.position = Vector2(xs[i], 682)
		add_child(vase)
		var fl := UIKit.icon(FM.sprite_path(kinds[i], 3), Vector2(130, 130))
		fl.size = Vector2(130, 130)
		fl.position = Vector2(xs[i], 674)
		fl.pivot_offset = Vector2(65, 130)
		fl.set_meta("phase", i * 0.9)
		add_child(fl)
		flowers.append(fl)

	mage = UIKit.icon("res://assets/sprites/mage_0.png", Vector2(170, 170))
	mage.size = Vector2(170, 170)
	mage.position = Vector2(560, 640)
	add_child(mage)

	logo_shadow = _logo_label(Color("#2b1530"), 0)
	logo_shadow.position += Vector2(8, 10)
	add_child(logo_shadow)
	logo = _logo_label(Color("#ffe39a"), 16)
	add_child(logo)
	subtitle = UIKit.label("~ a cozy magic flower shop ~", 30, Color("#fff4e0"), HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.add_theme_constant_override("outline_size", 10)
	subtitle.add_theme_color_override("font_outline_color", Color("#3b1f3a"))
	subtitle.position = Vector2(0, 268)
	subtitle.size = Vector2(1600, 50)
	subtitle.set_meta("palette_skip", true)
	add_child(subtitle)

	press_start = UIKit.label("PRESS START", 40, Color("#fff4e0"), HORIZONTAL_ALIGNMENT_CENTER)
	press_start.add_theme_font_override("font", UIKit.font(true))
	press_start.add_theme_constant_override("outline_size", 12)
	press_start.add_theme_color_override("font_outline_color", Color("#3b1f3a"))
	press_start.position = Vector2(0, 520)
	press_start.size = Vector2(1600, 60)
	press_start.set_meta("palette_skip", true)
	add_child(press_start)

	footer = UIKit.label("Arrows: move   Enter / Z: select   Esc / X: back      v1.0", 20, Color("#fff4e0", 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	footer.add_theme_constant_override("outline_size", 6)
	footer.add_theme_color_override("font_outline_color", Color("#2b1530"))
	footer.position = Vector2(0, 862)
	footer.size = Vector2(1600, 30)
	footer.set_meta("palette_skip", true)
	add_child(footer)


func _logo_label(col: Color, outline: int) -> Label:
	var l := UIKit.label("Flora Mágica", 130, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.font(true))
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color("#5e2a4a"))
	l.position = Vector2(0, 110)
	l.size = Vector2(1600, 160)
	l.set_meta("palette_skip", true)
	return l


## A box with the double dark frame of old handheld text windows.
func _gb_box(pos: Vector2, min_size: Vector2) -> Array:
	var outer := PanelContainer.new()
	var so := StyleBoxFlat.new()
	so.bg_color = PAPER
	so.border_color = INK_GB
	so.set_border_width_all(5)
	so.set_corner_radius_all(6)
	so.set_content_margin_all(6)
	so.shadow_color = Color(0, 0, 0, 0.35)
	so.shadow_size = 0
	so.shadow_offset = Vector2(6, 6)
	outer.add_theme_stylebox_override("panel", so)
	outer.position = pos
	outer.custom_minimum_size = min_size
	var inner := PanelContainer.new()
	var si := StyleBoxFlat.new()
	si.bg_color = PAPER
	si.border_color = Color("#8a5a3a")
	si.set_border_width_all(3)
	si.set_corner_radius_all(3)
	si.content_margin_left = 26
	si.content_margin_right = 30
	si.content_margin_top = 18
	si.content_margin_bottom = 18
	inner.add_theme_stylebox_override("panel", si)
	outer.add_child(inner)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	inner.add_child(v)
	add_child(outer)
	return [outer, v]


## One selectable line: [cursor][text][value]. Returns the HBox; texts are set with _set_row.
func _row(parent: VBoxContainer, size := 40, name_w := 0.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	h.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var cur := UIKit.label("", size, INK_GB)
	cur.custom_minimum_size = Vector2(size * 1.0, 0)
	h.add_child(cur)
	var txt := UIKit.label("", size, INK_GB)
	if name_w > 0.0:
		txt.custom_minimum_size = Vector2(name_w, 0)
	h.add_child(txt)
	var val := UIKit.label("", size, INK_GB, HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size = Vector2(size * 6.0, 0)
	val.visible = false
	h.add_child(val)
	parent.add_child(h)
	return h


func _set_row(h: HBoxContainer, selected: bool, text: String, value := "") -> void:
	(h.get_child(0) as Label).text = CURSOR if selected else ""
	(h.get_child(1) as Label).text = text
	var v := h.get_child(2) as Label
	v.visible = value != ""
	v.text = value


func _build_menu() -> void:
	menu_items.clear()
	if not save_data.is_empty():
		menu_items.append("continue")
	menu_items.append_array(["new", "options"])
	var b := _gb_box(Vector2(470, 390), Vector2(400, 0))
	menu_box = b[0]
	var v: VBoxContainer = b[1]
	for i in menu_items.size():
		var row := _row(v)
		var idx := i
		row.mouse_entered.connect(func():
			if phase == Phase.MENU and menu_idx != idx:
				menu_idx = idx
				Sfx.play("click", 0.0, 0.5)
				_refresh())
		row.gui_input.connect(func(e): if _is_click(e) and phase == Phase.MENU: menu_idx = idx; _accept())
		menu_rows.append(row)


func _build_info() -> void:
	var b := _gb_box(Vector2(900, 390), Vector2(330, 0))
	info_box = b[0]
	var v: VBoxContainer = b[1]
	if save_data.is_empty():
		return
	var gold := float(save_data.get("gold", 0.0))
	var scrolls := int(save_data.get("scrolls", 0))
	var pc := int(save_data.get("prestige_count", 0))
	var kingdom: String = FM.KINGDOMS[mini(pc, FM.KINGDOMS.size() - 1)]
	var known := 0
	var ep: Dictionary = save_data.get("ever_planted", {})
	for k in ep:
		if float(ep[k]) > 0.0:
			known += 1
	var secs := int(float(save_data.get("play_time", 0.0)))
	v.add_child(UIKit.label(kingdom.to_upper(), 30, Color("#7a3d6a")))
	info_grid = GridContainer.new()
	info_grid.columns = 2
	info_grid.add_theme_constant_override("h_separation", 40)
	info_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(info_grid)
	for pair in [["GOLD", FM.fmt(gold)], ["SCROLLS", str(scrolls)], ["PRESTIGE", str(pc)],
			["FLOWERS", "%d/%d" % [known, FM.FLOWERS.size()]], ["TIME", "%d:%02d" % [secs / 3600, (secs / 60) % 60]]]:
		info_grid.add_child(UIKit.label(pair[0], 30, INK_GB))
		var val := UIKit.label(pair[1], 30, INK_GB, HORIZONTAL_ALIGNMENT_RIGHT)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_grid.add_child(val)


func _build_confirm() -> void:
	var b := _gb_box(Vector2(430, 390), Vector2(740, 0))
	confirm_box = b[0]
	var v: VBoxContainer = b[1]
	var msg := UIKit.label("Start a new game?\nYour saved garden will be lost!", 30, INK_GB)
	msg.add_theme_constant_override("line_spacing", 8)
	v.add_child(msg)
	for i in 2:
		var row := _row(v)
		var idx := i
		row.mouse_entered.connect(func():
			if phase == Phase.CONFIRM and confirm_idx != idx:
				confirm_idx = idx
				Sfx.play("click", 0.0, 0.5)
				_refresh())
		row.gui_input.connect(func(e): if _is_click(e) and phase == Phase.CONFIRM: confirm_idx = idx; _accept())
		confirm_rows.append(row)


func _build_options() -> void:
	var b := _gb_box(Vector2(450, 322), Vector2(700, 0))
	options_box = b[0]
	var v: VBoxContainer = b[1]
	v.add_child(UIKit.label("OPTIONS", 30, Color("#7a5a44")))
	for i in OPTION_KEYS.size():
		var row := _row(v, 40, 280)
		var idx := i
		row.mouse_entered.connect(func():
			if phase == Phase.OPTIONS and options_idx != idx:
				options_idx = idx
				_refresh())
		row.gui_input.connect(func(e):
			if _is_click(e) and phase == Phase.OPTIONS:
				options_idx = idx
				if OPTION_KEYS[idx] == "back":
					_back()
				else:
					# clicking the left half of "< 70% >" lowers it, the right half raises it
					var val := row.get_child(2) as Control
					_change_option(1 if e.position.x > val.position.x + val.size.x * 0.5 else -1))
		options_rows.append(row)
	v.add_child(UIKit.label("< / > change the value", 20, Color("#7a5a44")))


func _is_click(e: InputEvent) -> bool:
	return e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT


# =============================================================================================
# FLOW
# =============================================================================================
func _set_phase(p: Phase) -> void:
	phase = p
	press_start.visible = p == Phase.START
	menu_box.visible = p == Phase.MENU or p == Phase.CONFIRM
	confirm_box.visible = p == Phase.CONFIRM
	options_box.visible = p == Phase.OPTIONS
	if p == Phase.CONFIRM:
		menu_box.visible = false
	_refresh()


func _refresh() -> void:
	for i in menu_rows.size():
		var nm: String = {"continue": "CONTINUE", "new": "NEW GAME", "options": "OPTIONS"}[menu_items[i]]
		_set_row(menu_rows[i], i == menu_idx, nm)
	info_box.visible = phase == Phase.MENU and menu_items[menu_idx] == "continue"
	for i in confirm_rows.size():
		_set_row(confirm_rows[i], i == confirm_idx, ["YES", "NO"][i])
	for i in options_rows.size():
		var key: String = OPTION_KEYS[i]
		var val := ""
		if key == "resolution":
			val = "< %s >" % SaveManager.resolution.to_upper().replace("X", "x")
		elif key == "theme":
			val = "< DARK >" if Palette.dark else "< LIGHT >"
		elif key != "back":
			val = "< %d%% >" % roundi(float(settings[key]) * 100.0)
		_set_row(options_rows[i], i == options_idx, OPTION_NAMES[key], val)


func _unhandled_input(event: InputEvent) -> void:
	if phase == Phase.LEAVING:
		return
	if phase == Phase.START:
		if (event is InputEventKey and event.pressed and not event.echo) or _is_click(event):
			Sfx.play("order")
			_set_phase(Phase.MENU)
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed):
		return
	var k: int = event.keycode
	if k in [KEY_UP, KEY_W]:
		_move(-1)
	elif k in [KEY_DOWN, KEY_S]:
		_move(1)
	elif k in [KEY_LEFT, KEY_A] and phase == Phase.OPTIONS:
		_change_option(-1)
	elif k in [KEY_RIGHT, KEY_D] and phase == Phase.OPTIONS:
		_change_option(1)
	elif not event.echo and k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
		_accept()
	elif not event.echo and k in [KEY_ESCAPE, KEY_X, KEY_BACKSPACE]:
		_back()
	else:
		return
	get_viewport().set_input_as_handled()


func _move(d: int) -> void:
	match phase:
		Phase.MENU:
			menu_idx = wrapi(menu_idx + d, 0, menu_items.size())
		Phase.CONFIRM:
			confirm_idx = wrapi(confirm_idx + d, 0, 2)
		Phase.OPTIONS:
			options_idx = wrapi(options_idx + d, 0, OPTION_KEYS.size())
	Sfx.play("click", 0.0, 0.6)
	_refresh()


func _accept() -> void:
	match phase:
		Phase.MENU:
			match menu_items[menu_idx]:
				"continue":
					_start_game(false)
				"new":
					if save_data.is_empty():
						_start_game(true)
					else:
						Sfx.play("event")
						confirm_idx = 1
						_set_phase(Phase.CONFIRM)
				"options":
					Sfx.play("click")
					options_idx = 0
					_set_phase(Phase.OPTIONS)
		Phase.CONFIRM:
			if confirm_idx == 0:
				_start_game(true)
			else:
				_back()
		Phase.OPTIONS:
			if OPTION_KEYS[options_idx] == "back":
				_back()
			else:
				_change_option(1)


func _back() -> void:
	match phase:
		Phase.CONFIRM, Phase.OPTIONS:
			Sfx.play("click")
			_set_phase(Phase.MENU)
		Phase.MENU:
			Sfx.play("click")
			_set_phase(Phase.START)


func _change_option(d: int) -> void:
	var key: String = OPTION_KEYS[options_idx]
	if key == "back":
		return
	if key == "theme":
		SaveManager.set_dark_theme(not Palette.dark)
		SaveManager.pending_settings = settings.duplicate()
		SaveManager.reopen_options = true
		Sfx.play("click")
		get_tree().reload_current_scene()
		return
	if key == "resolution":
		SaveManager.cycle_resolution(d)
		Sfx.play("click")
		_refresh()
		return
	settings[key] = clampf(snappedf(float(settings[key]) + 0.1 * d, 0.1), 0.0, 1.0)
	Sfx.set_volumes(settings["music"], settings["sfx"], settings["ambience"])
	Sfx.play("water")
	SaveManager.pending_settings = settings.duplicate()
	_refresh()


func _start_game(new_game: bool) -> void:
	phase = Phase.LEAVING
	if new_game:
		SaveManager.delete_save()
	SaveManager.pending_settings = settings.duplicate()
	Sfx.play("prestige" if new_game else "harvest")
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	tw.tween_callback(func(): get_tree().change_scene_to_file(GAME_SCENE))


# =============================================================================================
# ANIMATION
# =============================================================================================
func _process(delta: float) -> void:
	t += delta
	if logo == null:
		return
	var bob := sin(t * 1.6) * 6.0
	logo.position.y = 110 + bob
	logo_shadow.position.y = 120 + bob
	press_start.modulate.a = 1.0 if fmod(t, 1.1) < 0.7 else 0.0
	mage.texture = UIKit.tex("res://assets/sprites/mage_%d.png" % (int(t * 2.0) % 2))
	for fl in flowers:
		var ph: float = fl.get_meta("phase")
		fl.rotation = sin(t * 1.3 + ph) * 0.06
		fl.scale = Vector2(1.0 + sin(t * 2.0 + ph) * 0.02, 1.0 - sin(t * 2.0 + ph) * 0.02)
	for p in petals:
		var n: Control = p["node"]
		n.position += p["vel"] * delta
		n.position.x += sin(t * p["wob"] + p["ph"]) * 0.6
		n.rotation += p["spin"] * delta
		if n.position.y > 910 or n.position.x > 1620:
			n.position = Vector2(randf_range(-200, 1500), -20)


func _spawn_petal(anywhere: bool) -> void:
	var colors := [Color("#ffb3c7"), Color("#ffd6e0"), Color("#fff1a8"), Color("#c9f0ff"), Color("#d8c2ff")]
	var r := ColorRect.new()
	var s := randf_range(5, 11)
	r.size = Vector2(s, s * 0.7)
	r.pivot_offset = r.size / 2.0
	r.color = colors[randi() % colors.size()]
	r.color.a = randf_range(0.6, 0.95)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(randf_range(-200, 1600), randf_range(-20, 900) if anywhere else -20)
	fx_layer.add_child(r)
	petals.append({"node": r, "vel": Vector2(randf_range(15, 45), randf_range(30, 70)),
		"wob": randf_range(1.0, 2.5), "ph": randf() * TAU, "spin": randf_range(-2.0, 2.0)})


func _screenshot_later() -> void:
	await get_tree().create_timer(1.2).timeout
	match shot_overlay:
		"title_menu":
			_set_phase(Phase.MENU)
		"title_new":
			_set_phase(Phase.MENU)
			confirm_idx = 1
			_set_phase(Phase.CONFIRM)
		"title_options":
			_set_phase(Phase.OPTIONS)
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_path)
	get_tree().quit()
