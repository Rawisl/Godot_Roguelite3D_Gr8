class_name GoldManager
extends Node
## Gold of the current run. The check and the subtraction happen in one call,
## so a transaction either finishes or changes nothing.

var _fallback_gold: int = 0
## Fractions of kill gold not paid yet: ten 1.4-gold kills pay 14, not 10.
var gold_carry: float = 0.0

var gold: int:
	get:
		var rs := _get_run_state()
		return rs.gold if rs != null else _fallback_gold
	set(value):
		var rs := _get_run_state()
		if rs != null:
			rs.gold = value
		else:
			_fallback_gold = value


func _ready() -> void:
	add_to_group(&"gold_manager")
	EventBus.run_started.connect(reset)
	# Deferred so the HUD, which is ready after Gameplay, gets the first value.
	reset.call_deferred()


func reset() -> void:
	gold_carry = 0.0
	var rs := _get_run_state()
	_set_gold(rs.get_starting_gold() if rs != null else GameConfig.starting_gold, false)


func can_afford(cost: int) -> bool:
	return cost >= 0 and gold >= cost


func shortfall(cost: int) -> int:
	return maxi(0, cost - gold)


## Returns false and changes nothing when gold < cost.
func try_spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	_set_gold(gold - cost)
	return true


## count_as_earned is false for refunds (tower sales), which must not raise run_gold_earned.
func add(amount: int, show_delta: bool = true, count_as_earned: bool = true) -> void:
	if amount <= 0:
		return
	var rs := _get_run_state()
	if rs != null and count_as_earned:
		rs.run_gold_earned += amount
	_set_gold(gold + amount, show_delta)


## Kill gold paid the frame the unit dies. The whole part goes to the wallet now and the fraction
## waits in gold_carry for the next kill. Returns the whole gold added.
func add_kill_gold(amount: float, show_delta: bool = false, world_position: Vector3 = Vector3.INF) -> int:
	if amount <= 0.0 or not is_finite(amount):
		return 0
	gold_carry += amount
	var whole := WaveRewardTable.floor_gold(gold_carry)
	if whole <= 0:
		return 0
	gold_carry = maxf(0.0, gold_carry - float(whole))
	add(whole, show_delta)
	if world_position.is_finite():
		EventBus.kill_gold_paid.emit(whole, world_position)
	return whole


func _set_gold(value: int, show_delta: bool = true) -> void:
	var before := gold
	gold = clampi(value, 0, GameConfig.gold_max)
	var delta := gold - before
	EventBus.gold_changed.emit(gold)
	if show_delta and delta != 0:
		EventBus.gold_delta.emit(delta)


func _get_run_state() -> RunState:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(&"run_state") as RunState
