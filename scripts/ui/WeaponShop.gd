extends Control
## Armoury: buy weapons with credits, upgrade damage/magazine, equip into the loadout.

@onready var list: VBoxContainer = $Panel/Scroll/List
@onready var credits_label: Label = $Header/CreditsLabel
@onready var header: Label = $Header/TitleLabel
@onready var back_button: Button = $BackButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_music("menu")
	back_button.pressed.connect(func() -> void: SceneLoader.goto("res://scenes/ui/MainMenu.tscn"))
	GameState.credits_changed.connect(func(_c: int) -> void: _refresh_all())
	_build()


func _refresh_all() -> void:
	_build()


func _build() -> void:
	var ar := SettingsManager.language == "ar"
	header.text = "الأسلحة" if ar else "ARMOURY"
	credits_label.text = ("%d رصيد" if ar else "%d CR") % GameState.credits
	for n in list.get_children():
		n.queue_free()
	for w in MissionDB.all_weapons():
		list.add_child(_make_row(w, ar))


func _make_row(w: WeaponData, ar: bool) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 104)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var title := Label.new()
	title.add_theme_font_size_override("font_size", 22)
	var unlocked := GameState.is_weapon_unlocked(w.id)
	title.text = "%s  ·  %s" % [w.display_name(SettingsManager.language), w.category_name(SettingsManager.language)]
	info.add_child(title)

	var stats := Label.new()
	stats.add_theme_font_size_override("font_size", 15)
	stats.modulate = Color(0.78, 0.86, 0.82)
	var dmg_lv := GameState.upgrade_level(w.id, "damage")
	var mag_lv := GameState.upgrade_level(w.id, "magazine")
	if ar:
		stats.text = "ضرر %d  ·  مخزن %d  ·  مدى %d م  ·  طور %d/5  ·  مخزن %d/5" % [
			int(w.upgrade_damage(dmg_lv)), w.upgrade_magazine(mag_lv), int(w.max_range), dmg_lv, mag_lv]
	else:
		stats.text = "DMG %d  ·  MAG %d  ·  RNG %d m  ·  DMG UP %d/5  ·  MAG UP %d/5" % [
			int(w.upgrade_damage(dmg_lv)), w.upgrade_magazine(mag_lv), int(w.max_range), dmg_lv, mag_lv]
	info.add_child(stats)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	row.add_child(buttons)

	if not unlocked:
		var buy := Button.new()
		buy.text = ("شراء %d" if ar else "BUY %d") % w.price
		buy.custom_minimum_size = Vector2(140, 64)
		buy.disabled = GameState.credits < w.price or GameState.level < w.unlock_level
		buy.pressed.connect(func() -> void:
			if GameState.spend_credits(w.price):
				GameState.unlock_weapon(w.id)
				GameState.loadout[GameState.loadout.size() - 3 + 0] = w.id if false else GameState.loadout[0]
				AudioManager.play_sfx("xp_gain", -4.0)
				SaveManager.save_progress()
				_build()
			else:
				AudioManager.play_sfx("ui_error", -4.0))
		buttons.add_child(buy)
		if GameState.level < w.unlock_level:
			var lock := Label.new()
			lock.text = ("مستوى %d" if ar else "LVL %d") % w.unlock_level
			lock.modulate = Color(1.0, 0.65, 0.3)
			buttons.add_child(lock)
	else:
		var dmg := Button.new()
		dmg.text = ("تطوير ضرر %d" if ar else "DMG UP %d") % _upgrade_cost(w.id, "damage")
		dmg.custom_minimum_size = Vector2(150, 64)
		dmg.disabled = GameState.upgrade_level(w.id, "damage") >= 5
		dmg.pressed.connect(func() -> void: _upgrade(w, "damage", ar))
		buttons.add_child(dmg)

		var mag := Button.new()
		mag.text = ("تطوير مخزن %d" if ar else "MAG UP %d") % _upgrade_cost(w.id, "magazine")
		mag.custom_minimum_size = Vector2(150, 64)
		mag.disabled = GameState.upgrade_level(w.id, "magazine") >= 5
		mag.pressed.connect(func() -> void: _upgrade(w, "magazine", ar))
		buttons.add_child(mag)

		var equip := Button.new()
		var equipped := GameState.loadout.has(w.id) and GameState.equipped_weapon == w.id
		equip.text = ("مجهز" if equipped else ("تجهيز" if ar else "EQUIP"))
		equip.custom_minimum_size = Vector2(120, 64)
		equip.disabled = equipped
		equip.pressed.connect(func() -> void: _equip(w))
		buttons.add_child(equip)
	return panel


func _upgrade_cost(weapon_id: String, kind: String) -> int:
	return 120 + GameState.upgrade_level(weapon_id, kind) * 90


func _upgrade(w: WeaponData, kind: String, _ar: bool) -> void:
	var cost := _upgrade_cost(w.id, kind)
	if GameState.buy_upgrade(w.id, kind, cost):
		AudioManager.play_sfx("xp_gain", -4.0)
		SaveManager.save_progress()
		_build()
	else:
		AudioManager.play_sfx("ui_error", -4.0)


func _equip(w: WeaponData) -> void:
	GameState.equipped_weapon = w.id
	# fill the category-appropriate loadout slot (primary / secondary / sidearm)
	var slot := 2
	if w.category == WeaponData.Category.SNIPER or w.category == WeaponData.Category.TACTICAL:
		slot = 0
	elif w.category == WeaponData.Category.ASSAULT:
		slot = 1
	while GameState.loadout.size() < GameState.LOADOUT_SLOTS:
		GameState.loadout.append("pistol_m9")
	GameState.loadout[slot] = w.id
	AudioManager.play_sfx("ui_click", -4.0)
	SaveManager.save_progress()
	_build()
