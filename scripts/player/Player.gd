class_name Player
extends CharacterBody3D
## First-person player character with stance handling, touch-friendly look input
## and recoil plumbing for the weapon system.

signal health_changed(current: float, maximum: float)
signal stance_changed(stance: int)
signal damaged(amount: float)
signal died()

enum Stance { STAND, CROUCH, PRONE }

const WALK_SPEED := 4.4
const SPRINT_SPEED := 6.0
const CROUCH_SPEED := 2.2
const PRONE_SPEED := 1.2
const ACCEL := 14.0
const JUMP_VELOCITY := 5.4

const STAND_HEIGHT := 1.75
const CROUCH_HEIGHT := 1.05
const PRONE_HEIGHT := 0.55
const STAND_EYE := 1.62
const CROUCH_EYE := 0.95
const PRONE_EYE := 0.45

@export var max_health: float = 100.0
@export var mouse_sensitivity: float = 0.0025

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera
@onready var weapon_system: WeaponSystem = $Head/Camera/WeaponHolder
@onready var collision: CollisionShape3D = $Collision

var health: float = 100.0
var stance: int = Stance.STAND
var move_input := Vector2.ZERO
var is_dead := false
var is_sprinting := false

var _pitch := 0.0
var _recoil := Vector2.ZERO
var _gravity: float = 22.0
var _step_distance := 0.0
var _eye_height := STAND_EYE
var _capsule: CapsuleShape3D


func _ready() -> void:
	add_to_group("player")
	health = max_health
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 22.0))
	_capsule = (collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	collision.shape = _capsule
	head.position.y = STAND_EYE
	health_changed.emit(health, max_health)
	_setup_desktop_mouse()


func _setup_desktop_mouse() -> void:
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := (event as InputEventMouseMotion).relative
		var sens := mouse_sensitivity * SettingsManager.look_sensitivity
		if weapon_system and weapon_system.is_aiming():
			sens *= SettingsManager.scope_sensitivity
		add_look(Vector2(motion.x, motion.y) * sens)


func add_look(delta: Vector2) -> void:
	if is_dead:
		return
	rotate_y(-delta.x)
	_pitch = clampf(_pitch - (delta.y if not SettingsManager.invert_y else -delta.y), -1.45, 1.45)
	head.rotation.x = _pitch + _recoil.x * 0.01
	rotation.y += _recoil.y * 0.0006


func set_move_input(v: Vector2) -> void:
	move_input = v.limit_length(1.0)


func apply_recoil(vertical_deg: float, horizontal_deg: float) -> void:
	_pitch = clampf(_pitch + deg_to_rad(vertical_deg), -1.45, 1.45)
	rotation.y += deg_to_rad(horizontal_deg) * 0.5
	_recoil.x = deg_to_rad(vertical_deg) * 0.35


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta

	var speed := WALK_SPEED
	match stance:
		Stance.CROUCH:
			speed = CROUCH_SPEED
		Stance.PRONE:
			speed = PRONE_SPEED
		Stance.STAND:
			is_sprinting = move_input.length() > 0.9 and weapon_system and not weapon_system.is_aiming()
			speed = SPRINT_SPEED if is_sprinting else WALK_SPEED

	var dir := (transform.basis * Vector3(move_input.x, 0.0, move_input.y)).normalized()
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * delta)

	if not is_on_floor() and is_sprinting:
		pass

	move_and_slide()
	_update_footsteps(delta)
	_update_eye(delta)


func _update_footsteps(delta: float) -> void:
	if not is_on_floor() or stance == Stance.PRONE:
		return
	var planar := Vector2(velocity.x, velocity.z).length()
	if planar < 0.6:
		return
	_step_distance += planar * delta
	var threshold := 2.4 if stance == Stance.CROUCH else (2.0 if is_sprinting else 2.1)
	if _step_distance >= threshold:
		_step_distance = 0.0
		AudioManager.play_sfx_3d("footstep", global_position, -12.0 if stance == Stance.CROUCH else -6.0)


func _update_eye(delta: float) -> void:
	var target_eye := STAND_EYE
	match stance:
		Stance.CROUCH:
			target_eye = CROUCH_EYE
		Stance.PRONE:
			target_eye = PRONE_EYE
	_eye_height = lerpf(_eye_height, target_eye, 10.0 * delta)
	head.position.y = _eye_height


func set_stance(new_stance: int) -> void:
	if is_dead or stance == new_stance:
		return
	stance = new_stance
	var target_height := STAND_HEIGHT
	match stance:
		Stance.CROUCH:
			target_height = CROUCH_HEIGHT
		Stance.PRONE:
			target_height = PRONE_HEIGHT
	_capsule.height = target_height
	collision.position.y = target_height * 0.5
	AudioManager.play_sfx("crouch")
	SettingsManager.vibrate(18)
	stance_changed.emit(stance)


func toggle_crouch() -> void:
	set_stance(Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH)


func toggle_prone() -> void:
	set_stance(Stance.STAND if stance == Stance.PRONE else Stance.PRONE)


func jump() -> void:
	if is_dead:
		return
	if stance != Stance.STAND:
		set_stance(Stance.STAND)
		return
	if is_on_floor():
		velocity.y = JUMP_VELOCITY


func take_damage(amount: float, _from_position: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	damaged.emit(amount)
	AudioManager.play_sfx("player_hit", -4.0)
	SettingsManager.vibrate(60)
	if health <= 0.0:
		_die()


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func _die() -> void:
	is_dead = true
	if weapon_system:
		weapon_system.set_enabled(false)
	velocity = Vector3.ZERO
	camera.rotation_degrees.z = 18.0
	died.emit()


func camera_fov() -> float:
	return camera.fov


func set_fov(value: float) -> void:
	if camera != null:
		camera.fov = value


func current_stance_name(lang: String = "ar") -> String:
	var ar := ["واقف", "منحني", "مستلقٍ"]
	var en := ["STANDING", "CROUCHED", "PRONE"]
	return ar[stance] if lang == "ar" else en[stance]
