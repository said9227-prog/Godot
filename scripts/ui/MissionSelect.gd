extends Control
## Campaign mission list with lock state, difficulty, stars and location.

@onready var list: VBoxContainer = $Panel/Scroll/List
@onready var back_button: Button = $BackButton
@onready var header: Label = $Header
@onready var summary: Label = $Summary


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_music("menu")
	back_button.pressed.connect(func() -> void: SceneLoader.goto("res://scenes/ui/MainMenu.tscn"))
	_build()


func _build() -> void:
	var ar := SettingsManager.language == "ar"
	header.text = "اختر المهمة" if ar else "SELECT MISSION"
	var missions := MissionDB.missions_sorted()
	var completed := 0
	for n in list.get_children():
		n.queue_free()
	for m in missions:
		if GameState.is_mission_completed(m.id):
			completed += 1
		list.add_child(_make_row(m, ar))
	summary.text = (("المكتملة: %d / %d   ·   النجوم: %d" if ar else "Completed: %d / %d   ·   Stars: %d")
		% [completed, missions.size(), GameState.total_stars()])


func _make_row(m: MissionData, ar: bool) -> Control:
	var row := Button.new()
	row.custom_minimum_size = Vector2(0, 88)
	row.focus_mode = Control.FOCUS_NONE
	row.add_theme_font_size_override("font_size", 18)
	var env: EnvironmentData = MissionDB.get_environment(m.environment_id)
	var env_name := env.name_in(SettingsManager.language) if env else m.environment_id
	var playable := GameState.is_mission_playable(m.order)
	var done := GameState.is_mission_completed(m.id)
	var stars := GameState.mission_stars(m.id)
	var star_txt := ""
	for i in 3:
		star_txt += "★" if i < stars else "☆"
	var night_txt := ("ليلي" if ar else "NIGHT") if m.night else ("نهاري" if ar else "DAY")
	if ar:
		row.text = "  %02d  ·  %s\n  %s  ·  %s  ·  %s  %s" % [
			m.order, m.title_ar, env_name, m.difficulty_label("ar"), night_txt, ("  " + star_txt if done else "")]
	else:
		row.text = "  %02d  ·  %s\n  %s  ·  %s  ·  %s  %s" % [
			m.order, m.title_en, env_name, m.difficulty_label("en"), night_txt, ("  " + star_txt if done else "")]
	if not playable:
		row.text = ("  🔒  %s" if ar else "  🔒  %s") % (m.title_ar if ar else m.title_en)
		row.disabled = true
		row.modulate = Color(0.6, 0.6, 0.6)
	else:
		row.pressed.connect(func() -> void: _select(m))
		row.mouse_entered.connect(func() -> void: AudioManager.play_sfx("ui_hover", -12.0))
	return row


func _select(m: MissionData) -> void:
	AudioManager.play_sfx("ui_click", -6.0)
	GameState.current_mission = m
	SceneLoader.goto("res://scenes/ui/Briefing.tscn")
