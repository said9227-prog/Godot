extends Node
## Achievement definitions plus unlock tracking stored with the save file.

signal achievement_unlocked(id: String, title_ar: String, title_en: String)

const DEFINITIONS := [
	{"id": "first_blood", "ar": "أول دم", "en": "First Blood", "desc_ar": "أكمل أول مهمة", "desc_en": "Complete your first mission",
	 "stat": "missions_completed", "target": 1},
	{"id": "marksman", "ar": "قناص ماهر", "en": "Marksman", "desc_ar": "سجل 25 إصابة قاتلة", "desc_en": "Score 25 kills",
	 "stat": "kills", "target": 25},
	{"id": "sharpshooter", "ar": "عيون الصقر", "en": "Sharpshooter", "desc_ar": "10 إصابات في الرأس", "desc_en": "Land 10 headshots",
	 "stat": "headshots", "target": 10},
	{"id": "long_shot", "ar": "طلقة بعيدة", "en": "Long Shot", "desc_ar": "إصابة من 400 متر", "desc_en": "Hit from 400 m",
	 "stat": "longest_shot", "target": 400.0},
	{"id": "veteran", "ar": "محارب قديم", "en": "Veteran", "desc_ar": "أكمل 6 مهام", "desc_en": "Complete 6 missions",
	 "stat": "missions_completed", "target": 6},
	{"id": "night_ops", "ar": "عمليات ليلية", "en": "Night Ops", "desc_ar": "أكمل مهمتين ليليتين", "desc_en": "Complete 2 night missions",
	 "stat": "night_missions", "target": 2},
	{"id": "ghost", "ar": "الشبح", "en": "Ghost", "desc_ar": "أكمل مهمة دون إطلاق إنذار", "desc_en": "Finish a mission without raising the alarm",
	 "stat": "no_alert_missions", "target": 1},
	{"id": "campaign", "ar": "إتمام الحملة", "en": "Campaign Clear", "desc_ar": "أكمل 15 مهمة", "desc_en": "Complete 15 missions",
	 "stat": "missions_completed", "target": 15},
	{"id": "perfectionist", "ar": "الكمال", "en": "Perfectionist", "desc_ar": "اجمع 30 نجمة", "desc_en": "Collect 30 stars",
	 "stat": "total_stars", "target": 30},
	{"id": "efficient", "ar": "اقتصادي", "en": "Efficient", "desc_ar": "دقة إصابة 70% أو أكثر بعد 30 طلقة", "desc_en": "70% accuracy after 30 shots",
	 "stat": "accuracy_min_shots", "target": 70.0},
]

var unlocked: Array[String] = []


func get_stat(stat_name: String) -> float:
	if stat_name == "total_stars":
		return float(GameState.total_stars())
	if stat_name == "accuracy_min_shots":
		if int(GameState.stats.get("shots_fired", 0)) < 30:
			return 0.0
		return GameState.accuracy() * 100.0
	return float(GameState.stats.get(stat_name, 0.0))


func progress(id: String) -> float:
	var d := _definition(id)
	if d.is_empty():
		return 0.0
	return clampf(get_stat(String(d["stat"])) / float(d["target"]), 0.0, 1.0)


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


func check_all() -> void:
	for d in DEFINITIONS:
		var id := String(d["id"])
		if unlocked.has(id):
			continue
		if get_stat(String(d["stat"])) >= float(d["target"]):
			unlock(id)


func unlock(id: String) -> void:
	if unlocked.has(id):
		return
	var d := _definition(id)
	if d.is_empty():
		return
	unlocked.append(id)
	AudioManager.play_sfx("achievement")
	achievement_unlocked.emit(id, String(d["ar"]), String(d["en"]))
	if SaveManager:
		SaveManager.save_progress()


func _definition(id: String) -> Dictionary:
	for d in DEFINITIONS:
		if String(d["id"]) == id:
			return d
	return {}


func title_ar(id: String) -> String:
	return String(_definition(id).get("ar", id))


func title_en(id: String) -> String:
	return String(_definition(id).get("en", id))


func description_ar(id: String) -> String:
	return String(_definition(id).get("desc_ar", ""))


func description_en(id: String) -> String:
	return String(_definition(id).get("desc_en", ""))


func to_array() -> Array:
	return unlocked.duplicate()


func from_array(a: Array) -> void:
	unlocked.clear()
	for id in a:
		unlocked.append(String(id))


func unlocked_count() -> int:
	return unlocked.size()
