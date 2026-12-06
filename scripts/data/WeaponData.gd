## Weapon definition resource. One .tres file per weapon in res://resources/weapons/.
class_name WeaponData
extends Resource

enum Category { SNIPER, TACTICAL, ASSAULT, PISTOL }

@export var id: String = ""
@export var name_ar: String = ""
@export var name_en: String = ""
@export var category: Category = Category.SNIPER

@export_group("Ballistics")
@export var damage: float = 90.0
@export var headshot_multiplier: float = 2.5
@export var penetration: float = 1.0
@export var max_range: float = 900.0
@export var bullet_speed: float = 850.0

@export_group("Handling")
@export var fire_rate: float = 1.2          # shots per second
@export var automatic: bool = false
@export var magazine_size: int = 5
@export var reserve_ammo: int = 30
@export var reload_time: float = 2.6
@export var bolt_action: bool = true

@export_group("Accuracy")
@export var hip_spread: float = 3.5         # degrees
@export var aim_spread: float = 0.15
@export var recoil_vertical: float = 3.2    # degrees per shot
@export var recoil_horizontal: float = 0.9
@export var sway: float = 1.0

@export_group("Scope")
@export var scoped: bool = true
@export var zoom_fov: float = 9.0
@export var zoom_levels: PackedFloat32Array = PackedFloat32Array([9.0, 4.5])
@export var scope_time: float = 0.22

@export_group("Presentation")
@export var model_path: String = ""
@export var fire_sound: String = "sniper_fire"
@export var reload_sound: String = "weapon_reload"
@export var muzzle_scale: float = 1.0
@export var price: int = 0
@export var unlock_level: int = 1

func display_name(lang: String = "ar") -> String:
	return name_ar if lang == "ar" else name_en

func category_name(lang: String = "ar") -> String:
	var names_ar := ["قناصة", "تكتيكي", "هجومي", "مسدس"]
	var names_en := ["Sniper", "Tactical", "Assault", "Pistol"]
	return names_ar[category] if lang == "ar" else names_en[category]

func upgrade_damage(level: int) -> float:
	return damage * (1.0 + 0.08 * float(level))

func upgrade_magazine(level: int) -> int:
	return magazine_size + level
