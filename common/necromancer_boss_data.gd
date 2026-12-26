class_name NecromancerBossData
extends BossData

## Necromancer, the hidden boss after the last wave's victory: a ranged caster with two stages, no armor,
## no Enrage timer. Every number of its spells, its phantoms (the Centipede and Bulwark puppets), its
## summons, its fall between the stages and its brain lives here. Every move has a windup (cast time)
## and a cooldown. The armor, stomp and combo fields of BossData are not used.

@export_group("Pacing")
## After a move is over the boss waits a random time between these before the next one, wandering
## meanwhile: it circles the commander to one side at wander_speed_mult of its run speed, drifting
## toward a distance rolled after each move between wander_range_min and wander_range_max.
@export var action_gap_min: float = 1.0
@export var action_gap_max: float = 1.5
## The same gap in stage 2.
@export var action_gap_min_phase2: float = 0.6
@export var action_gap_max_phase2: float = 1.0
@export var wander_speed_mult: float = 0.5
@export var wander_range_min: float = 5.0
@export var wander_range_max: float = 10.0
## Share of the drift kept when it leads away from the commander, so the boss gives little ground.
@export var wander_back_share: float = 0.4

@export_group("Body")
## Size of the model, its bubble and the point its lasers leave from. The collision and hurt boxes in
## necromancer.tscn are measured at 1.5 and do not follow it.
@export var model_scale: float = 1.5
## The boss keeps the commander between these distances (metres).
@export var keep_range_min: float = 8.0
@export var keep_range_max: float = 12.0
## Most metres one step back or forward covers, and the game seconds before the next one.
@export var reposition_max_distance: float = 2.0
@export var reposition_cooldown: float = 30.0
## Most seconds one step lasts, when something holds the boss back.
@export var reposition_max_time: float = 4.0

@export_group("Chase")
## A commander farther than this is walked after, between casts too, until it is within
## chase_stop_range or chase_max_time is over.
@export var chase_range: float = 13.0
@export var chase_stop_range: float = 9.0
@export var chase_speed_mult: float = 1.6
@export var chase_max_time: float = 4.0
## Game seconds from the start of one chase to the next, so a far commander still meets a spell.
@export var chase_cooldown: float = 6.0

@export_group("Staff Laser")
@export var staff_laser_damage: int = 30
## Windup: seconds the aim line follows the commander before it locks.
@export var staff_laser_aim_time: float = 1.0
## Seconds between the lock and the shot; the beam's warning box shows for this long.
@export var staff_laser_lock_time: float = 0.35
## Full width of the beam (twice its radius); the warning box is as wide.
@export var staff_laser_width: float = 4.0
## The boss only fires it at a commander this close.
@export var staff_laser_trigger_range: float = 12.0
## The beam runs to the commander's spot and staff_laser_overshoot past it, never shorter than
## staff_laser_min_length nor longer than staff_laser_range (the trigger range plus the overshoot).
@export var staff_laser_overshoot: float = 5.0
@export var staff_laser_min_length: float = 10.0
@export var staff_laser_range: float = 17.0
## Seconds the beam takes to grow from the boss to its full length; its hit area grows with it.
@export var staff_laser_extend_time: float = 0.3
@export var staff_laser_cooldown: float = 4.0
## In stage 2 one cast fires this many beams one after another, staff_laser_phase2_gap seconds apart;
## each one aims at the commander on its own.
@export var staff_laser_phase2_beams: int = 3
@export var staff_laser_phase2_gap: float = 1.0

@export_group("Big Laser")
## Width of the big laser as a multiple of the staff laser's (2.5 x 4 m = 10 m).
@export var big_laser_width_mult: float = 2.5
## Damage to a commander standing in the big laser's path (the Fortress takes its share below).
@export var big_laser_commander_damage: int = 40
@export var big_laser_extend_time: float = 0.6
## Most metres the big laser runs: far enough to reach the Fortress from anywhere on the map.
@export var big_laser_range: float = 120.0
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
## Seconds the bubble lasts; it halves the damage of every hit, from any side and any source.
@export var shield_duration: float = 6.0
@export var shield_damage_reduction: float = 0.5
@export var shield_radius: float = 2.3
@export var shield_cooldown: float = 30.0
## Seconds of damage taken that the shield's score looks back on.
@export var shield_recent_window: float = 3.0

@export_group("Meteors")
## Windup: the portals open and the warning rings show for this long before the first rock flies.
@export var meteor_windup: float = 1.5
## Seconds between two rocks: they leave their portals one after another, not together.
@export var meteor_interval: float = 0.7
@export var meteor_count: int = 3
## Stage 2: more rocks, closer together.
@export var meteor_count_phase2: int = 6
@export var meteor_interval_phase2: float = 0.35
@export var meteor_radius: float = 2.5
@export var meteor_damage: int = 35
## Metres a second a rock flies from its portal to its ring.
@export var meteor_speed: float = 20.0
## Metres around the commander the second and later rings scatter over.
@export var meteor_scatter: float = 3.0
## The portals open at random inside meteor_portal_spread metres around a point meteor_portal_height
## over the boss's head (never in a row), at least meteor_portal_spacing apart when there is room.
@export var meteor_portal_height: float = 3.5
@export var meteor_portal_spread: float = 2.0
@export var meteor_portal_spacing: float = 1.2
@export var meteor_portal_radius: float = 0.9
## A rock comes out of its portal small and grows to full size over its first this many metres.
@export var meteor_grow_distance: float = 2.0
@export var meteor_cooldown: float = 10.0
## A commander hiding in the Fortress quarter longer than this brings the meteors down on the Fortress
## instead (each rock that lands hurts it by meteor_damage).
@export var meteor_town_delay: float = 10.0

@export_group("Star Rain")
## Windup before the big orb starts throwing stars; the cast then lasts star_channel_time.
@export var star_windup: float = 0.5
@export var star_channel_time: float = 3.0
## One star every star_interval seconds, at most star_count a cast.
@export var star_interval: float = 0.1
@export var star_count: int = 15
## A star flies at this share of the commander's run speed.
@export var star_speed_mult: float = 1.4
## Run speed used when the commander gives none.
@export var star_fallback_speed: float = 6.0
@export var star_turn_rate_deg: float = 260.0
## A star stops homing and flies straight only once it is inside this sphere around the commander and
## already heading at it (within star_straight_angle_deg); otherwise it keeps turning after it.
@export var star_straight_distance: float = 2.0
@export var star_straight_angle_deg: float = 30.0
@export var star_damage: int = 14
@export var star_hit_radius: float = 0.6
## Seconds a star lives; it fades out over its last star_fade_time.
@export var star_lifetime: float = 4.0
@export var star_fade_time: float = 0.4
## Height of the big orb above the boss.
@export var star_orb_height: float = 3.2
@export var star_cooldown: float = 16.0
## Stage 2: the cast and the number of stars both grow by this factor.
@export var star_phase2_duration_mult: float = 1.5

@export_group("Black Hole")
## The boss leaves through a black hole when the commander comes closer than this.
@export var teleport_trigger_range: float = 4.0
## Windup: the boss sinks into a hole for this long (the ground spawn clip backwards), then rises out
## of a hole at its new spot over teleport_rise_time. No warning ring.
@export var teleport_windup: float = 1.2
@export var teleport_rise_time: float = 0.8
## The boss comes out at least this far from where it left.
@export var teleport_min_distance: float = 6.0
## As it leaves, one thin shock wave (like the last stand's, smaller) rolls out from the old spot to
## teleport_blast_radius; its band hurts once, with no push.
@export var teleport_blast_radius: float = 5.5
## The wave always outruns the commander, even right after a dodge: at least teleport_wave_speed, and
## at least teleport_wave_outrun times its run speed with the dodge's speed boost.
@export var teleport_wave_speed: float = 9.0
@export var teleport_wave_outrun: float = 1.2
@export var teleport_wave_width: float = 0.5
@export var teleport_blast_damage: int = 30
@export var teleport_cooldown: float = 8.0
## Stage 2 cuts the cooldown by this factor (8 s x 0.5 = 4 s).
@export var teleport_cooldown_phase2_mult: float = 0.5

@export_group("Vortex")
## A close-range move like the black hole: only on a commander closer than this, and the brain
## prefers it to the black hole when both are ready.
@export var vortex_trigger_range: float = 4.0
@export var vortex_windup: float = 1.5
## The pull reaches a commander inside this radius around the boss; the ring shows it over the windup.
@export var vortex_radius: float = 10.0
## During the windup a commander inside the ring is drawn in at this share of its base run speed, so
## running straight out barely gets it anywhere.
@export var vortex_windup_pull_share: float = 0.9
## At the release the pull snaps it in at vortex_pull_speed (a dodge cannot escape it), stopping
## vortex_stop_distance from the boss.
@export var vortex_pull_speed: float = 30.0
@export var vortex_stop_distance: float = 2.0
## Stage 2 only: a commander still inside vortex_radius after the pull is caught: vortex_slam_delay
## later the boss calls the wide Bulwark phantom slam, whatever the slam's cooldown. In stage 1 the
## vortex only pulls.
@export var vortex_slam_delay: float = 0.25
@export var vortex_cooldown: float = 45.0

@export_group("Poison Cloud")
## Windup: a ring shows where the cloud gathers, on the commander's spot as the cast starts.
@export var cloud_windup: float = 1.0
## Seconds the cloud chases the commander, at this share of its base run speed.
@export var cloud_duration: float = 3.0
@export var cloud_speed_mult: float = 0.95
## Base run speed used when the commander gives none.
@export var cloud_fallback_speed: float = 6.0
## The cloud's height over the ground and its size.
@export var cloud_height: float = 8.0
@export var cloud_radius: float = 3.0
## The cloud drips poison every this many metres of its path (and once where it ends); each drip lands
## cloud_drip_time later and widens the poison trail by a disc of cloud_pool_radius. The warning ring
## under the cloud has that radius too.
@export var cloud_pool_spacing: float = 0.8
@export var cloud_drip_time: float = 0.5
@export var cloud_pool_radius: float = 3.0
## The trail hurts like a burn: one tick every cloud_tick_interval to a commander inside it, however
## many discs overlap there, and each tick slows it (the game's poison slow). It lasts
## cloud_trail_lifetime after its last drip.
@export var cloud_tick_damage: int = 4
@export var cloud_tick_interval: float = 0.7
@export var cloud_trail_lifetime: float = 4.0
@export var cloud_cooldown: float = 20.0
## Stage 2: a faster cloud, same size.
@export var cloud_speed_mult_phase2: float = 1.15

@export_group("Summons")
## Windup: the summon rings show for this long before the units come out.
@export var summon_windup: float = 1.2
@export var summon_max_per_cast: int = 4
@export var summon_alive_cap: int = 8
@export var summon_cooldown: float = 60.0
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
@export var slam_cooldown: float = 20.0
## Combo: windup before the first phantoms (the boss's summon clip stretched over it), then the
## phantoms come in a 2-2-1 beat at the commander's sides: a pair (its second one combo_pair_inner_delay
## after the first), combo_pair_delay later another pair, and combo_heavy_delay after that the last
## one. Each strikes combo_hit_lead after it
## appears, its claw box shown as a warning until then.
@export var combo_windup: float = 2.0
@export var combo_pair_delay: float = 1.0
@export var combo_pair_inner_delay: float = 0.2
@export var combo_heavy_delay: float = 1.0
@export var combo_hit_lead: float = 0.3
## The first pair plays its clip, and so strikes, at this share of the other phantoms' speed.
@export var combo_first_pair_speed: float = 0.4
## The last, heavy phantom swings slower: its strike lands this many seconds later than the others'.
@export var combo_heavy_extra_lead: float = 0.3
@export var combo_light_damage: int = 10
@export var combo_heavy_damage: int = 40
## Clip seconds the claw box hurts in light_attack_1, _2 and _3 (window around the downstroke).
@export var combo_hit_window_la1: Vector2 = Vector2(0.35, 0.6)
@export var combo_hit_window_la2: Vector2 = Vector2(0.35, 0.6)
@export var combo_hit_window_la3: Vector2 = Vector2(0.5, 0.85)
## Clip second the mace hits the ground in the Bulwark's slam clip at speed 1.
@export var phantom_slam_impact_time: float = 1.0
## Slam: small and quick in stage 1, wide and slow in stage 2 (and after a stage 2 vortex); it pushes
## the commander out by its radius.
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
## The boss collapses under the shield and lies there for last_stand_duration, then gets up over
## last_stand_rise_time; the first wave goes out as it starts to rise.
@export var last_stand_duration: float = 5.0
@export var last_stand_rise_time: float = 1.0
## When the shield ends, shock waves roll out from the boss one after another, all at the same speed,
## each growing to this radius. No warning ring: the waves themselves are the only sign.
@export var last_stand_blast_radius: float = 15.0
@export var last_stand_wave_count: int = 3
@export var last_stand_wave_interval: float = 0.8
@export var last_stand_wave_speed: float = 10.0
## Only the wave's band hurts, as it passes over the commander: once per wave.
@export var last_stand_wave_width: float = 1.5
## Metres each wave pushes the commander away from the boss.
@export var last_stand_wave_knockback: float = 2.0
@export var last_stand_blast_damage: int = 90

@export_group("Stage Change")
## Stage 1 ends: the boss sinks into a black hole, stays gone a moment, then drops out of a portal high
## above where it fell, casting all the way down: quickly to half the height, then slowly on to
## revive_hover_low_share of it while the column rain falls, and the rest of the way once
## revive_land_share of the columns have started. revive_beam_windup after it appears a wide laser
## pillar bursts up from the ground under it; revive_column_delay after the pillar the rain of laser
## columns falls over a ring around it. It takes no damage until it lands.
@export var revive_fall_time: float = 1.2
@export var revive_hidden_time: float = 0.5
## Seconds to drop from the portal to half its height.
@export var revive_descent_time: float = 1.5
## Share of the height the boss is still at when the last stretch down starts.
@export var revive_hover_low_share: float = 0.25
@export var revive_descent_height: float = 8.0
@export var revive_portal_radius: float = 2.2
## The portal's pillar: windup from the moment the boss appears (its warning ring shows), its radius,
## how fast it reaches the ground and its damage.
@export var revive_beam_windup: float = 2.0
@export var revive_beam_radius: float = 10.0
@export var revive_beam_extend_time: float = 0.25
## Seconds the pillar stays lit after it reached full height; it hurts only once, as it gets there.
@export var revive_beam_hold_time: float = 1.5
@export var revive_beam_height: float = 14.0
@export var revive_beam_damage: int = 30
## Seconds from the pillar touching the ground to the first column; the rain's ring is not drawn,
## only each column's own warning.
@export var revive_column_delay: float = 0.8
## Each column falls at random inside this radius around the commander as it drops (the rain follows
## it); no column drops while the commander is inside the Fortress quarter.
@export var revive_strike_radius: float = 12.0
@export var revive_column_count: int = 36
## Besides the random ones, a column falls right where the commander stands every this many seconds of
## the rain, starting with the first column.
@export var revive_aimed_column_every: float = 1.5
## Share of the columns started before the boss sinks the rest of the way, and how long that takes.
@export var revive_land_share: float = 0.7
@export var revive_land_time: float = 1.0
## Seconds between two columns; each takes revive_column_fall_time to reach the ground, so two or three
## are in the air at once.
@export var revive_column_interval: float = 0.25
@export var revive_column_fall_time: float = 0.7
## Each column hurts inside this radius where it lands; the splashes may overlap.
@export var revive_column_splash_radius: float = 3.0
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
@export var weight_poison_cloud: float = 1.0
@export var weight_phantom_slam: float = 1.2
@export var weight_teleport: float = 10.0
@export var weight_vortex: float = 12.0
@export var weight_reposition: float = 2.0
@export var weight_far_chase: float = 3.0
