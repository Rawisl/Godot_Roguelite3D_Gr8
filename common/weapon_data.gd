class_name WeaponData
extends Resource
## One sword variant: range, model, VFX and one effect with its numbers. Loaded from data/weapons/<id>.tres.

@export var id: StringName
@export var name_key: StringName  # locale key, UI calls tr(name_key)
@export var model: PackedScene
@export var vfx: PackedScene
@export var icon: Texture2D
## Multiplies the sword range of the base sword. 1.0 = unchanged.
@export var range_mult: float = 1.0
## Type of the sword's hits and of its effect (burn, chain). A magic_share in params makes that share of a hit Magic.
@export var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
## What the weapon does on a hit: none, slow, chain, burn, rampage (Ma Kiếm) or swift (Song Đao Phong Ba).
@export var effect_id: StringName = &"none"
## What the sword turns into for a while after its last blow (the lightning sword, DragonSwings); null for most.
@export var form: WeaponData
## Numbers of the effect, for example frost_slow_pct, and of the last blow, for example dragon_time. Some change how
## the sword is swung whatever its effect: attack_speed_mult, swing_arc_deg, swing_targets, combo_swings,
## last_arc_deg, swing_mult and last_blow_mult (the damage of a swing and of the last blow over the plain sword's),
## knockback_mult, move_speed_mult and wear_mult. slam_every makes each so-many-th swing one that is brought down on the
## ground, with slam_mult in place of swing_mult.
@export var params: Dictionary[StringName, float] = {}


func get_param(key: StringName, default: float = 0.0) -> float:
	return params.get(key, default)
