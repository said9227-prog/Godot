extends CanvasLayer
## Pause overlay used inside a mission.

signal resume_requested()
signal settings_requested()
signal abort_requested()

@onready var title: Label = $Root/Panel/VBox/Title
@onready var resume_button: Button = $Root/Panel/VBox/ResumeButton
@onready var settings_button: Button = $Root/Panel/VBox/SettingsButton
@onready var abort_button: Button = $Root/Panel/VBox/AbortButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ar := SettingsManager.language == "ar"
	title.text = "توقف مؤقت" if ar else "PAUSED"
	resume_button.text = "متابعة" if ar else "RESUME"
	settings_button.text = "الإعدادات" if ar else "SETTINGS"
	abort_button.text = "إلغاء المهمة" if ar else "ABORT MISSION"
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	abort_button.pressed.connect(func() -> void: abort_requested.emit())
