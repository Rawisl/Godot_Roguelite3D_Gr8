class_name AllyData
extends Resource
## One ally hero: its looks, its three skills and its numbers. Edited by hand in data/allies/.

## What a hero is for, shown on its card.
enum Role { DPS, SUPPORT, TANK }

const ROLE_KEYS: Dictionary[Role, StringName] = {
	Role.DPS: &"ally.role.dps",
	Role.SUPPORT: &"ally.role.support",
	Role.TANK: &"ally.role.tank",
}

@export var id: StringName
@export var name_key: StringName
@export var description_key: StringName
@export var role: Role = Role.DPS
@export var avatar: Texture2D
@export var scene: PackedScene

@export_group("Survivability")
@export var max_hp: int = 200
@export var move_speed: float = 5.0

@export_group("Basic attack")
## Attack at level 1. The basic attack and the skills (SkillData.values) are a percent of it.
@export var attack: int = 20
@export var attack_pct: float = 100.0
@export var attack_range: float = 2.4
@export var attack_arc_deg: float = 110.0
@export var attack_max_targets: int = 3
## Game seconds between two swings, and from the start of one to its blow.
@export var attack_interval: float = 0.8
@export var attack_windup: float = 0.3
@export var hit_height: float = 1.5
## Metres a light enemy slides from a blow, and the poise the blow takes.
@export var attack_push: float = 1.0
@export var attack_poise: int = 1
@export var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
## The clips of the attack, one after the other.
@export var attack_clips: Array[StringName] = [&"melee/Melee_1H_Attack_Slice_Diagonal",
		&"melee/Melee_1H_Attack_Slice_Horizontal", &"melee/Melee_1H_Attack_Chop"]

@export_group("Shooting")
## What the basic attack shoots, attack_range far; empty for a hero that strikes with what it holds.
@export var shot: PackedScene
@export var shot_speed: float = 22.0
## Metres over the ground the shot leaves from.
@export var shot_height: float = 1.1
## By itself it steps back from an enemy nearer than this.
@export var keep_away: float = 0.0

@export_group("Skills")
## Keys 1 to 3 in order, with the cooldown of each in game seconds. A slot with nothing in it yet stays empty.
@export var skills: Array[SkillData] = [null, null, null]
@export var skill_cooldowns: PackedFloat32Array = PackedFloat32Array([0, 0, 0])
## The level that opens each skill.
@export var skill_levels: PackedInt32Array = PackedInt32Array([1, 5, 10])
## Game seconds a cast roots it.
@export var cast_time: float = 0.45

@export_group("Upgrades in a run")
## Gold for each next level; its size plus one is the highest level.
@export var upgrade_costs: PackedInt32Array = PackedInt32Array([100, 200, 300, 400, 500, 650, 800, 950, 1100])
## What each level above 1 adds, as a share of the level 1 value.
@export var hp_per_level: float = 0.11
@export var attack_per_level: float = 0.09


func max_level() -> int:
	return upgrade_costs.size() + 1


## Gold from level to the next one, -1 at the highest.
func upgrade_cost(level: int) -> int:
	return upgrade_costs[level - 1] if level >= 1 and level < max_level() else -1


## Null for a slot that is still empty.
func skill_at(index: int) -> SkillData:
	return skills[index] if index >= 0 and index < skills.size() else null


func is_skill_open(index: int, level: int) -> bool:
	return index >= 0 and index < skill_levels.size() and level >= skill_levels[index]


## The place of the skill that level opens, -1 when it opens none.
func skill_opened_at(level: int) -> int:
	return skill_levels.find(level)


func hp_at(level: int) -> int:
	return roundi(max_hp * (1.0 + hp_per_level * (level - 1)))


func attack_at(level: int) -> float:
	return attack * (1.0 + attack_per_level * (level - 1))
