class_name Enemy
extends CharacterBody3D
## Hostile soldier: patrol, detection, alert, search, cover, attack and death.
## Movement uses NavigationAgent3D against the level's NavigationRegion3D.

signal engaged(enemy: Enemy)
signal killed(enemy: Enemy, headshot: bool, distance: float)

enum State { PATROL, ALERT, SEARCH, ATTACK, COVER, DEAD }

@export var max_health: float = 100.0
@export var move_speed: float = 2.6
@export var view_range: float = 110.0
@export var fov_degrees: float = 120.0
@export var alert_delay: float = 0.9
@export var fire_interval: float = 1.6
@export var enemy_damage: float = 5.0
@export var accuracy: float = 0.42
@export var character_height: float = 1.0
@export var is_officer: bool = false
@export var model_path: String = "res://assets/models/characters/enemy_grunt.glb"

@onready var agent: NavigationAgent3D = $NavAgent
@onready var model_root: Node3D = $Model
@onready var muzzle: Marker3D = $Muzzle
@onready var body_shape: CollisionShape3D = $Collision

var health: float = 100.0
var state: int = State.PATROL
var patrol_points: Array[Vector3] = []
var cover_points: Array[Vector3] = []
var last_known_position := Vector3.ZERO
var has_seen_player := false
var is_dead := false

var _gravity: float = 22.0
var _patrol_index := 0
var _state_timer := 0.0
var _fire_timer := 0.0
var _search_timer := 0.0
var _reaction := 0.0
var _player: Player = null
var _flash: OmniLight3D
var _muzzle_mesh: MeshInstance3D
var _idle_look := 0.0
var _was_alerted := false


func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 22.0))
	_load_model()
	_build_muzzle()
	_reaction = alert_delay * randf_range(0.7, 1.4)
	_fire_timer = randf_range(0.4, fire_interval)
	if agent:
		agent.path_desired_distance = 1.0
		agent.target_desired_distance = 1.4
		agent.avoidance_enabled = true
		agent.radius = 0.9
	_pick_patrol_target()


func _load_model() -> void:
	if not ResourceLoader.exists(model_path):
		push_warning("Enemy: model missing %s" % model_path)
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	inst.name = "CharacterModel"
	inst.scale = Vector3.ONE * character_height
	model_root.add_child(inst)


func _build_muzzle() -> void:
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.4)
	_flash.light_energy = 0.0
	_flash.omni_range = 6.0
	add_child(_flash)
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	_muzzle_mesh = MeshInstance3D.new()
	_muzzle_mesh.mesh = q
	_muzzle_mesh.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.85, 0.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_muzzle_mesh.material_override = mat
	add_child(_muzzle_mesh)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_state_timer += delta
	if not is_on_floor():
		velocity.y -= _gravity * delta

	_acquire_player()
	var can_see := _can_see_player()

	match state:
		State.PATROL:
			_do_patrol(delta, can_see)
		State.ALERT:
			_do_alert(delta, can_see)
		State.ATTACK:
			_do_attack(delta, can_see)
		State.SEARCH:
			_do_search(delta, can_see)
		State.COVER:
			_do_cover(delta, can_see)

	move_and_slide()
	_face_movement(delta)


func _acquire_player() -> void:
	if _player == null or not is_instance_valid(_player):
		var n := get_tree().get_first_node_in_group("player")
		_player = n as Player if n is Player else null


func _can_see_player() -> bool:
	if _player == null:
		return false
	var eye := global_position + Vector3(0, 1.5 * character_height, 0)
	var target := _player.global_position + Vector3(0, 1.2, 0)
	var to_target := target - eye
	var dist := to_target.length()
	if dist > view_range:
		return false
	var forward := -global_transform.basis.z
	var angle := rad_to_deg(forward.angle_to(Vector3(to_target.x, 0, to_target.z).normalized()))
	var limit := fov_degrees * 0.5
	if state == State.ATTACK or state == State.ALERT or state == State.COVER:
		limit = 140.0
	if angle > limit:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, target, 1)
	q.exclude = [get_rid()]
	var res := space.intersect_ray(q)
	return res.is_empty()


func _set_state(s: int) -> void:
	if state == s:
		return
	state = s
	_state_timer = 0.0


func _raise_alert() -> void:
	if state == State.ATTACK or state == State.ALERT:
		return
	if _player:
		last_known_position = _player.global_position
	_set_state(State.ALERT)
	_reaction = alert_delay * randf_range(0.8, 1.3)
	AudioManager.play_sfx_3d("enemy_alert", global_position, -4.0)
	if not _was_alerted:
		_was_alerted = true
		engaged.emit(self)
	# propagate alert to nearby squad members
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == self or not (e is Enemy):
			continue
		var other := e as Enemy
		if other.is_dead:
			continue
		if global_position.distance_to(other.global_position) < 55.0 and other.state == State.PATROL:
			other.receive_alert(last_known_position)


func receive_alert(pos: Vector3) -> void:
	if is_dead or state == State.ATTACK:
		return
	last_known_position = pos
	_set_state(State.ALERT)
	_reaction = alert_delay


func _do_patrol(delta: float, can_see: bool) -> void:
	if can_see:
		_raise_alert()
		return
	_move_towards_current_target(delta, move_speed * 0.55)
	if _navigation_finished():
		_idle_look += delta
		rotation.y += delta * 0.6
		if _idle_look > 2.2:
			_idle_look = 0.0
			_pick_patrol_target()


func _do_alert(delta: float, can_see: bool) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	if _player:
		_look_at_flat(_player.global_position, delta, 4.0)
	if can_see:
		last_known_position = _player.global_position
	if _state_timer > _reaction:
		_set_state(State.ATTACK if can_see else State.SEARCH)


func _do_attack(delta: float, can_see: bool) -> void:
	var dist := 0.0
	if _player:
		dist = global_position.distance_to(_player.global_position)
		_look_at_flat(_player.global_position, delta, 6.0)
	if can_see and _player:
		last_known_position = _player.global_position
		# keep a sensible engagement distance
		if dist < 18.0:
			_move_towards_position(last_known_position * -1.0 + global_position * 2.0, delta, move_speed)
		elif dist > 70.0:
			_move_towards_position(last_known_position, delta, move_speed)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		_shoot_at_player(dist)
	else:
		_set_state(State.SEARCH)
		_search_timer = 0.0


func _do_search(delta: float, can_see: bool) -> void:
	if can_see:
		_raise_alert()
		return
	_search_timer += delta
	_move_towards_position(last_known_position, delta, move_speed * 0.8)
	if _state_timer > 12.0 or (_search_timer > 1.0 and _navigation_finished()):
		_set_state(State.PATROL)
		_pick_patrol_target()


func _do_cover(delta: float, can_see: bool) -> void:
	if cover_points.is_empty():
		_set_state(State.ATTACK)
		return
	_move_towards_position(cover_points[0], delta, move_speed)
	if can_see:
		_shoot_at_player(global_position.distance_to(_player.global_position))
	if _state_timer > 6.0:
		_set_state(State.ATTACK)


func _pick_patrol_target() -> void:
	if patrol_points.is_empty():
		return
	_patrol_index = (_patrol_index + 1) % patrol_points.size()
	if agent:
		agent.target_position = patrol_points[_patrol_index]


func _move_towards_current_target(delta: float, speed: float) -> void:
	if agent == null:
		return
	_move_towards_position(agent.target_position, delta, speed)


func _move_towards_position(target: Vector3, delta: float, speed: float) -> void:
	if agent == null:
		return
	if agent.target_position.distance_to(target) > 1.5:
		agent.target_position = target
	var path := agent.get_current_navigation_path()
	var next := agent.get_next_path_position()
	if path.size() <= 1:
		next = target        # fallback: steer straight at the target
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.2:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		return
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed


func _navigation_finished() -> bool:
	if agent == null:
		return true
	return agent.is_navigation_finished()


func _look_at_flat(target: Vector3, delta: float, speed: float) -> void:
	var d := target - global_position
	d.y = 0.0
	if d.length() < 0.1:
		return
	var desired := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, desired, clampf(speed * delta, 0.0, 1.0))


func _face_movement(delta: float) -> void:
	if state == State.ATTACK or state == State.ALERT:
		return
	var v := Vector3(velocity.x, 0.0, velocity.z)
	if v.length() < 0.4:
		return
	var desired := atan2(-v.x, -v.z)
	rotation.y = lerp_angle(rotation.y, desired, clampf(4.0 * delta, 0.0, 1.0))


func _shoot_at_player(distance: float) -> void:
	_fire_timer -= get_physics_process_delta_time()
	if _fire_timer > 0.0 or _player == null:
		return
	_fire_timer = fire_interval * randf_range(0.8, 1.35)
	_muzzle_flash()
	AudioManager.play_sfx_3d("assault_fire", global_position, 2.0)
	var chance := accuracy
	chance *= clampf(1.0 - distance / 160.0, 0.15, 1.0)
	if _player != null and not _player.is_dead and randf() < chance:
		_player.take_damage(enemy_damage, global_position)
	else:
		AudioManager.play_sfx("bullet_whizz", -10.0)


func _muzzle_flash() -> void:
	if _flash == null:
		return
	_flash.position = Vector3(0, 1.35, -0.45)
	_flash.light_energy = 2.0
	_muzzle_mesh.visible = true
	_muzzle_mesh.position = Vector3(0.15, 1.25, -0.75)
	var tw := create_tween()
	tw.tween_property(_flash, "light_energy", 0.0, 0.08)
	tw.parallel().tween_property(_muzzle_mesh, "scale", Vector3.ONE * 0.1, 0.08)
	tw.tween_callback(func() -> void:
		_muzzle_mesh.visible = false
		_muzzle_mesh.scale = Vector3.ONE)


func take_bullet(damage: float, hit_position: Vector3, shooter_position: Vector3) -> Dictionary:
	if is_dead:
		return {"hit": false, "killed": false, "headshot": false}
	var head_y := global_position.y + 1.32 * character_height
	var headshot := hit_position.y >= head_y
	var applied := damage * (2.6 if headshot else 1.0)
	health -= applied
	var distance := shooter_position.distance_to(global_position)
	_raise_alert()
	last_known_position = shooter_position
	if health <= 0.0:
		_die(headshot, distance)
		return {"hit": true, "killed": true, "headshot": headshot}
	AudioManager.play_sfx_3d("enemy_pain", global_position, 0.0)
	if randf() < 0.45 and not cover_points.is_empty():
		var nearest: Vector3 = cover_points[0]
		var best := INF
		for c in cover_points:
			var d: float = c.distance_to(global_position)
			if d < best:
				best = d
				nearest = c
		cover_points = [nearest]
		_set_state(State.COVER)
		_state_timer = 0.0
	return {"hit": true, "killed": false, "headshot": headshot}


func _die(headshot: bool, distance: float) -> void:
	is_dead = true
	state = State.DEAD
	remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 0
	if body_shape:
		body_shape.disabled = true
	if agent:
		agent.avoidance_enabled = false
	AudioManager.play_sfx_3d("enemy_death", global_position, 0.0)
	killed.emit(self, headshot, distance)
	var tw := create_tween()
	tw.tween_property(model_root, "rotation:x", -1.5, 0.55).set_trans(Tween.TRANS_QUAD)
	_muzzle_mesh.visible = false
	await get_tree().create_timer(9.0).timeout
	if is_instance_valid(self):
		queue_free()


func health_fraction() -> float:
	return clampf(health / max_health, 0.0, 1.0)


func is_hostile_alive() -> bool:
	return not is_dead


func set_patrol_path(points: Array[Vector3]) -> void:
	patrol_points = points
	if not patrol_points.is_empty() and agent:
		agent.target_position = patrol_points[0]


func set_cover_points(points: Array[Vector3]) -> void:
	cover_points = points
