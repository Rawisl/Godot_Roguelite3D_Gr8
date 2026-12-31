class_name WeaponSwap
extends Node
## The weapon swap key. A tap takes the next usable weapon; holding it asks the HUD for the
## weapon wheel. The wheel picks with RunState.equip_weapon, the same rules as the weapon panel.
## Child of the commander.

const ACTION := &"weapon_swap"
## The ways to change, for only_way.
const WAY_WHEEL := &"WHEEL"
const WAY_TAP := &"TAP"
## Combat practice only: the wheel was just taught and cannot open on this press.
const WAY_PRESS := &"PRESS"

## The only way that works while the beginner run teaches it, empty for both.
var only_way: StringName = &""

var _commander: CharacterBody3D
var _held := false
## The key is down, whether or not it can change anything.
var _down := false
var _wheel_open := false
var _pressed_at := 0.0


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D
	EventBus.pause_changed.connect(cancel.unbind(1))
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	ScreenManager.dialog_context_changed.connect(cancel)
	_commander.health.died.connect(cancel)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION, false):
		press()
	elif event.is_action_released(ACTION):
		release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()


func _process(_delta: float) -> void:
	if not _held:
		return
	if _is_blocked():
		cancel()
		return
	if only_way != WAY_TAP and not _wheel_open and _held_time() >= GameConfig.weapon_wheel_hold:
		_wheel_open = true
		EventBus.weapon_wheel_requested.emit(true, false)


func press() -> void:
	if not _is_blocked():
		_set_down(true)
	var run_state := _run_state()
	# With the base sword alone the key does nothing, not even the wheel.
	if run_state == null or run_state.owned_weapons.size() < 2 or _is_blocked():
		return
	if run_state.weapon_swap_cd > 0.0:
		EventBus.weapon_swap_denied.emit(RunState.BLOCK_COOLDOWN, run_state.weapon_swap_cd)
		return
	if only_way == WAY_PRESS:
		run_state.equip_weapon(RunState.BASE_WEAPON)
		return
	_held = true
	_pressed_at = TimeManager.pausable_real_time


## The key is down right now.
func is_down() -> bool:
	return _down


func release() -> void:
	_set_down(false)
	if not _held:
		return
	_held = false
	if _wheel_open:
		_wheel_open = false
		EventBus.weapon_wheel_requested.emit(false, true)
		return
	# Held long enough but let go before the wheel could open: still not a tap.
	if _held_time() >= GameConfig.weapon_wheel_hold:
		return
	var run_state := _run_state()
	if run_state == null or only_way == WAY_WHEEL:
		return
	var next := run_state.next_usable_weapon()
	if next != &"":
		run_state.equip_weapon(next)


## Drops the press and closes the wheel without a pick; the key has to be pressed again.
func cancel() -> void:
	_set_down(false)
	if not _held:
		return
	_held = false
	if _wheel_open:
		_wheel_open = false
		EventBus.weapon_wheel_requested.emit(false, false)


func _set_down(down: bool) -> void:
	if _down == down:
		return
	_down = down
	EventBus.weapon_swap_key_changed.emit(down)


## Real seconds the key has been down, without paused time, so x3 does not shorten the hold.
func _held_time() -> float:
	return TimeManager.pausable_real_time - _pressed_at


func _is_blocked() -> bool:
	var run_state := _run_state()
	return TimeManager.is_paused or ScreenManager.has_dialog() or _commander.is_dead \
			or _commander.is_stunned or _commander.is_uncuttable() or _commander.is_held_by_win() \
			or _commander.get_wave_state() == &"BOSS_INTRO" \
			or (run_state != null and run_state.is_run_ended())


func _on_state_changed(new_state: StringName) -> void:
	if new_state == &"BOSS_INTRO":
		cancel()


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState


func is_wheel_open() -> bool:
	return _wheel_open
