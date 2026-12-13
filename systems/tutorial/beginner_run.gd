class_name BeginnerRun
extends Node
## The beginner run: the first run of a new account is a real run, recorded like any other, whose
## waves 1 to BeginnerData.last_wave are guided. Wave 1 has its own units and no clock, the others are
## the real waves with a thinner boss, and the steps of BeginnerSteps teach the game while they are
## played. Leaving town after the repair finishes the opening for future runs. The current run
## keeps its guided waves and their rewards until the first boss is defeated.
## A step is done when the game shows it is, however the player got there, so one done early is
## passed at once. The guide cannot be skipped.
## The lessons that wait for something to happen (BeginnerSteps.LATE_LESSONS) come once per account:
## one the beginner run never came to stays open, and shows up in a later run when its time comes.

signal step_changed(step: StringName)
## The card shown over the step around the first fall: BeginnerSteps.REVIVE_* or empty.
signal overlay_changed(overlay: StringName)

## The player tried the shut gate while the scroll is taught.
signal gate_tried

const GROUP := &"beginner_run"
const ACTION_REST := 1.0
const COMBAT_REST := 2.0
const SUPPLY_FLIGHT_TIME := 0.95
const HEALTH_FOCUS := 2.0
## Real seconds between two answers to a try at the shut gate.
const TRY_COOLDOWN := 2.0
## Real seconds the card about the waiting buff stays before the boss weapon may take its place.
const BUFF_READ := 5.0
## Real seconds the weapon lessons wait for the boss weapon before they are passed over.
const WEAPON_WAIT := 1.0
## From this wave on the speed button always works.
const SPEED_FROM_WAVE := 3
## Key of a late lesson among the guide pages the account has seen.
const SEEN_KEY := "beginner/%s"

@export var wave_manager: WaveManager
@export var run_state: RunState
@export var stage: BeginnerStage
@export var data: BeginnerData

var step: StringName = BeginnerSteps.OFF
var overlay: StringName = BeginnerSteps.OFF

## The guided waves are over: they ran to their end, or the account is past them. Only
## the late lessons are left.
var practice: StringName = &""
var notice: StringName = &""
var preparing_hazard := false
var _prompt_at := 0.0
var _show_health_until := INF
var _repair_prompt_at := INF
var _cast_finished := INF
var _pulled_siege := false
var _smithy_at := INF
var _drink_again_at := INF
var _combat_free := false
var _combat_resume_at := INF
var _drawer_opened := false
var _stock_given := false
var _enter_hazard := false
var _is_over := false
## The run ended: no late lesson comes either.
var _is_gone := false
## The step a lesson in the fight goes back to.
var _back: StringName = BeginnerSteps.OFF
## Whether the scene of the step that runs has played to its end.
var _scene_over := false
var _walked := 0.0
var _last_position := Vector3.INF
var _dashed := false
var _drunk := 0
var _cast := false
var _repaired := false
## The character panel was opened and shut again.
var _character_read := false
var _arrived := false
var _weapon: StringName = &""
var _striker: Enemy
## The slots of the guided placements, in order.
var _slots: Array[Slot] = []
var _fell_once := false
var _buff_told := false
var _buff_told_at := INF
var _pick_at := INF
## When the last guided wave was cleared, in pausable real time.
var _cleared_at := INF
var _was_at_gate := false
var _tried_at := -INF
## The player knows the speed button.
var _speed_told := false
## Units wave 1 began with.
var _wave_size := 0
## The next wave can be called early.
var _can_call := false
## When the word about that goes, in pausable real time.
var _call_until := INF
## A card was taken since the lesson that runs began.
var _picked := false
## The choice of the skill to give up is on screen.
var _swapping := false


func _enter_tree() -> void:
	# Before the wave manager is ready: it builds wave 1 from its script there.
	if not run_state.is_beginner:
		return
	wave_manager.wave_script = WaveScript.merged(data.wave_script, wave_manager.wave_script, data.own_waves)
	wave_manager.guided_last_wave = data.own_waves
	wave_manager.guided_boss_wave = data.last_wave
	wave_manager.guided_boss_hp_mult = data.boss_hp_mult
	wave_manager.clock_held = true
	if run_state.is_tutorial and RunLoader.lesson == &"combat":
		wave_manager.practice_combat = true
		wave_manager.wave_script = preload("res://data/waves/practice_combat.tres")
		wave_manager.guided_last_wave = 3
		wave_manager.guided_boss_wave = 3
		wave_manager.guided_boss_hp_mult = 1.0


func _ready() -> void:
	set_process(false)
	stage.data = data
	if run_state.is_tutorial and run_state.is_beginner:
		practice = RunLoader.lesson
	if not run_state.is_beginner and not run_state.has_late_lessons:
		return
	add_to_group(GROUP)
	if run_state.is_beginner:
		wave_manager.hazard_trial.guided_wave = data.last_wave
	_is_over = not run_state.is_beginner
	# After the commander and the cards have reset themselves on the same signal.
	EventBus.run_started.connect(_begin, CONNECT_DEFERRED)
	EventBus.run_ended.connect(_stop.unbind(2))
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.weapon_gained.connect(_on_weapon_gained)
	EventBus.time_scale_changed.connect(_on_time_scale_changed)
	EventBus.potion_used.connect(func() -> void: _drunk += 1)
	EventBus.skill_cast.connect(func(_id: StringName, _slot: int, _level: int, _at: Vector3, _radius: float) -> void: _cast = true)
	EventBus.fortress_repaired.connect(func(_amount: int, _left: int) -> void: _repaired = true)
	EventBus.scroll_travel_arrived.connect(func() -> void: _arrived = true)
	EventBus.commander_died.connect(_on_commander_died)
	EventBus.revive_buff_picked.connect(_on_buff_picked)
	EventBus.commander_revived.connect(_on_commander_revived)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.next_wave_available_changed.connect(func(available: bool) -> void: _can_call = available)


func is_active() -> bool:
	return step != BeginnerSteps.OFF or overlay != BeginnerSteps.OFF


## True once only the late lessons are left, in this run or from its start.
func is_late() -> bool:
	return _is_over


## The current step owns the delay. Completing it early cancels its pending prompt.
func prompt_pending() -> bool:
	return overlay == BeginnerSteps.OFF and TimeManager.pausable_real_time < _prompt_at


func waiting_for_health_focus() -> bool:
	return step == BeginnerSteps.FULL_HP and practice.is_empty() and TimeManager.pausable_real_time < _show_health_until - HEALTH_FOCUS


func battle_cry_spent() -> bool:
	return step == BeginnerSteps.TAUNT and (_pulled_siege or stage.commander().get(&"_battle_cry_cd_timer") > 0.0)


func allows(action: StringName) -> bool:
	if practice.is_empty() and action == &"dodge" and step != BeginnerSteps.OFF and BeginnerSteps.is_before(step, BeginnerSteps.DASH):
		return false
	if step == BeginnerSteps.FULL_HP and practice.is_empty() and action == &"interact":
		return TownStallPanel.is_any_open(get_tree())
	if practice == &"trade" and step == BeginnerSteps.DRINK and action == &"use_potion" and _drunk > 0:
		return false
	if practice == &"combat" and stage.town().in_town and action == &"interact":
		return true
	if step == BeginnerSteps.TAUNT and _pulled_siege and action in [&"attack", &"battle_cry", &"dodge"]:
		return false
	if step == BeginnerSteps.CAST and practice.is_empty() and action in BeginnerSteps.HELD:
		return action in BeginnerSteps._SKILLS
	if practice == &"skills" and step == BeginnerSteps.CAST and _cast and action in BeginnerSteps._SKILLS:
		return false
	return BeginnerSteps.allows(step, action)


func holds_clicks() -> bool:
	if practice == &"trade" and step == BeginnerSteps.SMITHY:
		return true
	return overlay == BeginnerSteps.OFF and BeginnerSteps.CLICKS_HELD.has(step) and not waiting_for_health_focus()


## The weapon the guided boss left, empty before that.
func get_boss_weapon() -> StringName:
	return _weapon


## True once this account has reached the checkpoint for a lesson.
static func is_learned(lesson: StringName) -> bool:
	return SaveManager.has_seen_guide_page(SEEN_KEY % lesson)


static func _mark_learned(lesson: StringName) -> void:
	if RunLoader.lesson in RunLoader.PRACTICE:
		return
	SaveManager.mark_guide_page_seen(SEEN_KEY % lesson, lesson == BeginnerSteps.LESSON_BASICS)


## True while something is being explained, or is about to be: nothing else may come up over it.
func is_busy() -> bool:
	return overlay != BeginnerSteps.OFF or _pick_at != INF or (step != BeginnerSteps.OFF and step != BeginnerSteps.FREE)


## True when the guide of the tree is busy explaining.
static func is_explaining(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and run.is_busy()


static func find(tree: SceneTree) -> BeginnerRun:
	return tree.get_first_node_in_group(GROUP) as BeginnerRun


## True when the guide of the tree holds the action back.
static func holds(tree: SceneTree, action: StringName) -> bool:
	var run := find(tree)
	return run != null and not run.allows(action)


## The reward drawer stays shut until the card steps, and after them until the player is on their own.
static func holds_drawer(tree: SceneTree) -> bool:
	var run := find(tree)
	if run == null or run._is_over:
		return false
	if run.practice == &"hazard":
		return run._enter_hazard
	if run._combat_free:
		return false
	if run.practice in [&"skills", &"combat"]:
		return run.step not in BeginnerSteps.CARD_STEPS and run.step not in [BeginnerSteps.CARD_MORE, BeginnerSteps.SWAP_AGAIN,
				BeginnerSteps.SWAP_PICK, BeginnerSteps.CLOSE_CARDS]
	if not run.is_active():
		return true
	return BeginnerSteps.is_before(run.step, BeginnerSteps.FREE) and not BeginnerSteps.CARD_STEPS.has(run.step)


## True while the guide leads from step to step, until the player is on their own in wave 2. Nothing
## else asks for their attention then.
static func is_leading(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and not run._is_over and run.is_active() and BeginnerSteps.is_before(run.step, BeginnerSteps.FREE)


## True for a card the lesson in the fight does not ask for.
static func refuses_card(tree: SceneTree, card: Dictionary) -> bool:
	var run := find(tree)
	return run != null and run.sells_one_card() and not run.wants_card(card)


## The reroll would spend the gold the lesson needs.
static func refuses_reroll(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and run.sells_one_card()


## The drawer tells this as it asks for the skill a card takes the place of.
static func notice_swap_open(tree: SceneTree, card: Dictionary) -> void:
	var run := find(tree)
	if run == null:
		return
	run._swapping = true
	if run.practice != &"":
		return
	if card.get("kind") == &"ACTIVE" and not is_learned(BeginnerSteps.LESSON_SWAP) and run._can_teach():
		_mark_learned(BeginnerSteps.LESSON_SWAP)
		run._start_aside(BeginnerSteps.SWAP_PICK)


static func notice_swap_shut(tree: SceneTree) -> void:
	var run := find(tree)
	if run != null:
		run._swapping = false


## Runs before the HUD and the commander read the key, so a held back key never reaches them.
func _input(event: InputEvent) -> void:
	if TimeManager.is_paused or not is_active() or event is InputEventMouse:
		return
	# Take the first key-down after the prompt, before GUI focus can consume it.
	if practice == &"combat" and step == BeginnerSteps.TAP_SWAP and event.is_action_pressed(WeaponSwap.ACTION):
		get_viewport().set_input_as_handled()
		(stage.commander().get_node(^"WeaponSwap") as WeaponSwap).press()
		return
	var lock_view := step in [BeginnerSteps.WATCH_WAVE1, BeginnerSteps.WATCH_WAVE2, BeginnerSteps.COUNTDOWN2] \
			or (practice == &"combat" and step == BeginnerSteps.COUNTDOWN)
	if lock_view and event is InputEventKey and event.pressed:
		var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
		if rig != null and event.physical_keycode == rig.view_toggle_key:
			get_viewport().set_input_as_handled()
			return
	if step == BeginnerSteps.READ_SCROLL and event.is_action_pressed(&"interact") and stage.town().is_near_gate():
		_try_gate()
	if step == BeginnerSteps.DASH and stage.is_fight_frozen() and event.is_action_pressed(&"dodge"):
		# The commander stood still with the rest, so the key is handed to it once it moves again.
		get_viewport().set_input_as_handled()
		stage.unfreeze()
		stage.commander().get(&"_cmd_input").register_press(&"dodge")
		return
	# A key let go always gets through, so nothing it started stays on.
	for action in BeginnerSteps.HELD:
		if event.is_action_pressed(action, true) and not allows(action):
			get_viewport().set_input_as_handled()
			return


## Replays take the same steps and completion checks as the run, with the prerequisites
## of the selected chapter supplied here instead of playing the preceding waves.
func _begin_practice() -> void:
	stage.protect()
	set_process(true)
	match practice:
		&"trade":
			stage.put_in_town()
			_go(BeginnerSteps.BUY_POTIONS)
		&"skills":
			# The upgrade card needs a live arrow tower for the same camera shot as the run.
			stage.builds().build(stage.guided_slots()[0].slot_id, &"arrow")
			_announce(&"afford")
		&"combat":
			var hp := stage.fortress().health
			hp.min_hp = hp.max_hp
			stage.put_in_town()
			stage.hold_gate(true)
			_slots = stage.guided_slots()
			_go(BeginnerSteps.BUILD_ARROW)
		&"hazard":
			stage.drop_limits()
			EventBus.hazard_trial_exited.connect(_on_practice_exit)
			wave_manager.hazard_trial.practice_retry_enabled = true
			wave_manager.hazard_trial.practice_failed.connect(_announce.bind(&"retry"))
			stage.rewards().free_practice = true
			stage.rewards().refresh_offer()
			_picked = false
			preparing_hazard = true
			_announce(&"prepare")


func _start_challenge() -> void:
	preparing_hazard = false
	_enter_hazard = true
	stage.town().leave()
	stage.hold_gate(true)
	# The boss appears in the player's view for the intro, without a wave of escorts.
	var distance := minf(4.0, GameConfig.hazard_trigger_range * 0.75)
	wave_manager.hazard_practice_spawn = stage.commander().global_position + stage.fortress().global_basis.x.normalized() * distance
	wave_manager.current_wave = data.last_wave
	wave_manager.start_prep()
	wave_manager.start_guided_wave()


## A practice notice owns the transition until the player acknowledges it.
func _announce(id: StringName) -> void:
	notice = id
	step = BeginnerSteps.OFF
	step_changed.emit(step)


func acknowledge_notice() -> void:
	var id := notice
	notice = &""
	match id:
		&"mithril":
			_go(BeginnerSteps.PARTIAL_DAMAGE)
		&"afford":
			# Keep the castable opening hand, then reuse the real upgrade and passive offers.
			var offers := data.card_offers.duplicate()
			offers[0] = {"cards": [&"sword_wave", &"firebomb", &"blade_rain"]}
			stage.rewards().start_guided_offers(offers)
			stage.ensure_gold(_all_cards_price())
			_go(BeginnerSteps.CARD_RISE)
		&"gold":
			stage.gold().add(10000, true, false)
			_go(BeginnerSteps.CARD_RISE)
		&"stock":
			_go(BeginnerSteps.SUPPLY_FLIGHT)
		&"new_weapon":
			_go(BeginnerSteps.WEAPON_ARRIVAL)
		&"retry":
			stage.ready_skills()
			stage.ready_battle_cry()
			wave_manager.hazard_trial.retry_practice()
		&"done":
			RunLoader.lesson_to_lobby = true
			run_state.end_run(GameState.TUTORIAL_DONE)


## In a live run the blue arrow guides purchases without locking the other stall.
func guides_to_shop() -> bool:
	return practice.is_empty() and step in [BeginnerSteps.BUY_POTIONS, BeginnerSteps.BUY_SCROLL, BeginnerSteps.FULL_REPAIR]


func market_target() -> StringName:
	if practice != &"trade":
		return TownArea.STALL_NONE
	if step in [BeginnerSteps.VISIT_SMITHY, BeginnerSteps.WEAPON_ARRIVAL, BeginnerSteps.SMITHY, BeginnerSteps.SMITHY_DONE]:
		return TownArea.STALL_SMITHY
	if step in [BeginnerSteps.BUY_POTIONS, BeginnerSteps.BUY_SCROLL, BeginnerSteps.FULL_REPAIR]:
		return TownArea.STALL_SHOP
	return TownArea.STALL_NONE


func allows_stall(id: StringName) -> bool:
	return practice != &"trade" or id == market_target()


func _offer_skill(ids: Array[StringName]) -> void:
	stage.rewards().start_guided_offers([{"cards": ids}])
	stage.ensure_gold(_card_price())


func _on_practice_exit(result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	if result == HazardTrial.BOSS_DIED:
		_finish_practice.call_deferred()


func _finish_practice() -> void:
	if _is_gone:
		return
	if practice == &"skills":
		SaveManager.mark_lesson_done(practice)
	_announce(&"done")


func _advance_practice() -> bool:
	match [practice, step]:
		[&"trade", BeginnerSteps.BUY_SCROLL]:
			_go(BeginnerSteps.DRINK)
		[&"trade", BeginnerSteps.DRINK]:
			_drink_again_at = TimeManager.pausable_real_time + 1.0
			_go(BeginnerSteps.DRINK_PAUSE)
		[&"trade", BeginnerSteps.DRINK_PAUSE]:
			_go(BeginnerSteps.SECOND_DRINK)
		[&"trade", BeginnerSteps.SECOND_DRINK]:
			stage.town().leave()
			_go(BeginnerSteps.READ_SCROLL)
		[&"trade", BeginnerSteps.READ_SCROLL]:
			stage.free_roam()
			_go(BeginnerSteps.WALL_DAMAGE)
		[&"trade", BeginnerSteps.WALL_DAMAGE]:
			_go(BeginnerSteps.FULL_REPAIR)
		[&"trade", BeginnerSteps.FULL_HP]:
			_announce(&"mithril")
		[&"trade", BeginnerSteps.PARTIAL_DAMAGE]:
			_go(BeginnerSteps.REPAIR)
		[&"trade", BeginnerSteps.REPAIR]:
			_go(BeginnerSteps.REPAIR_RESULT)
		[&"trade", BeginnerSteps.REPAIR_RESULT]:
			_go(BeginnerSteps.VISIT_SMITHY)
		[&"trade", BeginnerSteps.VISIT_SMITHY]:
			_weapon = TutorialService.REPAIR_WEAPON
			run_state.grant_weapon(_weapon)
			run_state.set_weapon_durability(_weapon, data.weapon_durability)
			if run_state.equipped_weapon == _weapon:
				run_state.reset_weapon_change()
			stage.ensure_mithril(run_state.repair_full_cost(_weapon))
			_go(BeginnerSteps.WEAPON_ARRIVAL)
		[&"trade", BeginnerSteps.WEAPON_ARRIVAL]:
			_go(BeginnerSteps.SMITHY)
		[&"trade", BeginnerSteps.SMITHY]:
			_smithy_at = TimeManager.pausable_real_time + 2.0
			_go(BeginnerSteps.SMITHY_DONE)
		[&"trade", BeginnerSteps.SMITHY_DONE]:
			_finish_practice()
		[&"combat", BeginnerSteps.LURE_APPROACH]:
			_go(BeginnerSteps.LURE)
		[&"combat", BeginnerSteps.LURE]:
			_go(BeginnerSteps.LURE_WAIT)
		[&"combat", BeginnerSteps.LURE_WAIT]:
			stage.defeat_lure()
			_go(BeginnerSteps.LURE_CLEAR)
		[&"combat", BeginnerSteps.LURE_CLEAR]:
			_go(BeginnerSteps.COUNTDOWN)
		[&"combat", BeginnerSteps.ATTACK]:
			wave_manager.clock_held = true
			_announce(&"gold")
		[&"combat", BeginnerSteps.CARD_RISE]:
			_go(BeginnerSteps.CLOSE_CARDS)
		[&"combat", BeginnerSteps.SUPPLY_FLIGHT]:
			stage.supplies().give_practice_supplies()
			_go(BeginnerSteps.SUPPLY_REST)
		[&"combat", BeginnerSteps.SUPPLY_REST]:
			_weapon = TutorialService.REPAIR_WEAPON
			run_state.grant_weapon(_weapon)
			_announce(&"new_weapon")
		[&"combat", BeginnerSteps.WEAPON_ARRIVAL]:
			_go(BeginnerSteps.WHEEL_SWAP)
		[&"combat", BeginnerSteps.TAP_SWAP]:
			stage.teach_swap(&"")
			_combat_free = true
			step = BeginnerSteps.OFF
			step_changed.emit(step)
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(5.0)
		[&"combat", BeginnerSteps.CLOSE_CARDS]:
			_combat_free = true
			step = BeginnerSteps.OFF
			step_changed.emit(step)
			wave_manager.clock_held = false
			wave_manager.start_guided_wave()
		[&"skills", BeginnerSteps.CARD_MORE]:
			_go(BeginnerSteps.CARD_TOWER)
		[&"skills", BeginnerSteps.CHARACTER]:
			_go(BeginnerSteps.CAST)
		[&"skills", BeginnerSteps.CAST]:
			var rewards := stage.rewards()
			rewards.grant(rewards.find_card_data(&"whirlwind"), 1)
			rewards.grant(rewards.find_card_data(&"ground_pound"), 2)
			_offer_skill([&"sky_blade", &"blade_tempest", &"gravity_well"])
			_picked = false
			_go(BeginnerSteps.SWAP_AGAIN)
		[&"skills", BeginnerSteps.SWAP_AGAIN]:
			_go(BeginnerSteps.SWAP_PICK)
		[&"skills", BeginnerSteps.SWAP_PICK]:
			if _picked:
				_finish_practice()
			else:
				_go(BeginnerSteps.SWAP_AGAIN)
		_:
			return false
	return true


func _begin() -> void:
	if not run_state.is_beginner:
		_wait_for_lessons()
		return
	if practice != &"":
		_begin_practice()
		return
	stage.put_in_town()
	stage.protect()
	stage.weaken_hero()
	_slots = stage.guided_slots()
	# A tower built before its step is the right one too.
	stage.builds().guide_placement(_slots[0].slot_id, BeginnerSteps.BUILDS[BeginnerSteps.BUILD_ARROW])
	_go(BeginnerSteps.MOVE)
	set_process(true)


func _process(_delta: float) -> void:
	if _combat_free and wave_manager.wave_state == Enums.WaveState.PREP and notice == &"":
		if wave_manager.waves_cleared == 2 and not _stock_given:
			wave_manager.clock_held = true
			_combat_free = false
			_stock_given = true
			_announce(&"stock")
			return
		if wave_manager.waves_cleared >= 3:
			if TimeManager.pausable_real_time - _cleared_at >= 2.0:
				_finish_practice()
			return
	# The player may keep picking free cards until they close the drawer.
	if preparing_hazard and _picked and not TimeManager.is_paused:
		var drawer := get_tree().get_first_node_in_group(&"reward_drawer") as RewardTray
		if drawer != null and not drawer.opened:
			_start_challenge()
	if _enter_hazard:
		var trial := wave_manager.hazard_trial
		if trial.is_active():
			_enter_hazard = false
		elif wave_manager.wave_state == Enums.WaveState.BOSS_COMBAT and trial.forced_entry_refusal() == &"":
			trial.force_entry()
	_watch_commander()
	if step == BeginnerSteps.READ_SCROLL:
		# Walking up to it counts as a try too: a phone shows no button for a gate that is shut.
		var at_gate := stage.town().is_near_gate()
		if at_gate and not _was_at_gate:
			_try_gate()
		_was_at_gate = at_gate
	if TimeManager.pausable_real_time >= _pick_at:
		_pick_at = INF
		_explain_first_pick()
	if step in [BeginnerSteps.BUY_POTIONS, BeginnerSteps.BUY_SCROLL, BeginnerSteps.FULL_REPAIR]:
		# Whatever else was bought meanwhile, the rest of the list stays within reach.
		stage.ensure_gold(_shopping_price())
	if step == BeginnerSteps.SMITHY:
		# Mithril also pays the Fortress repair, so it may be spent before the weapon is mended.
		stage.ensure_mithril(run_state.repair_full_cost(_weapon))
	_look_for_lesson()
	while step != BeginnerSteps.OFF and _is_done():
		if practice != &"" and _advance_practice():
			return
		var next := _next_step()
		if BeginnerSteps.ASIDES.has(step) and not BeginnerSteps.ASIDES.has(next):
			_end_aside()
		else:
			_go(next)


#region Lessons in the fight
## After the guided waves only the late lessons are left to watch for.
func _wait_for_lessons() -> void:
	# The lesson about changing weapons needs the first boss weapon in the pack.
	run_state.equips_boss_drop = is_learned(BeginnerSteps.LESSON_WEAPON)
	set_process(not BeginnerSteps.LATE_LESSONS.all(is_learned))


## True while the player is on their own in a fight that can be stopped.
func _can_teach() -> bool:
	var hero := stage.commander()
	if _is_gone or is_busy() or (step != BeginnerSteps.FREE and not (step == BeginnerSteps.OFF and _is_over)):
		return false
	return hero != null and not hero.get(&"is_dead") and not hero.call(&"is_in_hazard_room") \
			and wave_manager.wave_state != Enums.WaveState.BOSS_INTRO and not TimeManager.is_paused


func _look_for_lesson() -> void:
	if practice != &"":
		return
	if step == BeginnerSteps.ATTACK and _is_speed_due():
		# The fight goes on: the enemies are still far.
		_back = step
		_go(BeginnerSteps.SPEED_UP)
		return
	if not _can_teach():
		return
	if step == BeginnerSteps.OFF and _weapon != &"" and wave_manager.wave_state == Enums.WaveState.PREP \
			and not is_learned(BeginnerSteps.LESSON_WEAPON):
		_go(BeginnerSteps.WHEEL_SWAP)


## The first units of wave 1 are dead and the rest are still far away.
func _is_speed_due() -> bool:
	if _speed_told or overlay != BeginnerSteps.OFF or wave_manager.wave_state != Enums.WaveState.COMBAT:
		return false
	var foes := stage.living_enemies()
	if foes.is_empty() or foes.size() + wave_manager.spawn_queue.size() >= _wave_size:
		return false
	return stage.nearest_enemy_distance() > data.speed_up_from


## The speed button works where it is taught and while the player is on their own.
func _allows_speed() -> bool:
	return _is_over or wave_manager.current_wave >= SPEED_FROM_WAVE or step == BeginnerSteps.FREE \
			or BeginnerSteps.ASIDES.has(step) or (step == BeginnerSteps.ATTACK and _speed_told)


func _start_aside(lesson: StringName) -> void:
	_back = step
	stage.freeze_fight()
	_go(lesson)


func _end_aside() -> void:
	stage.unfreeze()
	step = _back
	step_changed.emit(step)


## True while the drawer sells only what a lesson in the fight asks for.
func sells_one_card() -> bool:
	return step == BeginnerSteps.CARD_MORE or step == BeginnerSteps.SWAP_AGAIN


func wants_card(card: Dictionary) -> bool:
	return _is_skill_for(card, step == BeginnerSteps.SWAP_AGAIN)


## An active skill the gold pays for, that takes the place of a held one or does not.
func _is_skill_for(card: Dictionary, swaps: bool) -> bool:
	return card.get("kind") == &"ACTIVE" and bool(card.get("needs_slot", false)) == swaps \
			and int(card.get("price", 0)) <= stage.gold().gold


func _has_card(swaps: bool) -> bool:
	return stage.rewards().get_current_offer().any(_is_skill_for.bind(swaps))


func _on_reward_picked(_id: StringName, _kind: StringName, _level: int) -> void:
	_picked = true
#endregion


## Nothing about a fall is left to say, or it was up long enough to be read.
func _is_fall_told() -> bool:
	if stage.commander().get(&"is_dead") or _pick_at != INF:
		return false
	if overlay == BeginnerSteps.REVIVE_BUFF:
		return TimeManager.pausable_real_time - _buff_told_at >= BUFF_READ
	return overlay == BeginnerSteps.OFF


func _try_gate() -> void:
	if TimeManager.pausable_real_time - _tried_at < TRY_COOLDOWN:
		return
	_tried_at = TimeManager.pausable_real_time
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"hud.town.locked", {})
	gate_tried.emit()


func _watch_commander() -> void:
	var hero := stage.commander()
	if hero == null:
		return
	if step == BeginnerSteps.MOVE and _last_position.is_finite():
		_walked += hero.global_position.distance_to(_last_position)
	_last_position = hero.global_position
	if step == BeginnerSteps.CAST and stage.is_fight_frozen() and not _cast and not TimeManager.is_paused:
		hero.poll_frozen_skill()
	# Only the dodge the lesson asks for, once the fight moves again.
	if step == BeginnerSteps.DASH and not stage.is_fight_frozen() and bool(hero.get(&"is_dodging")):
		_dashed = true


func _next_step() -> StringName:
	if practice == &"combat":
		match step:
			BeginnerSteps.LEAVE_TOWN:
				var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
				if not PhoneInput.enabled and rig != null and rig.corridor_chase != null:
					return BeginnerSteps.VIEW
				return BeginnerSteps.LURE_APPROACH
			BeginnerSteps.VIEW:
				return BeginnerSteps.VIEW_BACK
			BeginnerSteps.VIEW_BACK:
				return BeginnerSteps.LURE_APPROACH
	if practice == &"skills" and step == BeginnerSteps.CARD_RISE:
		return BeginnerSteps.CARD_MORE
	if step == BeginnerSteps.SPEED_UP:
		return BeginnerSteps.SPEED_WAIT if TimeManager.get_time_scale() > 1 and not _is_wave_over(1) else _back
	if step == BeginnerSteps.SPEED_WAIT and TimeManager.get_time_scale() > 1 and not _is_wave_over(1):
		return BeginnerSteps.SPEED_DOWN
	if BeginnerSteps.ASIDES.has(step):
		return _back
	if step == BeginnerSteps.REPAIR and not _repaired and not stage.fortress().is_full():
		# Pushed out of range before the repair.
		return BeginnerSteps.GO_REPAIR
	if BeginnerSteps.WAVE2.has(step) and wave_manager.waves_cleared >= 2:
		return BeginnerSteps.FREE
	return BeginnerSteps.next(step)


func _is_wave_over(wave: int) -> bool:
	return wave_manager.waves_cleared >= wave and wave_manager.wave_state == Enums.WaveState.PREP


func supply_flight_progress() -> float:
	return clampf(1.0 - (_combat_resume_at - TimeManager.pausable_real_time) / SUPPLY_FLIGHT_TIME, 0.0, 1.0)


func _is_done() -> bool:
	if BeginnerSteps.WAVE2.has(step) and wave_manager.waves_cleared >= 2:
		return true
	if practice == &"combat" and step in [BeginnerSteps.WHEEL_DONE, BeginnerSteps.LURE_CLEAR,
			BeginnerSteps.SUPPLY_FLIGHT, BeginnerSteps.SUPPLY_REST]:
		return TimeManager.pausable_real_time >= _combat_resume_at
	if BeginnerSteps.SCENES.has(step):
		return _scene_over
	if BeginnerSteps.CARD_STEPS.has(step):
		return stage.rewards().guided_left() < data.card_offers.size() - BeginnerSteps.CARD_STEPS.find(step)
	var in_town := stage.town().in_town
	var bag := stage.supplies()
	match step:
		BeginnerSteps.MOVE:
			return _walked >= data.move_distance
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			return not guided_slot().is_free()
		BeginnerSteps.BUILD_REST:
			return stage.builds().get_placements_left() <= 0
		BeginnerSteps.VIEW, BeginnerSteps.VIEW_BACK:
			var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
			return rig == null or rig.is_third_person() == (step == BeginnerSteps.VIEW)
		BeginnerSteps.LURE_APPROACH:
			return stage.lure_struck
		BeginnerSteps.LURE:
			if stage.is_siege_taunted():
				return true
			# Let the player try again if the area missed all the skeletons.
			if stage.commander().get(&"_battle_cry_active_timer") <= 0.0 and stage.commander().get(&"_battle_cry_cd_timer") > 0.0:
				stage.ready_battle_cry()
			return false
		BeginnerSteps.LURE_WAIT:
			return stage.commander().get(&"_battle_cry_active_timer") <= 0.0
		BeginnerSteps.COUNTDOWN, BeginnerSteps.COUNTDOWN2:
			return wave_manager.wave_state == Enums.WaveState.COMBAT
		BeginnerSteps.LEAVE_TOWN, BeginnerSteps.DEFEND_OUT, BeginnerSteps.LEAVE_AGAIN:
			return not in_town
		BeginnerSteps.WAIT_ENEMY:
			# A swing that comes while the commander dodges misses anyway: the next one is stopped.
			return _is_wave_over(1) or (stage.find_striker() != null and not stage.commander().get(&"is_dodging"))
		BeginnerSteps.DASH:
			return _dashed
		BeginnerSteps.ATTACK:
			return _is_wave_over(1)
		BeginnerSteps.CHARACTER:
			return _character_read
		BeginnerSteps.ENTER_TOWN, BeginnerSteps.LOOT_TOWN:
			return in_town
		BeginnerSteps.BUY_POTIONS:
			return needs(TownSupplies.POTION) == 0
		BeginnerSteps.BUY_SCROLL:
			return needs(TownSupplies.SCROLL) == 0
		BeginnerSteps.CLOSE_CARDS:
			var drawer := get_tree().get_first_node_in_group(&"reward_drawer")
			if drawer == null:
				return false
			if drawer.get(&"opened"):
				_drawer_opened = true
				return false
			return _drawer_opened
		BeginnerSteps.VISIT_SMITHY:
			# Only the smithy can open here. Show its empty inventory before the sword arrives.
			if not TownStallPanel.is_any_open(get_tree()):
				_smithy_at = INF
			elif _smithy_at == INF:
				_smithy_at = TimeManager.pausable_real_time + ACTION_REST
			return TimeManager.pausable_real_time >= _smithy_at
		BeginnerSteps.SMITHY_DONE:
			return TimeManager.pausable_real_time >= _smithy_at
		BeginnerSteps.WEAPON_ARRIVAL:
			var cell := get_tree().get_first_node_in_group(WeaponSwapCell.GROUP) as WeaponSwapCell
			return cell == null or not cell.is_card_shown()
		BeginnerSteps.FULL_HP, BeginnerSteps.REPAIR_RESULT:
			if _show_health_until == INF and not TownStallPanel.is_any_open(get_tree()):
				_show_health_until = TimeManager.pausable_real_time + ACTION_REST + HEALTH_FOCUS
			return TimeManager.pausable_real_time >= _show_health_until
		BeginnerSteps.DRINK_PAUSE:
			return TimeManager.pausable_real_time >= _drink_again_at
		BeginnerSteps.DRINK, BeginnerSteps.SECOND_DRINK:
			if practice == &"trade" and step == BeginnerSteps.DRINK:
				return _drunk >= 1
			return _drunk >= 2 or bag.potions == 0 or stage.hero_health().hp >= stage.hero_health().max_hp
		BeginnerSteps.TAUNT:
			if stage.living_siege().is_empty():
				return true
			# A unit can enter the circle late. Wait for the actual zone to expire.
			_pulled_siege = _pulled_siege or stage.is_siege_taunted()
			return _pulled_siege and stage.commander().can_wait_for_skill()
		BeginnerSteps.CAST:
			if practice == &"skills":
				var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
				if not _cast or stage.commander().get(&"is_using_skill") or (runner != null and runner.is_effect_running(0)):
					return false
				if _cast_finished == INF:
					_cast_finished = TimeManager.pausable_real_time
				return TimeManager.pausable_real_time - _cast_finished >= 2.0
			return _cast or stage.living_siege().is_empty()
		BeginnerSteps.CLEAR_SIEGE:
			if not stage.living_siege().is_empty():
				return false
			if _repair_prompt_at == INF:
				_repair_prompt_at = TimeManager.pausable_real_time + 2.0
			return TimeManager.pausable_real_time >= _repair_prompt_at
		BeginnerSteps.GO_REPAIR:
			return stage.is_on_repair_spot()
		BeginnerSteps.REPAIR:
			if practice == &"trade":
				return _repaired
			return _repaired or stage.fortress().is_full() or not stage.is_on_repair_spot()
		BeginnerSteps.READ_SCROLL:
			# Back in the quarter by a revive does as well.
			return _arrived or in_town or bag.scrolls == 0
		BeginnerSteps.FULL_REPAIR:
			return needs(TownSupplies.FULL_REPAIR) == 0
		BeginnerSteps.FREE:
			# The boss weapon is handed over a moment after the boss falls.
			# The card about a fall goes first.
			return _is_fall_told() and _is_wave_over(data.last_wave) \
					and (_weapon != &"" or TimeManager.pausable_real_time - _cleared_at > WEAPON_WAIT)
		BeginnerSteps.WHEEL_SWAP, BeginnerSteps.TAP_SWAP:
			if practice == &"combat" and step == BeginnerSteps.TAP_SWAP:
				return run_state.equipped_weapon == RunState.BASE_WEAPON
			return _weapon == &"" or run_state.equipped_weapon == _weapon
		BeginnerSteps.SMITHY:
			return run_state.get_durability(_weapon) >= run_state.get_max_durability(_weapon)
		BeginnerSteps.CARD_MORE:
			return _picked or not _has_card(false)
		BeginnerSteps.SPEED_UP:
			return TimeManager.get_time_scale() >= TimeManager.SCALE_MAX or _is_wave_over(1) \
					or stage.nearest_enemy_distance() <= data.speed_down_at
		BeginnerSteps.SPEED_WAIT:
			return _is_wave_over(1) or TimeManager.get_time_scale() == 1 \
					or stage.nearest_enemy_distance() <= data.speed_down_at
		BeginnerSteps.SPEED_DOWN:
			return TimeManager.get_time_scale() == 1
		BeginnerSteps.CALL_WAVE:
			return not _can_call or TimeManager.pausable_real_time >= _call_until
		BeginnerSteps.SWAP_AGAIN:
			return _swapping or _picked or not _has_card(true)
		BeginnerSteps.SWAP_PICK:
			# Cancelling costs nothing and resumes the fight.
			return not _swapping
	return true


## Sets a step up and tells the HUD. The flags it waits for start over here.
func _go(next: StringName) -> void:
	# Credit the lesson board independently. The opening still has just one checkpoint.
	if practice.is_empty() and step == BeginnerSteps.CAST and _cast:
		SaveManager.mark_lesson_done(&"skills")
	# A cleared wave can skip directly to FREE. Only an actual exit completes the opening.
	if step == BeginnerSteps.LEAVE_AGAIN and next == BeginnerSteps.FREE and not stage.town().in_town and practice.is_empty():
		_mark_learned(BeginnerSteps.LESSON_BASICS)
	step = next
	_prompt_at = 0.0
	if practice.is_empty() and step in BeginnerSteps.AFTER_ACTION:
		if step != BeginnerSteps.COUNTDOWN or (not PhoneInput.enabled and data.first_wave_countdown > ACTION_REST):
			_prompt_at = TimeManager.pausable_real_time + ACTION_REST
	_scene_over = false
	if not _allows_speed():
		TimeManager.reset_time_scale()
	match step:
		BeginnerSteps.MOVE:
			stage.hold_gate(true)
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			stage.guide_build(guided_slot(), BeginnerSteps.BUILDS[step])
		BeginnerSteps.BUILD_REST:
			stage.free_build()
		BeginnerSteps.LEAVE_TOWN, BeginnerSteps.DEFEND_OUT, BeginnerSteps.ENTER_TOWN:
			stage.hold_gate(false)
		BeginnerSteps.VIEW:
			stage.hold_gate(true)
			# A selected tower keeps the cursor free for its panel in chase view.
			var selection := get_tree().get_first_node_in_group(&"selection_controller") as SelectionController
			if selection != null:
				selection.clear_selection()
		BeginnerSteps.VIEW_BACK:
			# Give the player a moment in chase view. Only their second toggle ends it.
			_prompt_at = TimeManager.pausable_real_time + 2.0
		BeginnerSteps.LURE_APPROACH:
			stage.hold_gate(true)
			stage.start_lure()
		BeginnerSteps.LURE_CLEAR, BeginnerSteps.SUPPLY_REST:
			_combat_resume_at = TimeManager.pausable_real_time + COMBAT_REST
		BeginnerSteps.SUPPLY_FLIGHT:
			_combat_resume_at = TimeManager.pausable_real_time + SUPPLY_FLIGHT_TIME
		BeginnerSteps.COUNTDOWN:
			# In combat practice the commander must be able to leave town after reviving.
			stage.hold_gate(practice != &"combat")
			if practice == &"combat":
				_wait_for_wave_button()
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(7.0 if practice == &"combat" else data.first_wave_countdown)
		BeginnerSteps.WATCH_WAVE1:
			wave_manager.clock_held = true
			_play_wave(1, data.wave1_glide)
			_wave_size = wave_manager.spawn_queue.size() + stage.living_enemies().size()
		BeginnerSteps.DASH:
			_dashed = false
			if stage.find_striker() != null:
				_striker = stage.find_striker()
				stage.freeze_fight()
		BeginnerSteps.ATTACK:
			# However the dodge came about, the fight never stays stopped.
			stage.unfreeze()
		BeginnerSteps.CARD_RISE:
			if practice.is_empty():
				stage.lower_to_start_hp()
				stage.rewards().start_guided_offers(data.card_offers)
				stage.ensure_gold(_all_cards_price())
			_play_card_rise()
		BeginnerSteps.CARD_TOWER:
			stage.builds().holds_upgrades = true
			stage.ensure_gold(_card_price())
		BeginnerSteps.CARD_PASSIVE:
			stage.ensure_gold(_card_price())
		BeginnerSteps.WATCH_TOWER:
			_play_tower()
		BeginnerSteps.CHARACTER:
			_character_read = false
		BeginnerSteps.BUY_POTIONS:
			stage.hold_gate(true)
		BeginnerSteps.DRINK:
			_drunk = 0
			stage.ready_to_drink()
		BeginnerSteps.WALL_DAMAGE, BeginnerSteps.PARTIAL_DAMAGE:
			_play_wall_damage(data.siege_hp_left if step == BeginnerSteps.WALL_DAMAGE else 0.7)
		BeginnerSteps.WATCH_SIEGE:
			_play_siege()
		BeginnerSteps.FULL_HP, BeginnerSteps.REPAIR_RESULT:
			# In a run the player closes the shop themselves before the bar is highlighted.
			_show_health_until = INF if practice.is_empty() else TimeManager.pausable_real_time + HEALTH_FOCUS
		BeginnerSteps.TAUNT:
			_pulled_siege = false
			stage.hold_gate(true)
			stage.ready_battle_cry()
			stage.harden_siege()
		BeginnerSteps.CAST:
			_cast = false
			stage.ready_skills()
			if practice.is_empty() and not stage.living_siege().is_empty():
				stage.freeze_for_skill()
		BeginnerSteps.CLEAR_SIEGE:
			stage.unfreeze()
			stage.soften_siege()
			stage.let_siege_die()
		BeginnerSteps.GO_REPAIR:
			stage.show_repair_spot()
			stage.hero_health().max_hit = 0
		BeginnerSteps.REPAIR:
			_repaired = false
			stage.ready_repair()
		BeginnerSteps.COUNTDOWN2:
			stage.marks.hide_gate()
			_wait_for_wave_button()
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(data.second_wave_countdown)
		BeginnerSteps.WATCH_WAVE2:
			wave_manager.clock_held = true
			stage.hold_gate(false)
			_play_wave(2, data.wave2_glide)
		BeginnerSteps.WALK_TO_GATE:
			# The enemies wait where they got to until the commander is out again.
			stage.freeze_enemies()
			_play_gate_walk()
		BeginnerSteps.READ_SCROLL:
			_arrived = false
			# It stands before the gate already: the first try is the player's own.
			_was_at_gate = true
			stage.limit_roam()
		BeginnerSteps.FULL_REPAIR:
			stage.free_roam()
			stage.gold().add(data.full_repair_gold, true, false)
		BeginnerSteps.FREE:
			stage.dismiss_siege()
			# From here on the waves are called as in a real run, and everything can be lost.
			stage.stop_scene()
			stage.free_roam()
			stage.unfreeze()
			stage.drop_limits()
			wave_manager.clock_held = false
			run_state.equips_boss_drop = false
		BeginnerSteps.SPEED_UP:
			_speed_told = true
		BeginnerSteps.SPEED_WAIT:
			# Or they would shoot down the last ones before the lesson about slowing down.
			stage.freeze_towers()
		BeginnerSteps.SPEED_DOWN:
			stage.freeze_fight()
		BeginnerSteps.CALL_WAVE:
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(data.free_time_after_repair)
			_call_until = TimeManager.pausable_real_time + data.call_hint_time
		BeginnerSteps.CARD_MORE:
			_picked = false
		BeginnerSteps.WHEEL_SWAP:
			_set_overlay(BeginnerSteps.OFF)
			if _weapon != &"":
				_mark_learned(BeginnerSteps.LESSON_WEAPON)
			wave_manager.clock_held = true
			stage.teach_swap(WeaponSwap.WAY_WHEEL)
		BeginnerSteps.TAP_SWAP:
			stage.teach_swap(WeaponSwap.WAY_PRESS if practice == &"combat" else WeaponSwap.WAY_TAP)
		BeginnerSteps.WHEEL_DONE:
			if practice == &"combat":
				_combat_resume_at = TimeManager.pausable_real_time + ACTION_REST
			else:
				_play_swap_back()
		BeginnerSteps.TAP_DONE:
			# This time the new weapon stays in hand.
			_play_weapon_shown()
		BeginnerSteps.LOOT_TOWN:
			stage.teach_swap(&"")
		BeginnerSteps.OFF:
			_let_go()
			_wait_for_lessons()
	step_changed.emit(step)


func _wait_for_wave_button() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null and rig.is_third_person_chosen():
		rig.toggle_view()
	wave_manager.wait_for_early_call = true


func _play_wave(wave: int, glide: float) -> void:
	wave_manager.start_guided_wave()
	if await stage.play_spawn_view(wave, glide):
		_scene_over = true


func _play_tower() -> void:
	if await stage.play_tower_view(&"arrow"):
		_scene_over = true


func _play_card_rise() -> void:
	if await stage.play_card_rise():
		_scene_over = true


func _play_gate_walk() -> void:
	if await stage.play_gate_walk():
		_scene_over = true


func _play_weapon_shown() -> void:
	if _weapon == &"" or await stage.play_weapon_shown():
		_scene_over = true


func _play_swap_back() -> void:
	if _weapon == &"" or await stage.play_swap_back():
		_scene_over = true


func _play_wall_damage(hp_left: float) -> void:
	if await stage.show_wall_damage(hp_left):
		_scene_over = true


func _play_siege() -> void:
	if await stage.play_siege(data.siege_hp_left):
		_scene_over = true


## What every guided card set costs together, with the rerolls they allow.
func _all_cards_price() -> int:
	var rewards := stage.rewards()
	var price := 0
	for offer in data.card_offers:
		var only: StringName = offer.get("allow", RewardService.ANY_ACTIVE)
		# Any active skill comes at rank C.
		var tier := 0 if only == RewardService.ANY_ACTIVE else rewards.config.tier_of(only)
		price += rewards.config.card_price(tier) + int(offer.get("rerolls", 0)) * rewards.get_reroll_price()
	return price


## The dearest card that can be taken, so any of them can be paid.
func _card_price() -> int:
	var price := 0
	var only := stage.rewards().guided_allow()
	for card in stage.rewards().get_current_offer():
		if only != &"" and card.get("id") != only:
			continue
		price = maxi(price, int(card.get("price", 0)))
	return price


## How many of an item the step that runs still asks to buy.
func needs(item: StringName) -> int:
	var bag := stage.supplies()
	match [step, item]:
		[BeginnerSteps.BUY_POTIONS, TownSupplies.POTION]:
			return maxi(0, 2 - bag.potions)
		[BeginnerSteps.BUY_SCROLL, TownSupplies.SCROLL]:
			return maxi(0, 1 - bag.scrolls)
		[BeginnerSteps.FULL_REPAIR, TownSupplies.FULL_REPAIR]:
			return 0 if bag.repair_used or bag.block_reason(item) == TownSupplies.BLOCK_NOTHING else 1
	return 0


func _shopping_price() -> int:
	var price := 0
	for item in TownSupplies.ITEMS:
		price += TownSupplies.price(item) * needs(item)
	if step == BeginnerSteps.BUY_POTIONS and stage.supplies().scrolls == 0:
		# The whole list is in the purse from the start, the scroll of the next step too.
		price += TownSupplies.price(TownSupplies.SCROLL)
	return price


## The slot of the guided placement that runs, null in any other step.
func guided_slot() -> Slot:
	var index := BeginnerSteps.BUILDS.keys().find(step)
	return _slots[index] if index >= 0 else null


## The enemy whose swing is frozen for the dodge, null when nothing is.
func get_striker() -> Enemy:
	return _striker if stage.is_fight_frozen() and is_instance_valid(_striker) else null


## The HUD tells this when the character panel was open and is shut again.
func notice_character_read() -> void:
	_character_read = true


## The run ended: nothing more comes in it.
func _stop() -> void:
	if step in [BeginnerSteps.LURE_APPROACH, BeginnerSteps.LURE, BeginnerSteps.LURE_WAIT]:
		stage.finish_lure()
	set_process(false)
	_is_gone = true
	_pick_at = INF
	_let_go()
	step_changed.emit(step)


## The guided waves are over: everything they held is let go.
func _let_go() -> void:
	TimeManager.set_slow(1.0)
	_is_over = true
	_set_overlay(BeginnerSteps.OFF)
	step = BeginnerSteps.OFF
	_prompt_at = 0.0
	if is_inside_tree():
		stage.clear_all()
	wave_manager.wait_for_early_call = false
	wave_manager.clock_held = false


func _set_overlay(next: StringName) -> void:
	if overlay == next:
		return
	overlay = next
	overlay_changed.emit(overlay)


func _on_wave_cleared(wave: int) -> void:
	if practice == &"combat" and wave == 3:
		wave_manager.clock_held = true
		_cleared_at = TimeManager.pausable_real_time
	elif practice == &"" and wave == data.last_wave:
		_cleared_at = TimeManager.pausable_real_time
		SaveManager.mark_beginner_done()


## The first boss weapon of the account comes worn, so there is something to mend.
func _on_weapon_gained(id: StringName) -> void:
	if _is_gone or practice != &"" or _weapon != &"" or is_learned(BeginnerSteps.LESSON_WEAPON):
		return
	if not _is_over and wave_manager.current_wave != data.last_wave:
		return
	_weapon = id
	run_state.set_weapon_durability(id, data.weapon_durability)


func _on_time_scale_changed(scale: int) -> void:
	if scale > 1 and is_active() and not _allows_speed():
		TimeManager.reset_time_scale.call_deferred()


#region The first fall
func _on_commander_died() -> void:
	# A lesson in the fight ends with the one it is for.
	if BeginnerSteps.ASIDES.has(step):
		_end_aside()
	if _is_gone or practice != &"" or is_learned(BeginnerSteps.LESSON_FALL):
		return
	_fell_once = true
	_pick_at = TimeManager.pausable_real_time + GameConfig.revive_pick_delay


func _explain_first_pick() -> void:
	var revive := stage.revive()
	if step != BeginnerSteps.FREE and step != BeginnerSteps.OFF:
		return
	if revive == null or not revive.counting or revive.picked != CommanderRevive.BUFF_NONE:
		return
	_mark_learned(BeginnerSteps.LESSON_FALL)
	# More time than later falls give, over a slower fight.
	revive.give_time(data.first_pick_time)
	TimeManager.set_slow(data.first_pick_slow)
	_set_overlay(BeginnerSteps.REVIVE_PICK)


func _on_buff_picked(_id: StringName) -> void:
	if overlay != BeginnerSteps.REVIVE_PICK:
		return
	_set_overlay(BeginnerSteps.OFF)


func _on_commander_revived() -> void:
	TimeManager.set_slow(1.0)
	if step != BeginnerSteps.FREE and step != BeginnerSteps.OFF:
		return
	if not _is_gone and _fell_once and stage.revive().buff != CommanderRevive.BUFF_NONE and not _buff_told:
		_buff_told = true
		_buff_told_at = TimeManager.pausable_real_time
		_mark_learned(BeginnerSteps.LESSON_FALL)
		_set_overlay(BeginnerSteps.REVIVE_BUFF)


## The buff starts to run at the gate: told, done.
func _on_town_state_changed(inside: bool) -> void:
	if not inside and overlay == BeginnerSteps.REVIVE_BUFF:
		_set_overlay(BeginnerSteps.OFF)
#endregion
