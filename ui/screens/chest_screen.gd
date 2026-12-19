class_name ChestScreen
extends Control
## The chest screen of the main menu: the chests the account holds, opened one, ten or a hundred at a
## time. The result is saved before the first card turns; the cards then come in batches of ten, in
## the colour of their tier, and Skip goes straight to the summary. Built in code on the wood theme.

signal closed

const WOOD_THEME := preload("res://ui/screens/wood_theme_vi.tres")
const COLLECTION_SCREEN := preload("res://ui/screens/skill_collection_screen.tscn")
const BATCH := 10
const CHEST_IDS: Array[StringName] = [&"ash", &"dusk"]
const OPEN_COUNTS: Array[int] = [1, 10, 100]

@export var dim_color := Color(0.0, 0.0, 0.0, 0.8)
@export var panel_size := Vector2(1320, 760)
## Seconds between two cards of a batch turning.
@export var card_stagger := 0.09
@export var title_color := Color(1.0, 0.99, 0.93, 1.0)
@export var title_outline := Color(0.16, 0.09, 0.04, 1.0)
## Colour of the text on the panel, which is dark, and of the panel and its frame.
@export var text_color := Color(0.98, 0.93, 0.8, 1.0)
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.94)
@export var frame_color := Color(0.7882, 0.6039, 0.2392, 1.0)
@export var panel_margin := 40.0

## &"pick", &"reveal" or &"summary".
var phase: StringName = &"pick"

var _rng := RandomNumberGenerator.new()
var _skills: Dictionary[StringName, SkillData] = {}
var _results: Array[Dictionary] = []
var _batch := 0
var _open_buttons: Dictionary = {}
var _count_labels: Dictionary[StringName, Label] = {}
var _pick_page: VBoxContainer
var _reveal_page: VBoxContainer
var _summary_page: VBoxContainer
var _grid: GridContainer
var _batch_label: Label
var _next_button: Button
var _skip_button: Button
var _summary_list: VBoxContainer
var _empty_label: Label


func _ready() -> void:
	theme = WOOD_THEME
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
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
	panel.add_child(stack)
	_pick_page = _build_pick_page()
	_reveal_page = _build_reveal_page()
	_summary_page = _build_summary_page()
	for page in [_pick_page, _reveal_page, _summary_page]:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stack.add_child(page)
	_show_phase(&"pick")


## The button that opens count chests of the type, for the layout and for tests.
func button_for(chest_id: StringName, count: int) -> Button:
	return _open_buttons.get("%s:%d" % [chest_id, count])


## Opens count chests of the type. The save is written before any card shows, so closing the game in
## the middle of the cards loses nothing. Does nothing when fewer chests are held.
func open_chests(chest_id: StringName, count: int) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	var cards := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	_results = ChestOpener.open(meta, profile, ChestData.load_chest(chest_id), count, _rng, cards)
	if _results.is_empty():
		return
	SaveManager.save_now()
	if int(ChestOpener.summarize(_results)["prestige"]) > 0:
		EventBus.prestige_balance_changed.emit(int(profile["prestige_balance"]))
	_batch = 0
	_show_batch()
	_show_phase(&"reveal")


## Skips the cards that are left and shows the summary.
func skip() -> void:
	if phase == &"reveal":
		_show_summary()


## Esc: one step back out of the screen.
func go_back() -> void:
	match phase:
		&"reveal":
			skip()
		&"summary":
			_show_phase(&"pick")
		_:
			close()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		go_back()


func _title(key: StringName) -> Label:
	var title := _label(tr(key), 40)
	title.theme_type_variation = &"LightHeading"
	title.add_theme_color_override(&"font_color", title_color)
	title.add_theme_color_override(&"font_outline_color", title_outline)
	title.add_theme_constant_override(&"outline_size", 6)
	return title


## A label in the light text colour, which reads on the dark panel.
func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", text_color)
	label.add_theme_font_size_override(&"font_size", size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _build_pick_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 18)
	page.add_child(_title(&"menu.chests"))
	_empty_label = _label(tr(&"chest.empty"), 26)
	page.add_child(_empty_label)
	for chest_id in CHEST_IDS:
		page.add_child(_build_chest_row(chest_id))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(spacer)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override(&"separation", 24)
	var collection := Button.new()
	collection.text = tr(&"chest.collection")
	collection.pressed.connect(_open_collection)
	foot.add_child(collection)
	var back := Button.new()
	back.text = tr(&"menu.back")
	back.pressed.connect(close)
	foot.add_child(back)
	page.add_child(foot)
	return page


## The collection screen over this one, to spend shards and see the cards.
func _open_collection() -> void:
	var screen := COLLECTION_SCREEN.instantiate() as SkillCollectionScreen
	add_child(screen)
	screen.closed.connect(_refresh_pick)


func _build_chest_row(chest_id: StringName) -> Control:
	var chest := ChestData.load_chest(chest_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	row.add_child(_chest_picture(chest))
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := _label(tr(chest.name_key), 34)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	names.add_child(name_label)
	var count := _label("", 24)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	names.add_child(count)
	_count_labels[chest_id] = count
	row.add_child(names)
	for amount in OPEN_COUNTS:
		var button := Button.new()
		button.text = tr(StringName("chest.open_x%d" % amount))
		button.pressed.connect(open_chests.bind(chest_id, amount))
		row.add_child(button)
		_open_buttons["%s:%d" % [chest_id, amount]] = button
	return row


## The icon of the chest; a swatch of its colour while it has none.
func _chest_picture(chest: ChestData) -> Control:
	if chest.icon != null:
		var icon := TextureRect.new()
		icon.texture = chest.icon
		icon.custom_minimum_size = Vector2(72, 72)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return icon
	var swatch := PanelContainer.new()
	swatch.custom_minimum_size = Vector2(72, 72)
	var style := StyleBoxFlat.new()
	style.bg_color = chest.color
	style.set_border_width_all(3)
	style.border_color = chest.color.lightened(0.45)
	style.set_corner_radius_all(10)
	swatch.add_theme_stylebox_override(&"panel", style)
	return swatch


func _build_reveal_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 18)
	_batch_label = _title(&"menu.chests")
	page.add_child(_batch_label)
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override(&"h_separation", 16)
	_grid.add_theme_constant_override(&"v_separation", 16)
	middle.add_child(_grid)
	page.add_child(middle)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override(&"separation", 24)
	_skip_button = Button.new()
	_skip_button.text = tr(&"chest.skip")
	_skip_button.pressed.connect(skip)
	foot.add_child(_skip_button)
	_next_button = Button.new()
	_next_button.pressed.connect(_on_next_pressed)
	foot.add_child(_next_button)
	page.add_child(foot)
	return page


func _build_summary_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 18)
	page.add_child(_title(&"chest.summary_title"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_summary_list = VBoxContainer.new()
	_summary_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_list.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_summary_list)
	page.add_child(scroll)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var done := Button.new()
	done.text = tr(&"chest.done")
	done.pressed.connect(_show_phase.bind(&"pick"))
	foot.add_child(done)
	page.add_child(foot)
	return page


func _show_phase(new_phase: StringName) -> void:
	phase = new_phase
	_pick_page.visible = new_phase == &"pick"
	_reveal_page.visible = new_phase == &"reveal"
	_summary_page.visible = new_phase == &"summary"
	if new_phase == &"pick":
		_refresh_pick()
	CapsText.apply(self)


func _refresh_pick() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var any := false
	var first: Button = null
	for chest_id in CHEST_IDS:
		var held := SkillCollection.chest_count(meta, chest_id)
		any = any or held > 0
		_count_labels[chest_id].text = UiFormat.tr_fmt(&"chest.count", {"n": held})
		for amount in OPEN_COUNTS:
			var button := button_for(chest_id, amount)
			button.disabled = held < amount
			if first == null and not button.disabled:
				first = button
	_empty_label.visible = not any
	if first != null:
		first.grab_focus.call_deferred()


func _batch_count() -> int:
	return ceili(float(_results.size()) / BATCH)


func _show_batch() -> void:
	for card in _grid.get_children():
		card.queue_free()
		_grid.remove_child(card)
	var start := _batch * BATCH
	var last := _batch == _batch_count() - 1
	_batch_label.text = UiFormat.tr_fmt(&"chest.batch", {"i": _batch + 1, "n": _batch_count()}).to_upper()
	_next_button.text = tr(&"chest.to_summary" if last else &"chest.next")
	_skip_button.visible = not last
	for i in range(start, mini(start + BATCH, _results.size())):
		var card := ChestResultCard.new()
		_grid.add_child(card)
		card.show_result(_results[i], _skills.get(SkillCard.skill_of(_results[i]["card"])))
		card.flip_in((i - start) * card_stagger)
	_next_button.grab_focus.call_deferred()


func _on_next_pressed() -> void:
	if _batch >= _batch_count() - 1:
		_show_summary()
		return
	_batch += 1
	_show_batch()


func _show_summary() -> void:
	for line in _summary_list.get_children():
		line.queue_free()
		_summary_list.remove_child(line)
	var summary := ChestOpener.summarize(_results)
	var new_cards: Array[StringName] = summary["new_cards"]
	if not new_cards.is_empty():
		_add_summary_line(tr(&"chest.summary_new"), true)
		for card in new_cards:
			_add_summary_line("%s  %s" % [_card_name(card), _tier_letter(card)])
	var shards: Dictionary = summary["shards"]
	if not shards.is_empty():
		_add_summary_line(tr(&"chest.summary_shards"), true)
		for card in shards:
			_add_summary_line("%s  %s   %s" % [_card_name(card), _tier_letter(card), UiFormat.tr_fmt(&"chest.shards", {"n": shards[card]})])
	if int(summary["prestige"]) > 0:
		_add_summary_line(UiFormat.tr_fmt(&"chest.prestige", {"n": summary["prestige"]}), true)
	_show_phase(&"summary")


func _add_summary_line(text: String, heading := false) -> void:
	var line := _label(text, 32 if heading else 26)
	if heading:
		line.add_theme_color_override(&"font_color", frame_color)
	_summary_list.add_child(line)


func _card_name(card_id: StringName) -> String:
	var data: SkillData = _skills.get(SkillCard.skill_of(card_id))
	return tr(data.name_key) if data != null else String(card_id)


func _tier_letter(card_id: StringName) -> String:
	return String(RewardConfig.Tier.keys()[clampi(SkillCard.tier_of(card_id), 0, RewardConfig.Tier.size() - 1)])
