class_name BeginnerRun
extends Node
## The beginner run: the first run of a new account is a real run, recorded like any other, whose
## waves 1 to BeginnerData.last_wave are guided. Wave 1 has its own units and no clock, the others are
## the real waves with a thinner boss, and the steps of BeginnerSteps teach the game while they are
## played. The skill after the Battlecry, with the cards learned, finishes the opening for future runs. The current run
## keeps its guided waves and their rewards until the first boss is defeated.
## A step is done when the game shows it is, however the player got there, so one done early is
## passed at once. The guide cannot be skipped.
## The lessons that wait for something to happen (BeginnerSteps.LATE_LESSONS) come once per account:
## one the beginner run never came to stays open, and shows up in a later run when its time comes.
## Every lesson is learned only once it is over: a run left in the middle of one teaches it again.

signal step_changed(step: StringName)
## The card shown over the step around the first fall: BeginnerSteps.REVIVE_* or empty.
signal overlay_changed(overlay: StringName)

## The player tried the shut gate while the scroll is taught.
signal gate_tried
## Something handed over waits in the middle of the screen for a press, then flies to its place on the
## HUD, while the fight stands still: a BeginnerSteps.GIFT_* id, empty once it has landed.
signal gift_changed(gift: StringName)
## The press came: what is handed over flies to its place now.
signal gift_released
## A HUD bar shows how its HP changed after a repair or a potion: &"fortress" or &"hero", enlarged
## when zoom, from before to after out of max_hp.
signal bar_shown(bar: StringName, zoom: bool, before: int, after: int, max_hp: int)
## The weapon that broke is to be mended at the smithy: the card says so, shown as gifts are.
signal broken_card_due(weapon: StringName)

const GROUP := &"beginner_run"
const COMMANDER := preload("res://entities/commander/commander.gd")
const ACTION_REST := 1.0
## Real seconds the fight stays still after the enlarged Fortress bar shrinks back.
const REPAIR_SETTLE := 0.3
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
## What is being handed over, empty when nothing is.
var gift: StringName = &""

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
## Real time of the first press of a movement key in the walking lesson, INF before it.
var _moved_at := INF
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
## The step was done in an earlier run of this account (BeginnerSteps.ONCE_STEPS).
var _quiet := false
var _view_ready := false
## Units wave 1 began with.
var _wave_size := 0
## Wave 1's units in the order they came out, and the horde (spawn group) each one belongs to, the
## units still queued included: the speed lesson comes once the horde the dash was given against is
## beaten and a later one is on its way.
var _wave1_units: Array[Node] = []
var _wave1_hordes: Array[int] = []
## The horde the dash was given against, -1 before the fight went on after it.
var _dash_horde := -1
## The next wave can be called early.
var _can_call := false
## When the word about that goes, in pausable real time.
var _call_until := INF
## A card was taken since the lesson that runs began.
var _picked := false
## The choice of the skill to give up is on screen.
var _swapping := false
## When what is handed over lands, in pausable real time; INF while it waits for the press.
var _gift_until := INF
var _gift_waits := false
## The dash and the Battlecry stay off the HUD until they are handed over.
var _handed: Array[StringName] = []
## The lessons that come when something happens have come.
var _mithril_given := false
## The wave the Fortress first fell to BeginnerData.mithril_at in, 0 before that. The Mithril lesson
## comes once that wave is over: in the break after it, or as the next wave starts when the clock brings
## it on with enemies of the first still about.
var _mithril_wave := 0
var _potion_given := false
var _broken_told := false
## The potion was handed over in this run.
var _potion_handed := false
## The weapon that broke first in this run, empty before.
var _broken: StringName = &""
## After the broken weapon: the card about the smithy waits for the wave to thin out, the Recall
## Scroll comes at _scroll_at (pausable real time) or, with no card, at the end of the wave.
var _card_due := false
## The card stood the fight still itself, so its landing lets it go on.
var _card_froze := false
var _scroll_at := INF
var _scroll_at_wave_end := false
## The smithy lesson has come (GIFT_SMITHY), the smithy was asked for, and the weapon it mends.
var _smithy_told := false
## The card about the smithy was shown: an arrow leads there in the quarter until the smithy lesson.
var _smithy_card_shown := false
var _smithy_asked := false
var _smithy_weapon: StringName = &""
## The Mithril the smithy lesson hands over: what the full repair of that weapon costs.
var smithy_mithril := 0
## When the Battlecry of its lesson went off, in pausable real time.
var _cried_at := INF
## The wave clock the aside under way stopped, to run again as it ends.
var _aside_held_clock := false
## A skill key pressed while a thing was handed over or the fight stood still, and until when (pausable
## real time) it is still cast once the commander can (BeginnerData.keep_skill).
var _kept_skill: StringName = &""
var _kept_until := 0.0
## The Battlecry key that let the fight go on in its lesson is pressed again until this pausable real
## time, should the commander still be busy with a skill when it came.
var _cry_kept_until := 0.0
## The first potion drunk after the one handed over was shown on the HP bar.
var _potion_told := false
## The repairs shown on the enlarged Fortress bar, &"mithril" and &"full".
var _repairs_told: Array[StringName] = []
## An emergency repair was made in the frame that is running.
var _repaired_now := false
## When the Mithril lesson ends once the repair is made, in pausable real time: the enlarged bar
## pauses the clock while it shows the change.
var _repair_done_at := INF
## False while the step to come back to after a lesson that came as a step ended is not set up yet.
var _back_set_up := true
## The Fortress HP as the wait for the Battlecry starts.
var _wall_hp := 0
## The wave the dash was handed over in: the Battlecry comes in the wave after it. 0 before.
var _dash_wave := 0
## The wave the Battlecry was handed over in: the camera is free once it is over. 0 before.
var _cry_wave := 0
## The cards lesson came in this run; the card steps it plays, in order.
var _cards_told := false
var _card_chain: Array[StringName] = []
## The skill after the Battlecry was used: the opening is done once the cards are learned too.
var _cast_done := false
## A skill was used in this run before the skill lesson: the lesson neither stops the fight nor makes
## the skills ready again.
var _cast_before := false
## The commander's HP now and before its last change.
var _hero_hp := 0
var _hero_hp_before := 0
## The weather lesson has come; when the first weather of this run started, in pausable real time;
## when the pointer first went over the weather's icon in its lesson.
var _weather_told := false
var _weather_at := INF
var _weather_read_at := INF
## The wave the speed lesson runs in, and the most units of the wave that runs seen at once.
var _speed_wave := 1
var _wave_peak := 0
var _peak_wave := 0
## The account got past the first swing in an earlier run (read as the run starts): the wait before
## wave 1 runs as in any run, from the start of the run and with the gate open.
var _opens_as_usual := false
## The Battlecry is learned and no skill was ever used: the skill lesson comes in the fight once a skill
## is in its slot and the enemies are close, in this run or a later one.
var _cast_due := false
## The skill lesson that runs came as a lesson in the fight, so the run goes back to _back after it.
var _cast_aside := false


func _enter_tree() -> void:
	# Before the wave manager answers the press, so _can_call still says whether the call goes through.
	EventBus.next_wave_requested.connect(_on_wave_called)
	# Before the wave manager is ready: it builds wave 1 from its script there.
	if not run_state.is_beginner:
		return
	wave_manager.wave_script = WaveScript.merged(data.wave_script, wave_manager.wave_script, data.own_waves)
	wave_manager.guided_last_wave = data.own_waves
	wave_manager.guided_boss_wave = data.last_wave
	wave_manager.guided_boss_hp_mult = data.boss_hp_mult
	_opens_as_usual = not run_state.is_tutorial and is_learned(_once_key(BeginnerSteps.FIRST_ATTACK))
	wave_manager.clock_held = not _opens_as_usual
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
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	if run_state.is_beginner:
		wave_manager.hazard_trial.guided_wave = data.last_wave
	else:
		# An account never pulled into the Hazard room is pulled in at the first boss it fights.
		wave_manager.hazard_trial.guides_until_seen = true
	_is_over = not run_state.is_beginner
	# After the commander and the cards have reset themselves on the same signal.
	EventBus.run_started.connect(_begin, CONNECT_DEFERRED)
	EventBus.run_ended.connect(_stop.unbind(2))
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.weapon_gained.connect(_on_weapon_gained)
	EventBus.time_scale_changed.connect(_on_time_scale_changed)
	EventBus.potion_used.connect(_on_potion_used)
	EventBus.skill_cast.connect(_on_skill_cast.unbind(5))
	EventBus.fortress_repaired.connect(_on_fortress_repaired)
	EventBus.fortress_hp_changed.connect(_on_fortress_hp_changed)
	EventBus.commander_hp_changed.connect(_on_hero_hp_changed)
	EventBus.scroll_travel_arrived.connect(func() -> void: _arrived = true)
	EventBus.commander_died.connect(_on_commander_died)
	EventBus.revive_buff_picked.connect(_on_buff_picked)
	EventBus.commander_revived.connect(_on_commander_revived)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.next_wave_available_changed.connect(func(available: bool) -> void: _can_call = available)
	EventBus.weapon_durability_changed.connect(_on_durability_changed)
	EventBus.town_stall_requested.connect(func(id: StringName) -> void: _smithy_asked = id == TownArea.STALL_SMITHY)
	EventBus.weapon_repaired.connect(func(_id: StringName, _value: int) -> void: mark_learned(BeginnerSteps.LESSON_REPAIRED))
	EventBus.weather_changed.connect(_on_weather_changed)
	broken_card_due.connect(func(_weapon: StringName) -> void: _smithy_card_shown = true)
	# A lesson that came in an earlier run of this account does not come again.
	_mithril_given = is_learned(BeginnerSteps.GIFT_MITHRIL)
	_potion_given = is_learned(BeginnerSteps.GIFT_POTION)
	_broken_told = is_learned(BeginnerSteps.BROKEN_WEAPON)
	_smithy_told = is_learned(BeginnerSteps.GIFT_SMITHY)
	_speed_told = is_learned(BeginnerSteps.SPEED_UP)
	_weather_told = is_learned(BeginnerSteps.WEATHER)
	# The beginner run comes to it in order, after the Battlecry; a later run as soon as it can.
	_cast_due = practice.is_empty() and not run_state.is_beginner and is_learned(_once_key(BeginnerSteps.TAUNT)) \
			and not is_learned(_once_key(BeginnerSteps.CAST))


## True while the step was done in an earlier run: the HUD shows nothing for it.
func is_quiet() -> bool:
	return _quiet


static func _once_key(at: StringName) -> StringName:
	return StringName("step_%s" % at)


func _set_quiet() -> void:
	_quiet = practice.is_empty() and run_state.is_beginner and step in BeginnerSteps.ONCE_STEPS \
			and (is_learned(_once_key(step)) or (step == BeginnerSteps.CAST and (_cast_before or _kept_skill != &""
				or not _has_skill())))


## A skill is in the first slot, the one the skill lesson lights.
func _has_skill() -> bool:
	var runner := _skill_runner()
	return runner != null and runner.get_skill_id(0) != &""


## A wave called early, in any run of the account, teaches the call: its lesson does not come again.
func _on_wave_called() -> void:
	if _can_call and practice.is_empty() and not run_state.is_tutorial and not run_state.is_training \
			and not is_learned(_once_key(BeginnerSteps.COUNTDOWN2)):
		mark_learned(_once_key(BeginnerSteps.COUNTDOWN2))


## True while a skill is held to aim: its key on a PC, its button on a phone (the aim marker shows).
func is_aiming_skill() -> bool:
	var hero := stage.commander()
	if hero == null:
		return false
	var marker := get_tree().get_first_node_in_group(&"skill_aim_marker") as Node3D
	return (marker != null and marker.visible) or hero.command_input().aiming != &""


func _on_skill_cast() -> void:
	_cast = true
	if step != BeginnerSteps.CAST:
		_cast_before = true
		# A skill used before its lesson, in any run of the account, teaches it: no run stops the fight
		# for it after the Battlecry again.
		if practice.is_empty() and not run_state.is_tutorial and not is_learned(_once_key(BeginnerSteps.CAST)):
			mark_learned(_once_key(BeginnerSteps.CAST))
			SaveManager.mark_lesson_done(&"skills")
			_cast_done = true
			_cast_due = false


func is_active() -> bool:
	return step != BeginnerSteps.OFF or overlay != BeginnerSteps.OFF


## True while the HUD keeps an action out of sight: the beginner run hands the dash and the
## Battlecry over when it teaches them.
static func hides_action(tree: SceneTree, action: StringName) -> bool:
	var run := find(tree)
	return run != null and run._keeps_hidden(action)


func _keeps_hidden(action: StringName) -> bool:
	if action not in [BeginnerSteps.GIFT_DASH, BeginnerSteps.GIFT_BATTLE_CRY]:
		return false
	return practice.is_empty() and run_state.is_beginner and not _is_over and not _handed.has(action)


## True while the Mithril lesson waits for the commander to reach a place the repair works from
## (EmergencyRepair.is_near_fortress): the gate is lit and an arrow leads to the spot in front of it.
func walks_to_repair() -> bool:
	if step != BeginnerSteps.GIFT_MITHRIL or gift != &"" or _repair_done_at != INF:
		return false
	var repair := _emergency_repair()
	return repair != null and not repair.is_near_fortress()


## The HUD and commander parts the steps look at every frame, found once and kept while they live.
var _found: Dictionary[StringName, Node] = {}


func _find_once(group: StringName) -> Node:
	var node: Node = _found.get(group)
	if not is_instance_valid(node):
		node = get_tree().get_first_node_in_group(group)
		_found[group] = node
	return node


func _skill_runner() -> SkillRunner:
	return _find_once(&"skill_runner") as SkillRunner


func _emergency_repair() -> EmergencyRepair:
	return _find_once(EmergencyRepair.GROUP) as EmergencyRepair


func _reward_drawer() -> RewardTray:
	return _find_once(&"reward_drawer") as RewardTray


## True once only the late lessons are left, in this run or from its start.
func is_late() -> bool:
	return _is_over


## True once the Mithril lesson's repair is made: only the enlarged bar is left of it.
func mithril_repaired() -> bool:
	return step == BeginnerSteps.GIFT_MITHRIL and _repair_done_at != INF


## The current step owns the delay. Completing it early cancels its pending prompt.
func prompt_pending() -> bool:
	return overlay == BeginnerSteps.OFF and TimeManager.pausable_real_time < _prompt_at


func waiting_for_health_focus() -> bool:
	return step == BeginnerSteps.FULL_HP and practice.is_empty() and TimeManager.pausable_real_time < _show_health_until - HEALTH_FOCUS


func battle_cry_spent() -> bool:
	return step == BeginnerSteps.TAUNT and (_pulled_siege or stage.commander().battle_cry_cooldown() > 0.0)


func acknowledge_view(prompt: StringName) -> void:
	if step == prompt:
		_view_ready = true


func locks_view(chase_chosen: bool) -> bool:
	if _is_over:
		return false
	if practice == &"combat" and step in [BeginnerSteps.VIEW, BeginnerSteps.VIEW_BACK]:
		# Accept just the requested direction after the matching card closes.
		return not _view_ready or chase_chosen == (step == BeginnerSteps.VIEW)
	if chase_chosen:
		return false # Guided shots may always restore the overhead camera.
	if practice == &"skills":
		return notice == &"afford" or step in [BeginnerSteps.CARD_RISE, BeginnerSteps.CARD_MORE,
				BeginnerSteps.CARD_TOWER, BeginnerSteps.WATCH_TOWER]
	if practice == &"combat":
		return step in [BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON, BeginnerSteps.BUILD_REST,
				BeginnerSteps.LEAVE_TOWN, BeginnerSteps.LURE_APPROACH, BeginnerSteps.LURE,
				BeginnerSteps.LURE_WAIT, BeginnerSteps.LURE_CLEAR, BeginnerSteps.COUNTDOWN,
				BeginnerSteps.WATCH_WAVE1, BeginnerSteps.WAIT_ENEMY, BeginnerSteps.DASH]
	if not practice.is_empty():
		return false
	return not view_free()


## True once the wave the Battlecry was handed over in is over: from the wait before the next one,
## the third-person view may be tried.
func view_free() -> bool:
	return _is_over or (_cry_wave > 0 and wave_manager.waves_cleared >= _cry_wave)


func allows(action: StringName) -> bool:
	if gift != &"" and action in BeginnerSteps.HELD:
		return false
	if practice.is_empty() and action == &"dodge" and step != BeginnerSteps.OFF and BeginnerSteps.is_before(step, BeginnerSteps.DASH) \
			and not _handed.has(BeginnerSteps.GIFT_DASH):
		return false
	if _quiet:
		return action != &"battle_cry" or _handed.has(BeginnerSteps.GIFT_BATTLE_CRY)
	if step == BeginnerSteps.FULL_HP and practice.is_empty() and action == &"interact":
		return TownStallPanel.is_any_open(get_tree())
	if practice == &"trade" and step == BeginnerSteps.DRINK and action == &"use_potion" and _drunk > 0:
		return false
	if practice == &"combat" and stage.town().in_town and action == &"interact":
		return true
	if step == BeginnerSteps.TAUNT and _pulled_siege and action in [&"attack", &"battle_cry", &"dodge"]:
		return false
	if step == BeginnerSteps.TAUNT and practice.is_empty() and battle_cry_spent():
		# The fight goes on for a moment before the skill lesson.
		return BeginnerSteps.allows(BeginnerSteps.WAIT_CRY, action)
	if step == BeginnerSteps.CAST and practice.is_empty() and action in BeginnerSteps.HELD:
		return action in BeginnerSteps._SKILLS
	if practice == &"skills" and step == BeginnerSteps.CAST and _cast and action in BeginnerSteps._SKILLS:
		return false
	return BeginnerSteps.allows(step, action)


## True while the trail on the ground leads the commander out of the quarter.
func leads_out() -> bool:
	return step == BeginnerSteps.LEAVE_TOWN and not _quiet and gift == &"" and overlay == BeginnerSteps.OFF and not _is_gone


static func leads_way_out(tree: SceneTree) -> bool:
	var run := find(tree)
	return run != null and run.leads_out()


## True while an arrow leads through the quarter to the smithy: the card about it was shown, and the
## smithy lesson has not come yet.
func leads_to_smithy() -> bool:
	if not _smithy_card_shown or _smithy_told or _is_gone or is_busy() or smithy_weapon() == &"":
		return false
	var town := stage.town()
	var area := TownArea.find(get_tree())
	if town == null or not town.in_town or area == null or area.smithy_point == null or stage.commander() == null:
		return false
	return _flat_distance(stage.commander().global_position, area.smithy_point.global_position) > data.smithy_near


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## True once the commander has taken its first steps in the walking lesson.
func has_moved() -> bool:
	return _moved_at != INF


func holds_clicks() -> bool:
	if gift != &"":
		return true
	if _quiet:
		return false
	if practice == &"trade" and step == BeginnerSteps.SMITHY:
		return true
	return overlay == BeginnerSteps.OFF and BeginnerSteps.CLICKS_HELD.has(step) and not waiting_for_health_focus() \
			and not battle_cry_spent()


## The weapon the guided boss left, empty before that.
func get_boss_weapon() -> StringName:
	return _weapon


## The weapon the smithy lesson mends: the boss weapon of the trade lesson, else the one that broke,
## else any weapon of the smithy that is worn. Empty when none is.
func smithy_weapon() -> StringName:
	if practice == &"trade":
		return _weapon
	if step == BeginnerSteps.GIFT_SMITHY and _smithy_weapon != &"":
		return _smithy_weapon
	for id: StringName in [_broken, _weapon] + Array(run_state.owned_weapons):
		if id in GameConfig.boss_drop_weapons and run_state.get_durability(id) < run_state.get_max_durability(id):
			return id
	return &""


## True once this account has reached the checkpoint for a lesson.
static func is_learned(lesson: StringName) -> bool:
	return SaveManager.has_seen_guide_page(SEEN_KEY % lesson)


static func mark_learned(lesson: StringName) -> void:
	if RunLoader.lesson in RunLoader.PRACTICE:
		return
	SaveManager.mark_guide_page_seen(SEEN_KEY % lesson, lesson == BeginnerSteps.LESSON_BASICS)


## True while something is being explained, or is about to be: nothing else may come up over it.
func is_busy() -> bool:
	return overlay != BeginnerSteps.OFF or gift != &"" or _pick_at != INF or (step != BeginnerSteps.OFF and step != BeginnerSteps.FREE)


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


## The reward drawer stays shut until the cards lesson, and after it only through a lesson it would
## hide (BeginnerSteps.SHUTS_DRAWER, a step that takes only the click it lights, a gift).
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
	if BeginnerSteps.CARD_STEPS.has(run.step):
		return false
	# No card is bought before the cards lesson has shown how.
	if BeginnerSteps.CARD_LESSON.has(run.step) or run._cards_left():
		return true
	return BeginnerSteps.SHUTS_DRAWER.has(run.step) or run.holds_clicks()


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
		run._start_aside(BeginnerSteps.SWAP_PICK)


static func notice_swap_shut(tree: SceneTree) -> void:
	var run := find(tree)
	if run != null:
		run._swapping = false


## The card about the smithy once few enemies of the wave are left, the scroll a moment after it, or at
## the end of the wave when there is no card.
func _watch_broken_weapon() -> void:
	var calm: bool = gift == &"" and not is_busy() and not TimeManager.is_paused and not ScreenManager.has_dialog()
	if _card_due and calm:
		var left := stage.living_enemies().size() + wave_manager.spawn_queue.size()
		if left < data.card_foes or wave_manager.wave_state == Enums.WaveState.PREP:
			_card_due = false
			# The fight stands still while the card shows; the scroll counts from its landing.
			_card_froze = not stage.is_fight_frozen()
			_give(BeginnerSteps.GIFT_SMITHY_CARD)
			broken_card_due.emit(_broken)
	if _scroll_at_wave_end and wave_manager.wave_state == Enums.WaveState.PREP:
		_scroll_at_wave_end = false
		_scroll_at = TimeManager.pausable_real_time


func _cast_kept_skill() -> void:
	if _kept_skill == &"" or gift != &"" or stage.is_fight_frozen() or TimeManager.is_paused:
		return
	if _kept_until == INF:
		_kept_until = TimeManager.pausable_real_time + data.keep_skill
	var hero := stage.commander()
	if hero.can_cast_skill(BeginnerSteps._SKILLS.find(_kept_skill)) and allows(_kept_skill):
		hero.command_input().register_press(_kept_skill)
		_kept_skill = &""
	elif TimeManager.pausable_real_time >= _kept_until:
		_kept_skill = &""


## Runs before the HUD and the commander read the key, so a held back key never reaches them.
func _input(event: InputEvent) -> void:
	if TimeManager.is_paused or not is_active() or event is InputEventMouse:
		return
	if practice.is_empty() and step != BeginnerSteps.CAST and (gift != &"" or stage.is_fight_frozen()):
		for action in BeginnerSteps._SKILLS:
			if event.is_action_pressed(action):
				# The commander stands still: the skill goes off as soon as the fight moves again.
				get_viewport().set_input_as_handled()
				_kept_skill = action
				_kept_until = INF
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
	if gift == &"":
		for held: Array in [[BeginnerSteps.DASH, &"dodge"], [BeginnerSteps.TAUNT, &"battle_cry"]]:
			if step == held[0] and stage.is_fight_frozen() and event.is_action_pressed(held[1]):
				# The commander stood still with the rest, so the key is handed to it once it moves again.
				get_viewport().set_input_as_handled()
				if held[1] == &"battle_cry":
					stage.commander().settle_frozen_action()
					_cry_kept_until = TimeManager.pausable_real_time + data.keep_skill
				stage.unfreeze()
				stage.commander().command_input().register_press(held[1])
				return
		if step == BeginnerSteps.GIFT_MITHRIL and event.is_action_pressed(&"emergency_repair"):
			# The repair belongs to the commander, which stands still: it is asked for here.
			get_viewport().set_input_as_handled()
			var repair := _emergency_repair()
			if repair != null:
				repair.try_use()
			return
	# A key let go always gets through, so nothing it started stays on.
	for action in BeginnerSteps.HELD:
		if event.is_action_pressed(action, true) and not allows(action):
			get_viewport().set_input_as_handled()
			return


## Only a gameplay click or the phone attack action can release this freeze.
## Let the HUD handle its own buttons first, including pause.
func _unhandled_input(event: InputEvent) -> void:
	if step != BeginnerSteps.FIRST_ATTACK or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	if PhoneInput.enabled and event is InputEventMouseButton:
		return
	if stage.is_fight_frozen() and event.is_action_pressed(&"attack"):
		get_viewport().set_input_as_handled()
		stage.unfreeze()
		stage.commander().command_input().register_press(&"attack")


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
			stage.ensure_gold(_all_cards_price(data.card_offers))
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
	if practice.is_empty() and step == BeginnerSteps.GIFT_SMITHY:
		# The smithy stays open until the weapon is mended.
		return TownArea.STALL_SMITHY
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
	# The walking lesson starts deeper in the quarter, so the walk out to the gate is a real one.
	stage.put_in_town(0.0 if is_learned(_once_key(BeginnerSteps.MOVE)) else data.move_from)
	stage.protect()
	stage.weaken_hero()
	_slots = stage.guided_slots()
	# A tower built before its step is the right one too.
	if not is_learned(_once_key(BeginnerSteps.BUILD_ARROW)):
		stage.builds().guide_placement(_slots[0].slot_id, BeginnerSteps.BUILDS[BeginnerSteps.BUILD_ARROW])
	# The dash and the Battlecry handed over in an earlier run are there from the start.
	for handed: Array in [[BeginnerSteps.DASH, BeginnerSteps.GIFT_DASH], [BeginnerSteps.TAUNT, BeginnerSteps.GIFT_BATTLE_CRY]]:
		if is_learned(_once_key(handed[0])):
			_handed.append(handed[1])
	# A skill used in an earlier run counts towards the opening.
	_cast_done = is_learned(_once_key(BeginnerSteps.CAST))
	_go(BeginnerSteps.MOVE)
	set_process(true)


func _process(_delta: float) -> void:
	_cast_kept_skill()
	_watch_broken_weapon()
	_watch_fortress()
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
		var drawer := _reward_drawer()
		if drawer != null and not drawer.opened:
			_start_challenge()
	if _enter_hazard:
		var trial := wave_manager.hazard_trial
		if trial.is_active():
			_enter_hazard = false
		elif wave_manager.wave_state == Enums.WaveState.BOSS_COMBAT and trial.forced_entry_refusal() == &"":
			trial.force_entry()
	_watch_commander()
	# Once through the gate the trail has done its work: the step still ends leave_distance out.
	stage.lead_out(leads_out() and stage.town() != null and stage.town().in_town)
	if gift != &"" and TimeManager.pausable_real_time >= _gift_until:
		_land_gift()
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
	if step == BeginnerSteps.GIFT_MITHRIL and practice.is_empty():
		if walks_to_repair():
			stage.show_repair_spot()
		else:
			stage.marks.hide_gate()
	_look_for_lesson()
	_look_for_trigger()
	while step != BeginnerSteps.OFF and _is_done():
		if practice != &"" and _advance_practice():
			return
		var next := _next_step()
		if _is_aside(step) and not _is_aside(next):
			_end_aside()
		elif not _is_aside(step) and _can_trigger(next) and _due_trigger() != &"":
			# Its moment came as the step ended: it goes first, the next step is set up after it.
			_back = next
			_back_set_up = false
			stage.freeze_fight()
			_cast_aside = _due_trigger() == BeginnerSteps.CAST
			_go(_due_trigger())
		else:
			_go(next)


#region Lessons in the fight
## After the guided waves only the late lessons are left to watch for.
func _wait_for_lessons() -> void:
	# The lesson about changing weapons needs the first boss weapon in the pack.
	run_state.equips_boss_drop = is_learned(BeginnerSteps.LESSON_WEAPON)
	set_process(not BeginnerSteps.LATE_LESSONS.all(is_learned) or _triggers_left() or not _speed_told)


## True while the player is on their own in a fight that can be stopped.
func _can_teach() -> bool:
	var hero := stage.commander() as COMMANDER
	if _is_gone or is_busy() or (step != BeginnerSteps.FREE and not (step == BeginnerSteps.OFF and _is_over)):
		return false
	return hero != null and not hero.is_dead and not hero.is_in_hazard_room() \
			and wave_manager.wave_state != Enums.WaveState.BOSS_INTRO and not TimeManager.is_paused


func _look_for_lesson() -> void:
	if practice != &"":
		return
	_watch_wave_size()
	if step == BeginnerSteps.ATTACK and _is_speed_due():
		# The fight goes on: the enemies are still far.
		_back = step
		_speed_wave = maxi(1, wave_manager.current_wave)
		_go(BeginnerSteps.SPEED_UP)
		return
	if not _can_teach():
		return
	if _is_over and _is_speed_due() and not ScreenManager.has_dialog() and not stage.is_fight_frozen():
		# An account that never came to it in wave 1 of the beginner run learns it in a later run, in the
		# first wave that thins out far away.
		_speed_wave = maxi(1, wave_manager.current_wave)
		_start_aside(BeginnerSteps.SPEED_UP)
		return
	if step == BeginnerSteps.OFF and _weapon != &"" and wave_manager.wave_state == Enums.WaveState.PREP \
			and not is_learned(BeginnerSteps.LESSON_WEAPON):
		if run_state.equipped_weapon == _weapon:
			# The player already changed weapons alone: the sword is not taken back to be lit again.
			mark_learned(BeginnerSteps.LESSON_WEAPON)
			_go(BeginnerSteps.CALL_WAVE)
			return
		_go(BeginnerSteps.WHEEL_SWAP)


## In wave 1 of the beginner run: the horde the dash was given against is beaten and another is
## still to come, not yet at the commander. Later: the first units of the wave are dead and the rest
## are still far away.
func _is_speed_due() -> bool:
	if _speed_told or overlay != BeginnerSteps.OFF or wave_manager.wave_state != Enums.WaveState.COMBAT:
		return false
	var foes := stage.living_enemies()
	if step == BeginnerSteps.ATTACK and _dash_horde >= 0:
		return _is_horde_beaten(_dash_horde) and _wave1_hordes.max() > _dash_horde and not foes.is_empty() \
				and stage.nearest_enemy_distance() > data.speed_down_at
	var size := _wave_size if step == BeginnerSteps.ATTACK else _wave_peak
	if foes.is_empty() or foes.size() + wave_manager.spawn_queue.size() >= size:
		return false
	return stage.nearest_enemy_distance() > data.speed_up_from


## Which horde each unit of wave 1 belongs to: those out already are the first, then a new one
## starts at each queued unit that opens a spawn group.
func _count_hordes() -> void:
	_wave1_units = stage.living_enemies()
	_wave1_hordes.clear()
	var horde := 0
	for i in _wave1_units.size():
		_wave1_hordes.append(horde)
	var starts: Array[bool] = wave_manager._spawn_group_starts
	for i in wave_manager.spawn_queue.size():
		if i < starts.size() and starts[i] and not (_wave1_units.is_empty() and i == 0):
			horde += 1
		_wave1_hordes.append(horde)


func _on_enemy_spawned(unit: Node) -> void:
	if _wave1_hordes.is_empty() or _wave1_units.size() >= _wave1_hordes.size() or not unit is Enemy:
		return
	if (unit as Enemy).spawn_wave == 1 and not (unit as Enemy).besieging:
		_wave1_units.append(unit)


## The horde of a unit of wave 1, -1 for none.
func _horde_of(unit: Node) -> int:
	var at := _wave1_units.find(unit)
	return _wave1_hordes[at] if at >= 0 else -1


func _nearest_foe() -> Node:
	var hero := stage.commander()
	var best: Node = null
	var best_d := INF
	for unit: Node in stage.living_enemies():
		var d := (unit as Node3D).global_position.distance_to(hero.global_position)
		if d < best_d:
			best_d = d
			best = unit
	return best


## Every unit of the horde has come out and fallen.
func _is_horde_beaten(horde: int) -> bool:
	for i in _wave1_hordes.size():
		if _wave1_hordes[i] != horde:
			continue
		if i >= _wave1_units.size():
			return false
		var unit := _wave1_units[i]
		if is_instance_valid(unit) and not (unit as Enemy).is_dead:
			return false
	return true


## The most units of the wave that runs seen at once, from its start.
func _watch_wave_size() -> void:
	if _speed_told or wave_manager.wave_state != Enums.WaveState.COMBAT:
		return
	if _peak_wave != wave_manager.current_wave:
		_peak_wave = wave_manager.current_wave
		_wave_peak = 0
	_wave_peak = maxi(_wave_peak, stage.living_enemies().size() + wave_manager.spawn_queue.size())


## The speed button works where it is taught and while the player is on their own.
func _allows_speed() -> bool:
	return _is_over or wave_manager.current_wave >= SPEED_FROM_WAVE or step == BeginnerSteps.FREE \
			or BeginnerSteps.ASIDES.has(step) or (step == BeginnerSteps.ATTACK and _speed_told)


func _start_aside(lesson: StringName) -> void:
	_back = step
	_cast_aside = lesson == BeginnerSteps.CAST
	stage.freeze_fight()
	# Between waves the clock would run on under a lesson that stands the fight still.
	_aside_held_clock = wave_manager.wave_state == Enums.WaveState.PREP and not wave_manager.clock_held
	if _aside_held_clock:
		wave_manager.clock_held = true
	_go(lesson)


## done is false for a lesson cut short: nothing of it is learned.
func _end_aside(done := true) -> void:
	if done:
		_finish_step(step, _back)
	elif step == BeginnerSteps.CAST and _cast_aside:
		# Cut short: it comes again the next time a skill is there to use.
		_cast_due = true
	elif practice.is_empty() and BeginnerSteps.CARD_LESSON.has(step):
		# The cards lesson starts again the next time the gold pays for a card.
		stage.rewards().stop_guided_offers()
		stage.builds().holds_upgrades = false
		_cards_told = false
	stage.unfreeze()
	_cast_aside = false
	if _aside_held_clock:
		_aside_held_clock = false
		wave_manager.clock_held = false
	if not _back_set_up or _back == BeginnerSteps.CAST:
		# The step was never set up, or it stood the fight still for the aim, which comes back with it.
		_back_set_up = true
		_go(_back)
		return
	step = _back
	_set_quiet()
	# A speed the lesson let the player pick holds no further where the step it goes back to keeps it off.
	if not _allows_speed():
		TimeManager.reset_time_scale()
	if step == BeginnerSteps.COUNTDOWN2 and practice.is_empty():
		# The call is a lesson of its own: a pause first, not one lesson straight after the other.
		_prompt_at = TimeManager.pausable_real_time + data.call_after
	step_changed.emit(step)


## A lesson in the middle of the fight, the run going back to _back after it. In the beginner run
## the cards lesson is one too.
func _is_aside(at: StringName) -> bool:
	return BeginnerSteps.ASIDES.has(at) or (practice.is_empty() and BeginnerSteps.CARD_LESSON.has(at)) \
			or (at == BeginnerSteps.CAST and _cast_aside)


## True once the account has learned the cards; an account that took them under the older steps too.
static func cards_learned() -> bool:
	return is_learned(BeginnerSteps.LESSON_CARDS) or is_learned(_once_key(BeginnerSteps.CARD_PASSIVE))


## The cards lesson is still to come in this run: the beginner run, or a later one of an account that
## never finished it.
func _cards_left() -> bool:
	return practice.is_empty() and (run_state.is_beginner or _is_over) and not _cards_told and not cards_learned()


## The cards lesson comes once the gold pays for a card, in the beginner run from the first countdown
## on (the guided towers stand by then), in a later run once its first wave has begun, and only between
## waves: never over a fight still going on.
func _cards_due() -> bool:
	if not _cards_left():
		return false
	if not _is_over and (step == BeginnerSteps.OFF or BeginnerSteps.is_before(step, BeginnerSteps.COUNTDOWN)):
		return false
	# Never in the wait before wave 1: the first break after a wave, as in the first run.
	if wave_manager.waves_cleared == 0 and wave_manager.wave_state == Enums.WaveState.PREP:
		return false
	var rewards := stage.rewards()
	if rewards == null or rewards.config == null or stage.gold() == null \
			or stage.gold().gold < rewards.config.card_price(0):
		return false
	return wave_manager.wave_state == Enums.WaveState.PREP


## Hands the guided card sets over. A set whose only card cannot be taken (a tower upgrade with no
## tower of its kind) is left out, with its step.
func _start_cards() -> void:
	_cards_told = true
	_card_chain.clear()
	var offers: Array[Dictionary] = []
	for i in data.card_offers.size():
		var offer: Dictionary = data.card_offers[i]
		var only: StringName = offer.get("allow", &"")
		if only != &"" and not stage.rewards().can_offer_id(only):
			continue
		offers.append(offer)
		_card_chain.append(BeginnerSteps.CARD_STEPS[i])
	stage.rewards().start_guided_offers(offers)
	stage.ensure_gold(_all_cards_price(offers))


## The card step after the one that runs, _back after the last.
func _next_card_step() -> StringName:
	if step == BeginnerSteps.CARD_TOWER:
		return BeginnerSteps.WATCH_TOWER
	var index := -1
	if step == BeginnerSteps.WATCH_TOWER:
		index = _card_chain.find(BeginnerSteps.CARD_TOWER)
	elif step != BeginnerSteps.CARD_RISE:
		index = _card_chain.find(step)
	return _card_chain[index + 1] if index + 1 < _card_chain.size() else _back


## True while one of BeginnerSteps.TRIGGERS has not come yet. One the account never came to waits for
## its moment in any later run, at any wave.
func _triggers_left() -> bool:
	return practice.is_empty() and (run_state.is_beginner or _is_over) and not _is_gone \
			and not (_mithril_given and _potion_given and _broken_told and _smithy_told and _weather_told
				and not _card_due and _scroll_at == INF and not _scroll_at_wave_end and not _cards_left() and not _cast_due)


## Notes the wave the Fortress first fell low in, for the Mithril lesson.
func _watch_fortress() -> void:
	if _mithril_given or _mithril_wave > 0:
		return
	var wall := stage.fortress()
	if wall != null and not wall.is_destroyed() and wall.health.get_health_ratio() <= data.mithril_at:
		_mithril_wave = maxi(wave_manager.current_wave, 1)


## The lesson whose moment has come: the Fortress has lost a fifth of its HP, or the commander half,
## and so on down the list. The Mithril lesson waits for the break after the wave that brought the
## Fortress down to its mark, as the cards do: the commander walks to the gate for the repair.
func _due_trigger() -> StringName:
	var wall := stage.fortress()
	if not _mithril_given and wall != null and not wall.is_destroyed() \
			and wall.health.get_health_ratio() <= data.mithril_at \
			and (wave_manager.wave_state == Enums.WaveState.PREP or (_mithril_wave > 0 and wave_manager.current_wave > _mithril_wave)):
		return BeginnerSteps.GIFT_MITHRIL
	var health := stage.hero_health()
	if not _potion_given and health != null and health.hp > 0 and health.get_health_ratio() < data.potion_under:
		return BeginnerSteps.GIFT_POTION
	if not _broken_told and _broken != &"":
		return BeginnerSteps.BROKEN_WEAPON
	if TimeManager.pausable_real_time >= _scroll_at:
		return BeginnerSteps.GIFT_SCROLL
	if not _smithy_told and _smithy_asked:
		if not TownStallPanel.is_any_open(get_tree()):
			_smithy_asked = false
		elif smithy_weapon() != &"":
			return BeginnerSteps.GIFT_SMITHY
	if _cards_due():
		return BeginnerSteps.CARD_RISE
	if _cast_lesson_due():
		return BeginnerSteps.CAST
	if _weather_due():
		return BeginnerSteps.WEATHER
	return &""


## The skill lesson left for later has a skill to use now, with enemies within the Battlecry's reach.
func _cast_lesson_due() -> bool:
	if not _cast_due or wave_manager.wave_state not in [Enums.WaveState.COMBAT, Enums.WaveState.BOSS_COMBAT]:
		return false
	return _has_skill() and stage.nearest_enemy_distance() <= _battle_cry_reach()


## The first weather of the account started a moment ago, its icon shows, and no boss is coming on:
## in a boss wave the lesson waits until the boss is on the map.
func _weather_due() -> bool:
	if _weather_told or TimeManager.pausable_real_time < _weather_at + data.weather_wait:
		return false
	var chip := _weather_chip()
	if chip == null or not chip.is_visible_in_tree():
		return false
	if wave_manager.is_boss_wave(wave_manager.current_wave):
		return wave_manager.wave_state == Enums.WaveState.BOSS_COMBAT
	return wave_manager.wave_state == Enums.WaveState.COMBAT


func _weather_chip() -> WeatherChip:
	return get_tree().get_first_node_in_group(WeatherChip.GROUP) as WeatherChip


func _on_weather_changed(id: StringName, _wave: int) -> void:
	if id != &"" and not _weather_told and _weather_at == INF:
		_weather_at = TimeManager.pausable_real_time


## A triggered lesson waits for scenes, cards, the dash and the Battlecry, and for anything that stops
## the fight; the aim of the cast is the one stop it may come over.
func _can_trigger(at: StringName) -> bool:
	if not _triggers_left() or gift != &"" or overlay != BeginnerSteps.OFF or _pick_at != INF:
		return false
	if _is_aside(at) or BeginnerSteps.SCENES.has(at) or BeginnerSteps.CARD_STEPS.has(at) \
			or at in [BeginnerSteps.CARD_RISE, BeginnerSteps.DASH, BeginnerSteps.TAUNT, BeginnerSteps.FIRST_ATTACK,
				BeginnerSteps.WHEEL_SWAP, BeginnerSteps.TAP_SWAP]:
		return false
	# The break before wave 2 lets the cards lesson in first, ahead of the call it leads to.
	if at == BeginnerSteps.COUNTDOWN2 and not (_quiet or prompt_pending()):
		return false
	var hero := stage.commander()
	if hero == null or hero.get(&"is_dead") or hero.call(&"is_in_hazard_room"):
		return false
	if wave_manager.wave_state == Enums.WaveState.BOSS_INTRO or TimeManager.is_paused or ScreenManager.has_dialog():
		return false
	return not stage.is_fight_frozen() or at == BeginnerSteps.CAST or step != at


func _look_for_trigger() -> void:
	if not _can_trigger(step):
		return
	var due := _due_trigger()
	if step == BeginnerSteps.COUNTDOWN2 and due != BeginnerSteps.CARD_RISE:
		return
	if due != &"":
		_start_aside(due)


## Stops the fight while the thing waits in the middle of the screen for a press, then flies to its
## place on the HUD.
func _give(item: StringName) -> void:
	gift = item
	_gift_waits = true
	_gift_until = INF
	stage.freeze_fight()
	gift_changed.emit(gift)


## True while what is handed over waits for the press that sends it on.
func gift_waits() -> bool:
	return gift != &"" and _gift_waits


## The press came: what is handed over flies to its place and lands there.
func let_gift_go() -> void:
	if not gift_waits():
		return
	_gift_waits = false
	_gift_until = TimeManager.pausable_real_time + data.gift_flight
	gift_released.emit()


## The thing is in its place: the action shows on the HUD, the item is in the bag.
func _land_gift() -> void:
	var landed := gift
	gift = &""
	_gift_until = INF
	_gift_waits = false
	match landed:
		BeginnerSteps.GIFT_DASH, BeginnerSteps.GIFT_BATTLE_CRY:
			_handed.append(landed)
		BeginnerSteps.GIFT_ITEM_MITHRIL:
			stage.ready_repair()
			# The break has no enemies: the commander is free to walk to where the repair works from.
			stage.unfreeze()
		BeginnerSteps.GIFT_ITEM_POTION:
			stage.supplies().give_potion()
		BeginnerSteps.GIFT_ITEM_SCROLL:
			stage.supplies().give_scroll()
		BeginnerSteps.GIFT_ITEM_MITHRIL_PACK:
			run_state.add_mithril(smithy_mithril)
			# Mithril spent meanwhile on the Fortress does not leave the repair short.
			stage.ensure_mithril(run_state.repair_full_cost(_smithy_weapon))
		BeginnerSteps.GIFT_SMITHY_CARD:
			_scroll_at = TimeManager.pausable_real_time + data.card_to_scroll
			if _card_froze:
				stage.unfreeze()
	if step == BeginnerSteps.DASH and get_striker() == null:
		# No swing waits for the dodge: the fight goes on until one comes.
		stage.unfreeze()
	gift_changed.emit(gift)


## The first weapon that breaks is told about once its lesson may come.
func _on_durability_changed(weapon_id: StringName, value: int, max_value: int) -> void:
	if _broken == &"" and max_value > 0 and value <= 0 and practice.is_empty():
		_broken = weapon_id


## The weapon that broke, for the HUD that shows it.
func broken_weapon() -> StringName:
	return _broken


func _on_fortress_repaired(_amount: int, _left: int) -> void:
	_repaired = true
	_repaired_now = true
	if practice.is_empty() and not _mithril_given:
		# Repaired with Mithril of their own before the lesson came: it has nothing left to show, and no
		# Mithril is handed over when the Fortress falls to BeginnerData.mithril_at later.
		_mithril_given = true
		mark_learned(BeginnerSteps.GIFT_MITHRIL)


## The Fortress bar is enlarged for the first emergency repair and the first full repair of an account.
func _on_fortress_hp_changed(hp: int, max_hp: int, delta: int) -> void:
	if delta <= 0 or not practice.is_empty() or _is_gone:
		return
	# The repair says what it was only after the HP changed.
	_tell_repair.call_deferred(hp - delta, hp, max_hp)


func _tell_repair(before: int, after: int, max_hp: int) -> void:
	var bag := stage.supplies()
	var kind := &"mithril" if _repaired_now else (&"full" if bag != null and bag.repair_used else &"")
	_repaired_now = false
	var lesson := StringName("repair_%s" % kind)
	# The Mithril lesson ends with its repair, whether the enlarged bar shows it again or not.
	if kind == &"mithril" and step == BeginnerSteps.GIFT_MITHRIL and _repair_done_at == INF:
		_repair_done_at = TimeManager.pausable_real_time + REPAIR_SETTLE
	if kind == &"" or _repairs_told.has(kind) or is_learned(lesson):
		return
	_repairs_told.append(kind)
	mark_learned(lesson)
	bar_shown.emit(&"fortress", true, before, after, max_hp)


func _on_hero_hp_changed(hp: int, _max_hp: int) -> void:
	_hero_hp_before = _hero_hp
	_hero_hp = hp


## The first potion drunk after the one handed over is shown on the enlarged HP bar.
func _on_potion_used() -> void:
	_drunk += 1
	if _potion_handed and not _potion_told and practice.is_empty():
		_potion_told = true
		var health := stage.hero_health()
		bar_shown.emit(&"hero", true, _hero_hp_before, _hero_hp, health.max_hp if health != null else _hero_hp)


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
	# The walking lesson counts from the first press of a movement key, wherever it leads.
	if step == BeginnerSteps.MOVE and _moved_at == INF:
		var input: Variant = hero.command_input()
		if input != null and input.get_move_vector() != Vector2.ZERO:
			_moved_at = TimeManager.pausable_real_time
	if step == BeginnerSteps.CAST and stage.is_fight_frozen() and not _cast and not TimeManager.is_paused:
		hero.poll_frozen_skill()
	if step == BeginnerSteps.TAUNT and TimeManager.pausable_real_time < _cry_kept_until:
		if hero.battle_cry_cooldown() > 0.0:
			_cry_kept_until = 0.0
		elif not stage.is_fight_frozen() and not bool(hero.get(&"is_using_skill")) and not bool(hero.get(&"is_dodging")):
			# A skill used just before held the key back: it goes off as soon as the skill is over.
			hero.command_input().register_press(&"battle_cry")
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
		return BeginnerSteps.SPEED_WAIT if TimeManager.get_time_scale() > 1 and not _is_wave_over(_speed_wave) else _back
	if step == BeginnerSteps.SPEED_WAIT and TimeManager.get_time_scale() > 1 and not _is_wave_over(_speed_wave):
		return BeginnerSteps.SPEED_DOWN
	if practice.is_empty() and BeginnerSteps.CARD_LESSON.has(step):
		return _next_card_step()
	if BeginnerSteps.ASIDES.has(step):
		return _back
	if step == BeginnerSteps.REPAIR and not _repaired and not stage.fortress().is_full():
		# Pushed out of range before the repair.
		return BeginnerSteps.GO_REPAIR
	if BeginnerSteps.WAVE2.has(step) and wave_manager.waves_cleared >= 2:
		return BeginnerSteps.FREE
	return BeginnerSteps.next(step, not practice.is_empty())


## Metres from the commander an enemy is caught by the Battlecry.
func _battle_cry_reach() -> float:
	var stats: Variant = stage.commander().get(&"stats")
	return stats.battle_cry_radius if stats != null else 6.0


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
	if _quiet and step in BeginnerSteps.ONCE_SKIPPED:
		return true
	if BeginnerSteps.CARD_STEPS.has(step):
		if practice.is_empty():
			return stage.rewards().guided_left() < _card_chain.size() - _card_chain.find(step)
		return stage.rewards().guided_left() < data.card_offers.size() - BeginnerSteps.CARD_STEPS.find(step)
	var in_town := stage.town().in_town
	var bag := stage.supplies()
	match step:
		BeginnerSteps.MOVE:
			return TimeManager.pausable_real_time - _moved_at >= data.move_time
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			return not guided_slot().is_free()
		BeginnerSteps.BUILD_REST:
			return stage.builds().get_placements_left() <= 0
		BeginnerSteps.VIEW, BeginnerSteps.VIEW_BACK:
			var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
			return rig == null or (_view_ready and rig.is_third_person() == (step == BeginnerSteps.VIEW))
		BeginnerSteps.LURE_APPROACH:
			return stage.lure_struck
		BeginnerSteps.LURE:
			if stage.is_siege_taunted():
				return true
			# Let the player try again if the area missed all the skeletons.
			if stage.commander().battle_cry_time_left() <= 0.0 and stage.commander().battle_cry_cooldown() > 0.0:
				stage.ready_battle_cry()
			return false
		BeginnerSteps.LURE_WAIT:
			return stage.commander().battle_cry_time_left() <= 0.0
		BeginnerSteps.FIRST_ATTACK:
			return not stage.is_fight_frozen() and bool(stage.commander().get(&"is_attacking"))
		BeginnerSteps.COUNTDOWN, BeginnerSteps.COUNTDOWN2:
			return wave_manager.wave_state == Enums.WaveState.COMBAT
		BeginnerSteps.LEAVE_TOWN:
			# Out along the trail on the ground, a little way past the gate.
			return not in_town and (_quiet or stage.past_gate() >= data.leave_distance)
		BeginnerSteps.DEFEND_OUT, BeginnerSteps.LEAVE_AGAIN:
			return not in_town
		BeginnerSteps.WAIT_ENEMY:
			# A swing that comes while the commander dodges misses anyway: the next one is stopped.
			return _is_wave_over(1) or (stage.find_striker() != null and not stage.commander().get(&"is_dodging"))
		BeginnerSteps.DASH:
			return _dashed
		BeginnerSteps.WAIT_CRY:
			# The Battlecry is handed over all the same if the wave reaches the Fortress or falls first.
			return stage.nearest_enemy_distance() <= _battle_cry_reach() or _is_wave_over(maxi(1, _dash_wave) + 1) \
					or stage.fortress().health.hp < _wall_hp
		BeginnerSteps.GIFT_MITHRIL:
			# A Fortress mended or lost some other way has nothing left to repair.
			var wall := stage.fortress()
			if _repair_done_at == INF and gift == &"" and (wall.is_full() or wall.is_destroyed()):
				return true
			return TimeManager.pausable_real_time >= _repair_done_at
		BeginnerSteps.GIFT_POTION:
			return gift == &""
		BeginnerSteps.GIFT_SMITHY:
			# A smithy closed some other way ends the lesson too: the fight would stay frozen.
			return gift == &"" and (run_state.get_durability(_smithy_weapon) >= run_state.get_max_durability(_smithy_weapon)
					or not TownStallPanel.is_any_open(get_tree()))
		BeginnerSteps.BROKEN_WEAPON, BeginnerSteps.GIFT_SCROLL:
			return gift == &""
		BeginnerSteps.WEATHER:
			var chip := _weather_chip()
			if chip == null or not chip.is_visible_in_tree():
				return true
			if _weather_read_at == INF and chip.is_tip_shown():
				_weather_read_at = TimeManager.pausable_real_time
			# A phone opens the list with a tap, which stays open: the fight moves on at once.
			if PhoneInput.enabled:
				return _weather_read_at != INF
			return TimeManager.pausable_real_time >= _weather_read_at + data.weather_read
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
			var drawer := _reward_drawer()
			if drawer == null:
				return false
			if drawer.opened:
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
			if practice.is_empty():
				if stage.is_fight_frozen() or stage.commander().battle_cry_cooldown() <= 0.0:
					return false
				if _cried_at == INF:
					_cried_at = TimeManager.pausable_real_time
				return TimeManager.pausable_real_time - _cried_at >= data.cry_to_cast
			if stage.living_siege().is_empty():
				return true
			# A unit can enter the circle late. Wait for the actual zone to expire.
			_pulled_siege = _pulled_siege or stage.is_siege_taunted()
			return _pulled_siege and stage.commander().can_wait_for_skill()
		BeginnerSteps.CAST:
			if practice == &"skills":
				var runner := _skill_runner()
				if not _cast or (stage.commander() as COMMANDER).is_using_skill or (runner != null and runner.is_effect_running(0)):
					return false
				if _cast_finished == INF:
					_cast_finished = TimeManager.pausable_real_time
				return TimeManager.pausable_real_time - _cast_finished >= 2.0
			if practice.is_empty():
				var runner := _skill_runner()
				return _cast or runner == null or runner.get_skill_id(0) == &""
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
			return TimeManager.get_time_scale() >= TimeManager.SCALE_MAX or _is_wave_over(_speed_wave) \
					or stage.nearest_enemy_distance() <= data.speed_down_at
		BeginnerSteps.SPEED_WAIT:
			return _is_wave_over(_speed_wave) or TimeManager.get_time_scale() == 1 \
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


## The step left is over: what it taught is learned now, never as it starts, so a run left in the
## middle of a lesson teaches it again.
func _finish_step(left: StringName, next: StringName) -> void:
	if left == BeginnerSteps.DASH:
		_dash_wave = maxi(1, wave_manager.current_wave)
	elif left == BeginnerSteps.TAUNT:
		_cry_wave = maxi(1, wave_manager.current_wave)
	if not practice.is_empty() or left == BeginnerSteps.OFF:
		return
	match left:
		BeginnerSteps.CAST:
			# Credit the lesson board independently. The opening still has just one checkpoint, and an
			# empty slot that let the step pass teaches nothing.
			if _cast or _cast_before:
				SaveManager.mark_lesson_done(&"skills")
			_cast_done = _cast or _cast_before
			if _cast_done:
				mark_learned(_once_key(BeginnerSteps.CAST))
			# With no skill to use yet, the lesson waits for one, once the Battlecry is learned.
			_cast_due = not _cast_done and is_learned(_once_key(BeginnerSteps.TAUNT))
		BeginnerSteps.CALL_WAVE:
			if _weapon != &"":
				mark_learned(BeginnerSteps.LESSON_WEAPON)
		BeginnerSteps.SWAP_PICK:
			mark_learned(BeginnerSteps.LESSON_SWAP)
	# A skill used before its lesson teaches it all the same.
	if run_state.is_beginner and left in BeginnerSteps.ONCE_STEPS and (not _quiet or left == BeginnerSteps.CAST) \
			and (left != BeginnerSteps.CAST or _cast_done):
		mark_learned(_once_key(left))
	if left in [BeginnerSteps.GIFT_MITHRIL, BeginnerSteps.GIFT_POTION, BeginnerSteps.GIFT_SMITHY]:
		mark_learned(left)
	# The broken weapon is learned with the rest of its chain, the card about the smithy and the Recall
	# Scroll: a run left before the scroll tells it all again the next time a weapon breaks.
	if left == BeginnerSteps.GIFT_SCROLL:
		mark_learned(BeginnerSteps.BROKEN_WEAPON)
	if left == BeginnerSteps.GIFT_MITHRIL:
		stage.marks.hide_gate()
	# Learned once its effects showed, not when the icon went away first.
	if left == BeginnerSteps.WEATHER and _weather_read_at != INF:
		mark_learned(left)
	if BeginnerSteps.SPEED_STEPS.has(left) and not BeginnerSteps.SPEED_STEPS.has(next):
		mark_learned(BeginnerSteps.SPEED_UP)
	if BeginnerSteps.CARD_LESSON.has(left) and not BeginnerSteps.CARD_LESSON.has(next):
		mark_learned(BeginnerSteps.LESSON_CARDS)
	# The opening is done once the skill was used and the cards are learned, whichever came last.
	if _cast_done and cards_learned() and is_learned(_once_key(BeginnerSteps.TAUNT)) and run_state.is_beginner \
			and not is_learned(BeginnerSteps.LESSON_BASICS):
		mark_learned(BeginnerSteps.LESSON_BASICS)


## Sets a step up and tells the HUD. The flags it waits for start over here.
func _go(next: StringName) -> void:
	_finish_step(step, next)
	if next == BeginnerSteps.VIEW:
		_return_to_top_down()
	step = next
	_set_quiet()
	_view_ready = false
	_prompt_at = 0.0
	if practice.is_empty() and step in BeginnerSteps.AFTER_ACTION:
		_prompt_at = TimeManager.pausable_real_time + (data.call_after if step == BeginnerSteps.COUNTDOWN2 else ACTION_REST)
	_scene_over = false
	if not _allows_speed():
		TimeManager.reset_time_scale()
	match step:
		BeginnerSteps.MOVE:
			stage.hold_gate(true)
			_moved_at = INF
		BeginnerSteps.BUILD_ARROW, BeginnerSteps.BUILD_CANNON:
			if _quiet:
				stage.free_build()
			else:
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
		BeginnerSteps.FIRST_ATTACK:
			if not _quiet:
				stage.hold_gate(true)
				stage.commander().command_input().clear_held()
				stage.freeze_fight()
		BeginnerSteps.COUNTDOWN:
			wave_manager.clock_held = false
			# Got this far in an earlier run: the opening clock runs on as in any run, the gate stays open.
			if not (practice.is_empty() and _opens_as_usual):
				# In combat practice the commander must be able to leave town after reviving.
				stage.hold_gate(practice != &"combat")
				if practice == &"combat":
					_wait_for_wave_button()
				wave_manager.restart_prep_clock(7.0 if practice == &"combat" else data.first_wave_countdown)
		BeginnerSteps.WATCH_WAVE1:
			wave_manager.clock_held = true
			_play_wave(1, data.wave1_glide)
			_wave_size = wave_manager.spawn_queue.size() + stage.living_enemies().size()
			_count_hordes()
		BeginnerSteps.DASH:
			_dashed = false
			if not _quiet and stage.find_striker() != null:
				_striker = stage.find_striker()
				stage.freeze_fight()
			if practice.is_empty() and not _quiet:
				_give(BeginnerSteps.GIFT_DASH)
		BeginnerSteps.ATTACK:
			# However the dodge came about, the fight never stays stopped.
			stage.unfreeze()
			_dash_horde = _horde_of(_striker if is_instance_valid(_striker) else _nearest_foe())
		BeginnerSteps.CARD_RISE:
			if practice.is_empty():
				_start_cards()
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
			_cried_at = INF
			stage.ready_battle_cry()
			if practice.is_empty() and not _quiet:
				_give(BeginnerSteps.GIFT_BATTLE_CRY)
			else:
				stage.hold_gate(true)
				stage.harden_siege()
		BeginnerSteps.GIFT_MITHRIL:
			_mithril_given = true
			_repaired = false
			_repair_done_at = INF
			_give(BeginnerSteps.GIFT_ITEM_MITHRIL)
		BeginnerSteps.GIFT_POTION:
			_potion_given = true
			_potion_handed = true
			_give(BeginnerSteps.GIFT_ITEM_POTION)
		BeginnerSteps.GIFT_SMITHY:
			_smithy_told = true
			_smithy_weapon = smithy_weapon()
			smithy_mithril = run_state.repair_full_cost(_smithy_weapon)
			_give(BeginnerSteps.GIFT_ITEM_MITHRIL_PACK)
		BeginnerSteps.BROKEN_WEAPON:
			_broken_told = true
			_give(BeginnerSteps.GIFT_BROKEN)
			# The card about the smithy is for an account that never mended a weapon.
			_card_due = not is_learned(BeginnerSteps.LESSON_REPAIRED)
			_scroll_at_wave_end = not _card_due
		BeginnerSteps.GIFT_SCROLL:
			_scroll_at = INF
			_give(BeginnerSteps.GIFT_ITEM_SCROLL)
		BeginnerSteps.WEATHER:
			_weather_told = true
			_weather_read_at = INF
		BeginnerSteps.CAST:
			_cast = false
			_cast_due = false
			if not _quiet:
				stage.ready_skills()
			if practice.is_empty() and not _quiet:
				# The fight stands still for the aim.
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
			if _quiet:
				# Learned in an earlier run: the clock runs down as in any break, nothing waits for the call.
				_return_to_top_down()
			else:
				_wait_for_wave_button()
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(data.second_wave_countdown)
		BeginnerSteps.WATCH_WAVE2:
			wave_manager.clock_held = true
			stage.hold_gate(false)
			# The wave after the one the dash was handed over in.
			_play_wave(maxi(1, _dash_wave) + 1, data.wave2_glide)
		BeginnerSteps.WAIT_CRY:
			# Or they would shoot the wave down before it comes within reach of the Battlecry.
			if not _quiet:
				stage.freeze_towers()
			_wall_hp = stage.fortress().health.hp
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
			_handed.append_array([BeginnerSteps.GIFT_DASH, BeginnerSteps.GIFT_BATTLE_CRY])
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
			# Or the enemies would come near before the button is pressed.
			stage.freeze_fight()
		BeginnerSteps.SPEED_WAIT:
			stage.unfreeze()
			# Or they would shoot down the last ones before the lesson about slowing down.
			stage.freeze_towers()
		BeginnerSteps.SPEED_DOWN:
			stage.freeze_fight()
		BeginnerSteps.CALL_WAVE:
			# The swap lesson just before only let the weapon change one way.
			stage.teach_swap(&"")
			wave_manager.clock_held = false
			wave_manager.restart_prep_clock(data.free_time_after_repair)
			_call_until = TimeManager.pausable_real_time + data.call_hint_time
		BeginnerSteps.CARD_MORE:
			_picked = false
		BeginnerSteps.WHEEL_SWAP:
			_set_overlay(BeginnerSteps.OFF)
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


func _return_to_top_down() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null and rig.is_third_person_chosen():
		rig.toggle_view()


func _wait_for_wave_button() -> void:
	_return_to_top_down()
	wave_manager.wait_for_early_call = true


func _play_wave(wave: int, glide: float) -> void:
	wave_manager.start_guided_wave()
	if _quiet:
		_scene_over = true
		return
	if await stage.play_spawn_view(wave, glide):
		_scene_over = true


func _play_tower() -> void:
	if _quiet:
		_scene_over = true
		return
	# Restore the overhead view before guided_slots() sorts by the active camera.
	_return_to_top_down()
	if await stage.play_tower_view(&"arrow"):
		_scene_over = true


func _play_card_rise() -> void:
	if _quiet:
		_scene_over = true
		return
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


## What these guided card sets cost together, with the rerolls they allow.
func _all_cards_price(offers: Array[Dictionary]) -> int:
	var rewards := stage.rewards()
	var price := 0
	for offer in offers:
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
	if gift != &"":
		gift = &""
		_gift_until = INF
		_gift_waits = false
		gift_changed.emit(gift)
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
	if overlay == BeginnerSteps.REVIVE_BUFF and not _is_gone and practice.is_empty():
		# The fall is over once its buff was read: learned only then.
		mark_learned(BeginnerSteps.LESSON_FALL)
	overlay = next
	overlay_changed.emit(overlay)


func _on_wave_cleared(wave: int) -> void:
	if practice == &"combat" and wave == 3:
		wave_manager.clock_held = true
		_cleared_at = TimeManager.pausable_real_time
	elif practice == &"" and wave == data.last_wave:
		_cleared_at = TimeManager.pausable_real_time
		SaveManager.mark_beginner_done()


## The first boss weapon of the account is the one its lesson about changing weapons lights. It comes
## at full durability, as in any run; only the smithy practice hands over a worn one.
func _on_weapon_gained(id: StringName) -> void:
	if _is_gone or practice != &"" or _weapon != &"" or is_learned(BeginnerSteps.LESSON_WEAPON):
		return
	if not _is_over and wave_manager.current_wave != data.last_wave:
		return
	_weapon = id


func _on_time_scale_changed(scale: int) -> void:
	if scale > 1 and is_active() and not _allows_speed():
		TimeManager.reset_time_scale.call_deferred()
	elif scale > 1 and not _speed_told and practice.is_empty() and not BeginnerSteps.SPEED_STEPS.has(step):
		# Found on their own: nothing left to teach.
		_speed_told = true
		mark_learned(BeginnerSteps.SPEED_UP)


#region The first fall
func _on_commander_died() -> void:
	# A lesson in the fight ends with the one it is for, cut short.
	if _is_aside(step):
		_end_aside(false)
	if _is_gone or practice != &"" or is_learned(BeginnerSteps.LESSON_FALL) or _fell_once:
		return
	_fell_once = true
	_pick_at = TimeManager.pausable_real_time + GameConfig.revive_pick_delay


func _explain_first_pick() -> void:
	var revive := stage.revive()
	if step != BeginnerSteps.FREE and step != BeginnerSteps.OFF:
		return
	if revive == null or not revive.counting or revive.picked != CommanderRevive.BUFF_NONE:
		return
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
	if _is_gone or not _fell_once or _buff_told:
		return
	_buff_told = true
	if stage.revive().buff != CommanderRevive.BUFF_NONE:
		_buff_told_at = TimeManager.pausable_real_time
		_set_overlay(BeginnerSteps.REVIVE_BUFF)
	else:
		# No buff to tell about: the fall is over with the revive.
		mark_learned(BeginnerSteps.LESSON_FALL)


## The buff starts to run at the gate: told, done.
func _on_town_state_changed(inside: bool) -> void:
	if not inside and overlay == BeginnerSteps.REVIVE_BUFF:
		_set_overlay(BeginnerSteps.OFF)
#endregion
