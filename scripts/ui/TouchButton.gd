class_name TouchButton
extends Control
## Circular on-screen button that reacts to raw multi-touch input routed by the HUD.

signal pressed_signal()
signal released_signal()

const FONT: Font = preload("res://assets/fonts/NotoSansArabic.ttf")

@export var glyph: String = ""
@export var glyph_size: int = 20
@export var accent: Color = Color(0.16, 0.78, 0.52, 1.0)
@export var filled: bool = false
@export var toggle_mode: bool = false

var is_pressed := false
var _touch_index := -1
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func press() -> void:
	if is_pressed and not toggle_mode:
		return
	is_pressed = true
	_pulse = 1.0
	queue_redraw()
	SettingsManager.vibrate(12)
	pressed_signal.emit()


func release() -> void:
	if toggle_mode:
		return
	if not is_pressed:
		return
	is_pressed = false
	queue_redraw()
	released_signal.emit()


func set_active(value: bool) -> void:
	is_pressed = value
	queue_redraw()


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 3.0)
		queue_redraw()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var bg := Color(0.05, 0.07, 0.06, 0.55)
	var border := Color(accent.r, accent.g, accent.b, 0.75)
	if is_pressed:
		bg = Color(accent.r, accent.g, accent.b, 0.42)
		border = Color(1, 1, 1, 0.9)
	# outer glow when pressed
	if _pulse > 0.0:
		draw_circle(c, r * (1.0 + 0.12 * _pulse), Color(accent.r, accent.g, accent.b, 0.18 * _pulse))
	draw_circle(c, r, bg)
	draw_arc(c, r - 2.0, 0.0, TAU, 48, border, 3.0, true)
	if filled:
		draw_circle(c, r * 0.82, Color(accent.r, accent.g, accent.b, 0.22))
	if glyph != "":
		var fs := glyph_size
		var text_size := FONT.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var color := Color(0.92, 0.98, 0.94) if is_pressed else Color(0.86, 0.92, 0.88, 0.92)
		draw_string(FONT, Vector2(c.x - text_size.x * 0.5, c.y + fs * 0.35), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, -1, fs, color)
