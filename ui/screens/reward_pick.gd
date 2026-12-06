class_name RewardTray
extends Control
## The reward cards of the continuous run: while a pick is pending, three cards sit at the bottom
## centre of the HUD, half out of the screen, tilted a little. They come up face down and flip one
## by one; the card under the mouse rises in full. A click picks it: an active card flies into its
## skill slot ("Active · slot N"), a passive or stat card into the avatar, and the other two drop
## away. With more picks pending, the next three come up at once. There is no Skip and no time
## limit, and the game never pauses for them.
## While the game is paused (Pause, boss intro) the cards are read-only. They stay usable in the
## Hazard Trial room. Talks to RewardService through EventBus only.

const CARD_SCENE := preload("res://ui/screens/reward_card.tscn")
const PATTERN_SHADER := preload("res://art/shaders/card_pattern.gdshader")
const BACK_LOOK: CardLook = preload("res://art/cards/looks/back.tres")
const ACTIVE := &"ACTIVE"
const MERGE := &"MERGE"
const CARDS := 3

## Same pool as RewardService, to read merge recipes' ingredient slots.
@export var pool: RewardPool
## The HUD's active skill row (its children are the slots, in order) and the avatar the passive
## and stat cards fly into. Set on the HUD instance; without them the card just fades out.
@export var active_slots: Control
@export var avatar: Control
@export_group("Layout")
## On a 1920 x 1080 screen: card size, gap between card centres, how much of a card shows when it
## waits and its tilt left to right.
@export var card_size := Vector2(300, 420)
@export var spacing := 260.0
@export var peek := 270.0
@export var tilts: Array[float] = [-3.0, 0.0, 3.0]
@export_group("Motion")
## Real seconds; the speed buttons and Pause never change them.
@export var rise_time := 0.28
@export var rise_stagger := 0.07
@export var flip_half_time := 0.12
@export var flip_stagger := 0.14
@export var hover_time := 0.14
@export var fly_time := 0.38
@export var drop_time := 0.22
@export var flash_time := 0.35

var _holders: Array[Control] = []
var _cards: Array[RewardCard] = []
var _backs: Array[Control] = []
var _offer: Array = []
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
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in CARDS:
		_build_holder(i)
	resized.connect(_place_hidden)
	_place_hidden()
	EventBus.run_started.connect(_reset)
	EventBus.run_ended.connect(_reset.unbind(2))
	EventBus.xp_changed.connect(_on_xp_changed)
	EventBus.reward_offered.connect(_on_reward_offered)
	EventBus.reward_picked.connect(_on_reward_picked)
	EventBus.skill_slots_changed.connect(_on_slots_changed)
	# While the commander is down only the revive buff is picked; the cards wait.
	EventBus.commander_died.connect(hide)
	EventBus.commander_revived.connect(show)
	EventBus.run_started.connect(show)


func _process(_delta: float) -> void:
	var paused := TimeManager.is_paused or get_tree().paused
	if paused != _paused:
		_paused = paused
		_set_enabled(not paused and _picking < 0)


## True while the three cards are up.
func is_showing() -> bool:
	return _showing


## The cards on screen now, for tests.
func get_cards() -> Array[RewardCard]:
	return _cards


func _build_holder(i: int) -> void:
	var holder := Control.new()
	holder.name = "Card%d" % i
	holder.size = card_size
	holder.pivot_offset = Vector2(card_size.x * 0.5, card_size.y)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = false
	add_child(holder)
	var card := CARD_SCENE.instantiate() as RewardCard
	card.focus_mode = Control.FOCUS_NONE
	holder.add_child(card)
	card.custom_minimum_size = Vector2.ZERO
	card.size = card_size
	card.mouse_entered.connect(_on_hover.bind(i, true))
	card.mouse_exited.connect(_on_hover.bind(i, false))
	card.choosing.connect(_on_choosing.bind(i))
	card.chosen.connect(_on_chosen.bind(i))
	var back := _make_back()
	holder.add_child(back)
	_holders.append(holder)
	_cards.append(card)
	_backs.append(back)


## The card back of the wave deck: wood, gold border and the lattice with a medallion.
func _make_back() -> Control:
	var box := StyleBoxFlat.new()
	box.bg_color = BACK_LOOK.paper
	box.border_color = BACK_LOOK.border
	box.set_border_width_all(7)
	box.set_corner_radius_all(14)
	var panel := Panel.new()
	panel.add_theme_stylebox_override(&"panel", box)
	panel.size = card_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = PATTERN_SHADER
	material.set_shader_parameter(&"kind", 3)
	material.set_shader_parameter(&"card_size", card_size)
	material.set_shader_parameter(&"line_color", BACK_LOOK.lines)
	material.set_shader_parameter(&"accent_color", BACK_LOOK.accent)
	var pattern := ColorRect.new()
	pattern.material = material
	pattern.size = card_size
	pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(pattern)
	return panel


func _card_x(i: int) -> float:
	return size.x * 0.5 + (i - 1) * spacing - card_size.x * 0.5


func _peek_y() -> float:
	return size.y - peek


func _raised_y() -> float:
	return size.y - card_size.y


func _hidden_y() -> float:
	return size.y + 24.0


func _place_hidden() -> void:
	for i in _holders.size():
		var holder := _holders[i]
		holder.position = Vector2(_card_x(i), _peek_y() if holder.visible else _hidden_y())
		holder.rotation_degrees = tilts[i] if i < tilts.size() else 0.0


func _on_xp_changed(_xp: float, _level: int, _to_next: float, pending_picks: int) -> void:
	_pending = pending_picks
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
		return
	_offer = cards
	_showing = true
	_picking = -1
	for i in CARDS:
		var holder := _holders[i]
		var card := _cards[i]
		if i >= cards.size():
			holder.visible = false
			continue
		var data: Dictionary = cards[i].duplicate()
		var slot := _slot_of(data)
		if slot >= 0:
			data["slot_number"] = slot + 1
		card.show_card(data)
		card.disabled = true
		holder.visible = true
		holder.scale = Vector2.ONE
		holder.modulate = Color.WHITE
		holder.z_index = 0
		holder.position = Vector2(_card_x(i), _hidden_y())
		holder.rotation_degrees = tilts[i] if i < tilts.size() else 0.0
		_backs[i].visible = true
		card.visible = false
		var rise := _tween_for(holder, &"move")
		rise.tween_interval(i * rise_stagger)
		rise.tween_property(holder, "position:y", _peek_y(), rise_time) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# Face down until all three are up, then each card turns in turn. A tween of its own, so a
		# hover meanwhile cannot stop a flip half way.
		var flip := _tween_for(holder, &"flip")
		flip.tween_interval((CARDS - 1) * rise_stagger + rise_time + i * flip_stagger)
		flip.tween_property(holder, "scale:x", 0.0, flip_half_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		flip.tween_callback(_turn_face_up.bind(i))
		flip.tween_property(holder, "scale:x", 1.0, flip_half_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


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
		_cards[i].disabled = _paused or not _cards[i].visible


## Every card drops away and nothing is shown; then the next pending pick, if any, comes up.
func _drop_all() -> void:
	for i in CARDS:
		_cards[i].reset_merge()
		if _holders[i].visible:
			var tween := _tween_for(_holders[i], &"move")
			tween.tween_property(_holders[i], "position:y", _hidden_y(), drop_time) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			tween.tween_callback(_holders[i].hide)
	_showing = false
	_picking = -1
	_offer = []
	_ask_if_waiting.call_deferred()


func _turn_face_up(i: int) -> void:
	_backs[i].visible = false
	_cards[i].visible = true
	_cards[i].disabled = _paused or _picking >= 0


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


func _on_hover(i: int, entered: bool) -> void:
	if not _showing or _picking >= 0 or not _cards[i].visible:
		return
	var tween := _tween_for(_holders[i], &"move")
	tween.tween_property(_holders[i], "position:y", _raised_y() if entered else _peek_y(), hover_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_holders[i].z_index = 1 if entered else 0


## The first press locks the other cards, also while a merge card plays its effect.
func _on_choosing(_card: Dictionary, i: int) -> void:
	for j in CARDS:
		if j != i:
			_cards[j].disabled = true


func _on_chosen(card: Dictionary, i: int) -> void:
	if not _showing or _picking >= 0 or _paused:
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
			var tween := _tween_for(_holders[j], &"move")
			tween.tween_property(_holders[j], "position:y", _hidden_y(), drop_time) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			tween.tween_callback(_holders[j].hide)


## The picked card shrinks into its target and the target flashes; then the next pick comes up.
func _fly_away(i: int, card: Dictionary) -> void:
	var holder := _holders[i]
	var target := _target_of(card)
	holder.z_index = 2
	_tween_for(holder, &"flip").kill()
	holder.scale = Vector2.ONE
	var tween := _tween_for(holder, &"move")
	tween.set_parallel()
	if target != null and target.is_visible_in_tree():
		var centre := target.get_global_rect().get_center()
		var to := centre - holder.pivot_offset
		tween.tween_property(holder, "global_position", to, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(holder, "scale", Vector2.ONE * 0.18, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(holder, "rotation_degrees", 0.0, fly_time)
		tween.tween_property(holder, "modulate:a", 0.0, fly_time * 0.4).set_delay(fly_time * 0.6)
		tween.chain().tween_callback(_flash.bind(target))
	else:
		tween.tween_property(holder, "position:y", _raised_y() - 80.0, fly_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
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


func _finish_pick(i: int) -> void:
	_holders[i].hide()
	_holders[i].modulate = Color.WHITE
	_holders[i].scale = Vector2.ONE
	_holders[i].z_index = 0
	_place_hidden()
	_showing = false
	_picking = -1
	_offer = []
	_ask_if_waiting()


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
	_place_hidden()
