class_name SkillCollectionScreen
extends Control
## The pool of skill cards taken into a run. Above, the deck: a grid of 8 x 3 places, filled with the
## cards of the pool. Below, the shelf: every card not in the pool, in one row that slides sideways,
## the owned cards first and then the others (dark), each part from the low tier up, with a filter by tier and a switch
## for owned cards only. A click moves a card between the two with a short slide; "i" or a right click
## opens the detail panel, where a card is also upgraded with shards.
## The deck is edited as a draft: cards come and go freely up to the most, and Apply checks that the
## deck holds the least to the most, and of each tier, and saves it. Auto pick fills the draft from the
## owned cards (SkillCollection.auto_pool). Closing with changes asks whether to save them.
## Opened from the chest screen. Built in code on the wood theme.

signal closed

const WOOD_THEME := preload("res://ui/screens/wood_theme_vi.tres")
const DETAIL_PANEL := preload("res://ui/screens/skill_detail_panel.gd")
const TEXT_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")

@export var dim_color := Color(0.0, 0.0, 0.0, 0.85)
## Width of the panel; its height follows the content, so the shelf sits right above the buttons.
@export var panel_size := Vector2(1280, 0)
@export var title_color := Color(1.0, 0.99, 0.93, 1.0)
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.96)
@export var frame_color := Color(0.7882, 0.6039, 0.2392, 1.0)
@export var panel_margin := 36.0
@export var deck_columns := 8
@export var cell_gap := 8
## Colours of the deck counter: under the least, in range, at the most.
@export var count_low_color := Color(0.88, 0.34, 0.29, 1.0)
@export var count_ok_color := Color(0.48, 0.83, 0.54, 1.0)
@export var count_full_color := Color(0.94, 0.64, 0.23, 1.0)
## The line at the foot: a refusal, and the note that the deck was saved; seconds it stays.
@export var message_color := Color(0.88, 0.34, 0.29, 1.0)
@export var saved_color := Color(0.48, 0.83, 0.54, 1.0)
@export var message_time := 2.4
## Size of an empty place of the deck: the same as a deck card (PoolCard.deck_size).
@export var slot_size := Vector2(144, 124)
@export var slot_color := Color(0.42, 0.31, 0.2, 0.55)
@export var slot_needed_color := Color(0.88, 0.34, 0.29, 0.5)
## Seconds a card takes to slide between the shelf and the deck.
@export var slide_time := 0.28
## Gap between the deck title and the tier chips after it.
@export var head_gap := 16
## Fill of a tier chip whose tier is under its least.
@export var tier_short_fill := Color(0.88, 0.34, 0.29, 0.22)
@export var heading_size := 20
@export var filter_size := 15
@export var filter_chip_size := Vector2(46, 26)
## Space around the shelf cards inside the rail, so a card that grows under the mouse is not cut.
@export var shelf_margin := 10
@export var button_size := Vector2(150, 44)
@export var button_font_size := 20

var _skills: Dictionary[StringName, SkillData] = {}
var _deck_views: Dictionary[StringName, PoolCard] = {}
var _shelf_views: Dictionary[StringName, PoolCard] = {}
var _tier_filters: Dictionary[int, Button] = {}
var _owned_only: Button
var _count_label: Label
## One chip a tier after the deck title: cards of the tier in the draft over its least, red while short.
var _tier_chips: Dictionary[int, Label] = {}
var _message_label: Label
var _deck_grid: GridContainer
var _shelf_row: HBoxContainer
var _rail: SlideRail
var _apply_button: Button
var _auto_button: Button
var _detail: SkillDetailPanel
var _message_tween: Tween
## The cards of the deck as edited (draft) and as saved.
var _draft: Array[StringName] = []
var _saved: Array[StringName] = []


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
	stack.add_theme_constant_override(&"separation", 14)
	panel.add_child(stack)
	stack.add_child(_build_deck())
	stack.add_child(_build_shelf())
	stack.add_child(_build_foot())
	reload()
	_apply_button.grab_focus.call_deferred()


## The card as it shows in the deck, or null when it is not in the draft.
func deck_card(card_id: StringName) -> PoolCard:
	return _deck_views.get(card_id)


## The card as it shows on the shelf, or null when it is in the draft or the filter hides it.
func shelf_card(card_id: StringName) -> PoolCard:
	return _shelf_views.get(card_id)


## Takes the deck as the save holds it, dropping the edits not applied.
func reload() -> void:
	_saved = SkillCollection.get_pool(SaveManager.get_section(SaveManager.META))
	_draft = _saved.duplicate()
	refresh()


## True when the deck was changed and not applied.
func is_changed() -> bool:
	if _draft.size() != _saved.size():
		return true
	for card_id in _draft:
		if not _saved.has(card_id):
			return true
	return false


## Draws the deck and the shelf as the draft holds them now.
func refresh() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var config := SkillCollection.CONFIG
	var order := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	_clear(_deck_grid)
	_clear(_shelf_row)
	_deck_views.clear()
	_shelf_views.clear()
	for card_id in order:
		if _draft.has(card_id):
			var view := _make_card(card_id, meta, PoolCard.Look.DECK)
			view.pressed.connect(_on_deck_pressed)
			_deck_grid.add_child(view)
			_deck_views[card_id] = view
	for slot in range(_deck_views.size(), config.pool_max):
		_deck_grid.add_child(_make_slot(slot < config.pool_min))
	# The shelf: the cards of the account first, then the others; each part from the low tier up.
	var shelf: Array[StringName] = []
	for owned in [true, false]:
		for tier in RewardConfig.Tier.size():
			for card_id in order:
				if SkillCard.tier_of(card_id) == tier and not _draft.has(card_id) \
						and SkillCollection.is_owned(meta, card_id) == owned and _shelf_shows(card_id, owned):
					shelf.append(card_id)
	for card_id in shelf:
		var view := _make_card(card_id, meta, PoolCard.Look.SHELF)
		view.pressed.connect(_on_shelf_pressed)
		_shelf_row.add_child(view)
		_shelf_views[card_id] = view
	var count := _draft.size()
	_count_label.text = UiFormat.tr_fmt(&"pool.count", {"n": count, "max": config.pool_max})
	_count_label.add_theme_color_override(&"font_color", count_low_color if count < config.pool_min \
			else count_full_color if count >= config.pool_max else count_ok_color)
	var counts := SkillCollection.tier_counts(_draft)
	for tier in _tier_chips:
		_show_tier_chip(_tier_chips[tier], tier, counts[tier])
	_apply_button.disabled = not is_changed()


func close() -> void:
	closed.emit()
	queue_free()


## Close, or ask first when the deck has edits that were not applied.
func request_close() -> void:
	if not is_changed():
		close()
		return
	var dialog := ScreenManager.DIALOG_SCENE.instantiate()
	dialog.setup(&"pool.confirm.title", &"pool.confirm.body")
	dialog.set_buttons(&"pool.confirm.save", &"pool.confirm.discard")
	dialog.confirmed.connect(_on_save_confirmed)
	dialog.cancelled.connect(close)
	ScreenManager.open_dialog(dialog)


## Fills the draft with the deck SkillCollection.auto_pool picks from the owned cards; it is saved
## only by Apply, like an edit by hand.
func auto_pick() -> void:
	_draft = SkillCollection.auto_pool(SaveManager.get_section(SaveManager.META))
	refresh()
	_say(tr(&"pool.msg.auto"), saved_color)


## Checks the deck and saves it; false (and a line saying what is wrong) when it cannot be saved.
func apply() -> bool:
	var meta := SaveManager.get_section(SaveManager.META)
	if not SkillCollection.apply_pool(meta, _draft):
		var config := SkillCollection.CONFIG
		var short := SkillCollection.short_tier(_draft)
		if _draft.size() < config.pool_min or _draft.size() > config.pool_max or short < 0:
			_say(UiFormat.tr_fmt(&"pool.msg.need", {"min": config.pool_min, "max": config.pool_max}), message_color)
		else:
			_say(UiFormat.tr_fmt(&"pool.msg.need_tier", {"min": config.tier_min(short),
					"tier": RewardConfig.Tier.keys()[short]}), message_color)
		return false
	SaveManager.save_now()
	_saved = _draft.duplicate()
	refresh()
	_say(tr(&"pool.msg.saved"), saved_color)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog() or is_instance_valid(_detail):
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		request_close()


func _build_deck() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	head.add_child(_heading(&"pool.deck_title"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(head_gap, 0)
	head.add_child(gap)
	for tier in range(RewardConfig.Tier.size() - 1, -1, -1):
		var chip := Label.new()
		chip.add_theme_font_override(&"font", TEXT_FONT)
		chip.add_theme_font_size_override(&"font_size", filter_size)
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.custom_minimum_size = Vector2(0, filter_chip_size.y)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.tooltip_text = UiFormat.tr_fmt(&"pool.tier_need", {"min": SkillCollection.CONFIG.tier_min(tier),
				"tier": RewardConfig.Tier.keys()[tier]})
		head.add_child(chip)
		_tier_chips[tier] = chip
	_count_label = Label.new()
	_count_label.add_theme_font_override(&"font", TEXT_FONT)
	_count_label.add_theme_font_size_override(&"font_size", heading_size)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_count_label)
	box.add_child(head)
	_deck_grid = GridContainer.new()
	_deck_grid.columns = deck_columns
	_deck_grid.add_theme_constant_override(&"h_separation", cell_gap)
	_deck_grid.add_theme_constant_override(&"v_separation", cell_gap)
	box.add_child(_deck_grid)
	return box


func _build_shelf() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	head.add_child(_heading(&"pool.shelf_title"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(10, 0)
	head.add_child(gap)
	for tier in range(RewardConfig.Tier.size() - 1, -1, -1):
		var chip := Button.new()
		chip.text = String(RewardConfig.Tier.keys()[tier])
		chip.toggle_mode = true
		chip.focus_mode = Control.FOCUS_NONE
		chip.add_theme_font_override(&"font", TEXT_FONT)
		chip.add_theme_font_size_override(&"font_size", filter_size)
		for state in [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color", &"font_focus_color"]:
			chip.add_theme_color_override(state, TierRing.color(tier))
		chip.custom_minimum_size = filter_chip_size
		for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
			var chip_style := StyleBoxFlat.new()
			var lit: bool = state == &"pressed" or state == &"hover_pressed"
			chip_style.bg_color = TierRing.color(tier).darkened(0.65) if lit else Color(0.0, 0.0, 0.0, 0.25)
			chip_style.set_border_width_all(3 if lit else 1)
			chip_style.border_color = TierRing.color(tier) if lit or state == &"hover" else TierRing.color(tier).darkened(0.5)
			chip_style.set_corner_radius_all(16)
			chip_style.set_content_margin_all(2)
			chip.add_theme_stylebox_override(state, chip_style)
		chip.toggled.connect(_on_filter_changed.unbind(1))
		head.add_child(chip)
		_tier_filters[tier] = chip
	_owned_only = Button.new()
	_owned_only.text = tr(&"pool.owned_only")
	_owned_only.toggle_mode = true
	_owned_only.focus_mode = Control.FOCUS_NONE
	_owned_only.add_theme_font_override(&"font", TEXT_FONT)
	_owned_only.add_theme_font_size_override(&"font_size", filter_size)
	_owned_only.custom_minimum_size = Vector2(0, filter_chip_size.y)
	_owned_only.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	for state in [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color", &"font_focus_color"]:
		_owned_only.add_theme_color_override(state, title_color)
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		var toggle_style := StyleBoxFlat.new()
		var on: bool = state == &"pressed" or state == &"hover_pressed"
		toggle_style.bg_color = frame_color.darkened(0.6) if on else Color(0.0, 0.0, 0.0, 0.25)
		toggle_style.set_border_width_all(2 if on else 1)
		toggle_style.border_color = frame_color if on or state == &"hover" else frame_color.darkened(0.5)
		toggle_style.set_corner_radius_all(13)
		toggle_style.content_margin_left = 12
		toggle_style.content_margin_right = 12
		toggle_style.content_margin_top = 2
		toggle_style.content_margin_bottom = 2
		_owned_only.add_theme_stylebox_override(state, toggle_style)
	_owned_only.toggled.connect(_on_filter_changed.unbind(1))
	head.add_child(_owned_only)
	box.add_child(head)
	_rail = SlideRail.new()
	_rail.custom_minimum_size = Vector2(0, 206 + shelf_margin * 2)
	_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shelf_row = HBoxContainer.new()
	_shelf_row.add_theme_constant_override(&"separation", 12)
	var margin := MarginContainer.new()
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, shelf_margin)
	margin.add_child(_shelf_row)
	_rail.set_content(margin)
	box.add_child(_rail)
	return box


## The line that says what happened on the left, then Auto pick, Apply and Close on the right.
func _build_foot() -> Control:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 20)
	var top_gap := MarginContainer.new()
	top_gap.add_theme_constant_override(&"margin_top", 10)
	top_gap.add_child(foot)
	_message_label = Label.new()
	_message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_message_label.add_theme_font_override(&"font", TEXT_FONT)
	_message_label.add_theme_font_size_override(&"font_size", 19)
	_message_label.add_to_group(CapsText.KEEP_CASE)
	foot.add_child(_message_label)
	_auto_button = _make_button(&"pool.auto")
	_auto_button.pressed.connect(auto_pick)
	foot.add_child(_auto_button)
	_apply_button = _make_button(&"pool.apply")
	_apply_button.pressed.connect(apply)
	foot.add_child(_apply_button)
	var close_button := _make_button(&"pool.close")
	close_button.pressed.connect(request_close)
	foot.add_child(close_button)
	return top_gap


func _make_button(key: StringName) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.custom_minimum_size = button_size
	button.add_theme_font_size_override(&"font_size", button_font_size)
	CapsText.apply(button)
	return button


func _heading(key: StringName) -> Label:
	var label := Label.new()
	label.text = tr(key)
	label.add_theme_font_override(&"font", TEXT_FONT)
	label.add_theme_font_size_override(&"font_size", heading_size)
	label.add_theme_color_override(&"font_color", frame_color)
	label.add_to_group(CapsText.KEEP_CASE)
	return label


func _make_card(card_id: StringName, meta: Dictionary, look: PoolCard.Look) -> PoolCard:
	var view := PoolCard.new(look)
	view.show_card(card_id, meta, _skills.get(SkillCard.skill_of(card_id)))
	view.info_pressed.connect(_open_detail)
	return view


## A tier chip of the deck head: "C 5/5" in the tier colour, outlined and filled red while the tier
## is under its least.
func _show_tier_chip(chip: Label, tier: int, count: int) -> void:
	var least := SkillCollection.CONFIG.tier_min(tier)
	var short := count < least
	chip.text = UiFormat.tr_fmt(&"pool.tier_count", {"tier": RewardConfig.Tier.keys()[tier], "n": count, "min": least})
	chip.add_theme_color_override(&"font_color", count_low_color if short else TierRing.color(tier))
	var style := StyleBoxFlat.new()
	style.bg_color = tier_short_fill if short else Color(0.0, 0.0, 0.0, 0.25)
	style.set_border_width_all(2 if short else 1)
	style.border_color = count_low_color if short else TierRing.color(tier).darkened(0.3)
	style.set_corner_radius_all(16)
	style.content_margin_left = 10
	style.content_margin_right = 10
	chip.add_theme_stylebox_override(&"normal", style)


## True when the tier chip shows its tier under its least.
func tier_chip_short(tier: int) -> bool:
	var chip: Label = _tier_chips.get(tier)
	return chip != null and chip.get_theme_color(&"font_color") == count_low_color


## An empty place of the deck; a place the deck still has to fill to reach its least is outlined red.
func _make_slot(needed: bool) -> Control:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = slot_size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.18)
	style.set_border_width_all(2)
	style.border_color = slot_needed_color if needed else slot_color
	style.set_corner_radius_all(10)
	slot.add_theme_stylebox_override(&"panel", style)
	return slot


## The tier chips narrow the shelf to the tiers switched on; none on shows every tier, like all of them.
func _shelf_shows(card_id: StringName, owned: bool) -> bool:
	var chip: Button = _tier_filters.get(SkillCard.tier_of(card_id))
	var any_on := _tier_filters.values().any(func(each: Button) -> bool: return each.button_pressed)
	if any_on and chip != null and not chip.button_pressed:
		return false
	return owned or not _owned_only.button_pressed


## Takes the children out at once, so the new ones are not drawn beside the old until the frame ends.
func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _on_filter_changed() -> void:
	refresh()
	_rail.reset()


## A deck card goes back to the shelf; the deck may go under its least while it is edited.
func _on_deck_pressed(card_id: StringName) -> void:
	var from := _deck_views.get(card_id) as PoolCard
	var from_rect := from.get_global_rect()
	_draft.erase(card_id)
	refresh()
	_slide(card_id, PoolCard.Look.DECK, from_rect, _shelf_views)


## A shelf card joins the deck; a card not owned or a deck at its most turns it down.
func _on_shelf_pressed(card_id: StringName) -> void:
	if _rail.dragged:
		return
	var meta := SaveManager.get_section(SaveManager.META)
	var from := _shelf_views.get(card_id) as PoolCard
	if not SkillCollection.is_owned(meta, card_id):
		from.refuse()
		_say(tr(&"pool.msg.locked"), message_color)
		return
	if _draft.size() >= SkillCollection.CONFIG.pool_max:
		from.refuse()
		_say(UiFormat.tr_fmt(&"pool.msg.full", {"max": SkillCollection.CONFIG.pool_max}), message_color)
		return
	var from_rect := from.get_global_rect()
	_draft.append(card_id)
	refresh()
	_slide(card_id, PoolCard.Look.SHELF, from_rect, _deck_views)


## A copy of the card slides from where it was to its new place; the real card shows when it lands.
func _slide(card_id: StringName, from_look: PoolCard.Look, from_rect: Rect2, target_views: Dictionary) -> void:
	var landing := target_views.get(card_id) as PoolCard
	if landing == null:
		return
	var rest := landing.modulate
	landing.modulate = Color(rest, 0.0)
	await get_tree().process_frame
	if not is_instance_valid(landing) or not is_inside_tree():
		return
	var flyer := PoolCard.new(from_look)
	flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flyer.show_card(card_id, SaveManager.get_section(SaveManager.META), _skills.get(SkillCard.skill_of(card_id)))
	add_child(flyer)
	flyer.info_button.visible = false
	flyer.custom_minimum_size = Vector2.ZERO
	flyer.size = from_rect.size
	flyer.global_position = from_rect.position
	flyer.pivot_offset = Vector2.ZERO
	# The card lays its text out at this width on the next frame; it is shown from then on.
	flyer.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(landing) or not is_instance_valid(flyer):
		return
	flyer.modulate.a = 1.0
	flyer.size = from_rect.size
	var target := landing.get_global_rect()
	# Same shape all the way: it grows by the width ratio and its middle ends on the middle of the new place.
	# A place scrolled out of the shelf is reached at the nearest edge of the shelf instead, so the card
	# never leaves the panel, and it fades there.
	var grow := target.size.x / from_rect.size.x
	var flyer_size := from_rect.size * grow
	var bounds := _rail.get_global_rect() if target_views == _shelf_views else _deck_grid.get_global_rect()
	var end_position := target.get_center() - flyer_size * 0.5
	end_position = Vector2(
			clampf(end_position.x, bounds.position.x, maxf(bounds.end.x - flyer_size.x, bounds.position.x)),
			clampf(end_position.y, bounds.position.y, maxf(bounds.end.y - flyer_size.y, bounds.position.y)))
	var tween := create_tween().set_parallel()
	tween.tween_property(flyer, ^"global_position", end_position, slide_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(flyer, ^"scale", Vector2.ONE * grow, slide_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not bounds.encloses(target):
		tween.tween_property(flyer, ^"modulate:a", 0.0, slide_time).set_delay(slide_time * 0.4)
	await tween.finished
	flyer.queue_free()
	if is_instance_valid(landing):
		landing.modulate = rest


func _open_detail(card_id: StringName) -> void:
	if is_instance_valid(_detail):
		return
	_detail = DETAIL_PANEL.new()
	add_child(_detail)
	_detail.upgrade_pressed.connect(_on_upgrade_pressed)
	_detail.closed.connect(refresh)
	_show_detail(card_id)


func _show_detail(card_id: StringName) -> void:
	_detail.show_card(card_id, SaveManager.get_section(SaveManager.META), _skills.get(SkillCard.skill_of(card_id)))


func _on_upgrade_pressed(card_id: StringName) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	if not SkillCollection.level_up(meta, card_id):
		return
	SaveManager.save_now()
	refresh()
	_show_detail(card_id)
	_detail.pop()


## Save was chosen in the close question: the deck is checked like Apply does, and the screen closes
## only when it was saved.
func _on_save_confirmed() -> void:
	if apply():
		close()


## A short line at the foot of the screen, gone after message_time seconds.
func _say(text: String, colour: Color) -> void:
	_message_label.text = text
	_message_label.add_theme_color_override(&"font_color", colour)
	_message_label.modulate = Color.WHITE
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(message_time)
	_message_tween.tween_property(_message_label, ^"modulate:a", 0.0, 0.4)
