class_name AlertSources
extends Node
## Turns game events into alerts for the AlertLayer next to it: the boss enrage warning (T2), the
## enrage itself (T1) and the Fortress taking damage while the commander is in the Hazard Trial (T2).
## Each alert is a short main line and an optional second line, without sentence punctuation.
# TODO(kimvux): when AudioManager gets a heartbeat cue, play it while the commander is at low HP.

func _ready() -> void:
	EventBus.boss_timer_milestone.connect(_on_boss_timer_milestone)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.boss_enraged.connect(func() -> void:
		_alert(Enums.AlertTier.T1, &"alert.boss_enraged", {"sub_key": &"alert.boss_enraged_sub"}))
	# The sender already spaces this signal out.
	EventBus.hazard_fortress_attacked.connect(func() -> void:
		_alert(Enums.AlertTier.T2, &"alert.hazard.fortress_attacked", {"repeat": true}))

## A new weather names itself and lists what it changes; nothing is sent when it clears.
func _on_weather_changed(id: StringName, _wave: int) -> void:
	var path := "res://data/weather/%s.tres" % id
	if id == &"" or not ResourceLoader.exists(path):
		return
	var data := load(path) as WeatherData
	var subs: Array = []
	for effect in WeatherChip.effects(data):
		subs.append({"key": &"alert.weather_line", "params": {"text": effect.text}})
		if subs.size() == 3:
			break
	_alert(Enums.AlertTier.T2, &"alert.weather", {"name": tr(data.name_key), "subs": subs, "merge": &"weather"})

func _on_boss_timer_milestone(t_mark: int) -> void:
	if t_mark == int(GameConfig.enrage_warn_time):
		_alert(Enums.AlertTier.T2, &"alert.boss_enrage_soon", {"seconds": t_mark, "sub_key": &"alert.boss_enrage_soon_sub"})

func _alert(tier: Enums.AlertTier, key: StringName, params: Dictionary = {}) -> void:
	EventBus.alert_requested.emit(int(tier), key, params)
