extends Control
## Accessibility tab. Each change is broadcast on EventBus.settings_changed right away;
## saving to settings.cfg happens when the Settings screen closes.
##   screen_shake: 1.0 normal, 0.5 reduced, 0.0 off
##   reduced_motion: no staged scenes (a boss's entrance, a sword drawn), and camera glides become instant cuts
##   reduce_flash: no white flash, static warning borders
##   hold_toggle: keys that are held (B for the slot wheel) work as press on, press off instead
# TODO(Rawisl): read GameState.get_setting(&"hold_toggle") where the slot wheel and the weapon wheel read their held keys and follow settings_changed, so one press opens a wheel and the next one closes it.

const SHAKE_LEVELS: Array[float] = [1.0, 0.5, 0.0]
const SHAKE_KEYS: Array[StringName] = [&"settings.acc.shake_normal", &"settings.acc.shake_half", &"settings.acc.shake_off"]

@onready var _shake_label: Label = %ShakeLabel
@onready var _shake: OptionButton = %Shake
@onready var _motion: CheckButton = %ReduceMotion
@onready var _flash: CheckButton = %ReduceFlash
@onready var _hold: CheckButton = %HoldToggle

func _ready() -> void:
	_shake_label.text = tr(&"settings.acc.shake")
	for key in SHAKE_KEYS:
		_shake.add_item(tr(key))
	# Opens on the values in use, so a saved choice is what the player sees.
	_shake.select(maxi(SHAKE_LEVELS.find(float(GameState.get_setting(&"screen_shake", 1.0))), 0))
	_motion.text = tr(&"settings.acc.reduce_motion")
	_motion.tooltip_text = tr(&"settings.acc.reduce_motion_tip")
	_motion.set_pressed_no_signal(bool(GameState.get_setting(&"reduced_motion", false)))
	_flash.text = tr(&"settings.acc.reduce_flash")
	_flash.set_pressed_no_signal(bool(GameState.get_setting(&"reduce_flash", false)))
	_hold.text = tr(&"settings.acc.hold_toggle")
	_hold.tooltip_text = tr(&"settings.acc.hold_toggle_tip")
	_hold.set_pressed_no_signal(bool(GameState.get_setting(&"hold_toggle", false)))
	_shake.item_selected.connect(_on_shake_selected)
	_motion.toggled.connect(func(on: bool) -> void: EventBus.settings_changed.emit(&"settings", &"reduced_motion", on))
	_flash.toggled.connect(func(on: bool) -> void: EventBus.settings_changed.emit(&"settings", &"reduce_flash", on))
	_hold.toggled.connect(func(on: bool) -> void: EventBus.settings_changed.emit(&"settings", &"hold_toggle", on))

func _on_shake_selected(index: int) -> void:
	EventBus.settings_changed.emit(&"settings", &"screen_shake", SHAKE_LEVELS[index])
