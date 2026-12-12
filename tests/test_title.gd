extends SceneTree
## Title screen smoke test:  godot --headless -s tests/test_title.gd
## Only navigates the menus; never starts a game, so the real save is not touched.

var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok   ", msg)
	else:
		fails += 1
		print("FAIL: ", msg)


func key(t, code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	t._unhandled_input(e)


func _initialize() -> void:
	var t = load("res://scenes/title.tscn").instantiate()
	root.add_child(t)
	await process_frame
	var P = t.Phase
	check(t.phase == P.START and t.press_start.visible, "starts on PRESS START")
	key(t, KEY_ENTER)
	check(t.phase == P.MENU and t.menu_box.visible, "any key opens the menu")
	var has_save: bool = not t.save_data.is_empty()
	check(t.menu_items.has("continue") == has_save, "CONTINUE only listed when a save exists")
	check(t.menu_items[0] == ("continue" if has_save else "new"), "first item is the default choice")
	var n: int = t.menu_items.size()
	key(t, KEY_UP)
	check(t.menu_idx == n - 1, "cursor wraps upwards")
	key(t, KEY_DOWN)
	check(t.menu_idx == 0, "cursor wraps downwards")
	check(t.info_box.visible == has_save, "save summary next to CONTINUE")

	t.menu_idx = t.menu_items.find("options")
	key(t, KEY_Z)
	check(t.phase == P.OPTIONS and t.options_box.visible, "OPTIONS opens")
	check(t.OPTION_KEYS[t.options_idx] == "resolution", "WINDOW is the first option")
	key(t, KEY_DOWN)
	check(t.OPTION_KEYS[t.options_idx] == "theme", "THEME is the second option")
	key(t, KEY_DOWN)
	var before: float = t.settings["music"]
	key(t, KEY_LEFT)
	check(is_equal_approx(t.settings["music"], clampf(snappedf(before - 0.1, 0.1), 0.0, 1.0)), "left lowers the music")
	check(root.get_node("SaveManager").pending_settings.has("music"), "volumes handed to the game")
	for i in 3:
		key(t, KEY_DOWN)
	check(t.OPTION_KEYS[t.options_idx] == "back", "BACK row reached")
	key(t, KEY_ENTER)
	check(t.phase == P.MENU, "BACK returns to the menu")

	if has_save:
		t.menu_idx = t.menu_items.find("new")
		key(t, KEY_ENTER)
		check(t.phase == P.CONFIRM and t.confirm_idx == 1, "NEW GAME asks first, cursor on NO")
		key(t, KEY_ENTER)
		check(t.phase == P.MENU and not t.save_data.is_empty(), "NO keeps the save")
	key(t, KEY_ESCAPE)
	check(t.phase == P.START, "Esc goes back to PRESS START")

	print("\n%d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
