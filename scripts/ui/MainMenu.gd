extends Control
## Main menu: military-styled entry point with campaign access and progression readout.

@onready var play_button: Button = $Center/Menu/PlayButton
@onready var missions_button: Button = $Center/Menu/MissionsButton
@onready var weapons_button: Button = $Center/Menu/WeaponsButton
@onready var settings_button: Button = $Center/Menu/SettingsButton
@onready var achievements_button: Button = $Center/Menu/AchievementsButton
@onready var exit_button: Button = $Center/Menu/ExitButton
@onready var level_label: Label = $TopLeft/LevelLabel
@onready var credits_label: Label = $TopLeft/CreditsLabel
@onready var xp_bar: ProgressBar = $TopLeft/XPBar
@onready var stats_label: Label = $Bottom/StatsLabel
@onready var version_label: Label = $Bottom/VersionLabel
@onready var logo_ar: Label = $Center/LogoAr
@onready var logo_en: Label = $Center/LogoEn
@onready var tagline: Label = $Center/Tagline


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_music("menu")
	AudioManager.play_ambience("amb_wind")
	GameState.xp_changed.connect(func(_a: int, _b: int, _c: int) -> void: _refresh())
	GameState.credits_changed.connect(func(_c: int) -> void: _refresh())
	play_button.pressed.connect(_on_play)
	missions_button.pressed.connect(func() -> void: _go("res://scenes/ui/MissionSelect.tscn"))
	weapons_button.pressed.connect(func() -> void: _go("res://scenes/ui/WeaponShop.tscn"))
	settings_button.pressed.connect(func() -> void: _go("res://scenes/ui/SettingsMenu.tscn"))
	achievements_button.pressed.connect(func() -> void: _go("res://scenes/ui/AchievementsMenu.tscn"))
	exit_button.pressed.connect(_on_exit)
	for b in [play_button, missions_button, weapons_button, settings_button, achievements_button, exit_button]:
		(b as Button).mouse_entered.connect(func() -> void: AudioManager.play_sfx("ui_hover", -10.0))
	_apply_language()
	_refresh()


func _apply_language() -> void:
	var ar := SettingsManager.language == "ar"
	logo_ar.visible = ar
	logo_en.visible = not ar
	play_button.text = "ابدأ المهمة" if ar else "PLAY"
	missions_button.text = "المهام" if ar else "MISSIONS"
	weapons_button.text = "الأسلحة" if ar else "WEAPONS"
	settings_button.text = "الإعدادات" if ar else "SETTINGS"
	achievements_button.text = "الإنجازات" if ar else "ACHIEVEMENTS"
	exit_button.text = "خروج" if ar else "EXIT"
	tagline.text = "قناص برو — لعبة قنص تكتيكية ثلاثية الأبعاد" if ar else "QANAS PRO — 3D tactical sniper"
	version_label.text = "v1.0.0 · Godot 4.5.1"


func _refresh() -> void:
	var ar := SettingsManager.language == "ar"
	var stats: Dictionary = GameState.stats
	level_label.text = ("المستوى %d" if ar else "LEVEL %d") % GameState.level
	credits_label.text = ("%d رصيد" if ar else "%d CR") % GameState.credits
	xp_bar.max_value = 100.0
	xp_bar.value = GameState.xp_progress() * 100.0
	var acc := int(GameState.accuracy() * 100.0)
	stats_label.text = (("القتلى: %d   ·   إصابات الرأس: %d   ·   الدقة: %d%%   ·   أطول طلقة: %d م")
		if ar else ("Kills: %d   ·   Headshots: %d   ·   Accuracy: %d%%   ·   Longest: %d m")) % [
		int(stats.get("kills", 0)), int(stats.get("headshots", 0)), acc, int(float(stats.get("longest_shot", 0.0)))]


func _on_play() -> void:
	# Continue with the first uncompleted mission.
	for m in MissionDB.missions_sorted():
		if not GameState.is_mission_completed(m.id):
			GameState.current_mission = m
			SceneLoader.goto("res://scenes/ui/Briefing.tscn")
			return
	# Campaign finished → replay the last mission.
	var all := MissionDB.missions_sorted()
	if all.size() > 0:
		GameState.current_mission = all[all.size() - 1]
		SceneLoader.goto("res://scenes/ui/Briefing.tscn")


func _go(path: String) -> void:
	AudioManager.play_sfx("ui_click", -6.0)
	SceneLoader.goto(path)


func _on_exit() -> void:
	SaveManager.save_all()
	AudioManager.play_sfx("ui_back", -6.0)
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()
