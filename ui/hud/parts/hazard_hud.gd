class_name HazardHud
extends VBoxContainer
var _in_room := false
var _paused := false
var _sent := false
@onready var _leave: Button = %LeaveButton

func _ready() -> void:
	_leave.focus_mode = Control.FOCUS_NONE
	_leave.pressed.connect(_on_leave_pressed)
	EventBus.run_started.connect(_on_run_started)
	EventBus.hazard_trial_entered.connect(_on_entered.unbind(2))
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.hazard_trial_exited.connect(_on_exited)
	EventBus.hazard_fortress_attacked.connect(_on_fortress_attacked)
	EventBus.run_ended.connect(_on_run_started.unbind(2))
	_refresh()

func _refresh() -> void:
	visible = _in_room
	_leave.disabled = _sent or _paused
	_leave.tooltip_text = tr(&"hud.hazard.paused" if _paused else &"hud.hazard.leave")

## One request per room; the wave side ends the room and sends hazard_trial_exited.
func _on_leave_pressed() -> void:
	if _sent or _paused or not _in_room:
		return
	_sent = true
	_refresh()
	EventBus.hazard_leave_requested.emit()

func _on_run_started() -> void:
	_in_room = false
	_sent = false
	_refresh()

func _on_entered() -> void:
	_in_room = true
	_refresh()

func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	_refresh()

## Rewards come from the signal, so the toast shows what RunState actually added.
func _on_exited(_result: StringName, _kills: int, gold: int, xp: float, mithril: int) -> void:
	_on_run_started()
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.hazard.left",
		{"gold": gold, "xp": UiFormat.num(xp), "mithril": mithril, "repeat": true, "sub_key": &"alert.hazard.rewards"})


func _on_fortress_attacked() -> void:
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.hazard.fortress", {"repeat": true})
