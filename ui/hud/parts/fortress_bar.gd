extends Control
## Fortress HP under the commander bar. Under the low HP threshold the border of the bar glows red.
## In PREP it also says how to fix it: repair with Mithril, or win a Hazard Trial first when there is
## no Mithril.

## Both HUD bars warn at the same share of HP.
@export var commander_stats: CharacterStats = preload("res://data/config/commander_stats.tres")
## One full blink (fade out and back), in real seconds.
@export var blink_period := 0.6
## In the Hazard Trial room the Fortress does not change, so its bar fades back.
@export var room_modulate := Color(1, 1, 1, 0.45)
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
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))

func _on_run_started() -> void:
	_bar.reset()

func _on_hp_changed(hp: int, max_hp: int, _delta: int) -> void:
	_bar.set_hp(hp, max_hp)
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

func _on_state_changed(new_state: StringName) -> void:
	modulate = room_modulate if new_state == &"HAZARD_TRIAL" else Color.WHITE
	_prep = new_state == &"PREP"
	_refresh_hint()

func _refresh_hint() -> void:
	_hint_box.visible = _low and _prep
	_hint.text = tr(&"hud.fortress_hint" if _mithril > 0 else &"hud.fortress_hint_hazard")
