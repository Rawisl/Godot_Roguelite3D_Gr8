class_name SkillCollectionScreen
extends Control
## The collection of skill cards: every card with its meta level and shards, and the button that
## spends the shards on the next level. Opened from the chest screen. Built in code on the wood theme.

signal closed

const WOOD_THEME := preload("res://ui/screens/wood_theme_vi.tres")
const COLUMNS := 5

@export var dim_color := Color(0.0, 0.0, 0.0, 0.85)
@export var panel_size := Vector2(1280, 880)
@export var title_color := Color(1.0, 0.99, 0.93, 1.0)
@export var title_outline := Color(0.16, 0.09, 0.04, 1.0)
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.96)
@export var frame_color := Color(0.7882, 0.6039, 0.2392, 1.0)
@export var panel_margin := 36.0

var _skills: Dictionary[StringName, SkillData] = {}
var _views: Dictionary[StringName, CollectionCard] = {}
var _pool_label: Label


func _ready() -> void:
	theme = WOOD_THEME
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for data in SkillRunner.SKILLS:
		_skills[data.id] = data
	var dim := ColorRect.new()
	dim.color = dim_color
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = panel_size
	var frame := StyleBoxFlat.new()
	frame.bg_color = panel_color
	frame.set_border_width_all(3)
	frame.border_color = frame_color
	frame.set_corner_radius_all(14)
	frame.set_content_margin_all(panel_margin)
	panel.add_theme_stylebox_override(&"panel", frame)
	centre.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 16)
	panel.add_child(stack)
	var title := Label.new()
	title.text = tr(&"collection.title")
	title.theme_type_variation = &"LightHeading"
	title.add_theme_color_override(&"font_color", title_color)
	title.add_theme_color_override(&"font_outline_color", title_outline)
	title.add_theme_constant_override(&"outline_size", 6)
	title.add_theme_font_size_override(&"font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	_pool_label = Label.new()
	_pool_label.add_theme_color_override(&"font_color", frame_color)
	_pool_label.add_theme_font_size_override(&"font_size", 28)
	_pool_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_pool_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 14)
	scroll.add_child(grid)
	stack.add_child(scroll)
	for card_id in _sorted_cards():
		var view := CollectionCard.new()
		grid.add_child(view)
		view.upgrade_pressed.connect(_on_upgrade_pressed)
		view.pool_pressed.connect(_on_pool_pressed)
		_views[card_id] = view
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var back := Button.new()
	back.text = tr(&"menu.back")
	back.pressed.connect(close)
	foot.add_child(back)
	stack.add_child(foot)
	refresh()
	CapsText.apply(foot)
	CapsText.apply(title)
	back.grab_focus.call_deferred()


func card_view(card_id: StringName) -> CollectionCard:
	return _views.get(card_id)


## Shows every card as the save holds it now.
func refresh() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	for card_id in _views:
		_views[card_id].show_card(card_id, meta, _skills.get(SkillCard.skill_of(card_id)))
	var config := SkillCollection.CONFIG
	_pool_label.text = UiFormat.tr_fmt(&"collection.pool_count",
			{"n": SkillCollection.get_pool(meta).size(), "min": config.pool_min, "max": config.pool_max})
	CapsText.apply(_pool_label)


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


## Every card, the low tiers first and the cards of one tier in the order of the skills.
func _sorted_cards() -> Array[StringName]:
	var cards := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	var sorted: Array[StringName] = []
	for tier in RewardConfig.Tier.size():
		for card_id in cards:
			if SkillCard.tier_of(card_id) == tier:
				sorted.append(card_id)
	return sorted


func _on_pool_pressed(card_id: StringName) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var changed := SkillCollection.remove_from_pool(meta, card_id) if SkillCollection.in_pool(meta, card_id) \
			else SkillCollection.add_to_pool(meta, card_id)
	if not changed:
		return
	SaveManager.save_now()
	refresh()


func _on_upgrade_pressed(card_id: StringName) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	if not SkillCollection.level_up(meta, card_id):
		return
	SaveManager.save_now()
	refresh()
	_views[card_id].pop()
