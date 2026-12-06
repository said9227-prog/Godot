class_name MissionManager
extends Node3D
## Runs the active mission: objectives, timers, win/lose evaluation, scoring,
## rewards and progress persistence.

signal objective_updated(text_ar: String, text_en: String, progress: float)
signal mission_timer_updated(seconds_left: float)
signal mission_completed(result: Dictionary)
signal mission_failed(result: Dictionary)
signal hud_message(ar: String, en: String)

@export var spawner_path: NodePath = ^"../EnemySpawner"
@export var level_builder_path: NodePath = ^"../Builder"

var mission: MissionData
var environment: EnvironmentData
var spawner: EnemySpawner
var builder: LevelBuilder
var is_running := false
var is_finished := false

var elapsed := 0.0
var kills := 0
var headshots := 0
var shots_at_start := 0
var hits_at_start := 0
var alerted := false
var recon_progress: Dictionary = {}     # node path -> seconds scanned
var recon_done := 0
var protect_ally: Node3D = null
var objective_done := false
var _waves := 0
var _wave_timer := 20.0
var _timer_left := 0.0
var _player: Player = null


func setup(m: MissionData, env: EnvironmentData, p: Player) -> void:
	mission = m
	environment = env
	_player = p
	spawner = get_node_or_null(spawner_path) as EnemySpawner
	builder = get_node_or_null(level_builder_path) as LevelBuilder
	if spawner:
		spawner.enemy_killed.connect(_on_enemy_killed)
		spawner.enemy_spawned.connect(_on_enemy_spawned)
	if builder:
		spawner.configure(builder.enemy_spawns, builder.patrol_sets, builder.cover_points)
	spawner.spawn_mission_enemies(m)
	shots_at_start = int(GameState.stats.get("shots_fired", 0))
	hits_at_start = int(GameState.stats.get("shots_hit", 0))
	_timer_left = m.time_limit
	_emit_objective()
	if m.objective_type == MissionData.ObjectiveType.PROTECT:
		_spawn_protect_ally()
	elif m.objective_type == MissionData.ObjectiveType.RECON:
		_spawn_recon_targets()
	is_running = true


func _spawn_protect_ally() -> void:
	var ally := Node3D.new()
	ally.name = "ProtectedAlly"
	ally.add_to_group("protect_target")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.height = 1.8
	cap.radius = 0.35
	shape.shape = cap
	shape.position.y = 0.9
	body.add_child(shape)
	ally.add_child(body)
	var packed := load("res://assets/models/characters/enemy_grunt.glb") as PackedScene
	if packed:
		var model := packed.instantiate() as Node3D
		model.set_meta("ally", true)
		ally.add_child(model)
	var pos := builder.pick_open_position(0.4) if builder else Vector3(0, 0, 0)
	ally.position = pos
	add_child(ally)
	ally.set_meta("health", mission.protect_health)
	protect_ally = ally
	# Visual marker above the ally so the player can find them.
	var label := Label3D.new()
	label.text = "VIP"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.3, 1.0, 0.6)
	label.position.y = 2.3
	label.font_size = 48
	label.no_depth_test = true
	ally.add_child(label)


func _spawn_recon_targets() -> void:
	var count := maxi(1, mission.objective_target)
	for i in count:
		var node := StaticBody3D.new()
		node.name = "ReconTarget%d" % i
		node.add_to_group("recon_target")
		node.collision_layer = 8
		node.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.4, 3.2, 2.4)
		shape.shape = box
		shape.position.y = 1.6
		node.add_child(shape)
		var mesh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.9
		cm.bottom_radius = 1.1
		cm.height = 3.0
		mesh.mesh = cm
		mesh.position.y = 1.5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.62, 0.15)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.55, 0.1)
		mat.emission_energy_multiplier = 1.6
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material_override = mat
		node.add_child(mesh)
		node.position = builder.pick_open_position(0.55) if builder else Vector3(0, 0, 20 + i * 12)
		add_child(node)
		recon_progress[node.get_path()] = 0.0


func _process(delta: float) -> void:
	if not is_running or is_finished:
		return
	elapsed += delta
	if mission.time_limit > 0.0:
		_timer_left = maxf(0.0, _timer_left - delta)
		mission_timer_updated.emit(_timer_left)
		if _timer_left <= 0.0:
			if mission.objective_type == MissionData.ObjectiveType.SURVIVE:
				_finish(true, "survived")
			elif mission.objective_type == MissionData.ObjectiveType.PROTECT and protect_ally != null:
				_finish(true, "defended")
			else:
				_finish(false, "timeout")
			return
	_update_objective_progress(delta)
	if mission.objective_type == MissionData.ObjectiveType.SURVIVE:
		_wave_timer -= delta
		if _wave_timer <= 0.0 and spawner and spawner.alive_count() < 9:
			_wave_timer = 22.0
			_waves += 1
			var center := _player.global_position + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
			spawner.spawn_wave(2 + mission.difficulty, center, 28.0, 0.2)


func _update_objective_progress(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	match mission.objective_type:
		MissionData.ObjectiveType.ELIMINATE:
			if kills >= mission.objective_target:
				_finish(true, "eliminated")
		MissionData.ObjectiveType.ASSASSINATE:
			if spawner and not spawner.officer_alive() and elapsed > 1.0:
				_finish(true, "assassinated")
		MissionData.ObjectiveType.PROTECT:
			if protect_ally == null:
				return
			var hp := float(protect_ally.get_meta("health", mission.protect_health))
			if hp <= 0.0:
				_finish(false, "vip_lost")
		MissionData.ObjectiveType.REACH:
			if kills >= mission.objective_target and builder:
				if _player.global_position.distance_to(builder.extraction_point()) < 9.0:
					_finish(true, "extracted")
		MissionData.ObjectiveType.RECON:
			_scan_recon_targets(delta)
			if recon_done >= mission.objective_target:
				_finish(true, "recon_complete")
		MissionData.ObjectiveType.SURVIVE:
			pass
	_emit_objective()


func _scan_recon_targets(delta: float) -> void:
	var cam := _player.camera
	var space := _player.get_world_3d().direct_space_state
	var origin := cam.global_position
	var end := origin - cam.global_transform.basis.z * 400.0
	var q := PhysicsRayQueryParameters3D.create(origin, end, 8)
	var res := space.intersect_ray(q)
	if res.is_empty():
		return
	var collider: Object = res["collider"]
	if not (collider is Node):
		return
	var node := collider as Node
	if not node.is_in_group("recon_target"):
		return
	if not _player.weapon_system.is_aiming():
		return
	var key := ""
	var node_path := String(node.get_path())
	for p in recon_progress.keys():
		if node_path == String(p):
			key = String(p)
			break
	if key == "":
		return
	if float(recon_progress[key]) >= 100.0:
		return
	recon_progress[key] = float(recon_progress[key]) + delta * 60.0
	if float(recon_progress[key]) >= 100.0:
		recon_done += 1
		hud_message.emit("تم مسح هدف", "Target scanned")
		AudioManager.play_sfx("xp_gain", -6.0)
		if node is Node3D:
			(node as Node3D).visible = false
			node.set_collision_layer_value(3, false)


func _emit_objective() -> void:
	var progress := 0.0
	var ar := ""
	var en := ""
	match mission.objective_type:
		MissionData.ObjectiveType.ELIMINATE:
			progress = float(kills) / float(maxi(1, mission.objective_target))
			ar = "القضاء على الأعداء: %d/%d" % [mini(kills, mission.objective_target), mission.objective_target]
			en = "Eliminate hostiles: %d/%d" % [mini(kills, mission.objective_target), mission.objective_target]
		MissionData.ObjectiveType.ASSASSINATE:
			progress = 0.0 if (spawner and spawner.officer_alive()) else 1.0
			ar = "تصفية القائد" if progress < 1.0 else "تمت تصفية القائد"
			en = "Neutralise the HVT" if progress < 1.0 else "HVT neutralised"
		MissionData.ObjectiveType.PROTECT:
			var hp := float(protect_ally.get_meta("health", mission.protect_health)) if protect_ally else 0.0
			progress = clampf(hp / maxf(1.0, mission.protect_health), 0.0, 1.0)
			ar = "حماية الشخصية: %d%%" % int(progress * 100.0)
			en = "Protect the VIP: %d%%" % int(progress * 100.0)
		MissionData.ObjectiveType.SURVIVE:
			progress = 1.0 - (_timer_left / maxf(1.0, mission.time_limit))
			ar = "الصمود حتى نهاية الاشتباك"
			en = "Survive until the engagement ends"
		MissionData.ObjectiveType.RECON:
			progress = float(recon_done) / float(maxi(1, mission.objective_target))
			ar = "مسح الأهداف: %d/%d" % [recon_done, mission.objective_target]
			en = "Scan objectives: %d/%d" % [recon_done, mission.objective_target]
		MissionData.ObjectiveType.REACH:
			progress = clampf(float(kills) / float(maxi(1, mission.objective_target)), 0.0, 0.99)
			ar = "الوصول إلى نقطة الاستخلاص بعد التطهير"
			en = "Reach extraction after clearing hostiles"
	objective_updated.emit(ar, en, clampf(progress, 0.0, 1.0))


func _on_enemy_killed(enemy: Enemy, headshot: bool, _distance: float) -> void:
	kills += 1
	if headshot:
		headshots += 1
	if enemy.is_officer:
		hud_message.emit("تم القضاء على القائد", "HVT down")
		if mission.objective_type == MissionData.ObjectiveType.ASSASSINATE:
			await get_tree().create_timer(0.8).timeout
			if is_running and not is_finished:
				_finish(true, "assassinated")


func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.engaged.connect(_on_enemy_engaged)


func _on_enemy_engaged(_enemy: Enemy) -> void:
	if not alerted:
		alerted = true
		hud_message.emit("تم كشفك! العدو في حالة تأهب", "You have been spotted!")


func damage_ally(amount: float) -> void:
	if protect_ally == null:
		return
	var hp := float(protect_ally.get_meta("health", mission.protect_health)) - amount
	protect_ally.set_meta("health", maxf(0.0, hp))


func player_died() -> void:
	if is_running and not is_finished:
		_finish(false, "killed")


func _finish(success: bool, reason: String) -> void:
	if is_finished:
		return
	is_finished = true
	is_running = false
	var shots := int(GameState.stats.get("shots_fired", 0)) - shots_at_start
	var hits := int(GameState.stats.get("shots_hit", 0)) - hits_at_start
	var accuracy := float(hits) / float(maxi(1, shots))
	var score := _compute_score(success, accuracy)
	var stars := mission.stars_for_score(score) if success else 0
	var result := {
		"success": success,
		"reason": reason,
		"mission_id": mission.id,
		"mission_order": mission.order,
		"title_ar": mission.title_ar,
		"title_en": mission.title_en,
		"score": score,
		"stars": stars,
		"time": elapsed,
		"kills": kills,
		"headshots": headshots,
		"shots": shots,
		"hits": hits,
		"accuracy": accuracy,
		"stealth": success and not alerted,
		"xp": int(mission.reward_xp * (1.0 + 0.25 * (stars - 1))) if success else int(mission.reward_xp * 0.15),
		"credits": int(mission.reward_credits * (0.75 + 0.25 * stars)) if success else int(mission.reward_credits * 0.1),
		"difficulty": mission.difficulty,
		"environment": mission.environment_id,
	}
	GameState.record_mission(mission, result)
	AchievementsSystem.check_all()
	SaveManager.save_progress()
	if success:
		AudioManager.play_sfx("mission_success")
		mission_completed.emit(result)
	else:
		AudioManager.play_sfx("mission_fail")
		mission_failed.emit(result)


func _compute_score(success: bool, accuracy: float) -> int:
	if not success:
		return int(kills * 25 + headshots * 40 + accuracy * 60.0)
	var base := kills * 80 + headshots * 120 + int(accuracy * 400.0)
	base += mission.difficulty * 150
	if not alerted:
		base += 300
	if mission.time_limit > 0.0:
		base += int(clampf(_timer_left / mission.time_limit, 0.0, 1.0) * 250.0)
	return base

