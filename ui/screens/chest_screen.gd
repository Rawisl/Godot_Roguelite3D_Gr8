class_name ChestScreen
extends Control
## The chest screen of the main menu: the chests the account holds, opened one, ten or all at a time.
## The result is saved before the first card turns. The cards that came are gathered (the same card once,
## with how many times), and shown a tier at a time, low to high, four on a screen. The reveal has no
## panel: a big chest in front shakes with the light of the tier and bursts open, little lights fly from
## it to the cards, the screen around darkens and the cards turn face up one by one; when the tier is
## done the chest shuts and opens again for the next one. A tap goes on (the first tap ends a move that
## is still running), a held press goes straight to the summary. Built in code on the wood theme.

signal closed

const WOOD_THEME := preload("res://ui/screens/wood_theme_vi.tres")
## Cards on one screen of the reveal.
const PAGE_CARDS := 4
const CHEST_IDS: Array[StringName] = [&"ash", &"dusk"]
## Amounts the open buttons take; OPEN_ALL opens every chest of the type that is held.
const OPEN_COUNTS: Array[int] = [1, 10]
const OPEN_ALL := 0
const BODY_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")

@export var dim_color := Color(0.0, 0.0, 0.0, 0.8)
@export var panel_size := Vector2(1320, 760)
## Seconds between two cards of a screen starting to turn.
@export var flip_stagger := 0.3
## Seconds a press must be held to skip to the summary.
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
## Colour of the text on the panel, which is dark, and of the panel and its frame.
@export var text_color := Color(0.98, 0.93, 0.8, 1.0)
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.94)
@export var frame_color := Color(0.7882, 0.6039, 0.2392, 1.0)
@export var panel_margin := 40.0

## &"pick", &"reveal" or &"summary".
var phase: StringName = &"pick"
## What the screen of the reveal is doing: the chest playing, the cards turning, or all face up.
enum Step { CHEST, FLIPPING, SHOWN }
var step := Step.SHOWN

var _rng := RandomNumberGenerator.new()
var _skills: Dictionary[StringName, SkillData] = {}
var _results: Array[Dictionary] = []
var _pages: Array[Dictionary] = []
var _page_index := 0
var _cards: Array[ChestResultCard] = []
## Changes at every screen and at a skip, so a move waiting on a timer sees it is out of date.
var _token := 0
var _pressing := false
var _held := 0.0
var _hold_fired := false
var _open_buttons: Dictionary = {}
var _count_labels: Dictionary[StringName, Label] = {}
var _pick_page: VBoxContainer
var _reveal_page: Control
var _summary_page: VBoxContainer
var _stage: ChestStage
var _card_row: HBoxContainer
var _panel: PanelContainer
var _shade: ColorRect
var _lights: Control
var _shade_tween: Tween
var _summary_list: VBoxContainer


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
	_panel = panel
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
	_summary_page = _build_summary_page()
	for page in [_pick_page, _summary_page]:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stack.add_child(page)
	# The reveal is not on the panel: it fills the screen over the dimmed menu.
	_reveal_page = _build_reveal_page()
	add_child(_reveal_page)
	_show_phase(&"pick")


## The button that opens count chests of the type, for the layout and for tests.
func button_for(chest_id: StringName, count: int) -> Button:
	return _open_buttons.get("%s:%d" % [chest_id, count])


## Opens count chests of the type (OPEN_ALL: every one that is held). The save is written before any card
## shows, so closing the game in the middle of the cards loses nothing. Does nothing when fewer chests
## are held.
func open_chests(chest_id: StringName, count: int) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	if count == OPEN_ALL:
		count = SkillCollection.chest_count(meta, chest_id)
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
	_stage.setup(chest)
	_clear_cards()
	_clear_lights()
	_shade.color.a = 0.0
	_show_phase(&"reveal")
	_show_page(0)


## Skips the cards that are left and shows the summary.
func skip() -> void:
	if phase == &"reveal":
		_token += 1
		_stage.skip()
		_clear_lights()
		_shade.color.a = 0.0
		_show_summary()


## One tap on the reveal: ends the move that is running, or goes on to the next screen, and to the
## summary after the last.
func tap() -> void:
	if phase != &"reveal":
		return
	match step:
		Step.CHEST:
			_stage.skip()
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
			if _page_index >= _pages.size() - 1:
				_finish_reveal()
			else:
				_show_page(_page_index + 1)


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


func _process(delta: float) -> void:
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
	if ScreenManager.has_dialog():
		return
	if phase == &"reveal" and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		tap()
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


## A label for the lines of the chest rows: mixed case, in the body font.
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


func _build_pick_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 18)
	page.add_child(_title(&"menu.chests"))
	for chest_id in CHEST_IDS:
		page.add_child(_build_chest_row(chest_id))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(spacer)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override(&"separation", 24)
	var back := Button.new()
	back.text = tr(&"menu.back")
	back.pressed.connect(close)
	foot.add_child(back)
	page.add_child(foot)
	return page


func _build_chest_row(chest_id: StringName) -> Control:
	var chest := ChestData.load_chest(chest_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	row.add_child(_chest_picture(chest))
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := _body_label(tr(chest.name_key), 30)
	names.add_child(name_label)
	var count := _body_label("", 22)
	names.add_child(count)
	_count_labels[chest_id] = count
	row.add_child(names)
	var amounts: Array[int] = OPEN_COUNTS.duplicate()
	amounts.append(OPEN_ALL)
	for amount in amounts:
		var button := Button.new()
		button.text = tr(&"chest.open_all" if amount == OPEN_ALL else StringName("chest.open_x%d" % amount))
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


func _build_reveal_page() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# The whole screen takes the press, so a tap or a hold anywhere counts.
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_reveal_input)
	_shade = ColorRect.new()
	_shade.color = Color(0.0, 0.0, 0.0, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_shade)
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
	# The cards above, the chest in front of them at the bottom.
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_row = HBoxContainer.new()
	_card_row.add_theme_constant_override(&"separation", 24)
	_card_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The cards are drawn over the light of the chest, which fans up behind them.
	_card_row.z_index = 1
	middle.add_child(_card_row)
	page.add_child(middle)
	_stage = ChestStage.new()
	_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(_stage)
	var hint := _body_label(tr(&"chest.hint"), 18)
	hint.add_theme_color_override(&"font_color", Color(text_color, 0.6))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(hint)
	# On top of everything: the lights that fly to the cards.
	_lights = Control.new()
	_lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_lights)
	return root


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
	_pressing = false
	_panel.visible = new_phase != &"reveal"
	_pick_page.visible = new_phase == &"pick"
	_reveal_page.visible = new_phase == &"reveal"
	_summary_page.visible = new_phase == &"summary"
	if new_phase == &"pick":
		_refresh_pick()
	CapsText.apply(self)


func _refresh_pick() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var first: Button = null
	for chest_id in CHEST_IDS:
		var held := SkillCollection.chest_count(meta, chest_id)
		_count_labels[chest_id].text = UiFormat.tr_fmt(&"chest.count", {"n": held})
		var amounts: Array[int] = OPEN_COUNTS.duplicate()
		amounts.append(OPEN_ALL)
		for amount in amounts:
			var button := button_for(chest_id, amount)
			button.disabled = held < maxi(amount, 1)
			if first == null and not button.disabled:
				first = button
	if first != null:
		first.grab_focus.call_deferred()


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


## After the last screen: the cards go, the chest shuts and dissolves, and then the summary shows.
func _finish_reveal() -> void:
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
	_show_summary()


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
	var from := _stage.get_global_rect().get_center() + Vector2(0.0, -_stage.size.y * 0.1)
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
