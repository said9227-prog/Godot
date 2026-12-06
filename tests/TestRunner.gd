extends Node
## Headless validation suite for QANAS PRO.
## Run:  godot --headless --path . res://tests/TestRunner.tscn
## Exits with code 0 when everything passes, 1 otherwise.

var checks := 0
var failures := 0
var _lines: Array[String] = []


func _ready() -> void:
	print("=".repeat(64))
	print("QANAS PRO — automated validation")
	print("Godot: ", Engine.get_version_info()["string"])
	print("=".repeat(64))
	await get_tree().process_frame
	_test_scripts_parse()
	_test_databases()
	_test_assets()
	_test_audio()
	_test_scenes_load()
	_test_player_and_weapon()
	_test_save_roundtrip()
	_test_achievements()
	await _test_level_build()
	_report()


func check(condition: bool, label: String) -> bool:
	checks += 1
	if condition:
		print("  [PASS] ", label)
		_lines.append("PASS  " + label)
	else:
		failures += 1
		print("  [FAIL] ", label)
		_lines.append("FAIL  " + label)
	return condition


func section(name: String) -> void:
	print("\n-- ", name)
	_lines.append("\n== " + name + " ==")


# ---------------------------------------------------------------------------
func _test_scripts_parse() -> void:
	section("GDScript parse")
	var files: Array[String] = []
	_collect("res://scripts", ".gd", files)
	_collect("res://tests", ".gd", files)
	check(files.size() >= 20, "found %d script files" % files.size())
	var bad: Array[String] = []
	for f in files:
		var res := load(f)
		if res == null:
			bad.append(f)
	check(bad.is_empty(), "all %d scripts compile (%s)" % [files.size(), ", ".join(bad)])


func _collect(dir_path: String, suffix: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		var full := dir_path.path_join(f)
		if dir.current_is_dir():
			_collect(full, suffix, out)
		elif f.ends_with(suffix):
			out.append(full)
		f = dir.get_next()
	dir.list_dir_end()


func _test_databases() -> void:
	section("Resource databases")
	check(MissionDB.mission_count() == 15, "15 missions loaded (%d)" % MissionDB.mission_count())
	check(MissionDB.all_weapons().size() == 6, "6 weapons loaded (%d)" % MissionDB.all_weapons().size())
	check(MissionDB.all_environments().size() == 8, "8 environments loaded (%d)" % MissionDB.all_environments().size())

	var orders: Array[int] = []
	var missing_env := 0
	for m in MissionDB.missions_sorted():
		orders.append(m.order)
		if MissionDB.get_environment(m.environment_id) == null:
			missing_env += 1
		if m.title_ar == "" or m.brief_ar == "" or m.objective_text_ar == "":
			missing_env += 1
	check(missing_env == 0, "every mission has an environment + Arabic content")
	check(orders == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
		"mission order 1..15 is continuous (%s)" % str(orders))

	var categories := {}
	for w in MissionDB.all_weapons():
		categories[w.category] = true
	check(categories.size() == 4, "all 4 weapon categories present (%d)" % categories.size())


func _test_assets() -> void:
	section("3D / texture assets")
	var models: Array[String] = []
	_collect("res://assets/models", ".glb", models)
	check(models.size() >= 30, "%d GLB models present" % models.size())

	var textures: Array[String] = []
	_collect("res://assets/textures", ".png", textures)
	check(textures.size() >= 12, "%d textures present" % textures.size())

	var missing: Array[String] = []
	for w in MissionDB.all_weapons():
		if not ResourceLoader.exists(w.model_path):
			missing.append(w.model_path)
	check(missing.is_empty(), "all weapon models resolve (%s)" % ", ".join(missing))

	var missing_env: Array[String] = []
	for e in MissionDB.all_environments():
		if not ResourceLoader.exists(e.ground_texture):
			missing_env.append(e.ground_texture)
	check(missing_env.is_empty(), "all environment ground textures resolve (%s)" % ", ".join(missing_env))

	# every GLB must load as a PackedScene and expose a mesh
	var broken: Array[String] = []
	for m in models:
		var packed := load(m) as PackedScene
		if packed == null:
			broken.append(m)
			continue
		var inst := packed.instantiate()
		var has_mesh := false
		for c in inst.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				has_mesh = true
		if not has_mesh:
			broken.append(m)
		inst.free()
	check(broken.is_empty(), "all GLB models instantiate with real meshes (%s)" % ", ".join(broken))


func _test_audio() -> void:
	section("Audio")
	var missing: Array[String] = []
	for key in AudioManager.SFX.keys():
		for path in AudioManager.SFX[key]:
			if not ResourceLoader.exists(String(path)):
				missing.append(String(path))
	for key in AudioManager.MUSIC.keys():
		if not ResourceLoader.exists(AudioManager.MUSIC[key]):
			missing.append(AudioManager.MUSIC[key])
	for key in AudioManager.AMBIENCE.keys():
		if not ResourceLoader.exists(AudioManager.AMBIENCE[key]):
			missing.append(AudioManager.AMBIENCE[key])
	check(missing.is_empty(), "all %d+ sound files resolve (%s)" % [
		AudioManager.SFX.size() + AudioManager.MUSIC.size() + AudioManager.AMBIENCE.size(),
		", ".join(missing)])
	var stream := load("res://assets/audio/sfx/weapon_sniper_fire_01.wav") as AudioStream
	check(stream != null and stream.get_length() > 0.2, "gunshot stream has real audio data")


func _test_scenes_load() -> void:
	section("Scenes")
	var scenes := [
		"res://scenes/main/Boot.tscn",
		"res://scenes/ui/MainMenu.tscn",
		"res://scenes/ui/MissionSelect.tscn",
		"res://scenes/ui/Briefing.tscn",
		"res://scenes/ui/WeaponShop.tscn",
		"res://scenes/ui/SettingsMenu.tscn",
		"res://scenes/ui/AchievementsMenu.tscn",
		"res://scenes/ui/ResultsScreen.tscn",
		"res://scenes/ui/PauseMenu.tscn",
		"res://scenes/ui/HUD.tscn",
		"res://scenes/player/Player.tscn",
		"res://scenes/enemies/Enemy.tscn",
		"res://scenes/levels/LevelBase.tscn",
		"res://scenes/levels/LevelCity.tscn",
		"res://scenes/levels/LevelVillage.tscn",
		"res://scenes/levels/LevelForest.tscn",
		"res://scenes/levels/LevelDesert.tscn",
		"res://scenes/levels/LevelMountain.tscn",
		"res://scenes/levels/LevelMilitary.tscn",
		"res://scenes/levels/LevelIndustrial.tscn",
		"res://scenes/levels/LevelCoastal.tscn",
	]
	var bad: Array[String] = []
	for path in scenes:
		if not ResourceLoader.exists(path):
			bad.append(path + " (missing)")
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			bad.append(path + " (not a PackedScene)")
			continue
		var inst := packed.instantiate()
		if inst == null:
			bad.append(path + " (instantiate failed)")
		else:
			inst.free()
	check(bad.is_empty(), "all %d scenes load and instantiate (%s)" % [scenes.size(), ", ".join(bad)])

	# main scene is a real scene that exists
	var main_scene := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	check(main_scene != "" and ResourceLoader.exists(main_scene),
		"main scene configured and present: %s" % main_scene)

	# HUD structure matches the controller contract
	var hud := (load("res://scenes/ui/HUD.tscn") as PackedScene).instantiate()
	var required_hud := [
		"Root/TopLeft/MissionTitle", "Root/TopLeft/ObjectiveLabel", "Root/BottomRight/AmmoLabel",
		"Root/Joystick", "Root/Buttons/FireButton", "Root/Buttons/ScopeButton",
		"Root/Buttons/ReloadButton", "Root/Buttons/CrouchButton", "Root/Buttons/ProneButton",
		"Root/Buttons/JumpButton", "Root/Buttons/SwitchButton", "Root/ScopeOverlay/Lens",
		"Root/ScopeOverlay/Readout/RangeLabel", "Root/MinimapFrame/Minimap",
	]
	var missing_nodes: Array[String] = []
	for p in required_hud:
		if hud.get_node_or_null(p) == null:
			missing_nodes.append(p)
	check(missing_nodes.is_empty(), "HUD exposes all control nodes (%s)" % ", ".join(missing_nodes))
	hud.free()


func _test_player_and_weapon() -> void:
	section("Player + weapon system")
	var packed := load("res://scenes/player/Player.tscn") as PackedScene
	var player := packed.instantiate()
	add_child(player)
	await get_tree().process_frame

	check(player.get_node_or_null("Head/Camera") is Camera3D, "camera rig present")
	check(player.get_node_or_null("Head/Camera/WeaponHolder") != null, "weapon holder under camera")
	check(player.health == player.max_health, "player starts at full health")
	check(player.stance == Player.Stance.STAND, "player starts standing")

	var ws: WeaponSystem = player.weapon_system
	check(ws != null and ws.weapon != null, "weapon equipped: %s" % (ws.weapon.id if ws.weapon else "none"))
	check(ws.magazine > 0, "magazine loaded (%d)" % ws.magazine)
	check(ws._weapon_model != null, "3D viewmodel instanced from GLB")

	await get_tree().create_timer(0.25).timeout   # weapon swap cooldown
	var before := ws.magazine
	var fired: bool = ws.try_fire()
	check(fired, "semi-auto shot fired")
	check(ws.magazine == before - 1, "ammo decremented after firing")

	ws.set_aim(true)
	await get_tree().create_timer(0.35).timeout
	check(ws.is_aiming(), "scope/aim engaged")
	if ws.weapon.scoped:
		check(ws.is_scoped(), "sniper scope overlay state active")
		check(player.camera.fov < 30.0, "camera FOV zoomed to scope (%.1f)" % player.camera.fov)
	ws.set_aim(false)

	ws.magazine = 1
	ws.reserve = 20
	ws.start_reload()
	check(ws.reloading(), "reload started")

	player.set_stance(Player.Stance.CROUCH)
	check(player.stance == Player.Stance.CROUCH, "crouch stance applied")
	player.set_stance(Player.Stance.PRONE)
	check(player.stance == Player.Stance.PRONE, "prone stance applied")
	player.set_stance(Player.Stance.STAND)

	var start_health: float = player.health
	player.take_damage(15.0, Vector3.ZERO)
	check(is_equal_approx(player.health, start_health - 15.0), "damage reduces health")

	# enemy AI node sanity
	var enemy_packed := load("res://scenes/enemies/Enemy.tscn") as PackedScene
	var enemy := enemy_packed.instantiate()
	add_child(enemy)
	await get_tree().process_frame
	check(enemy.health == enemy.max_health, "enemy spawned with full health")
	check(enemy.state == Enemy.State.PATROL, "enemy starts patrolling")
	check(enemy.get_node_or_null("NavAgent") != null, "enemy has NavigationAgent3D")
	var res: Dictionary = enemy.take_bullet(500.0, enemy.global_position + Vector3(0, 1.4, 0),
		enemy.global_position + Vector3(0, 0, 20))
	check(bool(res.get("killed", false)), "lethal headshot kills the enemy")
	check(enemy.is_dead, "enemy flagged dead")
	player.queue_free()
	enemy.queue_free()


func _test_save_roundtrip() -> void:
	section("Save system")
	GameState.xp = 1234
	GameState.level = 4
	GameState.credits = 4321
	GameState.unlocked_weapons = ["sniper_m24", "rifle_ak", "pistol_m9", "rifle_m4"]
	GameState.mission_records = {"m01_harbor_watch": {"completed": true, "stars": 3, "score": 1500, "time": 95.0}}
	GameState.stats["missions_completed"] = 1
	SaveManager.save_progress()
	check(FileAccess.file_exists(SaveManager.SAVE_PATH), "save file written to user://")

	GameState.xp = 0
	GameState.credits = 0
	GameState.unlocked_weapons = []
	GameState.mission_records = {}
	SaveManager.load_all()
	check(GameState.xp == 1234 and GameState.credits == 4321, "progress restored after reload")
	check(GameState.unlocked_weapons.has("rifle_m4"), "weapon unlocks restored")
	check(GameState.is_mission_completed("m01_harbor_watch"), "mission record restored")
	check(GameState.mission_stars("m01_harbor_watch") == 3, "stars restored")

	SettingsManager.graphics_quality = 1
	SaveManager.save_settings()
	SettingsManager.graphics_quality = 0
	SaveManager.load_all()
	check(SettingsManager.graphics_quality == 1, "settings persisted and reloaded")
	SettingsManager.graphics_quality = 0
	SettingsManager.apply_all()


func _test_achievements() -> void:
	section("Achievements")
	check(AchievementsSystem.DEFINITIONS.size() >= 10,
		"%d achievements defined" % AchievementsSystem.DEFINITIONS.size())
	var bad: Array[String] = []
	for d in AchievementsSystem.DEFINITIONS:
		if String(d.get("id", "")) == "" or String(d.get("stat", "")) == "":
			bad.append(str(d))
		if float(d.get("target", 0)) <= 0.0:
			bad.append(str(d))
	check(bad.is_empty(), "achievement definitions are valid (%s)" % ", ".join(bad))
	AchievementsSystem.check_all()
	check(AchievementsSystem.is_unlocked("first_blood"), "achievement unlocked from saved stats")


func _test_level_build() -> void:
	section("Level generation (integration)")
	var packed := load("res://scenes/levels/LevelCity.tscn") as PackedScene
	if packed == null:
		check(false, "LevelCity scene loads")
		return
	var level := packed.instantiate()
	add_child(level)
	# LevelScene builds in _ready; give it a couple of frames to settle.
	await get_tree().process_frame
	await get_tree().process_frame
	var builder: LevelBuilder = level.get_node_or_null("Builder")
	var spawner: EnemySpawner = level.get_node_or_null("EnemySpawner")
	var mm: MissionManager = level.get_node_or_null("MissionManager")
	check(builder != null and builder.environment_data != null, "environment built")
	var props_root: Node3D = level.get_node_or_null("Props")
	var prop_count := props_root.get_child_count() if props_root else 0
	check(prop_count > 20, "props scattered into the world (%d)" % prop_count)
	check(level.player != null, "player spawned into the level")
	check(level.get_node_or_null("NavRegion").navigation_mesh != null if level.get_node_or_null("NavRegion") else false,
		"navigation mesh assigned")
	check(spawner != null and spawner.alive_count() > 0, "enemies spawned (%d)" % (spawner.alive_count() if spawner else 0))
	check(mm != null and mm.is_running, "mission running")
	check(level.get_node_or_null("WorldEnvironment").environment != null, "world environment configured")
	level.queue_free()
	await get_tree().process_frame


func _report() -> void:
	print("\n" + "=".repeat(64))
	var line := "RESULT: %d checks, %d failures" % [checks, failures]
	_lines.append("\n" + line)
	if failures == 0:
		print("ALL TESTS PASSED — ", line)
		_lines.append("STATUS: PASSED")
	else:
		print("TESTS FAILED — ", line)
		_lines.append("STATUS: FAILED")
	print("=".repeat(64))
	_write_log()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if failures == 0 else 1)


func _write_log() -> void:
	var dir := DirAccess.open("res://")
	if dir and not dir.dir_exists("build-logs"):
		dir.make_dir("build-logs")
	var f := FileAccess.open("res://build-logs/test-report.log", FileAccess.WRITE)
	if f == null:
		# exported builds cannot write to res://, fall back to user://
		f = FileAccess.open("user://test-report.log", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_lines) + "\n")
		f.close()
