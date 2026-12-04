extends HBoxContainer
## Status effect icons of the commander, under the two HP bars (HUD-38). Tower effects
## show on the tower itself. Draws only from EventBus signals; no toast.

@onready var _icons: Dictionary = {
	StatusComponent.SLOW: %SlowIcon,
	StatusComponent.STUN: %StunIcon,
}


func _ready() -> void:
	%SlowIcon.tooltip_text = tr(&"hud.status.slow")
	%StunIcon.tooltip_text = tr(&"hud.status.stun")
	EventBus.status_effect_changed.connect(_on_status_effect_changed)
	EventBus.run_started.connect(_clear)
	_clear()


func _on_status_effect_changed(target_kind: StringName, _target_id: StringName,
		effect_id: StringName, active: bool, duration: float) -> void:
	if target_kind != StatusComponent.TARGET_COMMANDER or not _icons.has(effect_id):
		return
	var icon: StatusIcon = _icons[effect_id]
	if active:
		icon.start(duration)
	else:
		icon.stop()


func _clear() -> void:
	for icon: StatusIcon in _icons.values():
		icon.stop()
