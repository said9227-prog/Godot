extends Node
## Mobile performance governor: quality tiers, adaptive 3D resolution, frame pacing.

signal fps_updated(fps: float)
signal scale_changed(scale: float)

const MIN_SCALE := 0.55
const MAX_SCALE := 1.0
const SAMPLE_TIME := 1.0

var current_fps: float = 60.0
var _sample_acc: float = 0.0
var _frames: int = 0
var _scale: float = 0.85
var _cooldown: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_settings()


func apply_settings() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var quality := SettingsManager.graphics_quality
	_scale = SettingsManager.render_scale
	if vp is Window:
		(vp as Window).scaling_3d_scale = _scale
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.msaa_2d = Viewport.MSAA_DISABLED
	if quality >= SettingsManager.QUALITY_MEDIUM:
		vp.msaa_2d = Viewport.MSAA_2X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_debanding = quality >= SettingsManager.QUALITY_MEDIUM
	vp.use_taa = false

	# Shadow quality / distance.
	var shadow_size := 1024
	if quality == SettingsManager.QUALITY_MEDIUM:
		shadow_size = 2048
	elif quality == SettingsManager.QUALITY_HIGH:
		shadow_size = 4096
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	# Positional shadow atlas size is a project-level setting; scale it per tier.
	ProjectSettings.set_setting("rendering/lights_and_shadows/positional_shadow/atlas_size",
		512 if quality == SettingsManager.QUALITY_LOW else 1024)

	# Frame pacing: cap to 60 fps on low tier to save battery, 90 otherwise.
	Engine.max_fps = 60 if quality == SettingsManager.QUALITY_LOW else 90

	# Texture / mesh streaming budget hints.
	if quality == SettingsManager.QUALITY_LOW:
		RenderingServer.set_default_clear_color(Color(0.05, 0.06, 0.06))
	scale_changed.emit(_scale)


func _process(delta: float) -> void:
	_frames += 1
	_sample_acc += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if _sample_acc < SAMPLE_TIME:
		return
	current_fps = float(_frames) / _sample_acc
	fps_updated.emit(current_fps)
	_frames = 0
	_sample_acc = 0.0
	if not SettingsManager.adaptive_resolution or _cooldown > 0.0:
		return
	_adapt()


func _adapt() -> void:
	var vp := get_viewport()
	if vp == null or not (vp is Window):
		return
	var new_scale := _scale
	if current_fps < 45.0:
		new_scale = maxf(MIN_SCALE, _scale - 0.07)
	elif current_fps > 58.0:
		new_scale = minf(minf(MAX_SCALE, SettingsManager.render_scale), _scale + 0.04)
	if absf(new_scale - _scale) > 0.01:
		_scale = new_scale
		(vp as Window).scaling_3d_scale = _scale
		_cooldown = 2.5  # avoid oscillation
		scale_changed.emit(_scale)


func current_render_scale() -> float:
	return _scale


func quality_name() -> String:
	return SettingsManager.quality_label()
