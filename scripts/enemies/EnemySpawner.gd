class_name EnemySpawner
extends Node3D
## Spawns, owns and tracks living enemies for a mission.

signal enemy_spawned(enemy: Enemy)
signal enemy_killed(enemy: Enemy, headshot: bool, distance: float)
signal all_cleared()

const ENEMY_SCENE := "res://scenes/enemies/Enemy.tscn"

var alive: Array[Enemy] = []
var total_killed := 0
var headshots := 0
var _spawn_points: Array[Vector3] = []
var _patrol_sets: Array = []
var _cover_points: Array[Vector3] = []


func configure(spawn_points: Array[Vector3], patrol_sets: Array, cover_points: Array[Vector3]) -> void:
	_spawn_points = spawn_points
	_patrol_sets = patrol_sets
	_cover_points = cover_points


func spawn_mission_enemies(mission: MissionData) -> void:
	var count := maxi(1, mission.enemy_count)
	var scene := load(ENEMY_SCENE) as PackedScene
	if scene == null:
		push_error("EnemySpawner: missing enemy scene")
		return
	for i in count:
		var elite := randf() < mission.elite_chance + mission.difficulty * 0.04
		var officer := false
		if mission.objective_type == MissionData.ObjectiveType.ASSASSINATE and i == 0:
			officer = true
		var e := scene.instantiate() as Enemy
		if e == null:
			continue
		var p := _spawn_points[i % maxi(1, _spawn_points.size())]
		p += Vector3(randf_range(-3, 3), 0.05, randf_range(-3, 3))
		e.position = p
		e.is_officer = officer
		e.character_height = 1.06 if elite else 1.0
		if officer:
			e.model_path = "res://assets/models/characters/enemy_officer.glb"
			e.max_health = 160.0
			e.accuracy = 0.5
			e.view_range = 130.0
		elif elite:
			e.model_path = "res://assets/models/characters/enemy_elite.glb"
			e.max_health = 140.0
			e.accuracy = 0.46
		e.move_speed = 2.2 + mission.difficulty * 0.18
		e.enemy_damage = 4.0 + mission.difficulty * 1.2
		e.fire_interval = maxf(0.7, 1.9 - mission.difficulty * 0.15)
		add_child(e)
		if not _patrol_sets.is_empty():
			e.set_patrol_path(_patrol_sets[i % _patrol_sets.size()])
		e.set_cover_points(_cover_points)
		e.killed.connect(_on_enemy_killed)
		alive.append(e)
		enemy_spawned.emit(e)


func _on_enemy_killed(enemy: Enemy, headshot: bool, distance: float) -> void:
	alive.erase(enemy)
	total_killed += 1
	if headshot:
		headshots += 1
	enemy_killed.emit(enemy, headshot, distance)
	if alive.is_empty():
		all_cleared.emit()


func spawn_wave(count: int, around: Vector3, radius: float = 30.0, elite_chance: float = 0.2) -> void:
	var scene := load(ENEMY_SCENE) as PackedScene
	if scene == null:
		return
	for i in count:
		var e := scene.instantiate() as Enemy
		var a := randf() * TAU
		e.position = around + Vector3(cos(a) * radius, 0.1, sin(a) * radius)
		if randf() < elite_chance:
			e.model_path = "res://assets/models/characters/enemy_elite.glb"
			e.max_health = 140.0
		add_child(e)
		e.set_cover_points(_cover_points)
		e.killed.connect(_on_enemy_killed)
		alive.append(e)
		enemy_spawned.emit(e)


func alive_count() -> int:
	alive = alive.filter(func(e: Enemy) -> bool: return is_instance_valid(e) and not e.is_dead)
	return alive.size()


func alerted_count() -> int:
	var c := 0
	for e in alive:
		if is_instance_valid(e) and (e.state == Enemy.State.ATTACK or e.state == Enemy.State.ALERT):
			c += 1
	return c


func officer_alive() -> bool:
	for e in alive:
		if is_instance_valid(e) and e.is_officer and not e.is_dead:
			return true
	return false


func clear_all() -> void:
	for e in alive:
		if is_instance_valid(e):
			e.queue_free()
	alive.clear()
	total_killed = 0
	headshots = 0
