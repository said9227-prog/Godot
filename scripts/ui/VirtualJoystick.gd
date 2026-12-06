class_name VirtualJoystick
extends Control
## Floating virtual thumbstick. The HUD forwards raw touches so it works with
## multi-touch (move + look + fire at the same time).

signal moved(value: Vector2)
signal released()

const FONT: Font = preload("res://assets/fonts/NotoSansArabic.ttf")

@export var dead_zone: float = 0.12
@export var max_radius: float = 96.0
@export var accent: Color = Color(0.16, 0.78, 0.52, 1.0)

var value := Vector2.ZERO
var active := false
var _touch_index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func begin_touch(index: int, position: Vector2) -> void:
	_touch_index = index
	active = true
	_origin = position
	_knob = position
	value = Vector2.ZERO
	queue_redraw()


func update_touch(index: int, position: Vector2) -> void:
	if index != _touch_index:
		return
	var delta := position - _origin
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	_knob = _origin + delta
	var v := delta / max_radius
	value = Vector2.ZERO if v.length() < dead_zone else v
	moved.emit(value)
	queue_redraw()


func end_touch(index: int) -> void:
	if index != _touch_index:
		return
	_touch_index = -1
	active = false
	value = Vector2.ZERO
	moved.emit(Vector2.ZERO)
	released.emit()
	queue_redraw()


func _draw() -> void:
	var base_center := _origin if active else size * 0.5
	var r := max_radius
	draw_circle(base_center, r, Color(0.04, 0.06, 0.05, 0.32))
	draw_arc(base_center, r, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.45), 2.5, true)
	draw_arc(base_center, r * 0.55, 0.0, TAU, 48, Color(1, 1, 1, 0.10), 1.5, true)
	var knob_pos := _knob if active else base_center
	draw_circle(knob_pos, r * 0.34, Color(accent.r, accent.g, accent.b, 0.55))
	draw_arc(knob_pos, r * 0.34, 0.0, TAU, 40, Color(1, 1, 1, 0.75), 2.0, true)
	# directional ticks
	for i in 4:
		var a := TAU * float(i) / 4.0
		var p0 := base_center + Vector2(cos(a), sin(a)) * (r * 0.78)
		var p1 := base_center + Vector2(cos(a), sin(a)) * (r * 0.92)
		draw_line(p0, p1, Color(1, 1, 1, 0.28), 2.0, true)
