class_name RevivePick
extends Control
## The three revive buffs while the commander is down, shown revive_pick_delay seconds after the
## fall over a greyed world, under a ring counting down to the revive. A click or the skill keys
## 1-3 pick one; the countdown does not wait for the choice. Until one is picked the cards ask for
## the mouse cursor, which the third-person view takes back afterwards.
## Talks to CommanderRevive through EventBus only.

const KEYS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3"]
const CURSOR_FREE_GROUP := &"frees_cursor"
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

const DEATH_FONT := preload("res://ui/theme/fonts/Cinzel.ttf")

var _shade: ColorRect
var _death_backdrop: TextureRect
var _death: Label
var _reveal: Tween
@onready var _choices: HBoxContainer = %Cards
var _picked: StringName = &""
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
	_create_death_overlay()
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
	if not visible or not _choices.visible or TimeManager.is_paused:
		return
	for i in KEYS.size():
		if event.is_action_pressed(KEYS[i]) and not event.is_echo():
			get_viewport().set_input_as_handled()
			_request(i)
			return


func _request(index: int) -> void:
	if visible and _choices.visible and not TimeManager.is_paused:
		EventBus.revive_buff_pick_requested.emit(CommanderRevive.BUFFS[index])
	_show_picked()


func _process(_delta: float) -> void:
	if visible and _total > 0.0:
		var left := maxf(_left - (TimeManager.pausable_real_time - _left_at), 0.0)
		_ring.share = left / _total


func _on_countdown_changed(seconds_left: float) -> void:
	if not visible:
		_picked = &""
		_show_picked()
		_total = 0.0
		show()
		_play_death()
	_left = seconds_left
	_left_at = TimeManager.pausable_real_time
	_total = maxf(_total, seconds_left)
	var whole := ceili(seconds_left - CommanderRevive.EPSILON)
	_seconds.text = str(whole)
	_title.text = UiFormat.tr_fmt(&"hud.revive.title", {"seconds": whole})


func _on_picked(id: StringName) -> void:
	_picked = id
	_show_picked()
	_free_cursor(false)


func _free_cursor(free: bool) -> void:
	if free and not is_in_group(CURSOR_FREE_GROUP):
		add_to_group(CURSOR_FREE_GROUP)
	elif not free and is_in_group(CURSOR_FREE_GROUP):
		remove_from_group(CURSOR_FREE_GROUP)


func _show_picked() -> void:
	for i in _cards.size():
		var id: StringName = CommanderRevive.BUFFS[i]
		_cards[i].show_state(id == _picked, _picked != &"" and id != _picked)


func _close() -> void:
	if _reveal:
		_reveal.kill()
	_shade.hide()
	_picked = &""
	_total = 0.0
	_free_cursor(false)
	hide()


func _create_death_overlay() -> void:
	$Shade.hide()
	_shade = ColorRect.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	move_child(_shade, 0)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.34, 0.66, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.02, 0.01, 0.025, 0.97), Color(0.02, 0.01, 0.025, 0.97), Color(0, 0, 0, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	_death_backdrop = TextureRect.new()
	_death_backdrop.texture = texture
	_death_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_death_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.add_child(_death_backdrop)
	_death_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death = Label.new()
	_shade.add_child(_death)
	_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.text = "YOU DIED"
	_death.add_theme_font_override("font", DEATH_FONT)
	_death.add_theme_font_size_override("font_size", 104)
	_death.add_theme_color_override("font_color", Color("eb4656"))
	_death.add_theme_color_override("font_outline_color", Color("26090f"))
	_death.add_theme_constant_override("outline_size", 10)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _play_death() -> void:
	_choices.hide()
	$Top.hide()
	$Hint.hide()
	_shade.show()
	_shade.color = Color(0.047, 0.015, 0.032, 0.36)
	_shade.modulate.a = 0.0
	_death_backdrop.show()
	_death.show()
	_choices.modulate.a = 0.0
	_reveal = create_tween().set_ignore_time_scale(true)
	var reduced_motion: bool = GameState.get_setting(&"reduced_motion", false) == true
	var fade := 0.0 if reduced_motion else 0.25
	_reveal.tween_interval(0.2)
	_reveal.tween_property(_shade, "modulate:a", 1.0, fade)
	_reveal.tween_interval(maxf(2.0, GameConfig.revive_pick_delay - 0.2 - fade))
	_reveal.tween_callback(_reveal_cards)
	_reveal.tween_property(_choices, "modulate:a", 1.0, fade)


func _reveal_cards() -> void:
	_death.hide()
	$Top.show()
	$Hint.show()
	_choices.show()
	_free_cursor(_picked == &"")
