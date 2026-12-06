class_name LevelBuilder
extends Node3D
## Procedural level construction for the eight theatres. Scatters real GLB props,
## builds collision from asset bounds, generates the navigation mesh, lighting,
## sky, fog and weather. One theatre is resident at a time.

const MODEL_DIR := "res://assets/models/props/"
const TEXTURE_DIR := "res://assets/textures/"

@export var nav_region_path: NodePath = ^"../NavRegion"
@export var props_root_path: NodePath = ^"../Props"
@export var sun_path: NodePath = ^"../Sun"
@export var world_env_path: NodePath = ^"../WorldEnvironment"
@export var particles_root_path: NodePath = ^"../Effects"

var environment_data: EnvironmentData
var mission: MissionData
var _rng := RandomNumberGenerator.new()
var _scene_cache: Dictionary = {}
var _props_root: Node3D
var _nav_region: NavigationRegion3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _effects: Node3D
var _extraction := Vector3.ZERO
var player_spawn := Vector3(0, 0.1, 40)
var enemy_spawns: Array[Vector3] = []
var cover_points: Array[Vector3] = []
var patrol_sets: Array = []
var _occupied: Array[Vector3] = []
var _area := 260.0


func build(env: EnvironmentData, m: MissionData) -> void:
	environment_data = env
	mission = m
	_area = env.area_size
	_rng.seed = m.world_seed
	_props_root = get_node_or_null(props_root_path) as Node3D
	_nav_region = get_node_or_null(nav_region_path) as NavigationRegion3D
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	_world_env = get_node_or_null(world_env_path) as WorldEnvironment
	_effects = get_node_or_null(particles_root_path) as Node3D
	if _props_root == null:
		_props_root = Node3D.new()
		_props_root.name = "Props"
		add_child(_props_root)
	if _effects == null:
		_effects = Node3D.new()
		_effects.name = "Effects"
		add_child(_effects)

	_build_ground()
	_build_boundaries()
	_build_environment_lighting()
	_build_spawns()
	_scatter_theatre()
	_build_navigation()
	_build_extraction()
	if env.has_water:
		_build_water()
	if env.dust_amount > 0.0 or m.weather == "dust":
		_build_dust()
	if m.weather == "fog":
		_apply_heavy_fog()
	AudioManager.play_ambience(env.ambience_sound)
	AudioManager.play_music("combat" if not m.night else "combat")


# ---------------------------------------------------------------------------
# terrain / boundaries
# ---------------------------------------------------------------------------
func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(_area * 2.2, _area * 2.2)
	plane.subdivide_width = 4
	plane.subdivide_depth = 4
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _texture(environment_data.ground_texture)
	mat.albedo_color = environment_data.ground_tint
	mat.roughness = 1.0
	mat.uv1_scale = Vector3(_area * 0.35, _area * 0.35, 1.0)
	mat.uv1_triplanar = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ground.material_override = mat
	_props_root.add_child(ground)

	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("concrete")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_area * 2.2, 1.0, _area * 2.2)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	_props_root.add_child(body)


func _build_boundaries() -> void:
	var half := _area * 0.95
	var body := StaticBody3D.new()
	body.name = "Boundary"
	body.collision_layer = 1
	body.add_to_group("rock")
	var height := 40.0
	var walls := [
		[Vector3(0, height * 0.5, -half), Vector3(_area * 2.0, height, 2.0)],
		[Vector3(0, height * 0.5, half), Vector3(_area * 2.0, height, 2.0)],
		[Vector3(-half, height * 0.5, 0), Vector3(2.0, height, _area * 2.0)],
		[Vector3(half, height * 0.5, 0), Vector3(2.0, height, _area * 2.0)],
	]
	for w in walls:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = w[1]
		shape.shape = box
		shape.position = w[0]
		body.add_child(shape)
	_props_root.add_child(body)


# ---------------------------------------------------------------------------
# environment / lighting
# ---------------------------------------------------------------------------
func _build_environment_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	var night := mission.night
	psm.sky_top_color = Color(0.02, 0.03, 0.07) if night else environment_data.sky_top
	psm.sky_horizon_color = Color(0.06, 0.08, 0.13) if night else environment_data.sky_horizon
	psm.ground_bottom_color = Color(0.02, 0.02, 0.02)
	psm.ground_horizon_color = psm.sky_horizon_color
	psm.sun_angle_max = 18.0
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.16 if night else environment_data.ambient_energy
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05 if night else 1.0
	env.glow_enabled = SettingsManager.graphics_quality >= SettingsManager.QUALITY_MEDIUM
	env.fog_enabled = true
	env.fog_light_color = environment_data.fog_color
	env.fog_light_energy = 0.4 if night else 0.9
	env.fog_density = environment_data.fog_density * (2.2 if mission.weather == "fog" else 1.0)
	env.fog_sky_affect = 0.25
	env.ssao_enabled = false
	env.ssr_enabled = false
	env.sdfgi_enabled = false
	if _world_env == null:
		_world_env = WorldEnvironment.new()
		_world_env.name = "WorldEnvironment"
		add_child(_world_env)
	_world_env.environment = env

	if _sun == null:
		_sun = DirectionalLight3D.new()
		_sun.name = "Sun"
		add_child(_sun)
	var t := clampf(mission.time_of_day, 0.05, 0.95)
	_sun.rotation_degrees = Vector3(-lerpf(12.0, 78.0, sin(t * PI)), lerpf(-120.0, 120.0, t), 0.0)
	_sun.light_color = Color(0.55, 0.62, 0.85) if night else environment_data.sun_color
	_sun.light_energy = 0.18 if night else environment_data.sun_energy
	_sun.shadow_enabled = SettingsManager.shadows_enabled
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = SettingsManager.draw_distance
	_sun.directional_shadow_blend_splits = true
	_sun.light_angular_distance = 0.6
	if night:
		var moon := OmniLight3D.new()
		moon.name = "MoonFill"
		moon.light_color = Color(0.4, 0.5, 0.8)
		moon.light_energy = 0.5
		moon.omni_range = 120.0
		moon.position = Vector3(0, 40, 0)
		add_child(moon)


func _apply_heavy_fog() -> void:
	if _world_env and _world_env.environment:
		_world_env.environment.fog_density = maxf(0.02, _world_env.environment.fog_density)


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Sea"
	var plane := PlaneMesh.new()
	plane.size = Vector2(_area * 3.0, _area * 3.0)
	water.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _texture(TEXTURE_DIR + "tex_water.png")
	mat.albedo_color = Color(0.18, 0.36, 0.44)
	mat.roughness = 0.12
	mat.metallic = 0.35
	mat.uv1_scale = Vector3(40, 40, 1)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.92
	water.material_override = mat
	water.position = Vector3(0, -0.35, -_area * 0.85)
	_props_root.add_child(water)


func _build_dust() -> void:
	var p := GPUParticles3D.new()
	p.name = "Dust"
	p.amount = 90 if SettingsManager.graphics_quality > 0 else 45
	p.lifetime = 9.0
	p.preprocess = 3.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(_area, 6.0, _area)
	pm.direction = Vector3(1, 0.1, 0)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.05, -0.02, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.6
	pm.color = environment_data.fog_color
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.16)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	p.draw_pass_1 = quad
	p.position = Vector3(0, 5, 0)
	p.visibility_aabb = AABB(Vector3(-_area, -20, -_area), Vector3(_area * 2, 60, _area * 2))
	_effects.add_child(p)


# ---------------------------------------------------------------------------
# theatre scatter
# ---------------------------------------------------------------------------
func _scatter_theatre() -> void:
	var biome := environment_data.biome
	var buildings := _buildings_for(biome)
	var count := environment_data.building_count
	for i in count:
		var model: String = buildings[_rng.randi() % buildings.size()]
		var pos := _pick_position(28.0, _area * 0.72)
		var inst := _spawn_prop(model, pos, _rng.randf() * TAU, 1.0)
		if inst:
			inst.add_to_group("building")
			_add_bounds_collision(inst, "concrete")
			_occupied.append(pos)
	# cover props ring around the play space
	var cover_models := ["prop_sandbags", "prop_crate", "prop_barrel", "rock_small", "prop_crate_big"]
	for i in int(environment_data.cover_rings * 8 * environment_data.prop_density):
		var model: String = cover_models[_rng.randi() % cover_models.size()]
		var pos := _pick_position(12.0, _area * 0.55)
		var inst := _spawn_prop(model, pos, _rng.randf() * TAU, _rng.randf_range(0.9, 1.25))
		if inst:
			_add_bounds_collision(inst, "wood" if model.contains("crate") else ("metal" if model.contains("barrel") else "concrete"))
			cover_points.append(pos)
	# biome-specific nature / detail
	match biome:
		EnvironmentData.Biome.FOREST:
			_multimesh_scatter("tree_pine", environment_data.tree_count + 90, 0.8, 1.5)
			_multimesh_scatter("tree_pine_small", 60, 0.7, 1.2)
			_multimesh_scatter("bush", 90, 0.8, 1.4)
			_scatter_rocks(18)
		EnvironmentData.Biome.DESERT:
			_scatter_rocks(14)
			_multimesh_scatter("tree_dead", 12, 0.8, 1.2)
			for i in environment_data.mesa_count:
				var pos := _pick_position(_area * 0.7, _area * 0.95)
				var inst := _spawn_prop("rock_mesa", pos, _rng.randf() * TAU, _rng.randf_range(2.2, 4.5))
				if inst:
					_add_bounds_collision(inst, "rock")
		EnvironmentData.Biome.MOUNTAIN:
			_scatter_rocks(26)
			for i in environment_data.mesa_count + 4:
				var pos := _pick_position(_area * 0.72, _area * 0.95)
				var inst := _spawn_prop("rock_mesa", pos, _rng.randf() * TAU, _rng.randf_range(2.6, 5.5))
				if inst:
					_add_bounds_collision(inst, "rock")
			_multimesh_scatter("tree_pine_small", 40, 0.6, 1.0)
		EnvironmentData.Biome.VILLAGE:
			_multimesh_scatter("tree_palm", 18, 0.8, 1.3)
			_multimesh_scatter("bush", 30, 0.7, 1.1)
		EnvironmentData.Biome.COASTAL:
			_multimesh_scatter("tree_palm", 26, 0.8, 1.3)
			for i in 3:
				_spawn_prop("prop_dock", Vector3(-_area * 0.2 + i * 24.0, 0, -_area * 0.82), 0.0, 1.0)
		EnvironmentData.Biome.MILITARY:
			_spawn_prop("bld_watchtower", Vector3(_area * 0.3, 0, _area * 0.25), 0.0, 1.0)
			_spawn_prop("bld_watchtower", Vector3(-_area * 0.32, 0, -_area * 0.2), 0.0, 1.0)
			for i in 4:
				_spawn_prop("prop_jeep", _pick_position(20, _area * 0.6), _rng.randf() * TAU, 1.0)
			_multimesh_scatter("prop_fence", 14, 0.8, 1.0)
		EnvironmentData.Biome.URBAN:
			for i in 6:
				_spawn_prop("prop_jeep", _pick_position(16, _area * 0.5), _rng.randf() * TAU, 1.0)
			_multimesh_scatter("prop_antenna", 6, 0.9, 1.2)
		EnvironmentData.Biome.INDUSTRIAL:
			_multimesh_scatter("prop_barrel", 40, 0.8, 1.2)
			_multimesh_scatter("prop_crate", 30, 0.8, 1.2)


func _buildings_for(biome: int) -> Array[String]:
	match biome:
		EnvironmentData.Biome.URBAN:
			return ["bld_block_a", "bld_block_b", "bld_block_c", "bld_container", "bld_container_b"]
		EnvironmentData.Biome.VILLAGE:
			return ["bld_house_village", "bld_house_village_b", "bld_hut_desert"]
		EnvironmentData.Biome.DESERT:
			return ["bld_hut_desert", "bld_hut_desert", "bld_house_village_b"]
		EnvironmentData.Biome.MILITARY:
			return ["bld_barracks", "bld_barracks", "bld_container", "bld_watchtower"]
		EnvironmentData.Biome.INDUSTRIAL:
			return ["bld_factory", "bld_container", "bld_container_b", "bld_barracks"]
		EnvironmentData.Biome.COASTAL:
			return ["bld_hut_desert", "bld_container", "bld_house_village"]
		EnvironmentData.Biome.FOREST:
			return ["bld_house_village_b", "bld_hut_desert", "bld_container"]
		EnvironmentData.Biome.MOUNTAIN:
			return ["bld_hut_desert", "bld_container", "bld_barracks"]
	return ["bld_block_a"]


func _scatter_rocks(count: int) -> void:
	for i in count:
		var pos := _pick_position(10.0, _area * 0.8)
		var inst := _spawn_prop("rock_large", pos, _rng.randf() * TAU, _rng.randf_range(1.0, 2.6))
		if inst:
			_add_bounds_collision(inst, "rock")
			cover_points.append(pos)


func _multimesh_scatter(model_name: String, count: int, min_scale: float, max_scale: float) -> void:
	var packed := _prop_scene(model_name)
	if packed == null:
		return
	var prototype := packed.instantiate() as Node3D
	prototype.position = Vector3(0, -500, 0)
	_props_root.add_child(prototype)
	var mesh: Mesh = null
	for child in prototype.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh:
			mesh = (child as MeshInstance3D).mesh
			break
	if mesh == null:
		prototype.queue_free()
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var pos := _pick_position(6.0, _area * 0.92)
		var s := _rng.randf_range(min_scale, max_scale)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(b, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MM_" + model_name
	mmi.multimesh = mm
	mmi.visibility_range_end = SettingsManager.draw_distance
	_props_root.add_child(mmi)
	prototype.queue_free()


func _prop_scene(model_name: String) -> PackedScene:
	if _scene_cache.has(model_name):
		return _scene_cache[model_name]
	var path := MODEL_DIR + model_name + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("LevelBuilder: missing prop %s" % path)
		return null
	var packed := load(path) as PackedScene
	_scene_cache[model_name] = packed
	return packed


func _spawn_prop(model_name: String, pos: Vector3, yaw: float, scale_mul: float) -> Node3D:
	var packed := _prop_scene(model_name)
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.position = pos + Vector3(0, 0.02, 0)
	inst.rotation.y = yaw
	if not is_equal_approx(scale_mul, 1.0):
		inst.scale = Vector3.ONE * scale_mul
	_props_root.add_child(inst)
	return inst


func _add_bounds_collision(root: Node3D, material_group: String) -> void:
	var aabb := _combined_aabb(root)
	if aabb.size == Vector3.ZERO:
		return
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(material_group)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = aabb.size
	shape.shape = box
	shape.position = aabb.get_center()
	body.add_child(shape)
	root.add_child(body)


func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			var local := mi.get_aabb()
			var to_root := _transform_relative(mi, root)
			var a := to_root * local
			if first:
				result = a
				first = false
			else:
				result = result.merge(a)
	return result


func _transform_relative(node: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _pick_position(min_center_dist: float, max_radius: float) -> Vector3:
	for attempt in 24:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(min_center_dist, max_radius)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		if p.distance_to(player_spawn) < 18.0 and attempt < 20:
			continue
		var ok := true
		for o in _occupied:
			if o.distance_to(p) < 12.0:
				ok = false
				break
		if ok:
			return p
	return Vector3(_rng.randf_range(-max_radius, max_radius), 0.0, _rng.randf_range(-max_radius, max_radius))


func pick_open_position(radius_fraction: float = 0.5) -> Vector3:
	return _pick_position(20.0, _area * radius_fraction)


# ---------------------------------------------------------------------------
# navigation / spawns
# ---------------------------------------------------------------------------
func _build_navigation() -> void:
	if _nav_region == null:
		return
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.9
	nm.agent_height = 1.8
	nm.cell_size = 0.5
	nm.cell_height = 0.5
	var half := _area * 0.9
	var cells := 4
	var verts := PackedVector3Array()
	for z in cells + 1:
		for x in cells + 1:
			verts.append(Vector3(-half + (2.0 * half) * float(x) / cells, 0.0, -half + (2.0 * half) * float(z) / cells))
	nm.vertices = verts
	var polys: Array[PackedInt32Array] = []
	for z in cells:
		for x in cells:
			var i0 := z * (cells + 1) + x
			var i1 := i0 + 1
			var i2 := i0 + (cells + 1)
			var i3 := i2 + 1
			polys.append(PackedInt32Array([i0, i2, i3, i1]))
	for p in polys:
		nm.add_polygon(p)
	_nav_region.navigation_mesh = nm
	_nav_region.visible = false


func _build_spawns() -> void:
	player_spawn = Vector3(0, 0.15, _area * 0.55)
	enemy_spawns.clear()
	patrol_sets.clear()
	for i in 12:
		var a := TAU * float(i) / 12.0
		var r := _area * _rng.randf_range(0.28, 0.62)
		enemy_spawns.append(Vector3(cos(a) * r, 0.15, sin(a) * r))
	for s in 4:
		var path: Array[Vector3] = []
		for k in 4:
			var a2 := TAU * float(k) / 4.0 + float(s) * 0.8
			var r2 := _area * _rng.randf_range(0.2, 0.45)
			path.append(Vector3(cos(a2) * r2, 0.15, sin(a2) * r2))
		patrol_sets.append(path)


func _build_extraction() -> void:
	_extraction = Vector3(0, 0, -_area * 0.55)
	if mission and mission.objective_type == MissionData.ObjectiveType.REACH:
		var marker := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 4.0
		cyl.bottom_radius = 4.0
		cyl.height = 0.12
		marker.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.15, 0.85, 0.5, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.1, 0.9, 0.4)
		marker.material_override = mat
		marker.position = _extraction + Vector3(0, 0.08, 0)
		_props_root.add_child(marker)
		var label := Label3D.new()
		label.text = "EXTRACTION"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 64
		label.modulate = Color(0.3, 1, 0.6)
		label.no_depth_test = true
		label.position = _extraction + Vector3(0, 3.0, 0)
		_props_root.add_child(label)


func extraction_point() -> Vector3:
	return _extraction


func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	push_warning("LevelBuilder: missing texture %s" % path)
	return null
