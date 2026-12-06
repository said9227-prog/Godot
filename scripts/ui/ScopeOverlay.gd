extends Control
## Sniper scope: shader lens mask, mil-dot reticle, range readout and zoom state.

const FONT: Font = preload("res://assets/fonts/NotoSansArabic.ttf")

@onready var lens: ColorRect = $Lens
@onready var range_label: Label = $Readout/RangeLabel
@onready var zoom_label: Label = $Readout/ZoomLabel
@onready var ammo_label: Label = $Readout/AmmoLabel

var _distance := 0.0
var _has_target := false
var _zoom := 1.0
var _mag := 0
var _reserve := 0
var _time := 0.0


func _ready() -> void:
	visible = false
	set_process(false)


func set_state(active: bool) -> void:
	visible = active
	set_process(active)
	if active:
		AudioManager.play_sfx("scope_in", -8.0)


func update_readout(distance: float, has_target: bool, zoom: float, mag: int, reserve: int) -> void:
	_distance = distance
	_has_target = has_target
	_zoom = zoom
	_mag = mag
	_reserve = reserve
	_refresh_labels()
	queue_redraw()


func _refresh_labels() -> void:
	if range_label == null:
		return
	if _has_target and _distance > 0.0:
		range_label.text = "%d م" % int(_distance) if SettingsManager.language == "ar" else "%d m" % int(_distance)
		range_label.modulate = Color(1.0, 0.62, 0.25)
	else:
		range_label.text = "---"
		range_label.modulate = Color(0.7, 0.85, 0.78)
	if zoom_label:
		zoom_label.text = "x%.1f" % _zoom
	if ammo_label:
		ammo_label.text = "%d / %d" % [_mag, _reserve]


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var lens_radius := minf(size.x, size.y) * 0.44
	var ink := Color(0.02, 0.05, 0.03, 0.95)
	# reticle: crosshair + mil dots
	draw_line(Vector2(c.x - lens_radius * 0.62, c.y), Vector2(c.x - 18, c.y), ink, 2.0)
	draw_line(Vector2(c.x + 18, c.y), Vector2(c.x + lens_radius * 0.62, c.y), ink, 2.0)
	draw_line(Vector2(c.x, c.y - lens_radius * 0.62), Vector2(c.x, c.y - 18), ink, 2.0)
	draw_line(Vector2(c.x, c.y + 18), Vector2(c.x, c.y + lens_radius * 0.62), ink, 2.0)
	draw_arc(c, 3.0, 0.0, TAU, 20, Color(0.9, 0.2, 0.15), 2.0, true)
	for i in range(1, 6):
		var off := float(i) * lens_radius * 0.10
		var r := 2.2 - float(i) * 0.2
		draw_circle(Vector2(c.x, c.y + off), maxf(1.0, r), ink)
		draw_circle(Vector2(c.x - off, c.y), maxf(1.0, r * 0.9), ink)
		draw_circle(Vector2(c.x + off, c.y), maxf(1.0, r * 0.9), ink)
	# range ladder on the left side of the lens
	for i in 4:
		var y := c.y - lens_radius * 0.30 + float(i) * lens_radius * 0.20
		draw_line(Vector2(c.x - lens_radius * 0.30, y), Vector2(c.x - lens_radius * 0.22, y), ink, 1.5)
	# breathing vignette pulse
	var breathe := 0.02 * sin(_time * 1.6)
	draw_arc(c, lens_radius * (1.0 + breathe), 0.0, TAU, 96, Color(0, 0, 0, 0.55), 6.0, true)
	if _has_target:
		draw_arc(c, lens_radius * 0.98, 0.0, TAU, 96, Color(1.0, 0.55, 0.2, 0.20), 2.0, true)
