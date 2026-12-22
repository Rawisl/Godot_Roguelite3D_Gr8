class_name ChestScreen
extends Control
## The chest screen of the main menu, over the tavern room: the camera looks at a spot of the floor where
## a portal opens and a chest of the chosen type falls out of it. Over the chest: a tab for each type with
## how many are held; under it: a button each to open one, ten or all of them. Left: the odds of the tiers.
## Right: the cards that can come, grey while not owned, with the bar of their shards. Without a room (the
## tests, the lab) the chest stands in a viewport of its own.
## The result is saved before the first card turns. The cards that came are gathered (the same card once),
## low tiers first, ten on a screen. The chest shakes and bursts open once, in the light of the best tier
## that came, little lights fly to the cards and they turn face up one after another. A tap never waits: it
## ends the move of the chest, then the turning, then goes to the next screen; Skip shows every screen face
## up. Under the last screen are the buttons to open more at once or to go back; the chest stays on the
## floor for that, shut again.

signal closed

const CARD_SCENE := preload("res://ui/screens/chest_result_card.tscn")
## Cards on one screen of the reveal, and in a row of it.
const PAGE_CARDS := 10
const ROW_CARDS := 5
const CHEST_IDS: Array[StringName] = [&"ash", &"dusk"]
## An amount for open_chests(): every chest of the type that is held.
const OPEN_ALL := 0

## Seconds between two cards starting to turn, and the longest all of them may take to start.
@export var flip_stagger := 0.16
@export var flip_spread := 0.9
## How fast the chest opens the first time, and when more are opened from the cards (ChestStage.play_speed).
@export var open_speed := 1.5
@export var again_speed := 2.6
## The darkness added around the cards while they show, and the seconds it takes to come and go.
@export var shade_alpha := 0.6
@export var shade_time := 0.25
## The lights that fly from the chest to each card: how many, the seconds they take, the gap between two
## cards, and their size in pixels.
@export var lights_per_card := 6
@export var light_flight_time := 0.4
@export var light_card_gap := 0.03
@export var light_size := 9.0
## The room of the cards: under the line on top, down to this share of the height for one row (the chest
## shows below) and to the buttons for two, and the most the cards grow to fill it.
@export var cards_top := 126.0
@export var one_row_share := 0.62
@export var cards_bottom := 160.0
@export var cards_zoom := 1.35
@export var card_gap := 24
## The portal's height above the floor.
@export var portal_height := 1.9

## &"pick" or &"reveal".
var phase: StringName = &"pick"
## What the screen of the reveal is doing: the chest playing, the cards turning, or all face up.
enum Step { CHEST, FLIPPING, SHOWN }
var step := Step.SHOWN
## The chest of the room this screen stands in; null makes the chest stand in a viewport of its own.
var room: MenuRoom
## The chest type that is chosen.
var selected: StringName = &"ash"

var _rng := RandomNumberGenerator.new()
var _skills: Dictionary[StringName, SkillData] = {}
var _results: Array[Dictionary] = []
var _pages: Array[Dictionary] = []
var _page_index := 0
var _cards: Array[ChestResultCard] = []
## The amount the last opening asked for (OPEN_ALL: all), for the button that opens as many again.
var _amount := 1
## Skip was pressed (or motion is reduced): the screens come face up at once.
var _at_once := false
## Changes at every screen and at a skip, so a move waiting on a timer sees it is out of date.
var _token := 0
## Changes when a chest is dropped, dismissed or opened, so a drop that is cut short does not go on.
var _drop_token := 0
var _closing := false
## True while a chest falls or goes. It can be opened all the same.
var _busy := false
var _chest_shown := false
var _portal: ChestPortal
## Where the chest stands beside the middle of the screen, in shares of the screen's height.
var _chest_side := 0.0
var _shade_tween: Tween

@onready var open_one: Button = %OpenOne
@onready var open_ten: Button = %OpenTen
@onready var open_all: Button = %OpenAll
@onready var _tabs: Dictionary[StringName, Button] = {&"ash": %Ash, &"dusk": %Dusk}
@onready var _hud: Control = %Hud
@onready var _middle: Control = %Middle
@onready var _odds: Control = %Odds
@onready var _owned: Label = %Owned
@onready var _tiles: GridContainer = %Tiles
@onready var _empty: Label = %Empty
@onready var _shade: ColorRect = %Shade
@onready var _stage: ChestStage = %Stage
@onready var _reveal: Control = %Reveal
@onready var _sum: Label = %Sum
@onready var _cards_area: CenterContainer = %Cards
@onready var _rows: VBoxContainer = %Row
@onready var _bottom: Control = %Bottom
@onready var _again: Button = %Again
@onready var _next: Label = %Next
@onready var _skip: Button = %Skip
@onready var _lights: Control = %Lights


func _ready() -> void:
	_rng.randomize()
	for data in SkillRunner.SKILLS:
		_skills[data.id] = data
	var meta := SaveManager.get_section(SaveManager.META)
	selected = CHEST_IDS[0]
	for chest_id in CHEST_IDS:
		if SkillCollection.chest_count(meta, chest_id) > 0:
			selected = chest_id
			break
	for chest_id in CHEST_IDS:
		var chest := ChestData.load_chest(chest_id)
		(_tabs[chest_id].get_node(^"Line/Icon") as TextureRect).texture = chest.icon
		(_tabs[chest_id].get_node(^"Line/Text/Name") as Label).text = tr(chest.name_key)
		_tabs[chest_id].pressed.connect(select_chest.bind(chest_id))
	open_one.pressed.connect(func() -> void: open_chests(selected, 1))
	open_ten.pressed.connect(func() -> void: open_chests(selected, 10))
	open_all.pressed.connect(func() -> void: open_chests(selected, OPEN_ALL))
	(%Back as Button).pressed.connect(close)
	_again.pressed.connect(func() -> void: open_chests(selected, _amount))
	(%Done as Button).pressed.connect(finish)
	_skip.pressed.connect(skip)
	_reveal.gui_input.connect(_on_reveal_input)
	if room != null:
		_stage.attach(room.chest_anchor(), room.view_camera())
		_portal = ChestPortal.new()
		room.chest_anchor().add_child(_portal)
		_portal.position = Vector3(0.0, portal_height, 0.0)
		_stage.beat.connect(room.shake)
		var view := get_viewport_rect().size
		_chest_side = (room.view_camera().unproject_position(room.chest_anchor().global_position).x - view.x * 0.5) / view.y
	else:
		_stage.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_stage.offset_left = -_stage.stage_size.x * 0.5
		_stage.offset_right = _stage.stage_size.x * 0.5
		_stage.offset_top = -_stage.stage_size.y - 30.0
		_stage.offset_bottom = -30.0
	_stage.hide_chest()
	resized.connect(_place)
	_place()
	_show_phase(&"pick")
	_drop_chest.call_deferred()


## The tabs and the open buttons stand over and under the chest, which is not in the middle of the room's view.
func _place() -> void:
	_middle.offset_left = _chest_side * size.y
	_middle.offset_right = _middle.offset_left
	_fit_cards()


## Opens count chests of the type (OPEN_ALL: every one that is held). The save is written before any card
## shows, so closing the game in the middle of the cards loses nothing. Fewer chests held than asked for:
## it opens those; none held: it does nothing.
func open_chests(chest_id: StringName, count: int) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var held := SkillCollection.chest_count(meta, chest_id)
	_amount = count
	count = held if count == OPEN_ALL else mini(count, held)
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	var cards := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	var chest := ChestData.load_chest(chest_id)
	var results := ChestOpener.open(meta, profile, chest, count, _rng, cards)
	if results.is_empty():
		return
	_results = results
	SaveManager.save_now()
	if int(ChestOpener.summarize(_results)["prestige"]) > 0:
		EventBus.prestige_balance_changed.emit(int(profile["prestige_balance"]))
	_pages = ChestOpener.paginate(ChestOpener.merge(_results), PAGE_CARDS)
	# A chest that is still falling stops where it is, on the floor.
	_drop_token += 1
	_busy = false
	_at_once = GameState.get_setting(&"reduced_motion", false) == true
	if _portal != null:
		_portal.shut_now()
	var more := phase == &"reveal"
	_stage.setup(chest)
	_stage.play_speed = again_speed if more else open_speed
	_stage.show_chest()
	_chest_shown = true
	if room != null and not more:
		room.focus_chest(_stage.world_yaw, true)
	_clear_cards()
	_clear_lights()
	_set_shade(0.0)
	_show_phase(&"reveal")
	_play_opening()


## Chooses the chest type: the chest on the floor goes and the chosen one falls out of the portal.
func select_chest(chest_id: StringName) -> void:
	if chest_id == selected or phase != &"pick" or _closing:
		_refresh_pick()
		return
	_drop_token += 1
	var token := _drop_token
	selected = chest_id
	if _portal != null:
		_portal.shut_now()
	_refresh_pick()
	if _chest_shown:
		_busy = true
		_chest_shown = false
		_stage.dismiss()
		await _stage.finished
		if token != _drop_token:
			return
	_drop_chest()


## Shows the cards of this screen face up at once, and those of the screens after it as they come.
func skip() -> void:
	if phase != &"reveal" or step == Step.SHOWN:
		return
	_at_once = true
	_token += 1
	_stage.skip()
	_show_page(_page_index)


## One tap on the reveal, never waiting: the chest bursts open now, the cards that are turning are all face
## up, or the next screen comes. On the last screen the buttons say what is next.
func tap() -> void:
	if phase != &"reveal":
		return
	match step:
		Step.CHEST:
			_stage.skip()
		Step.FLIPPING:
			_token += 1
			_clear_lights()
			for card in _cards:
				card.modulate.a = 1.0
				card.reveal_now()
			_end_page()
		Step.SHOWN:
			if _page_index < _pages.size() - 1:
				_show_page(_page_index + 1)


## Esc: one step back out of the screen.
func go_back() -> void:
	if phase != &"reveal":
		close()
	elif step == Step.SHOWN:
		finish()
	else:
		skip()


## Back to the panels at once. The chest shuts and stays when more of its type are held, and dissolves
## when it was the last.
func finish() -> void:
	if phase != &"reveal":
		return
	_token += 1
	_clear_cards()
	_clear_lights()
	_set_shade(0.0)
	if room != null:
		room.focus_chest(_stage.world_yaw, false)
	_show_phase(&"pick")
	_stage.skip()
	if SkillCollection.chest_count(SaveManager.get_section(SaveManager.META), selected) > 0:
		_stage.close_chest()
	else:
		_chest_shown = false
		_stage.vanish()


## Leaves the screen: the chest goes first, then closed comes and the screen frees itself.
func close() -> void:
	if _closing:
		return
	_closing = true
	_drop_token += 1
	_hud.hide()
	if _portal != null:
		_portal.shut_now()
	if _chest_shown:
		_stage.dismiss()
		await _stage.finished
	if _portal != null:
		_portal.queue_free()
	closed.emit()
	queue_free()


func _on_reveal_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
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


func _show_phase(new_phase: StringName) -> void:
	phase = new_phase
	_hud.visible = new_phase == &"pick"
	_reveal.visible = new_phase == &"reveal"
	if new_phase == &"pick":
		_refresh_pick()
		# A gamepad or the keyboard starts here; no frame shows for a mouse or a finger.
		for button in [open_one, %Back]:
			if not (button as Button).disabled:
				(button as Button).grab_focus(true)
				break


## What the panels show now: how many chests of each type are held, the odds of the chosen one, the cards
## with their shards and which of the open buttons can be pressed.
func _refresh_pick() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	for chest_id in CHEST_IDS:
		var tab := _tabs[chest_id]
		var left := SkillCollection.chest_count(meta, chest_id)
		tab.set_pressed_no_signal(chest_id == selected)
		(tab.get_node(^"Line/Text/Left") as Label).text = UiFormat.tr_fmt(&"chest.left", {"n": left}) if left > 0 \
				else tr(&"chest.none")
	var weights := ChestData.load_chest(selected).tier_weights
	var total := 0.0
	for weight in weights:
		total += weight
	for chip in _odds.get_children():
		var tier := RewardConfig.Tier.keys().find(String(chip.name))
		var share := weights[tier] / total * 100.0 if tier < weights.size() and total > 0.0 else 0.0
		(chip.get_node(^"Badge") as TierBadge).show_tier(tier, ChestResultCard.TEXT_FONT)
		var label := chip.get_node(^"Name") as Label
		label.text = UiFormat.tr_fmt(&"chest.tier_label", {"tier": String(chip.name)})
		label.add_theme_color_override(&"font_color", TierRing.color(tier))
		(chip.get_node(^"Share") as Label).text = "%s%%" % String.num(share, 1).trim_suffix(".0")
	_fill_tiles(meta)
	var held := SkillCollection.chest_count(meta, selected)
	# Every button but the two tabs takes the metal of the chosen chest.
	var metal := ChestData.load_chest(selected).button_metal
	for button: Button in [open_one, open_ten, open_all, _again]:
		button.theme_type_variation = &"ChestOpen" + metal
	for button: Button in [%Back, %Done, _skip]:
		button.theme_type_variation = &"ChestPlain" + metal
	open_one.text = UiFormat.tr_fmt(&"chest.open_n", {"n": 1})
	open_ten.text = UiFormat.tr_fmt(&"chest.open_n", {"n": 10})
	open_all.text = UiFormat.tr_fmt(&"chest.open_all", {"n": held})
	open_one.disabled = held < 1
	open_ten.disabled = held < 10
	open_all.disabled = held < 2
	_empty.visible = held < 1


## The cards that can come: the ones the account owns first, then the others, each part from the low tier up.
func _fill_tiles(meta: Dictionary) -> void:
	for child in _tiles.get_children():
		_tiles.remove_child(child)
		child.queue_free()
	var order := SkillCard.all_cards(SkillRunner.SKILLS, SkillRunner.REWARD_CONFIG)
	var have := 0
	for owned in [true, false]:
		for tier in RewardConfig.Tier.size():
			for card_id in order:
				if SkillCard.tier_of(card_id) != tier or SkillCollection.is_owned(meta, card_id) != owned:
					continue
				var tile := ChestCardTile.new()
				_tiles.add_child(tile)
				tile.show_card(card_id, meta, _skills.get(SkillCard.skill_of(card_id)))
				have += int(owned)
	_owned.text = UiFormat.tr_fmt(&"chest.owned", {"n": have, "max": order.size()})


## A chest of the chosen type falls out of the portal, when one is held; otherwise the floor stays empty.
func _drop_chest() -> void:
	_drop_token += 1
	var token := _drop_token
	var meta := SaveManager.get_section(SaveManager.META)
	_busy = false
	if SkillCollection.chest_count(meta, selected) <= 0 or _closing:
		_chest_shown = false
		_stage.hide_chest()
		return
	_busy = true
	_stage.setup(ChestData.load_chest(selected))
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
	if token == _drop_token:
		_busy = false


## The chest shakes and bursts open in the light of the best tier that came, then the first screen shows.
func _play_opening() -> void:
	_token += 1
	var token := _token
	_page_index = 0
	step = Step.CHEST
	_refresh_reveal()
	if _at_once:
		_stage.play_tier(int(_pages.back()["tier"]), true)
		_stage.skip()
	else:
		_stage.play_tier(int(_pages.back()["tier"]), true)
		await _stage.opened
		if token != _token:
			return
	_show_page(0)


## One screen of cards: on the first, lights fly from the chest and the cards grow out of them face down;
## then they turn face up one after another, the best last, with a flash of the chest for a high tier.
func _show_page(index: int) -> void:
	_token += 1
	var token := _token
	var first := _cards.is_empty()
	_page_index = index
	step = Step.FLIPPING
	_clear_lights()
	_clear_cards()
	_fill_page(_pages[index]["cards"])
	_set_shade(shade_alpha)
	_refresh_reveal()
	if _at_once:
		_end_page()
		return
	for card in _cards:
		card.face_down()
		card.modulate.a = 0.0
	# Two frames, so the cards have their final size and place: the first lays the rows out, the second
	# settles the height of the wrapped texts.
	await get_tree().process_frame
	await get_tree().process_frame
	if token != _token:
		return
	var wait := 0.0
	for i in _cards.size():
		if first:
			_send_lights(_cards[i], TierRing.color(_cards[i].tier), i * light_card_gap)
			wait = i * light_card_gap + light_flight_time + 0.15
		else:
			create_tween().tween_property(_cards[i], ^"modulate:a", 1.0, 0.12)
			wait = 0.15
	var stagger := minf(flip_stagger, flip_spread / _cards.size())
	for i in _cards.size():
		_cards[i].flip(wait + i * stagger)
		if _cards[i].tier >= RewardConfig.Tier.A:
			_cards[i].flipped.connect(_stage.pulse.bind(_cards[i].tier), CONNECT_ONE_SHOT)
	await _cards.back().flipped
	if token == _token:
		_end_page()


## The cards of a screen in rows of ROW_CARDS, each row in the middle.
func _fill_page(entries: Array) -> void:
	var row: HBoxContainer = null
	for i in entries.size():
		if i % ROW_CARDS == 0:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_theme_constant_override(&"separation", card_gap)
			_rows.add_child(row)
		var card := CARD_SCENE.instantiate() as ChestResultCard
		row.add_child(card)
		card.show_result(entries[i], _skills.get(SkillCard.skill_of(entries[i]["card"])))
		_cards.append(card)
	_fit_cards()


## The cards grow to fill the room they have: one row leaves the chest in sight under it.
func _fit_cards() -> void:
	var rows := ceili(float(_cards.size()) / ROW_CARDS)
	var bottom := size.y * one_row_share if rows <= 1 else size.y - cards_bottom
	_cards_area.offset_top = cards_top
	_cards_area.offset_bottom = bottom - size.y
	if rows == 0:
		return
	var card := _cards[0].custom_minimum_size
	var columns := mini(_cards.size(), ROW_CARDS)
	var need := Vector2(columns * card.x + (columns - 1) * card_gap, rows * card.y + (rows - 1) * _rows.get_theme_constant(&"separation"))
	var room_size := Vector2(size.x - 160.0, bottom - cards_top)
	_cards_area.pivot_offset = Vector2(size.x, bottom - cards_top) * 0.5
	_cards_area.scale = Vector2.ONE * minf(cards_zoom, minf(room_size.x / need.x, room_size.y / need.y))


## Every card of the screen is face up.
func _end_page() -> void:
	step = Step.SHOWN
	_refresh_reveal()


## The line over the cards and what can be pressed now: Skip while something moves, a word to go on
## between screens, and the buttons after the last.
func _refresh_reveal() -> void:
	var shown := step == Step.SHOWN
	var last := _page_index >= _pages.size() - 1
	var held := SkillCollection.chest_count(SaveManager.get_section(SaveManager.META), selected)
	_skip.visible = not shown
	_next.visible = shown and not last
	_next.text = UiFormat.tr_fmt(&"chest.next", {"page": _page_index + 1, "pages": _pages.size()})
	_bottom.visible = shown and last
	_again.visible = held > 0 and _amount != OPEN_ALL
	_again.text = UiFormat.tr_fmt(&"chest.again", {"n": mini(_amount, held)})
	# Only with every card of the screen up: it would tell what came before they turn.
	_sum.visible = shown
	var sums := ChestOpener.summarize(_results)
	var parts: Array[String] = [UiFormat.tr_fmt(&"chest.sum", {"n": _results.size()})]
	if not (sums["new_cards"] as Array).is_empty():
		parts.append(UiFormat.tr_fmt(&"chest.sum_new", {"n": (sums["new_cards"] as Array).size()}))
	var shards := 0
	for amount: int in (sums["shards"] as Dictionary).values():
		shards += amount
	if shards > 0:
		parts.append(UiFormat.tr_fmt(&"chest.shards", {"n": shards}))
	if int(sums["prestige"]) > 0:
		parts.append(UiFormat.tr_fmt(&"chest.prestige", {"n": sums["prestige"]}))
	_sum.text = "  ·  ".join(parts)
	if _bottom.visible:
		(_again if _again.visible else %Done as Button).grab_focus(true)


func _clear_cards() -> void:
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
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
