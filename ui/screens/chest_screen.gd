class_name ChestScreen
extends Control
## The chest screen of the main menu, over the tavern room: the camera looks at a spot of the floor where
## a portal opens and a chest of the chosen type falls out of it. Left: the odds of each tier and the
## chests the account holds (the chosen one has an arrow); over the chest, once the portal has shut: its name; right: the cards that can come, grey while not
## owned, with the bar of their shards; below the chest: "<  Open x1  >", where the arrows change what the
## button opens (one, ten, or all of the chests of the type). Without a room (the tests, the lab) the
## chest stands in a viewport of its own.
## The result is saved before the first card turns. The cards that came are gathered (the same card once,
## with how many times), and shown a tier at a time, low to high, four on a screen. While they show the
## panels are gone: the chest shakes with the light of the tier and bursts open, little lights fly from it
## to the cards, the screen around darkens and the cards turn face up one by one; when the tier is done
## the chest shuts and opens again for the next one. The moves of the chest cannot be skipped. A tap on
## cards that are turning shows them all face up, a tap on shown cards goes on, and a held press goes
## straight to the end, the moves of the chest included; the ring in the corner fills while it is held.
## Built in code on the wood theme.

signal closed

const WOOD_THEME := preload("res://ui/screens/wood_theme_vi.tres")
## Cards on one screen of the reveal.
const PAGE_CARDS := 4
const CHEST_IDS: Array[StringName] = [&"ash", &"dusk"]
## What the open button opens, in the order the arrows go through; OPEN_ALL opens every chest of the
## type that is held.
const OPEN_ALL := 0
const OPEN_MODES: Array[int] = [1, 10, OPEN_ALL]
const BODY_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const DRAG_SCROLL := preload("res://ui/screens/drag_scroll.gd")

## Seconds between two cards of a screen starting to turn.
@export var flip_stagger := 0.3
## The same for the screens of the recap, which has up to eight cards.
@export var recap_stagger := 0.12
## Seconds a press must be held to skip to the end.
@export var hold_time := 0.6
## The darkness added around the cards while they show, and the seconds it takes to come and go.
@export var shade_alpha := 0.6
@export var shade_time := 0.35
## The lights that fly from the chest to each card: how many, the seconds they take, the gap between two
## cards, and their size in pixels.
@export var lights_per_card := 10
@export var light_flight_time := 0.55
@export var light_card_gap := 0.12
@export var light_size := 9.0
@export var title_color := Color(1.0, 0.99, 0.93, 1.0)
@export var title_outline := Color(0.16, 0.09, 0.04, 1.0)
## Colour of the text on the panels, which are dark, and of the panel and its frame.
@export var text_color := Color(0.98, 0.93, 0.8, 1.0)
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.94)
@export var frame_color := Color(0.7882, 0.6039, 0.2392, 1.0)
## Colour of the text on the wooden rows of the chests held.
@export var row_text_color := Color.BLACK
@export var panel_margin := 40.0
## The side panels: the gap to the edge of the screen, the width of the left ones and of the card list.
@export var edge_gap := 40.0
@export var left_width := 340.0
@export var list_width := 656.0
## The card list shows this many columns and rows at once; the rest scrolls.
@export var list_columns := 4
@export var list_rows := 4
## The share of the height the cards of the reveal take, the rest is the chest's.
@export var cards_share := 0.58
## The chest of the stage when it stands in a viewport of its own, and the portal's height above the floor.
@export var portal_height := 1.9

## &"pick" or &"reveal".
var phase: StringName = &"pick"
## What the screen of the reveal is doing: the chest playing, the cards turning, or all face up.
enum Step { CHEST, FLIPPING, SHOWN }
var step := Step.SHOWN
## The chest of the room this screen stands in; null makes the chest stand in a viewport of its own.
var room: MenuRoom
## The chest type that is chosen, and what the open button opens (an index of OPEN_MODES).
var selected: StringName = &"ash"
var mode_index := 0
var open_button: Button
var prev_button: Button
var next_button: Button

var _rng := RandomNumberGenerator.new()
var _skills: Dictionary[StringName, SkillData] = {}
var _results: Array[Dictionary] = []
var _pages: Array[Dictionary] = []
var _page_index := 0
var _cards: Array[ChestResultCard] = []
## Changes at every screen and at a skip, so a move waiting on a timer sees it is out of date.
var _token := 0
## Changes when a chest is dropped, dismissed or opened, so a drop that is cut short does not go on.
var _drop_token := 0
var _pressing := false
var _held := 0.0
var _hold_fired := false
var _closing := false
var _skip_hint: Control
## True while a chest falls or goes: the buttons wait.
var _busy := false
var _chest_shown := false
var _hud: Control
var _rate_rows: VBoxContainer
var _chest_rows: Dictionary[StringName, Button] = {}
var _count_labels: Dictionary[StringName, Label] = {}
var _arrows: Dictionary[StringName, Label] = {}
var _tiles: GridContainer
var _reveal_page: Control
var _stage: ChestStage
var _portal: ChestPortal
var _card_row: GridContainer
var _cards_area: Control
var _below_area: Control
## True while every card that came is shown at once (the skip), and while the chest dissolves at the end.
var _recap := false
var _finishing := false
var _shade: ColorRect
var _lights: Control
var _shade_tween: Tween


func _ready() -> void:
	theme = WOOD_THEME
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	for data in SkillRunner.SKILLS:
		_skills[data.id] = data
	var meta := SaveManager.get_section(SaveManager.META)
	selected = CHEST_IDS[0]
	for chest_id in CHEST_IDS:
		if SkillCollection.chest_count(meta, chest_id) > 0:
			selected = chest_id
			break
	# The darkness of the reveal, the chest, the panels and the reveal, from the back to the front.
	_shade = ColorRect.new()
	_shade.color = Color(0.0, 0.0, 0.0, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_stage = ChestStage.new()
	add_child(_stage)
	if room != null:
		_stage.attach(room.chest_anchor(), room.view_camera())
		_portal = ChestPortal.new()
		room.chest_anchor().add_child(_portal)
		_portal.position = Vector3(0.0, portal_height, 0.0)
		_portal.closed.connect(_show_name)
		_stage.beat.connect(room.shake)
	else:
		_stage.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_stage.offset_left = -_stage.stage_size.x * 0.5
		_stage.offset_right = _stage.stage_size.x * 0.5
		_stage.offset_top = -_stage.stage_size.y - 30.0
		_stage.offset_bottom = -30.0
	_stage.hide_chest()
	_hud = _build_hud()
	add_child(_hud)
	_reveal_page = _build_reveal_page()
	add_child(_reveal_page)
	_show_phase(&"pick")
	_drop_chest.call_deferred()


## Opens count chests of the type (OPEN_ALL: every one that is held). The save is written before any card
## shows, so closing the game in the middle of the cards loses nothing. Does nothing when fewer chests
## are held.
func open_chests(chest_id: StringName, count: int) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	# Fewer chests than asked for: it opens the ones that are held.
	var held := SkillCollection.chest_count(meta, chest_id)
	count = held if count == OPEN_ALL else mini(count, held)
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	var cards := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	_results = ChestOpener.open(meta, profile, ChestData.load_chest(chest_id), count, _rng, cards)
	if _results.is_empty():
		return
	SaveManager.save_now()
	if int(ChestOpener.summarize(_results)["prestige"]) > 0:
		EventBus.prestige_balance_changed.emit(int(profile["prestige_balance"]))
	var chest := ChestData.load_chest(chest_id)
	_pages = ChestOpener.paginate(ChestOpener.merge(_results), PAGE_CARDS)
	# A chest that is still falling stops where it is, on the floor.
	_drop_token += 1
	_busy = false
	_recap = false
	_finishing = false
	if _portal != null:
		_portal.shut_now()
	_stage.setup(chest)
	_stage.hide_name()
	_stage.show_chest()
	_chest_shown = true
	if room != null:
		room.focus_chest(_stage.world_yaw, true)
	_clear_cards()
	_clear_lights()
	_shade.color.a = 0.0
	_show_phase(&"reveal")
	_show_page(0)


## Opens what the button says (one, ten or all) of the chosen chest.
func open_selected() -> void:
	open_chests(selected, OPEN_MODES[mode_index])


## The arrows: moves what the open button opens one step along OPEN_MODES, round the ends.
func cycle_mode(step_by: int) -> void:
	mode_index = posmod(mode_index + step_by, OPEN_MODES.size())
	_refresh_pick()


## Chooses the chest type: the chest on the floor goes and the chosen one falls out of the portal.
func select_chest(chest_id: StringName) -> void:
	if chest_id == selected or phase != &"pick" or _closing:
		return
	_drop_token += 1
	var token := _drop_token
	selected = chest_id
	_stage.hide_name()
	if _portal != null:
		_portal.shut_now()
	_refresh_pick()
	if _chest_shown:
		_busy = true
		_refresh_pick()
		_chest_shown = false
		_stage.dismiss()
		await _stage.finished
		if token != _drop_token:
			return
	_drop_chest()


## The skip: the chest goes at once and every card that came is shown, eight to a screen in two rows of
## four, turning face up the same way. Skipping again (or after the last of them, a tap) ends the reveal
## and the panels come back.
func skip() -> void:
	if phase != &"reveal":
		return
	_token += 1
	if _recap or _finishing:
		_stage.skip()
		_stage.hide_chest()
		_end_reveal()
		return
	_stage.skip()
	_stage.hide_chest()
	_recap = true
	_pages = _recap_pages(ChestOpener.merge(_results))
	_cards_area.size_flags_stretch_ratio = 1.0
	_below_area.visible = false
	_show_recap_page(0)


## One tap on the reveal: turns the cards that are turning face up at once, or goes on to the next
## screen, and ends the reveal after the last. The moves of the chest are not ended by a tap.
func tap() -> void:
	if phase != &"reveal":
		return
	match step:
		Step.FLIPPING:
			_token += 1
			_clear_lights()
			_set_shade(shade_alpha)
			for card in _cards:
				card.modulate.a = 1.0
				card.scale = Vector2.ONE
				card.reveal_now()
			step = Step.SHOWN
		Step.SHOWN:
			if _recap:
				if _page_index >= _pages.size() - 1:
					_end_reveal()
				else:
					_show_recap_page(_page_index + 1)
			elif _page_index >= _pages.size() - 1:
				_finish_reveal()
			else:
				_show_page(_page_index + 1)


## Esc: one step back out of the screen.
func go_back() -> void:
	match phase:
		&"reveal":
			skip()
		_:
			close()


## Leaves the screen: the chest goes first, then closed comes and the screen frees itself.
func close() -> void:
	if _closing:
		return
	_closing = true
	_drop_token += 1
	_hud.hide()
	_stage.hide_name()
	if _portal != null:
		_portal.shut_now()
	if _chest_shown:
		_stage.dismiss()
		await _stage.finished
	if _portal != null:
		_portal.queue_free()
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	if phase == &"reveal":
		_skip_hint.queue_redraw()
	if not _pressing or _hold_fired or phase != &"reveal":
		return
	_held += delta
	if _held >= hold_time:
		_hold_fired = true
		skip()


func _on_reveal_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or phase != &"reveal":
		return
	if button.pressed:
		_pressing = true
		_held = 0.0
		_hold_fired = false
		return
	var was_tap := _pressing and not _hold_fired
	_pressing = false
	if was_tap:
		tap()


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog() or _closing:
		return
	if phase == &"reveal" and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		tap()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		go_back()


## A label for the lines of the panels: mixed case, in the body font.
func _body_label(text: String, size: int) -> Label:
	var label := _label(text, size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_override(&"font", BODY_FONT)
	label.add_to_group(CapsText.KEEP_CASE)
	return label


## A label in the light text colour, which reads on the dark panel.
func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", text_color)
	label.add_theme_font_size_override(&"font_size", size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## A dark panel with the gold frame.
func _framed(min_size := Vector2.ZERO) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	var frame := StyleBoxFlat.new()
	frame.bg_color = panel_color
	frame.set_border_width_all(3)
	frame.border_color = frame_color
	frame.set_corner_radius_all(14)
	frame.set_content_margin_all(panel_margin * 0.4)
	panel.add_theme_stylebox_override(&"panel", frame)
	return panel


## A button whose text keeps its case ("Open x1").
func _plain_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_to_group(CapsText.KEEP_CASE)
	return button


## The panels over the room: the odds and the chests on the left, the
## cards on the right, the open button with its arrows at the bottom.
func _build_hud() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rates := _framed()
	rates.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rates.offset_left = edge_gap
	rates.offset_top = edge_gap
	rates.offset_right = edge_gap + left_width
	var rates_box := VBoxContainer.new()
	rates_box.add_theme_constant_override(&"separation", 6)
	var rates_title := _body_label(tr(&"chest.rates"), 26)
	rates_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rates_box.add_child(rates_title)
	rates_box.add_child(HSeparator.new())
	_rate_rows = VBoxContainer.new()
	_rate_rows.add_theme_constant_override(&"separation", 4)
	rates_box.add_child(_rate_rows)
	rates.add_child(rates_box)
	root.add_child(rates)
	var held := _framed()
	held.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	held.offset_left = edge_gap
	held.offset_right = edge_gap + left_width
	held.offset_bottom = -edge_gap
	held.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var held_box := VBoxContainer.new()
	held_box.add_theme_constant_override(&"separation", 6)
	for chest_id in CHEST_IDS:
		held_box.add_child(_build_chest_row(chest_id))
	held.add_child(held_box)
	root.add_child(held)
	var cards := _framed()
	cards.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cards.offset_left = -edge_gap - list_width
	cards.offset_right = -edge_gap
	cards.offset_top = edge_gap
	cards.offset_bottom = edge_gap
	var cards_box := VBoxContainer.new()
	cards_box.add_theme_constant_override(&"separation", 6)
	var cards_title := _body_label(tr(&"chest.pool"), 26)
	cards_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cards_box.add_child(cards_title)
	cards_box.add_child(HSeparator.new())
	# No scroll bar (the theme hides it): the list scrolls by the wheel and by a drag of the mouse or a finger.
	var scroll := ScrollContainer.new()
	scroll.set_script(DRAG_SCROLL)
	var sample := ChestCardTile.new()
	scroll.custom_minimum_size = Vector2(0, list_rows * sample.tile_size.y + (list_rows - 1) * 8.0)
	sample.free()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tiles = GridContainer.new()
	_tiles.columns = list_columns
	_tiles.add_theme_constant_override(&"h_separation", 8)
	_tiles.add_theme_constant_override(&"v_separation", 8)
	scroll.add_child(_tiles)
	cards_box.add_child(scroll)
	cards.add_child(cards_box)
	root.add_child(cards)
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.offset_bottom = -edge_gap
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.add_theme_constant_override(&"separation", 24)
	prev_button = _plain_button("<")
	prev_button.pressed.connect(cycle_mode.bind(-1))
	open_button = _plain_button("")
	open_button.custom_minimum_size = Vector2(240, 0)
	open_button.pressed.connect(open_selected)
	next_button = _plain_button(">")
	next_button.pressed.connect(cycle_mode.bind(1))
	for button in [prev_button, open_button, next_button]:
		bottom.add_child(button)
	root.add_child(bottom)
	var back := _plain_button(tr(&"menu.back"))
	back.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	back.offset_right = -edge_gap
	back.offset_bottom = -edge_gap
	back.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	back.pressed.connect(close)
	root.add_child(back)
	return root


## The line of a chest type on the left: its icon, its name, how many are held, and the arrow of the
## chosen one.
func _build_chest_row(chest_id: StringName) -> Button:
	var chest := ChestData.load_chest(chest_id)
	var row := Button.new()
	row.toggle_mode = true
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, 64)
	row.pressed.connect(select_chest.bind(chest_id))
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 10.0
	line.offset_right = -10.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", 10)
	var picture := _chest_picture(chest)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(picture)
	var name_label := _body_label(tr(chest.name_key), 22)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_color_override(&"font_color", row_text_color)
	line.add_child(name_label)
	var count := _body_label("", 22)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.add_theme_color_override(&"font_color", row_text_color)
	line.add_child(count)
	var arrow := _body_label("◄", 26)
	arrow.add_theme_color_override(&"font_color", frame_color)
	arrow.add_theme_color_override(&"font_outline_color", title_outline)
	arrow.add_theme_constant_override(&"outline_size", 4)
	arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The place of the arrow is kept while it is hidden, so choosing a row does not move its count.
	var arrow_place := Control.new()
	arrow_place.custom_minimum_size = Vector2(30, 0)
	arrow_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_place.add_child(arrow)
	line.add_child(arrow_place)
	row.add_child(line)
	_chest_rows[chest_id] = row
	_count_labels[chest_id] = count
	_arrows[chest_id] = arrow
	return row


## The icon of the chest; a swatch of its colour while it has none.
func _chest_picture(chest: ChestData) -> Control:
	if chest.icon != null:
		var icon := TextureRect.new()
		icon.texture = chest.icon
		icon.custom_minimum_size = Vector2(48, 48)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return icon
	var swatch := PanelContainer.new()
	swatch.custom_minimum_size = Vector2(48, 48)
	var style := StyleBoxFlat.new()
	style.bg_color = chest.color
	style.set_border_width_all(3)
	style.border_color = chest.color.lightened(0.45)
	style.set_corner_radius_all(10)
	swatch.add_theme_stylebox_override(&"panel", style)
	return swatch


func _build_reveal_page() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# The whole screen takes the press, so a tap or a hold anywhere counts.
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_reveal_input)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 30)
	root.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 0)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(page)
	# The cards above, the chest below them.
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.size_flags_stretch_ratio = cards_share
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards_area = middle
	_card_row = GridContainer.new()
	_card_row.columns = PAGE_CARDS
	_card_row.add_theme_constant_override(&"h_separation", 24)
	_card_row.add_theme_constant_override(&"v_separation", 20)
	_card_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_card_row)
	page.add_child(middle)
	var below := Control.new()
	below.size_flags_vertical = Control.SIZE_EXPAND_FILL
	below.size_flags_stretch_ratio = 1.0 - cards_share
	below.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_below_area = below
	page.add_child(below)
	# The hold to skip, in the corner: how to, and a ring that fills while the press is held.
	_skip_hint = Control.new()
	_skip_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.offset_left = -360.0
	_skip_hint.offset_right = -edge_gap
	_skip_hint.offset_top = -edge_gap - 32.0
	_skip_hint.offset_bottom = -edge_gap
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_hint.draw.connect(_draw_skip_hint)
	root.add_child(_skip_hint)
	# On top of everything: the lights that fly to the cards.
	_lights = Control.new()
	_lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_lights)
	return root


func _draw_skip_hint() -> void:
	var text := tr(&"chest.skip")
	var width := BODY_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var ring := Vector2(_skip_hint.size.x - 14.0, _skip_hint.size.y * 0.5)
	var at := Vector2(ring.x - 26.0 - width, ring.y + 6.0)
	_skip_hint.draw_string_outline(BODY_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0.0, 0.0, 0.0, 0.8))
	_skip_hint.draw_string(BODY_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, text_color)
	_skip_hint.draw_arc(ring, 11.0, 0.0, TAU, 40, Color(text_color, 0.35), 3.0, true)
	var held := clampf(_held / hold_time, 0.0, 1.0) if _pressing else 0.0
	if held > 0.0:
		_skip_hint.draw_arc(ring, 11.0, -PI / 2.0, -PI / 2.0 + TAU * held, 40, frame_color, 3.0, true)


func _show_phase(new_phase: StringName) -> void:
	phase = new_phase
	_pressing = false
	_hud.visible = new_phase == &"pick"
	_reveal_page.visible = new_phase == &"reveal"
	if new_phase == &"pick":
		_refresh_pick()
	CapsText.apply(self)


## The cards are done: they go, the screen is light again and the panels come back, with a chest falling
## again.
func _end_reveal() -> void:
	_token += 1
	_recap = false
	_finishing = false
	_cards_area.size_flags_stretch_ratio = cards_share
	_below_area.visible = true
	_clear_cards()
	_clear_lights()
	_shade.color.a = 0.0
	_back_to_pick()



func _back_to_pick() -> void:
	if room != null:
		room.focus_chest(_stage.world_yaw, false)
	_show_phase(&"pick")
	_drop_chest()


## What the panels show now: the odds of the chosen chest, how many of each are held, the
## cards with their shards and what the open button says.
func _refresh_pick() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var chest := ChestData.load_chest(selected)
	for child in _rate_rows.get_children():
		_rate_rows.remove_child(child)
		child.queue_free()
	var total := 0.0
	for weight in chest.tier_weights:
		total += weight
	for tier in range(chest.tier_weights.size() - 1, -1, -1):
		var share := chest.tier_weights[tier] / total * 100.0 if total > 0.0 else 0.0
		var line := HBoxContainer.new()
		var letter := _body_label(UiFormat.tr_fmt(&"chest.tier_label",
				{"tier": String(RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)])}), 24)
		letter.add_theme_color_override(&"font_color", TierRing.color(tier))
		letter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var percent := _body_label("%s%%" % String.num(share, 1).trim_suffix(".0"), 24)
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(letter)
		line.add_child(percent)
		_rate_rows.add_child(line)
	for chest_id in CHEST_IDS:
		_count_labels[chest_id].text = UiFormat.tr_fmt(&"chest.held", {"n": SkillCollection.chest_count(meta, chest_id)})
		_chest_rows[chest_id].button_pressed = chest_id == selected
		_chest_rows[chest_id].modulate = Color.WHITE if chest_id == selected else Color(0.72, 0.72, 0.72, 1.0)
		_arrows[chest_id].visible = chest_id == selected
	_fill_tiles(meta)
	var amount: int = OPEN_MODES[mode_index]
	var held := SkillCollection.chest_count(meta, selected)
	# x10 with seven chests held says x7: it opens what there is.
	if amount == OPEN_ALL:
		open_button.text = tr(&"chest.open_all")
	else:
		open_button.text = UiFormat.tr_fmt(&"chest.open_n", {"n": mini(amount, held) if held > 0 else amount})
	open_button.disabled = _busy or held <= 0
	for button in [prev_button, next_button]:
		button.disabled = _busy
	CapsText.apply(self)


## The cards that can come: the ones the account owns first, then the others, each part from the low tier up.
func _fill_tiles(meta: Dictionary) -> void:
	for child in _tiles.get_children():
		_tiles.remove_child(child)
		child.queue_free()
	var order := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	for owned in [true, false]:
		for tier in RewardConfig.Tier.size():
			for card_id in order:
				if SkillCard.tier_of(card_id) != tier or SkillCollection.is_owned(meta, card_id) != owned:
					continue
				var tile := ChestCardTile.new()
				_tiles.add_child(tile)
				tile.show_card(card_id, meta, _skills.get(SkillCard.skill_of(card_id)))


## A chest of the chosen type falls out of the portal, also when none is held: it shows what the type looks
## like, and the open button stays off.
func _drop_chest() -> void:
	_drop_token += 1
	var token := _drop_token
	_busy = false
	if _closing:
		_chest_shown = false
		_stage.hide_chest()
		_refresh_pick()
		return
	_busy = true
	_refresh_pick()
	_stage.setup(ChestData.load_chest(selected))
	_stage.hide_name()
	_stage.hide_chest()
	_chest_shown = true
	if _portal != null:
		_portal.open()
		await _portal.opened
		if token != _drop_token:
			return
	_stage.drop_in()
	await _stage.landed
	if token != _drop_token:
		return
	if _portal != null:
		_portal.close()
	await _stage.finished
	if token != _drop_token:
		return
	_busy = false
	_refresh_pick()
	if _portal == null:
		_show_name()


## The name of the chosen chest over it, once the portal has shut (without a portal: once it has fallen).
func _show_name() -> void:
	_stage.show_name(tr(ChestData.load_chest(selected).name_key).to_upper(), title_color, title_outline)


## Shows one screen of the reveal. The first screen of a tier: the chest of the tier before shuts, then
## shakes and bursts open in the colour of the tier. Every screen: little lights fly from the chest to
## the places of the cards, the cards show there face down while the screen darkens around them, and
## then they turn face up one after another.
func _show_page(index: int) -> void:
	_page_index = index
	_token += 1
	var token := _token
	var page := _pages[index]
	step = Step.CHEST
	_clear_lights()
	if page["first"] and not _cards.is_empty():
		_set_shade(0.0)
		for card in _cards:
			create_tween().tween_property(card, ^"modulate:a", 0.0, shade_time * 0.6)
		_stage.close_chest()
		await _stage.finished
		if token != _token:
			return
	if not page["first"] and not _cards.is_empty():
		# A further screen of the same tier: the cards before it go out first.
		for card in _cards:
			create_tween().tween_property(card, ^"modulate:a", 0.0, 0.15)
		await get_tree().create_timer(0.15).timeout
		if token != _token:
			return
	_clear_cards()
	for entry: Dictionary in page["cards"]:
		var card := ChestResultCard.new()
		_card_row.add_child(card)
		card.show_result(entry, _skills.get(SkillCard.skill_of(entry["card"])))
		card.face_down()
		card.modulate.a = 0.0
		_cards.append(card)
	if page["first"]:
		_stage.play_tier(int(page["tier"]), bool(page["final"]))
		await _stage.opened
		if token != _token:
			return
	step = Step.FLIPPING
	# Two frames, so the cards of a further screen of the same tier have their final size and place:
	# the first frame lays the new row out, the second settles the height of the wrapped texts.
	await get_tree().process_frame
	await get_tree().process_frame
	if token != _token:
		return
	_set_shade(shade_alpha)
	if not page["first"]:
		_stage.pulse(int(page["tier"]))
	var colour := TierRing.color(int(page["tier"]))
	for i in _cards.size():
		_send_lights(_cards[i], colour, i * light_card_gap)
	var arrive := (_cards.size() - 1) * light_card_gap + light_flight_time + lights_per_card * 0.03
	await get_tree().create_timer(arrive).timeout
	if token != _token:
		return
	for i in _cards.size():
		_cards[i].modulate.a = 1.0
		_cards[i].flip(i * flip_stagger)
	await _cards.back().flipped
	if token != _token:
		return
	step = Step.SHOWN


## Every card that came in screens of eight, the low tiers first: {"tier", "cards"} like ChestOpener.paginate().
func _recap_pages(merged: Array[Dictionary]) -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	var start := 0
	while start < merged.size():
		var cards := merged.slice(start, start + PAGE_CARDS * 2)
		pages.append({"tier": int(cards[0]["tier"]), "cards": cards, "first": false, "final": false})
		start += PAGE_CARDS * 2
	return pages


## One screen of the recap: the cards come in face down and turn up one after another.
func _show_recap_page(index: int) -> void:
	_page_index = index
	_token += 1
	var token := _token
	step = Step.FLIPPING
	_clear_lights()
	_clear_cards()
	for entry: Dictionary in _pages[index]["cards"]:
		var card := ChestResultCard.new()
		_card_row.add_child(card)
		card.show_result(entry, _skills.get(SkillCard.skill_of(entry["card"])))
		card.face_down()
		card.modulate.a = 0.0
		_cards.append(card)
	_set_shade(shade_alpha)
	await get_tree().process_frame
	await get_tree().process_frame
	if token != _token:
		return
	for i in _cards.size():
		var card := _cards[i]
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2.ONE * 0.8
		create_tween().tween_property(card, ^"modulate:a", 1.0, 0.15)
		create_tween().tween_property(card, ^"scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		card.flip(0.2 + i * recap_stagger)
	await _cards.back().flipped
	if token != _token:
		return
	step = Step.SHOWN


## After the last screen: the cards go, the chest shuts and dissolves, and then the panels come back.
func _finish_reveal() -> void:
	_finishing = true
	_token += 1
	var token := _token
	step = Step.CHEST
	_clear_lights()
	_set_shade(0.0)
	for card in _cards:
		create_tween().tween_property(card, ^"modulate:a", 0.0, shade_time * 0.6)
	_stage.vanish()
	await _stage.finished
	if token != _token:
		return
	_end_reveal()


func _clear_cards() -> void:
	for card in _card_row.get_children():
		_card_row.remove_child(card)
		card.queue_free()
	_cards.clear()


func _clear_lights() -> void:
	for light in _lights.get_children():
		_lights.remove_child(light)
		light.queue_free()


## The darkness around the cards: fades to alpha.
func _set_shade(alpha: float) -> void:
	if _shade_tween != null:
		_shade_tween.kill()
	_shade_tween = create_tween()
	_shade_tween.tween_property(_shade, ^"color:a", alpha, shade_time)


## Little lights leave the lid of the chest and curve to the card, which grows out of them when they
## arrive: it fades in and settles from a smaller size.
func _send_lights(card: ChestResultCard, colour: Color, delay: float) -> void:
	var from := _stage.mouth_global() + Vector2(0.0, -20.0)
	var to := card.get_global_rect().get_center()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for k in lights_per_card:
		var dot := ColorRect.new()
		dot.color = colour.lightened(0.45)
		dot.size = Vector2.ONE * light_size
		dot.pivot_offset = dot.size * 0.5
		dot.rotation = PI * 0.25
		dot.material = additive
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lights.add_child(dot)
		dot.position = from - _lights.global_position - dot.size * 0.5
		var bend := from.lerp(to, 0.5) + Vector2(randf_range(-160.0, 160.0), randf_range(-200.0, -60.0))
		var tween := create_tween()
		tween.tween_interval(delay + k * 0.03)
		tween.tween_method(_move_light.bind(dot, from, bend, card), 0.0, 1.0, light_flight_time) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(dot.queue_free)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2.ONE * 0.6
	var pop := create_tween()
	pop.tween_interval(delay + light_flight_time + lights_per_card * 0.03 * 0.6)
	pop.tween_property(card, ^"modulate:a", 1.0, 0.12)
	pop.parallel().tween_property(card, ^"scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One step of a light along its curve (t from 0 to 1): from and bend in screen pixels, and the card it
## flies to, whose middle is read at every step so the light ends on the card wherever it settled.
func _move_light(t: float, dot, from: Vector2, bend: Vector2, card) -> void:
	if not is_instance_valid(dot) or not is_instance_valid(card):
		return
	var to: Vector2 = card.get_global_rect().get_center()
	var along := from.lerp(bend, t).lerp(bend.lerp(to, t), t)
	dot.position = along - _lights.global_position - dot.size * 0.5
	dot.modulate.a = 1.0 - maxf(t - 0.8, 0.0) * 5.0
