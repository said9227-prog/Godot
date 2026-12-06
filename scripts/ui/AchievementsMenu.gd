extends Control
## Achievements list with live progress bars.

@onready var list: VBoxContainer = $Panel/Scroll/List
@onready var header: Label = $Panel/Header
@onready var back_button: Button = $BackButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_music("menu")
	back_button.pressed.connect(func() -> void: SceneLoader.goto("res://scenes/ui/MainMenu.tscn"))
	_build()


func _build() -> void:
	var ar := SettingsManager.language == "ar"
	header.text = ("الإنجازات  (%d/%d)" if ar else "ACHIEVEMENTS  (%d/%d)") % [
		AchievementsSystem.unlocked_count(), AchievementsSystem.DEFINITIONS.size()]
	for n in list.get_children():
		n.queue_free()
	for d in AchievementsSystem.DEFINITIONS:
		var id := String(d["id"])
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(0, 92)
		var vbox := VBoxContainer.new()
		panel.add_child(vbox)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 21)
		var unlocked := AchievementsSystem.is_unlocked(id)
		title.text = ("★ " if unlocked else "☆ ") + (String(d["ar"]) if ar else String(d["en"]))
		title.modulate = Color(1.0, 0.85, 0.35) if unlocked else Color(0.86, 0.9, 0.88)
		vbox.add_child(title)
		var desc := Label.new()
		desc.add_theme_font_size_override("font_size", 14)
		desc.modulate = Color(0.7, 0.78, 0.74)
		desc.text = String(d["desc_ar"]) if ar else String(d["desc_en"])
		vbox.add_child(desc)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 14)
		bar.max_value = 100.0
		bar.value = 100.0 if unlocked else AchievementsSystem.progress(id) * 100.0
		bar.show_percentage = false
		vbox.add_child(bar)
		list.add_child(panel)
