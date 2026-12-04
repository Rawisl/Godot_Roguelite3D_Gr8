extends PanelContainer
## Mithril as an icon and a number next to gold. Glows for a moment when Mithril is gained.
## Repairing has its own round button beside this row.

## Glow after a gain, in real seconds.
@export var glow_time := 0.3

## Glows played so far.
var glow_count := 0

var _glow_tween: Tween

@onready var _value: Label = %Value
@onready var _glow: Panel = %Glow

func _ready() -> void:
	tooltip_text = tr(&"hud.mithril.tip")
	_glow.modulate.a = 0.0
	EventBus.mithril_changed.connect(_on_mithril_changed)
	EventBus.run_started.connect(_on_run_started)
	_value.text = "0"

func _on_mithril_changed(new_mithril: int, delta: int) -> void:
	_value.text = str(new_mithril)
	if delta > 0:
		_flash_glow()

## Mithril never carries over to a new run.
func _on_run_started() -> void:
	_value.text = "0"

## HUD animations run on real time so x2/x3 does not speed them up.
func _flash_glow() -> void:
	glow_count += 1
	if _glow_tween != null:
		_glow_tween.kill()
	_glow.modulate.a = 1.0
	_glow_tween = create_tween().set_ignore_time_scale()
	_glow_tween.tween_property(_glow, "modulate:a", 0.0, glow_time)
