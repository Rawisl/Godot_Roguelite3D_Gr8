extends Node
@warning_ignore_start("unused_signal")

#-----------------------Run and Wave-----------------------#
signal run_started
signal run_ended(end_type: StringName, summary: Dictionary)  # FORTRESS_DESTROYED | COMMANDER_DIED | ABANDONED
signal run_recovered(prestige_gain: int)  # recover interrupted run
signal wave_started(wave_index: int)
signal wave_cleared(wave_index: int)
signal wave_clock_changed(seconds_left: float, can_call_next: bool)  # Wave -> HUD, at most 10 times a second
signal wave_announced(wave_index: int, counts_by_type: Dictionary, curse_id: StringName, lane: StringName)  # Wave -> UI, lane markers; curse_id is empty with no curse
signal weather_changed(weather_id: StringName)  # Wave -> Art, audio, UI, towers (range factor)
signal state_changed(new_state: StringName)  # PREP | COMBAT | SUMMARY | BOSS_INTRO | BOSS_COMBAT
signal wave_preview_ready(wave_index: int, composition: Dictionary, is_boss: bool)
signal wave_start_requested  # UI -> Wave: the Start wave button ends PREP
signal wave_summary_ready(summary: Dictionary)  # emitted AFTER save completes
signal summary_continue_requested  # UI -> Wave: press Continue or after 10s countdown in SUMMARY
signal run_victory(wave_index: int, stats: Dictionary)
signal victory_continue_requested  # UI -> Wave: the player clicked Continue on the victory screen
signal fortress_destroyed
signal fortress_hp_changed(new_hp: int, max_hp: int, delta: int)  # delta < 0 on HP loss
signal fortress_damaged(amount: int, damage_type: StringName, source: StringName)
signal fortress_low_hp(ratio: float)  #once per wave
signal fortress_repaired(amount: int, source: StringName)  # source: MITHRIL | EMERGENCY
#------------------------------------------------------#

#-----------------------Enemy-----------------------#

signal enemy_spawned(enemy: Node)
signal enemy_died(enemy_type: StringName, position: Vector3, gold_base: float, prestige: int, is_cull: bool, hit_by_commander: bool)  # gold_base: kill gold with the wave multiplier and the commander bonus already applied, not rounded; listeners add it as is. is_cull: no reward, no kill credit, hit_by_commander 
signal enemy_exploded(position: Vector3, radius: float, damage_center: Vector3)
signal commander_enemy_killed(commander: Node)  # Enemy / Bulwark -> Commander: credited for the killing sword or skill hit.
signal enemy_count_changed(alive: int, queued: int, total: int)  # reminder thresholds 20 and 45
signal enemy_types_remaining_changed(counts_by_type: Dictionary)  # Wave -> UI: alive and queued per type
signal straggler_marker_shown(enemy: Node)  # after 60s
signal frenzy_started(enemy: Node)  # after 240s
signal stuck_event_logged(tier: int, enemy_type: StringName, position: Vector3, wave_index: int)

#------------------------------------------------------#

#-----------------------Commander-----------------------#
signal commander_died
signal commander_hp_changed(hp: int, max_hp: int)
signal heal_state_changed(state: StringName, source_slot: StringName, hold_progress: float)  # IDLE | HOLD | HEALING | CANCELLED | DEPLETED | DESTROYED, progress 0..1 and sent at most 10 times a second while holding
## HealStatusReporter -> heal HUD: state and first block reason (empty when ready),
## hold_progress 0..1, hold_remaining in game seconds (full duration while idle, zero while healing),
## heal_rate in HP/game second, alive_stations with stock and total_stations including rubble.
## Heartbeat at most 10 times per real second, including pause; teardown sends an empty snapshot.
signal heal_status_updated(
	state: StringName,
	block_reason: StringName,
	hold_progress: float,
	hold_remaining: float,
	heal_rate: float,
	alive_stations: int,
	total_stations: int
)
signal commander_low_hp_changed(is_low: bool)  # HP below commander_low_hp_warning_pct, emitted only when it flips
signal mode_changed(mode: StringName)  # FRONTLINE | COMMANDER
signal weapon_equipped(weapon_id: StringName)  # RunState -> HUD, weapon panel, Commander, Art
signal weapon_durability_changed(weapon_id: StringName, value: int, max_value: int)  # Combat -> HUD, weapon panel
signal commander_status_changed(status_id: StringName, remaining: float)  # Combat -> UI, Art; remaining 0 = over
signal mode_switch_denied(reason: StringName, remaining: float)
signal mode_switch_cooldown_started(duration: float)  # ModeSwitch -> HUD, only when the switch costs a cooldown
signal recall_started(duration: float)
signal recall_cancelled
signal recall_completed
signal aura_changed(active: bool)  # Frontline aura source on/off: mode, stun, recall, deploy, death
signal skill_cooldown_changed(skill_id: StringName, remaining: float, total: float)
signal emergency_repair_state_changed(charges: int, cooldown: float, heal_pct: float)
signal emergency_repair_denied(reason: StringName)
signal emergency_repair_charge_granted(charges: int)
#------------------------------------------------------#


#-----------------------Currency and build-----------------------#
signal gold_changed(gold: int)
signal gold_delta(delta: int)  # floating "+xx" text on HUD
signal mithril_changed(new_mithril: int, delta: int)  # RunState -> HUD, Fortress panel
signal prestige_pending_changed(value: int)
signal prestige_balance_changed(value: int)
signal slot_state_changed(slot_id: StringName, state: StringName)  # EMPTY | OCCUPIED | RUINED
signal slot_selected(slot_id: StringName)
signal tower_selected(slot_id: StringName)
signal tower_built(slot_id: StringName, type: StringName)
signal tower_upgraded(slot_id: StringName, type: StringName, level: int)
signal tower_sold(slot_id: StringName)
signal tower_destroyed(slot_id: StringName)
signal tower_priority_changed(slot_id: StringName, priority: StringName)
signal tower_immunity_changed(slot_id: StringName, is_immune: bool)
signal heal_tower_hp_changed(slot_id: StringName, new_hp: int, max_hp: int)  # Heal station store, at most 10 times a second
signal build_denied(reason: StringName, shortfall: int)
signal projectile_hit(target: Node, amount: int, damage_type: StringName, resist: float)
signal damage_immune(target: Node3D, info: DamageInfo)  # Enemy / Bulwark -> damage numbers: a commander hit on a target whose resist is 0, once per hit
#------------------------------------------------------#

#-----------------------Boss-----------------------#
signal boss_spawned
signal boss_intro_started(boss_id: StringName)
signal boss_timer_changed(t: float)
signal boss_timer_milestone(t_mark: int)  # 30, then 10..1 once per second
signal boss_hp_changed(armor_hp: int, core_hp: int, phase: StringName)
signal boss_phase_changed(phase: StringName)  # ARMORED | TRANSITION | EXPOSED
signal boss_enraged  # once per boss wave, when boss_timer reaches 0 with the boss still alive
signal telegraph_started(kind: StringName, position: Vector3, radius: float, duration: float)
## Wind-up of a boss melee swing: a sector of arc_deg (width 0) or a box width wide,
## reach long, laid from origin along forward, filling until the hit in duration game seconds.
signal melee_telegraph_started(kind: StringName, origin: Vector3, forward: Vector3, reach: float,
		arc_deg: float, width: float, duration: float)
## The telegraph of this kind started at this position ends with no hit (a lit Suicide Squad killed
## or culled, a Captain freed before its blast): its ring should go away (FBK-06).
signal telegraph_cancelled(kind: StringName, position: Vector3)
signal boss_slam_impacted(position: Vector3, radius: float)
signal boss_defeated
#------------------------------------------------------#


#-----------------------Time-----------------------#
signal time_scale_changed(scale: int)
signal pause_changed(is_paused: bool)
signal performance_degraded(fps: float)
#------------------------------------------------------#

#-----------------------Meta, save, setting-----------------------#
signal meta_item_purchased(item_id: StringName, new_level: int)
signal sync_state_changed(state: StringName, detail: String)  # SyncService -> UI (MainMenu, Settings): GUEST | SYNCED | SYNCING | OFFLINE | ERROR
signal save_completed
signal save_failed(reason: StringName)
signal settings_changed(key: StringName, value: Variant)
#------------------------------------------------------#


#-----------------------Skill and reward-----------------------#
signal reward_pick_requested(card_id: StringName, kind: StringName, level: int)  # UI -> RewardService: the player picked a card of the open offer
signal reward_skip_requested  # UI -> RewardService: the player gave up the open offer
signal reward_picked(card_id: StringName, slot_kind: StringName, new_level: int)  # RewardService -> StatBlock, SkillRunner, XpTracker, RunState. new_level is the absolute level after the pick; (&"", &"SKIP", 0) for a skip; a merge pick sends the result id at level 1
signal skill_grant_requested(card_id: StringName, slot_index: int)  # Cheat panel -> RewardService: give the card at once, no pick used; slot_index 0..2 in the card's slot group, ignored for stat cards
signal skill_removed(card_id: StringName, slot_kind: StringName)  # RewardService -> SkillRunner, StatCardApplier: the card was pushed out of its slot by a grant, or used up by a merge pick
signal skill_granted(card_id: StringName, slot_kind: StringName, new_level: int, slot_index: int)  # RewardService -> SkillRunner, StatCardApplier: a card was given without a normal card pick: the cheat panel, or the result of a merge pick (sent before reward_picked); slot_index is -1 for stat cards
signal skill_cast(skill_id: StringName, slot_index: int, level: int, origin: Vector3, radius: float)  # SkillRunner -> VFX, audio, once per cast
signal skill_wave_fired(skill_id: StringName, origin: Vector3, dir: Vector3, level: int)  # SkillRunner -> VFX, once per wave of a channelled skill
signal skill_channel_ended(skill_id: StringName)  # SkillRunner -> VFX, when a channelled skill finishes or is cut
#------------------------------------------------------#


#------------------Warning, sfx, audio, tutorial,...------------------#
signal camera_frame_changed(frame: StringName)  # FRONTLINE | OVERVIEW | BOSS_INTRO | HAZARD_TRIAL
signal camera_view_changed(view: StringName)  # CameraRig -> Commander: TOP_DOWN | THIRD_PERSON, the camera that shows the game
signal alert_requested(tier: int, key: StringName, params: Dictionary)  # tier 1 | 2 | 3; key = locale key
signal screen_shake_requested(intensity: float, source: StringName)
signal sfx_requested(sound_id: StringName, position: Vector3, priority: int)
signal duck_requested(amount_db: float, duration: float)
signal tutorial_step_completed(step_id: StringName)
signal tutorial_completed  # emitted when tutorial_done flag is saved
#------------------------------------------------------#

#-----------------------Weapons and Hazard Trial-----------------------#
signal weapon_gained(weapon_id: StringName)  # RunState -> UI, SummaryPanel, HUD
signal hazard_trial_entered(wave_index: int, enemy_types: Array)  # Wave -> UI, Camera, Combat
signal hazard_trial_exited(reason: StringName, kills: int, gold: int, xp: float, mithril: int, hp_penalty: int)  # reason: CLEARED | LEFT | DIED, for display only
signal hazard_trial_offered(wave_index: int, enemy_types: Array, multiplier: int)  # Wave -> UI: the group and the reward multiplier of this wave
signal hazard_trial_progress(remaining: int, total: int)  # Wave -> UI: enemies not done yet
signal hazard_enter_requested  # UI (E key or the tower) -> Wave: enter the room, checked again there
signal hazard_leave_requested  # UI (Leave button) -> Wave: leave the room now
#------------------------------------------------------#

#-----------------------Progression-----------------------#
## A zero to_next means the run's level cap has been reached.
signal xp_changed(xp: float, level: int, to_next: float, pending_picks: int)
signal xp_gained(amount: float, from_commander: bool)  # XpTracker -> HUD XP bar: one kill's XP and whether the commander hit it, sent before xp_changed
signal level_up(new_level: int, pending_picks: int)
signal reward_offer_requested  # UI -> RewardService: ask for the next offer (re-sends the open one)
signal reward_offered(cards: Array, rerolls_left: int)  # RewardService -> UI
signal skill_slots_changed(active: Array, passive: Array, levels: Dictionary)  # Player & Combat -> HUD; levels: id -> level of each skill in a slot
#------------------------------------------------------#

@warning_ignore_restore("unused_signal")
