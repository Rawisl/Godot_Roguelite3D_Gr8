class_name TutorialService
extends Node
## First run tutorial, once per account. The run starts in Frontline: build the Arrow, then the
## Cannon (hold the slot key at a glowing slot, or Tab to Commander and click it), then, once
## wave 1 is on the field, finish an enemy with the commander. It never changes the wave script or
## any stat; only the countdown to wave 1 and the next wave button wait for it, until both towers
## stand. tutorial_done is saved as soon as both towers are built, so leaving earlier runs the
## tutorial again next time. Skip is always there and builds the missing towers on their default
## slots, like the next runs get them.
## It sits with the other run systems in main.tscn; the HUD hint only shows what it says.
## While it waits, BuildService keeps every slot but the two starter slots locked, so a tower
## built on a starter slot is the only one that can count.

signal step_changed(step: StringName)
## The step waited too long without progress, so the hint is shown again.
signal reminded(step: StringName)

const BUILD_ARROW := &"build_arrow"
const BUILD_CANNON := &"build_cannon"
const FIGHT := &"fight"
const OFF := &""
## The steps the player is told about, in order; the hint shows "step n of this many".
const STEPS: Array[StringName] = [BUILD_ARROW, BUILD_CANNON, FIGHT]
const ARROW := &"arrow"
const CANNON := &"cannon"
## Tower type -> the step that asks for it.
const BUILD_STEPS := {ARROW: BUILD_ARROW, CANNON: BUILD_CANNON}

var step: StringName = OFF
## Tower type -> its default slot, read from GameConfig when the tutorial starts.
var _starters: Dictionary[StringName, StringName] = {}
## Tower types already built in this tutorial.
var _built: Dictionary[StringName, bool] = {}
var _step_since := 0.0
## Both towers stand and the fight hint waits for wave 1 to be on the field.
var _fight_pending := false
## True while skip() builds the missing towers, so those builds do not count as tutorial steps.
var _skipping := false

## Off while the tower rework lands: the tower and build flow changes, so the old steps would
## break. A disabled service never joins the tutorial group, so every reader sees no tutorial.
## Turn it back on once the tutorial is rewritten for the new rules.
@export var enabled: bool = false

func _ready() -> void:
	if not enabled:
		set_process(false)
		return
	add_to_group(&"tutorial")
	EventBus.run_started.connect(begin_if_needed)
	EventBus.tower_built.connect(_on_tower_built)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.enemy_died.connect(_on_enemy_died)
	set_process(false)

func _process(_delta: float) -> void:
	if step not in [BUILD_ARROW, BUILD_CANNON]:
		return
	if TimeManager.pausable_real_time - _step_since >= GameConfig.tutorial_remind_seconds:
		_step_since = TimeManager.pausable_real_time
		reminded.emit(step)

## Starts the tutorial for a profile that has not finished it, on a run from the first wave. A run
## started after it was done (on this machine or synced from the account) gets the starter towers.
func begin_if_needed() -> void:
	if bool(SaveManager.get_section(SaveManager.FLAGS).get("tutorial_done", false)) or _start_wave() > 1:
		_set_step(OFF)
		return
	_starters = {ARROW: &"W1", CANNON: &"W2"}  # tutorial is disabled; to be rewritten
	_built.clear()
	_fight_pending = false
	_set_step(BUILD_ARROW)

func is_active() -> bool:
	return step != OFF

## The countdown to wave 1 and the next wave button wait until both towers stand.
func is_wave_locked() -> bool:
	return step == BUILD_ARROW or step == BUILD_CANNON

## The index of the current step from 1, for "step n of m".
func step_number() -> int:
	return STEPS.find(step) + 1

## Builds what is missing on the default slots, saves tutorial_done and hides every hint. Without
## a free starter build the towers cannot be paid for, so the flag is not saved and the tutorial
## comes back next run.
func skip() -> void:
	if not is_active():
		return
	if _can_build_starters():
		_skipping = true
		for type: StringName in _starters:
			if not _built.get(type, false):
				_build_service().call(&"build_starter", _starters[type], type)
		_skipping = false
		_finish_building()
	# Skipped means no fight hint either.
	_fight_pending = false
	_set_step(OFF)

func _can_build_starters() -> bool:
	var service := _build_service()
	return service != null and service.has_method(&"build_starter")

func _build_service() -> Node:
	return get_tree().get_first_node_in_group(&"build_service")

func _start_wave() -> int:
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	return int(run_state.get(&"start_wave")) if run_state != null else 1

func _on_tower_built(slot_id: StringName, type: StringName) -> void:
	if _skipping or not is_wave_locked() or not _starters.has(type) or _built.get(type, false):
		return
	if slot_id != _starters[type]:
		return
	_built[type] = true
	EventBus.tutorial_step_completed.emit(BUILD_STEPS[type])
	if _built.size() < _starters.size():
		_set_step(BUILD_CANNON if type == ARROW else BUILD_ARROW)
		return
	_finish_building()
	_fight_pending = true
	_set_step(OFF)

## Saved right away, before the wave starts, so a run left after this point does not repeat it.
func _finish_building() -> void:
	SaveManager.mark_tutorial_done()

func _on_state_changed(new_state: StringName) -> void:
	if _fight_pending and new_state == &"COMBAT":
		_fight_pending = false
		_set_step(FIGHT)
	elif step == FIGHT and new_state == &"PREP":
		# Wave 1 was cleared without a commander kill: the hint is not carried into the next PREP.
		_set_step(OFF)

## A kill finished by the commander counts; a tower kill or a cull (killer OTHER) does not.
func _on_enemy_died(_type: StringName, _wave_label: int, _gold: int, _xp: float, _mithril: int, _pos: Vector3, killer_source: StringName, _hit_by_commander: bool, in_hazard: bool) -> void:
	if step == FIGHT and killer_source == &"HERO" and not in_hazard:
		EventBus.tutorial_step_completed.emit(FIGHT)
		_set_step(OFF)

func _set_step(new_step: StringName) -> void:
	step = new_step
	_step_since = TimeManager.pausable_real_time
	set_process(is_wave_locked())
	step_changed.emit(step)
