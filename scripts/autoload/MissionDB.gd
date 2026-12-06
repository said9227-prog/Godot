extends Node
## Runtime database of weapons, missions and environments loaded from .tres resources.

const WEAPON_DIR := "res://resources/weapons"
const MISSION_DIR := "res://resources/missions"
const ENV_DIR := "res://resources/environments"

var _weapons: Dictionary = {}
var _missions: Dictionary = {}
var _environments: Dictionary = {}
var _ready_done := false


func _ready() -> void:
	reload()


func reload() -> void:
	_weapons.clear()
	_missions.clear()
	_environments.clear()
	for path in _scan(WEAPON_DIR):
		var w := load(path) as WeaponData
		if w:
			_weapons[w.id] = w
	for path in _scan(MISSION_DIR):
		var m := load(path) as MissionData
		if m:
			_missions[m.id] = m
	for path in _scan(ENV_DIR):
		var e := load(path) as EnvironmentData
		if e:
			_environments[e.id] = e
	_ready_done = true
	print("MissionDB: %d weapons, %d missions, %d environments" %
		[_weapons.size(), _missions.size(), _environments.size()])


func _scan(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		push_warning("MissionDB: cannot open %s" % dir_path)
		return out
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and (f.ends_with(".tres") or f.ends_with(".res")):
			out.append(dir_path.path_join(f))
		f = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func get_weapon(id: String) -> WeaponData:
	if _weapons.has(id):
		return _weapons[id]
	push_warning("MissionDB: unknown weapon '%s'" % id)
	return null


func all_weapons() -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	for k in _weapons.keys():
		out.append(_weapons[k])
	out.sort_custom(func(a: WeaponData, b: WeaponData) -> bool: return a.category < b.category)
	return out


func weapons_by_category(cat: int) -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	for w in all_weapons():
		if w.category == cat:
			out.append(w)
	return out


func get_mission(id: String) -> MissionData:
	if _missions.has(id):
		return _missions[id]
	return null


func missions_sorted() -> Array[MissionData]:
	var out: Array[MissionData] = []
	for k in _missions.keys():
		out.append(_missions[k])
	out.sort_custom(func(a: MissionData, b: MissionData) -> bool: return a.order < b.order)
	return out


func mission_count() -> int:
	return _missions.size()


func get_environment(id: String) -> EnvironmentData:
	if _environments.has(id):
		return _environments[id]
	push_warning("MissionDB: unknown environment '%s'" % id)
	return null


func all_environments() -> Array[EnvironmentData]:
	var out: Array[EnvironmentData] = []
	for k in _environments.keys():
		out.append(_environments[k])
	return out


func is_loaded() -> bool:
	return _ready_done
