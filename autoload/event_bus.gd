extends Node
# TODO(Rawisl): with W12-NG10, drop the SUMMARY and REWARD_PICK branches left in time_manager.gd and commander.gd
@warning_ignore_start("unused_signal")

#-----------------------Run and Wave-----------------------#
signal run_started
signal run_ended(end_type: StringName, summary: Dictionary)  # FORTRESS_DESTROYED | ABANDONED | VICTORY
signal run_recovered(prestige_gain: int)  # recover interrupted run
signal wave_started(wave_index: int, is_boss: bool)
signal wave_cleared(wave_index: int)  # sequential: every unit of waves 1..wave_index is dead or culled
signal next_wave_requested  # UI -> Wave: spawn the next wave now
signal next_wave_available_changed(available: bool)  # Wave -> UI: show or hide the next wave button
signal wave_warning(next_wave_index: int, seconds_left: int)  # once a second in the warning window, never for a wave called early
signal wave_lane_chosen(wave_index: int, lane: StringName)  # Wave -> lane markers; lane is a spawn zone name
signal prep_started(cleared_wave: int, prestige_gain: int, seconds_left: float)  # the conditional PREP began, its reward already added
signal cycle_flag_reward(flag_wave: int, prestige_gain: int)  # a cycle flag called early pays the PREP reward (heals, prestige) with no PREP break; prestige already added
signal weather_changed(weather_id: StringName, wave_index: int)  # Emitted as the weather starts blending in. An empty ID means clear weather.
signal state_changed(new_state: StringName, old_state: StringName)  # PREP | COMBAT | BOSS_INTRO | BOSS_COMBAT | HAZARD_TRIAL
signal wave_preview_ready(wave_index: int, composition: Dictionary, is_boss: bool, modifier_id: StringName)  # modifier_id is empty with no curse card
signal run_victory(wave_index: int, stats: Dictionary)
signal victory_continue_requested  # UI -> Wave: the player clicked Continue on the victory screen
signal hidden_victory_shown(stats: Dictionary)  # Wave -> UI: the last wave's victory screen, shown before the hidden boss (not the win)
signal hidden_victory_closed  # UI -> Wave: that fake victory screen closed
signal victory_hold_changed(is_held: bool)  # UI, Wave -> all: the win has the screen: the commander stands, nothing else comes up
signal hidden_wave_started(glitch_time: float)  # Wave -> all: the glitch and WAVE ??? begin, the hidden boss comes after glitch_time
signal hidden_wave_ended  # Wave -> all: the hidden boss fell, the real victory follows
signal fortress_destroyed
signal fortress_hp_changed(new_hp: int, max_hp: int, delta: int)  # delta < 0 on HP loss
signal fortress_damaged(amount: int, damage_type: StringName, source: StringName)
signal fortress_low_hp(ratio: float)  #once per wave
signal fortress_repaired(amount: int, charges_left: int)  # The one Fortress repair, sent after the charge, the Mithril, the heal and the cooldown
signal fortress_repair_denied(reasons: Array)  # every reason at once: NO_CHARGE | NO_MITHRIL | NOT_NEAR_FORTRESS | PAUSED | BOSS_INTRO | FORTRESS_DOWN | FORTRESS_FULL
signal hazard_fortress_attacked  # Fortress lost HP while the commander is in the Hazard Trial, throttled
#------------------------------------------------------#

#-----------------------Enemy-----------------------#

signal enemy_spawned(enemy: Node)
signal enemy_died(enemy_type: StringName, wave_label: int, gold_reward: int, xp_reward: float, mithril_drop: int, world_pos: Vector3, killer_source: StringName, hit_by_commander: bool, in_hazard: bool)  # Sent once, after the rewards were already added to the run. gold_reward: kill gold with the last-hit share, rounded (what the floating number shows). killer_source: HERO | TOWER | OTHER; OTHER (self-destruct, cull, no killing hit) pays nothing and is no kill
signal dark_seals_changed(count: int, per_surge: int)  # DemonRules -> HUD: sacrifices so far; each multiple of per_surge strengthens the running wave
signal soul_sparks_changed(carried: int, most: int)  # SoulLamps -> HUD: black spots the commander carries for the lamps
signal commander_blinded(seconds: float)  # A dark point boss -> BlindVeil: the picture smears for that many game seconds
signal enemy_exploded(position: Vector3, radius: float, damage_center: Vector3)
signal commander_enemy_killed(commander: Node, by_sword: bool)  # Enemy / Bulwark -> Commander: credited for the killing sword or skill hit. by_sword: the sword or its own effect struck the last blow, no skill
signal enemy_slain(enemy: Node3D, blow: DamageInfo)  # Enemy -> HitFxManager: blow took its last HP, whoever dealt it; sent once, before it falls. Not for one that will rise again, an ally or a scripted death
signal enemy_count_changed(alive: int, queued: int, total: int)  # reminder thresholds 20 and 45
signal straggler_marker_shown(enemy: Node)  # after 60s
signal frenzy_started(enemy: Node)  # after 240s
signal stuck_event_logged(tier: int, enemy_type: StringName, position: Vector3, wave_index: int)

#------------------------------------------------------#

#-----------------------Commander-----------------------#
signal commander_died
signal commander_hp_changed(hp: int, max_hp: int)
signal commander_low_hp_changed(is_low: bool)  # HP below commander_low_hp_warning_pct, emitted only when it flips
signal weapon_equipped(weapon_id: StringName)  # RunState -> HUD, weapon panel, Commander, Art
signal sword_rage_changed(value: int, max_value: int)  # Commander -> HUD: rage gathered by the plain swings of the sword in hand toward what it needs; max_value 0 for a sword without a rage
signal sword_charge_changed(charges: int, needed: int, seconds: float, total: float)  # Commander -> HUD: last blows of the sword in hand gathered toward its other form, how many that needs (0 for a sword without one), and the game seconds of that form left out of all it lasts (0 while the sword has its own)
signal sword_combo_changed(swings: int, last_blow: int, hold: float)  # Commander -> HUD: swings made toward the last blow, which swing that is (0 for a sword whose rage calls it) and how many game seconds the chain waits for the next swing (0 while one is being made)
signal sword_call_changed(call: StringName, phase: StringName, seconds: float, total: float, count: int)  # Commander -> HUD: what the last blow of a sword called up. call: ALLIES; phase: OUT (seconds until it leaves), REST (seconds until it can be called again), GONE; count: how many are out
signal weapon_durability_changed(weapon_id: StringName, value: int, max_value: int)  # Combat -> HUD, weapon panel
signal weapon_repaired(weapon_id: StringName, value: int)  # RunState -> UI, audio: after 1 Mithril was paid
signal weapon_swap_key_changed(down: bool)  # Commander (F or the phone's button) -> HUD cell: it looks pushed in while down
signal weapon_wheel_requested(open: bool, commit: bool)  # Commander (F held) -> HUD wheel: on commit the wheel equips the hovered weapon, then closes
signal weapon_swap_denied(reason: StringName, remaining: float)  # Commander (F) -> HUD: reason is a RunState.BLOCK_ value, remaining = cooldown seconds
signal status_effect_changed(target_kind: StringName, target_id: StringName, effect_id: StringName, active: bool, duration: float)  # COMMANDER | TOWER (target_id = slot id); SLOW | STUN | FIRE_SLOW
signal aura_changed(active: bool)  # Frontline aura source on/off: stun, Town, death
signal skill_cooldown_changed(skill_id: StringName, remaining: float, total: float)
signal skill_cooldown_cut(skill_id: StringName)  # SkillRunner -> HUD: a passive card took time off the cooldown of the skill in this slot (skill_1..3); the slot flashes
signal emergency_repair_state_changed(charges: int, cooldown: float, heal_pct: float)
signal emergency_repair_denied(reason: StringName)  # the first reason; EmergencyRepair.get_denial_reasons() lists them all
signal emergency_repair_charge_granted(charges: int)
#------------------------------------------------------#


#-----------------------Currency and build-----------------------#
signal kill_gold_paid(amount: int, world_position: Vector3)
signal gold_changed(gold: int)
signal gold_delta(delta: int)  # floating "+xx" text on HUD
signal mithril_changed(new_mithril: int, delta: int)  # RunState -> HUD, Fortress panel
signal prestige_pending_changed(value: int)
signal boss_chests_dropped(position: Vector3, chest_id: StringName, count: int)  # WaveManager -> ChestDropManager
signal boss_reward_paid(wave_index: int)  # WaveManager -> BossWheelService: the boss of this wave fell and the run goes on; its gold, Mithril and chests are out
signal boss_wheel_opened(cards: Array[StringName], result: Dictionary)  # BossWheelService -> HUD: turn the wheel of these skill cards to result.card (BossWheel.award); the game is frozen
signal boss_wheel_closed(slot: int)  # HUD -> BossWheelService: the wheel is off the screen, the game may go on; slot = the active slot the won skill goes into, -1 for none
signal chest_collected(chest_id: StringName, run_total: int)  # RunState -> HUD: one more chest in the run
signal prestige_balance_changed(value: int)
signal slot_state_changed(slot_id: StringName, state: StringName)  # EMPTY | OCCUPIED | RUINED
signal slot_selected(slot_id: StringName)
signal tower_built(slot_id: StringName, type: StringName)
signal tower_upgraded(slot_id: StringName, type: StringName, level: int)
signal tower_placements_changed(left: int)  # free placements still available this run
signal tower_destroyed(slot_id: StringName)
signal tower_immunity_changed(slot_id: StringName, is_immune: bool)
signal build_denied(reason: StringName, shortfall: int)
signal projectile_hit(target: Node, amount: int, damage_type: StringName, resist: float)  # damage_type is empty for a tower shot (no type)
signal ward_soaked(target: Node3D, amount: int)  # Commander, AllyHero -> damage numbers: a skill's ward (Eclipse, the Healer's blessing) took amount points of a hit, once per hit
signal commander_hit_by_enemy(is_boss: bool)
signal damage_immune(target: Node3D, info: DamageInfo)  # Enemy / Bulwark -> damage numbers: a commander hit on a target whose resist is 0, once per hit
#------------------------------------------------------#

#-----------------------Boss-----------------------#
signal boss_spawned
signal boss_intro_started(boss_id: StringName, wave_index: int)  # outdoor boss waves only
signal boss_timer_changed(t: float)
signal boss_timer_milestone(t_mark: int)  # 30, then 10..1 once per second
signal boss_hp_changed(armor_hp: int, core_hp: int, phase: StringName)
signal boss_phase_changed(phase: StringName)  # ARMORED | TRANSITION | EXPOSED
signal boss_enraged  # once per boss wave, when boss_timer reaches 0 with the boss still alive
signal telegraph_started(kind: StringName, position: Vector3, radius: float, duration: float)
## Wind-up of a melee swing (a boss, or any unit swinging at the commander): a sector of arc_deg (width 0) or a box width wide,
## reach long, laid from origin along forward, filling until the hit in duration game seconds.
signal melee_telegraph_started(kind: StringName, origin: Vector3, forward: Vector3, reach: float,
		arc_deg: float, width: float, duration: float)
## A telegraph_started with a safe middle: only the ground between inner and radius is struck.
signal band_telegraph_started(kind: StringName, position: Vector3, inner: float, radius: float, duration: float)
## The telegraph of this kind started at this position ends with no hit (a lit Suicide Squad killed
## or culled, a Captain freed before its blast): its ring should go away.
signal telegraph_cancelled(kind: StringName, position: Vector3)
## The telegraph of this kind laid at position now starts at new_position, elapsed game seconds into
## its wind-up: its unit was pushed, or its wind-up held for a moment.
signal telegraph_updated(kind: StringName, position: Vector3, new_position: Vector3, elapsed: float)
## The strip or cone of this kind laid at this position turns to forward while its attack still aims.
signal telegraph_turned(kind: StringName, position: Vector3, forward: Vector3)
signal boss_slam_impacted(position: Vector3, radius: float)
signal bulwark_sfx(boss_id: int, action: StringName)
signal boss_defeated
signal boss_summon_requested(enemy_ids: Array[StringName], positions: Array[Vector3])  # Necromancer -> Wave: units to spawn for the hidden boss fight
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
signal settings_changed(section: StringName, key: StringName, value: Variant)
#------------------------------------------------------#


#-----------------------Ally heroes-----------------------#
# slot: the ally's place in the run, 0 first
signal ally_joined(slot: int, data: AllyData)  # AllySquad -> HUD: an ally is on the field, at the start of a run
signal ally_hp_changed(slot: int, hp: int, max_hp: int)  # AllySquad -> HUD
signal ally_fell(slot: int, seconds: float)  # AllySquad -> HUD: struck down, back in that many game seconds; -1 when it is gone for good
signal ally_lives_changed(slot: int, lives: int)  # AllySquad -> HUD: the lives left on its card
signal ally_returned(slot: int)  # AllySquad -> HUD: back on its feet
signal ally_upgraded(slot: int, level: int, next_cost: int)  # AllySquad -> HUD: its level now, and the gold for the next one, -1 at the highest
signal ally_upgrade_requested(slot: int)  # HUD -> AllySquad: buy its next level (the allies' stall)
signal ally_move_dragged(slot: int, screen_position: Vector2)  # HUD -> AllySquad: its icon is held over this place, show the zone there
signal ally_move_requested(slot: int, screen_position: Vector2)  # HUD -> AllySquad: its icon was dropped there, send it
signal ally_move_cancelled  # HUD -> AllySquad: the drag was given up
signal ally_auto_requested(slot: int, on: bool)  # HUD -> AllySquad: hunt all over the map, or keep to its zone
signal ally_auto_changed(slot: int, on: bool)  # AllySquad -> HUD
signal ally_rest_requested(slot: int, on: bool)  # HUD -> AllySquad: go and rest in the fortress quarter, or come back out
signal ally_rest_changed(slot: int, on: bool)  # AllySquad -> HUD: whether it is told to rest
signal ally_key_pressed(slot: int)  # AllySquad -> HUD: the key of this ally went down; held on, the HUD asks for the view
signal ally_view_requested(slot: int, by_key: bool)  # HUD -> AllySquad: look at this ally, or at the commander again when it is looked at already; by key for as long as the key is down
signal ally_view_changed(slot: int, hero: Node3D)  # AllySquad -> Camera, HUD: whom the camera follows now; -1 and null for the commander
signal ally_placing_changed(slot: int)  # AllySquad -> HUD: the ally whose spot is being chosen with the mouse; -1 for none
signal ally_skill_cast(caster: Node3D, skill_id: StringName, level: int, direction: Vector3)  # AllyHero -> VFX, audio: once per cast
#------------------------------------------------------#


#-----------------------Skill and reward-----------------------#
signal reward_pick_requested(card_id: StringName, kind: StringName, level: int)  # UI -> RewardService: the player picked a card of the open offer
signal reward_picked(card_id: StringName, slot_kind: StringName, new_level: int)  # RewardService -> StatBlock, SkillRunner, XpTracker, RunState. new_level is the absolute level after the pick
signal skill_grant_requested(card_id: StringName, slot_index: int)  # Cheat panel -> RewardService: give the card at once, no pick used; slot_index 0..2 in the card's slot group, ignored for stat cards
signal skill_removed(card_id: StringName, slot_kind: StringName)  # RewardService -> SkillRunner, StatCardApplier: the card was pushed out of its slot by a grant or a swap
signal skill_granted(card_id: StringName, slot_kind: StringName, new_level: int, slot_index: int)  # RewardService -> SkillRunner, StatCardApplier: a card was put into a given slot: the cheat panel, or a swap (sent before reward_picked); slot_index is -1 for stat cards
signal skill_cast(skill_id: StringName, slot_index: int, level: int, origin: Vector3, radius: float)  # SkillRunner -> VFX, audio, once per cast
signal skill_charges_changed(skill_id: StringName, count: int, most: int)  # SkillRunner -> HUD: how many charges the skill in a slot has ready now, out of most (0, 0 when it has none to show); the slot of the skill shows them as small dots
signal star_chart_recorder_changed(recorder: Node)  # SkillRunner -> VFX: the star recorder of Star Chart was made (the node), or freed (null) when the skill left its slot
signal skill_wave_fired(skill_id: StringName, origin: Vector3, dir: Vector3, level: int)  # SkillRunner -> VFX, once per wave of a channelled skill
signal skill_channel_ended(skill_id: StringName)  # SkillRunner -> VFX, when a channelled skill finishes or is cut
signal commander_swing_started(swing: Dictionary)  # Commander -> Phantom Echo, passive cards: a plain sword swing begins. Keys: combo_step, origin, direction, reach, arc_deg, speed (clip playing speed), strike_in (seconds to its contact), length (seconds the swing takes), rhythm_gap (game seconds from the end of the last swing to this one, -1 when that one was cut or there was none), rushed (an attack press before this swing came too early and was dropped)
signal commander_swing_struck(combo_step: int, direction: Vector3)  # Commander -> passive cards: the blade of a plain swing lands, hit or miss, once per swing after its damage; a swing cut before that never sends it
signal commander_sword_hit(combo_step: int, direction: Vector3, targets: Array)  # Commander -> skills: a plain swing hit at least one enemy, once per swing after the damage; targets are the Enemy nodes hit, nearest first, still valid
signal card_steps_changed(card_id: StringName, steps: int, most: int, time_share: float, color: Color)  # Passive cards -> HUD: the steps a passive card has gathered over the commander's head; time_share of the time it keeps them is left (-1: it keeps them); most 0 once the card is gone
signal enemy_guard_broken(target: Node3D)  # Enemy -> passive cards: a hit with DamageInfo.guard_break took its shield, ward or invulnerable spell away
signal commander_dodged(origin: Vector3, direction: Vector3)  # Commander -> skills: a dodge starts at origin and runs along direction
signal commander_hit_landed(target: Node3D, info: DamageInfo)  # Commander -> passive cards: a sword, skill or passive hit of the commander took HP off an enemy, once per hit, after the damage (the target may be dead)
signal phantom_echo_scheduled(combo_step: int, direction: Vector3, start_in: float, speed: float, reach: float, arc_deg: float)  # Phantom Echo -> VFX: the phantom plays that swing start_in seconds from now
signal skill_moment(skill_id: StringName, moment: StringName, point: Vector3)  # skill logic -> audio: a point inside a skill's run, &"launch" (a shot leaves) or &"hit" (a shot touches an enemy)
signal skill_cast_interrupted(skill_id: StringName)  # Commander -> VFX, skill logic: a gathering skill was cut during its cast; its effect goes at once
signal skill_release_requested(skill_id: StringName)  # Commander -> VFX, skill logic: a click cut a held skill short (Blade Rain's swords fly off)
#------------------------------------------------------#


#------------------Warning, sfx, audio, tutorial,...------------------#
signal camera_frame_changed(frame: StringName)  # FRONTLINE | OVERVIEW | BOSS_INTRO | HAZARD_TRIAL
signal camera_view_changed(view: StringName)  # CameraRig -> Commander: TOP_DOWN | THIRD_PERSON, the camera that shows the game
signal alert_requested(tier: int, key: StringName, params: Dictionary)  # tier 1 | 2 | 3; key = locale key
signal screen_shake_requested(intensity: float, source: StringName)
signal camera_kick_requested(push: Vector3)  # heavy boss blows -> CameraRig: metres the view is shoved in the world, it springs back
signal camera_pull_back_requested(height: float, rise: float, time: float)  # a last blow -> CameraRig: shows at least height metres from top to bottom with the middle rise metres higher, within time seconds; height 0 goes back
signal sfx_requested(sound_id: StringName, position: Vector3, priority: int)
signal duck_requested(amount_db: float, duration: float)
signal tutorial_step_completed(step_id: StringName)
signal tutorial_completed  # emitted when tutorial_done flag is saved
#------------------------------------------------------#

#-----------------------Weapons and Hazard Trial-----------------------#
signal weapon_gained(weapon_id: StringName)  # RunState -> UI, HUD
signal sword_dropped(weapon_id: StringName)  # RunState -> SwordDropManager: a sword goes into the ground, thrown by the boss that just fell
signal sword_landed(weapon_id: StringName, position: Vector3)  # SwordDropManager -> HUD: it stands in the ground, to be pulled out by walking up to it
signal sword_drawn(weapon_id: StringName)  # SwordDropManager -> HUD: the commander has pulled it out and the scene of it is over
signal weapons_lent(owned: Array[StringName])  # RunState -> HUD: the training room's weapons, without a gain
signal hazard_trial_entered(wave_index: int, enemy_types: Array)  # Wave -> UI, Camera, Combat. enemy_types: the boss id
signal hazard_trial_crossing_started(origin: Vector3)  # Trial -> Camera: hold the view and capture the arena
signal hazard_trial_crossing_cancelled  # Trial -> Camera: entry was interrupted before the transfer
signal hazard_trial_crossing_finished  # Camera -> UI: the world reveal is done
signal hazard_trial_intro_finished  # Trial -> Camera: the pillars are up, the fight starts
signal hazard_trial_exited(reason: StringName, kills: int, gold: int, xp: float, mithril: int)  # reason: BOSS_DIED | HERO_DIED | RUN_ENDED; the numbers stay 0 (the boss pays on the arena)
signal hazard_event_rolled(wave_index: int, active: bool)  # Wave -> UI: whether this boss wave can pull the fight into the Hazard room
signal hazard_pillar_charging(order: int, charge_time: float)  # Hazard -> UI, Audio: pillar `order` (1-based) charges its beam
signal hazard_pillar_fired(order: int, hit: bool)  # Hazard -> UI, Audio
signal hazard_pillar_broken(order: int)  # Hazard -> UI, Audio: the right pillar was cut
signal hazard_pillar_wrong_hit(order: int)  # Hazard -> UI, Audio: a pillar cut out of order, nothing breaks
signal hazard_pillars_cleared  # Hazard -> UI, Audio: all pillars broken, the boss loses HP and is stunned
#------------------------------------------------------#

#-----------------------Town and revive-----------------------#
signal town_gate_requested  # UI (the gate key) -> Player: walk through the gate, checked again there
## A stall of the fortress quarter was asked for: SHOP or SMITHY.
signal town_stall_requested(id: StringName)
signal supplies_changed(potions: int, scrolls: int)  # Player -> HUD: carried shop items
signal scroll_cast_changed(seconds_left: float)  # Player -> HUD: 0 when the cast ended or broke
signal town_state_changed(inside: bool)  # Player -> UI, Camera, Combat
signal revive_countdown_changed(seconds_left: float)  # Player -> UI: sent at the fall and on each whole second
signal scroll_travel_arrived  # Player -> VFX: the scroll cast finished and the commander is in the quarter
signal potion_used  # Player -> VFX: a potion was drunk
signal revive_buff_pick_requested(buff_id: StringName)  # UI -> Player: NORMAL | BOSS | ARMOR
signal revive_buff_picked(buff_id: StringName)  # Player -> UI: chosen, or rolled when time ran out
signal revive_buff_changed(buff_id: StringName, seconds_left: float, running: bool)  # Player -> HUD; empty id: no buff
signal commander_revived  # Player -> UI
#------------------------------------------------------#

#-----------------------Progression-----------------------#
## A zero to_next means the run's level cap has been reached.
signal xp_changed(xp: float, level: int, to_next: float, pending_picks: int)
signal xp_gained(amount: float, from_commander: bool)  # XpTracker -> HUD XP bar: one kill's XP and whether the commander hit it, sent before xp_changed
signal level_up(new_level: int, pending_picks: int)
signal reward_offer_requested  # UI -> RewardService: ask for the next offer (re-sends the open one)
signal reward_offered(cards: Array, rerolls_left: int)  # RewardService -> UI
signal reward_reroll_requested  # UI -> RewardService: pay the reroll price (or use the free reroll) for three new cards
signal reward_swap_requested(card_id: StringName, slot_index: int)  # UI -> RewardService: take a card of the offer into slot_index of its full slot group, pushing that skill out
signal skill_swapped(card_id: StringName, slot_index: int)  # RewardService -> SkillRunner: a card took this active slot from a held skill (after skill_removed and skill_granted, before reward_picked); the slot waits max(time left of the old skill, full cooldown of the new one)
signal reward_odds_changed(odds: PackedFloat32Array)  # RewardService -> UI: odds of C, B, A, S in percent at the commander level
signal reward_reroll_price_changed(price: int)  # RewardService -> UI: what the next reroll costs, 0 while the free reroll is left
signal skill_slots_changed(active: Array, passive: Array, levels: Dictionary)  # Player & Combat -> HUD; levels: id -> level of each skill in a slot
signal skill_tiers_changed(tiers: Dictionary)  # RewardService -> HUD, just before skill_slots_changed; tiers: id -> rarity tier (RewardConfig.Tier) of each skill in a slot, for the ring colour
#------------------------------------------------------#

@warning_ignore_restore("unused_signal")
