extends Control
## Mission briefing: location, objectives, difficulty, rewards, then deploy.

@onready var title_label: Label = $Panel/VBox/TitleLabel
@onready var subtitle: Label = $Panel/VBox/Subtitle
@onready var brief_label: Label = $Panel/VBox/Brief
@onready var details_label: Label = $Panel/VBox/Details
@onready var objectives_label: Label = $Panel/VBox/Objectives
@onready var rewards_label: Label = $Panel/VBox/Rewards
@onready var loadout_label: Label = $Panel/VBox/Loadout
@onready var deploy_button: Button = $Panel/VBox/Buttons/DeployButton
@onready var back_button: Button = $Panel/VBox/Buttons/BackButton
@onready var map_preview: Control = $Panel/MapPreview


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_music("menu")
	var m := GameState.current_mission
	if m == null:
		var all := MissionDB.missions_sorted()
		m = all[0] if all.size() > 0 else null
		GameState.current_mission = m
	if m == null:
		return
	var env := MissionDB.get_environment(m.environment_id)
	var ar := SettingsManager.language == "ar"
	title_label.text = "%02d · %s" % [m.order, m.title(SettingsManager.language)]
	subtitle.text = "%s  ·  %s" % [env.name_in(SettingsManager.language) if env else m.environment_id,
		m.difficulty_label(SettingsManager.language)]
	brief_label.text = m.brief(SettingsManager.language)
	details_label.text = (("الموقع: %s\nالطقس: %s\nالوقت: %s\nعدد الأعداء: %d")
		if ar else ("LOCATION: %s\nWEATHER: %s\nTIME: %s\nHOSTILES: %d")) % [
		env.name_in(SettingsManager.language) if env else m.environment_id,
		m.weather, ("ليل" if m.night else "نهار") if ar else ("night" if m.night else "day"),
		m.enemy_count]
	objectives_label.text = ("الهدف: " if ar else "OBJECTIVE: ") + m.objective_text(SettingsManager.language)
	rewards_label.text = (("المكافآت: %d خبرة  ·  %d رصيد") if ar else ("REWARDS: %d XP  ·  %d CR")) % [
		m.reward_xp, m.reward_credits]
	var names: Array[String] = []
	for id in GameState.loadout:
		var w := MissionDB.get_weapon(id)
		if w:
			names.append(w.display_name(SettingsManager.language))
	loadout_label.text = ("العُدّة: " if ar else "LOADOUT: ") + ", ".join(names)
	deploy_button.text = "انتشار" if ar else "DEPLOY"
	back_button.text = "رجوع" if ar else "BACK"
	deploy_button.pressed.connect(_deploy)
	back_button.pressed.connect(func() -> void: SceneLoader.goto("res://scenes/ui/MissionSelect.tscn"))
	if map_preview and map_preview.has_method("set_environment"):
		map_preview.set_environment(env)


func _deploy() -> void:
	AudioManager.play_sfx("ui_click")
	var m := GameState.current_mission
	if m == null:
		return
	var scene := _level_scene_for(m.environment_id)
	SceneLoader.goto(scene, 0.5)


func _level_scene_for(env_id: String) -> String:
	var map := {
		"city": "res://scenes/levels/LevelCity.tscn",
		"village": "res://scenes/levels/LevelVillage.tscn",
		"forest": "res://scenes/levels/LevelForest.tscn",
		"desert": "res://scenes/levels/LevelDesert.tscn",
		"mountain": "res://scenes/levels/LevelMountain.tscn",
		"military": "res://scenes/levels/LevelMilitary.tscn",
		"industrial": "res://scenes/levels/LevelIndustrial.tscn",
		"coastal": "res://scenes/levels/LevelCoastal.tscn",
	}
	return String(map.get(env_id, "res://scenes/levels/LevelCity.tscn"))
