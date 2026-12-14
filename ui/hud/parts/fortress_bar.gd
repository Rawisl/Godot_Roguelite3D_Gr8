extends Control
## Fortress HP under the commander bar. Under the low HP threshold the border of the bar glows red,
## and it blinks red once for every hit the Fortress takes.
## In PREP it also says how to fix it while there is Mithril: repair with it.

## Both HUD bars warn at the same share of HP.
@export var commander_stats: CharacterStats = preload("res://data/config/commander_stats.tres")
## One full blink (fade out and back), in real seconds.
@export var blink_period := 0.6
@export var hp_color := Color(0.239, 0.478, 0.271)
@export var trail_color := Color(1, 1, 1, 0.4)

var _low := false
var _prep := false
var _mithril := 0
var _reduce_flash := false

@onready var _bar: HpBar = %Bar
@onready var _hint_box: PanelContainer = %RepairHintBox
@onready var _hint: Label = %RepairHint

func _ready() -> void:
	_bar.fill_color = hp_color
	_bar.trail_color = trail_color
	_reduce_flash = bool(GameState.get_setting(&"reduce_flash", false))
	_refresh_low()
	_prep = GameState.wave_state == &"PREP"
	_refresh_hint()
	EventBus.run_started.connect(_on_run_started)
	EventBus.fortress_hp_changed.connect(_on_hp_changed)
	EventBus.mithril_changed.connect(func(value: int, _delta: int) -> void:
		_mithril = value
		_refresh_hint())
	EventBus.state_changed.connect(func(new_state: StringName, _old_state: StringName) -> void:
		_prep = new_state == &"PREP"
		_refresh_hint())
	EventBus.settings_changed.connect(_on_settings_changed)

func _on_run_started() -> void:
	_bar.reset()

func _on_hp_changed(hp: int, max_hp: int, delta: int) -> void:
	_bar.set_hp(hp, max_hp)
	if delta < 0 and hp > 0:
		_bar.flash_hit(_reduce_flash, blink_period)
	var low := max_hp > 0 and hp < max_hp * commander_stats.commander_low_hp_warning_pct
	if low != _low:
		_low = low
		_refresh_low()
		_refresh_hint()

## The pulse uses real time during Pause. With reduced flashing the border stays solid.
func _refresh_low() -> void:
	_bar.set_low(_low, _reduce_flash, blink_period)

func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = bool(value)
		_refresh_low()

func _refresh_hint() -> void:
	_hint_box.visible = _low and _prep and _mithril > 0 and not BeginnerRun.is_leading(get_tree())
	_hint.text = tr(&"hud.fortress_hint")
