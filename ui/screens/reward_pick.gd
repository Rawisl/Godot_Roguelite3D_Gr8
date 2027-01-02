class_name RewardTray
extends "res://ui/screens/reward_drawer.gd"
## The reward cards of the continuous run in the bottom drawer: three upright cards (two active, one
## passive) always wait in it. The tab opens and closes the drawer; a click outside it closes it. The
## wallet shows the gold, the reroll button pays the reroll price shown under it and spins. Each card
## shows its rarity on its icon and its price, and greys out while the gold cannot pay it. A click
## takes the card: a skill turns into its round icon and flies into its slot, a stat card into the avatar,
## and the new set takes its place. A card whose slot group is full brings the held skills of that group to the middle
## of the screen, to give one up (SkillSwapScreen). A skill can be swapped out while its effect runs. The run never
## pauses for any of it; while it is paused the cards are read-only. The drawer opens by itself when the first set of a
## run comes in. A red mark next to the tab arrow beats while the gold covers every card, and the tab glows while it
## covers at least one. In the break between two waves the cards of a set the gold covers whole rise out of the shut drawer
## for a quick buy (RisenCards), once in a break and in a few breaks (rises_per_set) while the set stays; they never cut
## into a fight, where the mark on the tab is all, nor into a lesson or a reminder.
## Talks to RewardService through EventBus only.

const CARD_SCENE := preload("res://ui/screens/reward_card.tscn")
const RISEN_SCENE := preload("res://ui/screens/risen_cards.tscn")
const SWAP_SCENE := preload("res://ui/hud/parts/skill_swap_screen.tscn")
const ACTIVE := &"ACTIVE"
const PASSIVE := &"PASSIVE"
const CARDS := 3
## Held with Ctrl: card 1, 2, 3, or the held skill 1, 2, 3 while the swap choice is up.
const SHORTCUT_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]
const CARD_SIZE := Vector2(340, 440)
## Rarity letters by RewardConfig.Tier.

## Same pool as RewardService, to find the icons of the held skills for the swap choice.
@export var pool: RewardPool
## The HUD's skill rows (their children are the slots, in order) and the avatar the stat cards fly into. Set on the HUD
## instance; without them the card just fades out.
@export var active_slots: Control
@export var passive_slots: Control
@export var avatar: Control
@export var fly_time := 0.38
@export var flash_time := 0.35
## Seconds of the reroll button's spin.
@export var spin_time := 0.48
@export_group("Quick buy")
## In a break in which the gold covers every card of the set, the cards rise together out of the shut drawer for a
## quick buy (RisenCards, which has their times); once for each set. How high their bottom edge stands over the screen's
## bottom, in tray pixels.
@export var show_lift := 60.0
## How far right (screen pixels) a risen card sits from its place in the drawer.
@export var show_nudge_x := 100.0
## Seconds of play, by the real clock, from the moment risen cards leave until others may rise. A set the gold covers
## in that time waits for its end, and stays down if the gold is spent before.
@export var rise_gap := 5.0
## Breaks in which the cards of one set rise by themselves, as long as none of them is taken.
@export var rises_per_set := 3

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
var _swap: SkillSwapScreen
## Index of the card waiting for the slot the player swaps out, -1 when none.
var _swap_index := -1
## The card being taken goes into the slot of a skill given up: it is there at once and does not fly.
var _swapped := false
## The cell the bought skill flies to, empty until it is there.
var _landing: Control
var _risen: RisenCards
## Whether the gold covered the whole set the last time it changed, to see it come to cover it.
var _covered := false
## The cards of this set are to rise as soon as nothing is in the way, or have risen or been seen in this break already.
var _want_rise := false
var _rose := false
## Times this set has risen by itself.
var _rises := 0
## The break between two waves runs.
var _in_break := false
## What is left of rise_gap.
var _rest_left := 0.0


func _ready() -> void:
	super()
	tray.hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in CARDS:
		_build_holder(i)
	_show_tray(opened)
	_swap = SWAP_SCENE.instantiate()
	_swap.name = "SwapChoice"
	add_child(_swap)
	_swap.closed.connect(_on_swap_closed)
	_swap.landed.connect(_on_landed)
	_risen = RISEN_SCENE.instantiate()
	add_child(_risen)
	_risen.chosen.connect(_on_chosen)
	roll.pressed.connect(_on_reroll_pressed)
	_in_break = GameState.wave_state == &"PREP"
	EventBus.state_changed.connect(_on_wave_state_changed.unbind(1))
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


func _process(delta: float) -> void:
	beat_alert()
	var paused := TimeManager.is_paused or get_tree().paused
	if paused != _paused:
		_paused = paused
		_refresh_enabled()
	if _risen.is_out():
		_rest_left = rise_gap
	elif not _paused:
		_rest_left -= delta / maxf(Engine.time_scale, 0.001)
	_tend_risen()


## True while the set is in the drawer, open or closed.
func is_showing() -> bool:
	return _showing


## The cards on screen now, for tests.
func get_cards() -> Array[RewardCard]:
	return _cards


func _show_tray(on_screen: bool) -> void:
	for card in _cards:
		card.on_screen = on_screen


func _build_holder(i: int) -> void:
	var holder := Control.new()
	holder.name = "Card%d" % i
	holder.size = CARD_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.hide()
	tray.add_child(holder)
	var card := CARD_SCENE.instantiate() as RewardCard
	card.focus_mode = Control.FOCUS_NONE
	card.described = true
	holder.add_child(card)
	card.custom_minimum_size = Vector2.ZERO
	card.size = CARD_SIZE
	card.chosen.connect(_on_chosen.bind(i))
	_holders.append(holder)
	_cards.append(card)


## A click outside the open drawer closes it, and one beside the risen cards sends them back, but not while a held skill
## is asked for.
## The keys of the drawer are read here first, so Ctrl with a number does not also cast that skill.
func _input(event: InputEvent) -> void:
	if _use_shortcut(event):
		get_viewport().set_input_as_handled()
		return
	_let_risen_go(event)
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


## Once the risen cards can be clicked, a press beside them sends them back and the game goes on. The press still
## does what it is for: a swing, a step with the stick. Any finger counts on a phone.
func _let_risen_go(event: InputEvent) -> void:
	if TimeManager.is_paused or ScreenManager.has_dialog() or _picking >= 0 or _swap_index >= 0 or not _risen.can_choose():
		return
	var click := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT) or (touch != null and touch.pressed):
		if _risen.is_beside(event.position):
			_risen.sink()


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
			_swap.choose(-1)
		else:
			_toggle(not opened)
		return true
	var index := SHORTCUT_KEYS.find(key.physical_keycode)
	if index < 0 or not key.ctrl_pressed:
		return false
	if _swap_index >= 0:
		if index < get_swap_choices().size():
			_swap.choose(index)
	elif (opened or _risen.is_out()) and index < mini(CARDS, _offer.size()) and not _cards[index].disabled:
		if opened or _risen.can_choose():
			_on_chosen(_offer[index], index)
	return true


func _read_gold() -> void:
	var manager := get_tree().get_first_node_in_group(&"gold_manager")
	var value: Variant = manager.get(&"gold") if manager != null else null
	_gold = int(value) if value != null else 0


func _on_gold_changed(gold: int) -> void:
	_gold = gold
	if _swap_index >= 0 and int(_offer[_swap_index].get("price", 0)) > _gold:
		# Spent elsewhere while the choice was up.
		_swap.cancel()
	_update_wallet()
	_refresh_prices()
	_refresh_enabled()
	var covered := _covers_set()
	if covered and not _covered and not _rose and _rises < rises_per_set:
		# The open drawer shows them already.
		_want_rise = not opened
		_rose = opened
	elif not covered:
		_want_rise = false
	_covered = covered


## A set that is covered as the break starts has its turn now, also one that was when it came in or that rose in an
## earlier break and was left. Cards only come up in a break, but a wave that starts leaves the ones that are up: they
## go when their time is over or at a press beside them.
func _on_wave_state_changed(new_state: StringName) -> void:
	_in_break = new_state == &"PREP"
	if _in_break:
		_rose = false
		_want_rise = _want_rise or (_covers_set() and _rises < rises_per_set and not opened)


## The gold covers each card of the set, so any of them can be taken.
func _covers_set() -> bool:
	return not _offer.is_empty() and _offer.all(func(card: Dictionary) -> bool: return int(card.get("price", 0)) <= _gold)


func _on_reroll_price_changed(price: int) -> void:
	_reroll_price = price
	_update_wallet()
	_refresh_enabled()


func _update_wallet() -> void:
	wallet.text = str(_gold)


func _on_slots_changed(active: Array, passive: Array, _levels: Dictionary) -> void:
	var changed := _active_ids != active or _passive_ids != passive
	_active_ids = active.duplicate()
	_passive_ids = passive.duplicate()
	if changed and _swap_index >= 0:
		# Another skill came in from elsewhere: what was asked no longer holds.
		_swap.cancel()


## A new set: shown at once, or after the picked card has landed.
func _on_reward_offered(cards: Array, _rerolls_left: int) -> void:
	if _picking >= 0:
		_queued = cards
		_queued_waiting = true
		return
	_show_set(cards)


func _show_set(cards: Array) -> void:
	_close_swap()
	_risen.clear()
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
	# A set the gold covers as it comes in is not news.
	_covered = _covers_set()
	_want_rise = false
	_rose = false
	_rises = 0
	if _showing and not _auto_opened:
		_auto_opened = true
		_toggle(true)


func _refresh_prices() -> void:
	for i in mini(CARDS, _offer.size()):
		var price := int(_offer[i].get("price", 0))
		_cards[i].set_price(price, price <= _gold)


## Brings the wanted cards up once nothing is in the way, and takes them away when the drawer is hidden, as when
## the commander falls.
func _tend_risen() -> void:
	if _swap_index >= 0 and (not is_visible_in_tree() or _is_win_showing()):
		_swap.cancel()
	if _risen.is_out() and not is_visible_in_tree():
		_risen.clear()
	_risen.held = _swap_index >= 0
	if not _want_rise or not _in_break or _rest_left > 0.0 or opened or _paused or _picking >= 0 or not _showing or not is_visible_in_tree() \
			or ScreenManager.has_dialog() or BeginnerRun.is_leading(get_tree()) or BeginnerRun.is_explaining(get_tree()) \
			or _is_reminding() or _is_boss_loot_due() or _is_win_showing():
		return
	_want_rise = false
	_rose = true
	_rises += 1
	var all: Array[int] = []
	all.assign(range(mini(CARDS, _offer.size())))
	_rise(all, false)


## A reminder is up. Asked by its group: its script needs this one.
func _is_reminding() -> bool:
	return get_tree().get_nodes_in_group(&"reminder_arrows").any(func(node: Node) -> bool: return node.call(&"holds_cards"))


func _is_win_showing() -> bool:
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	return waves != null and waves.is_showing_victory()


## The sword and the skill wheel a boss left come first.
func _is_boss_loot_due() -> bool:
	var swords := get_tree().get_first_node_in_group(&"sword_drops") as SwordDropManager
	var wheel := get_tree().get_first_node_in_group(&"boss_wheel_service") as BossWheelService
	return (swords != null and swords.is_busy()) or (wheel != null and (wheel.is_waiting() or wheel.is_open()))


## The cards at indices rise out of the shut drawer over their places. Copies are shown, so the cards in the
## drawer are left as they are.
func _rise(indices: Array[int], guided: bool) -> void:
	var zoom := tray.scale.x * _holders[0].scale.x
	var places: Array[Vector2] = []
	for i in indices:
		places.append(Vector2(tray.position.x + _holders[i].position.x * tray.scale.x + show_nudge_x,
				size.y - (CARD_SIZE.y + show_lift) * zoom))
	_risen.rise(_offer, indices, places, CARD_SIZE, zoom, guided, reduced_motion)
	_refresh_enabled()


## For a lesson: every card the gold covers rises out of the shut drawer and shows itself. Reduced motion
## leaves them in it.
func show_payable() -> void:
	if opened or reduced_motion or not _showing or not is_visible_in_tree() or _risen.is_out():
		return
	var payable: Array[int] = []
	for i in mini(CARDS, _offer.size()):
		if int(_offer[i].get("price", 0)) <= _gold:
			payable.append(i)
	if not payable.is_empty():
		_want_rise = false
		_rose = true
		_rise(payable, true)


## Where the risen cards are now, on the screen; their turning does not narrow them.
func risen_rects() -> Array[Rect2]:
	return _risen.rects()


## Cards for a quick buy are up or on their way.
func is_quick_buy_out() -> bool:
	return _risen.is_out() and not _risen.is_guided()


## Cards, or the held skills one of them may replace, lie over the middle of the screen.
func is_over_screen() -> bool:
	return is_visible_in_tree() and (opened or _swap_index >= 0 or _risen.is_shown())


## True while the drawer of this tree covers the middle of the screen (is_over_screen).
static func covers_screen(tree: SceneTree) -> bool:
	var drawer := tree.get_first_node_in_group(&"reward_drawer") as RewardTray
	return drawer != null and drawer.is_over_screen()


## True while cards stand risen out of the shut drawer of this tree, or a held skill is asked for: a reminder waits.
static func shows_cards(tree: SceneTree) -> bool:
	var drawer := tree.get_first_node_in_group(&"reward_drawer") as RewardTray
	return drawer != null and drawer.is_over_screen() and not drawer.opened


## The risen cards can be bought from, or are about to, or a held skill is asked for: the cursor must be free, and
## nothing may cut in.
func is_quick_buying() -> bool:
	return _swap_index >= 0 or _risen.is_standing() and not _risen.is_guided()


## The held skills to choose from while a card needs the place of one.
func get_swap_choices() -> Array[BossWheelChoice]:
	return _swap.choices()


## Reads again what can be pressed, for the beginner run.
func refresh() -> void:
	_refresh_enabled()


## A held skill is asked for in the drawer of this tree: what would light something or stop the fight waits.
static func asks_for_slot(tree: SceneTree) -> bool:
	var drawer := tree.get_first_node_in_group(&"reward_drawer") as RewardTray
	return drawer != null and drawer._swap_index >= 0


## Whoever shuts the drawer needs the screen: a choice that is up is dropped, with nothing paid.
func collapse() -> void:
	if _swap_index >= 0:
		_swap.cancel()
	super()


## Opening the drawer shows the real cards, so a card rising out of it goes away.
func _toggle(value: bool) -> void:
	if _swap_index >= 0:
		# It lies behind the held skills that are asked for.
		return
	super(value)
	if opened:
		_risen.clear()
		_rose = _rose or _want_rise
		_want_rise = false


## A card can be pressed while the game runs, nothing flies and the gold covers its price. The tab
## glows while at least one card can be paid.
func _refresh_enabled() -> void:
	var rewards := get_tree().get_first_node_in_group(&"reward_service") as RewardService
	var only := rewards.guided_allow() if rewards != null else &""
	var asking := _swap_index >= 0
	var any_affordable := false
	var all_affordable := not _offer.is_empty()
	for i in mini(CARDS, _offer.size()):
		var price := int(_offer[i].get("price", 0))
		any_affordable = any_affordable or price <= _gold
		all_affordable = all_affordable and price <= _gold
		_cards[i].disabled = _paused or asking or _picking >= 0 or price > _gold or (only != &"" and _offer[i].get("id") != only) \
				or BeginnerRun.refuses_card(get_tree(), _offer[i])
		_risen.set_price(i, price, price <= _gold, _cards[i].disabled)
	available = any_affordable
	all_available = all_affordable
	tab.queue_redraw()
	var locked := (rewards != null and not rewards.can_reroll()) or BeginnerRun.refuses_reroll(get_tree())
	cost.text = tr(&"reward.drawer.reroll_locked") if locked \
			else UiFormat.tr_fmt(&"reward.drawer.reroll", {"value": _reroll_price})
	roll.disabled = _paused or asking or _picking >= 0 or _offer.is_empty() or _reroll_price > _gold or locked
	roll.queue_redraw()


func _on_chosen(card: Dictionary, i: int) -> void:
	if not _showing or _picking >= 0 or _swap_index >= 0 or _paused:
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
	_swapped = false
	_refresh_enabled()
	_check_answered.call_deferred(i)


func _unpick(i: int) -> void:
	if i >= 0 and i < _offer.size():
		_cards[i].show_card(_offer[i])
		_risen.show_card(i, _offer[i])


func _check_answered(i: int) -> void:
	if _picking != i or _flying:
		return
	_picking = -1
	_unpick(i)
	_refresh_prices()
	_refresh_enabled()


## Every slot of the card's group is taken: the skills in them come up in the middle of the screen, to give one of them
## up. The cards lie dark behind them and take no press meanwhile.
func _open_swap(i: int) -> void:
	var card: Dictionary = _offer[i]
	_swap_index = i
	BeginnerRun.notice_swap_open(get_tree())
	_risen.held = true
	_refresh_enabled()
	var data := card.get("data") as SkillData
	var skills: Dictionary[StringName, SkillData] = {data.id: data}
	var held: Array[StringName] = []
	for id: StringName in (_active_ids if card.get("kind", &"") == ACTIVE else _passive_ids):
		held.append(SkillCard.make_id(id, int(_held_tiers.get(id, 0))))
		skills[id] = pool.find_skill(id) if pool != null else null
	_swap.ask(held, SkillCard.make_id(data.id, int(card.get("tier", 0))), skills,
			active_slots if card.get("kind", &"") == ACTIVE else passive_slots, reduced_motion)


## The choice is over. With no slot nothing is paid and the set stays.
func _on_swap_closed(slot: int) -> void:
	var i := _swap_index
	_close_swap()
	if i < 0 or i >= _offer.size():
		return
	if slot < 0:
		_unpick(i)
		_refresh_prices()
		_refresh_enabled()
		return
	_send_pick(i)
	_swapped = true
	if _offer[i].get("kind", &"") == ACTIVE:
		BeginnerRun.mark_learned(BeginnerSteps.LESSON_SWAP)
	EventBus.reward_swap_requested.emit(_offer[i].get("id", &""), slot)


## Shuts the swap choice with nothing paid.
func _close_swap() -> void:
	_swap_index = -1
	_risen.held = false
	_swap.shut()
	_show_landing()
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


## The picked card goes to its target and the target flashes. A skill turns into its round icon on the way; one that
## took the place of another is there at once.
func _fly_away(i: int, card: Dictionary) -> void:
	_flying = true
	var target := _target_of(card)
	if _swapped:
		_risen.clear()
		_flash(target)
		_finish_pick.call_deferred()
		return
	# A risen card flies from where it stands, one of the drawer from its place in it.
	var risen := _risen.take(i)
	var holder := risen if risen != null else _holders[i]
	holder.z_index = 2
	var tween := _tween_for(holder, &"move")
	tween.set_parallel()
	var data := card.get("data") as SkillData
	if not reduced_motion and target is SkillCell and target.is_visible_in_tree() and data != null:
		var shown := holder.get_child(0) as RewardCard
		_landing = target
		_landing.modulate.a = 0.0
		_swap.fly(shown.get_global_rect(), shown.icon_rect(), SkillCard.make_id(data.id, int(card.get("tier", 0))), data, target)
		tween.tween_property(holder, "modulate:a", 0.0, _swap.round_time * 0.7)
		if risen != null:
			tween.chain().tween_callback(risen.queue_free)
		return
	if target != null and target.is_visible_in_tree():
		var middle := CARD_SIZE * 0.5
		holder.position -= (middle - holder.pivot_offset) * (1.0 - holder.scale.x)
		holder.pivot_offset = middle
		var centre := target.get_global_rect().get_center()
		var to := (holder.get_parent() as Control).get_global_transform().affine_inverse() * centre - holder.pivot_offset
		tween.tween_property(holder, "position", to, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(holder, "scale", Vector2.ONE * 0.18, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time * 0.4).set_delay(fly_time * 0.6)
		tween.chain().tween_callback(_flash.bind(target))
	else:
		tween.tween_property(holder, "position:y", holder.position.y - 80.0, fly_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time)
	if risen != null:
		tween.chain().tween_callback(risen.queue_free)
	tween.chain().tween_callback(_finish_pick)


## The bought skill is in its slot.
func _on_landed() -> void:
	var cell := _landing
	_show_landing()
	_flash(cell)
	_finish_pick()


func _show_landing() -> void:
	if is_instance_valid(_landing):
		_landing.modulate.a = 1.0
	_landing = null


## The slot cell for a skill, the avatar for the rest.
func _target_of(card: Dictionary) -> Control:
	var is_active: bool = card.get("kind", &"") == ACTIVE
	if not is_active and card.get("kind", &"") != PASSIVE:
		return avatar
	var ids := _active_ids if is_active else _passive_ids
	var row := active_slots if is_active else passive_slots
	var slot := ids.find(card.get("id", &""))
	if slot < 0:
		slot = ids.find(&"")
	if slot >= 0 and row != null and slot < row.get_child_count():
		return row.get_child(slot) as Control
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
	_risen.clear()
	_want_rise = false
	_rest_left = 0.0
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
