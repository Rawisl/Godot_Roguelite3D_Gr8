class_name CharacterStats
extends Resource

const MAX_INT := 9223372036854775807

## Commander stats. Starting values, tune in the .tres file during playtests.
## READ-ONLY at runtime: never assign to these fields. Meta bonuses (e.g. CMD_HP) are applied once in RunLoading and stored in RunState
## Do not enter percentages such as 60 or 80.

@export_group("Survivability")
@export var commander_max_hp: int = 100
@export_range(0.0, 0.75, 0.01) var armor_pct: float = 0.0
@export_range(0.0, 1.0, 0.01) var prep_heal_pct: float = 0.10
@export_range(0.0, 1.0, 0.01) var commander_low_hp_warning_pct: float = 0.25
@export_range(0.0, 1.0, 0.01) var fall_damage_pct: float = 0.15

@export_group("Movement")
@export var move_speed: float = 6.0
@export var dodge_distance: float = 4.0
@export var dodge_iframe: float = 0.3
@export var dodge_cooldown: float = 1.5
## Below this world height the commander counts as fallen off the map.
@export var fall_y_threshold: float = -5.0

@export_group("Sword & Attack")
@export var sword_damage: int = 20
@export var sword_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
@export var sword_range: float = 2.2
@export var sword_arc_deg: float = 90.0
@export var sword_max_targets: int = 3
## Height of the sword's hit volume and the height of its middle above the commander's feet.
@export var sword_hit_height: float = 1.5
@export var sword_hit_center_y: float = 0.9
@export var attack_interval: float = 0.45
@export var combo_hit3_mult: float = 1.5
## The third combo hit and the fifth (the spin) reach this many times sword_range (hit area and
## slash mark).
@export var combo_hit3_range_mult: float = 1.2
## The fourth hit (the thrust): damage times this, reach this many times sword_range.
@export var combo_hit4_mult: float = 1.2
@export var combo_hit4_range_mult: float = 1.5
## The fifth hit (the spin all round), the last of the combo: damage times this.
@export var combo_hit5_mult: float = 1.8
@export var combo_window: float = 0.35
## Seconds the first combo hit is shorter than attack_interval, so the second hit comes sooner
## (scaled with the weapon's attack speed like the interval).
@export var combo_hit1_time_cut: float = 0.05
## Game seconds the commander cannot walk after a hit before the last ends (a dodge lifts it; the
## next swing may start at once).
@export var combo_hit_move_lock: float = 0.1
## Poise each sword hit takes off a regular unit (hit 1 to 5). Only sword hits take poise.
@export var poise_hit1: int = 1
@export var poise_hit2: int = 1
@export var poise_hit3: int = 2
@export var poise_hit4: int = 1
@export var poise_hit5: int = 2
## A swing steps along the aim unless the nearest enemy ahead stands within the reach less
## sword_step_reach_cut: far enough to bring it sword_step_margin metres inside that, at most the
## knockback of the hit before (the last hit's for hit 1), so it makes up for that push. An enemy up to
## twice that far still gets the longest step; with nobody that near ahead it does not step.
@export var sword_step_margin: float = 0.1
@export var sword_step_reach_cut: float = 0.2
## A swing also looks for a target up to sword_lunge_range metres away: the enemy nearest the commander
## among those standing on the way to the cursor (within sword_lunge_lane_width of the line to it, up to
## the cursor), else the enemy nearest the cursor (within sword_lunge_cursor_radius of it), else the
## nearest one within sword_lunge_cone_deg either side of the way the commander faces (75 makes a
## 150 degree fan ahead; a phone has no cursor, so only this). It turns to it and runs at it
## at sword_lunge_speed metres a second, easing in and out, but at most sword_lunge_max metres, and the
## swing lands as it arrives. A lunge longer than the plain step replaces it.
@export var sword_lunge_range: float = 15.0
@export var sword_lunge_max: float = 1.0
@export var sword_lunge_lane_width: float = 1.0
@export var sword_lunge_speed: float = 45.0
@export var sword_lunge_cursor_radius: float = 3.0
@export var sword_lunge_cone_deg: float = 75.0
## Metres each sword hit pushes a unit back (hit 1 to 5): a light unit (EnemyData.sword_nudge)
## on every hit, any unit with poise while its poise is broken. Bosses are never pushed.
@export var sword_knockback_hit1: float = 1.2
@export var sword_knockback_hit2: float = 1.2
@export var sword_knockback_hit3: float = 1.6
@export var sword_knockback_hit4: float = 1.4
@export var sword_knockback_hit5: float = 1.6
## After the last hit (the fifth), one timer from the end of the hit: no walking until move_lock, no swing
## until attack_lock. A dodge is free at once and lifts the move lock only.
@export var combo_hit3_move_lock: float = 0.1
@export var combo_hit3_attack_lock: float = 0.4
@export var input_buffer_time: float = 0.15

@export_group("Skill - Battle Cry")
@export var skill_cooldown: float = 12.0
@export var skill_animation_time: float = 0.5
## Seconds an active skill with no cast of its own (its effect starts at the cast) roots the
## commander. Only a dodge cuts it, and the skill's effect stays.
@export var skill_cast_time: float = 0.3
@export var battle_cry_radius: float = 6.0
@export var battle_cry_duration: float = 4.0
@export var battle_cry_damage_mult: float = 0.7
## Seconds Battle Cry roots the commander; after it the commander moves freely.
@export var battle_cry_cast_time: float = 0.2
## Seconds the red Battle Cry circle stays round the commander, taunting every regular unit
## that is inside it or walks in.
@export var battle_cry_zone_time: float = 2.0
## Seconds a unit caught by the circle stays on the commander before the 70/30 rule picks again.
@export var battle_cry_taunt_time: float = 10.0

@export_group("Deploy Point")
@export var deploy_point_search_radius: float = 4.0
@export var deploy_clear_radius: float = 0.8

@export_group("Heal Station")
@export var heal_interrupt_time: float = 3.0
@export var heal_range: float = 3.0
@export var heal_drain_rate: float = 20.0
@export var heal_rate_base: float = 10.0

@export_group("Status Effects")
@export var max_stun_duration: float = 1.5
@export var stun_immunity_duration: float = 3.0
## Share of move_speed lost while Slowed, and the longest a Slow can last.
@export var commander_slow_pct: float = 0.4
@export var commander_slow_max_duration: float = 3.0

@export_group("Commander Progression")
## XP needed for the first level, and how much more each next level needs.
@export var xp_base: int = 5
@export var xp_step: int = 4
@export var hp_growth_target_level: int = 1
@export var hp_growth_target: int = 0
@export var hp_growth_after_target: int = 0
@export var hp_growth_round_to: int = 1
@export var damage_growth_per_level: float = 0.0


## XP needed to go from level - 1 to level.
func get_xp_to_level(level: int) -> int:
	@warning_ignore("integer_division")
	var largest_step := (MAX_INT - xp_base) / maxi(1, xp_step)
	return xp_base + xp_step * mini(maxi(1, level) - 1, largest_step)


func get_level_hp_bonus(level: int) -> int:
	if level <= 0 or commander_max_hp <= 0 or hp_growth_target <= 0:
		return 0
	var target_level := maxi(1, hp_growth_target_level)
	var raw_hp := float(commander_max_hp) * pow(
		float(hp_growth_target) / commander_max_hp, float(mini(level, target_level)) / target_level)
	raw_hp += float(hp_growth_after_target) * maxi(0, level - target_level)
	var round_to := maxi(1, hp_growth_round_to)
	return roundi(raw_hp / round_to) * round_to - commander_max_hp
