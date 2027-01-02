class_name BuildService
extends Node
## Free tower placement on the WALL slots, plus Fortress repair (paid in Mithril). Towers are placed
## only in the opening PREP before wave 1, each placement spends one of the run's free turns
## (GameConfig.tower_placements_base plus the meta item), and the window closes for good when
## wave 1 starts: unused turns are lost. There is no sale, upgrade by gold, rebuild or rubble
## clearing; a destroyed tower leaves rubble (Slot.revive brings it back on the dark point). Calls are
## synchronous, so one press can never spend a turn twice.

## Lock key for Fortress repairs in _busy; slot ids never take this value.
const FORTRESS_LOCK := &"FORTRESS"
## Refusals: the game is paused (any reason, boss intro included) or the commander is
## in the Hazard Trial.
const PAUSED := &"PAUSED"
const IN_HAZARD := &"IN_HAZARD"
## The commander is down, or inside the fortress quarter while a wave is on the map.
const NO_MANAGE := &"NO_MANAGE"
## Wave 1 has started: towers can no longer be placed in this run.
const WINDOW_CLOSED := &"WINDOW_CLOSED"
## Every free placement of the run is used.
const NO_PLACEMENTS := &"NO_PLACEMENTS"

@export var towers: Array[TowerData] = []
@export var tower_scenes: Dictionary[StringName, PackedScene] = {}

var _wave_state: StringName = &""
## The only placement the beginner run lets through now, as {slot_id, type}; empty for any.
var guided_build: Dictionary = {}
## On: a tower upgrade card waits for apply_held_upgrades, so the beginner run can bring the tower on
## screen before it changes.
var holds_upgrades := false
var _held_upgrades: Array[StringName] = []
## True between run_started and the first wave start; the only time a tower can be placed.
var _window_open := false
var _placements_left: int = 0
## True between hazard_trial_entered and hazard_trial_exited.
var _in_hazard := false
## A transaction that stops on a script error never reaches _end(), so its key stays
## locked until run_started clears _busy.
var _busy: Dictionary[StringName, bool] = {}  # slot_id -> true while a transaction runs

func _ready() -> void:
	add_to_group(&"build_service")
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.cycle_flag_reward.connect(_on_cycle_flag_reward.unbind(2))
	EventBus.run_started.connect(_on_run_started)
	EventBus.wave_started.connect(_on_wave_started.unbind(2))
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.hazard_trial_entered.connect(_on_hazard_entered.unbind(2))
	EventBus.hazard_trial_exited.connect(_on_hazard_exited.unbind(5))

## True in the PREP break between waves.
func is_prep() -> bool:
	return _wave_state == &"PREP"

## True from the start of the run until wave 1 begins.
func is_placement_window_open() -> bool:
	return _window_open

## Lets only this tower be placed on this slot; the other slots go dark and take no click.
func guide_placement(slot_id: StringName, type: StringName) -> void:
	guided_build = {"slot_id": slot_id, "type": type}
	EventBus.tower_placements_changed.emit(_placements_left)

func clear_guided_placement() -> void:
	guided_build = {}
	EventBus.tower_placements_changed.emit(_placements_left)

## False for a slot the guide keeps shut.
func is_slot_open(slot_id: StringName) -> bool:
	return guided_build.is_empty() or guided_build.slot_id == slot_id

## Free placements still available this run.
func get_placements_left() -> int:
	return _placements_left

## Whether a click on a WALL slot may open the Build panel now: window open, a turn left, and
## nothing (pause, Hazard Trial, commander down) blocks building.
func can_place_now() -> bool:
	return _window_open and _placements_left > 0 and can_operate()

## Building works while the game is not paused and the commander is not in the Hazard Trial.
func can_operate() -> bool:
	return get_operate_block_reason() == &""

## &"" when can_operate() holds, otherwise PAUSED, IN_HAZARD or NO_MANAGE.
func get_operate_block_reason() -> StringName:
	if _in_hazard or _wave_state == &"HAZARD_TRIAL":
		return IN_HAZARD
	if TimeManager.is_paused or _wave_state == &"BOSS_INTRO" or (is_inside_tree() and get_tree().paused):
		return PAUSED
	if is_inside_tree() and TownState.is_management_locked(get_tree()):
		return NO_MANAGE
	return &""

## Looks slots up by group so it works with or without a SlotManager in the level.
func find_slot(slot_id: StringName) -> Slot:
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null and slot.slot_id == slot_id:
			return slot
	return null

func get_data(type: StringName) -> TowerData:
	for data in towers:
		if data.id == type:
			return data
	return null

## Highest level a tower of this type reaches: its data, capped by GameConfig.tower_max_level.
func get_max_level(data: TowerData) -> int:
	return mini(data.levels.size(), GameConfig.tower_max_level)

func get_slot_position(slot_id: StringName) -> Vector3:
	var slot := find_slot(slot_id)
	return slot.global_position if slot != null else Vector3.ZERO

## Menu entries for the Build panel. Types the slot does not allow are left out. Every entry is a
## free level 1 tower; locked_reason says why it cannot be placed now.
func get_build_options(slot_id: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var slot := find_slot(slot_id)
	if slot == null or not slot.is_free():
		return result
	var reason := _placement_block_reason()
	for data in towers:
		if not slot.allows(data):
			continue
		result.append({"data": data, "level": 1, "locked_reason": reason})
	return result

## &"" when a tower can be placed now, otherwise the first reason it cannot.
func _placement_block_reason() -> StringName:
	if not _window_open:
		return WINDOW_CLOSED
	var operate := get_operate_block_reason()
	if operate != &"":
		return operate
	if _placements_left <= 0:
		return NO_PLACEMENTS
	return &""

func build(slot_id: StringName, type: StringName) -> bool:
	if not _begin(slot_id):
		return false
	var ok := _do_build(slot_id, type)
	_end(slot_id)
	return ok

func _do_build(slot_id: StringName, type: StringName) -> bool:
	var slot := find_slot(slot_id)
	var data := get_data(type)
	if slot == null or data == null:
		return false
	if not guided_build.is_empty() and (guided_build.slot_id != slot_id or guided_build.type != type):
		return false
	var reason := _placement_block_reason()
	if reason != &"":
		EventBus.build_denied.emit(reason, 0)
		return false
	if not tower_scenes.has(type) or not slot.can_build(data):
		return false
	if CoopMode.is_client():
		CoopMode.ask(CoopProtocol.Ask.BUILD, 0.0, slot_id, type)
		return true
	place(slot, type)
	_placements_left -= 1
	EventBus.tower_placements_changed.emit(_placements_left)
	EventBus.tower_built.emit(slot_id, type)
	return true

func place(slot: Slot, type: StringName) -> void:
	slot.place_tower(tower_scenes[type].instantiate() as Tower)


## Co-op client: puts up, raises or ruins the tower of a slot as the server has it; level 0 is a ruin.
func follow(slot_id: StringName, type: StringName, level: int, hp: int) -> void:
	var slot := find_slot(slot_id)
	if slot == null or not tower_scenes.has(type):
		return
	if slot.is_free():
		place(slot, type)
		EventBus.tower_built.emit(slot_id, type)
	if slot.state == Enums.SlotState.RUINED and level > 0 and slot.revive():
		var lamps := SoulLamps.find(get_tree())
		if lamps != null:
			lamps.show_revival(slot)
	if slot.state != Enums.SlotState.OCCUPIED:
		return
	if level <= 0:
		slot.ruin()
		return
	if slot.tower.level != level:
		slot.tower.apply_level(level)
		EventBus.tower_upgraded.emit(slot_id, type, level)
	if slot.tower.health.hp != hp:
		slot.tower.health.restore_state(hp, slot.tower.health.max_hp, 0.0)


## Co-op client, after follow: the share in percent the fire of a standing tower is slowed by, and whether the aura is on
## it.
func follow_effects(slot_id: StringName, slow_pct: int, aura: bool) -> void:
	var slot := find_slot(slot_id)
	if slot == null or slot.state != Enums.SlotState.OCCUPIED:
		return
	slot.tower.follow_slow(slow_pct / 100.0)
	slot.tower.follow_aura(aura)


## Co-op client: how many towers the players may still place together.
func set_placements_left(left: int) -> void:
	if left == _placements_left:
		return
	_placements_left = left
	EventBus.tower_placements_changed.emit(left)


## Levels of the standing towers by type, e.g. {arrow: [1, 3], cannon: [2]}.
func get_tower_levels() -> Dictionary:
	var result := {}
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot == null or slot.state != Enums.SlotState.OCCUPIED or slot.tower == null:
			continue
		var levels: Array = result.get(slot.tower.data.id, [])
		levels.append(slot.tower.level)
		result[slot.tower.data.id] = levels
	return result

## A tower upgrade card raises one random standing tower of its type that is below the top level.
## The choice is seeded from the run seed, the type and the number of picks, so a run replays.
func _on_reward_picked(card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
	if CoopMode.is_client():
		if card_id in TowerCards.ALL:
			CoopMode.ask(CoopProtocol.Ask.TOWER_CARD, 0.0, card_id)
		return
	if holds_upgrades:
		_held_upgrades.append(card_id)
		return
	var type: StringName
	match card_id:
		TowerCards.UPGRADE_ARROW:
			type = &"arrow"
		TowerCards.UPGRADE_CANNON:
			type = &"cannon"
		_:
			return
	var candidates: Array[Slot] = []
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null and slot.state == Enums.SlotState.OCCUPIED and slot.tower != null \
				and slot.tower.data.id == type and slot.tower.level < get_max_level(slot.tower.data):
			candidates.append(slot)
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Slot, b: Slot) -> bool: return String(a.slot_id) < String(b.slot_id))
	var rs := _run_state()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([rs.run_seed if rs != null else 0, "tower_upgrade", type, rs.reward_picks_used if rs != null else 0])
	var chosen := candidates[rng.randi_range(0, candidates.size() - 1)]
	chosen.tower.apply_level(chosen.tower.level + 1)
	EventBus.tower_upgraded.emit(chosen.slot_id, type, chosen.tower.level)

## Raises the towers of the cards taken while they were held.
func apply_held_upgrades() -> void:
	holds_upgrades = false
	var cards := _held_upgrades.duplicate()
	_held_upgrades.clear()
	for card_id in cards:
		_on_reward_picked(card_id, &"", 0)

#region Full repair
## True when a standing wall tower is hurt.
func has_damaged_wall_tower() -> bool:
	return not _damaged_wall_slots().is_empty()

## The shop's full repair of the wall: hurt towers get full HP. A destroyed tower stays rubble.
## Paid by the caller. Returns how many were healed.
func restore_wall_towers() -> int:
	var damaged := _damaged_wall_slots()
	if CoopMode.is_client():
		CoopMode.ask(CoopProtocol.Ask.RESTORE_TOWERS)
		return damaged.size()
	for slot in damaged:
		slot.tower.restore_full_hp()
	return damaged.size()

func _damaged_wall_slots() -> Array[Slot]:
	var result: Array[Slot] = []
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot == null or slot.zone != Enums.SlotZone.WALL:
			continue
		if slot.state == Enums.SlotState.OCCUPIED and slot.tower != null \
				and slot.tower.health.hp < slot.tower.health.max_hp:
			result.append(slot)
	return result
#endregion

## The Fortress panel's repair: the same action as key R, under the Fortress lock so two
## presses in one frame run once. Returns true when the Fortress was repaired.
func repair_fortress() -> bool:
	if not _begin(FORTRESS_LOCK):
		return false
	var repair := get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair
	var ok := repair != null and repair.try_use() > 0
	_end(FORTRESS_LOCK)
	return ok

## Every reason the repair cannot run now, as EmergencyRepair lists them; empty when it can.
func get_repair_denial_reasons() -> Array[StringName]:
	var repair := get_tree().get_first_node_in_group(EmergencyRepair.GROUP) as EmergencyRepair
	if repair == null:
		return [EmergencyRepair.REASON_FORTRESS_UNAVAILABLE]
	return repair.get_denial_reasons()

func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState

## Returns false when a transaction on this slot is already running.
func _begin(slot_id: StringName) -> bool:
	if _busy.get(slot_id, false):
		return false
	_busy[slot_id] = true
	return true

func _end(slot_id: StringName) -> void:
	_busy.erase(slot_id)

## Inside a transaction: false, with the reason on build_denied, when it may not run now.
func _check_operate() -> bool:
	var reason := get_operate_block_reason()
	if reason == &"":
		return true
	EventBus.build_denied.emit(reason, 0)
	return false

func _on_hazard_entered() -> void:
	_in_hazard = true

func _on_hazard_exited() -> void:
	_in_hazard = false

func _on_state_changed(new_state: StringName) -> void:
	if new_state == &"COMBAT" or new_state == &"BOSS_COMBAT" or new_state == &"BOSS_INTRO":
		_close_window()
	# Only a PREP reached by clearing the map heals. The countdown before the first wave
	# and the way back from the Hazard Trial room (the same PREP) do not.
	var from_fight := _wave_state == &"COMBAT" or _wave_state == &"BOSS_COMBAT"
	_wave_state = new_state
	if new_state == &"PREP" and from_fight:
		_heal_towers_for_prep()

## A cycle flag called early pays the PREP heal with no PREP break.
func _on_cycle_flag_reward() -> void:
	_heal_towers_for_prep()

## Every standing tower gets back floor(prep_tower_heal_pct x max HP), capped at max HP.
func _heal_towers_for_prep() -> void:
	if CoopMode.is_client():
		return
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null and slot.state == Enums.SlotState.OCCUPIED and slot.tower != null:
			slot.tower.heal_for_prep(GameConfig.prep_tower_heal_pct)

func _on_run_started() -> void:
	_in_hazard = false
	_busy.clear()
	_window_open = true
	var rs := _run_state()
	_placements_left = rs.tower_placements if rs != null else GameConfig.tower_placements_base
	EventBus.tower_placements_changed.emit(_placements_left)

## The first wave start closes the window for good; the turns left are lost.
func _on_wave_started() -> void:
	_close_window()

func _close_window() -> void:
	if not _window_open:
		return
	_window_open = false
	_placements_left = 0
	EventBus.tower_placements_changed.emit(0)
