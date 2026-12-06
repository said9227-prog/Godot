extends Node3D
## Level orchestrator: builds the theatre for the active mission, spawns the player,
## HUD and mission logic, and routes win/lose into the results screen.

const PLAYER_SCENE := "res://scenes/player/Player.tscn"
const HUD_SCENE := "res://scenes/ui/HUD.tscn"
const RESULTS_SCENE := "res://scenes/ui/ResultsScreen.tscn"
const PAUSE_SCENE := "res://scenes/ui/PauseMenu.tscn"

@export var environment_override: String = ""

@onready var builder: LevelBuilder = $Builder
@onready var spawner: EnemySpawner = $EnemySpawner
@onready var mission_manager: MissionManager = $MissionManager
@onready var nav_region: NavigationRegion3D = $NavRegion

var player: Player
var hud: Node
var mission: MissionData
var environment: EnvironmentData
var _pause_menu: CanvasLayer
var _finished := false


func _ready() -> void:
	mission = GameState.current_mission
	if mission == null:
		mission = MissionDB.missions_sorted()[0] if MissionDB.mission_count() > 0 else null
	if mission == null:
		push_error("LevelScene: no mission available")
		return
	var env_id := environment_override if environment_override != "" else mission.environment_id
	environment = MissionDB.get_environment(env_id)
	if environment == null:
		environment = MissionDB.all_environments()[0]
	GameState.current_environment = environment

	mission_manager.mission = mission
	mission_manager.environment = environment
	builder.build(environment, mission)
	spawn_player()
	spawn_hud()
	mission_manager.setup(mission, environment, player)
	mission_manager.mission_completed.connect(_on_mission_finished)
	mission_manager.mission_failed.connect(_on_mission_finished)
	mission_manager.hud_message.connect(_on_hud_message)
	player.died.connect(_on_player_died)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not OS.has_feature("mobile") else Input.MOUSE_MODE_VISIBLE
	AudioManager.play_music("combat")


func spawn_player() -> void:
	var packed := load(PLAYER_SCENE) as PackedScene
	player = packed.instantiate() as Player
	player.position = builder.player_spawn
	add_child(player)
	player.rotation.y = PI
	player.weapon_system.loadout = _build_loadout()
	player.weapon_system.select_slot(0, true)


func _build_loadout() -> Array[String]:
	var out: Array[String] = []
	for id in GameState.loadout:
		if GameState.is_weapon_unlocked(id) and MissionDB.get_weapon(id) != null and not out.has(id):
			out.append(id)
	if out.is_empty():
		out.append("sniper_m24")
	return out


func spawn_hud() -> void:
	var packed := load(HUD_SCENE) as PackedScene
	var hud_inst := packed.instantiate()
	hud = hud_inst
	add_child(hud_inst)
	hud.call("setup", player, mission_manager, spawner, builder)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _finished:
		toggle_pause()


func toggle_pause() -> void:
	if _pause_menu == null:
		var packed := load(PAUSE_SCENE) as PackedScene
		_pause_menu = packed.instantiate() as CanvasLayer
		add_child(_pause_menu)
		_pause_menu.resume_requested.connect(_on_resume)
		_pause_menu.settings_requested.connect(_on_settings)
		_pause_menu.abort_requested.connect(_on_abort)
	_pause_menu.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_resume() -> void:
	get_tree().paused = false
	_pause_menu.visible = false
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_settings() -> void:
	get_tree().paused = false
	_pause_menu.visible = false
	SceneLoader.goto("res://scenes/ui/SettingsMenu.tscn")


func _on_abort() -> void:
	get_tree().paused = false
	SaveManager.save_progress()
	SceneLoader.goto("res://scenes/ui/MissionSelect.tscn")


func _on_player_died() -> void:
	if mission_manager:
		mission_manager.player_died()


func _on_hud_message(ar: String, en: String) -> void:
	if hud and hud.has_method("show_message"):
		hud.call("show_message", ar, en)


func _on_mission_finished(result: Dictionary) -> void:
	if _finished:
		return
	_finished = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var packed := load(RESULTS_SCENE) as PackedScene
	var screen := packed.instantiate()
	add_child(screen)
	screen.call("setup", result)
