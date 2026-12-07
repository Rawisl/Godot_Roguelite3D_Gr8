class_name RevivePick
extends Control
## The three revive buffs while the commander is down, shown revive_pick_delay seconds after the
## fall over a greyed world, under a ring counting down to the revive. A click or the skill keys
## 1-3 pick one; the countdown does not wait for the choice.
## Talks to CommanderRevive through EventBus only.

const KEYS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3"]
const ICONS := {
	CommanderRevive.BUFF_NORMAL: preload("res://art/icons/skills/sharpness_icon.png"),
	CommanderRevive.BUFF_BOSS: preload("res://art/icons/boss_icon.png"),
	CommanderRevive.BUFF_ARMOR: preload("res://art/icons/shield_icon.png"),
}
const WHAT_KEYS := {
	CommanderRevive.BUFF_NORMAL: &"hud.revive.card_normal",
	CommanderRevive.BUFF_BOSS: &"hud.revive.card_boss",
	CommanderRevive.BUFF_ARMOR: &"hud.revive.card_armor",
}

var _picked: StringName = &""
## pausable_real_time at which the cards show, -1 when none is waiting.
var _show_at: float = -1.0
## The countdown as last sent, when it was sent, and the longest one seen since the fall, so the
## ring runs smoothly between the whole seconds the signal brings.
var _left := 0.0
var _left_at := 0.0
var _total := 0.0

@onready var _ring: CountdownRing = %Ring
@onready var _seconds: Label = %Seconds
@onready var _title: Label = %Title
@onready var _cards: Array[ReviveCard] = [%Card1, %Card2, %Card3]


func _ready() -> void:
	%Ask.text = tr(&"hud.revive.ask")
	%Hint.text = tr(&"hud.revive.hint")
	for i in _cards.size():
		var id: StringName = CommanderRevive.BUFFS[i]
		_cards[i].show_buff(TownStallPanel.key_text(KEYS[i]), ICONS[id], buff_value(id), tr(WHAT_KEYS[id]))
		_cards[i].pressed.connect(_request.bind(i))
	EventBus.revive_countdown_changed.connect(_on_countdown_changed)
	EventBus.revive_buff_picked.connect(_on_picked)
	EventBus.commander_revived.connect(_close)
	EventBus.run_started.connect(_close)
	EventBus.run_ended.connect(_close.unbind(2))
	_close()


## The name of a buff with its numbers from GameConfig.
static func buff_text(id: StringName) -> String:
	match id:
		CommanderRevive.BUFF_NORMAL:
			return UiFormat.tr_fmt(&"hud.revive.buff_normal", {"pct": _pct(id)})
		CommanderRevive.BUFF_BOSS:
			return UiFormat.tr_fmt(&"hud.revive.buff_boss", {"pct": _pct(id)})
		CommanderRevive.BUFF_ARMOR:
			return UiFormat.tr_fmt(&"hud.revive.buff_armor", {"pct": _pct(id)})
	return ""


## The size of a buff alone, as the card writes it large.
static func buff_value(id: StringName) -> String:
	return UiFormat.tr_fmt(&"hud.revive.value", {"pct": _pct(id)})


static func _pct(id: StringName) -> int:
	match id:
		CommanderRevive.BUFF_NORMAL:
			return roundi(GameConfig.revive_buff_normal_damage_pct * 100.0)
		CommanderRevive.BUFF_BOSS:
			return roundi(GameConfig.revive_buff_boss_damage_pct * 100.0)
		CommanderRevive.BUFF_ARMOR:
			return roundi(GameConfig.revive_buff_armor_pct * 100.0)
	return 0


func _unhandled_input(event: InputEvent) -> void:
	if not visible or TimeManager.is_paused:
		return
	for i in KEYS.size():
		if event.is_action_pressed(KEYS[i]) and not event.is_echo():
			get_viewport().set_input_as_handled()
			_request(i)
			return


func _request(index: int) -> void:
	if not TimeManager.is_paused:
		EventBus.revive_buff_pick_requested.emit(CommanderRevive.BUFFS[index])
	_show_picked()


func _process(_delta: float) -> void:
	if _show_at >= 0.0 and TimeManager.pausable_real_time >= _show_at:
		_show_at = -1.0
		_picked = &""
		_show_picked()
		show()
	if visible and _total > 0.0:
		var left := maxf(_left - (TimeManager.pausable_real_time - _left_at), 0.0)
		_ring.share = left / _total


## The cards wait revive_pick_delay after the fall, so a click still held from the fight picks
## nothing; the countdown keeps running meanwhile.
func _on_countdown_changed(seconds_left: float) -> void:
	if not visible and _show_at < 0.0:
		_show_at = TimeManager.pausable_real_time + maxf(GameConfig.revive_pick_delay, 0.0)
		_total = 0.0
		if GameConfig.revive_pick_delay <= 0.0:
			_process(0.0)
	_left = seconds_left
	_left_at = TimeManager.pausable_real_time
	_total = maxf(_total, seconds_left)
	var whole := ceili(seconds_left - CommanderRevive.EPSILON)
	_seconds.text = str(whole)
	_title.text = UiFormat.tr_fmt(&"hud.revive.title", {"seconds": whole})


func _on_picked(id: StringName) -> void:
	_picked = id
	_show_picked()


func _show_picked() -> void:
	for i in _cards.size():
		var id: StringName = CommanderRevive.BUFFS[i]
		_cards[i].show_state(id == _picked, _picked != &"" and id != _picked)


func _close() -> void:
	_show_at = -1.0
	_picked = &""
	_total = 0.0
	hide()
