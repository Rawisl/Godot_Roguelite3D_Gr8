class_name SkillFeelConfig
extends Resource
## How hard a skill's hit feels, by rarity tier (C, B, A, S): the camera shake, and the flash of
## light at the hit point. One row per tier in each array, so skills of one rarity feel alike.
## Most skills play it themselves at their moment (SkillFeelFx.play_hit and the rest); the ones in hits have it
## played for them as their hits land.

## Trauma sent to the camera at the hit moment (EventBus.screen_shake_requested), 0 for none.
@export var shake: PackedFloat32Array = PackedFloat32Array([0.3, 0.38, 0.48, 0.6])
## Real seconds the whole game holds still at the hit moment (TimeManager.hit_stop), 0 for none. Only the skills
## that ask for it (SkillFeelFx.play_hit_stop) use it; "Reduce flashing" turns it off.
@export var hit_stop: PackedFloat32Array = PackedFloat32Array([0.04, 0.055, 0.075, 0.1])
## Share of the shake kept when "Reduce flashing" is on.
@export_range(0.0, 1.0) var reduced_shake_scale := 0.5
## Peak energy of the flash light, and its reach in metres.
@export var flash_energy: PackedFloat32Array = PackedFloat32Array([2.0, 3.5, 5.0, 7.0])
@export var flash_range: PackedFloat32Array = PackedFloat32Array([4.0, 6.0, 8.0, 10.0])
## Seconds the flash light lives; it fades linearly. Kept under 0.15 s.
@export_range(0.02, 0.15) var flash_time := 0.12
## Height above the hit point of the flash light.
@export var flash_height := 1.2
## Skill id -> colour of its flash light, and of its hits on an enemy when their look has none (SkillHitStyle.own_color).
@export var flash_colors: Dictionary[StringName, Color] = {}
## Fewest seconds between two feel plays of one skill, so a double cast does not stack the shake.
@export var min_gap := 0.2
## Skill id -> how its hits are felt as they land on an enemy. A skill that plays its own feel stays out of it.
@export var hits: Dictionary[StringName, SkillHitFeel] = {}


func shake_of(tier: int) -> float:
	return _at(shake, tier)


func hit_stop_of(tier: int) -> float:
	return _at(hit_stop, tier)


func energy_of(tier: int) -> float:
	return _at(flash_energy, tier)


func range_of(tier: int) -> float:
	return _at(flash_range, tier)


func color_of(skill_id: StringName) -> Color:
	return flash_colors.get(skill_id, Color.WHITE)


static func _at(values: PackedFloat32Array, tier: int) -> float:
	if values.is_empty():
		return 0.0
	return values[clampi(tier, 0, values.size() - 1)]
