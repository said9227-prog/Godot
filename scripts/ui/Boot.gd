extends Control
## Boot screen: loads save data, applies settings, warms core resources, then
## hands control to the main menu.

@onready var status: Label = $Center/VBox/Status
@onready var logo: Label = $Center/VBox/Logo
@onready var progress: ProgressBar = $Center/VBox/ProgressBar


func _ready() -> void:
	var ar := SettingsManager.language == "ar"
	logo.text = "قناص برو" if ar else "QANAS PRO"
	status.text = "جاري التحميل..." if ar else "Loading..."
	progress.value = 10.0
	await get_tree().process_frame

	SaveManager.load_all()
	progress.value = 40.0
	status.text = "تحميل الموارد..." if ar else "Loading resources..."
	await get_tree().process_frame

	# Warm the databases and fonts before entering menus.
	MissionDB.reload()
	AchievementsSystem.check_all()
	progress.value = 75.0
	await get_tree().process_frame

	SettingsManager.apply_all()
	AudioManager.play_music("menu")
	progress.value = 100.0
	status.text = "جاهز" if ar else "Ready"
	await get_tree().create_timer(0.25).timeout
	SceneLoader.goto("res://scenes/ui/MainMenu.tscn", 0.4)
