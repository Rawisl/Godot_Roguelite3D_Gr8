class_name NecromancerBossData
extends BossData

## Necromancer, the hidden boss after the wave 30 victory: a ranged caster with two stages, no armor,
## no Enrage timer. Every number of its spells, its phantoms (the Centipede and Bulwark puppets), its
## summons, its fall between the stages and its brain lives here. Every move has a windup (cast time)
## and a cooldown. The armor, stomp and combo fields of BossData are not used.

@export_group("Body")
## One number that sizes the model, its collision and its hurt boxes (measured at 1).
@export var model_scale: float = 1.5
## The boss keeps the commander between these distances (metres).
@export var keep_range_min: float = 8.0
@export var keep_range_max: float = 12.0
## Most metres one step back or forward covers, and the game seconds before the next one.
@export var reposition_max_distance: float = 6.0
@export var reposition_cooldown: float = 20.0

@export_group("Staff Laser")
@export var staff_laser_damage: int = 30
## Windup: seconds the aim line follows the commander before it locks.
@export var staff_laser_aim_time: float = 1.0
## Seconds between the lock and the shot; the beam's warning box shows for this long.
@export var staff_laser_lock_time: float = 0.35
@export var staff_laser_width: float = 0.8
@export var staff_laser_range: float = 30.0
@export var staff_laser_cooldown: float = 4.0

@export_group("Big Laser")
@export var big_laser_width_mult: float = 5.0
## Game seconds after the boss appears before the big laser can fire at all.
@export var big_laser_unlock_time: float = 60.0
## Seconds in a row without hurting the commander before the big laser may fire.
@export var big_laser_no_hit_time: float = 10.0
@export var big_laser_cooldown: float = 60.0
## Share of the Fortress's max HP one big laser takes, as true damage.
@export var big_laser_fortress_share: float = 0.25
## Windup of the big laser.
@export var big_laser_charge_time: float = 2.0

@export_group("Shield")
## Windup before the bubble closes.
@export var shield_windup: float = 0.4
## Seconds the bubble lasts; no damage gets through it from any side.
@export var shield_duration: float = 2.0
@export var shield_radius: float = 2.0
@export var shield_cooldown: float = 30.0

@export_group("Meteors")
## Windup: the portals open and the warning rings show for this long before the rocks fly.
@export var meteor_windup: float = 1.2
@export var meteor_count: int = 3
@export var meteor_radius: float = 2.5
@export var meteor_damage: int = 35
## Metres a second a rock flies from its portal to its ring.
@export var meteor_speed: float = 20.0
## Metres around the commander the second and later rings scatter over.
@export var meteor_scatter: float = 3.0
## Height of the portals and metres between them, side by side in front of the boss.
@export var meteor_portal_height: float = 3.5
@export var meteor_portal_spacing: float = 2.5
@export var meteor_portal_radius: float = 0.9
@export var meteor_cooldown: float = 10.0

@export_group("Star Rain")
## Windup before the big orb starts throwing stars; the cast then lasts star_channel_time.
@export var star_windup: float = 0.5
@export var star_channel_time: float = 3.0
## One star every star_interval seconds, at most star_count a cast.
@export var star_interval: float = 0.1
@export var star_count: int = 15
## A star flies at this share of the commander's run speed.
@export var star_speed_mult: float = 1.1
## Run speed used when the commander gives none.
@export var star_fallback_speed: float = 6.0
@export var star_turn_rate_deg: float = 140.0
## Inside this distance to the commander a star stops homing and flies straight.
@export var star_straight_distance: float = 5.0
@export var star_damage: int = 14
@export var star_hit_radius: float = 0.6
## Seconds a star lives; it fades out over its last star_fade_time.
@export var star_lifetime: float = 4.0
@export var star_fade_time: float = 0.4
## Height of the big orb above the boss.
@export var star_orb_height: float = 3.2
@export var star_cooldown: float = 16.0

@export_group("Black Hole")
## The boss leaves through a black hole when the commander comes closer than this.
@export var teleport_trigger_range: float = 4.0
## Windup: the hole opens and the blast's warning ring shows for this long.
@export var teleport_windup: float = 1.2
## The boss comes out at least this far from where it left.
@export var teleport_min_distance: float = 6.0
## The blast pushes the commander this far: knockback equal to its radius.
@export var teleport_blast_radius: float = 3.5
@export var teleport_blast_damage: int = 30
@export var teleport_cooldown: float = 8.0

@export_group("Vortex")
@export var vortex_windup: float = 0.8
@export var vortex_pull_speed: float = 7.0
@export var vortex_duration: float = 1.5
@export var vortex_cooldown: float = 12.0

@export_group("Summons")
## Windup: the summon rings show for this long before the units come out.
@export var summon_windup: float = 1.2
@export var summon_max_per_cast: int = 4
@export var summon_alive_cap: int = 8
@export var summon_cooldown: float = 30.0
## Summons come out on a ring between these distances around the boss.
@export var summon_ring_min: float = 3.0
@export var summon_ring_max: float = 5.0
@export var summon_tier_c: Array[StringName] = [&"grunt", &"archer", &"suicide_squad"]
@export var summon_tier_b: Array[StringName] = [&"undead", &"captain", &"assassin", &"rider", &"sniper"]
@export var summon_tier_a: Array[StringName] = [&"brute", &"knight"]
## Tier odds of one summon: x = C, y = B, z = A.
@export var phase1_tier_weights: Vector3 = Vector3(0.8, 0.2, 0.0)
@export var phase2_tier_weights: Vector3 = Vector3(0.0, 0.5, 0.5)

@export_group("Phantoms")
## Phantoms are this much bigger than the bosses they copy.
@export var phantom_scale_mult: float = 1.3
## Least game seconds between two phantom moves, shorter in stage 2; each move also has its own cooldown.
@export var phantom_cooldown_phase1: float = 4.0
@export var phantom_cooldown_phase2: float = 2.5
@export var phantom_fade_time: float = 0.15
@export var combo_cooldown: float = 20.0
@export var spit_cooldown: float = 20.0
@export var slam_cooldown: float = 20.0
## Combo: windup before the first phantom, then one phantom every combo_interval at the commander's
## side, and the last one combo_heavy_delay after the fourth. Each strikes combo_hit_lead after it
## appears, its claw box shown as a warning until then.
@export var combo_windup: float = 1.0
@export var combo_interval: float = 0.1
@export var combo_heavy_delay: float = 0.4
@export var combo_hit_lead: float = 0.3
@export var combo_light_damage: int = 10
@export var combo_heavy_damage: int = 40
## Clip seconds the claw box hurts in light_attack_1, _2 and _3 (window around the downstroke).
@export var combo_hit_window_la1: Vector2 = Vector2(0.35, 0.6)
@export var combo_hit_window_la2: Vector2 = Vector2(0.35, 0.6)
@export var combo_hit_window_la3: Vector2 = Vector2(0.5, 0.85)
## Spit: windup with the cone shown, then the stream hurts once and leaves a pool.
@export var phantom_spit_windup: float = 1.0
@export var phantom_spit_damage: int = 22
## Clip seconds the stream runs in the spit clip at speed 1, its reach and its full angle.
@export var phantom_spit_window: Vector2 = Vector2(0.6, 1.4)
@export var phantom_spit_range: float = 7.0
@export var phantom_spit_arc_deg: float = 50.0
## Clip second the mace hits the ground in the Bulwark's slam clip at speed 1.
@export var phantom_slam_impact_time: float = 1.0
## Slam: small and quick on a commander inside keep_range_min, wide and slow farther; it pushes the
## commander out by its radius.
@export var slam_small_radius: float = 4.0
@export var slam_small_windup: float = 0.7
@export var slam_small_damage: int = 30
@export var slam_large_radius: float = 8.0
@export var slam_large_windup: float = 1.6
@export var slam_large_damage: int = 45

@export_group("Last Stand")
## In stage 2 the boss raises its last shield once, the first time its HP falls to this share.
@export var last_stand_hp_share: float = 0.5
@export var last_stand_damage_reduction: float = 0.9
@export var last_stand_duration: float = 5.0
@export var last_stand_blast_radius: float = 15.0
## Damage share of each ring of the blast, from the centre out; the rings split the radius evenly.
@export var last_stand_ring_shares: PackedFloat32Array = PackedFloat32Array([1.0, 0.7, 0.3])
@export var last_stand_blast_damage: int = 90

@export_group("Stage Change")
## Stage 1 ends: the boss sinks into a black hole, stays gone, then drifts down at the map centre,
## raises its staff and calls a rain of laser columns over a ring around it. It takes no damage until
## it lands.
@export var revive_fall_time: float = 1.2
@export var revive_hidden_time: float = 2.0
@export var revive_descent_time: float = 2.5
@export var revive_descent_height: float = 8.0
## Windup of the column rain: the boss holds its staff up, the ring shows as a warning.
@export var revive_strike_windup: float = 1.5
@export var revive_strike_radius: float = 10.0
@export var revive_column_count: int = 16
## Seconds between two columns; each takes revive_column_fall_time to reach the ground, so two or three
## are in the air at once.
@export var revive_column_interval: float = 0.3
@export var revive_column_fall_time: float = 0.7
## Each column hurts inside this radius where it lands; the splashes may overlap.
@export var revive_column_splash_radius: float = 2.0
## Columns in the air at the same time stand at least this far apart.
@export var revive_column_spacing: float = 4.0
@export var revive_column_damage: int = 10
## A commander hurt by a column is not hurt by another one for this long.
@export var revive_column_hit_gap: float = 0.6

@export_group("Necromancer Brain")
@export var weight_staff_laser: float = 1.0
@export var weight_big_laser: float = 100.0
@export var weight_shield: float = 1.4
@export var weight_meteor: float = 0.9
@export var weight_star_rain: float = 0.9
@export var weight_summon: float = 1.1
@export var weight_phantom_combo: float = 1.2
@export var weight_phantom_spit: float = 1.0
@export var weight_phantom_slam: float = 1.2
@export var weight_teleport: float = 10.0
@export var weight_vortex: float = 1.6
@export var weight_reposition: float = 2.0
