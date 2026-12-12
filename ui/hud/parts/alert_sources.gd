class_name AlertSources
extends Node
## Turns game events into alerts for the AlertLayer next to it: the boss enrage warning (T2), the
## enrage itself (T1), the Fortress taking damage while the commander is in the Hazard Trial (T2) and a
## commander who has just come down to low HP and could drink a potion (T2, once a wave).
## Each alert is a short main line and an optional second line, without sentence punctuation.
# TODO(kimvux): when AudioManager gets a heartbeat cue, play it while the commander is at low HP.

## The low HP reminder was shown in this wave.
var _potion_told := false

func _ready() -> void:
	EventBus.commander_low_hp_changed.connect(_on_low_hp_changed)
	EventBus.wave_started.connect(func(_wave: int, _is_boss: bool) -> void: _potion_told = false)
	EventBus.run_started.connect(func() -> void: _potion_told = false)
	EventBus.boss_timer_milestone.connect(_on_boss_timer_milestone)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.boss_enraged.connect(func() -> void:
		_alert(Enums.AlertTier.T1, &"alert.boss_enraged", {"sub_key": &"alert.boss_enraged_sub"}))
	# The sender already spaces this signal out.
	EventBus.hazard_fortress_attacked.connect(func() -> void:
		_alert(Enums.AlertTier.T2, &"alert.hazard.fortress_attacked", {"repeat": true}))

## Says to drink, or where to buy when none is left. Silent where no potion can be drunk or a lesson leads.
func _on_low_hp_changed(is_low: bool) -> void:
	if not is_low or _potion_told or BeginnerRun.is_explaining(get_tree()):
		return
	var hero := get_tree().get_first_node_in_group(&"commander")
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	if hero == null or run == null or run.is_tutorial or run.is_training or hero.call(&"is_in_hazard_room"):
		return
	var bag := hero.get(&"town_supplies") as TownSupplies
	if bag == null:
		return
	_potion_told = true
	var sub := &"alert.low_hp_empty"
	if bag.potions > 0:
		sub = &"alert.low_hp_drink_phone" if PhoneInput.enabled else &"alert.low_hp_drink"
	_alert(Enums.AlertTier.T2, &"alert.low_hp", {"sub_key": sub, "key": TutorialHint.cap_text(TownSupplies.ACTION_POTION), "repeat": true})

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
