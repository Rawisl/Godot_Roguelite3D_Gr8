class_name AlertSources
extends Node
## Turns game events into alerts for the AlertLayer next to it: the boss enrage warning (T2), the
## enrage itself (T1) and the Fortress taking damage while the commander is in the Hazard Trial (T2).
## Each alert is a short main line and an optional second line, without sentence punctuation.
# TODO(kimvux): when AudioManager gets a heartbeat cue, play it while the commander is at low HP.

func _ready() -> void:
	EventBus.boss_timer_milestone.connect(_on_boss_timer_milestone)
	EventBus.boss_enraged.connect(func() -> void:
		_alert(Enums.AlertTier.T1, &"alert.boss_enraged", {"sub_key": &"alert.boss_enraged_sub"}))
	# The sender already spaces this signal out.
	EventBus.hazard_fortress_attacked.connect(func() -> void:
		_alert(Enums.AlertTier.T2, &"alert.hazard.fortress_attacked", {"repeat": true}))

func _on_boss_timer_milestone(t_mark: int) -> void:
	if t_mark == int(GameConfig.enrage_warn_time):
		_alert(Enums.AlertTier.T2, &"alert.boss_enrage_soon", {"seconds": t_mark, "sub_key": &"alert.boss_enrage_soon_sub"})

func _alert(tier: Enums.AlertTier, key: StringName, params: Dictionary = {}) -> void:
	EventBus.alert_requested.emit(int(tier), key, params)
