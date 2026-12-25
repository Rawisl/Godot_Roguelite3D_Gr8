class_name TownSupplies
extends Node
## What the town shop sells for one run and what the commander does with it: carried healing
## potions and teleport scrolls (with the scroll's cast), and the full repair of the Fortress and
## the wall towers. Kept through a fall, cleared by a new run. Child of the commander.

const POTION := &"potion"
const SCROLL := &"scroll"
const FULL_REPAIR := &"full_repair"
const ITEMS: Array[StringName] = [POTION, SCROLL, FULL_REPAIR]
const ITEMS_WITHOUT_SCROLL: Array[StringName] = [POTION, FULL_REPAIR]

const BLOCK_NONE := &""
const BLOCK_UNAVAILABLE := &"UNAVAILABLE"
const BLOCK_CARRY_FULL := &"CARRY_FULL"
const BLOCK_NO_GOLD := &"NO_GOLD"
const BLOCK_USED := &"USED_THIS_WAVE"
const BLOCK_NOTHING := &"NOTHING_DAMAGED"

const ACTION_POTION := &"use_potion"
const ACTION_SCROLL := &"use_scroll"

var potions: int = 0
var scrolls: int = 0
## One full repair per wave; the next wave start opens it again.
var repair_used: bool = false
## Game seconds of the scroll cast still to run, 0 when not casting.
var cast_left: float = 0.0
## The survival challenge: the scroll costs nothing and its cast takes this long (below 0 keeps the usual).
var free_scrolls: bool = false
var cast_time_override: float = -1.0

var _commander: CharacterBody3D


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D
	_commander.health.damaged.connect(cancel_cast.unbind(2))
	EventBus.commander_died.connect(cancel_cast)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.run_started.connect(reset)
	EventBus.run_ended.connect(cancel_cast.unbind(2))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(ACTION_POTION):
		use_potion()
	elif event.is_action_pressed(ACTION_SCROLL):
		start_cast()


func reset() -> void:
	cancel_cast()
	free_scrolls = false
	cast_time_override = -1.0
	potions = 0
	scrolls = 0
	repair_used = false
	_changed()


#region Shop
## What the shop sells, in order.
static func items() -> Array[StringName]:
	return ITEMS if GameConfig.recall_scroll_enabled else ITEMS_WITHOUT_SCROLL


static func price(item: StringName) -> int:
	match item:
		POTION:
			return GameConfig.potion_price
		SCROLL:
			return GameConfig.scroll_price
	return GameConfig.full_repair_price


func block_reason(item: StringName) -> StringName:
	var gold := _gold()
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	if gold == null or _commander.is_dead or not _commander.is_in_town() or (run != null and run.is_run_ended()):
		return BLOCK_UNAVAILABLE
	if item == POTION and potions >= GameConfig.potion_max_carry:
		return BLOCK_CARRY_FULL
	if item == SCROLL and scrolls >= GameConfig.scroll_max_carry:
		return BLOCK_CARRY_FULL
	if item == FULL_REPAIR:
		if repair_used:
			return BLOCK_USED
		var fortress := _fortress()
		if fortress != null and fortress.is_destroyed():
			return BLOCK_UNAVAILABLE
		if not _has_damage():
			return BLOCK_NOTHING
	if not gold.can_afford(price(item)):
		return BLOCK_NO_GOLD
	return BLOCK_NONE


## Pays and hands over the item. The full repair is done at once.
func buy(item: StringName) -> bool:
	if not items().has(item) or block_reason(item) != BLOCK_NONE:
		return false
	if not _gold().try_spend(price(item)):
		return false
	match item:
		POTION:
			potions += 1
		SCROLL:
			scrolls += 1
		FULL_REPAIR:
			repair_used = true
			_repair_everything()
	_changed()
	return true


## A potion handed over by the beginner run.
func give_potion() -> void:
	potions = mini(potions + 1, GameConfig.potion_max_carry)
	_changed()


## A Recall Scroll handed over by the beginner run once a weapon broke.
func give_scroll() -> void:
	scrolls = mini(scrolls + 1, GameConfig.scroll_max_carry)
	_changed()


func give_practice_supplies() -> void:
	potions = mini(potions + 2, GameConfig.potion_max_carry)
	if GameConfig.recall_scroll_enabled:
		scrolls = mini(scrolls + 2, GameConfig.scroll_max_carry)
	_changed()


func _has_damage() -> bool:
	var fortress := _fortress()
	if fortress != null and not fortress.is_destroyed() and not fortress.is_full():
		return true
	var build := _build_service()
	return build != null and build.has_damaged_wall_tower()


func _repair_everything() -> void:
	var fortress := _fortress()
	if fortress != null:
		fortress.repair(1.0)
	var build := _build_service()
	if build != null:
		build.restore_wall_towers()
#endregion


#region Use
func use_potion() -> bool:
	if RunLoader.lesson == &"trade" and BeginnerRun.holds(get_tree(), ACTION_POTION):
		return false
	var health: HealthComponent = _commander.health
	if potions <= 0 or not _can_use() or health.hp >= health.max_hp:
		return false
	potions -= 1
	health.heal(roundi(health.max_hp * GameConfig.potion_heal_pct))
	_changed()
	EventBus.potion_used.emit()
	return true


func is_casting() -> bool:
	return cast_left > 0.0


## Starts reading a scroll. The scroll is spent only when the cast ends.
func start_cast() -> bool:
	if not GameConfig.recall_scroll_enabled:
		return false
	if (scrolls <= 0 and not free_scrolls) or is_casting() or not _can_use() or _commander.is_in_town():
		return false
	if _commander.is_stunned or _commander.is_dodging:
		return false
	if TownArea.find(get_tree()) == null:
		return false
	cast_left = cast_time_override if cast_time_override >= 0.0 else GameConfig.scroll_cast_time
	_commander.begin_cast(cast_left)
	EventBus.scroll_cast_changed.emit(cast_left)
	return true


## The commander calls this every physics frame of the cast.
func tick_cast(delta: float) -> void:
	if not is_casting():
		return
	var was_left := cast_left
	cast_left = maxf(0.0, cast_left - delta)
	if was_left > GameConfig.scroll_sink_time and cast_left <= GameConfig.scroll_sink_time:
		_commander.play_travel_sink(cast_left)
	# Frame steps never add up to the cast time exactly.
	if cast_left < 0.001:
		cast_left = 0.0
	if cast_left > 0.0:
		EventBus.scroll_cast_changed.emit(cast_left)
		return
	if not free_scrolls:
		scrolls -= 1
	EventBus.scroll_cast_changed.emit(0.0)
	_changed()
	var area := TownArea.find(get_tree())
	_commander.end_cast()
	_commander.town_state.enter(area.revive_point.global_position)
	_commander.play_travel_rise(GameConfig.scroll_rise_time)
	EventBus.scroll_travel_arrived.emit()


func cancel_cast() -> void:
	if not is_casting():
		return
	cast_left = 0.0
	_commander.end_cast()
	EventBus.scroll_cast_changed.emit(0.0)


func _can_use() -> bool:
	if TimeManager.is_paused or get_tree().paused or ScreenManager.has_dialog():
		return false
	if _commander.is_dead or _commander.is_in_hazard_room():
		return false
	return _commander.get_wave_state() != &"BOSS_INTRO"
#endregion


func _changed() -> void:
	EventBus.supplies_changed.emit(potions, scrolls)


func _on_wave_started(_wave_index: int, _is_boss: bool) -> void:
	repair_used = false


func _gold() -> GoldManager:
	return get_tree().get_first_node_in_group(&"gold_manager") as GoldManager


func _fortress() -> Fortress:
	return get_tree().get_first_node_in_group(&"fortress") as Fortress


func _build_service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService
