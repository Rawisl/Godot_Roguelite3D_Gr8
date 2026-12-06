class_name TowerData
extends Resource

@export var id: StringName
@export var display_name: String
@export var allowed_zones: Array[Enums.SlotZone] = []
@export var damage_type: Enums.DamageType = Enums.DamageType.PIERCE
@export var targets_ground: bool = true
@export var targets_air: bool = false
@export var min_range: float = 0.0
@export var projectile_scene: PackedScene
@export var projectile_speed: float = 20.0
@export var release_delay: float = 0.0
@export var splash_falloff_edge: float = 1.0
@export var levels: Array[TowerLevelData] = []
## Model scene per tier (1..3). Entries may repeat when one scene holds every tier.
@export var model_tier_scenes: Array[PackedScene] = []

## Missing entries use the nearest lower tier, or null when none is available.
func get_model_scene(tier: int) -> PackedScene:
	for i in range(mini(tier, model_tier_scenes.size()) - 1, -1, -1):
		if model_tier_scenes[i] != null:
			return model_tier_scenes[i]
	return null

## Model tier (1..3) shown at `level`: one model per level.
static func model_tier(level: int) -> int:
	return clampi(level, 1, 3)
