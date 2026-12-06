## Environment definition resource. One .tres per theatre in res://resources/environments/.
class_name EnvironmentData
extends Resource

enum Biome { URBAN, VILLAGE, FOREST, DESERT, MOUNTAIN, MILITARY, INDUSTRIAL, COASTAL }

@export var id: String = "city"
@export var name_ar: String = ""
@export var name_en: String = ""
@export var biome: Biome = Biome.URBAN

@export_group("Look")
@export var sky_top: Color = Color(0.35, 0.52, 0.72)
@export var sky_horizon: Color = Color(0.78, 0.82, 0.86)
@export var sun_color: Color = Color(1.0, 0.96, 0.88)
@export var sun_energy: float = 1.25
@export var ambient_energy: float = 0.55
@export var fog_color: Color = Color(0.72, 0.76, 0.80)
@export var fog_density: float = 0.008
@export var dust_amount: float = 0.0
@export var ground_texture: String = "res://assets/textures/tex_asphalt.png"
@export var ground_tint: Color = Color(1, 1, 1)
@export var accent_color: Color = Color(0.20, 0.75, 0.52)

@export_group("Layout")
@export var area_size: float = 260.0
@export var building_count: int = 14
@export var tree_count: int = 0
@export var rock_count: int = 6
@export var prop_density: float = 1.0
@export var cover_rings: int = 3
@export var has_water: bool = false
@export var mesa_count: int = 0
@export var ambience_sound: String = "amb_city"
@export var music: String = "music_combat"

func name_in(lang: String = "ar") -> String:
	return name_ar if lang == "ar" else name_en
