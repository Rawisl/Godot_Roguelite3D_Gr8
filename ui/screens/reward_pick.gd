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
## least one. Talks to RewardService through EventBus only; the swap icons read the skill runner to
## lock a slot.

const CARD_SCENE := preload("res://ui/screens/reward_card.tscn")
const ACTIVE := &"ACTIVE"
const CARDS := 3
## Held with Ctrl: card 1, 2, 3, or the held skill 1, 2, 3 while the swap choice is up.
const SHORTCUT_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]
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
@export_group("Show-off")
## While the drawer is shut, a card the gold has just come to cover rises alone out of it, spins
## round a few times, shines and sinks back. Seconds to rise and sink, full turns and their time,
## how high its bottom edge stops over the screen's bottom (tray pixels), the shine's brightness and
## the delay between two cards that become affordable at once. Reduced motion keeps it still.
@export var show_rise_time := 0.32
@export var show_turns := 2
@export var show_spin_time := 0.9
@export var show_hold_time := 0.45
@export var show_lift := 60.0
@export var show_shine := Color(1.7, 1.55, 1.2)
@export var show_shine_band := Color(1, 0.96, 0.82, 0.6)
@export var show_stagger := 0.3
## How far right (screen pixels) a rising card sits from its place in the drawer.
@export var show_nudge_x := 100.0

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
## Cards rising out of the shut drawer now, by index.
var _showing_off: Dictionary = {}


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
## The keys of the drawer are read here first, so Ctrl with a number does not also cast that skill.
func _input(event: InputEvent) -> void:
	if _use_shortcut(event):
		get_viewport().set_input_as_handled()
		return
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


## Tab opens and shuts the drawer (or drops the swap choice). Ctrl+1/2/3 buys that card of the open
## drawer, or gives up that held skill while the swap choice is up. True when the key is taken.
func _use_shortcut(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.alt_pressed:
		return false
	if TimeManager.is_paused or ScreenManager.has_dialog() or not tray.is_visible_in_tree():
		return false
	if BeginnerRun.is_leading(get_tree()):
		return false
	if key.physical_keycode == KEY_TAB and not key.ctrl_pressed:
		if _swap_index >= 0:
			_cancel_swap()
		else:
			_toggle(not opened)
		return true
	var index := SHORTCUT_KEYS.find(key.physical_keycode)
	if index < 0 or not key.ctrl_pressed:
		return false
	if _swap_index >= 0:
		var choices := get_swap_choices()
		if index < choices.size() and not (choices[index] as Button).disabled:
			_on_swap_slot(index)
	elif opened and index < mini(CARDS, _offer.size()) and not _cards[index].disabled:
		_on_chosen(_offer[index], index)
	return true


func _read_gold() -> void:
	var manager := get_tree().get_first_node_in_group(&"gold_manager")
	var value: Variant = manager.get(&"gold") if manager != null else null
	_gold = int(value) if value != null else 0


func _on_gold_changed(gold: int) -> void:
	_gold = gold
	_update_wallet()
	_refresh_prices()
	_refresh_enabled()
	var shown := 0
	for i in mini(CARDS, _offer.size()):
		var price := int(_offer[i].get("price", 0))
		var can_pay := price <= _gold
		if can_pay and not _could_pay[i] and price > 0:
			_show_off(i, shown * show_stagger)
			shown += 1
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


## The card at index rises alone out of the shut drawer over its place, turns round show_turns times
## while it shines, then sinks back. A copy is shown, so the card in the drawer is left as it is.
func _show_off(index: int, delay: float, guided := false) -> void:
	if not guided and BeginnerRun.is_leading(get_tree()):
		return
	if opened or reduced_motion or not _showing or not is_visible_in_tree() or _showing_off.has(index):
		return
	var zoom := tray.scale.x * _holders[index].scale.x
	var card := CARD_SCENE.instantiate() as RewardCard
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2.ZERO
	add_child(card)
	for child in card.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = CARD_SIZE
	card.show_card(_offer[index])
	card.set_price(int(_offer[index].get("price", 0)), true)
	card.pivot_offset = CARD_SIZE * 0.5
	card.scale = Vector2.ONE * zoom
	var x := tray.position.x + _holders[index].position.x * tray.scale.x + show_nudge_x
	var hidden_y := size.y + 8.0
	var shown_y := size.y - (CARD_SIZE.y + show_lift) * zoom
	# The pivot sits in the middle, so the box moves as if scaled round it.
	var shift := CARD_SIZE * 0.5 * (1.0 - zoom)
	card.position = Vector2(x, hidden_y) - shift
	var band := _shine_band(card)
	_showing_off[index] = card
	# Owned by the copy, so taking the copy away stops it too.
	var t := card.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	t.tween_interval(delay)
	t.tween_property(card, ^"position:y", shown_y - shift.y, show_rise_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_method(func(turn: float) -> void: card.scale.x = cos(turn * TAU) * zoom,
			0.0, float(show_turns), show_spin_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(card, ^"modulate", show_shine, show_spin_time * 0.5)
	t.tween_property(card, ^"modulate", Color.WHITE, show_hold_time)
	t.parallel().tween_property(band, ^"position:x", CARD_SIZE.x + 120.0, show_hold_time)
	t.tween_property(card, ^"position:y", hidden_y - shift.y, show_rise_time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_showing_off.erase(index)
		card.queue_free())


## Every card the gold covers rises out of the shut drawer, one already on its way left alone.
func show_payable() -> void:
	var shown := 0
	for i in mini(CARDS, _offer.size()):
		if int(_offer[i].get("price", 0)) <= _gold:
			_show_off(i, shown * show_stagger, true)
			shown += 1


## Where the cards that rise are now, on the screen; their spin does not narrow it.
func risen_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for card: Control in _showing_off.values():
		if is_instance_valid(card):
			var box := CARD_SIZE * card.scale.y
			rects.append(get_global_transform() * Rect2(card.position + CARD_SIZE * 0.5 - box * 0.5, box))
	return rects


## The held skills to choose from while a card needs the place of one.
func get_swap_choices() -> Array[Node]:
	return _swap_row.get_children().filter(func(choice: Node) -> bool: return not choice.is_queued_for_deletion())


## Reads again what can be pressed, for the beginner run.
func refresh() -> void:
	_refresh_enabled()


## A slanted light band that sweeps across the card once it stops turning.
func _shine_band(card: Control) -> Control:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size = CARD_SIZE
	card.add_child(clip)
	var band := ColorRect.new()
	band.color = show_shine_band
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size = Vector2(70, CARD_SIZE.y * 1.6)
	band.position = Vector2(-160, -CARD_SIZE.y * 0.3)
	band.rotation = deg_to_rad(18)
	clip.add_child(band)
	return band


## Takes the shown-off cards away at once, as when the drawer opens or the run ends.
func _stop_show_off() -> void:
	for card: Control in _showing_off.values():
		if is_instance_valid(card):
			card.queue_free()
	_showing_off.clear()


func gold_held() -> int:
	return _gold


## Opening the drawer shows the real cards, so a card rising out of it goes away.
func _toggle(value: bool) -> void:
	if value:
		_stop_show_off()
	super(value)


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
		_refresh_enabled()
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
	if i < _offer.size():
		_cards[i].show_card(_offer[i])
	_refresh_prices()
	_refresh_enabled()


## The held skills of the card's group in a row above the drawer; a locked one cannot be chosen.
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
	_swap_row.position = Vector2(view.x * 0.5 - width * 0.5, top - swap_lift - swap_icon_size.y)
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
	_cancel_swap()
	accept_event()


## Shuts the swap choice with nothing paid; the set stays.
func _cancel_swap() -> void:
	var i := _swap_index
	_close_swap()
	if i >= 0 and i < _offer.size():
		_cards[i].show_card(_offer[i])
	_refresh_prices()
	_refresh_enabled()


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


## The picked card shrinks into its target and the target flashes.
func _fly_away(i: int, card: Dictionary) -> void:
	_flying = true
	var holder := _holders[i]
	var target := _target_of(card)
	holder.z_index = 2
	holder.pivot_offset = CARD_SIZE * 0.5
	holder.position -= holder.pivot_offset * 0.2
	var tween := _tween_for(holder, &"move")
	tween.set_parallel()
	if target != null and target.is_visible_in_tree():
		var centre := target.get_global_rect().get_center()
		var to := tray.get_global_transform().affine_inverse() * centre - holder.pivot_offset
		tween.tween_property(holder, "position", to, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(holder, "scale", Vector2.ONE * 0.18, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time * 0.4).set_delay(fly_time * 0.6)
		tween.chain().tween_callback(_flash.bind(target))
	else:
		tween.tween_property(holder, "position:y", holder.position.y - 80.0, fly_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time)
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
	_stop_show_off()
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
