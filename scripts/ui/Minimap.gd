extends Control
## Tactical minimap: player heading, hostile contacts within scan radius,
## objective and extraction markers.

const FONT: Font = preload("res://assets/fonts/NotoSansArabic.ttf")

@export var scan_radius: float = 120.0
@export var accent: Color = Color(0.16, 0.78, 0.52)

var player: Player
var spawner: EnemySpawner
var builder: LevelBuilder
var _time := 0.0


func setup(p: Player, s: EnemySpawner, b: LevelBuilder) -> void:
	player = p
	spawner = s
	builder = b
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c, r, Color(0.03, 0.06, 0.05, 0.72))
	draw_arc(c, r - 1.0, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.8), 2.0, true)
	draw_arc(c, r * 0.62, 0.0, TAU, 48, Color(1, 1, 1, 0.10), 1.0, true)
	draw_arc(c, r * 0.30, 0.0, TAU, 32, Color(1, 1, 1, 0.08), 1.0, true)
	# sweep line
	var sweep := fmod(_time * 1.2, TAU)
	draw_line(c, c + Vector2(cos(sweep), sin(sweep)) * r, Color(accent.r, accent.g, accent.b, 0.22), 1.5)
	# cardinal marks
	draw_line(c + Vector2(0, -r + 2), c + Vector2(0, -r + 10), Color(1, 1, 1, 0.5), 2.0)

	if player == null or not is_instance_valid(player):
		return
	var heading := player.rotation.y
	var player_pos := player.global_position

	if spawner:
		for e in spawner.alive:
			if not is_instance_valid(e) or e.is_dead:
				continue
			var rel := e.global_position - player_pos
			if Vector2(rel.x, rel.z).length() > scan_radius:
				continue
			var p := _world_to_map(rel, heading, r)
			var col := Color(1.0, 0.35, 0.25) if (e.state == Enemy.State.ATTACK or e.state == Enemy.State.ALERT) else Color(0.95, 0.65, 0.3)
			draw_circle(p, 3.5, col)
	if builder:
		var ext := builder.extraction_point() - player_pos
		if Vector2(ext.x, ext.z).length() < scan_radius:
			var pe := _world_to_map(ext, heading, r)
			draw_rect(Rect2(pe - Vector2(3, 3), Vector2(6, 6)), Color(0.3, 1.0, 0.6))
	# player arrow at the centre
	var arrow := PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 7), c + Vector2(0, 3), c + Vector2(-6, 7)])
	draw_colored_polygon(arrow, Color(0.55, 1.0, 0.75))
	var label := "N" if SettingsManager.language == "en" else "ش"
	draw_string(FONT, c + Vector2(-4, -r + 16), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(1, 1, 1, 0.55))


func _world_to_map(rel: Vector3, heading: float, r: float) -> Vector2:
	var v := Vector2(rel.x, rel.z) / scan_radius * (r * 0.92)
	# rotate so the player always faces up
	var rot := heading
	var rotated := Vector2(v.x * cos(rot) - v.y * sin(rot), v.x * sin(rot) + v.y * cos(rot))
	return size * 0.5 + rotated
