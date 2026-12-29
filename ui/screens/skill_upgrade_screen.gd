class_name SkillUpgradeScreen
extends Control
## The skill cards of the account, five a row (fewer on a narrow phone) on a page that scrolls, each with its tier,
## its meta level and the shards it holds. The cards that can be upgraded now come first, those at the top level last; the order stays
## until the screen is opened again. A press opens the information of the skill (SkillDetailPanel), whose Upgrade
## button spends the shards on the next level.
## Opened from the main menu, over the whole screen like the other wooden screens.

signal closed

const CARD_SCENE := preload("res://ui/screens/upgrade_card.tscn")
const MAX_COLUMNS := 5

var _skills: Dictionary[StringName, SkillData] = {}
var _cards: Dictionary[StringName, UpgradeCard] = {}
var _detail: SkillDetailPanel

@onready var _scroll: ScrollContainer = %Scroll
@onready var _grid: GridContainer = %Cards
@onready var _back: Button = %Back


## The cards of the account that are still in the game. A save can hold cards of skills that were removed.
static func shown_cards(meta: Dictionary) -> Array[StringName]:
	return SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG).filter(func(card_id: StringName) -> bool: return SkillCollection.is_owned(meta, card_id))


## True while the screen has a card with the shards for its next level.
static func has_upgrade(meta: Dictionary) -> bool:
	return shown_cards(meta).any(func(card_id: StringName) -> bool: return SkillCollection.can_level_up(meta, card_id))


func _ready() -> void:
	WorldCover.add(self)
	for data in SkillRunner.SKILLS:
		_skills[data.id] = data
	_scroll.get_v_scroll_bar().theme_type_variation = &"ChestScrollBar"
	_back.pressed.connect(close)
	_fill()
	_fit_columns()
	resized.connect(_fit_columns)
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
	for card_id in shown_cards(meta):
		var group := 0 if SkillCollection.can_level_up(meta, card_id) else 2 if SkillCollection.get_level(meta, card_id) >= top else 1
		groups[group].append(card_id)
	for card_id: StringName in groups[0] + groups[1] + groups[2]:
		var view := CARD_SCENE.instantiate() as UpgradeCard
		_grid.add_child(view)
		view.show_card(card_id, meta, _skill(card_id))
		view.pressed.connect(_on_card_pressed.bind(view))
		view.focus_entered.connect(_follow.bind(view))
		_cards[card_id] = view


## As many cards a row as the screen has room for. It goes by the width of the screen: the page does not scroll
## sideways, so a row that is too long would make the page itself wider.
func _fit_columns() -> void:
	if _grid.get_child_count() == 0:
		return
	var gap := _grid.get_theme_constant(&"h_separation")
	var room := size.x - _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	for holder: MarginContainer in [$Margin, _grid.get_parent()]:
		room -= holder.get_theme_constant(&"margin_left") + holder.get_theme_constant(&"margin_right")
	var card_width := (_grid.get_child(0) as Control).get_combined_minimum_size().x
	_grid.columns = clampi(floori((room + gap) / (card_width + gap)), 1, MAX_COLUMNS)


## The page follows the keyboard. A press focuses a card too, but the page must not move under the finger.
func _follow(view: UpgradeCard) -> void:
	if view.has_focus(true):
		_scroll.ensure_control_visible(view)


func _skill(card_id: StringName) -> SkillData:
	return _skills.get(SkillCard.skill_of(card_id))


## Everything about the skill, with the Upgrade button.
func _on_card_pressed(view: UpgradeCard) -> void:
	if is_instance_valid(_detail):
		return
	_detail = SkillDetailPanel.new()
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


## The panel stays open for the next level, until the player leaves it.
func _upgrade(view: UpgradeCard) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	if not SkillCollection.level_up(meta, view.card_id):
		return
	SaveManager.save_now()
	var data := _skill(view.card_id)
	view.show_card(view.card_id, meta, data)
	_detail.show_card(view.card_id, meta, data)
	_detail.pop()
	AudioManager.play(&"level_up")
