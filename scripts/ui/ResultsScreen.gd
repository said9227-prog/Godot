extends Control
## Post-mission debrief: score, stars, accuracy, rewards and next actions.

@onready var panel: PanelContainer = $Panel
@onready var title: Label = $Panel/VBox/Title
@onready var stars_label: Label = $Panel/VBox/Stars
@onready var stats_label: Label = $Panel/VBox/Stats
@onready var rewards_label: Label = $Panel/VBox/Rewards
@onready var retry_button: Button = $Panel/VBox/Buttons/RetryButton
@onready var next_button: Button = $Panel/VBox/Buttons/NextButton
@onready var menu_button: Button = $Panel/VBox/Buttons/MenuButton

var _result: Dictionary = {}
var _next_mission: MissionData = null


func setup(result: Dictionary) -> void:
	_result = result
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ar := SettingsManager.language == "ar"
	var success := bool(result.get("success", false))
	title.text = ("نجحت المهمة" if ar else "MISSION COMPLETE") if success else ("فشلت المهمة" if ar else "MISSION FAILED")
	title.modulate = Color(0.55, 1.0, 0.7) if success else Color(1.0, 0.45, 0.4)
	var stars := int(result.get("stars", 0))
	stars_label.text = ""
	for i in 3:
		stars_label.text += "★" if i < stars else "☆"
	stats_label.text = (("النتيجة: %d\nالقتلى: %d  ·  إصابات الرأس: %d  ·  الدقة: %d%%\nالوقت: %s  ·  %s")
		if ar else ("SCORE: %d\nKills: %d  ·  Headshots: %d  ·  Accuracy: %d%%\nTime: %s  ·  %s")) % [
		int(result.get("score", 0)), int(result.get("kills", 0)), int(result.get("headshots", 0)),
		int(float(result.get("accuracy", 0.0)) * 100.0), _fmt_time(float(result.get("time", 0.0))),
		("تسلل ناجح" if bool(result.get("stealth", false)) else "تم كشفك") if ar else
		("Stealth bonus" if bool(result.get("stealth", false)) else "Spotted")]
	rewards_label.text = (("+%d خبرة    +%d رصيد") if ar else ("+%d XP    +%d CR")) % [
		int(result.get("xp", 0)), int(result.get("credits", 0))]

	if success:
		_next_mission = _find_next(int(result.get("mission_order", 1)))
	next_button.visible = success and _next_mission != null
	retry_button.text = "إعادة" if ar else "RETRY"
	next_button.text = "المهمة التالية" if ar else "NEXT MISSION"
	menu_button.text = "القائمة" if ar else "MAIN MENU"

	retry_button.pressed.connect(func() -> void:
		get_tree().paused = false
		_reload_current())
	next_button.pressed.connect(func() -> void:
		get_tree().paused = false
		GameState.current_mission = _next_mission
		SceneLoader.goto("res://scenes/ui/Briefing.tscn"))
	menu_button.pressed.connect(func() -> void:
		get_tree().paused = false
		SceneLoader.goto("res://scenes/ui/MainMenu.tscn"))
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _reload_current() -> void:
	var m := GameState.current_mission
	if m == null:
		SceneLoader.goto("res://scenes/ui/MissionSelect.tscn")
		return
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
	SceneLoader.goto(String(map.get(m.environment_id, "res://scenes/levels/LevelCity.tscn")))


func _find_next(order: int) -> MissionData:
	for m in MissionDB.missions_sorted():
		if m.order == order + 1:
			return m
	return null


func _fmt_time(t: float) -> String:
	var m := int(t) / 60
	var s := int(t) % 60
	return "%02d:%02d" % [m, s]
