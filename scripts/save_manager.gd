extends Node
## Saves the whole GameState as JSON (with a timestamp for offline progress).

const SAVE_PATH := "user://flora_magica_save.json"
const OLD_SAVE_PATH := "user://savegame.bin"

## Volumes chosen on the title screen, applied by the game when it starts.
var pending_settings := {}

# ---------------------------------------------------------------------------------------------
# Display options (kept apart from the game save, so they survive "New Game")
# ---------------------------------------------------------------------------------------------
const CONFIG_PATH := "user://config.json"
const RESOLUTIONS := ["1280x720", "1366x768", "1440x810", "1600x900", "1920x1080", "2560x1440", "Fullscreen"]
var resolution := ""
var dark_theme := false
## Lets the title screen reopen its Options box after reloading for a theme change.
var reopen_options := false


func _ready() -> void:
	var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			resolution = str(d.get("resolution", ""))
			dark_theme = bool(d.get("dark_theme", false))
	if resolution not in available_resolutions():
		resolution = best_resolution()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			return   # screenshots keep the size given on the command line
	apply_resolution.call_deferred()


func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Windowed sizes that fit on this monitor, plus fullscreen.
func available_resolutions() -> Array:
	if _headless():
		return RESOLUTIONS.duplicate()
	var usable := DisplayServer.screen_get_usable_rect().size
	var out := []
	for r in RESOLUTIONS:
		if r == "Fullscreen":
			out.append(r)
			continue
		var s := _parse(r)
		if s.x <= usable.x and s.y <= usable.y - 30:
			out.append(r)
	if out.size() == 1:
		out.push_front(RESOLUTIONS[0])
	return out


## The biggest window that fits the screen comfortably.
func best_resolution() -> String:
	var opts := available_resolutions()
	return opts[opts.size() - 2] if opts.size() >= 2 else "1600x900"


func cycle_resolution(d: int) -> String:
	var opts := available_resolutions()
	var i := opts.find(resolution)
	resolution = opts[wrapi(i + d, 0, opts.size())]
	apply_resolution()
	save_config()
	return resolution


func set_resolution(r: String) -> void:
	resolution = r
	apply_resolution()
	save_config()


func apply_resolution() -> void:
	if _headless():
		return
	if resolution == "Fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var s := _parse(resolution)
	DisplayServer.window_set_size(s)
	var scr := DisplayServer.screen_get_usable_rect()
	DisplayServer.window_set_position(scr.position + (scr.size - s) / 2)


func set_dark_theme(on: bool) -> void:
	dark_theme = on
	Palette.dark = on
	save_config()


func save_config() -> void:
	var f := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"resolution": resolution, "dark_theme": dark_theme}))


func _parse(r: String) -> Vector2i:
	var p := r.split("x")
	return Vector2i(int(p[0]), int(p[1])) if p.size() == 2 else Vector2i(1600, 900)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(state: GameState) -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(state.to_dict()))
	f.close()


## Returns the saved dictionary, or an empty one if there is no (valid) save.
func load_data() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return parsed
	return {}


func delete_save() -> void:
	for p in [SAVE_PATH, OLD_SAVE_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
