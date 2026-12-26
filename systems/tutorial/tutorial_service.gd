class_name TutorialService
extends Node
## The guided tutorial run (RunState.is_tutorial), played in its own scene (RunLoader.TUTORIAL_SCENE):
## the arena with one enemy in wave 1 and no wave clock, nothing of it saved. It is cut into lessons
## (LESSONS), picked one at a time on the menu's lesson board (RunLoader.lesson): a lesson plays only
## its own steps, the others count as done from the start. The first lesson is required before the
## real run opens. All the steps, in order:
##   build a tower and start wave 1, finish the enemy with the commander, speed the game up to x2
##   and back to x1, buy a skill and use it (a passive or stat card: see what it raised in the
##   character panel), walk into the quarter through the gate, buy a potion, buy a
##   scroll, repair a boss weapon at the smithy three times (a little worn, worn by more than one
##   Mithril mends, broken), drink the potion, then, put back outside the walls, read the scroll to
##   come back.
## Each step is the first one not done yet, so doing something early simply skips that step later.
## The countdown waits for the first tower, and once wave 1 is over no other wave comes. When every
## step of the lesson is done the run pauses on the finish card; its button saves the lesson as done
## and goes back to the menu's lesson board. Skip leaves the lesson unfinished. The HUD only shows
## what it says.

signal step_changed(step: StringName)
## The step waited too long without progress, so the hint is shown again.
signal reminded(step: StringName)

const BUILD := &"build"
const FIGHT := &"fight"
const SPEED := &"speed"
const SPEED_BACK := &"speed_back"
const SKILL := &"skill"
const USE_SKILL := &"use_skill"
## PC only: T turns the view to the third-person one behind the commander, T again turns it back.
## Phones have no view toggle and skip it.
const CAMERA := &"camera"
## The merge group of the view step's banner, which stays up for the whole step.
const CAMERA_BANNER := &"tutorial_camera"
## Instead of USE_SKILL after a passive or stat card, in the same place of the step bar.
const VIEW_STATS := &"view_stats"
const TOWN := &"town"
## One step for the shop and the smithy, in either order: until a stall is opened it points at the
## stalls still to do; an open stall turns it into that stall's parts (BUY_*, REPAIR_*), which hold
## the stall open until they are all done. A stall done closes and stays shut for the tutorial.
const STALLS := &"stalls"
const BUY_POTION := &"buy_potion"
const BUY_SCROLL := &"buy_scroll"
## The smithy, on a boss weapon the tutorial hands over worn: by less than one Mithril mends, by
## more, then broken.
const REPAIR_SMALL := &"repair_small"
const REPAIR_BIG := &"repair_big"
const REPAIR_BROKEN := &"repair_broken"
## The Fortress, shown under attack for the step, then mended with Mithril near its walls.
const REPAIR_FORTRESS := &"repair_fortress"
## Parts of the Fortress step: skeletons hit the walls while the view looks on, then the repair
## button is lit, then the Fortress bar while it fills.
const FORTRESS_ATTACK := &"attack"
const FORTRESS_BUTTON := &"button"
const FORTRESS_BAR := &"bar"
const USE_POTION := &"use_potion"
const USE_SCROLL := &"use_scroll"
## Every step is done: the finish card is up.
const DONE := &"done"
const OFF := &""
## The short pause after a step is done, before the next one shows: the hint and the spotlight go
## away, then the next step comes in, so one step does not run straight into the next.
const BETWEEN := &"between"
## Steps done in one open window (the shop, the smithy): they follow on with no pause, so the
## spotlight stays on the window and only its ring moves to the next row or button.
const SAME_WINDOW: Array[Array] = [[BUY_POTION, BUY_SCROLL], [REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN]]
## The steps the player is told about, in order; the hint shows "step n of this many".
const STEPS: Array[StringName] = [BUILD, FIGHT, SPEED, SPEED_BACK, SKILL, USE_SKILL, CAMERA, TOWN, STALLS,
	REPAIR_FORTRESS, USE_POTION, USE_SCROLL]
## The parts of STALLS done in each stall, in order.
const SHOP_PARTS: Array[StringName] = [BUY_POTION, BUY_SCROLL]
const SMITHY_PARTS: Array[StringName] = [REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN]
## The lessons of the lesson board, in order: id (tutorial.lesson.<id>.* strings), the steps it
## plays, and required for the one that opens the real run. Each step belongs to one lesson.
const LESSONS: Array[Dictionary] = [
	{"id": &"basics", "steps": [BUILD, FIGHT, SKILL, USE_SKILL], "required": true},
	{"id": &"speed", "steps": [SPEED, SPEED_BACK, CAMERA]},
	{"id": &"market", "steps": [TOWN, STALLS]},
	{"id": &"fortress", "steps": [REPAIR_FORTRESS, USE_POTION, USE_SCROLL]},
]
## What the player has done (see _done) once each step is behind them: a lesson starts with these
## set for every step it does not play.
const STEP_FLAGS := {
	BUILD: [&"tower", &"wave"],
	FIGHT: [&"kill", &"wave_over"],
	SPEED: [&"fast"],
	SPEED_BACK: [&"slow"],
	SKILL: [&"skill"],
	USE_SKILL: [&"skill_used"],
	CAMERA: [&"camera_third", &"camera_back"],
	TOWN: [&"town"],
	STALLS: [&"potion_bought", &"scroll_bought", REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN],
	REPAIR_FORTRESS: [&"fortress_repaired"],
	USE_POTION: [&"potion_used"],
	USE_SCROLL: [&"recalled"],
}
## The steps of the lesson being played; empty outside a lesson (every step then plays).
static var lesson_steps: Array[StringName] = []
## Steps that wait on the player alone, so they are reminded after a while.
const REMINDED: Array[StringName] = [BUILD, SPEED, SPEED_BACK, SKILL, USE_SKILL, VIEW_STATS, CAMERA, TOWN, STALLS, BUY_POTION, BUY_SCROLL,
	REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN, REPAIR_FORTRESS, USE_POTION, USE_SCROLL]
## Keyboard actions of the run the tutorial holds back: during a step only the ones it lists in
## STEP_KEYS work (pause always does). Mouse clicks are held back by TutorialSpotlight instead,
## outside the place the step points at.
const HELD_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right",
	&"dodge", &"battle_cry", &"skill_1", &"skill_2", &"skill_3", &"weapon_swap", &"emergency_repair",
	&"slot_highlight_toggle", &"use_potion", &"use_scroll", &"interact", &"character_status",
	&"show_ranges", &"toggle_hud"]
const MOVE: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"dodge"]
## The keys each step lets through. USE_SCROLL inside the quarter uses WALK_OUT instead.
const STEP_KEYS := {
	BUILD: [&"slot_highlight_toggle", &"show_ranges"],
	FIGHT: MOVE + [&"emergency_repair", &"show_ranges"],
	USE_SKILL: MOVE + [&"skill_1", &"skill_2", &"skill_3"],
	CAMERA: MOVE,
	VIEW_STATS: [&"character_status"],
	TOWN: MOVE + [&"interact"],
	STALLS: MOVE + [&"interact"],
	# A stall's parts run with its window open, which cannot be left before they are done.
	BUY_POTION: [],
	BUY_SCROLL: [],
	REPAIR_SMALL: [],
	REPAIR_BIG: [],
	REPAIR_BROKEN: [],
	REPAIR_FORTRESS: [&"emergency_repair"],
	USE_POTION: [&"use_potion"],
	USE_SCROLL: [&"use_scroll"],
}
const WALK_OUT: Array[StringName] = MOVE + [&"interact"]
## Share of max HP the commander is left with when the potion step starts, so the potion can be drunk.
const POTION_STEP_HP := 0.55
## The boss weapon the repair steps hand over, and the durability it has lost at the start of each:
## less than one Mithril mends, more than that, and all of it (-1).
const REPAIR_WEAPON := &"burn"
const REPAIR_LOSS := {REPAIR_SMALL: 4, REPAIR_BIG: 25, REPAIR_BROKEN: -1}
## Share of max HP the Fortress is left with when its repair step starts.
const FORTRESS_STEP_HP := 0.6
## The skeletons shown hitting the Fortress, and the beats of that scene in real seconds: the glide
## out, the attack, the skeletons fading, the glide back, and the bar lit after the repair.
const FORTRESS_ATTACKER := &"grunt"
const FORTRESS_ATTACKERS := 3
const FORTRESS_GLIDE := 0.9
const FORTRESS_ATTACK_TIME := 2.4
const FORTRESS_FADE := 0.35
const FORTRESS_BAR_TIME := 1.8
## How much wider the view is while it looks at the Fortress.
const FORTRESS_VIEW_SCALE := 1.35
## How far past their melee slots the skeletons stand, so the wall's model does not hide them.
const FORTRESS_STAND_OUT := 1.6
## The market lesson starts the commander this many metres out from the gate, so walking to it is
## part of the lesson.
const MARKET_START_DISTANCE := 9.0

@export var enabled: bool = true
## How far from the commander, toward the enemy lanes, the tutorial's enemy appears.
@export var enemy_distance: float = 7.0

var step: StringName = OFF
## The stall whose parts STALLS runs, empty before one is opened; it stays until its parts are done.
var _open_stall: StringName = &""
## Real seconds of the pause between two steps; 0 moves on at once (the tests).
var step_gap := 0.9
var _step_since := 0.0
## What the player has done so far: tower, wave, kill, wave_over, fast, slow, skill, passive,
## skill_used, town, potion_bought, scroll_bought, repair_small, repair_big, repair_broken,
## fortress_repaired, potion_used, recalled.
var _done := {}
## Where the commander is and what it carries, to tell a purchase from a potion drunk.
var _in_town := false
var _potions := 0
var _scrolls := 0
## Which part of the Fortress step runs (FORTRESS_*), empty outside it.
var fortress_phase: StringName = &""
## False while the lesson's intro card is up: the lesson only starts (the Fortress scene, the hurt
## commander, the step's own set-up) once its Practice button is pressed (start_practice).
var practicing := true
## The step whose set-up waits for the Practice button.
var _waiting_step: StringName = &""
var _attackers: Array[Node3D] = []


func _ready() -> void:
	if not enabled:
		set_process(false)
		return
	add_to_group(&"tutorial")
	EventBus.run_started.connect(begin_if_needed)
	EventBus.run_ended.connect(_on_run_ended.unbind(2))
	EventBus.tower_built.connect(_mark.bind(&"tower").unbind(2))
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.time_scale_changed.connect(_on_time_scale_changed)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.skill_cast.connect(_mark.bind(&"skill_used").unbind(5))
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.supplies_changed.connect(_on_supplies_changed)
	EventBus.potion_used.connect(_mark.bind(&"potion_used"))
	EventBus.weapon_repaired.connect(_on_weapon_repaired)
	EventBus.fortress_repaired.connect(_on_fortress_repaired.unbind(2))
	EventBus.scroll_travel_arrived.connect(_mark.bind(&"recalled"))
	EventBus.camera_view_changed.connect(_on_camera_view_changed)
	EventBus.town_stall_requested.connect(_on_stall_requested)
	set_process(false)


func _process(_delta: float) -> void:
	if step in REMINDED and TimeManager.pausable_real_time - _step_since >= GameConfig.tutorial_remind_seconds:
		_step_since = TimeManager.pausable_real_time
		reminded.emit(step)


## Starts the steps of the lesson picked on the board when this run is the tutorial run.
func begin_if_needed() -> void:
	_done.clear()
	_open_stall = &""
	_waiting_step = &""
	# Without an intro card (a test scene) the lesson starts at once.
	practicing = get_tree().get_first_node_in_group(LessonIntro.GROUP) == null
	_in_town = false
	_potions = 0
	_scrolls = 0
	if not _is_tutorial_run():
		lesson_steps = []
		_set_step(OFF)
		return
	var lesson := lesson_of(RunLoader.lesson)
	lesson_steps.assign(lesson.get("steps", []))
	for each_step: StringName in STEP_FLAGS:
		if not each_step in lesson_steps:
			for flag: StringName in STEP_FLAGS[each_step]:
				_done[flag] = true
	if not GameConfig.recall_scroll_enabled:
		_done[&"scroll_bought"] = true
		_done[&"recalled"] = true
	if USE_POTION in lesson_steps or USE_SCROLL in lesson_steps:
		# After the commander's own reset at run start.
		_hand_supplies.call_deferred()
	if TOWN in lesson_steps:
		_start_far_from_gate.call_deferred()
	_set_step(_next_step())
	_enter(step)


## The lesson with this id; the first (required) one for an unknown id.
static func lesson_of(id: StringName) -> Dictionary:
	for lesson: Dictionary in LESSONS:
		if lesson.id == id:
			return lesson
	return LESSONS[0]


## The lesson being played; the first one outside a lesson.
func lesson() -> Dictionary:
	return lesson_of(RunLoader.lesson)


## Puts the commander out in the field, away from the gate, for the market lesson.
func _start_far_from_gate() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var fortress := get_tree().get_first_node_in_group(EmergencyRepair.FORTRESS_GROUP) as Node3D
	var area := TownArea.find(get_tree())
	if commander == null or fortress == null or area == null or area.outside_gate == null:
		return
	var out := fortress.global_basis.x.normalized()
	commander.global_position = area.outside_gate.global_position + out * MARKET_START_DISTANCE
	# The body itself never turns (its movement and run animation read in its own frame); only the
	# aim pivot faces the gate.
	var pivot := commander.get(&"_aim_pivot") as Node3D
	if pivot != null:
		pivot.rotation.y = atan2(-out.x, -out.z)


## The potion and the scroll a lesson that uses them hands over, when the market lesson is not part
## of it.
func _hand_supplies() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var supplies := commander.get(&"town_supplies") as TownSupplies if commander != null else null
	if supplies == null:
		return
	supplies.potions = maxi(supplies.potions, 1)
	if GameConfig.recall_scroll_enabled:
		supplies.scrolls = maxi(supplies.scrolls, 1)
	supplies.call(&"_changed")


func is_active() -> bool:
	return step != OFF


## The countdown to wave 1 waits for the first tower; after wave 1 no other wave comes.
func is_wave_locked() -> bool:
	return is_active() and (not has_tower() or _done.has(&"wave_over"))


## A tower stands on the wall: the build step then points at the start button.
func has_tower() -> bool:
	return _done.has(&"tower")


## The commander is inside the quarter, so the scroll step first sends it out through the gate.
func is_in_town() -> bool:
	return _in_town


## False for a run key the current step holds back (see HELD_ACTIONS).
func allows(action: StringName) -> bool:
	if not is_active() or not action in HELD_ACTIONS or step == BETWEEN:
		return true
	if step == REPAIR_FORTRESS and fortress_phase != FORTRESS_BUTTON:
		return false
	var keys: Array = WALK_OUT if step == USE_SCROLL and _in_town else STEP_KEYS.get(step, [])
	return action in keys


## True when the tutorial of the tree holds the action back; for the polled keys (movement).
static func holds(tree: SceneTree, action: StringName) -> bool:
	var service := tree.get_first_node_in_group(&"tutorial") as TutorialService
	return service != null and not service.allows(action)


## True while the tutorial of the tree keeps the reward drawer shut: every step before the one that
## buys a skill, so the first offer does not open over building and fighting.
static func holds_drawer(tree: SceneTree) -> bool:
	var service := tree.get_first_node_in_group(&"tutorial") as TutorialService
	if service == null or not is_step(service.step):
		return false
	# A lesson without the skill step keeps the drawer shut all along.
	return index_of(SKILL) < 0 or index_of(service.step) < index_of(SKILL)


## Clicks outside the step's place are held back, except while fighting and casting, where the
## mouse attacks and aims.
func holds_clicks() -> bool:
	return is_step(step) and step != FIGHT and step != USE_SKILL and step != CAMERA


## The index of the current step from 1, for "step n of m".
func step_number() -> int:
	return index_of(step) + 1


## Where a step stands in steps(), -1 for none; VIEW_STATS stands where USE_SKILL does, and the
## stall parts where STALLS does.
static func index_of(of_step: StringName) -> int:
	if of_step in SHOP_PARTS or of_step in SMITHY_PARTS:
		of_step = STALLS
	return steps().find(USE_SKILL if of_step == VIEW_STATS else of_step)


## True while a stall's tutorial parts are under way: its window stays open.
func holds_stall(stall: StringName) -> bool:
	return is_active() and step in _parts_of(stall)


## True once a stall's parts are done in the tutorial: it does not open again.
func stall_finished(stall: StringName) -> bool:
	if not is_active():
		return false
	for part in _parts_of(stall):
		if not _part_done(part):
			return false
	return true


## True when a stall may not open now: it is done, or the other stall's parts are under way.
func stall_locked(stall: StringName) -> bool:
	if not is_active():
		return false
	if stall_finished(stall):
		return true
	return (step in SHOP_PARTS or step in SMITHY_PARTS) and not step in _parts_of(stall)


static func _parts_of(stall: StringName) -> Array[StringName]:
	if stall == TownArea.STALL_SHOP:
		return SHOP_PARTS
	if stall == TownArea.STALL_SMITHY:
		return SMITHY_PARTS
	return []


func _part_done(part: StringName) -> bool:
	match part:
		BUY_POTION:
			return _done.has(&"potion_bought")
		BUY_SCROLL:
			return _done.has(&"scroll_bought")
	return _done.has(part)


## The steps of this device in the lesson played: STEPS, less the view step on phones and the scroll
## while it is out of the game.
static func steps() -> Array[StringName]:
	var list: Array[StringName] = []
	for each_step in STEPS:
		if lesson_steps.is_empty() or each_step in lesson_steps:
			list.append(each_step)
	if PhoneInput.enabled:
		list.erase(CAMERA)
	if not GameConfig.recall_scroll_enabled:
		list.erase(USE_SCROLL)
	return list


## True for a step the player is told about (not OFF or DONE).
static func is_step(of_step: StringName) -> bool:
	return index_of(of_step) >= 0


## The HUD tells this when the character panel was open and is closed again: the passive card's
## step is done once the player has looked at the stats.
func notice_character_panel_read() -> void:
	if step == VIEW_STATS:
		_mark(&"skill_used")


## Saves the lesson as done (the required one also opens the real run and the training room) and
## ends the tutorial run; the game goes back to the menu's lesson board.
func finish() -> void:
	if not is_active():
		return
	var played := lesson()
	SaveManager.mark_lesson_done(played.id)
	if played.get("required", false):
		SaveManager.mark_tutorial_done()
		SaveManager.mark_training_unlocked()
	_end(GameState.TUTORIAL_DONE)


## Skip leaves the lesson without saving it as done.
func skip() -> void:
	if is_active():
		_end(&"ABANDONED")


func _end(end_type: StringName) -> void:
	_set_step(OFF)
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	if run_state != null and run_state.has_method(&"end_run"):
		run_state.end_run(end_type)


## Runs before the HUD and the commander read the key, so a held back key never reaches them.
func _input(event: InputEvent) -> void:
	if not is_active() or event is InputEventMouse:
		return
	for action in HELD_ACTIONS:
		if event.is_action(action) and not allows(action):
			get_viewport().set_input_as_handled()
			return


func _is_tutorial_run() -> bool:
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	return run_state != null and bool(run_state.get(&"is_tutorial")) and not RunLoader.lesson in RunLoader.PRACTICE


## The first step not done yet.
func _next_step() -> StringName:
	if not _done.has(&"wave"):
		return BUILD
	if not _done.has(&"kill") and not _done.has(&"wave_over"):
		return FIGHT
	if not _done.has(&"fast"):
		return SPEED
	if not _done.has(&"slow"):
		return SPEED_BACK
	if not _done.has(&"skill"):
		return SKILL
	if not _done.has(&"skill_used"):
		return VIEW_STATS if _done.get(&"passive", false) else USE_SKILL
	if not PhoneInput.enabled and not _done.has(&"camera_back"):
		return CAMERA
	if not _done.has(&"town"):
		return TOWN
	if not (stall_finished(TownArea.STALL_SHOP) and stall_finished(TownArea.STALL_SMITHY)):
		# The open stall's next part, else the stalls still to do.
		for part in _parts_of(_open_stall):
			if not _part_done(part):
				return part
		return STALLS
	if not _done.has(&"fortress_repaired"):
		return REPAIR_FORTRESS
	if not _done.has(&"potion_used"):
		return USE_POTION
	if not _done.has(&"recalled"):
		return USE_SCROLL
	return DONE


func _mark(what: StringName) -> void:
	if not is_active():
		return
	_done[what] = true
	_refresh()


## Only a running tutorial moves on: once it is off (finished, skipped or no tutorial run) it stays off.
func _refresh() -> void:
	if step == OFF or step == BETWEEN:
		return
	var next := _next_step()
	if next == step:
		return
	if is_step(step):
		# Opening a stall only turns STALLS into its parts; STALLS is done when both stalls are.
		var opens_stall := step == STALLS and next in SHOP_PARTS + SMITHY_PARTS
		if not opens_stall:
			EventBus.tutorial_step_completed.emit(step)
		if step_gap > 0.0 and not opens_stall and not _same_window(step, next):
			_set_step(BETWEEN)
			await get_tree().create_timer(step_gap, true, false, true).timeout
			if step != BETWEEN:
				return
			next = _next_step()
	_set_step(next)
	_enter(next)


## The Practice button of the lesson's intro card: the lesson starts here.
func start_practice() -> void:
	if practicing:
		return
	practicing = true
	_step_since = TimeManager.pausable_real_time
	if _waiting_step != &"" and _waiting_step == step:
		_enter(step)
	_waiting_step = &""


## A step's own set-up as it begins; held back until the Practice button is pressed.
func _enter(next: StringName) -> void:
	if not practicing:
		_waiting_step = next
		return
	match next:
		BUY_POTION:
			_top_up_gold()
		REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN:
			_wear_weapon(next)
		REPAIR_FORTRESS:
			_stage_fortress_attack()
		USE_POTION:
			_wound_commander()
		USE_SCROLL:
			_send_out()
		CAMERA:
			_start_camera_step()


static func _same_window(a: StringName, b: StringName) -> bool:
	for group: Array in SAME_WINDOW:
		if a in group and b in group:
			return true
	return false


## A stall opened: STALLS turns into its parts unless it is done already (it does not open then).
func _on_stall_requested(stall: StringName) -> void:
	if not is_active() or stall_locked(stall):
		return
	_open_stall = stall
	_refresh()


## A view already behind the commander counts as the first press; the banner says which press is next.
func _start_camera_step() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null and rig.is_third_person():
		_done[&"camera_third"] = true
	_camera_banner()


func _camera_banner() -> void:
	var key := &"alert.tutorial_camera_back" if _done.has(&"camera_third") else &"alert.tutorial_camera"
	EventBus.alert_requested.emit(int(Enums.AlertTier.T1), key, {"tone": &"prompt", "merge": CAMERA_BANNER, "hold": true})


## T once turns the view behind the commander, T again turns it back: then the step is done.
func _on_camera_view_changed(view: StringName) -> void:
	if step != CAMERA:
		return
	if view != CameraRig.VIEW_TOP_DOWN:
		_done[&"camera_third"] = true
		_camera_banner()
	elif _done.has(&"camera_third"):
		_mark(&"camera_back")


## The stall must be affordable here, whatever wave 1 paid.
func _top_up_gold() -> void:
	var gold := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	if gold == null:
		return
	var needed := TownSupplies.price(TownSupplies.POTION)
	if GameConfig.recall_scroll_enabled:
		needed += TownSupplies.price(TownSupplies.SCROLL)
	if gold.gold < needed:
		gold.add(needed - gold.gold, true, false)


## Hands over the boss weapon if it is not owned yet, wears it by the step's loss, and gives just the
## Mithril that mends it in full.
func _wear_weapon(repair_step: StringName) -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run == null:
		return
	run.grant_weapon(REPAIR_WEAPON)
	var max_value := run.get_max_durability(REPAIR_WEAPON)
	var loss: int = REPAIR_LOSS[repair_step]
	run.weapon_durability[REPAIR_WEAPON] = 0 if loss < 0 else maxi(0, max_value - loss)
	# A broken weapon cannot be held: the commander takes the base sword back, as in a real run.
	if run.is_weapon_broken(REPAIR_WEAPON) and run.equipped_weapon == REPAIR_WEAPON:
		run.equip_weapon(RunState.BASE_WEAPON)
	EventBus.weapon_durability_changed.emit(REPAIR_WEAPON, run.get_durability(REPAIR_WEAPON), max_value)
	var cost := run.repair_full_cost(REPAIR_WEAPON)
	if run.mithril < cost:
		run.add_mithril(cost - run.mithril)


## A repair step is done once the weapon is whole again, by +10 presses or by the full repair.
func _on_weapon_repaired(id: StringName, value: int) -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	if id != REPAIR_WEAPON or run == null or value < run.get_max_durability(id):
		return
	if step in REPAIR_LOSS:
		_mark(step)


## The Fortress step opens on a short scene: the commander stays where the last step left it (by the
## smithy in the quarter, where PREP lets it repair), the view glides out to the gate, a few skeletons
## hit the walls down to FORTRESS_STEP_HP and fade away, and the view glides back to the commander. The repair is held back until then (allows, holds_clicks).
func _stage_fortress_attack() -> void:
	fortress_phase = FORTRESS_ATTACK
	_ready_fortress_repair()
	var fortress := get_tree().get_first_node_in_group(EmergencyRepair.FORTRESS_GROUP) as Fortress
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if fortress == null:
		fortress_phase = FORTRESS_BUTTON
		return
	_spawn_attackers(fortress)
	# The skeletons take the slots by the gate, where the commander may stand: it steps out of sight
	# while they attack and comes back once they are gone.
	_show_commander(false)
	var front := _attackers_center(fortress)
	if rig != null:
		rig.show_spot(front, FORTRESS_VIEW_SCALE, FORTRESS_GLIDE)
	if not await _wait_in_fortress_step(FORTRESS_GLIDE):
		return
	var target := floori(fortress.get_max_hp() * FORTRESS_STEP_HP)
	var ticks := 6
	for i in ticks:
		if not await _wait_in_fortress_step(FORTRESS_ATTACK_TIME / ticks):
			return
		_swing_attackers()
		var goal := roundi(lerpf(fortress.get_max_hp(), target, float(i + 1) / ticks))
		if fortress.get_hp() > goal:
			fortress.health.take_damage(DamageInfo.true_damage(fortress.get_hp() - goal))
	# The skeletons' own swings may have taken more: the step always starts from the same HP.
	if fortress.get_hp() < target:
		fortress.health.heal(target - fortress.get_hp())
	_clear_attackers(true)
	if not await _wait_in_fortress_step(FORTRESS_FADE):
		return
	_show_commander(true)
	if rig != null:
		rig.release_spot(FORTRESS_GLIDE)
	if not await _wait_in_fortress_step(FORTRESS_GLIDE):
		return
	fortress_phase = FORTRESS_BUTTON


## Waits real seconds; false when the Fortress step ended meanwhile (skip, run over), after
## clearing the scene.
func _wait_in_fortress_step(seconds: float) -> bool:
	await get_tree().create_timer(seconds, true, false, true).timeout
	if step == REPAIR_FORTRESS:
		return true
	_clear_attackers(false)
	_show_commander(true)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null:
		rig.release_spot(0.0)
	return false


## Skeletons on the Fortress's melee slots, outside the wave: not counted, no reward, no kill. Their
## own logic is off (they would chase the commander in PREP); the step turns them to the walls and
## plays their swings.
func _spawn_attackers(fortress: Fortress) -> void:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var scene := waves.get_enemy_scene(FORTRESS_ATTACKER) if waves != null else null
	if scene == null:
		return
	var holder: Node = waves.enemy_container if is_instance_valid(waves.enemy_container) else waves
	for i in FORTRESS_ATTACKERS:
		var unit := scene.instantiate() as Node3D
		if unit == null:
			continue
		holder.add_child(unit)
		var out := fortress.global_basis.x.normalized()
		fortress.claim_melee_slot(unit)
		var slot := fortress.get_melee_slot_position(unit)
		unit.global_position = slot + out * FORTRESS_STAND_OUT
		unit.process_mode = Node.PROCESS_MODE_DISABLED
		var anim := unit.get(&"anim_player") as AnimationPlayer
		if anim != null:
			anim.process_mode = Node.PROCESS_MODE_ALWAYS
		unit.look_at(unit.global_position - out, Vector3.UP, true)
		_attackers.append(unit)


## Hides the commander (and keeps it still) during the Fortress scene; showing it pops it back in.
func _show_commander(shown: bool) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander == null or commander.visible == shown:
		return
	commander.visible = shown
	commander.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	if shown:
		var full := commander.scale
		commander.scale = full * 0.01
		var tween := commander.create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(commander, ^"scale", full, FORTRESS_FADE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Where the skeletons stand, for the view.
func _attackers_center(fortress: Fortress) -> Vector3:
	if _attackers.is_empty():
		return fortress.global_position
	var sum := Vector3.ZERO
	for unit in _attackers:
		sum += unit.global_position
	return sum / _attackers.size()


func _swing_attackers() -> void:
	for unit in _attackers:
		if is_instance_valid(unit) and unit.has_method(&"_play_attack_anim"):
			unit.call(&"_play_attack_anim")


## The skeletons shrink away (or go at once), leaving their slots free.
func _clear_attackers(fade: bool) -> void:
	var fortress := get_tree().get_first_node_in_group(EmergencyRepair.FORTRESS_GROUP) as Fortress
	for unit in _attackers:
		if not is_instance_valid(unit):
			continue
		if fortress != null:
			fortress.release_melee_slot(unit)
		if fade:
			var tween := unit.create_tween()
			tween.set_process_mode(Tween.TWEEN_PROCESS_IDLE)
			tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tween.tween_property(unit, ^"scale", Vector3.ONE * 0.01, FORTRESS_FADE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tween.tween_callback(unit.queue_free)
		else:
			unit.queue_free()
	_attackers.clear()


## The run gets the Mithril, a charge and a finished cooldown for one repair.
func _ready_fortress_repair() -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run != null and run.mithril < GameConfig.repair_mithril_cost:
		run.add_mithril(GameConfig.repair_mithril_cost - run.mithril)
	var repair := get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair
	if repair != null and (repair.charges <= 0 or repair.get_cooldown_left() > 0.0):
		repair.reset()


## The repair lights the Fortress bar while it fills, then the step is done.
func _on_fortress_repaired() -> void:
	if step != REPAIR_FORTRESS or fortress_phase != FORTRESS_BUTTON:
		return
	fortress_phase = FORTRESS_BAR
	await get_tree().create_timer(FORTRESS_BAR_TIME, true, false, true).timeout
	if step == REPAIR_FORTRESS:
		fortress_phase = &""
		_mark(&"fortress_repaired")


## The scroll is read outside the walls: the step puts the commander out there instead of making
## the player walk back through the gate.
func _send_out() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var town := commander.get(&"town_state") as TownState if commander != null else null
	if town != null and town.in_town:
		town.leave()


## A potion is refused at full HP, so the potion step starts with the commander hurt.
func _wound_commander() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var health := commander.get(&"health") as HealthComponent if commander != null else null
	if health == null or health.get_health_ratio() <= POTION_STEP_HP:
		return
	health.restore_state(health.max_hp * POTION_STEP_HP, health.max_hp, 0.0)


func _on_state_changed(new_state: StringName) -> void:
	if new_state == &"COMBAT":
		_mark(&"wave")
	elif new_state == &"PREP" and _done.has(&"wave"):
		_mark(&"wave_over")


## The tutorial's enemy appears next to the commander, on the side its lane comes from, so the
## fight starts at once instead of after its long walk to the walls.
func _on_enemy_spawned(enemy: Node) -> void:
	if not is_active() or _done.has(&"wave_over"):
		return
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var unit := enemy as Node3D
	if commander == null or unit == null:
		return
	var toward := unit.global_position - commander.global_position
	toward.y = 0.0
	var spot := commander.global_position + toward.normalized() * enemy_distance
	spot.y = unit.global_position.y
	unit.global_position = spot


## A kill finished by the commander counts; a tower kill or a cull (killer OTHER) does not.
func _on_enemy_died(_type: StringName, _wave_label: int, _gold: int, _xp: float, _mithril: int, _pos: Vector3, killer_source: StringName, _hit_by_commander: bool, in_hazard: bool) -> void:
	if killer_source == &"HERO" and not in_hazard:
		_mark(&"kill")


## x2 or x3 first, then back to x1 so the rest of the tutorial is not rushed.
func _on_time_scale_changed(scale: int) -> void:
	if scale > 1:
		_mark(&"fast")
	elif _done.has(&"fast"):
		_mark(&"slow")


## An active card is pressed to be used; a passive or stat card raises the commander's stats by
## itself, so its step sends the player to the character panel instead.
func _on_reward_picked(_card_id: StringName, slot_kind: StringName, _new_level: int) -> void:
	if not _done.has(&"skill"):
		_done[&"passive"] = slot_kind != &"ACTIVE"
	_mark(&"skill")


func _on_town_state_changed(inside: bool) -> void:
	_in_town = inside
	if inside:
		_mark(&"town")
	elif is_active():
		# The scroll step points at the gate or at the scroll slot by where the commander is.
		step_changed.emit(step)


## Counts what was bought, not what is carried, so drinking the potion does not undo its step.
func _on_supplies_changed(potions: int, scrolls: int) -> void:
	var bought_potion := potions > _potions
	var bought_scroll := scrolls > _scrolls
	_potions = potions
	_scrolls = scrolls
	if bought_potion:
		_mark(&"potion_bought")
	if bought_scroll:
		_mark(&"scroll_bought")


func _on_run_ended() -> void:
	_set_step(OFF)


func _set_step(new_step: StringName) -> void:
	if step == CAMERA and new_step != CAMERA:
		EventBus.alert_requested.emit(int(Enums.AlertTier.T1), &"", {"merge": CAMERA_BANNER, "close": true})
	step = new_step
	_step_since = TimeManager.pausable_real_time
	set_process(step in REMINDED)
	# The run may have opened the drawer on its first set before the lesson began.
	if holds_drawer(get_tree()):
		get_tree().call_group(&"reward_drawer", &"collapse")
	step_changed.emit(step)
