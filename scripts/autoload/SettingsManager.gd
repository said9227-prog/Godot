extends Node
## Graphics / audio / control settings, applied live to the running game.

signal changed()

const QUALITY_LOW := 0
const QUALITY_MEDIUM := 1
const QUALITY_HIGH := 2

var graphics_quality: int = QUALITY_LOW          # Low is the default for mobile
var render_scale: float = 0.85
var adaptive_resolution: bool = true
var shadows_enabled: bool = false
var draw_distance: float = 220.0
var show_fps: bool = false

var master_volume: float = 0.9
var music_volume: float = 0.55
var sfx_volume: float = 1.0
var ambient_volume: float = 0.7

var look_sensitivity: float = 1.0
var scope_sensitivity: float = 0.35
var invert_y: bool = false
var left_handed: bool = false
var haptics: bool = true

var language: String = "ar"

const QUALITY_LABELS_AR := ["منخفضة", "متوسطة", "عالية"]
const QUALITY_LABELS_EN := ["Low", "Medium", "High"]


func quality_label(lang: String = "") -> String:
	var l := lang if lang != "" else language
	return QUALITY_LABELS_AR[graphics_quality] if l == "ar" else QUALITY_LABELS_EN[graphics_quality]


func set_quality(level: int) -> void:
	graphics_quality = clampi(level, QUALITY_LOW, QUALITY_HIGH)
	match graphics_quality:
		QUALITY_LOW:
			render_scale = 0.80
			shadows_enabled = false
			draw_distance = 180.0
			render_scale = 0.80
		QUALITY_MEDIUM:
			render_scale = 0.95
			shadows_enabled = true
			draw_distance = 260.0
		QUALITY_HIGH:
			render_scale = 1.0
			shadows_enabled = true
			draw_distance = 340.0
	apply_all()


func apply_all() -> void:
	_apply_audio()
	if PerfManager:
		PerfManager.apply_settings()
	changed.emit()


func _apply_audio() -> void:
	if not AudioManager:
		return
	AudioManager.set_bus_volume("Master", master_volume)
	AudioManager.set_bus_volume("Music", music_volume)
	AudioManager.set_bus_volume("SFX", sfx_volume)
	AudioManager.set_bus_volume("Ambience", ambient_volume)


func toggle_language() -> void:
	language = "en" if language == "ar" else "ar"
	changed.emit()
	if SaveManager:
		SaveManager.save_settings()


func to_dict() -> Dictionary:
	return {
		"graphics_quality": graphics_quality,
		"adaptive_resolution": adaptive_resolution,
		"show_fps": show_fps,
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"ambient_volume": ambient_volume,
		"look_sensitivity": look_sensitivity,
		"scope_sensitivity": scope_sensitivity,
		"invert_y": invert_y,
		"left_handed": left_handed,
		"haptics": haptics,
		"language": language,
	}


func from_dict(d: Dictionary) -> void:
	graphics_quality = clampi(int(d.get("graphics_quality", QUALITY_LOW)), 0, 2)
	adaptive_resolution = bool(d.get("adaptive_resolution", true))
	show_fps = bool(d.get("show_fps", false))
	master_volume = float(d.get("master_volume", 0.9))
	music_volume = float(d.get("music_volume", 0.55))
	sfx_volume = float(d.get("sfx_volume", 1.0))
	ambient_volume = float(d.get("ambient_volume", 0.7))
	look_sensitivity = float(d.get("look_sensitivity", 1.0))
	scope_sensitivity = float(d.get("scope_sensitivity", 0.35))
	invert_y = bool(d.get("invert_y", false))
	left_handed = bool(d.get("left_handed", false))
	haptics = bool(d.get("haptics", true))
	language = String(d.get("language", "ar"))


func vibrate(ms: int = 30) -> void:
	if haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
