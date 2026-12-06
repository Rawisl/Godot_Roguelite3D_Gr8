class_name RevivePick
extends VBoxContainer
## Placeholder look: the three revive buffs in the middle of the screen while the commander is
## down, shown revive_pick_delay seconds after the fall. A click or the skill keys 1-3 pick one;
## the countdown does not wait for the choice.
## Talks to CommanderRevive through EventBus only.

const KEYS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3"]
const CARD_SIZE := Vector2(300, 160)

var _title: Label
var _buttons: Array[Button] = []
var _picked: StringName = &""
## pausable_real_time at which the cards show, -1 when none is waiting.
var _show_at: float = -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Label.new()
	_title.theme_type_variation = &"HudLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	add_child(row)
	for i in CommanderRevive.BUFFS.size():
		var button := Button.new()
		button.custom_minimum_size = CARD_SIZE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.text = "%d. %s" % [i + 1, buff_text(CommanderRevive.BUFFS[i])]
		button.pressed.connect(_request.bind(i))
		row.add_child(button)
		_buttons.append(button)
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
			return UiFormat.tr_fmt(&"hud.revive.buff_normal", {"pct": roundi(GameConfig.revive_buff_normal_damage_pct * 100.0)})
		CommanderRevive.BUFF_BOSS:
			return UiFormat.tr_fmt(&"hud.revive.buff_boss", {"pct": roundi(GameConfig.revive_buff_boss_damage_pct * 100.0)})
		CommanderRevive.BUFF_ARMOR:
			return UiFormat.tr_fmt(&"hud.revive.buff_armor", {"pct": roundi(GameConfig.revive_buff_armor_pct * 100.0)})
	return ""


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


## The cards wait revive_pick_delay after the fall, so a click still held from the fight picks
## nothing; the title keeps counting meanwhile.
func _on_countdown_changed(seconds_left: float) -> void:
	if not visible and _show_at < 0.0:
		_show_at = TimeManager.pausable_real_time + maxf(GameConfig.revive_pick_delay, 0.0)
		if GameConfig.revive_pick_delay <= 0.0:
			_process(0.0)
	_title.text = UiFormat.tr_fmt(&"hud.revive.title", {"seconds": ceili(seconds_left - CommanderRevive.EPSILON)})


func _on_picked(id: StringName) -> void:
	_picked = id
	_show_picked()


func _show_picked() -> void:
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(CommanderRevive.BUFFS[i] == _picked)
		_buttons[i].disabled = _picked != &"" and CommanderRevive.BUFFS[i] != _picked


func _close() -> void:
	_show_at = -1.0
	_picked = &""
	hide()
