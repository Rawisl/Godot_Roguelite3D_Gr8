extends HBoxContainer
## Status effect icons of the commander, under the two HP bars. Tower effects show on the tower itself.
## While the commander is inside the quarter a chip tells what that does for the Fortress: units hurt it less
## (GameConfig.fortress_unmanned_damage_taken). Draws only from EventBus signals; no toast.

## Where the row starts while ally portraits stand under the avatar.
@export var beside_allies := 216.0

@onready var _icons: Dictionary = {
	StatusComponent.SLOW: %SlowIcon,
	StatusComponent.STUN: %StunIcon,
}


func _ready() -> void:
	%SlowIcon.tooltip_text = tr(&"hud.status.slow")
	%StunIcon.tooltip_text = tr(&"hud.status.stun")
	var cut := {"pct": roundi((1.0 - GameConfig.fortress_unmanned_damage_taken) * 100.0)}
	%GuardText.text = UiFormat.tr_fmt(&"hud.status.guard", cut)
	%GuardChip.tooltip_text = UiFormat.tr_fmt(&"hud.status.guard_tip", cut)
	EventBus.town_state_changed.connect(_show_guard)
	EventBus.status_effect_changed.connect(_on_status_effect_changed)
	EventBus.run_started.connect(_clear)
	EventBus.ally_joined.connect(func(_slot: int, _data: AllyData) -> void: position.x = beside_allies)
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
	var commander := get_tree().get_first_node_in_group(&"commander")
	_show_guard(commander != null and commander.has_method(&"is_in_town") and commander.call(&"is_in_town"))


func _show_guard(inside: bool) -> void:
	%GuardChip.visible = inside
