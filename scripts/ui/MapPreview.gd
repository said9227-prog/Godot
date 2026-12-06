extends Control
## Stylised tactical map preview drawn for the briefing screen.

const FONT: Font = preload("res://assets/fonts/NotoSansArabic.ttf")
const BIOME_COLORS := {
	0: Color(0.30, 0.34, 0.38),   # urban
	1: Color(0.44, 0.38, 0.28),   # village
	2: Color(0.18, 0.34, 0.20),   # forest
	3: Color(0.62, 0.52, 0.33),   # desert
	4: Color(0.42, 0.40, 0.38),   # mountain
	5: Color(0.28, 0.32, 0.24),   # military
	6: Color(0.32, 0.30, 0.30),   # industrial
	7: Color(0.24, 0.40, 0.48),   # coastal
}

var environment: EnvironmentData
var _t := 0.0


func _ready() -> void:
	set_process(true)


func set_environment(env: EnvironmentData) -> void:
	environment = env
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var base := Color(0.10, 0.13, 0.11)
	if environment:
		base = BIOME_COLORS.get(int(environment.biome), base)
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, base)
	# grid
	for i in range(1, 8):
		var x := size.x * float(i) / 8.0
		var y := size.y * float(i) / 8.0
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.08), 1.0)
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.08), 1.0)
	# contour rings
	for i in range(1, 4):
		draw_arc(size * 0.5, size.x * 0.14 * float(i), 0.0, TAU, 48, Color(1, 1, 1, 0.12), 1.2)
	# objective cross
	var c := size * 0.5
	var pulse := 0.6 + 0.4 * sin(_t * 2.0)
	draw_line(c - Vector2(11, 0), c + Vector2(11, 0), Color(1, 0.55, 0.2, pulse), 2.0)
	draw_line(c - Vector2(0, 11), c + Vector2(0, 11), Color(1, 0.55, 0.2, pulse), 2.0)
	draw_arc(c, 16.0 + pulse * 5.0, 0.0, TAU, 32, Color(1, 0.55, 0.2, 0.35), 1.5)
	# extraction
	var e := Vector2(size.x * 0.8, size.y * 0.78)
	draw_rect(Rect2(e - Vector2(5, 5), Vector2(10, 10)), Color(0.3, 1.0, 0.6, 0.9))
	draw_string(FONT, Vector2(8, size.y - 10), environment.name_in(SettingsManager.language) if environment else "",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.75))
	draw_rect(r, Color(0.16, 0.78, 0.52, 0.6), false, 2.0)
