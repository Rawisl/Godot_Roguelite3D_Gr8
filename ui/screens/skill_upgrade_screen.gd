class_name SkillUpgradeScreen
extends Control
## The skill cards of the account, five a row on a page that scrolls, each with its tier, its meta level and the
## shards it holds. The cards that can be upgraded now come first, those at the top level last; the order stays
## until the screen is opened again. A press opens the information of the skill (SkillDetailPanel), which asks
## whether to spend the shards on the next level.
## Opened from the main menu, over the whole screen like the other wooden screens.

signal closed

const CARD_SCENE := preload("res://ui/screens/upgrade_card.tscn")

## The line at the foot that says a card went up; seconds it stays.
@export var done_color := Color(0.48, 0.83, 0.54, 1.0)
@export var message_time := 2.4
@export var phone_message_size := 34

var _skills: Dictionary[StringName, SkillData] = {}
var _cards: Dictionary[StringName, UpgradeCard] = {}
var _detail: SkillDetailPanel
var _message_tween: Tween

@onready var _scroll: ScrollContainer = %Scroll
@onready var _grid: GridContainer = %Cards
@onready var _message: Label = %Message
@onready var _back: Button = %Back


## True while the account holds a card with the shards for its next level.
static func has_upgrade(meta: Dictionary) -> bool:
	return SkillCollection.owned_cards(meta).any(func(card_id: StringName) -> bool: return SkillCollection.can_level_up(meta, card_id))


func _ready() -> void:
	WorldCover.add(self)
	for data in SkillRunner.SKILLS:
		_skills[data.id] = data
	_scroll.get_v_scroll_bar().theme_type_variation = &"ChestScrollBar"
	_back.pressed.connect(close)
	if PhoneInput.enabled:
		_message.add_theme_font_size_override(&"font_size", phone_message_size)
	_fill()
	_back.grab_focus.call_deferred(true)


func close() -> void:
	closed.emit()
	queue_free()


## The card as it shows here, or null when the account does not own it.
func card(card_id: StringName) -> UpgradeCard:
	return _cards.get(card_id)


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog() or is_instance_valid(_detail):
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func _fill() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var top := SkillCollection.CONFIG.max_level()
	var groups: Array[Array] = [[], [], []]
	for card_id in SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG):
		if not SkillCollection.is_owned(meta, card_id):
			continue
		var group := 0 if SkillCollection.can_level_up(meta, card_id) else 2 if SkillCollection.get_level(meta, card_id) >= top else 1
		groups[group].append(card_id)
	for card_id: StringName in groups[0] + groups[1] + groups[2]:
		var view := CARD_SCENE.instantiate() as UpgradeCard
		_grid.add_child(view)
		view.show_card(card_id, meta, _skill(card_id))
		view.pressed.connect(_on_card_pressed.bind(view))
		view.focus_entered.connect(_follow.bind(view))
		_cards[card_id] = view


## The page follows the keyboard. A press focuses a card too, but the page must not move under the finger.
func _follow(view: UpgradeCard) -> void:
	if view.has_focus(true):
		_scroll.ensure_control_visible(view)


func _skill(card_id: StringName) -> SkillData:
	return _skills.get(SkillCard.skill_of(card_id))


## Everything about the skill, with the question at its foot when the card can be upgraded.
func _on_card_pressed(view: UpgradeCard) -> void:
	if is_instance_valid(_detail):
		return
	_detail = SkillDetailPanel.new()
	_detail.asks = true
	# Over the card that is lit, which stands over its neighbours.
	_detail.z_index = 2
	add_child(_detail)
	_detail.show_card(view.card_id, SaveManager.get_section(SaveManager.META), _skill(view.card_id))
	_detail.upgrade_pressed.connect(_upgrade.bind(view).unbind(1))
	_hold_focus(true)
	_detail.closed.connect(func() -> void:
		_hold_focus(false)
		view.grab_focus(true))


## While the panel is open the keyboard stays on its buttons.
func _hold_focus(held: bool) -> void:
	for behind: Control in [$Margin, _back]:
		behind.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if held else FOCUS_BEHAVIOR_INHERITED


func _upgrade(view: UpgradeCard) -> void:
	_detail.close()
	var meta := SaveManager.get_section(SaveManager.META)
	if not SkillCollection.level_up(meta, view.card_id):
		return
	SaveManager.save_now()
	var data := _skill(view.card_id)
	view.show_card(view.card_id, meta, data)
	view.pop()
	AudioManager.play(&"level_up")
	_say(UiFormat.tr_fmt(&"upgrade.msg.done", {"name": tr(data.name_key), "level": SkillCollection.get_level(meta, view.card_id)}))


## A short line at the foot of the screen, gone after message_time seconds.
func _say(text: String) -> void:
	_message.text = text
	_message.add_theme_color_override(&"font_color", done_color)
	_message.modulate = Color.WHITE
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(message_time)
	_message_tween.tween_property(_message, ^"modulate:a", 0.0, 0.4)
