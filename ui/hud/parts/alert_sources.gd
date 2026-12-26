class_name AlertSources
extends Node
## Turns game events into alerts for the AlertLayer next to it: the boss enrage warning (T2), the
## enrage itself (T1), the Fortress taking damage while the commander is in the Hazard Trial (T2) and a
## commander who has just come down to low HP and could drink a potion (T2, once a wave), and a sword that has just
## broken (T2): the smithy of the fortress mends it, for whoever wants to go there.
## Each alert is a short main line and an optional second line, without sentence punctuation.
# TODO(kimvux): when AudioManager gets a heartbeat cue, play it while the commander is at low HP.

## The low HP reminder was shown in this wave.
var _potion_told := false

func _ready() -> void:
	EventBus.commander_low_hp_changed.connect(_on_low_hp_changed)
	EventBus.wave_started.connect(func(_wave: int, _is_boss: bool) -> void: _potion_told = false)
	EventBus.run_started.connect(func() -> void: _potion_told = false)
	EventBus.weapon_durability_changed.connect(_on_durability_changed)
	EventBus.boss_timer_milestone.connect(_on_boss_timer_milestone)
	EventBus.boss_enraged.connect(func() -> void:
		_alert(Enums.AlertTier.T1, &"alert.boss_enraged", {"sub_key": &"alert.boss_enraged_sub"}))
	# The sender already spaces this signal out.
	EventBus.hazard_fortress_attacked.connect(func() -> void:
		_alert(Enums.AlertTier.T2, &"alert.hazard.fortress_attacked", {"repeat": true, "urgent": true}))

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
	_alert(Enums.AlertTier.T2, &"alert.low_hp", {"sub_key": sub, "key": TutorialHint.cap_text(TownSupplies.ACTION_POTION), "repeat": true,
			"urgent": true})

func _on_durability_changed(_weapon_id: StringName, value: int, max_value: int) -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	if max_value <= 0 or value > 0 or run == null or run.is_tutorial or run.is_training:
		return
	_alert(Enums.AlertTier.T2, &"alert.weapon_broken", {"sub_key": &"alert.weapon_broken_sub", "repeat": true})

func _on_boss_timer_milestone(t_mark: int) -> void:
	if t_mark == int(GameConfig.enrage_warn_time):
		_alert(Enums.AlertTier.T2, &"alert.boss_enrage_soon", {"seconds": t_mark, "sub_key": &"alert.boss_enrage_soon_sub", "urgent": true})

func _alert(tier: Enums.AlertTier, key: StringName, params: Dictionary = {}) -> void:
	EventBus.alert_requested.emit(int(tier), key, params)
