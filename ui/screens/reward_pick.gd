class_name RewardTray
extends "res://ui/screens/reward_drawer.gd"
## The reward cards of the continuous run in the bottom drawer: three upright cards (two active, one
## passive) always wait in it. The tab opens and closes the drawer; a click outside it closes it. The
## wallet shows the gold, the reroll button pays the reroll price shown under it and spins. Each card
## shows its rarity on its icon and its price, and greys out while the gold cannot pay it. A click
## takes the card: an active card flies into its skill slot, a passive or stat card into the avatar,
## and the new set takes its place. A card whose slot group is full shows the held skills of that group
## above the drawer: a click on one swaps it out, a click anywhere else cancels; a slot whose skill
## still has its effect on the field is locked. The run never pauses for the drawer; while it is paused
## the cards are read-only. The drawer opens by itself when the first set of a run comes in. A red mark
## next to the tab arrow beats while the gold covers every card, and the tab glows while it covers at
## least one. A card the gold has just come to cover also rises small beside the tab of the shut drawer
## and can be bought there. Talks to RewardService through EventBus only; the swap icons read the skill runner to
## lock a slot.

const CARD_SCENE := preload("res://ui/screens/reward_card.tscn")
const ACTIVE := &"ACTIVE"
const CARDS := 3
const CARD_SIZE := Vector2(340, 440)
## Rarity letters by RewardConfig.Tier.

## Same pool as RewardService, to find the icons of the held skills for the swap choice.
@export var pool: RewardPool
## The HUD's active skill row (its children are the slots, in order) and the avatar the passive
## and stat cards fly into. Set on the HUD instance; without them the card just fades out.
@export var active_slots: Control
@export var avatar: Control
@export var fly_time := 0.38
@export var flash_time := 0.35
## Seconds of the reroll button's spin.
@export var spin_time := 0.48
@export_group("Swap choice")
## Size of a held skill's icon, the gap between two and the height over the top of the drawer.
@export var swap_icon_size := Vector2(96, 96)
@export var swap_icon_gap := 24.0
@export var swap_lift := 70.0
## The icon is darkened so the skill name written over it reads, also for a skill without its own icon.
@export var swap_icon_tint := Color(0.55, 0.55, 0.55)
@export var swap_back_color := Color(0.12, 0.08, 0.06, 0.9)
@export var swap_border_color := Color(0.79, 0.58, 0.31)
@export var swap_hover_border_color := Color(1.0, 0.87, 0.57)
@export var swap_name_size := 18
@export var swap_name_color := Color.WHITE
@export var swap_name_outline_color := Color.BLACK
## Strength of a locked swap choice.
@export var locked_tint := Color(1, 1, 1, 0.35)
## Canvas layer of the swap choice: above the HUD, so no other HUD part takes its clicks.
@export var swap_canvas_layer := 20
@export_group("Quick buy")
## While the drawer is shut, a card the gold has just come to cover rises small beside its tab, shines
## once and stays a while: a press buys it there. Seconds to rise and sink, of the shine, that it stays,
## that it waits once the mouse leaves it, and before it takes a press. Reduced motion keeps it still.
@export var rise_time := 0.18
@export var rise_shine_time := 0.35
@export var rise_stay := 6.0
@export var rise_linger := 0.8
@export var rise_guard := 0.35
## Size of a risen card, its largest zoom on a phone, the gap between two and the room to the edge of the
## screen, in screen pixels.
@export var rise_size := Vector2(168, 180)
@export var rise_zoom_phone := 1.15
@export var rise_gap := 10.0
@export var rise_margin := 8.0
@export var show_shine := Color(1.7, 1.55, 1.2)
@export var show_shine_band := Color(1, 0.96, 0.82, 0.6)
## Parts of the HUD's bottom row the risen cards keep clear of; set on the HUD instance.
@export var rise_clear_of: Array[Control] = []

var _holders: Array[Control] = []
var _cards: Array[RewardCard] = []
var _offer: Array = []
## Tier of each held skill, for the ring of the swap icons.
var _held_tiers: Dictionary = {}
## A set that came while a picked card was still flying; shown once it lands.
var _queued: Array = []
var _queued_waiting := false
var _gold := 0
var _reroll_price := 0
var _active_ids: Array = []
var _passive_ids: Array = []
## The set is in the drawer (from the first offer of the run).
var _showing := false
## The drawer already opened by itself this run.
var _auto_opened := false
## A card was clicked and its pick has not landed yet.
var _picking := -1
## The picked card has started to fly (the service took the pick).
var _flying := false
var _paused := false
var _tweens: Dictionary = {}
var _swap_canvas: CanvasLayer
var _swap_layer: Control
var _swap_row: HBoxContainer
## Index of the card waiting for the slot the player swaps out, -1 when none.
var _swap_index := -1
## Whether the gold covered each card the last time it changed, to see a card become affordable.
var _could_pay: Array[bool] = [false, false, false]
## Cards risen beside the tab of the shut drawer now, by index: a holder with the card in it.
var _risen: Dictionary = {}


func _ready() -> void:
	super()
	tray.hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in CARDS:
		_build_holder(i)
	_build_swap_layer()
	roll.pressed.connect(_on_reroll_pressed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.run_started.connect(_reset)
	EventBus.run_ended.connect(_reset.unbind(2))
	EventBus.reward_offered.connect(_on_reward_offered)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.reward_reroll_price_changed.connect(_on_reroll_price_changed)
	EventBus.reward_odds_changed.connect(show_odds)
	EventBus.skill_tiers_changed.connect(func(tiers: Dictionary) -> void: _held_tiers = tiers)
	EventBus.skill_slots_changed.connect(_on_slots_changed)
	# While the commander is down only the revive buff is picked; the cards wait.
	EventBus.commander_died.connect(hide)
	EventBus.commander_revived.connect(show)
	EventBus.run_started.connect(show)
	_read_gold()
	_update_wallet()
	_refresh_enabled()
	EventBus.reward_offer_requested.emit.call_deferred()


func _process(_delta: float) -> void:
	beat_alert()
	var paused := TimeManager.is_paused or get_tree().paused
	if paused != _paused:
		_paused = paused
		_refresh_enabled()
	if not paused:
		_watch_risen()


## Each time the drawer has finished opening, the NEW tags of the shown cards pop.
func _on_opened() -> void:
	for i in mini(CARDS, _holders.size()):
		if _holders[i].visible:
			_cards[i].pop_new()


## True while the set is in the drawer, open or closed.
func is_showing() -> bool:
	return _showing


## The cards on screen now, for tests.
func get_cards() -> Array[RewardCard]:
	return _cards


func _build_holder(i: int) -> void:
	var holder := Control.new()
	holder.name = "Card%d" % i
	holder.size = CARD_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.hide()
	tray.add_child(holder)
	var card := CARD_SCENE.instantiate() as RewardCard
	card.focus_mode = Control.FOCUS_NONE
	holder.add_child(card)
	card.custom_minimum_size = Vector2.ZERO
	card.size = CARD_SIZE
	card.chosen.connect(_on_chosen.bind(i))
	_holders.append(holder)
	_cards.append(card)


## A full screen catcher under the swap icons, on its own canvas layer above the HUD: a click on it
## cancels the swap.
func _build_swap_layer() -> void:
	_swap_canvas = CanvasLayer.new()
	_swap_canvas.name = "SwapChoice"
	_swap_canvas.layer = swap_canvas_layer
	add_child(_swap_canvas)
	_swap_layer = Control.new()
	_swap_layer.name = "Catcher"
	_swap_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_swap_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_swap_layer.visible = false
	_swap_layer.gui_input.connect(_on_swap_layer_input)
	_swap_canvas.add_child(_swap_layer)
	_swap_row = HBoxContainer.new()
	_swap_row.add_theme_constant_override(&"separation", int(swap_icon_gap))
	_swap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swap_layer.add_child(_swap_row)


## A click outside the open drawer closes it; while the swap choice is up its own catcher decides.
func _input(event: InputEvent) -> void:
	if TimeManager.is_paused or not opened or not tray.is_visible_in_tree() or _picking >= 0 or _swap_index >= 0:
		return
	var press := event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
		return
	if tray.get_global_rect().has_point(press.position) or tab.get_global_rect().has_point(press.position):
		return
	# On a phone the stick and the buttons stay usable under the open drawer: walking does not shut it.
	var controls := get_tree().get_first_node_in_group(&"phone_controls")
	if controls != null and controls.call(&"takes_press", press.position):
		return
	_toggle(false)


func _read_gold() -> void:
	var manager := get_tree().get_first_node_in_group(&"gold_manager")
	var value: Variant = manager.get(&"gold") if manager != null else null
	_gold = int(value) if value != null else 0


func _on_gold_changed(gold: int) -> void:
	_gold = gold
	_update_wallet()
	_refresh_prices()
	_refresh_enabled()
	for i in mini(CARDS, _offer.size()):
		var price := int(_offer[i].get("price", 0))
		var can_pay := price <= _gold
		if can_pay and not _could_pay[i] and price > 0:
			_rise(i, rise_stay)
		elif not can_pay and _picking != i:
			_sink(i)
		_could_pay[i] = can_pay


func _on_reroll_price_changed(price: int) -> void:
	_reroll_price = price
	_update_wallet()
	_refresh_enabled()


func _update_wallet() -> void:
	wallet.text = str(_gold)


func _on_slots_changed(active: Array, passive: Array, _levels: Dictionary) -> void:
	_active_ids = active.duplicate()
	_passive_ids = passive.duplicate()


## A new set: shown at once, or after the picked card has landed.
func _on_reward_offered(cards: Array, _rerolls_left: int) -> void:
	if _picking >= 0:
		_queued = cards
		_queued_waiting = true
		return
	_show_set(cards)


func _show_set(cards: Array) -> void:
	_close_swap()
	_drop_risen()
	_offer = cards
	_showing = not cards.is_empty()
	tray.visible = _showing
	for i in CARDS:
		var holder := _holders[i]
		if i >= cards.size():
			holder.hide()
			continue
		_cards[i].show_card(cards[i])
		holder.pivot_offset = Vector2.ZERO
		holder.position = Vector2(24 + i * 288, 26)
		holder.scale = Vector2.ONE * 0.8
		holder.modulate = Color.WHITE
		holder.z_index = 0
		holder.show()
	_refresh_prices()
	_refresh_enabled()
	_remember_payable()
	if _showing and not _auto_opened:
		_auto_opened = true
		_toggle(true)


func _refresh_prices() -> void:
	for i in mini(CARDS, _offer.size()):
		var price := int(_offer[i].get("price", 0))
		_cards[i].set_price(price, price <= _gold)


## A new set: a card it holds that the gold covers already is not news.
func _remember_payable() -> void:
	for i in CARDS:
		_could_pay[i] = i < _offer.size() and int(_offer[i].get("price", 0)) <= _gold


## The card at index rises small beside the tab of the shut drawer, where one press buys it, and sinks back
## after stay seconds. A copy is shown, so the card in the drawer is left as it is. guided: only shown, for
## the cards lesson.
func _rise(index: int, stay: float, guided := false) -> void:
	if opened or not _showing or not is_visible_in_tree() or _risen.has(index):
		return
	if not guided and (BeginnerRun.is_leading(get_tree()) or BeginnerRun.holds_drawer(get_tree()) \
			or TutorialService.holds_drawer(get_tree()) or BeginnerRun.refuses_card(get_tree(), _offer[index])):
		return
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = rise_size
	add_child(holder)
	var card := CARD_SCENE.instantiate() as RewardCard
	card.compact = true
	card.focus_mode = Control.FOCUS_NONE
	# It takes no press until rise_guard is over: a swing at the ground there must not buy it.
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(card)
	card.custom_minimum_size = Vector2.ZERO
	card.size = rise_size
	card.show_card(_offer[index])
	card.set_price(int(_offer[index].get("price", 0)), true)
	card.chosen.connect(_on_chosen.bind(index))
	_risen[index] = holder
	holder.set_meta(&"until", TimeManager.pausable_real_time + stay)
	holder.set_meta(&"presses_from", INF if guided else TimeManager.pausable_real_time + rise_guard)
	_place_risen(index)
	if reduced_motion:
		return
	var rest := holder.position.y
	holder.position.y = size.y + 8.0
	holder.modulate = show_shine
	var band := _shine_band(card)
	# Owned by the copy, so taking the copy away stops it too.
	var t := holder.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	t.tween_property(holder, ^"position:y", rest, rise_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(holder, ^"modulate", Color.WHITE, rise_shine_time)
	t.parallel().tween_property(band, ^"position:x", rise_size.x + 120.0, rise_shine_time)
	t.tween_callback(band.get_parent().queue_free)


## Lays the risen cards in a row, in the order of the drawer: beside the tab, on the side with more room, or
## on a phone above the tab, where they can be larger, as long as nothing shows there. They keep clear of
## the other parts of the HUD. Only fresh is put in place at once; the others slide over.
func _place_risen(fresh: int) -> void:
	var tab_box := _box_of(tab).grow_individual(36.0 * tray.scale.x, 0.0, 36.0 * tray.scale.x, 0.0)
	var row_width := CARDS * rise_size.x + (CARDS - 1) * rise_gap
	var bottom := size.y - _bottom_inset - rise_margin
	var room := Vector2.ZERO
	var zoom := 1.0
	var above := PhoneInput.enabled
	if above:
		bottom = tab_box.position.y - rise_margin
		room = _room_at(tab_box.get_center().x, bottom - rise_size.y * rise_zoom_phone, bottom)
		zoom = minf(rise_zoom_phone, (room.y - room.x) / row_width)
		above = zoom >= 1.0
	if not above:
		bottom = size.y - _bottom_inset - rise_margin
		room = _room_at(tab_box.get_center().x, bottom - rise_size.y, bottom)
		var left := Vector2(room.x, tab_box.position.x - rise_gap)
		var right := Vector2(tab_box.end.x + rise_gap, room.y)
		room = right if right.y - right.x >= left.y - left.x else left
		zoom = minf(1.0, (room.y - room.x) / row_width)
	var step := (rise_size.x + rise_gap) * zoom
	var order := _risen.keys()
	order.sort()
	var width := step * order.size() - rise_gap * zoom
	# Against the tab beside it, centred over it as far as the room allows above it.
	var from := room.x if room.x > tab_box.get_center().x else room.y - width
	if above:
		from = clampf(tab_box.get_center().x - width * 0.5, room.x, room.y - width)
	for i in order.size():
		var holder: Control = _risen[order[i]]
		var x := from + step * i
		holder.scale = Vector2.ONE * zoom
		if order[i] == fresh or reduced_motion:
			holder.position = Vector2(x, bottom - rise_size.y * zoom)
		elif not is_equal_approx(holder.position.x, x):
			holder.create_tween().set_ignore_time_scale(true).tween_property(holder, ^"position:x", x, rise_time)


## The free stretch of the screen around x between two heights: left and right end. Bounded by the parts of
## the HUD there and by the phone's stick and attack button.
func _room_at(x: float, top: float, bottom: float) -> Vector2:
	var boxes: Array[Rect2] = []
	for part in rise_clear_of:
		if part != null and part.is_visible_in_tree():
			boxes.append(_box_of(part))
	var controls := get_tree().get_first_node_in_group(&"phone_controls") as Control
	if controls != null:
		for rect_of: StringName in [&"stick_rect", &"attack_rect"]:
			boxes.append(get_global_transform().affine_inverse() * (controls.call(rect_of) as Rect2))
	var room := Vector2(rise_margin, size.x - rise_margin)
	for box in boxes:
		if not box.has_area() or box.end.y <= top or box.position.y >= bottom:
			continue
		if box.position.x < x and box.end.x > x:
			return Vector2(x, x)
		if box.end.x <= x:
			room.x = maxf(room.x, box.end.x + rise_gap)
		else:
			room.y = minf(room.y, box.position.x - rise_gap)
	return room


func _box_of(part: Control) -> Rect2:
	return get_global_transform().affine_inverse() * part.get_global_rect()


## Takes presses once the guard is over, and sends back a card whose time is up. One under the mouse, or
## with its swap choice open, waits.
func _watch_risen() -> void:
	var now := TimeManager.pausable_real_time
	for index: int in _risen.keys():
		var holder: Control = _risen[index]
		var card := holder.get_child(0) as RewardCard
		if card.mouse_filter == Control.MOUSE_FILTER_IGNORE and now >= float(holder.get_meta(&"presses_from")):
			card.mouse_filter = Control.MOUSE_FILTER_STOP
		if card.is_hovered() or _swap_index == index or _picking == index:
			holder.set_meta(&"until", maxf(float(holder.get_meta(&"until")), now + rise_linger))
		elif now >= float(holder.get_meta(&"until")):
			_sink(index)


## The risen card goes back down; it cannot be bought there any more.
func _sink(index: int) -> void:
	if not _risen.has(index):
		return
	var holder: Control = _risen[index]
	_risen.erase(index)
	(holder.get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if reduced_motion:
		holder.queue_free()
		return
	var t := holder.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	t.tween_property(holder, ^"position:y", size.y + 8.0, rise_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_callback(holder.queue_free)


## Every card the gold covers rises for stay seconds, one already up left alone: the cards lesson shows them.
func show_payable(stay: float) -> void:
	for i in mini(CARDS, _offer.size()):
		if int(_offer[i].get("price", 0)) <= _gold:
			_rise(i, stay, true)


## Where the risen cards are now, on the screen.
func risen_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for holder: Control in _risen.values():
		rects.append(holder.get_global_rect())
	return rects


## The held skills to choose from while a card needs the place of one.
func get_swap_choices() -> Array[Node]:
	return _swap_row.get_children().filter(func(choice: Node) -> bool: return not choice.is_queued_for_deletion())


## Reads again what can be pressed, for the beginner run.
func refresh() -> void:
	_refresh_enabled()


## A slanted light band that sweeps across the card as it rises.
func _shine_band(card: Control) -> Control:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size = card.size
	card.add_child(clip)
	var band := ColorRect.new()
	band.color = show_shine_band
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size = Vector2(70, card.size.y * 1.6)
	band.position = Vector2(-160, -card.size.y * 0.3)
	band.rotation = deg_to_rad(18)
	clip.add_child(band)
	return band


## Takes the risen cards away at once, as when the drawer opens, the set changes or the run ends.
func _drop_risen() -> void:
	for holder: Control in _risen.values():
		holder.queue_free()
	_risen.clear()


func gold_held() -> int:
	return _gold


## Opening the drawer shows the real cards, so the risen ones go away.
func _toggle(value: bool) -> void:
	super(value)
	if opened:
		_drop_risen()


## A card can be pressed while the game runs, nothing flies and the gold covers its price. The tab
## glows while at least one card can be paid.
func _refresh_enabled() -> void:
	var rewards := get_tree().get_first_node_in_group(&"reward_service") as RewardService
	var only := rewards.guided_allow() if rewards != null else &""
	var any_affordable := false
	var all_affordable := not _offer.is_empty()
	for i in mini(CARDS, _offer.size()):
		var price := int(_offer[i].get("price", 0))
		any_affordable = any_affordable or price <= _gold
		all_affordable = all_affordable and price <= _gold
		_cards[i].disabled = _paused or _picking >= 0 or price > _gold or (only != &"" and _offer[i].get("id") != only) \
				or BeginnerRun.refuses_card(get_tree(), _offer[i])
	available = any_affordable
	all_available = all_affordable
	tab.queue_redraw()
	var locked := (rewards != null and not rewards.can_reroll()) or BeginnerRun.refuses_reroll(get_tree())
	cost.text = tr(&"reward.drawer.reroll_locked") if locked \
			else UiFormat.tr_fmt(&"reward.drawer.reroll", {"value": _reroll_price})
	roll.disabled = _paused or _picking >= 0 or _offer.is_empty() or _reroll_price > _gold or locked
	roll.queue_redraw()


## Slot the card lands in, from 0, for an active card; -1 otherwise or while it needs a swap.
func _slot_of(card: Dictionary) -> int:
	if card.get("kind", &"") != ACTIVE:
		return -1
	var owned := _active_ids.find(card.get("id", &""))
	if owned >= 0:
		return owned
	return _active_ids.find(&"")


func _on_chosen(card: Dictionary, i: int) -> void:
	if not _showing or _picking >= 0 or _paused:
		if _picking != i:
			_reset_card(i)
		return
	if card.get("needs_slot", false):
		_open_swap(i)
		return
	_send_pick(i)
	EventBus.reward_pick_requested.emit(card.get("id", &""), card.get("kind", &""), card.get("next_level", 0))


## Marks the card as picking; a pick the service refused (nothing flew) frees the cards again.
func _send_pick(i: int) -> void:
	_picking = i
	_flying = false
	_refresh_enabled()
	_check_answered.call_deferred(i)


func _check_answered(i: int) -> void:
	if _picking != i or _flying:
		return
	_picking = -1
	_reset_card(i)


## The card as it was before it was pressed, in the drawer and risen beside its tab.
func _reset_card(i: int) -> void:
	if i >= 0 and i < _offer.size():
		_cards[i].show_card(_offer[i])
		if _risen.has(i):
			((_risen[i] as Control).get_child(0) as RewardCard).show_card(_offer[i])
	_refresh_prices()
	_refresh_enabled()


## The held skills of the card's group in a row above the drawer, or above the risen card pressed while
## the drawer is shut; a locked one cannot be chosen.
func _open_swap(i: int) -> void:
	var card: Dictionary = _offer[i]
	_swap_index = i
	BeginnerRun.notice_swap_open(get_tree(), card)
	for child in _swap_row.get_children():
		child.queue_free()
	var active: bool = card.get("kind", &"") == ACTIVE
	var ids: Array = _active_ids if active else _passive_ids
	var runner := get_tree().get_first_node_in_group(&"skill_runner")
	for slot in ids.size():
		var data := pool.find_skill(ids[slot]) if pool != null else null
		var locked: bool = active and runner != null and runner.has_method(&"is_effect_running") \
				and runner.is_effect_running(slot)
		var button := _swap_choice(data, locked)
		button.pressed.connect(_on_swap_slot.bind(slot))
		_swap_row.add_child(button)
	var width := ids.size() * swap_icon_size.x + maxi(0, ids.size() - 1) * swap_icon_gap
	_swap_row.size = Vector2(width, swap_icon_size.y)
	# The catcher fills the viewport, so the drawer's place on screen is read in viewport pixels.
	var view := get_viewport_rect().size
	var top := tray.get_global_rect().position.y
	var middle := view.x * 0.5
	if not opened and _risen.has(i):
		var pressed := (_risen[i] as Control).get_global_rect()
		top = pressed.position.y
		middle = clampf(pressed.get_center().x, width * 0.5 + rise_gap, view.x - width * 0.5 - rise_gap)
	_swap_row.position = Vector2(middle - width * 0.5, top - swap_lift - swap_icon_size.y)
	_swap_layer.visible = true
	_swap_layer.move_to_front()


## One held skill to swap out: a framed button with the darkened icon and the skill name over it.
func _swap_choice(data: SkillData, locked: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = swap_icon_size
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = locked
	button.modulate = locked_tint if locked else Color.WHITE
	button.tooltip_text = tr(data.name_key) if data != null else ""
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = swap_back_color
		box.border_color = swap_hover_border_color if state == "hover" else swap_border_color
		box.set_border_width_all(3)
		box.set_corner_radius_all(int(swap_icon_size.x * 0.5))
		button.add_theme_stylebox_override(state, box)
	var icon := TextureRect.new()
	TierRing.apply(icon, data, int(_held_tiers.get(data.id, 0)) if data != null else 0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.self_modulate = swap_icon_tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(icon)
	var label := Label.new()
	label.text = tr(data.name_key) if data != null else ""
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", swap_name_size)
	label.add_theme_color_override("font_color", swap_name_color)
	label.add_theme_color_override("font_outline_color", swap_name_outline_color)
	label.add_theme_constant_override("outline_size", 4)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(label)
	return button


func _on_swap_slot(slot: int) -> void:
	var i := _swap_index
	_close_swap()
	if i < 0 or i >= _offer.size() or _paused:
		return
	_send_pick(i)
	EventBus.reward_swap_requested.emit(_offer[i].get("id", &""), slot)


## A click outside the icons cancels: nothing is paid and the set stays.
func _on_swap_layer_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press == null or not press.pressed:
		return
	var i := _swap_index
	_close_swap()
	_reset_card(i)
	accept_event()


func _close_swap() -> void:
	_swap_index = -1
	if _swap_layer != null:
		_swap_layer.visible = false
	BeginnerRun.notice_swap_shut(get_tree())


## The arrows spin while the service draws the new set.
func _on_reroll_pressed() -> void:
	if _paused or _picking >= 0 or (spin != null and spin.is_running()):
		return
	_close_swap()
	spin = create_tween().set_ignore_time_scale(true)
	spin.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	spin.tween_method(_spin_frame, 0.0, 1.0, spin_time)
	EventBus.reward_reroll_requested.emit()


## The clicked card flies into its target; the new set takes its place when it lands.
func _on_reward_picked(card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
	if _picking < 0:
		return
	var i := _picking
	var card: Dictionary = _offer[i] if i < _offer.size() else {}
	if card.get("id", &"") != card_id:
		push_warning("RewardTray: picked %s while %s was clicked" % [card_id, card.get("id", &"")])
	_fly_away(i, card)


## The picked card shrinks into its target and the target flashes. Bought beside the tab, the risen copy
## flies from there.
func _fly_away(i: int, card: Dictionary) -> void:
	_flying = true
	var holder := _holders[i]
	var risen := not opened and _risen.has(i)
	if risen:
		holder = _risen[i]
		_risen.erase(i)
		holder.name = "Bought"
	var target := _target_of(card)
	holder.z_index = 2
	holder.pivot_offset = holder.size * 0.5
	holder.position -= holder.pivot_offset * (1.0 - holder.scale.x)
	var tween := _tween_for(holder, &"move")
	tween.set_parallel()
	if target != null and target.is_visible_in_tree():
		var centre := target.get_global_rect().get_center()
		var to := (holder.get_parent() as Control).get_global_transform().affine_inverse() * centre - holder.pivot_offset
		tween.tween_property(holder, "position", to, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(holder, "scale", Vector2.ONE * 0.18, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time * 0.4).set_delay(fly_time * 0.6)
		tween.chain().tween_callback(_flash.bind(target))
	else:
		tween.tween_property(holder, "position:y", holder.position.y - 80.0, fly_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time)
	if risen:
		tween.chain().tween_callback(holder.queue_free)
	tween.chain().tween_callback(_finish_pick)


## The slot cell for an active card, the avatar for the rest.
func _target_of(card: Dictionary) -> Control:
	var slot := _slot_of(card)
	if slot < 0 and card.get("kind", &"") == ACTIVE:
		slot = _active_ids.find(card.get("id", &""))
	if slot >= 0 and active_slots != null and slot < active_slots.get_child_count():
		return active_slots.get_child(slot) as Control
	return avatar


func _flash(target: Control) -> void:
	if not is_instance_valid(target):
		return
	var tween := target.create_tween().set_ignore_time_scale(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(target, "modulate", Color(1.8, 1.7, 1.3), flash_time * 0.3)
	tween.tween_property(target, "modulate", Color.WHITE, flash_time * 0.7)


## The waiting set takes the cards' places.
func _finish_pick() -> void:
	_picking = -1
	_flying = false
	var cards := _queued if _queued_waiting else _offer
	_queued = []
	_queued_waiting = false
	_show_set(cards)


## A new tween for this holder on one channel; the one that channel was running stops. Real time,
## also while paused.
func _tween_for(holder: Control, channel: StringName) -> Tween:
	var key := "%s/%s" % [holder.name, channel]
	var old: Tween = _tweens.get(key)
	if old != null and old.is_valid():
		old.kill()
	var tween := create_tween().set_ignore_time_scale(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tweens[key] = tween
	return tween


func _reset() -> void:
	_drop_risen()
	for tween: Tween in _tweens.values():
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()
	_showing = false
	_auto_opened = false
	_picking = -1
	_flying = false
	_offer = []
	_queued = []
	_queued_waiting = false
	_close_swap()
	for i in _holders.size():
		_holders[i].hide()
		_holders[i].scale = Vector2.ONE
		_holders[i].modulate = Color.WHITE
	tray.hide()
	_toggle(false)
	_layout()
	_read_gold()
	_update_wallet()
	_refresh_enabled()
