extends Node
## JSON save/load for progress and settings. Written atomically to user:// storage.

signal saved()
signal loaded()

const SAVE_PATH := "user://qanas_pro_save.json"
const SETTINGS_PATH := "user://qanas_pro_settings.json"
const SCHEMA := 2

var _autosave_timer: Timer


func _ready() -> void:
	_autosave_timer = Timer.new()
	_autosave_timer.wait_time = 45.0
	_autosave_timer.autostart = true
	_autosave_timer.timeout.connect(save_progress)
	add_child(_autosave_timer)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_all() -> bool:
	var ok := false
	if GameState and FileAccess.file_exists(SAVE_PATH):
		var d := _read_json(SAVE_PATH)
		if not d.is_empty():
			GameState.from_dict(d)
			ok = true
	if SettingsManager and FileAccess.file_exists(SETTINGS_PATH):
		var s := _read_json(SETTINGS_PATH)
		if not s.is_empty():
			SettingsManager.from_dict(s)
			SettingsManager.apply_all()
	if ok:
		loaded.emit()
	return ok


func save_progress() -> void:
	if not GameState:
		return
	var d := GameState.to_dict()
	d["schema"] = SCHEMA
	d["saved_at"] = Time.get_datetime_string_from_system()
	_write_json(SAVE_PATH, d)
	saved.emit()


func save_settings() -> void:
	if not SettingsManager:
		return
	var d := SettingsManager.to_dict()
	d["schema"] = SCHEMA
	_write_json(SETTINGS_PATH, d)


func save_all() -> void:
	save_progress()
	save_settings()


func reset_progress() -> void:
	GameState.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	save_progress()


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("SaveManager: cannot open %s" % path)
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveManager: corrupt save file at %s" % path)
		return {}
	var d: Dictionary = parsed
	if int(d.get("schema", 0)) > SCHEMA:
		push_warning("SaveManager: save file from a newer build, ignoring")
		return {}
	return d


func _write_json(path: String, data: Dictionary) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: cannot write %s" % tmp)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	var dir := DirAccess.open("user://")
	if dir:
		# Replace the previous file only after the new one is fully written.
		if dir.file_exists(path.get_file()):
			dir.remove(path.get_file())
		dir.rename(tmp.get_file(), path.get_file())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_all()
