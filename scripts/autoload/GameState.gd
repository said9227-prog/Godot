extends Node
## Central player progression state: XP, level, credits, unlocks, records, statistics.
## Persisted by SaveManager.

signal xp_changed(xp: int, level: int, needed: int)
signal credits_changed(credits: int)
signal level_up(new_level: int)
signal weapon_unlocked(weapon_id: String)
signal stats_changed()

const MAX_LEVEL := 40

var xp: int = 0
var level: int = 1
var credits: int = 600
var equipped_weapon: String = "sniper_m24"
var unlocked_weapons: Array[String] = ["sniper_m24", "rifle_ak", "pistol_m9"]
var weapon_upgrades: Dictionary = {}      # weapon_id -> {"damage": int, "magazine": int}
var mission_records: Dictionary = {}      # mission_id -> {"completed": bool, "stars": int, "score": int, "time": float}
var stats: Dictionary = {
	"kills": 0, "headshots": 0, "shots_fired": 0, "shots_hit": 0,
	"missions_completed": 0, "missions_failed": 0, "longest_shot": 0.0,
	"night_missions": 0, "no_alert_missions": 0, "play_time": 0.0,
}
var current_mission: MissionData = null
var current_environment: EnvironmentData = null
var last_result: Dictionary = {}

const LOADOUT_SLOTS := 3
var loadout: Array[String] = ["sniper_m24", "rifle_ak", "pistol_m9"]


func xp_for_level(target_level: int) -> int:
	return 300 + (target_level - 1) * 220


func xp_needed() -> int:
	return xp_for_level(level + 1)


func xp_progress() -> float:
	var cur := 0 if level <= 1 else xp_for_level(level)
	var nxt := xp_for_level(level + 1)
	return clampf(float(xp - cur) / float(maxi(1, nxt - cur)), 0.0, 1.0)


func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	while level < MAX_LEVEL and xp >= xp_for_level(level + 1):
		level += 1
		level_up.emit(level)
		_check_level_unlocks()
	xp_changed.emit(xp, level, xp_needed())
	stats_changed.emit()


func add_credits(amount: int) -> void:
	credits = maxi(0, credits + amount)
	credits_changed.emit(credits)


func spend_credits(amount: int) -> bool:
	if credits < amount:
		return false
	credits -= amount
	credits_changed.emit(credits)
	return true


func is_weapon_unlocked(weapon_id: String) -> bool:
	return unlocked_weapons.has(weapon_id)


func unlock_weapon(weapon_id: String) -> void:
	if unlocked_weapons.has(weapon_id):
		return
	unlocked_weapons.append(weapon_id)
	weapon_unlocked.emit(weapon_id)


func upgrade_level(weapon_id: String, kind: String) -> int:
	var ups: Dictionary = weapon_upgrades.get(weapon_id, {"damage": 0, "magazine": 0})
	return int(ups.get(kind, 0))


func buy_upgrade(weapon_id: String, kind: String, cost: int, max_level: int = 5) -> bool:
	var cur := upgrade_level(weapon_id, kind)
	if cur >= max_level:
		return false
	if not spend_credits(cost):
		return false
	var ups: Dictionary = weapon_upgrades.get(weapon_id, {"damage": 0, "magazine": 0})
	ups[kind] = cur + 1
	weapon_upgrades[weapon_id] = ups
	return true


func is_mission_completed(mission_id: String) -> bool:
	var rec: Dictionary = mission_records.get(mission_id, {})
	return bool(rec.get("completed", false))


func mission_stars(mission_id: String) -> int:
	var rec: Dictionary = mission_records.get(mission_id, {})
	return int(rec.get("stars", 0))


func best_score(mission_id: String) -> int:
	var rec: Dictionary = mission_records.get(mission_id, {})
	return int(rec.get("score", 0))


func is_mission_playable(order: int) -> bool:
	# Mission 1 is always open, mission N needs mission N-1 completed.
	if order <= 1:
		return true
	for mid in mission_records.keys():
		var rec: Dictionary = mission_records[mid]
		if not bool(rec.get("completed", false)):
			continue
		var md: MissionData = MissionDB.get_mission(mid) if MissionDB else null
		if md and md.order == order - 1:
			return true
	return false


func _check_level_unlocks() -> void:
	# Weapons unlock automatically when the player reaches their unlock level.
	if not MissionDB:
		return
	for w in MissionDB.all_weapons():
		if level >= w.unlock_level and w.price <= 0 and not unlocked_weapons.has(w.id):
			unlock_weapon(w.id)


func record_mission(mission: MissionData, result: Dictionary) -> void:
	var mid := mission.id
	var prev: Dictionary = mission_records.get(mid, {"completed": false, "stars": 0, "score": 0, "time": 0.0})
	var success := bool(result.get("success", false))
	var score := int(result.get("score", 0))
	var stars := int(result.get("stars", 0))
	var elapsed := float(result.get("time", 0.0))

	if success:
		prev["completed"] = true
		prev["stars"] = maxi(int(prev.get("stars", 0)), stars)
		prev["score"] = maxi(int(prev.get("score", 0)), score)
		var t: float = float(prev.get("time", 0.0))
		if t <= 0.0 or elapsed < t:
			prev["time"] = elapsed
		stats["missions_completed"] = int(stats["missions_completed"]) + 1
		if mission.night:
			stats["night_missions"] = int(stats["night_missions"]) + 1
		if bool(result.get("stealth", false)):
			stats["no_alert_missions"] = int(stats["no_alert_missions"]) + 1
		add_credits(int(result.get("credits", mission.reward_credits)))
		add_xp(int(result.get("xp", mission.reward_xp)))
	else:
		stats["missions_failed"] = int(stats["missions_failed"]) + 1
	mission_records[mid] = prev
	last_result = result.duplicate(true)
	stats_changed.emit()


func register_shot(hit: bool, distance: float, headshot: bool) -> void:
	stats["shots_fired"] = int(stats["shots_fired"]) + 1
	if hit:
		stats["shots_hit"] = int(stats["shots_hit"]) + 1
		stats["kills"] = int(stats["kills"]) + 1
		stats["longest_shot"] = maxf(float(stats["longest_shot"]), distance)
		if headshot:
			stats["headshots"] = int(stats["headshots"]) + 1
	stats_changed.emit()


func accuracy() -> float:
	var shots := int(stats["shots_fired"])
	if shots <= 0:
		return 0.0
	return float(stats["shots_hit"]) / float(shots)


func total_stars() -> int:
	var t := 0
	for k in mission_records.keys():
		t += int(mission_records[k].get("stars", 0))
	return t


func to_dict() -> Dictionary:
	return {
		"xp": xp, "level": level, "credits": credits,
		"equipped_weapon": equipped_weapon,
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"weapon_upgrades": weapon_upgrades.duplicate(true),
		"mission_records": mission_records.duplicate(true),
		"stats": stats.duplicate(),
		"loadout": loadout.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	xp = int(d.get("xp", 0))
	level = clampi(int(d.get("level", 1)), 1, MAX_LEVEL)
	credits = int(d.get("credits", 600))
	equipped_weapon = String(d.get("equipped_weapon", "sniper_m24"))
	var uw: Array = d.get("unlocked_weapons", ["sniper_m24", "rifle_ak", "pistol_m9"])
	unlocked_weapons.clear()
	for w in uw:
		unlocked_weapons.append(String(w))
	weapon_upgrades = (d.get("weapon_upgrades", {}) as Dictionary).duplicate(true)
	mission_records = (d.get("mission_records", {}) as Dictionary).duplicate(true)
	var st: Dictionary = d.get("stats", {})
	for k in st.keys():
		stats[k] = st[k]
	var lo: Array = d.get("loadout", ["sniper_m24", "rifle_ak", "pistol_m9"])
	loadout.clear()
	for w in lo:
		loadout.append(String(w))
	while loadout.size() < LOADOUT_SLOTS:
		loadout.append("pistol_m9")
	xp_changed.emit(xp, level, xp_needed())
	credits_changed.emit(credits)


func reset() -> void:
	xp = 0
	level = 1
	credits = 600
	equipped_weapon = "sniper_m24"
	unlocked_weapons = ["sniper_m24", "rifle_ak", "pistol_m9"]
	weapon_upgrades = {}
	mission_records = {}
	stats = {"kills": 0, "headshots": 0, "shots_fired": 0, "shots_hit": 0,
		"missions_completed": 0, "missions_failed": 0, "longest_shot": 0.0,
		"night_missions": 0, "no_alert_missions": 0, "play_time": 0.0}
	loadout = ["sniper_m24", "rifle_ak", "pistol_m9"]
	xp_changed.emit(xp, level, xp_needed())
	credits_changed.emit(credits)
