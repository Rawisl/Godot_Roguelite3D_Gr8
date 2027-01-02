extends Node

## Global game configuration constants and parameters

@export_group("Run and Wave")
@export var starting_gold: int = 250
## Most gold the wallet holds; gold above it is lost. The HUD has room for its five digits.
@export var gold_max: int = 99999
@export var victory_wave: int = 18
## Free tower placements in the opening PREP, before the "Thêm trụ" meta item, and the cap with it.
@export var tower_placements_base: int = 2
@export var tower_placements_max: int = 4
## Real seconds (paused time not counted) a tutorial build step waits before showing its hint again.
@export var tutorial_remind_seconds: float = 30.0
@export var max_alive: int = 70
@export var wave_max_enemy_types: int = 5
@export var summary_auto_advance: float = 10.0
## Bosses before the victory wave (BossSchedule): how many a run meets, the waves they may come on and the fewest
## waves from one to the next. The run's seed draws the waves and the bosses.
@export var mid_boss_min: int = 2
@export var mid_boss_max: int = 4
@export var mid_boss_first_wave: int = 3
@export var mid_boss_last_wave: int = 15
@export var boss_min_gap: int = 3
## Waves from one boss to the next in endless, counted from the victory wave.
@export var boss_wave_interval: int = 5
## Most units a wave sends, the background stream counted; what a unit splits into or calls in is not.
@export var wave_max_units: int = 35
## Most units a boss wave sends beside its boss, out of the units of a normal wave at its place.
@export var boss_escort_count: int = 29
## They come in groups of boss_group_size, boss_group_interval game seconds apart, with at most
## boss_escort_max_alive of them on the map: a group waits until all of it fits, so with one group's worth it comes
## once the one before is dead.
@export var boss_escort_max_alive: int = 3
@export var boss_group_size: int = 3
@export var boss_group_interval: float = 8.0
## Most of them of each type that walks past the commander (EnemyData.ignores_hero): with everyone busy at the boss,
## one Assassin takes a tenth of the Fortress and more. They come one a group from this group on (0 = the one with
## the boss), so they reach the Fortress when the fight drags on.
@export var boss_escort_ignore_max: int = 1
@export var boss_ignore_from_group: int = 3
## Wave cycle: the normal waves from one boss to the next are the flags of one cycle. A flag starts
## cycle_flag_seconds after the one before, or early once cycle_call_left of its units are left; the boss wave
## starts cycle_boss_seconds after the last flag whatever is left on the map.
@export var wave_cycle_enabled: bool = true
@export var cycle_flag_seconds: float = 65.0
@export var cycle_boss_seconds: float = 105.0
## Units of the running flag still alive that call the next one: one group, so the last units of a wave fight on
## beside the first of the next instead of walking alone. Never more than half the flag. A mode can set its own
## (GameModeData.cycle_call_left).
@export var cycle_call_left: int = 5
## Warning before a flag that comes early, and before the boss once the last flag is cleared. As long as the first
## units need to reach the fight while the last ones die.
@export var cycle_early_warning: float = 6.0
@export var cycle_boss_warning: float = 5.0
## Longest wait the clock gives one flag (or the boss). Without it the seconds an early clear saves
## pile onto the next flag and the countdown keeps growing.
@export var cycle_max_flag_wait: float = 120.0
## Bonus for clearing the last flag early, per game second left before the boss time. Gold grows
## with the cycle number; no XP, so an early clear does not snowball stats.
@export var cycle_bonus_gold_per_sec: float = 1.0
@export var cycle_bonus_gold_cap: int = 200
@export var cycle_bonus_mithril_per_min: float = 1.0
@export var cycle_bonus_mithril_cap: int = 3
## Background stream between the flags: one unit of the running flag every interval while fewer
## than max_alive units are on the map, until spawn_stop seconds before the boss or until the flag is
## called early (cycle_call_left). These units do not count toward that. Only a cycle_trickle_chance
## share of the flags has a stream (drawn from the run seed); the others come out in groups only. 0: no flag has
## one, so no unit ever walks in alone.
@export var cycle_trickle_chance: float = 0.0
@export var cycle_trickle_interval: float = 5.0
@export var cycle_trickle_max_alive: int = 20
@export var cycle_spawn_stop: float = 30.0
## HP factor of a boss on top of the wave hp_mult, by the wave it comes on (wave 1 = index 0), whichever boss it is.
## A boss past the end of the list (endless) uses the last one. tools/balance/model.py works the values out so the
## average player puts each boss down in the target time; copy its report here.
@export var boss_hp_scale: Array[float] = [0.6476, 0.6476, 0.4404, 0.4533, 0.5181, 0.7966, 0.7966, 0.7869, 0.816, 0.8743, 0.952, 1.9024, 1.8278, 2.891, 2.3128, 2.3314, 2.9842, 4.2525, 1.8133]
## HP factor of one boss next to the others on the same wave: the ones that play harder or easier than their health
## says, measured on bot runs. 1 when it is not listed.
@export var boss_hp_by_look: Dictionary[StringName, float] = {&"butcher": 0.85, &"iron_wall": 1.15, &"viem_long": 0.4264}
## Damage factor of a boss on top of the wave dmg_mult, same order and fallback as boss_hp_scale.
## tools/balance/model.py works the values out so the strongest boss hit stays under the share of the
## commander's measured health set in the target_boss sheet; copy its report here.
@export var boss_dmg_scale: Array[float] = [1.0, 1.0, 0.5843, 0.6136, 0.6237, 0.6074, 0.6157, 0.6027, 0.5723, 0.5639, 0.5605, 0.5574, 0.6431, 0.7053, 0.7623, 0.9, 0.9, 0.9]
## A boss up to this wave fights without the armour phase: no armour layer, no resist, and the armour's
## health (counted past its sword resist) is added to the core instead.
@export var armorless_boss_last_wave: int = 6
## First wave with weather, and how many waves each weather lasts: it changes on 4, 7, 10...
@export var weather_start_wave: int = 4
@export var weather_interval: int = 3
## Weapons a boss can drop, the base sword excluded; ids match data/weapons/<id>.tres.
@export var boss_drop_weapons: Array[StringName] = [&"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]
## Waves 1 to this one only spawn on the main lane, so the opening waves stay simple.
@export var lane_main_only_waves: int = 2
## Lane march: a unit walking its lane far from any fight moves lane_march_mult times its own speed,
## give or take lane_march_jitter (a share of it, drawn per unit from the run seed), so the lane takes
## less of the wave while slower kinds still arrive behind faster ones. It drops back to its own speed
## once it is within lane_march_end_distance of the Fortress, or within its aggro range plus
## lane_march_hero_margin of the hero. A mult of 1 or less turns the march off.
@export var lane_march_mult: float = 1.18
@export var lane_march_jitter: float = 0.08
@export var lane_march_end_distance: float = 20.0
@export var lane_march_hero_margin: float = 4.0
## Countdown of the opening PREP.
@export var opening_countdown: float = 45.0
## Wave clock = spawn_duration + this.
@export var wave_clock_extra: float = 30.0
## How long a wave must have run before the next one can be called.
@export var next_wave_min_age: float = 30.0
## Warning blink before the next wave spawns.
@export var wave_warning_window: float = 5.0
@export var post_boss_prep: float = 30.0
## Share of max HP towers get back on an earned PREP or after a boss.
@export var prep_tower_heal_pct: float = 0.35
@export var curse_min_wave: int = 13
## Chance of a curse card on a normal wave from curse_min_wave. Each normal wave without one raises
## it by a step drawn in curse_chance_step_min..max, up to curse_chance_max; a wave with one puts it
## back to curse_chance.
@export var curse_chance: float = 0.30
@export var curse_chance_max: float = 0.70
@export var curse_chance_step_min: float = 0.10
@export var curse_chance_step_max: float = 0.25
## Highest run_elapsed in seconds for victory ranks A and B.
@export var victory_rank_a_time: float = 1320.0
@export var victory_rank_b_time: float = 1680.0
## Lowest wave of the endless ranks A+, S, S+, SS, SSS.
@export var endless_rank_waves: Array[int] = [18, 23, 28, 38, 48]
## Seconds before the victory panel closes by itself.
@export var victory_panel_time: float = 5.0

@export_group("Hazard Trial and Mithril")
## Chance of the first boss wave to roll the Hazard event (seeded per wave). Each boss wave that
## passes without a fall adds a random step to it; a fall puts it back to this value.
@export var hazard_event_chance: float = 0.1
@export var hazard_event_step_min: float = 0.05
@export var hazard_event_step_max: float = 0.05
## After this many boss waves in a row without a fall, the next one has the event for certain.
## 999: no run gets that far, so there is no certain wave.
@export var hazard_event_max_misses: int = 999
## On that certain wave the hits are not needed once the boss is down to a share of its HP drawn
## between these two: the commander only has to be within hazard_trigger_range.
@export var hazard_pull_hp_min: float = 0.4
@export var hazard_pull_hp_max: float = 0.75
## The commander must be this close to the boss, and have hit it this many times since it came
## out, for the pair to fall into the Hazard room.
@export var hazard_trigger_range: float = 8.0
@export var hazard_trigger_hits: int = 6
## Speed of everything on the arena while the fight runs in the room.
@export var hazard_arena_time_scale: float = 0.2
## The commander goes into a Hazard Trial with at least this share of its health: less is healed up to it.
@export var hazard_entry_min_hp_pct: float = 0.7
## The room boss hits harder and swings more often than on the arena; its HP share is kept.
@export var hazard_boss_damage_mult: float = 1.3
@export var hazard_boss_attack_interval_mult: float = 0.8
## Pillars of the room. Charge time per pillar on round 1, 2, 3+ (the last one repeats).
@export var hazard_pillar_count: int = 5
@export var hazard_pillar_charge_times: Array[float] = [3.0, 2.0, 1.0]
## End of the charge where the pillar aims at the commander once and draws the warning strip on
## the floor; the strip never turns after that, and the beam fires along it.
@export var hazard_laser_lock_time: float = 0.6
## Share of the commander's max HP one beam takes.
@export var hazard_laser_damage_pct: float = 0.10
@export var hazard_laser_width: float = 2.0
## Pillar k (1-based) is min + (k - 1) * step metres tall.
@export var hazard_pillar_height_min: float = 2.0
@export var hazard_pillar_height_step: float = 1.2
## Once the room is shown the pillars rise one after another in their order: pillar k starts
## (k - 1) * stagger seconds in and takes rise_time to come up. The first one charges after the
## last one is up and rise_hold more seconds; the room boss waits for that too.
@export var hazard_pillar_rise_stagger: float = 0.35
@export var hazard_pillar_rise_time: float = 0.55
@export var hazard_pillar_rise_hold: float = 0.4
## Breaking every pillar in order takes this share of the HP the boss has left and stuns it.
@export var hazard_pillars_boss_hp_pct: float = 0.30
@export var hazard_pillars_boss_stun: float = 5.0
## Plays the cinematic (glitch, grey island, black flood, white-out) when the room fight ends.
@export var hazard_exit_cinematic: bool = true
## Shortest game time between two "the Fortress is under attack" toasts.
@export var hazard_fortress_alert_cooldown: float = 10.0
@export var boss_mithril_drop: int = 5
## Mithril drop chance: basic is Grunt and Archer, other is every other type.
@export var mithril_drop_pct_basic: float = 0.01
@export var mithril_drop_pct_other: float = 0.02
@export var repair_mithril_cost: int = 1
## Weapon durability restored by one Mithril.
@export var weapon_repair_per_mithril: int = 10
## Game seconds between two weapon swaps.
@export var weapon_swap_cooldown: float = 30.0

@export_group("Economy")
@export var gold_reward_growth_per_wave: float = 0.04
## Gold multiplier by wave: a few points, a straight line between two of them, flat after the last.
## When filled it replaces the per-wave gold_mult rows and the growth past victory_wave.
@export var gold_wave_points: PackedInt32Array = PackedInt32Array()
@export var gold_mult_points: PackedFloat32Array = PackedFloat32Array()
@export var boss_gold_base: int = 100
@export var boss_prestige: int = 15
## Per-wave gold, XP and Mithril multipliers for waves 1..victory_wave. Loaded, not preloaded: the table's script
## reads GameConfig, and in an exported build that circle left the game without this autoload.
@export var wave_rewards: WaveRewardTable = load("res://data/waves/wave_rewards.tres")
## The boss pays boss_gold_share x boss_reward_share of the gold of the wave it comes on. Its escorts pay the gold
## of any unit of a normal wave there.
@export var boss_gold_share: float = 0.95
## See above. Its escorts also share what this leaves of the wave's prestige and Mithril chance; the ones that never
## came out or vanish with the boss pay nothing.
@export var boss_reward_share: float = 0.8
## The share of the wave's XP the boss pays, the rest going to its escorts. Lower than boss_reward_share, because the
## commander gets the boss's XP in full while towers take some of the kills of a normal wave: this way both leave
## about the same.
@export var boss_xp_share: float = 0.7
@export var wave_prestige_base: int = 5
@export var wave_prestige_step: int = 3
@export var prestige_buffer_ratio: float = 0.5
@export var conversion_rate: float = 0.30
## Gold share paid for a tower last hit.
@export var tower_last_hit_gold_pct: float = 0.35

@export_group("Emergency Repair")
@export var emg_repair_charges_max: int = 3
@export var emg_repair_charges_start: int = 3
@export var emg_repair_base_heal_pct: float = 0.20
@export var emergency_repair_cooldown: float = 60.0
@export var emg_repair_boss_refund: int = 1

@export_group("Armor Caps")
@export var commander_armor_cap: float = 0.75
@export var fortress_armor_cap: float = 0.60
## Share of a unit hit the Fortress takes while the commander is down or inside the town.
@export var fortress_unmanned_damage_taken: float = 0.4
## Share of a boss's hit the Fortress takes, on every map; the commander and the towers take all of it.
@export var boss_fortress_damage_mult: float = 0.7
## How fast the commander's run clip plays at a normal run.
@export var run_anim_mult: float = 1.2
## Move speed multiplier while the dodge recharges, the speed-up after a dash.
@export var dodge_recovery_speed_mult: float = 1.15
## On top of that, how much faster the run clip plays during the speed-up, so the legs keep up.
@export var dodge_recovery_run_anim_mult: float = 1.5
## Share of a hit the commander takes while a skill is being cast, in every wave.
@export var skill_cast_damage_taken: float = 0.5

@export_group("Tower General")
@export var max_projectiles: int = 200
@export var scan_interval: float = 0.2
@export var tower_full_heal_on_prep: bool = true
@export var max_attackers_per_tower: int = 3
## Share of its damage a tower deals to a boss, on every map: a boss is the commander's fight.
@export var tower_boss_damage_mult: float = 0.3
## Seconds to hold weapon_swap before the weapon wheel opens; a shorter press swaps.
@export var weapon_wheel_hold: float = 0.25

@export_group("Enemy and Aggro")
@export var retarget_interval: float = 0.4
@export var path_update_interval: float = 0.3
@export var aggro_duration: float = 4.0
@export var charge_commander_cooldown: float = 2.0
@export var leash_distance: float = 25.0
@export var max_aggro_melee: int = 8
## 70/30 targeting of regular units. Chance to chase the hero when it walks into aggro_range.
@export var player_chase_chance: float = 0.7
## Chance to switch to the hero when the hero hits a unit that is advancing.
@export var player_switch_on_hit_chance: float = 0.6
## Game seconds between two rolls of the same unit; hits in between do not roll.
@export var player_roll_cooldown: float = 2.0
## Game seconds a unit chases the hero before going back to the Fortress and locking.
@export var player_chase_duration: float = 10.0
## Game seconds a regular unit may spend running after the hero over its whole life; time spent
## swinging does not count, and hits do not give it back.
@export var player_chase_budget: float = 15.0
## A unit that used up its budget only fights a hero this close (or within its attack range).
@export var player_hit_back_radius: float = 3.0
## With two players on the field: how many times nearer the other one has to be before a unit turns to it.
@export var hero_switch_gain: float = 1.3
@export var bat_max_per_target: int = 6
## Arena units that may use a skill on the commander at the same time.
@export var enemy_skill_max_casters: int = 3
## Chance of an arena unit that could use its skill on the commander to use it. One that does not fights on without
## it and decides again after enemy_skill_scan_interval game seconds.
@export_range(0.0, 1.0) var enemy_skill_chance: float = 0.7
@export var enemy_skill_scan_interval: float = 2.0
## Game seconds, fewest and most, such a unit holds back once it could use its skill on the commander, so a skill does
## not start the instant they come into reach. Kept short: a unit that dies first never shows its skill.
@export var enemy_skill_hesitation: Vector2 = Vector2(0.3, 1.0)
## An elite's skill reaches this many times as wide as the same skill of a normal unit: radii, widths and
## the reach of a swing. How far a dash or a charge travels is not changed.
@export var enemy_elite_skill_size: float = 1.3
@export var enemy_windup_time: float = 0.4
@export var enemy_stagger_time: float = 0.4
@export var enemy_knockback_immunity_time: float = 2.0
## Poise break: for this long every sword hit cancels the wind-up and pushes the unit back the
## hit's knockback (CharacterStats.sword_knockback_hit1..3) over enemy_poise_push_stagger; then the
## poise is full again.
@export var enemy_poise_break_time: float = 1.0
@export var enemy_poise_push_stagger: float = 0.15
## After the push of a poise break the unit stands still this long before it chooses what to do.
@export var enemy_poise_settle_time: float = 0.1
## A melee unit swinging at the commander steps this far forward over the last
## enemy_attack_lunge_time game seconds of its wind-up; its reach counts from where the step ends.
@export var enemy_attack_lunge: float = 0.4
@export var enemy_attack_lunge_time: float = 0.15
## Game seconds the sword nudge (EnemyData.sword_nudge) takes; it eases out.
@export var enemy_sword_nudge_time: float = 0.1
## A skill stun (a freeze too) holds a unit at most this many game seconds; after it ends the unit cannot
## be stunned again for enemy_stun_immunity_time.
@export var enemy_stun_max_time: float = 3.0
@export var enemy_stun_immunity_time: float = 3.0
@export var retarget_batch_size: int = 8
## A unit out of a spawn zone cannot be hurt or targeted for exactly this many game seconds, whether or
## not it has walked out of the zone by then.
@export var spawn_grace_time: float = 0.5
@export var frenzy_speed_mult: float = 1.5
@export var straggler_marker_time: float = 60.0
@export var frenzy_time: float = 240.0

@export_group("Anti-Stuck and Crowd")
@export var stuck_detect_time: float = 3.0
@export var stuck_progress_min: float = 0.5
@export var stuck_escalate_time: float = 3.0
@export var stuck_reset_time: float = 10.0
@export var queue_block_distance: float = 1.5
@export var commander_block_wait: float = 2.0
## 0: a stuck unit is removed (with a sink effect) instead of being sent back to the spawn zone.
@export var recycle_max: int = 0
@export var wave_hard_cap: float = 300.0
@export var boss_stuck_time: float = 5.0
@export var boss_stuck_step_time: float = 5.0
@export var boss_hop_radius: float = 6.0
@export var crowd_claim_distance: float = 6.0
@export var crowd_wait_ring: float = 3.0
@export var crowd_wait_retarget_time: float = 3.0
@export var crowd_full_target_ignore_time: float = 5.0
@export var crowd_slot_audit_interval: float = 2.0
@export var wave_stall_timeout: float = 45.0
@export var hop_radius: float = 3.0
@export var hop_max_advance: float = 4.0
@export var no_damage_timeout: float = 10.0

@export_group("Boss")
## As long as TOTAL in entities/enemy/cutscene/boss_entrance.gd.
@export var boss_intro_duration: float = 2.4
@export var boss_transition_time: float = 2.5
## Every boss enrages 30 game seconds into BOSS_COMBAT: the same countdown on every boss wave.
@export var boss_timer_base: float = 30.0
@export var boss_timer_step: float = 0.0
@export var boss_timer_max: float = 30.0
@export var enrage_warn_time: float = 30.0
@export var enrage_countdown_time: float = 10.0
@export var enrage_speed_mult: float = 1.3
@export var enrage_attack_rate_mult: float = 1.3
@export var enrage_damage_mult: float = 1.5
## Boss gold and boss prestige multiplier when the boss dies after Enrage; 1 pays them in full.
@export var enrage_reward_mult: float = 1.0

@export_group("Online")
## Ranking this build writes to and reads from: raise it when balance or rules change.
@export var game_version: String = "3.1.0"
@export var online_enabled: bool = true
@export var backend_url: String = "https://mtsfrhlqoeqaeywypkyi.supabase.co"
## Publishable key: meant to ship with the game, row level security limits what it can do.
@export var backend_public_key: String = "sb_publishable_zc4q3uAYk2zWisObvTgL8Q_3G6BDbB3"
@export var sync_timeout: float = 10.0
## The room service of the co-op mode (tools/coop_rooms). The playtest machine has a fixed address, so it stays the
## same when the machine is stopped and started again. Its name only spells that address out (sslip.io), for the
## certificate: a browser lets the web build on an https page call nothing but https.
@export var coop_service_url: String = "https://47-130-105-188.sslip.io"
## Seconds between two looks at the list of rooms while it is open.
@export var coop_list_every: float = 3.0
@export var lbd_top_n: int = 50
## The server enforces its own copy of this limit; this one is for the client to explain it.
@export var lbd_min_seconds_per_wave: float = 5.0
@export var lbd_elapsed_tolerance: float = 1.0
@export var display_name_min_len: int = 3
@export var display_name_max_len: int = 16

@export_group("Frontline")
@export var frontline_aura_radius: float = 12.0
@export var frontline_aura_dmg_bonus: float = 0.20
@export var frontline_gold_mult: float = 1.25

@export_group("Timing and Performance")
@export var fps_downscale_floor: float = 30.0
@export var fps_downscale_duration: float = 3.0
## Real seconds to keep a new window mode or resolution before it goes back to the old one.
@export var settings_keep_seconds: float = 10.0
## Real seconds the pointer rests on an enemy before its name and traits show.
@export var hover_info_delay: float = 0.3
## Metres round the cursor inside which a PC skill key let go without moving the mouse takes a target.
@export var skill_snap_radius: float = 2.0
## Real seconds after a tower falls during which the next loss joins the same toast; the same as a
## T2 toast stays, so a loss after the toast is gone gets a toast of its own.
@export var tower_ruined_merge_seconds: float = 2.5

@export_group("Skills")
## Active and passive skills have one level in a run: a card gives the whole skill. Stat cards still stack (stat_max_stacks).
@export var skill_max_level: int = 1
@export var skill_slots_active: int = 3
@export var skill_slots_passive: int = 1
@export var stat_max_stacks: int = 3
## Sword Wave flight speed in metres per second, used by the VFX.
@export var skill_sword_wave_speed: float = 20.0
## How far from the commander a Firebomb can land.
@export var skill_firebomb_cast_range: float = 10.0
## How far from the commander the Blade Rain's swords follow the cursor and fly when launched.
@export var skill_blade_rain_range: float = 12.0
## Offer weights: an owned skill below max, a new skill while its kind has a free slot, a stat card below max stacks.
@export var reward_weight_owned: int = 40
@export var reward_weight_new: int = 30
@export var reward_weight_stat: int = 20

@export_group("Revive")
## Share of the Fortress max HP paid every time the commander falls.
@export var revive_fortress_cost_pct: float = 0.25
## Real seconds between the fall and the landing, spent picking a buff.
@export var revive_countdown: float = 5.0
## Real seconds after the fall before the buff cards show, so clicks from the fight just before
## the fall cannot pick one. The countdown does not wait for it.
@export var revive_pick_delay: float = 2.0
@export var revive_buff_normal_damage_pct: float = 0.67
@export var revive_buff_boss_damage_pct: float = 0.36
## Added to the commander armor. While it runs the armor may reach this much, past commander_armor_cap.
@export var revive_buff_armor_pct: float = 0.80
## Game seconds, counted from walking out through the gate.
@export var revive_buff_duration: float = 15.0

@export_group("Town Gate")
## Game seconds the gate stays shut each time the commander has gone out of the quarter.
@export var town_gate_cooldown: float = 1.0

@export_group("Town Shop")
@export var potion_price: int = 200
## Share of the commander max HP one potion gives back.
@export var potion_heal_pct: float = 0.4
@export var potion_max_carry: int = 3
## Off: the teleport scroll is out of the game. The shop does not sell it, nothing hands it over or
## teaches it, and its slot and key do nothing.
@export var recall_scroll_enabled: bool = false
@export var scroll_price: int = 150
@export var scroll_max_carry: int = 3
## Game seconds of the teleport scroll cast; a hit breaks it and the scroll stays.
@export var scroll_cast_time: float = 1.0
## Full HP for the Fortress and every wall tower, destroyed ones included; once per run.
@export var full_repair_price: int = 1500
## Last seconds of the cast in which the commander sinks into the ground.
@export var scroll_sink_time: float = 0.5
## Seconds the commander takes to rise from the ground on arrival; no input meanwhile.
@export var scroll_rise_time: float = 0.35

@export_group("Commander Progression")
@export var tower_max_level: int = 3
@export var xp_commander_pct: float = 1.25
@export var xp_tower_only_pct: float = 0.4


func get_boss_timer(n: int) -> float:
	return minf(boss_timer_max, boss_timer_base + boss_timer_step * float(maxi(1, n) - 1))
