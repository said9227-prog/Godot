extends Node
## Asynchronous scene transitions with a fade overlay. Only one level is resident
## at a time: the previous scene is freed before the new one is added.

signal transition_finished(path: String)

var _layer: CanvasLayer
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)


func goto(path: String, fade_time: float = 0.35) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade_to(1.0, fade_time)
	get_tree().paused = false
	GameState.stats["play_time"] = float(GameState.stats.get("play_time", 0.0))

	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("SceneLoader: failed to load %s (error %d)" % [path, err])
		await _fade_to(0.0, fade_time)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade_to(0.0, fade_time)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	transition_finished.emit(path)


func _fade_to(alpha: float, time: float) -> void:
	if _fade == null:
		return
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, maxf(0.01, time))
	await tw.finished


func is_busy() -> bool:
	return _busy
