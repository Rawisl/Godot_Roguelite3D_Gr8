class_name BuildService
extends Node
## Build, upgrade, sell, reclaim, rubble clearing and Fortress repair (paid in Mithril) for the
## panels. Since Update 1 every one of them works in any wave phase: only a pause (user
## pause, boss intro) or the commander being in the Hazard Trial refuses them. Each call checks
## the slot, the gold or Mithril, the ground cap, the path from every spawn zone and enemies near
## the cell in the same frame and either finishes or changes nothing. Calls are
## synchronous, so one press can never spend gold twice. The two starter towers (placed at the
## start of a run, or built free during the tutorial) and the sale lock on them live here too.

## Lock key for Fortress repairs in _busy; slot ids never take this value.
const FORTRESS_LOCK := &"FORTRESS"
const HEAL_LIMIT := &"HEAL_LIMIT"
const BLOCKS_PATH := &"BLOCKS_PATH"
const TUTORIAL_LOCKED := &"TUTORIAL"
## A living enemy stands in the cell or within build_enemy_clearance of its edge.
const ENEMY_IN_CELL := &"ENEMY_IN_CELL"
## Refusals: the game is paused (any reason, boss intro included) or the commander is
## in the Hazard Trial.
const PAUSED := &"PAUSED"
const IN_HAZARD := &"IN_HAZARD"
## The commander is down, or inside the fortress quarter while a wave is on the map.
const NO_MANAGE := &"NO_MANAGE"
## The reclaim window is over, the tower was used, or it is a starter tower.
const RECLAIM_CLOSED := &"RECLAIM_CLOSED"
## TowerData ids of the two starter towers (same as TutorialService.ARROW / CANNON).
const STARTER_ARROW := &"arrow"
const STARTER_CANNON := &"cannon"

@export var towers: Array[TowerData] = []
@export var tower_scenes: Dictionary[StringName, PackedScene] = {}
## Towers of this type count against GameConfig.heal_tower_max_count.
@export var heal_station_data: TowerData = preload("res://data/towers/heal_station.tres")

var _wave_state: StringName = &""
var _mode: StringName = &"FRONTLINE"
var _commander_level: int = 0
## True between hazard_trial_entered and hazard_trial_exited.
var _in_hazard := false
## A transaction that stops on a script error never reaches _end(), so its key stays
## locked until run_started clears _busy.
var _busy: Dictionary[StringName, bool] = {}  # slot_id -> true while a transaction runs

func _ready() -> void:
	add_to_group(&"build_service")
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.cycle_flag_reward.connect(_on_cycle_flag_reward.unbind(2))
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.level_up.connect(_on_level_up)
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.tutorial_completed.connect(_on_tutorial_completed)
	EventBus.hazard_trial_entered.connect(_on_hazard_entered.unbind(2))
	EventBus.hazard_trial_exited.connect(_on_hazard_exited.unbind(5))

## True in the PREP break between waves. Building no longer depends on it; only the
## PREP heal of the towers and panels that show the break read it.
func is_prep() -> bool:
	return _wave_state == &"PREP"

## Build, rebuild, upgrade, sell, reclaim, rubble clearing and the target priority work
## in any wave phase, as long as the game is not paused and the commander is not in the Hazard Trial.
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

func is_commander_mode() -> bool:
	return _mode == &"COMMANDER"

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

## Menu entries for the Build panel. Types the slot does not allow are left out.
## A ruined slot gets the rebuild entry first, at the level it had.
func get_build_options(slot_id: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var slot := find_slot(slot_id)
	var gold := _gold()
	if slot == null or gold == null or not slot.is_free():
		return result
	if is_tutorial_pending():
		return _tutorial_options(slot, gold)
	var locked_reason: StringName = &"GROUND_FULL" if _ground_blocks(slot) else &""
	if locked_reason == &"" and has_enemy_near(slot):
		locked_reason = ENEMY_IN_CELL
	var path_sealed := locked_reason == &"" and _seals_path(slot)
	if slot.state == Enums.SlotState.RUINED and slot.last_data != null:
		var rebuild_cost := slot.get_rebuild_cost()
		result.append({"data": slot.last_data, "level": slot.last_level,
			"cost": rebuild_cost, "shortfall": gold.shortfall(rebuild_cost), "rebuild": true,
			"locked_reason": locked_reason})
	for data in towers:
		if not slot.allows(data):
			continue
		var reason := _option_lock_reason(slot, data, locked_reason, path_sealed)
		var cost := data.get_total_cost(1)
		result.append({"data": data, "level": 1,
			"cost": cost, "shortfall": gold.shortfall(cost), "rebuild": false,
			"locked_reason": reason})
	return result

func build(slot_id: StringName, type: StringName, level: int = 1) -> bool:
	if not _begin(slot_id):
		return false
	var ok := _do_build(slot_id, type, level)
	_end(slot_id)
	return ok

func _do_build(slot_id: StringName, type: StringName, level: int) -> bool:
	var slot := find_slot(slot_id)
	var data := get_data(type)
	var gold := _gold()
	if slot == null or data == null or gold == null:
		return false
	if not _check_operate():
		return false
	if is_tutorial_pending():
		return _do_tutorial_build(slot_id, type, level)
	if level < 1 or level > get_max_level(data):
		return false
	if not tower_scenes.has(type) or not slot.can_build(data):
		return false
	if _ground_blocks(slot):
		EventBus.build_denied.emit(&"GROUND_FULL", 0)
		return false
	if _heal_limit_blocks(slot, data):
		EventBus.build_denied.emit(HEAL_LIMIT, 0)
		return false
	# A level above 1 is only a rebuild of the tower that stood here, at the level it had.
	var is_rebuild := level > 1
	if is_rebuild and not (slot.can_rebuild(data) and level == slot.last_level):
		return false
	if has_enemy_near(slot):
		EventBus.build_denied.emit(ENEMY_IN_CELL, 0)
		return false
	if would_block_path(slot, data):
		EventBus.build_denied.emit(BLOCKS_PATH, 0)
		return false
	var cost := slot.get_rebuild_cost() if is_rebuild else data.get_total_cost(1)
	if not gold.try_spend(cost):
		EventBus.build_denied.emit(&"NOT_ENOUGH_GOLD", gold.shortfall(cost))
		return false
	var tower := tower_scenes[type].instantiate() as Tower
	slot.place_tower(tower)
	if is_rebuild:
		tower.apply_level(level)
	tower.invested_gold = cost
	tower.open_reclaim_window()
	EventBus.tower_built.emit(slot_id, type)
	return true

## Starter slot types, from GameConfig: &"arrow" on starter_arrow_slot, &"cannon" on
## starter_cannon_slot, &"" for every other slot.
func get_starter_type(slot_id: StringName) -> StringName:
	if slot_id == &"":
		return &""
	if slot_id == GameConfig.starter_arrow_slot:
		return STARTER_ARROW
	if slot_id == GameConfig.starter_cannon_slot:
		return STARTER_CANNON
	return &""

## True while the first run tutorial still waits for the starter towers: only inside a run
## that has a tutorial node, from wave 1, with the tutorial not done yet.
func is_tutorial_pending() -> bool:
	var rs := _run_state()
	if rs == null:
		return false
	if get_tree().get_first_node_in_group(&"tutorial") == null:
		return false
	if rs.start_wave != 1:
		return false
	return not _tutorial_done()

func _tutorial_done() -> bool:
	return bool(SaveManager.get_section(SaveManager.FLAGS).get("tutorial_done", false))

## Places both starter towers at the start of a run (RunState calls it before the first PREP).
## False and nothing placed when the tutorial is not done, the run starts after wave 1, or
## either slot cannot take its tower.
func place_starter_towers() -> bool:
	var rs := _run_state()
	var start_wave := rs.start_wave if rs != null else 1
	if start_wave != 1 or not _tutorial_done():
		return false
	var pairs: Array[Array] = [
		[GameConfig.starter_arrow_slot, STARTER_ARROW],
		[GameConfig.starter_cannon_slot, STARTER_CANNON],
	]
	for pair in pairs:
		var problem := _starter_problem(pair[0], pair[1])
		if problem != "":
			push_error("BuildService: starter %s slot %s %s" % [pair[1], pair[0], problem])
			return false
	var placed := true
	for pair in pairs:
		_begin(pair[0])
		placed = _place_starter(pair[0], pair[1]) and placed
		_end(pair[0])
	return placed

## Builds the starter tower of slot_id for free. Used by the tutorial's Skip for a tower the
## player has not built yet; only while the tutorial waits, and only the slot's own type.
func build_starter(slot_id: StringName, type: StringName) -> bool:
	if not is_tutorial_pending() or not can_operate():
		return false
	if get_starter_type(slot_id) != type:
		return false
	if not _begin(slot_id):
		return false
	var ok := _place_starter(slot_id, type)
	_end(slot_id)
	return ok

#region Full repair
## True when a wall tower is hurt or lies in rubble.
func has_damaged_wall_tower() -> bool:
	return not _damaged_wall_slots().is_empty()

## The shop's full repair of the wall: hurt towers get full HP, destroyed ones stand again at the
## level, gold value and starter mark they had. Paid by the caller. Returns how many were restored.
func restore_wall_towers() -> int:
	var damaged := _damaged_wall_slots()
	for slot in damaged:
		if slot.state == Enums.SlotState.OCCUPIED:
			slot.tower.restore_full_hp()
			continue
		var type := slot.last_data.id
		var level := slot.last_level
		var tower := tower_scenes[type].instantiate() as Tower
		tower.is_starter = slot.last_was_starter
		tower.invested_gold = slot.last_invested_gold
		slot.place_tower(tower)
		if level > 1:
			tower.apply_level(level)
		EventBus.tower_built.emit(slot.slot_id, type)
	return damaged.size()

func _damaged_wall_slots() -> Array[Slot]:
	var result: Array[Slot] = []
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot == null or slot.zone != Enums.SlotZone.WALL:
			continue
		if slot.state == Enums.SlotState.RUINED:
			if slot.last_data != null and tower_scenes.has(slot.last_data.id):
				result.append(slot)
		elif slot.state == Enums.SlotState.OCCUPIED and slot.tower != null \
				and slot.tower.health.hp < slot.tower.health.max_hp:
			result.append(slot)
	return result
#endregion

## "" when type can be placed on slot_id as a starter tower, otherwise why not.
func _starter_problem(slot_id: StringName, type: StringName) -> String:
	var slot := find_slot(slot_id)
	if slot == null:
		return "does not exist"
	if slot.state != Enums.SlotState.EMPTY:
		return "is not empty"
	var data := get_data(type)
	if data == null or not tower_scenes.has(type) or not slot.allows(data):
		return "does not allow it"
	return ""

## Free level 1 tower, full HP, no invested gold, no reclaim window. Skips the ground cap and
## path checks: RunState places the starters before the first wave.
func _place_starter(slot_id: StringName, type: StringName) -> bool:
	if _starter_problem(slot_id, type) != "":
		return false
	var tower := tower_scenes[type].instantiate() as Tower
	tower.is_starter = true
	tower.invested_gold = 0
	find_slot(slot_id).place_tower(tower)
	EventBus.tower_built.emit(slot_id, type)
	return true

## Wave from which the starter tower on slot_id can be sold, or 0 when it can be sold now.
func get_sell_locked_until_wave(slot_id: StringName) -> int:
	var slot := find_slot(slot_id)
	if slot == null or slot.state != Enums.SlotState.OCCUPIED:
		return 0
	if slot.tower == null or not slot.tower.is_starter:
		return 0
	var rs := _run_state()
	var wave := rs.wave_index if rs != null else 1
	if wave < GameConfig.starter_sell_unlock_wave:
		return GameConfig.starter_sell_unlock_wave
	return 0

## While the tutorial waits only the starter slots keep their ring.
func _refresh_tutorial_rings() -> void:
	var pending := is_tutorial_pending()
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null:
			slot.set_ring_suppressed(pending and get_starter_type(slot.slot_id) == &"")

func _on_tutorial_completed() -> void:
	_refresh_tutorial_rings()

## While the tutorial waits for the starter towers only the starter type on its own slot is
## offered, free; everything else is greyed out with the tutorial reason.
func _tutorial_options(slot: Slot, gold: GoldManager) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for data in towers:
		if not slot.allows(data):
			continue
		var free := data.id == get_starter_type(slot.slot_id) and slot.state == Enums.SlotState.EMPTY
		var cost := 0 if free else data.get_total_cost(1)
		result.append({"data": data, "level": 1, "cost": cost,
			"shortfall": 0 if free else gold.shortfall(cost), "rebuild": false,
			"locked_reason": &"" if free else TUTORIAL_LOCKED})
	return result

## Runs inside build()'s transaction; only the starter type on its own slot at level 1 is free.
func _do_tutorial_build(slot_id: StringName, type: StringName, level: int) -> bool:
	if level != 1 or get_starter_type(slot_id) != type:
		return false
	return _place_starter(slot_id, type)

## Removes the rubble of a destroyed tower. Free; the slot goes back to EMPTY.
func clear_rubble(slot_id: StringName) -> bool:
	if not _begin(slot_id):
		return false
	var ok := _do_clear_rubble(slot_id)
	_end(slot_id)
	return ok

func _do_clear_rubble(slot_id: StringName) -> bool:
	var slot := find_slot(slot_id)
	if slot == null or slot.state != Enums.SlotState.RUINED:
		return false
	if not _check_operate():
		return false
	return slot.clear_rubble()

## GROUND slots holding a tower or rubble. Counted from the slots on every call, so slots
## created later (by the ground grid) never leave a stale number.
func get_ground_used() -> int:
	var used := 0
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null and slot.uses_ground_space():
			used += 1
	return used

func is_ground_full() -> bool:
	return get_ground_used() >= GameConfig.max_ground_buildings

## A new building on an EMPTY ground slot needs a free place; rubble already holds one.
func _ground_blocks(slot: Slot) -> bool:
	return slot.is_ground() and slot.state == Enums.SlotState.EMPTY and is_ground_full()

func is_heal_station(data: TowerData) -> bool:
	return data != null and heal_station_data != null and data.id == heal_station_data.id

## Heal stations standing or left as rubble, except on except_slot. Counted from the slots
## on every call, like get_ground_used().
func get_heal_station_count(except_slot: StringName = &"") -> int:
	return get_heal_station_status(except_slot)["total"]

func get_heal_station_status(except_slot: StringName = &"") -> Dictionary:
	var alive := 0
	var total := 0
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot == null or slot.is_queued_for_deletion() or slot.slot_id == except_slot:
			continue
		if slot.state == Enums.SlotState.OCCUPIED and slot.tower != null and is_heal_station(slot.tower.data):
			total += 1
			var station := slot.tower as HealStation
			if station != null and station.is_alive() and station.hp > 0.0:
				alive += 1
		elif slot.state == Enums.SlotState.RUINED and is_heal_station(slot.last_data):
			total += 1
	return {"alive": alive, "total": total}

## A new station may not pass the cap. Its own rubble on this slot does not count, so a rebuild
## never adds one; building another type on a station's rubble frees that place.
func _heal_limit_blocks(slot: Slot, data: TowerData) -> bool:
	return is_heal_station(data) and get_heal_station_count(slot.slot_id) >= GameConfig.heal_tower_max_count

## Why the menu greys out data on slot, or &"". ground_reason and path_sealed are worked out
## once per slot by get_build_options.
func _option_lock_reason(slot: Slot, data: TowerData, ground_reason: StringName, path_sealed: bool) -> StringName:
	if ground_reason != &"":
		return ground_reason
	if _heal_limit_blocks(slot, data):
		return HEAL_LIMIT
	if path_sealed and not slot.can_rebuild(data):
		return BLOCKS_PATH
	return &""

## True when building data on slot would leave the boss-sized lane no way from spawn to the
## Fortress gate or to the Bulwark's standing point. Wall slots never block. Building the same
## type on its own rubble leaves the obstacles unchanged, so it is not checked.
func would_block_path(slot: Slot, data: TowerData) -> bool:
	if slot == null or not slot.is_ground():
		return false
	if slot.can_rebuild(data):
		return false
	return _seals_path(slot)

## True when a living enemy stands in the ground cell of slot or within
## build_enemy_clearance of its edge. Wall slots are never checked.
func has_enemy_near(slot: Slot) -> bool:
	if slot == null or not slot.is_ground() or not slot.is_inside_tree():
		return false
	var half := GameConfig.grid_cell_size * 0.5
	var reach := GameConfig.build_enemy_clearance
	var to_local := slot.global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Node3D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e.get(&"is_dead") == true:
			continue
		var p := to_local * e.global_position
		var dx := maxf(absf(p.x) - half, 0.0)
		var dz := maxf(absf(p.z) - half, 0.0)
		if dx * dx + dz * dz <= reach * reach:
			return true
	return false

## The path check for any new building on slot: every spawn zone must still reach the
## Fortress gate, and the main spawn zone the boss melee point. False (no check) when the slot is
## not a cell of a GroundGrid or the level lacks spawn_zone or lane.
func _seals_path(slot: Slot) -> bool:
	if not slot.is_ground():
		return false
	var grid := slot.get_parent() as GroundGrid
	if grid == null or grid.grid_data == null:
		return false
	var cell := GridData.cell_of(slot.slot_id)
	if cell.x < 0:
		return false
	if grid.spawn_zone == null:
		push_warning("BuildService: %s has no spawn_zone, the path check is skipped" % grid.name)
		return false
	if not _has_lane_end(grid):
		push_warning("BuildService: %s has no lane, the path check is skipped" % grid.name)
		return false
	var min_width := GameConfig.path_check_min_width
	var gate := _lane_end(grid)
	var goals: Array[Vector3] = [grid.grid_data.gate_goal(gate, min_width), grid.get_boss_point()]
	var obstacles := _ground_obstacles(grid)
	obstacles.append(cell)
	if not grid.grid_data.is_path_open(obstacles, grid.spawn_zone.global_position, gate, goals, min_width):
		return true
	var gate_only: Array[Vector3] = [goals[0]]
	for zone in _other_spawn_zones(grid):
		if not grid.grid_data.is_path_open(obstacles, zone.global_position, gate, gate_only, min_width):
			return true
	return false

## Spawn zones of the level other than the grid's main one (the side lanes of the arena).
func _other_spawn_zones(grid: GroundGrid) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"spawn_zone"):
		var zone := node as Node3D
		if zone == null or zone == grid.spawn_zone or not zone.is_inside_tree():
			continue
		out.append(zone)
	return out

## Cells of grid holding a tower or rubble.
func _ground_obstacles(grid: GroundGrid) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for node in grid.cells.values():
		var s := node as Slot
		if s == null or not is_instance_valid(s):
			continue
		if not s.uses_ground_space():
			continue
		var cell := GridData.cell_of(s.slot_id)
		if cell.x < 0:
			continue
		out.append(cell)
	return out

func _has_lane_end(grid: GroundGrid) -> bool:
	return grid.lane != null and grid.lane.curve != null and grid.lane.curve.point_count > 0

## The gate end of the lane, as GroundGrid uses for the boss point fallback.
func _lane_end(grid: GroundGrid) -> Vector3:
	return grid.lane.global_transform * grid.lane.curve.get_point_position(grid.lane.curve.point_count - 1)

## Everything the Tower panel shows. Empty when the slot holds no tower.
func get_tower_info(slot_id: StringName) -> Dictionary:
	var slot := find_slot(slot_id)
	var gold := _gold()
	if slot == null or gold == null or slot.state != Enums.SlotState.OCCUPIED or slot.tower == null:
		return {}
	var t := slot.tower
	var lv: TowerLevelData = t.data.levels[t.level - 1]
	var info := {
		"data": t.data,
		"level": t.level,
		"hp": t.health.hp,
		"max_hp": t.health.max_hp,
		"range": lv.attack_range,
		"priority": t.priority,
		"can_target": t.can_attack(),
		"is_max": t.level >= get_max_level(t.data),
		"sell_value": t.get_sell_value(),
		"can_reclaim": t.can_reclaim(),
		"reclaim_value": t.invested_gold,
		"reclaim_time_left": t.get_reclaim_time_left(),
		"is_starter": t.is_starter,
		"has_been_used": t.has_been_used,
	}
	if not info.is_max:
		var cost: int = t.data.levels[t.level].build_cost
		info["upgrade_cost"] = cost
		info["upgrade_shortfall"] = gold.shortfall(cost)
		var required := get_upgrade_required_level(t.level + 1)
		info["upgrade_required_level"] = required
		info["upgrade_locked"] = _commander_level < required
	return info

func get_commander_level() -> int:
	return _commander_level

## Commander level needed to upgrade a tower to next_level. Only the first level of
## tiers 2 and 3 has a gate; every other upgrade needs none.
func get_upgrade_required_level(next_level: int) -> int:
	if next_level == GameConfig.tower_tier3_level:
		return GameConfig.tower_gate_tier3
	if next_level == GameConfig.tower_tier2_level:
		return GameConfig.tower_gate_tier2
	return 0

func can_upgrade(slot_id: StringName) -> bool:
	return get_upgrade_block_reason(slot_id) == &""

## &"" when the upgrade can go ahead, otherwise why it cannot.
func get_upgrade_block_reason(slot_id: StringName) -> StringName:
	var slot := find_slot(slot_id)
	var gold := _gold()
	if gold == null:
		return &"NO_GOLD_MANAGER"
	var operate := get_operate_block_reason()
	if operate != &"":
		return operate
	if slot == null or slot.state != Enums.SlotState.OCCUPIED or slot.tower == null:
		return &"NO_TOWER"
	var t := slot.tower
	if t.level >= get_max_level(t.data):
		return &"MAX_LEVEL"
	if _commander_level < get_upgrade_required_level(t.level + 1):
		return &"COMMANDER_LEVEL"
	if not gold.can_afford(t.data.levels[t.level].build_cost):
		return &"NOT_ENOUGH_GOLD"
	return &""

func upgrade(slot_id: StringName) -> bool:
	if not _begin(slot_id):
		return false
	var ok := _do_upgrade(slot_id)
	_end(slot_id)
	return ok

func _do_upgrade(slot_id: StringName) -> bool:
	var reason := get_upgrade_block_reason(slot_id)
	var gold := _gold()
	if reason == PAUSED or reason == IN_HAZARD:
		EventBus.build_denied.emit(reason, 0)
		return false
	if reason == &"COMMANDER_LEVEL":
		EventBus.build_denied.emit(&"COMMANDER_LEVEL", 0)
		return false
	var t := find_slot(slot_id).tower if reason in [&"", &"NOT_ENOUGH_GOLD"] else null
	if t == null:
		return false
	var cost: int = t.data.levels[t.level].build_cost
	if not gold.try_spend(cost):
		EventBus.build_denied.emit(&"NOT_ENOUGH_GOLD", gold.shortfall(cost))
		return false
	# apply_level refills HP to the new max (a heal station only gains the difference) and keeps the target priority.
	t.apply_level(t.level + 1)
	t.invested_gold += cost
	EventBus.tower_upgraded.emit(slot_id, t.data.id, t.level)
	return true

func sell(slot_id: StringName) -> bool:
	if not _begin(slot_id):
		return false
	var ok := _do_sell(slot_id)
	_end(slot_id)
	return ok

func _do_sell(slot_id: StringName) -> bool:
	var slot := find_slot(slot_id)
	var gold := _gold()
	if slot == null or gold == null or slot.state != Enums.SlotState.OCCUPIED or slot.tower == null:
		return false
	if not _check_operate():
		return false
	# The greyed Sell button already says why, so no build_denied here.
	if get_sell_locked_until_wave(slot_id) > 0:
		return false
	var refund := slot.tower.get_sell_value()
	slot.clear_tower()
	gold.add(refund, true, false)
	EventBus.tower_sold.emit(slot_id)
	return true

## Inside the reclaim window of a tower that has not been used yet, gives back all of
## invested_gold (no sell share, no SELL_REFUND) and empties the slot like a sale.
func can_reclaim(slot_id: StringName) -> bool:
	var slot := find_slot(slot_id)
	if slot == null or slot.state != Enums.SlotState.OCCUPIED or slot.tower == null:
		return false
	return can_operate() and slot.tower.can_reclaim()

func reclaim(slot_id: StringName) -> bool:
	if not _begin(slot_id):
		return false
	var ok := _do_reclaim(slot_id)
	_end(slot_id)
	return ok

func _do_reclaim(slot_id: StringName) -> bool:
	var slot := find_slot(slot_id)
	var gold := _gold()
	if slot == null or gold == null or slot.state != Enums.SlotState.OCCUPIED or slot.tower == null:
		return false
	if not _check_operate():
		return false
	if not slot.tower.can_reclaim():
		EventBus.build_denied.emit(RECLAIM_CLOSED, 0)
		return false
	var refund := slot.tower.invested_gold
	slot.clear_tower()
	gold.add(refund, true, false)
	EventBus.tower_reclaimed.emit(slot_id, refund)
	return true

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

## Under the same rule as every other building action.
func can_change_priority() -> bool:
	return can_operate()

func set_priority(slot_id: StringName, priority: Enums.TargetPriority) -> bool:
	if not _begin(slot_id):
		return false
	var ok := _do_set_priority(slot_id, priority)
	_end(slot_id)
	return ok

func _do_set_priority(slot_id: StringName, priority: Enums.TargetPriority) -> bool:
	var slot := find_slot(slot_id)
	if slot == null or slot.tower == null or not can_change_priority():
		return false
	slot.tower.set_priority(priority)
	EventBus.tower_priority_changed.emit(slot_id, StringName(Enums.TargetPriority.keys()[priority]))
	return true

func _gold() -> GoldManager:
	return get_tree().get_first_node_in_group(&"gold_manager") as GoldManager

func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState

func _fortress() -> Fortress:
	return get_tree().get_first_node_in_group(&"fortress") as Fortress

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
## The Heal Station never heals by itself.
func _heal_towers_for_prep() -> void:
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null and slot.state == Enums.SlotState.OCCUPIED and slot.tower != null and slot.tower.heals_on_prep():
			slot.tower.heal_for_prep(GameConfig.prep_tower_heal_pct)

func _on_mode_changed(mode: StringName) -> void:
	_mode = mode

func _on_run_started() -> void:
	_commander_level = 0
	_in_hazard = false
	_busy.clear()
	_refresh_tutorial_rings()

## The level never goes down, so a late or repeated signal cannot lock upgrades again.
func _on_level_up(new_level: int, _pending_picks: int) -> void:
	_commander_level = maxi(_commander_level, new_level)

## XpTracker sends its level on start, reset and every XP change, so a restored run
## that never emits level_up still opens the right upgrades.
func _on_xp_changed(_xp: float, level: int, _to_next: float, _pending_picks: int) -> void:
	_commander_level = maxi(_commander_level, level)
