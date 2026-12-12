extends Node
## Saves the whole GameState as JSON (with a timestamp for offline progress).

const SAVE_PATH := "user://flora_magica_save.json"
const OLD_SAVE_PATH := "user://savegame.bin"

## Volumes chosen on the title screen, applied by the game when it starts.
var pending_settings := {}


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
