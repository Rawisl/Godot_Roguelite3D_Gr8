class_name WeaponSwap
extends Node
## The weapon swap key. A tap takes the next usable weapon; holding it asks the HUD for the
## weapon wheel. The wheel picks with RunState.equip_weapon, the same rules as the weapon panel.
## While nothing listens for the wheel, a held press swaps on release like a tap.
## Child of the commander.

const ACTION := &"weapon_swap"

var _commander: CharacterBody3D
var _held := false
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
	if not _wheel_open and _held_time() >= GameConfig.weapon_wheel_hold:
		_wheel_open = true
		EventBus.weapon_wheel_requested.emit(true, false)


func press() -> void:
	var run_state := _run_state()
	# With the base sword alone the key does nothing, not even the wheel.
	if run_state == null or run_state.owned_weapons.size() < 2 or _is_blocked():
		return
	if run_state.weapon_swap_cd > 0.0:
		EventBus.weapon_swap_denied.emit(RunState.BLOCK_COOLDOWN, run_state.weapon_swap_cd)
		return
	_held = true
	_pressed_at = TimeManager.pausable_real_time


func release() -> void:
	if not _held:
		return
	_held = false
	# TODO(kiezroth): drop this check once the HUD wheel (W12-MH13) is in.
	var has_wheel := not EventBus.weapon_wheel_requested.get_connections().is_empty()
	if _wheel_open:
		_wheel_open = false
		EventBus.weapon_wheel_requested.emit(false, true)
		if has_wheel:
			return
	elif has_wheel and _held_time() >= GameConfig.weapon_wheel_hold:
		return
	var run_state := _run_state()
	if run_state == null:
		return
	var next := run_state.next_usable_weapon()
	if next != &"":
		run_state.equip_weapon(next)


## Drops the press and closes the wheel without a pick; the key has to be pressed again.
func cancel() -> void:
	if not _held:
		return
	_held = false
	if _wheel_open:
		_wheel_open = false
		EventBus.weapon_wheel_requested.emit(false, false)


## Real seconds the key has been down, without paused time, so x3 does not shorten the hold.
func _held_time() -> float:
	return TimeManager.pausable_real_time - _pressed_at


func _is_blocked() -> bool:
	var run_state := _run_state()
	return TimeManager.is_paused or ScreenManager.has_dialog() or _commander.is_dead \
			or _commander.is_stunned or _commander.get_wave_state() == &"BOSS_INTRO" \
			or (run_state != null and run_state.is_run_ended())


func _on_state_changed(new_state: StringName) -> void:
	if new_state == &"BOSS_INTRO":
		cancel()


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState


func is_wheel_open() -> bool:
	return _wheel_open
