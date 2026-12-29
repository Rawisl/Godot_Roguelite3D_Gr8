class_name EnemyData
extends Resource

## Base definition for enemy archetypes 

@export_group("Identity")
@export var id: StringName = &"grunt"
@export var display_name_key: String = "enemy.grunt"

@export_group("Combat Stats")
@export var base_hp: int = 40
@export var base_damage: int = 6
@export var attack_interval: float = 1.0
@export var attack_range: float = 1.5
@export var move_speed: float = 3.5
@export var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
@export var knockback_force: float = 0.0
@export var projectile_speed: float = 20.0
## Ranged units: metres around the hero where a shot at it lands, so some miss. 0 aims true.
## Shots at towers, walls and the Fortress always aim true.
@export var hero_spread_radius: float = 0.0
## Pulls that landing point toward the hero (radius times randf() to this power): 0.5 spreads it
## evenly over the circle, 1 hits about 2 in 3 shots at a hero standing still in a 1 m circle,
## 2 about 4 in 5.
@export var hero_spread_bias: float = 1.0
## Melee swing cone toward the hero, in degrees; the hero outside it is not hit.
@export var attack_arc_deg: float = 100.0
## Game seconds from the start of a swing to the hit. 0 uses GameConfig.enemy_windup_time.
@export var attack_windup: float = 0.0
## Sword hits of the commander take poise; at 0 the unit breaks stance for
## GameConfig.enemy_poise_break_time. 0 = no poise (bosses), the unit never breaks.
@export var poise: int = 0
## Share of a sword hit's knockback (CharacterStats.sword_knockback_hit1..3) that slides the unit
## back while its poise is not broken: 1 for light units, 0 for units only pushed once broken.
## Not a stagger: its state and wind-up go on (GameConfig.enemy_sword_nudge_time).
@export var sword_nudge: float = 0.0
## Factor on this unit's hits on the Fortress and the towers, after the wave's structure curve
## (StructureDamage). 1 keeps the curve; below 1 for units that walk past the commander to the walls.
@export var structure_damage_mult: float = 1.0
## The same for the Fortress alone, on top of structure_damage_mult.
@export var fortress_damage_mult: float = 1.0

@export_group("Visuals & Animation")
@export var anim_walk: StringName = &"move/Running_A"
@export var anim_attack: StringName = &"melee/Melee_1H_Attack_Slice_Diagonal"
## Second of anim_attack where the blade passes (the default clip's). A melee swing plays the clip
## from the top at the speed that lands this moment on the end of the wind-up.
@export var anim_attack_hit_time: float = 0.45
@export var anim_shoot: StringName = &""

@export_group("Spawning & Navigation")
@export var spawn_cost: int = 1
@export var is_flying: bool = false
@export var is_ranged: bool = false
@export var knockback_immune: bool = false
@export var aggro_range: float = 10.0
@export var agent_radius: float = 0.5

@export_group("Targeting Rules")
## Ordered category priority: PLAYER, TOWER_GROUND, TOWER_WALL, FORTRESS
@export var target_rules: Array[StringName] = [&"FORTRESS"]

## True: the unit never rolls to chase the hero and hits do not turn it; only Battle Cry pulls it.
@export var ignores_hero: bool = false
## Speed factor from spawn until the first contact with the hero or the Fortress (Brute rush).
@export var spawn_rush_speed_mult: float = 1.0

@export_group("Rewards")
@export var gold_reward: int = 4
@export var prestige_reward: int = 1
@export var xp_value: int = 1
## A basic unit: its death drops Mithril at GameConfig.mithril_drop_pct_basic, the others at
## mithril_drop_pct_other. Bosses drop theirs through boss_defeated.
@export var basic_mithril: bool = false

@export_group("Tower Debuff")
## A hit on a shooting tower slows its fire by this share for this long. 0 = none.
@export var tower_fire_slow_pct: float = 0.0
@export var tower_fire_slow_duration: float = 0.0

@export_group("Traits")
## Every trait is off by default, so a unit without them behaves as before.
@export var is_stealth: bool = false
@export var stealth_opacity: float = 1.0
## A stealth unit this close to the commander, in metres, stands in the open: drawn whole, and towers
## can aim at it. 0 keeps it hidden all the time.
@export var stealth_reveal_radius: float = 0.0
@export var explode_on_contact: bool = false
@export var explode_on_death: bool = false
@export var explode_radius: float = 0.0
@export var explode_damage: int = 0
@export var explode_windup: float = 0.0
## Knockback the blast gives the commander (Bomber, Captain).
@export var explode_knockback: float = 0.0
@export var invuln_hp_threshold: float = 0.0
@export var invuln_duration: float = 0.0
@export var is_charger: bool = false
@export var impact_damage: int = 0
@export var impact_knockback: float = 0.0
@export var revive_count: int = 0
@export var revive_delay: float = 0.0
@export var revive_dmg_mult: float = 1.0
## Share of max HP the unit stands up with after a revive.
@export var revive_hp_pct: float = 1.0

@export_group("Skill")
## The unit's skill (SkillEnemy), null for none. Not a column of balance.xlsx: it is edited in
## data/enemies/skills/.
@export var skill: EnemySkillData

## Trait ids shown to the player (EnemyTraits.ALL), from the flags above, in that order.
var traits: Array[StringName]:
	get:
		var result: Array[StringName] = []
		if is_stealth:
			result.append(&"stealth")
		if explode_on_contact or explode_on_death:
			result.append(&"explode")
		if invuln_duration > 0.0 and invuln_hp_threshold > 0.0:
			result.append(&"undying")
		if revive_count > 0:
			result.append(&"revive")
		if is_charger:
			result.append(&"charge")
		return result

# Backward-compatibility aliases
var max_hp: int:
	get: return base_hp
	set(v): base_hp = v
var damage: int:
	get: return base_damage
	set(v): base_damage = v


func get_scaled_hp(hp_mult: float) -> int:
	return maxi(1, int(round(float(base_hp) * hp_mult)))

func get_scaled_damage(dmg_mult: float) -> int:
	return maxi(1, int(round(float(base_damage) * dmg_mult)))

func get_scaled_speed(speed_mult: float) -> float:
	return move_speed * speed_mult
