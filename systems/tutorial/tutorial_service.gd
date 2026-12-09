class_name TutorialService
extends Node
## The guided tutorial run (RunState.is_tutorial), played in its own scene (RunLoader.TUTORIAL_SCENE):
## the arena with one enemy in wave 1 and no wave clock. Until an account has finished it, every
## run it starts is this one, and nothing of it is saved. It walks the player through, one action
## a step:
##   build a tower and start wave 1, finish the enemy with the commander, speed the game up to x2
##   and back to x1, buy a skill and use it (a passive or stat card: see what it raised in the
##   character panel), walk into the quarter through the gate, buy a potion, buy a
##   scroll, repair a boss weapon at the smithy three times (a little worn, worn by more than one
##   Mithril mends, broken), drink the potion, then, put back outside the walls, read the scroll to
##   come back.
## Each step is the first one not done yet, so doing something early simply skips that step later.
## The countdown waits for the first tower, and once wave 1 is over no other wave comes. When every
## step is done the run pauses on the finish card; its button (or Skip at any time) saves
## tutorial_done and ends this run, and the game loads the real run. The HUD only shows what it says.

signal step_changed(step: StringName)
## The step waited too long without progress, so the hint is shown again.
signal reminded(step: StringName)

const BUILD := &"build"
const FIGHT := &"fight"
const SPEED := &"speed"
const SPEED_BACK := &"speed_back"
const SKILL := &"skill"
const USE_SKILL := &"use_skill"
## Instead of USE_SKILL after a passive or stat card, in the same place of the step bar.
const VIEW_STATS := &"view_stats"
const TOWN := &"town"
const BUY_POTION := &"buy_potion"
const BUY_SCROLL := &"buy_scroll"
## The smithy, on a boss weapon the tutorial hands over worn: by less than one Mithril mends, by
## more, then broken.
const REPAIR_SMALL := &"repair_small"
const REPAIR_BIG := &"repair_big"
const REPAIR_BROKEN := &"repair_broken"
const USE_POTION := &"use_potion"
const USE_SCROLL := &"use_scroll"
## Every step is done: the finish card is up.
const DONE := &"done"
const OFF := &""
## The steps the player is told about, in order; the hint shows "step n of this many".
const STEPS: Array[StringName] = [BUILD, FIGHT, SPEED, SPEED_BACK, SKILL, USE_SKILL, TOWN, BUY_POTION, BUY_SCROLL,
	REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN, USE_POTION, USE_SCROLL]
## Steps that wait on the player alone, so they are reminded after a while.
const REMINDED: Array[StringName] = [BUILD, SPEED, SPEED_BACK, SKILL, USE_SKILL, VIEW_STATS, TOWN, BUY_POTION, BUY_SCROLL,
	REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN, USE_POTION, USE_SCROLL]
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
	VIEW_STATS: [&"character_status"],
	TOWN: MOVE + [&"interact"],
	BUY_POTION: MOVE + [&"interact"],
	BUY_SCROLL: MOVE + [&"interact"],
	REPAIR_SMALL: MOVE + [&"interact"],
	REPAIR_BIG: MOVE + [&"interact"],
	REPAIR_BROKEN: MOVE + [&"interact"],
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

@export var enabled: bool = true
## How far from the commander, toward the enemy lanes, the tutorial's enemy appears.
@export var enemy_distance: float = 7.0

var step: StringName = OFF
var _step_since := 0.0
## What the player has done so far: tower, wave, kill, wave_over, fast, slow, skill, passive,
## skill_used, town, potion_bought, scroll_bought, repair_small, repair_big, repair_broken,
## potion_used, recalled.
var _done := {}
## Where the commander is and what it carries, to tell a purchase from a potion drunk.
var _in_town := false
var _potions := 0
var _scrolls := 0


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
	EventBus.scroll_travel_arrived.connect(_mark.bind(&"recalled"))
	set_process(false)


func _process(_delta: float) -> void:
	if step in REMINDED and TimeManager.pausable_real_time - _step_since >= GameConfig.tutorial_remind_seconds:
		_step_since = TimeManager.pausable_real_time
		reminded.emit(step)


## Starts the steps when this run is the tutorial run.
func begin_if_needed() -> void:
	_done.clear()
	_in_town = false
	_potions = 0
	_scrolls = 0
	# The tutorial plays once, on the first Play: it is marked done as it starts, so leaving it
	# half way or falling in it still leads to the real run next time.
	if _is_tutorial_run():
		SaveManager.mark_tutorial_done()
	_set_step(BUILD if _is_tutorial_run() else OFF)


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
	if not is_active() or not action in HELD_ACTIONS:
		return true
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
	return service != null and is_step(service.step) and index_of(service.step) < index_of(SKILL)


## Clicks outside the step's place are held back, except while fighting and casting, where the
## mouse attacks and aims.
func holds_clicks() -> bool:
	return is_step(step) and step != FIGHT and step != USE_SKILL


## The index of the current step from 1, for "step n of m".
func step_number() -> int:
	return index_of(step) + 1


## Where a step stands in STEPS, -1 for none; VIEW_STATS stands where USE_SKILL does.
static func index_of(of_step: StringName) -> int:
	return STEPS.find(USE_SKILL if of_step == VIEW_STATS else of_step)


## True for a step the player is told about (not OFF or DONE).
static func is_step(of_step: StringName) -> bool:
	return index_of(of_step) >= 0


## The HUD tells this when the character panel was open and is closed again: the passive card's
## step is done once the player has looked at the stats.
func notice_character_panel_read() -> void:
	if step == VIEW_STATS:
		_mark(&"skill_used")


## Saves tutorial_done and ends the tutorial run; the game then loads the real run.
func finish() -> void:
	if not is_active():
		return
	SaveManager.mark_tutorial_done()
	_set_step(OFF)
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	if run_state != null and run_state.has_method(&"end_run"):
		run_state.end_run(GameState.TUTORIAL_DONE)


## Skip ends the tutorial the same way as finishing it.
func skip() -> void:
	finish()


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
	return run_state != null and bool(run_state.get(&"is_tutorial"))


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
	if not _done.has(&"town"):
		return TOWN
	if not _done.has(&"potion_bought"):
		return BUY_POTION
	if not _done.has(&"scroll_bought"):
		return BUY_SCROLL
	for repair: StringName in [REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN]:
		if not _done.has(repair):
			return repair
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
	if step == OFF:
		return
	var next := _next_step()
	if next == step:
		return
	if is_step(step):
		EventBus.tutorial_step_completed.emit(step)
	_set_step(next)
	match next:
		BUY_POTION:
			_top_up_gold()
		REPAIR_SMALL, REPAIR_BIG, REPAIR_BROKEN:
			_wear_weapon(next)
		USE_POTION:
			_wound_commander()
		USE_SCROLL:
			_send_out()


## The stall must be affordable here, whatever wave 1 paid.
func _top_up_gold() -> void:
	var gold := get_tree().get_first_node_in_group(&"gold_manager") as GoldManager
	if gold == null:
		return
	var needed := TownSupplies.price(TownSupplies.POTION) + TownSupplies.price(TownSupplies.SCROLL)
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
	step = new_step
	_step_since = TimeManager.pausable_real_time
	set_process(step in REMINDED)
	step_changed.emit(step)
