class_name HazardHud
extends VBoxContainer
## Alerts of the Hazard event: the boss wave that rolled it, the fall into the room, a pillar cut
## out of order, all pillars broken, and how the room ended. The room cannot be left by hand (it
## ends when the commander or the boss dies), so the Leave button of the scene stays hidden.

@onready var _leave: Button = %LeaveButton


func _ready() -> void:
	visible = false
	_leave.visible = false
	_leave.disabled = true
	EventBus.hazard_event_rolled.connect(_on_event_rolled)
	EventBus.hazard_trial_entered.connect(_on_entered.unbind(2))
	EventBus.hazard_pillar_wrong_hit.connect(_on_wrong_hit.unbind(1))
	EventBus.hazard_pillars_cleared.connect(_on_pillars_cleared)
	EventBus.hazard_trial_exited.connect(_on_exited)


func _on_event_rolled(_wave: int, active: bool) -> void:
	if active:
		_alert(Enums.AlertTier.T2, &"alert.hazard.event", {"sub_key": &"alert.hazard.event_sub"})


func _on_entered() -> void:
	_alert(Enums.AlertTier.T2, &"alert.hazard.entered", {"sub_key": &"alert.hazard.entered_sub"})


func _on_wrong_hit() -> void:
	_alert(Enums.AlertTier.T3, &"alert.hazard.wrong_pillar", {"repeat": true})


func _on_pillars_cleared() -> void:
	_alert(Enums.AlertTier.T2, &"alert.hazard.pillars_cleared", {"sub_key": &"alert.hazard.pillars_cleared_sub"})


func _on_exited(result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	match result:
		HazardTrial.BOSS_DIED:
			_alert(Enums.AlertTier.T3, &"alert.hazard.boss_died")
		HazardTrial.HERO_DIED:
			_alert(Enums.AlertTier.T2, &"alert.hazard.hero_died", {"sub_key": &"alert.hazard.hero_died_sub"})


func _alert(tier: Enums.AlertTier, key: StringName, params: Dictionary = {}) -> void:
	EventBus.alert_requested.emit(int(tier), key, params)
