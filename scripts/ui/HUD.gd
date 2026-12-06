extends CanvasLayer
## In-game HUD: objective tracking, ammo, health, stance, minimap, scope overlay
## and the full mobile touch control layer (multi-touch: move + look + fire).

const FONT_AR: Font = preload("res://assets/fonts/NotoSansArabic.ttf")

@onready var root: Control = $Root
@onready var mission_title: Label = $Root/TopLeft/MissionTitle
@onready var objective_label: Label = $Root/TopLeft/ObjectiveLabel
@onready var objective_bar: ProgressBar = $Root/TopLeft/ObjectiveBar
@onready var timer_label: Label = $Root/TopRight/TimerLabel
@onready var kills_label: Label = $Root/TopRight/KillsLabel
@onready var fps_label: Label = $Root/TopRight/FpsLabel
@onready var crosshair: Control = $Root/Crosshair
@onready var distance_label: Label = $Root/CenterInfo/DistanceLabel
@onready var zoom_label: Label = $Root/CenterInfo/ZoomLabel
@onready var health_bar: ProgressBar = $Root/BottomLeft/HealthBar
@onready var health_label: Label = $Root/BottomLeft/HealthLabel
@onready var stance_label: Label = $Root/BottomLeft/StanceLabel
@onready var weapon_label: Label = $Root/BottomRight/WeaponLabel
@onready var ammo_label: Label = $Root/BottomRight/AmmoLabel
@onready var reload_bar: ProgressBar = $Root/ReloadBar
@onready var message_label: Label = $Root/MessageLabel
@onready var hit_marker: Control = $Root/HitMarker
@onready var damage_flash: ColorRect = $Root/DamageFlash
@onready var scope_overlay: Node = $Root/ScopeOverlay
@onready var minimap: Node = $Root/MinimapFrame/Minimap
@onready var joystick: VirtualJoystick = $Root/Joystick
@onready var buttons_root: Control = $Root/Buttons
@onready var fire_button: TouchButton = $Root/Buttons/FireButton
@onready var scope_button: TouchButton = $Root/Buttons/ScopeButton
@onready var reload_button: TouchButton = $Root/Buttons/ReloadButton
@onready var jump_button: TouchButton = $Root/Buttons/JumpButton
@onready var crouch_button: TouchButton = $Root/Buttons/CrouchButton
@onready var prone_button: TouchButton = $Root/Buttons/ProneButton
@onready var switch_button: TouchButton = $Root/Buttons/SwitchButton
@onready var pause_button: TouchButton = $Root/Buttons/PauseButton

var player: Player
var mission_manager: MissionManager
var spawner: EnemySpawner
var builder: LevelBuilder
var weapon_system: WeaponSystem

var _look_index := -1
var _look_last := Vector2.ZERO
var _touch_buttons: Array[TouchButton] = []
var _message_timer := 0.0
var _hit_timer := 0.0
var _handled_touch_button: Dictionary = {}
var _stance_toggle_crouch := false


func setup(p: Player, mm: MissionManager, sp: EnemySpawner, b: LevelBuilder) -> void:
	player = p
	mission_manager = mm
	spawner = sp
	builder = b
	weapon_system = player.weapon_system

	_touch_buttons.clear()
	for c in buttons_root.get_children():
		if c is TouchButton:
			_touch_buttons.append(c as TouchButton)

	player.health_changed.connect(_on_health_changed)
	player.stance_changed.connect(_on_stance_changed)
	player.damaged.connect(_on_player_damaged)
	weapon_system.ammo_changed.connect(_on_ammo_changed)
	weapon_system.weapon_changed.connect(_on_weapon_changed)
	weapon_system.scoped_changed.connect(_on_scoped_changed)
	weapon_system.target_info.connect(_on_target_info)
	weapon_system.hit_confirmed.connect(_on_hit_confirmed)
	mission_manager.objective_updated.connect(_on_objective_updated)
	mission_manager.mission_timer_updated.connect(_on_timer_updated)
	spawner.enemy_killed.connect(_on_enemy_killed)

	if minimap.has_method("setup"):
		minimap.call("setup", player, spawner, builder)

	fire_button.pressed_signal.connect(func() -> void: pass)
	fire_button.released_signal.connect(func() -> void: pass)
	scope_button.pressed_signal.connect(_on_scope_pressed)
	reload_button.pressed_signal.connect(func() -> void: weapon_system.start_reload())
	jump_button.pressed_signal.connect(func() -> void: player.jump())
	crouch_button.pressed_signal.connect(func() -> void: player.toggle_crouch())
	prone_button.pressed_signal.connect(func() -> void: player.toggle_prone())
	switch_button.pressed_signal.connect(func() -> void: weapon_system.next_weapon())
	pause_button.pressed_signal.connect(_on_pause_pressed)

	if mission_manager.mission != null:
		mission_title.text = mission_manager.mission.title(SettingsManager.language)
	health_bar.max_value = player.max_health
	health_bar.value = player.health
	reload_bar.visible = false
	hit_marker.modulate.a = 0.0
	damage_flash.color.a = 0.0
	fps_label.visible = SettingsManager.show_fps
	_apply_language()
	_on_weapon_changed(weapon_system.weapon)
	_on_ammo_changed(weapon_system.magazine, weapon_system.reserve, weapon_system.weapon.id if weapon_system.weapon else "")


func _apply_language() -> void:
	var ar := SettingsManager.language == "ar"
	kills_label.text = ("%d قتيل" if ar else "%d kills") % spawner.total_killed
	stance_label.text = player.current_stance_name(SettingsManager.language)
	crouch_button.glyph = "انحناء" if ar else "CROUCH"
	prone_button.glyph = "استلقاء" if ar else "PRONE"
	jump_button.glyph = "قفز" if ar else "JUMP"
	switch_button.glyph = "تبديل" if ar else "SWAP"
	reload_button.glyph = "تلقيم" if ar else "RELOAD"
	scope_button.glyph = "منظار" if ar else "SCOPE"
	fire_button.glyph = "إطلاق" if ar else "FIRE"
	pause_button.glyph = "II"


func _process(delta: float) -> void:
	if player == null or weapon_system == null or not is_instance_valid(player):
		return
	if mission_manager == null or spawner == null:
		return
	player.set_move_input(joystick.value)

	# Held fire → supports automatic weapons and bolt cycling cadence.
	if fire_button.is_pressed and not player.is_dead:
		weapon_system.try_fire()

	if SettingsManager.show_fps:
		fps_label.text = "%d FPS" % int(PerfManager.current_fps)

	# reload progress
	if weapon_system.reloading():
		reload_bar.visible = true
		reload_bar.value = weapon_system.reload_progress() * 100.0
	else:
		reload_bar.visible = false

	# crosshair spread feedback
	var spread := weapon_system.aim_spread_deg()
	var offset := clampf(spread * 6.0, 4.0, 26.0)
	var half := crosshair.size * 0.5
	if crosshair.get_child_count() >= 4:
		var l := crosshair.get_child(0) as ColorRect
		var r := crosshair.get_child(1) as ColorRect
		var t := crosshair.get_child(2) as ColorRect
		var b := crosshair.get_child(3) as ColorRect
		if l: l.position = Vector2(half.x - offset - l.size.x, half.y - l.size.y * 0.5)
		if r: r.position = Vector2(half.x + offset, half.y - r.size.y * 0.5)
		if t: t.position = Vector2(half.x - t.size.x * 0.5, half.y - offset - t.size.y)
		if b: b.position = Vector2(half.x - b.size.x * 0.5, half.y + offset)

	if sense_scoped_readout(delta):
		pass

	if _message_timer > 0.0:
		_message_timer -= delta
		message_label.modulate.a = clampf(_message_timer, 0.0, 1.0)
	if _hit_timer > 0.0:
		_hit_timer -= delta
		hit_marker.modulate.a = clampf(_hit_timer * 2.0, 0.0, 1.0)


func sense_scoped_readout(_delta: float) -> bool:
	if not weapon_system.is_aiming():
		return false
	if scope_overlay and scope_overlay.visible:
		scope_overlay.call("update_readout", _last_distance, _last_has_target,
			weapon_system.zoom_magnification(), weapon_system.magazine, weapon_system.reserve)
	return true


# ---------------------------------------------------------------------------
# touch routing (multi-touch capable)
# ---------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_on_touch_down(t.index, t.position)
		else:
			_on_touch_up(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joystick._touch_index:
			joystick.update_touch(d.index, d.position)
		elif d.index == _look_index:
			var delta := d.position - _look_last
			_look_last = d.position
			_apply_look(delta)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		# Allow mouse-look for desktop testing with the touch layout visible.
		pass


func _on_touch_down(index: int, pos: Vector2) -> void:
	for b in _touch_buttons:
		if b.visible and b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			_handled_touch_button[index] = b
			b.press()
			return
	if joystick.get_global_rect().has_point(pos):
		joystick.begin_touch(index, pos)
		return
	if _look_index == -1:
		_look_index = index
		_look_last = pos


func _on_touch_up(index: int) -> void:
	if _handled_touch_button.has(index):
		var b: TouchButton = _handled_touch_button[index]
		b.release()
		_handled_touch_button.erase(index)
	if index == joystick._touch_index:
		joystick.end_touch(index)
	if index == _look_index:
		_look_index = -1


func _apply_look(delta: Vector2) -> void:
	if player == null or player.is_dead:
		return
	var base := 0.0032 * SettingsManager.look_sensitivity
	var fov_factor := clampf(player.camera.fov / 72.0, 0.10, 1.0)
	if weapon_system.is_aiming():
		base *= SettingsManager.scope_sensitivity * 2.0
	add_look(player, delta * base * fov_factor)


func add_look(p: Player, v: Vector2) -> void:
	p.add_look(v)


# ---------------------------------------------------------------------------
# signal handlers
# ---------------------------------------------------------------------------
func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	var ar := SettingsManager.language == "ar"
	health_label.text = ("%d صحة" if ar else "%d HP") % int(current)
	var ratio := current / maxf(1.0, maximum)
	health_bar.modulate = Color(1.0, 0.35, 0.3) if ratio < 0.35 else Color(0.45, 1.0, 0.7)


func _on_stance_changed(_stance: int) -> void:
	stance_label.text = player.current_stance_name(SettingsManager.language)


func _on_player_damaged(amount: float) -> void:
	var tw := create_tween()
	damage_flash.color.a = clampf(0.18 + amount * 0.01, 0.12, 0.4)
	tw.tween_property(damage_flash, "color:a", 0.0, 0.45)


func _on_ammo_changed(mag: int, reserve_ammo: int, _weapon_id: String) -> void:
	var ar := SettingsManager.language == "ar"
	ammo_label.text = "%d / %d" % [mag, reserve_ammo]
	ammo_label.modulate = Color(1.0, 0.4, 0.3) if mag == 0 else Color(1, 1, 1)


func _on_weapon_changed(w: WeaponData) -> void:
	if w == null:
		return
	weapon_label.text = w.display_name(SettingsManager.language)
	ammo_label.text = "%d / %d" % [weapon_system.magazine, weapon_system.reserve]
	if scope_overlay and scope_overlay.has_method("update_readout"):
		scope_overlay.call("update_readout", 0.0, false, 1.0, weapon_system.magazine, weapon_system.reserve)


func _on_scoped_changed(scoped: bool) -> void:
	if scope_overlay and scope_overlay.has_method("set_state"):
		scope_overlay.call("set_state", scoped)
	crosshair.visible = not scoped
	distance_label.visible = not scoped
	zoom_label.visible = scoped
	scope_button.set_active(scoped)


func _on_scope_pressed() -> void:
	weapon_system.set_aim(not weapon_system.is_aiming())


var _last_distance := 0.0
var _last_has_target := false


func _on_target_info(distance: float, valid: bool) -> void:
	_last_distance = distance
	_last_has_target = valid
	var ar := SettingsManager.language == "ar"
	if distance > 0.0:
		distance_label.text = ("%d م" if ar else "%d m") % int(distance)
		distance_label.modulate = Color(1.0, 0.6, 0.25) if valid else Color(0.78, 0.88, 0.82)
	else:
		distance_label.text = ""


func _on_hit_confirmed(headshot: bool, distance: float, killed: bool) -> void:
	_hit_timer = 0.5
	hit_marker.modulate = Color(1.0, 0.25, 0.2) if headshot else Color(1, 1, 1)
	var ar := SettingsManager.language == "ar"
	if killed and headshot:
		show_message("إصابة في الرأس!", "Headshot!")
	elif killed:
		show_message("تم القضاء على الهدف", "Target down")
	if headshot:
		AudioManager.play_sfx("ui_hover", -4.0)


func _on_objective_updated(text_ar: String, text_en: String, progress: float) -> void:
	objective_label.text = text_ar if SettingsManager.language == "ar" else text_en
	objective_bar.max_value = 100.0
	objective_bar.value = progress * 100.0


func _on_timer_updated(seconds_left: float) -> void:
	var m := int(seconds_left) / 60
	var s := int(seconds_left) % 60
	timer_label.text = "%02d:%02d" % [m, s]
	timer_label.modulate = Color(1.0, 0.4, 0.3) if seconds_left < 20.0 else Color(1, 1, 1)


func _on_enemy_killed(_e: Enemy, _headshot: bool, _distance: float) -> void:
	var ar := SettingsManager.language == "ar"
	kills_label.text = ("%d قتيل" if ar else "%d kills") % spawner.total_killed


func _on_pause_pressed() -> void:
	var level := get_parent()
	if level and level.has_method("toggle_pause"):
		level.toggle_pause()


func show_message(ar: String, en: String) -> void:
	message_label.text = ar if SettingsManager.language == "ar" else en
	_message_timer = 2.4
	message_label.modulate.a = 1.0


func update_language() -> void:
	_apply_language()
	if mission_manager and mission_manager.mission:
		mission_title.text = mission_manager.mission.title(SettingsManager.language)
