extends Node
## Pooled audio playback: SFX, 3D positional SFX, music and looping ambience.

const SFX := {
	"sniper_fire": ["res://assets/audio/sfx/weapon_sniper_fire_01.wav", "res://assets/audio/sfx/weapon_sniper_fire_02.wav"],
	"heavy_fire": ["res://assets/audio/sfx/weapon_heavy_fire.wav"],
	"assault_fire": ["res://assets/audio/sfx/weapon_assault_fire_01.wav", "res://assets/audio/sfx/weapon_assault_fire_02.wav"],
	"pistol_fire": ["res://assets/audio/sfx/weapon_pistol_fire.wav"],
	"dry_fire": ["res://assets/audio/sfx/weapon_dry_fire.wav"],
	"reload_out": ["res://assets/audio/sfx/weapon_reload_out.wav"],
	"reload_in": ["res://assets/audio/sfx/weapon_reload_in.wav"],
	"bolt_cycle": ["res://assets/audio/sfx/weapon_bolt_cycle.wav"],
	"weapon_switch": ["res://assets/audio/sfx/weapon_switch.wav"],
	"scope_in": ["res://assets/audio/sfx/weapon_scope_in.wav"],
	"scope_out": ["res://assets/audio/sfx/weapon_scope_out.wav"],
	"bullet_whizz": ["res://assets/audio/sfx/bullet_whizz.wav"],
	"impact_flesh": ["res://assets/audio/sfx/impact_flesh.wav"],
	"impact_metal": ["res://assets/audio/sfx/impact_metal.wav"],
	"impact_concrete": ["res://assets/audio/sfx/impact_concrete.wav"],
	"impact_wood": ["res://assets/audio/sfx/impact_wood.wav"],
	"footstep": ["res://assets/audio/sfx/footstep_01.wav", "res://assets/audio/sfx/footstep_02.wav"],
	"crouch": ["res://assets/audio/sfx/crouch.wav"],
	"heartbeat": ["res://assets/audio/sfx/heartbeat.wav"],
	"player_hit": ["res://assets/audio/sfx/player_hit.wav"],
	"ui_click": ["res://assets/audio/ui/ui_click.wav"],
	"ui_hover": ["res://assets/audio/ui/ui_hover.wav"],
	"ui_back": ["res://assets/audio/ui/ui_back.wav"],
	"ui_error": ["res://assets/audio/ui/ui_error.wav"],
	"mission_success": ["res://assets/audio/ui/mission_success.wav"],
	"mission_fail": ["res://assets/audio/ui/mission_fail.wav"],
	"xp_gain": ["res://assets/audio/ui/xp_gain.wav"],
	"achievement": ["res://assets/audio/ui/achievement.wav"],
	"enemy_alert": ["res://assets/audio/sfx/enemy_alert.wav"],
	"enemy_pain": ["res://assets/audio/sfx/enemy_pain.wav"],
	"enemy_death": ["res://assets/audio/sfx/enemy_death.wav"],
}

const MUSIC := {
	"menu": "res://assets/audio/music/music_menu.wav",
	"combat": "res://assets/audio/music/music_combat.wav",
}

const AMBIENCE := {
	"amb_wind": "res://assets/audio/ambience/amb_wind.wav",
	"amb_forest": "res://assets/audio/ambience/amb_forest.wav",
	"amb_desert": "res://assets/audio/ambience/amb_desert.wav",
	"amb_city": "res://assets/audio/ambience/amb_city.wav",
	"amb_sea": "res://assets/audio/ambience/amb_sea.wav",
}

const POOL_SIZE := 12
const POOL_3D_SIZE := 14

var _pool: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_index := 0
var _pool3d_index := 0
var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _cache: Dictionary = {}
var _current_music := ""


func _ready() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	_ensure_bus("Ambience")

	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)

	for i in POOL_3D_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.max_distance = 140.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 12.0
		add_child(p3)
		_pool_3d.append(p3)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Ambience"
	add_child(_ambience_player)

	if SettingsManager:
		SettingsManager._apply_audio()


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


func set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	linear = clampf(linear, 0.0001, 1.0)
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


func _stream(path: String, loop: bool = false) -> AudioStream:
	var key := path + ("#loop" if loop else "")
	if _cache.has(key):
		return _cache[key]
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing stream %s" % path)
		return null
	var s: AudioStream = load(path)
	if s == null:
		return null
	if loop and s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / (2 * (2 if w.stereo else 1))
		s = w
	_cache[key] = s
	return s


func play_sfx(sfx_name: String, volume_db: float = 0.0, pitch_var: float = 0.06) -> void:
	if not SFX.has(sfx_name):
		return
	var variants: Array = SFX[sfx_name]
	var path: String = variants[randi() % variants.size()]
	var stream := _stream(path)
	if stream == null:
		return
	var p := _pool[_pool_index]
	_pool_index = (_pool_index + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func play_sfx_3d(sfx_name: String, position: Vector3, volume_db: float = 0.0, pitch_var: float = 0.05) -> void:
	if not SFX.has(sfx_name):
		return
	var variants: Array = SFX[sfx_name]
	var stream := _stream(variants[randi() % variants.size()])
	if stream == null:
		return
	var p := _pool_3d[_pool3d_index]
	_pool3d_index = (_pool3d_index + 1) % POOL_3D_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.global_position = position
	p.play()


func play_music(track: String, fade: float = 0.6) -> void:
	if _current_music == track:
		return
	var path: String = MUSIC.get(track, "")
	if path == "":
		return
	var stream := _stream(path, true)
	if stream == null:
		return
	_current_music = track
	_music_player.stream = stream
	_music_player.volume_db = -40.0
	_music_player.play()
	_fade(_music_player, 0.0, fade)


func stop_music(fade: float = 0.5) -> void:
	_current_music = ""
	_fade(_music_player, -40.0, fade, true)


func play_ambience(amb_name: String, fade: float = 1.0) -> void:
	var path: String = AMBIENCE.get(amb_name, "")
	if path == "":
		path = AMBIENCE["amb_wind"]
	var stream := _stream(path, true)
	if stream == null:
		return
	if _ambience_player.stream == stream and _ambience_player.playing:
		return
	_ambience_player.stream = stream
	_ambience_player.volume_db = -30.0
	_ambience_player.play()
	_fade(_ambience_player, -6.0, fade)


func stop_ambience(fade: float = 1.0) -> void:
	_fade(_ambience_player, -40.0, fade, true)


func _fade(player: AudioStreamPlayer, target_db: float, duration: float, stop_after: bool = false) -> void:
	if player == null:
		return
	var tw := create_tween()
	tw.tween_property(player, "volume_db", target_db, maxf(0.05, duration))
	if stop_after:
		tw.tween_callback(player.stop)
