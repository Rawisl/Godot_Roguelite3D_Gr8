class_name RewardTray
extends "res://ui/screens/reward_drawer.gd"
## Present pending offers without pausing the run or changing the reward service.

const CARD_SCENE := preload("res://ui/screens/reward_card.tscn")
const ACTIVE := &"ACTIVE"
const MERGE := &"MERGE"
const CARDS := 3

## Same pool as RewardService, to read merge recipes' ingredient slots.
@export var pool: RewardPool
## The HUD's active skill row (its children are the slots, in order) and the avatar the passive
## and stat cards fly into. Set on the HUD instance; without them the card just fades out.
@export var active_slots: Control
@export var avatar: Control
const CARD_SIZE := Vector2(340, 440)
@export var fly_time := 0.38
@export var drop_time := 0.22
@export var flash_time := 0.35

var _holders: Array[Control] = []
var _cards: Array[RewardCard] = []
var _choosing := false
var _offer: Array = []
var _gold := 0
var _pending := 0
var _active_ids: Array = []
## An offer was asked for and has not come back yet.
var _asked := false
## Cards are up (from the offer arriving until the pick has flown away).
var _showing := false
## A card was clicked and its pick has not come back as reward_picked yet.
var _picking := -1
var _paused := false
var _tweens: Dictionary = {}


func _ready() -> void:
	super()
	tray.hide()
	cost.text = "Đổi bài
—"
	roll.tooltip_text = "Chưa khả dụng"
	EventBus.gold_changed.connect(_update_gold)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in CARDS:
		_build_holder(i)
	EventBus.run_started.connect(_reset)
	EventBus.run_ended.connect(_reset.unbind(2))
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.reward_offered.connect(_on_reward_offered)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.skill_slots_changed.connect(_on_slots_changed)


func _process(_delta: float) -> void:
	var paused := TimeManager.is_paused or get_tree().paused
	if paused != _paused:
		_paused = paused
		_set_enabled(not paused and not _choosing)


## True while an offer is active, including when collapsed.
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
	card.choosing.connect(_on_choosing.bind(i))
	card.chosen.connect(_on_chosen.bind(i))
	_holders.append(holder)
	_cards.append(card)


func _update_gold(amount: int) -> void:
	_gold = amount
	wallet.text = "%d Gold

Lượt · %d" % [amount, _pending]


func _input(event: InputEvent) -> void:
	if not opened or not tray.is_visible_in_tree() or _choosing or _paused:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not tray.get_global_rect().has_point(event.position) and not tab.get_global_rect().has_point(event.position):
			_toggle(false)


func _on_xp_changed(_xp: float, _level: int, _to_next: float, pending_picks: int) -> void:
	_pending = pending_picks
	_update_gold(_gold)
	_ask_if_waiting()


func _on_slots_changed(active: Array, _passive: Array, _levels: Dictionary) -> void:
	_active_ids = active.duplicate()


## Asks for an offer when a pick waits and no cards are up.
func _ask_if_waiting() -> void:
	if _pending > 0 and not _showing and not _asked and _picking < 0:
		_asked = true
		EventBus.reward_offer_requested.emit()


## An empty offer means the pool ran dry: RewardService already counted the pick.
func _on_reward_offered(cards: Array, _rerolls_left: int) -> void:
	if not _asked and not _showing:
		return
	_asked = false
	if _showing:
		# The open offer was built again (a cheat grant): new faces in place, no new entrance.
		if _picking < 0:
			_refresh(cards)
		return
	if cards.is_empty():
		tray.hide()
		_toggle(false)
		_layout()
		return
	_showing = true
	tray.show()
	_refresh(cards)


## Shows another offer on the cards already up; an empty one takes them all down.
func _refresh(cards: Array) -> void:
	if cards.is_empty():
		_drop_all()
		return
	_offer = cards
	for i in CARDS:
		if i >= cards.size():
			_cards[i].reset_merge()
			_holders[i].hide()
			continue
		var data: Dictionary = cards[i].duplicate()
		var slot := _slot_of(data)
		if slot >= 0:
			data["slot_number"] = slot + 1
		_cards[i].show_card(data)
		var holder := _holders[i]
		holder.pivot_offset = Vector2.ZERO
		holder.position = Vector2(24 + i * 288, 26)
		holder.scale = Vector2.ONE * 0.8
		holder.modulate = Color.WHITE
		holder.z_index = 0
		holder.show()
		_cards[i].disabled = _paused


func _drop_all() -> void:
	for i in CARDS:
		_cards[i].reset_merge()
		_holders[i].hide()
	_showing = false
	_choosing = false
	tab.disabled = false
	_picking = -1
	_offer = []
	if _pending <= 0:
		tray.hide()
		_toggle(false)
		_layout()
	_ask_if_waiting.call_deferred()


## Slot the card lands in, from 0, for an active card or an active merge; -1 otherwise.
func _slot_of(card: Dictionary) -> int:
	var kind: StringName = card.get("kind", &"")
	if kind == MERGE and card.get("slot_kind", &"") == ACTIVE:
		var recipe := card.get("recipe") as MergeRecipe
		if recipe != null:
			var a := _active_ids.find(recipe.ingredient_a.id)
			var b := _active_ids.find(recipe.ingredient_b.id)
			if a >= 0 and b >= 0:
				return mini(a, b)
		return -1
	if kind != ACTIVE:
		return -1
	var owned := _active_ids.find(card.get("id", &""))
	if owned >= 0:
		return owned
	var free := _active_ids.find(&"")
	if free >= 0:
		return free
	return _active_ids.size() if _active_ids.size() < GameConfig.skill_slots_active else -1


## The first press locks the other cards, also while a merge card plays its effect.
func _on_choosing(_card: Dictionary, i: int) -> void:
	_choosing = true
	tab.disabled = true
	for j in CARDS:
		if j != i:
			_cards[j].disabled = true


func _on_chosen(card: Dictionary, i: int) -> void:
	if not _showing or _picking >= 0 or (_paused and not _choosing):
		_set_enabled(not _paused and _picking < 0)
		return
	_picking = i
	_set_enabled(false)
	EventBus.reward_pick_requested.emit(card.get("id", &""), card.get("kind", &""), card.get("next_level", 0))


func _on_reward_picked(card_id: StringName, _slot_kind: StringName, _new_level: int) -> void:
	if not _showing:
		# A pick made elsewhere (empty pool): the cards follow the new count.
		_ask_if_waiting.call_deferred()
		return
	if _picking < 0:
		# The open offer was answered without a click here (tests, tools): the cards go down.
		_drop_all()
		return
	var i := _picking
	var card: Dictionary = _offer[i] if i < _offer.size() else {}
	if card.get("id", &"") != card_id:
		push_warning("RewardTray: picked %s while %s was clicked" % [card_id, card.get("id", &"")])
	_fly_away(i, card)
	for j in CARDS:
		if j != i and _holders[j].visible:
			_holders[j].hide()


## The picked card shrinks into its target and the target flashes; then the next pick comes up.
func _fly_away(i: int, card: Dictionary) -> void:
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
		tween.tween_property(holder, "rotation_degrees", 0.0, fly_time)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time * 0.4).set_delay(fly_time * 0.6)
		tween.chain().tween_callback(_flash.bind(target))
	else:
		tween.tween_property(holder, "position:y", holder.position.y - 80.0, fly_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time)
	tween.chain().tween_callback(_finish_pick.bind(i))


## The slot cell for an active card or merge, the avatar for the rest.
func _target_of(card: Dictionary) -> Control:
	var slot := int(card.get("slot_number", 0)) - 1
	if slot < 0:
		slot = _slot_of(card)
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


func _finish_pick(_i: int) -> void:
	_drop_all()


func _set_enabled(value: bool) -> void:
	for card in _cards:
		if card.visible:
			card.disabled = not value


## A new tween for this holder on one channel (move or flip); the one that channel was running
## stops. Real time, also while paused.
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
	for tween: Tween in _tweens.values():
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()
	_showing = false
	_asked = false
	_picking = -1
	_pending = 0
	_offer = []
	for i in _holders.size():
		_holders[i].hide()
		_holders[i].scale = Vector2.ONE
		_holders[i].modulate = Color.WHITE
		_cards[i].reset_merge()
	_choosing = false
	tab.disabled = false
	tray.hide()
	_toggle(false)
	_layout()
