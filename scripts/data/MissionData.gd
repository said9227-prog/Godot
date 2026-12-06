## Mission definition resource. One .tres per mission in res://resources/missions/.
class_name MissionData
extends Resource

enum ObjectiveType { ELIMINATE, ASSASSINATE, PROTECT, RECON, SURVIVE, REACH }

@export var id: String = ""
@export var order: int = 1
@export var title_ar: String = ""
@export var title_en: String = ""
@export_multiline var brief_ar: String = ""
@export_multiline var brief_en: String = ""

@export_group("Deployment")
@export var environment_id: String = "city"
@export var difficulty: int = 1              # 1..5
@export var night: bool = false
@export var time_of_day: float = 0.42        # 0..1 -> sun elevation driver
@export var weather: String = "clear"        # clear | dust | fog | rain
@export var time_limit: float = 0.0          # 0 = no limit
@export var enemy_count: int = 8
@export var elite_chance: float = 0.15
@export var world_seed: int = 1337

@export_group("Objectives")
@export var objective_type: ObjectiveType = ObjectiveType.ELIMINATE
@export var objective_target: int = 8
@export var objective_text_ar: String = ""
@export var objective_text_en: String = ""
@export var protect_health: float = 100.0

@export_group("Rewards")
@export var reward_xp: int = 250
@export var reward_credits: int = 180
@export var star_score: PackedInt32Array = PackedInt32Array([500, 900, 1400])

func title(lang: String = "ar") -> String:
	return title_ar if lang == "ar" else title_en

func brief(lang: String = "ar") -> String:
	return brief_ar if lang == "ar" else brief_en

func objective_text(lang: String = "ar") -> String:
	return objective_text_ar if lang == "ar" else objective_text_en

func difficulty_label(lang: String = "ar") -> String:
	if lang == "ar":
		return ["سهل", "متوسط", "صعب", "صعب جداً", "قناص محترف"][clampi(difficulty - 1, 0, 4)]
	return ["Easy", "Normal", "Hard", "Very Hard", "Elite"][clampi(difficulty - 1, 0, 4)]

func stars_for_score(score: int) -> int:
	var s := 0
	for i in star_score.size():
		if score >= star_score[i]:
			s = i + 1
	return maxi(1, s)
