class_name WeaponSystem
extends Node3D
## Weapon handling: 3D viewmodel, hitscan ballistics, recoil, reload, bolt cycle,
## weapon switching and the optical scope (FOV zoom + overlay signal).
## Attached under the player camera as "WeaponHolder".

signal ammo_changed(magazine: int, reserve: int, weapon_id: String)
signal weapon_changed(weapon: WeaponData)
signal aim_changed(aiming: bool)
signal scoped_changed(scoped: bool)
signal shot_fired()
signal hit_confirmed(headshot: bool, distance: float, killed: bool)
signal target_info(distance: float, valid: bool)
signal reload_started(duration: float)

const HIT_MASK := 1 | 4 | 8          # world, enemies, props

@export var default_fov: float = 72.0
@export var hip_fov: float = 68.0

var loadout: Array[String] = []
var slot := 0
var weapon: WeaponData = null
var magazine: int = 0
var reserve: int = 0

var _ammo_state: Dictionary = {}     # weapon_id -> {"mag": int, "reserve": int}
var _model_root: Node3D
var _weapon_model: Node3D
var _muzzle: Marker3D
var _flash_light: OmniLight3D
var _flash_mesh: MeshInstance3D
var _tracers: Array[MeshInstance3D] = []
var _tracer_index := 0

var _fire_cooldown := 0.0
var _reload_timer := 0.0
var _reloading := false
var _bolt_timer := 0.0
var _aiming := false
var _scoped := false
var _zoom_index := 0
var _enabled := true
var _bob_time := 0.0
var _switching := false

var _base_offset := true


func _ready() -> void:
	if loadout.is_empty():
		loadout = _resolve_loadout()
	_build_viewmodel_helpers()
	_build_tracers()
	select_slot(0, true)


func _resolve_loadout() -> Array[String]:
	var out: Array[String] = []
	for id in GameState.loadout:
		if GameState.is_weapon_unlocked(id) and MissionDB.get_weapon(id) != null and not out.has(id):
			out.append(id)
	if out.is_empty():
		out.append(GameState.equipped_weapon if MissionDB.get_weapon(GameState.equipped_weapon) else "sniper_m24")
	return out


func _build_viewmodel_helpers() -> void:
	_model_root = Node3D.new()
	_model_root.name = "ViewModel"
	add_child(_model_root)

	_muzzle = Marker3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0.0, 0.02, -1.0)
	_model_root.add_child(_muzzle)

	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.82, 0.45)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 9.0
	_flash_light.position = Vector3(0.0, 0.02, -1.05)
	_model_root.add_child(_flash_light)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	_flash_mesh = MeshInstance3D.new()
	_flash_mesh.mesh = quad
	_flash_mesh.position = Vector3(0.0, 0.02, -1.06)
	_flash_mesh.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.45, 0.95)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mesh.material_override = mat
	_model_root.add_child(_flash_mesh)


func _build_tracers() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.92, 0.6, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for i in 6:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02, 0.02, 1.0)
		mi.mesh = bm
		mi.material_override = mat
		mi.visible = false
		mi.top_level = true
		var host := get_tree().current_scene
		if host != null:
			host.add_child(mi)
		else:
			add_child(mi)
		_tracers.append(mi)


# ---------------------------------------------------------------------------
# weapon selection
# ---------------------------------------------------------------------------
func select_slot(new_slot: int, silent: bool = false) -> void:
	if _switching:
		return
	new_slot = posmod(new_slot, maxi(1, loadout.size()))
	var id: String = loadout[new_slot]
	var wd: WeaponData = MissionDB.get_weapon(id)
	if wd == null:
		return
	if weapon != null and not silent:
		_store_ammo()
		_switching = true
		var tw := create_tween()
		tw.tween_property(_model_root, "position", Vector3(0.0, -0.6, 0.2), 0.16)
		await tw.finished
	slot = new_slot
	weapon = wd
	_apply_upgrades()
	_load_ammo(wd)
	_spawn_viewmodel(wd)
	_reset_aim()
	_fire_cooldown = 0.15
	_bolt_timer = 0.0
	_switching = false
	if not silent:
		AudioManager.play_sfx("weapon_switch")
		var tw2 := create_tween()
		tw2.tween_property(_model_root, "position", Vector3.ZERO, 0.18)
		SettingsManager.vibrate(15)
	weapon_changed.emit(wd)
	ammo_changed.emit(magazine, reserve, wd.id)


func next_weapon() -> void:
	select_slot(slot + 1)


func _apply_upgrades() -> void:
	if weapon != null:
		weapon = weapon.duplicate() as WeaponData
		var dmg_up := GameState.upgrade_level(weapon.id, "damage")
		var mag_up := GameState.upgrade_level(weapon.id, "magazine")
		weapon.damage = weapon.upgrade_damage(dmg_up)
		weapon.magazine_size = weapon.upgrade_magazine(mag_up)


func _load_ammo(wd: WeaponData) -> void:
	if not _ammo_state.has(wd.id):
		_ammo_state[wd.id] = {"mag": wd.magazine_size, "reserve": wd.reserve_ammo}
	var st: Dictionary = _ammo_state[wd.id]
	magazine = int(st["mag"])
	reserve = int(st["reserve"])


func _store_ammo() -> void:
	if weapon != null:
		_ammo_state[weapon.id] = {"mag": magazine, "reserve": reserve}


func _spawn_viewmodel(wd: WeaponData) -> void:
	if _weapon_model != null and is_instance_valid(_weapon_model):
		_weapon_model.queue_free()
		_weapon_model = null
	var model_scene: PackedScene = null
	if ResourceLoader.exists(wd.model_path):
		model_scene = load(wd.model_path) as PackedScene
	if model_scene == null:
		push_warning("WeaponSystem: model not found: %s" % wd.model_path)
		return
	var inst := model_scene.instantiate() as Node3D
	inst.name = "WeaponModel"
	# Right-hand placement, muzzle forward (-Z), slightly up and to the right.
	var muzzle_z: float = -1.02
	match wd.category:
		WeaponData.Category.PISTOL:
			muzzle_z = -0.28
		WeaponData.Category.ASSAULT:
			muzzle_z = -0.86
	var hold := Vector3(0.19, -0.17, -0.34)
	inst.position = hold
	inst.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	_model_root.add_child(inst)
	_weapon_model = inst
	_muzzle.position = Vector3(hold.x, hold.y + 0.02, hold.z + muzzle_z)
	_flash_light.position = _muzzle.position
	_flash_mesh.position = _muzzle.position


# ---------------------------------------------------------------------------
# firing
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not _enabled or weapon == null:
		return
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_bolt_timer = maxf(0.0, _bolt_timer - delta)
	if _reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	_update_viewmodel(delta)
	if _scoped:
		_scan_target()

	if OS.has_feature("mobile"):
		return
	if Input.is_action_pressed("fire") and (weapon.automatic or Input.is_action_just_pressed("fire")):
		try_fire()
	if Input.is_action_just_pressed("aim"):
		toggle_aim()
	if Input.is_action_just_pressed("reload"):
		start_reload()
	if Input.is_action_just_pressed("switch_weapon"):
		next_weapon()
	if Input.is_action_just_pressed("zoom_toggle") and _aiming:
		cycle_zoom()


func _update_viewmodel(delta: float) -> void:
	var player := _player()
	if player == null:
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var moving := clampf(speed / 5.0, 0.0, 1.0)
	_bob_time += delta * (6.0 + speed * 1.6)
	var bob := Vector3(sin(_bob_time) * 0.012, absf(cos(_bob_time)) * 0.010, 0.0) * moving
	if _aiming:
		bob *= 0.15
	var target := Vector3.ZERO
	if _aiming:
		target = Vector3(-0.19, 0.10, 0.10)   # bring the scope toward the eye
	var recoil_kick := Vector3(0.0, 0.0, _recoil_z())
	_model_root.position = _model_root.position.lerp(target + bob + recoil_kick, 8.0 * delta)
	if _aiming and weapon.scoped:
		_model_root.visible = false      # body/weapon never clips into the scope
	else:
		_model_root.visible = true


func _recoil_z() -> float:
	return 0.0


func _camera() -> Camera3D:
	var p := _player()
	if p == null:
		return null
	return p.camera


func _player() -> Player:
	var n := get_parent()
	while n != null and not (n is Player):
		n = n.get_parent()
	return n as Player


func try_fire() -> bool:
	if not _enabled or weapon == null or _switching:
		return false
	if _reloading or _bolt_timer > 0.0 or _fire_cooldown > 0.0:
		return false
	if magazine <= 0:
		AudioManager.play_sfx("dry_fire", -3.0)
		_fire_cooldown = 0.35
		start_reload()
		return false

	magazine -= 1
	_ammo_state[weapon.id] = {"mag": magazine, "reserve": reserve}
	_fire_cooldown = 1.0 / maxf(0.2, weapon.fire_rate)
	if weapon.bolt_action:
		_bolt_timer = maxf(0.45, 1.0 / maxf(0.2, weapon.fire_rate))
		get_tree().create_timer(0.22).timeout.connect(func() -> void:
			if weapon and weapon.bolt_action and is_inside_tree():
				AudioManager.play_sfx("bolt_cycle", -6.0))

	AudioManager.play_sfx(weapon.fire_sound, 1.0)
	_muzzle_flash()
	ammo_changed.emit(magazine, reserve, weapon.id)
	shot_fired.emit()

	var player := _player()
	if player:
		var recoil := weapon.recoil_vertical * (0.55 if _aiming else 1.0)
		var side := randf_range(-weapon.recoil_horizontal, weapon.recoil_horizontal)
		player.apply_recoil(recoil, side)
		SettingsManager.vibrate(35)
		_kick_camera(player)

	_do_hitscan()
	return true


func _kick_camera(player: Player) -> void:
	var cam: Camera3D = player.camera
	if cam == null:
		return
	var base := current_fov_target()
	var tw := create_tween()
	tw.tween_property(cam, "fov", base + 2.5 * weapon.muzzle_scale, 0.05)
	tw.tween_property(cam, "fov", base, 0.16)


func _muzzle_flash() -> void:
	_flash_mesh.visible = true
	_flash_mesh.scale = Vector3.ONE * randf_range(0.7, 1.25) * weapon.muzzle_scale
	_flash_light.light_energy = 3.2 * weapon.muzzle_scale
	var tw := create_tween()
	tw.tween_property(_flash_light, "light_energy", 0.0, 0.07)
	tw.parallel().tween_property(_flash_mesh, "scale", Vector3.ONE * 0.01, 0.08)
	tw.tween_callback(func() -> void: _flash_mesh.visible = false)


func _do_hitscan() -> void:
	var player := _player()
	if player == null:
		return
	var cam: Camera3D = player.camera
	if cam == null:
		return
	var origin := cam.global_position
	var dir := -cam.global_transform.basis.z
	var spread := aim_spread_deg()
	if spread > 0.001:
		var rad := deg_to_rad(spread)
		dir = dir.rotated(Vector3.UP, randf_range(-rad, rad))
		dir = dir.rotated(cam.global_transform.basis.x, randf_range(-rad, rad))
	var dist := weapon.max_range
	var end := origin + dir * dist
	var hit_point := end
	var collider: Object = null

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, end, HIT_MASK)
	q.collide_with_areas = false
	if player is CollisionObject3D:
		q.exclude = [player.get_rid()]
	var result := space.intersect_ray(q)
	if not result.is_empty():
		hit_point = result["position"]
		collider = result["collider"]
		dist = origin.distance_to(hit_point)

	_spawn_tracer(hit_point)
	if collider != null and collider.has_method("take_bullet"):
		var info: Dictionary = collider.take_bullet(weapon.damage, hit_point, origin)
		var killed := bool(info.get("killed", false))
		var headshot := bool(info.get("headshot", false))
		if bool(info.get("hit", true)):
			GameState.register_shot(true, dist, headshot)
			AudioManager.play_sfx("impact_flesh", -2.0)
			hit_confirmed.emit(headshot, dist, killed)
			SettingsManager.vibrate(50 if killed else 25)
		return

	# environment impact
	if collider != null:
		_impact_effect(hit_point)
		var groups: PackedStringArray = (collider as Node).get_groups() if collider is Node else PackedStringArray()
		if groups.has("metal"):
			AudioManager.play_sfx_3d("impact_metal", hit_point, -2.0)
		elif groups.has("wood"):
			AudioManager.play_sfx_3d("impact_wood", hit_point, -2.0)
		else:
			AudioManager.play_sfx_3d("impact_concrete", hit_point, -2.0)
	GameState.register_shot(false, dist, false)


func _impact_effect(pos: Vector3) -> void:
	var host := get_tree().current_scene
	if host == null:
		return
	var fx := GPUParticles3D.new()
	fx.amount = 8
	fx.lifetime = 0.5
	fx.one_shot = true
	fx.explosiveness = 1.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.3
	pm.scale_max = 0.8
	pm.color = Color(0.85, 0.78, 0.6)
	fx.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	fx.draw_pass_1 = sm
	host.add_child(fx)
	fx.global_position = pos
	fx.emitting = true
	get_tree().create_timer(1.2).timeout.connect(fx.queue_free)


func _spawn_tracer(hit_point: Vector3) -> void:
	var t := _tracers[_tracer_index]
	_tracer_index = (_tracer_index + 1) % _tracers.size()
	var start := _muzzle.global_position
	var length := start.distance_to(hit_point)
	if length < 0.5:
		return
	t.visible = true
	t.global_position = (start + hit_point) * 0.5
	t.look_at(hit_point, Vector3.UP)
	t.scale = Vector3(1.0, 1.0, length)
	var tw := create_tween()
	tw.tween_property(t, "scale:x", 0.01, 0.09)
	tw.parallel().tween_property(t, "scale:y", 0.01, 0.09)
	tw.tween_callback(func() -> void: t.visible = false)


# ---------------------------------------------------------------------------
# reloading / aiming
# ---------------------------------------------------------------------------
func start_reload() -> void:
	if weapon == null or _reloading or _switching:
		return
	if magazine >= weapon.magazine_size or reserve <= 0:
		if reserve <= 0:
			AudioManager.play_sfx("ui_error", -6.0)
		return
	_reloading = true
	_reload_timer = weapon.reload_time
	AudioManager.play_sfx("reload_out", -2.0)
	reload_started.emit(weapon.reload_time)
	get_tree().create_timer(weapon.reload_time * 0.55).timeout.connect(func() -> void:
		if is_inside_tree():
			AudioManager.play_sfx("reload_in", -2.0))


func _finish_reload() -> void:
	_reloading = false
	if weapon == null:
		return
	var needed := weapon.magazine_size - magazine
	var take := mini(needed, reserve)
	magazine += take
	reserve -= take
	_ammo_state[weapon.id] = {"mag": magazine, "reserve": reserve}
	ammo_changed.emit(magazine, reserve, weapon.id)


func toggle_aim() -> void:
	set_aim(not _aiming)


func set_aim(value: bool) -> void:
	if weapon == null:
		return
	_aiming = value and _enabled
	if _aiming and weapon.scoped:
		_scoped = true
	else:
		_scoped = false
	_zoom_index = 0
	var cam := _camera()
	if cam == null:
		aim_changed.emit(_aiming)
		scoped_changed.emit(_scoped)
		return
	var target_fov := current_fov_target()
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(cam, "fov", target_fov, weapon.scope_time)
	AudioManager.play_sfx("scope_in" if _scoped else "scope_out", -6.0)
	aim_changed.emit(_aiming)
	scoped_changed.emit(_scoped)


func _reset_aim() -> void:
	_aiming = false
	_scoped = false
	_zoom_index = 0
	var cam := _camera()
	if cam != null:
		cam.fov = default_fov
	aim_changed.emit(false)
	scoped_changed.emit(false)


func current_fov_target() -> float:
	if not _aiming or weapon == null:
		return default_fov
	if weapon.zoom_levels.size() > 0:
		return weapon.zoom_levels[clampi(_zoom_index, 0, weapon.zoom_levels.size() - 1)]
	return weapon.zoom_fov


func cycle_zoom() -> void:
	if weapon == null or weapon.zoom_levels.size() <= 1:
		return
	_zoom_index = (_zoom_index + 1) % weapon.zoom_levels.size()
	var cam := _camera()
	if cam != null:
		var tw := create_tween()
		tw.tween_property(cam, "fov", current_fov_target(), 0.15)
	AudioManager.play_sfx("scope_in", -8.0)


func aim_spread_deg() -> float:
	if weapon == null:
		return 1.0
	var spread := weapon.aim_spread if _aiming else weapon.hip_spread
	var player := _player()
	if player:
		match player.stance:
			Player.Stance.CROUCH:
				spread *= 0.75
			Player.Stance.PRONE:
				spread *= 0.5
		if Vector2(player.velocity.x, player.velocity.z).length() > 4.0:
			spread *= 1.6
	return spread


func is_aiming() -> bool:
	return _aiming


func is_scoped() -> bool:
	return _scoped


func zoom_level() -> int:
	return _zoom_index + 1


func zoom_magnification() -> float:
	if weapon == null or not _aiming:
		return 1.0
	var fov := current_fov_target()
	return default_fov / maxf(0.5, fov)


func reloading() -> bool:
	return _reloading


func reload_progress() -> float:
	if not _reloading or weapon == null:
		return 0.0
	return clampf(1.0 - _reload_timer / weapon.reload_time, 0.0, 1.0)


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		_reset_aim()


func _scan_target() -> void:
	var player := _player()
	if player == null:
		return
	var cam: Camera3D = player.camera
	if cam == null:
		return
	var space := get_world_3d().direct_space_state
	var origin := cam.global_position
	var dir := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 1000.0, HIT_MASK)
	q.collide_with_areas = false
	q.exclude = [player.get_rid()]
	var res := space.intersect_ray(q)
	if res.is_empty():
		target_info.emit(0.0, false)
	else:
		var d := origin.distance_to(res["position"])
		var is_enemy: bool = (res["collider"] as Node).is_in_group("enemy") if res["collider"] is Node else false
		target_info.emit(d, is_enemy)
