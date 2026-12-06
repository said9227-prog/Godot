extends Control
## Settings: graphics tier (Low/Medium/High), audio buses, look sensitivity,
## language, adaptive resolution, FPS counter and progress reset.

@onready var title: Label = $Panel/VBox/Title
@onready var quality_button: Button = $Panel/VBox/Grid/QualityButton
@onready var quality_label: Label = $Panel/VBox/Grid/QualityLabel
@onready var language_button: Button = $Panel/VBox/Grid/LanguageButton
@onready var language_label: Label = $Panel/VBox/Grid/LanguageLabel
@onready var master_label: Label = $Panel/VBox/Grid/MasterLabel
@onready var master_slider: HSlider = $Panel/VBox/Grid/MasterSlider
@onready var music_label: Label = $Panel/VBox/Grid/MusicLabel
@onready var music_slider: HSlider = $Panel/VBox/Grid/MusicSlider
@onready var sfx_label: Label = $Panel/VBox/Grid/SfxLabel
@onready var sfx_slider: HSlider = $Panel/VBox/Grid/SfxSlider
@onready var look_label: Label = $Panel/VBox/Grid/LookLabel
@onready var look_slider: HSlider = $Panel/VBox/Grid/LookSlider
@onready var scope_label: Label = $Panel/VBox/Grid/ScopeLabel
@onready var scope_slider: HSlider = $Panel/VBox/Grid/ScopeSlider
@onready var adaptive_toggle: CheckButton = $Panel/VBox/AdaptiveToggle
@onready var fps_toggle: CheckButton = $Panel/VBox/FpsToggle
@onready var invert_toggle: CheckButton = $Panel/VBox/InvertToggle
@onready var fps_info: Label = $Panel/VBox/FpsInfo
@onready var reset_button: Button = $Panel/VBox/Buttons/ResetButton
@onready var back_button: Button = $Panel/VBox/Buttons/BackButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_music("menu")
	quality_button.pressed.connect(_cycle_quality)
	language_button.pressed.connect(_toggle_language)
	master_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.master_volume = v / 100.0
		SettingsManager.apply_all())
	music_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.music_volume = v / 100.0
		SettingsManager.apply_all())
	sfx_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.sfx_volume = v / 100.0
		SettingsManager.apply_all())
	look_slider.value_changed.connect(func(v: float) -> void: SettingsManager.look_sensitivity = v / 100.0)
	scope_slider.value_changed.connect(func(v: float) -> void: SettingsManager.scope_sensitivity = v / 100.0)
	adaptive_toggle.toggled.connect(func(on: bool) -> void: SettingsManager.adaptive_resolution = on)
	fps_toggle.toggled.connect(func(on: bool) -> void: SettingsManager.show_fps = on)
	invert_toggle.toggled.connect(func(on: bool) -> void: SettingsManager.invert_y = on)
	reset_button.pressed.connect(_reset_progress)
	back_button.pressed.connect(_back)
	_load_values()
	PerfManager.fps_updated.connect(_on_fps)


func _load_values() -> void:
	master_slider.value = SettingsManager.master_volume * 100.0
	music_slider.value = SettingsManager.music_volume * 100.0
	sfx_slider.value = SettingsManager.sfx_volume * 100.0
	look_slider.value = SettingsManager.look_sensitivity * 100.0
	scope_slider.value = SettingsManager.scope_sensitivity * 100.0
	adaptive_toggle.button_pressed = SettingsManager.adaptive_resolution
	fps_toggle.button_pressed = SettingsManager.show_fps
	invert_toggle.button_pressed = SettingsManager.invert_y
	_apply_language()


func _apply_language() -> void:
	var ar := SettingsManager.language == "ar"
	title.text = "الإعدادات" if ar else "SETTINGS"
	quality_button.text = SettingsManager.quality_label(SettingsManager.language)
	language_button.text = "العربية" if ar else "ENGLISH"
	quality_label.text = "الرسومات" if ar else "GRAPHICS"
	language_label.text = "اللغة" if ar else "LANGUAGE"
	master_label.text = "الصوت العام" if ar else "MASTER"
	music_label.text = "الموسيقى" if ar else "MUSIC"
	sfx_label.text = "المؤثرات" if ar else "SFX"
	look_label.text = "حساسية النظر" if ar else "LOOK SENSITIVITY"
	scope_label.text = "حساسية المنظار" if ar else "SCOPE SENSITIVITY"
	adaptive_toggle.text = "دقة متكيفة" if ar else "Adaptive resolution"
	fps_toggle.text = "عرض معدل الإطارات" if ar else "Show FPS"
	invert_toggle.text = "عكس المحور الرأسي" if ar else "Invert Y"
	reset_button.text = "حذف التقدم" if ar else "RESET PROGRESS"
	back_button.text = "رجوع" if ar else "BACK"


func _cycle_quality() -> void:
	var next := (SettingsManager.graphics_quality + 1) % 3
	SettingsManager.set_quality(next)
	AudioManager.play_sfx("ui_click", -6.0)
	quality_button.text = SettingsManager.quality_label(SettingsManager.language)
	SettingsManager.apply_all()


func _toggle_language() -> void:
	SettingsManager.toggle_language()
	_apply_language()
	AudioManager.play_sfx("ui_click", -6.0)


func _reset_progress() -> void:
	SaveManager.reset_progress()
	GameState.reset()
	AudioManager.play_sfx("ui_back", -4.0)
	_apply_language()


func _on_fps(fps: float) -> void:
	fps_info.text = "FPS: %d  ·  scale: %.2f  ·  %s" % [int(fps), PerfManager.current_render_scale(), SettingsManager.quality_label(SettingsManager.language)]


func _back() -> void:
	SaveManager.save_settings()
	AudioManager.play_sfx("ui_back", -6.0)
	SceneLoader.goto("res://scenes/ui/MainMenu.tscn")
