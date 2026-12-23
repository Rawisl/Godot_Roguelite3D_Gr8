class_name BossData
extends EnemyData
# TODO(Ender-Via): when the boss-wave playtest numbers are in, check the triple stomp and combo damage multipliers here against the lowered stomp_damage in bulwark_boss.tres and change them only if a full chain still feels too strong or too weak.

## Boss archetype definition with multi-phase mechanics 

@export_group("Phases & Health")
@export var armor_hp: int = 1200
@export var core_hp: int = 900
@export var transition_duration: float = 2.5

@export_group("Phase 2 Multipliers")
@export var phase2_speed_mult: float = 1.2
@export var phase2_attack_rate_mult: float = 1.3

@export_group("Resistances")
## Damage types the boss resists. Every other type, and tower hits (no type), go in at full damage.
@export var resisted_types: Array[Enums.DamageType] = []
## Share of a resisted type's damage the armour takes off while it is up.
@export var armor_resist_reduction: float = 0.7
## Share of a resisted type's damage taken off once the armour is gone (transition and exposed).
@export var resist_reduction: float = 0.2

## Most hurt boxes a boss builds; parts past this are ignored.
const MAX_HURT_PARTS := 3
## Where every boss's data lives, one file each.
const BOSS_DIR := "res://data/bosses/"

## Boss id -> BossData, read from BOSS_DIR on the first find().
static var _by_id: Dictionary = {}

@export_group("Hurt Box")
## Boxes that take hits (the sword, towers, shots, skills), in the boss's own space at the rest
## pose; the centipede gives them at model_scale 1. Empty keeps the shape the scene has. A boss
## with a wide or long body covers it with a few boxes that follow its bones, so the reach is
## measured to its surface.
@export var hurt_parts: Array[HurtPart] = []

@export_group("Elite Column")
## Radius and height of the purple column of a boss in a mode where everything is elite, in the boss's
## own space; the centipede gives them at model_scale 1.
@export var elite_aura_size: Vector2 = Vector2(1.7, 3.4)

@export_group("Navigation")
## Navigation layers of the navmesh baked for the large agent (agent_radius). 0 keeps the
## regular navmesh.
@export_flags_3d_navigation var nav_layers: int = 2

@export_group("Timer & Rewards")
@export var boss_timer: float = 90.0
@export var boss_gold: int = 100
@export var boss_prestige: int = 15


func _init() -> void:
	xp_value = 30
	move_speed = 1.6
	agent_radius = 1.6
	attack_range = 3.0
	attack_interval = 3.0
	knockback_immune = true
	base_hp = armor_hp + core_hp
	anim_walk = &"move/Walking_A"

## Bulwark's second style: the shield. While its armour holds and it is not swinging, hits of the
## commander from the front are cut down; enough of them and it answers with a shield bash.
@export_group("Shield Style")
@export var block_front_arc_deg: float = 130.0
@export var block_damage_mult: float = 0.3
## Blocked hits, no more than block_memory seconds apart, that provoke the bash.
@export var bash_after_blocks: int = 3
@export var block_memory: float = 3.0
@export var bash_damage: int = 10
@export var bash_range: float = 3.2
@export var bash_arc_deg: float = 120.0
@export var bash_knockback: float = 5.0
## Seconds from the warning to the hit, and the length of the whole move.
@export var bash_windup: float = 0.6
@export var bash_duration: float = 1.2
@export var bash_cooldown: float = 5.0
## Shield rush: a dash behind the shield at a commander standing between these two distances.
@export var rush_min_distance: float = 3.6
@export var rush_max_distance: float = 8.0
## The dash runs this far past the commander.
@export var rush_overshoot: float = 1.0
@export var rush_windup: float = 0.7
@export var rush_speed: float = 14.0
@export var rush_width: float = 2.4
@export var rush_damage: int = 14
@export var rush_knockback: float = 7.0
## Seconds it stands still where the rush ends.
@export var rush_recovery: float = 0.6
@export var rush_cooldown: float = 8.0
## Absorb: it stands still behind the raised shield. Towers do nothing to it, and every point of
## damage from the commander heals it by one instead.
@export var absorb_windup: float = 0.5
@export var absorb_duration: float = 5.0
@export var absorb_cooldown: float = 16.0
## It absorbs once its health is below this share, with the commander this close.
@export var absorb_hp_threshold: float = 0.9
@export var absorb_distance: float = 6.0
## Recovery after a move once the shield is gone, as a share of the usual one.
@export var shield_broken_recovery_mult: float = 0.65

## Bulwark's third style: the great axe. It charges a commander that keeps its distance and ends
## in two slashes; the armour break makes it throw the axe and fight with its hands.
@export_group("Axe Style")
@export var charge_min_distance: float = 4.5
@export var charge_max_distance: float = 9.0
## The dash is aimed this short of the commander, so the two slashes find it in front.
@export var charge_stop_short: float = 1.6
@export var charge_windup: float = 0.9
@export var charge_speed: float = 13.0
@export var charge_width: float = 2.6
@export var charge_damage: int = 18
@export var charge_knockback: float = 5.0
@export var charge_slash_damage: int = 10
@export var charge_cooldown: float = 9.0
## Turn, in degrees, the charge may still make toward the commander before its slashes.
@export var charge_aim_deg: float = 70.0
## Whirl: it spins with the axe held out, walking after the commander, and nothing hurts it meanwhile.
@export var spin_windup: float = 0.7
@export var spin_duration: float = 2.5
@export var spin_radius: float = 3.4
@export var spin_damage: int = 9
@export var spin_knockback: float = 2.0
## Seconds between two hits of the whirl; each is drawn on the ground before it lands.
@export var spin_hit_interval: float = 0.42
@export var spin_move_speed: float = 2.0
@export var spin_turns_per_second: float = 1.8
@export var spin_recovery: float = 0.7
@export var spin_cooldown: float = 11.0
## Front attacks it makes before it may whirl again.
@export var spin_after_melee: int = 2
## Axe throw: the axe flies along a marked strip at the commander and comes back to the hand.
@export var axe_throw_min_distance: float = 4.5
@export var axe_throw_max_distance: float = 11.0
## The axe flies this far past the commander before it turns back.
@export var axe_throw_overshoot: float = 2.0
@export var axe_throw_windup: float = 0.8
@export var axe_throw_speed: float = 15.0
@export var axe_throw_width: float = 1.6
@export var axe_throw_damage: int = 16
@export var axe_throw_knockback: float = 3.0
@export var axe_throw_cooldown: float = 7.0
## Height difference, in metres, up to which the boss goes for the commander with a stomp or a
## charge: not one up on the Fortress wall.
@export var special_height_reach: float = 1.5

@export_group("Stomp Attack")
@export var stomp_damage: int = 45
@export var stomp_radius: float = 3.0
@export var stomp_knockback: float = 3.0
@export var stomp_stun_duration: float = 0.0
@export var stomp_windup: float = 1.0
@export var stomp_screen_shake: float = 0.6
## Every stomp lands where the mace hits the ground: this many boss heights in front of the boss.
@export var stomp_forward_offset_heights: float = 1.25
## Used when the model height cannot be measured (no meshes, e.g. stripped test scenes).
@export var fallback_model_height: float = 3.17

@export_group("Commander AI")
## The commander counts as "in front" inside this cone (full angle) around the boss's facing.
@export var ai_front_arc_deg: float = 120.0
## Top turning speed between moves. Low values make flanking the boss pay off.
@export var ai_turn_rate_deg: float = 90.0
## Inside the Hazard Trial room there is nothing else to attack, so the boss turns this much faster
## to keep a commander circling behind it from fighting for free.
@export var hazard_turn_rate_mult: float = 2.0
## Commander at the flank or behind: triple stomp, then this many game seconds before the next one.
@export var triple_stomp_cooldown: float = 8.0
## Commander in front but out of the slash's reach, inside the ring the stomp would land on: the
## boss stomps it, then waits this many game seconds before it stomps the commander again.
@export var commander_stomp_cooldown: float = 6.0
## Hit by the commander while heading for a structure: chance per hit that the boss answers with a
## stomp around its own feet and then carries on, without turning. Shares commander_stomp_cooldown.
@export var retaliate_stomp_chance: float = 0.3
## Radius of that stomp, measured from the boss, so a commander at its back is inside.
@export var retaliate_stomp_radius: float = 4.5
## Below this share of total HP (armor + core) the combo competes with the normal attack.
@export var combo_hp_threshold: float = 0.5
## The boss minds the commander within the base aggro_range, or up to this far once the commander
## has hit it in the last aggro_duration seconds.
@export var commander_leash: float = 8.0
## Pause after the normal attack before the next move is chosen.
@export var attack_recovery: float = 0.6
## Longer pause after the triple stomp and the combo: the opening to hit back.
@export var heavy_attack_recovery: float = 1.75
## The boss shows up every few waves; appearance 1 is its first wave. Moves unlock by appearance:
## below triple_stomp_unlock_appearance a commander at the flank or behind gets the single stomp.
@export var triple_stomp_unlock_appearance: int = 2
## Below combo_unlock_appearance the front attack is always the normal attack.
@export var combo_unlock_appearance: int = 3
## Inside the Hazard Trial room the boss fights with the moveset of this many appearances earlier.
@export var hazard_appearance_offset: int = 1

@export_group("Utility AI")
## At each decision point every action gets a score (weight x its considerations) and the highest
## one wins. Actions within tie_margin of the best are rolled in proportion to their scores.
@export var ai_think_interval: float = 0.3
@export var tie_margin: float = 0.1
## The action family the boss is already doing (fighting the commander or pushing on) scores this
## much more, so two close scores do not flip back and forth.
@export var stickiness: float = 1.15
@export var weight_normal: float = 1.0
## Same as weight_normal makes it a 50/50 below combo_hp_threshold.
@export var weight_combo: float = 1.0
@export var weight_commander_stomp: float = 0.9
@export var weight_triple_stomp: float = 1.1
@export var weight_chase: float = 0.5
@export var weight_face: float = 0.5
## Bulwark: a commander close by but not in front (flank, back, circling it) gets a stomp around
## its feet (retaliate_stomp_radius). Shares commander_stomp_cooldown.
@export var weight_around_stomp: float = 1.0
## Bulwark: after triple_after_melee front attacks in a row, a ready triple stomp goes off even at a
## commander in front, with this weight.
@export var weight_triple_front: float = 1.4
@export var triple_after_melee: int = 3
## Bulwark: score multiplier of a front attack already used twice in a row.
@export var repeat_penalty: float = 0.4
## Leave the commander and push on to the next structure. Its score starts at push_base and climbs
## to the full weight while the commander keeps out of the boss's reach (behind it or kiting).
@export var weight_push: float = 1.5
@export var push_base: float = 0.2
## Seconds out of reach before pushing on starts to score higher, and how long it takes to peak.
@export var push_after: float = 2.5
@export var push_ramp: float = 1.5
## The out-of-reach count resets only after the commander stands in reach this long without a
## break (or the boss lands a hit), so circling past the boss's front does not reset it.
@export var reach_reset_time: float = 1.0
## Once the boss pushes on it ignores the commander for at least this long.
@export var push_commit_time: float = 4.0

@export_group("Normal Attack")
## One-handed slash; it uses the slash hitbox and timing of the combo below.
@export var normal_attack_damage: int = 18

@export_group("Hit Volumes")
## Height of the slash sector and the stab box (the area the ground telegraph draws); both stand on
## the ground. The damage comes from asking the physics space who the drawn area touches.
@export var swing_hit_height: float = 4.0
## Height of the stomp cylinders (the stomp, the combo slam and the triple stomp); the radius
## stays stomp_radius times the move's multiplier. The cylinder stands on the ground.
@export var stomp_hit_height: float = 4.0

@export_group("Combo Slam Attack")
@export var combo_slash_damage: int = 15
## Slash area: a sector in front of the boss, drawn by the ground telegraph and hit exactly there.
@export var combo_slash_range: float = 3.2
@export var combo_slash_arc_deg: float = 120.0
@export var combo_slash_duration: float = 1.57
@export var combo_slash_hit_time: float = 0.55
## Clip seconds in which the weapon hitbox can hurt during the slash (holds the hit time). The
## ground telegraph runs until the window opens.
@export var combo_slash_hit_window: Vector2 = Vector2(0.5, 0.65)
## Side the slash starts on: 1 sweeps from the boss's left (+X) to its right, -1 the other way.
## Over the window the hurting area grows from that side across the whole arc, like the mace.
@export var combo_slash_sweep_sign: float = 1.0
@export var combo_stab_damage: int = 20
## Stab area: a narrow box from the boss straight ahead, drawn by the ground telegraph and hit exactly there.
@export var combo_stab_range: float = 3.8
@export var combo_stab_width: float = 1.2
@export var combo_stab_duration: float = 1.40
@export var combo_stab_hit_time: float = 0.75
## Clip seconds in which the weapon hitbox can hurt during the stab (holds the hit time).
@export var combo_stab_hit_window: Vector2 = Vector2(0.7, 0.95)
## The finisher is a stomp (BLAST) with its own timing, radius and share of stomp_damage.
@export var combo_slam_damage_mult: float = 0.75
@export var combo_slam_windup: float = 1.0
@export var combo_slam_duration: float = 2.83
@export var combo_slam_radius_mult: float = 1.0
@export var combo_slam_screen_shake: float = 0.7

@export_group("Triple Stomp Attack")
## Share of the slam clip each stomp plays before the next one restarts it (1.0 = whole clip).
@export var triple_stomp_clip_cut: float = 0.75
## Clip second at which the weapon meets the ground; the hit and the telegraph follow it.
@export var triple_stomp_hit_time: float = 0.97
@export var triple_stomp_anim_speed: float = 1.0
## One entry per stomp: radius as a multiple of stomp_radius, and the screen shake.
@export var triple_stomp_radius_mults: PackedFloat32Array = PackedFloat32Array([1.0, 1.5, 2.2])
@export var triple_stomp_screen_shakes: PackedFloat32Array = PackedFloat32Array([0.5, 0.8, 1.2])
## Share of stomp_damage each stomp deals, so the whole chain never kills a full-health commander.
@export var triple_stomp_damage_mults: PackedFloat32Array = PackedFloat32Array([0.5, 0.5, 0.75])

var stomp_cadence_phase1: float:
	get: return attack_interval

var stomp_cadence_phase2: float:
	get: return attack_interval / maxf(0.1, phase2_attack_rate_mult)



## Damage multiplier for a hit of this type: 1 - armor_resist_reduction on the armour for a resisted
## type, 1 - resist_reduction after it, 1 for every other type. Never 0: no boss is immune.
## The data of the boss with this id, or null when no boss has it: the one list of bosses, so a
## new boss needs only its file in BOSS_DIR. Read once, then kept.
static func find(boss_id: StringName) -> BossData:
	if _by_id.is_empty():
		for file in ResourceLoader.list_directory(BOSS_DIR):
			if not file.ends_with(".tres"):
				continue
			var boss := load(BOSS_DIR + file) as BossData
			if boss != null:
				_by_id[boss.id] = boss
	return _by_id.get(boss_id) as BossData


## True when the id is a boss's (also an enemy type id: a boss spawns under its own id).
static func is_boss_id(boss_id: StringName) -> bool:
	return find(boss_id) != null


func get_resist(dmg_type: Enums.DamageType, phase: Enums.BossPhase) -> float:
	if not resists(dmg_type):
		return 1.0
	var reduction := armor_resist_reduction if phase == Enums.BossPhase.ARMORED else resist_reduction
	return clampf(1.0 - reduction, 0.0, 1.0)

func resists(dmg_type: Enums.DamageType) -> bool:
	return resisted_types.has(dmg_type)

func get_scaled_hp(hp_mult: float) -> int:
	return get_scaled_armor_hp(hp_mult) + get_scaled_core_hp(hp_mult)

func get_scaled_armor_hp(hp_mult: float) -> int:
	return maxi(1, int(round(float(armor_hp) * hp_mult)))

func get_scaled_core_hp(hp_mult: float) -> int:
	return maxi(1, int(round(float(core_hp) * hp_mult)))

func get_scaled_boss_gold(wave: int) -> int:
	var mult: float = 1.0 + 0.04 * float(maxi(1, wave) - 1)
	return int(round(float(boss_gold) * mult))
