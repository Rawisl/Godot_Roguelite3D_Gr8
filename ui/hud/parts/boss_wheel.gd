class_name BossWheelScreen
extends CanvasLayer
## The skill wheel after a boss (EventBus.boss_wheel_opened): a strip of skill cards runs past an iron
## tongue, fast at first and slower and slower, and stops on the card the run was given, which then rises out
## of the strip. The card is known, paid and saved before the wheel turns; the strip only shows it.
## The game is frozen all the while. The button (or Esc) skips the turning. At the next press the card of a skill with a
## slot to go to turns into its round icon and flies there. With every slot taken the wheel goes and BossWheelSwap asks which held skill to give up for it.
## Then boss_wheel_closed says which slot it was and lets the game go on.
## Everything on the screen follows one clock (show_at), which stands while the pause menu is open.

const CARD_SCENE := preload("res://ui/hud/parts/boss_wheel_card.tscn")
const POOL: RewardPool = preload("res://data/config/reward_pool.tres")
## Longest step of the clock, so a slow frame does not swallow a piece of the turn.
const MAX_STEP := 0.05

@export_group("Turn")
## Seconds the screen takes to come in; the strip is already running then.
@export var intro_time := 0.45
## Where the sign hangs, from the top of the screen.
@export var sign_top := 54.0
@export var spin_time := 6.6
## Cards that pass before the wheel stops, and how hard it slows down (1 = not at all).
@export var spin_cards := 42
@export var spin_power := 3.0
## The wheel stops anywhere on the card up to this share of it from its middle, then the card slides to the
## middle in settle_time.
@export_range(0.0, 0.46) var stop_spread := 0.4
@export var settle_time := 0.45
@export_group("Cards")
@export var card_size := Vector2(236, 300)
@export var card_gap := 16.0
## Size and light of the card under the tongue, and of the ones a card away or farther.
@export var near_scale := 1.07
@export var far_scale := 0.93
@export var far_light := 0.66
## Light of the strip behind the won card.
@export var past_light := 0.28
@export_group("Tongue")
## How far a card pushes the tongue aside (radians), over which last share of the way to the next card, and
## how fast it swings back.
@export var push_angle := 0.42
@export var push_share := 0.16
@export var push_return := 15.0
@export_group("Won card")
@export var reveal_time := 0.55
@export var won_scale := 1.5
## Radians a second the light behind it turns.
@export var ray_turn := 0.22
## Seconds the screen takes to go. A card with a slot to go to first draws together into a round icon, then flies.
@export var leave_time := 0.45
@export var round_time := 0.45
@export var fly_time := 0.42
## Seconds after the card came up before a key closes the screen, so a key still held from the fight does not.
@export var key_guard := 0.4

## The row of skill cells of the HUD: the card flies there, and the held skills come from it.
@export var active_slots: Control

## Seconds since the wheel opened.
var moment := 0.0

var _cards: Array[StringName] = []
var _result: Dictionary = {}
var _strip: Array[StringName] = []
var _won_index := 0
var _start_index := 0
var _stop_offset := 0.0
var _tiles: Array[BossWheelCard] = []
var _passed := 0
var _push := 0.0
var _still := false
var _leaving := -1.0
## The active slot the won skill goes into, -1 for none.
var _slot := -1
var _revealed := false
var _skills: Dictionary[StringName, SkillData] = {}

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _wheel: Control = %Wheel
@onready var _sign: Control = %Sign
@onready var _board: Control = %Board
@onready var _window: Control = %Window
@onready var _tongue: BossWheelPointer = %Tongue
@onready var _line: Control = %Line
@onready var _rays: BossWheelRays = %Rays
@onready var _won: ChestResultCard = %Won
@onready var _swap: BossWheelSwap = %Swap
@onready var _orb: BossWheelOrb = %Orb
@onready var _notes: Control = %Notes
@onready var _slot_note: Label = %SlotNote
@onready var _deck_note: Label = %DeckNote
@onready var _skip: Button = %Skip
@onready var _go_on: Button = %GoOn


func _ready() -> void:
	visible = false
	set_process(false)
	for data in POOL.skills:
		if data != null:
			_skills[data.id] = data
	_skip.pressed.connect(skip)
	_go_on.pressed.connect(leave)
	_swap.closed.connect(_on_swap_closed)
	EventBus.boss_wheel_opened.connect(open)


func is_open() -> bool:
	return visible


## True once the won card is up and the screen waits to be closed.
func is_done() -> bool:
	return visible and _leaving < 0.0 and moment >= _done_from()


## Every slot is taken: the player may give one up for the won skill.
func is_swap() -> bool:
	return not _result.get("held", []).is_empty()


func open(cards: Array[StringName], result: Dictionary) -> void:
	_cards = cards
	_result = result
	_still = GameState.get_setting(&"reduced_motion", false) == true
	_leaving = -1.0
	_slot = -1
	_revealed = false
	_push = 0.0
	_root.modulate.a = 1.0
	_wheel.modulate.a = 1.0
	_wheel.visible = true
	_orb.visible = false
	_go_on.disabled = false
	visible = true
	_build_tiles()
	var half := ceili(_tiles.size() * 0.5) + 1
	_start_index = half
	_won_index = half + spin_cards
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_strip = make_strip(cards, result["card"], _won_index, _won_index + half + 1, rng, result.get("shown", PackedFloat32Array()))
	_stop_offset = rng.randf_range(-stop_spread, stop_spread)
	_passed = _start_index
	_fill_won_card()
	_skip.visible = true
	_go_on.visible = false
	set_process(true)
	AudioManager.play(&"sign_chain")
	show_at(_reveal_from() if _still else 0.0)


## The cards of the strip, never one twice in a row, with the won card at won_index. What lies beside it says nothing
## about the draw. shown is the weight of each tier (C, B, A, S) in the strip, and the cards of one tier come as often
## as each other; without it every card does.
static func make_strip(cards: Array[StringName], won: StringName, won_index: int, length: int,
		rng: RandomNumberGenerator, shown := PackedFloat32Array()) -> Array[StringName]:
	var groups: Dictionary[int, Array] = {}
	for card in cards:
		var tier := 0 if shown.is_empty() else SkillCard.tier_of(card)
		if not shown.is_empty() and shown[tier] <= 0.0:
			continue
		if not groups.has(tier):
			groups[tier] = []
		groups[tier].append(card)
	var bags: Dictionary[int, Array] = {}
	var strip: Array[StringName] = []
	while strip.size() < length:
		if strip.size() == won_index:
			strip.append(won)
			continue
		var barred: Array[StringName] = []
		if not strip.is_empty():
			barred.append(strip[-1])
		if strip.size() == won_index - 1:
			barred.append(won)
		# The tiers that have a card for this place, and one of them by its weight.
		var open: Array[int] = []
		var total := 0.0
		for tier in groups:
			if groups[tier].any(func(card: StringName) -> bool: return not card in barred):
				open.append(tier)
				total += 1.0 if shown.is_empty() else shown[tier]
		if open.is_empty():
			strip.append(cards[rng.randi_range(0, cards.size() - 1)])
			continue
		var roll := rng.randf() * total
		var tier := open[-1]
		for some in open:
			roll -= 1.0 if shown.is_empty() else shown[some]
			if roll < 0.0:
				tier = some
				break
		strip.append(_take_from_bag(groups[tier], bags, tier, barred, rng))
	return strip


## The next card of the tier's shuffled bag that may lie here. The bag is filled again once it has none.
static func _take_from_bag(group: Array, bags: Dictionary[int, Array], tier: int, barred: Array[StringName],
		rng: RandomNumberGenerator) -> StringName:
	while true:
		var bag: Array = bags.get(tier, [])
		for i in bag.size():
			if not bag[i] in barred:
				return bag.pop_at(i)
		bag = group.duplicate()
		for i in range(bag.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swapped: StringName = bag[i]
			bag[i] = bag[j]
			bag[j] = swapped
		bags[tier] = bag
	return &""


## Straight to the card the wheel stops on.
func skip() -> void:
	if visible and _leaving < 0.0 and moment < _reveal_from():
		moment = _reveal_from()
		show_at(moment)


## The button: the skill goes to the slot that is open for it, or the held skills come up to give one of them up.
func leave() -> void:
	if not is_done():
		return
	_slot = _result.get("slot", -1)
	_leaving = 0.0
	_go_on.disabled = true
	if _flies():
		_orb.open(_won.get_global_rect(), _won.icon_rect(), _result["card"], _skills.get(SkillCard.skill_of(_result["card"])))
	AudioManager.play(&"menu_select")


func _process(delta: float) -> void:
	if TimeManager.is_paused_besides(TimeManager.REASON_BOSS_WHEEL):
		return
	delta = minf(delta / maxf(Engine.time_scale, 0.001), MAX_STEP)
	if _swap.visible:
		_swap.step(delta)
		return
	if _leaving >= 0.0:
		_leaving += delta
		_show_leaving(_leaving)
		if _leaving < _leave_length():
			return
		if is_swap():
			_ask()
		else:
			_close()
		return
	_push *= exp(-push_return * delta)
	if not _still:
		_rays.rotation += ray_turn * delta
	show_at(moment + delta)


## Runs before the pause menu's key: Esc skips the turn, then Esc, Enter or the pad's button goes on.
func _input(event: InputEvent) -> void:
	if not visible or event.is_echo() or ScreenManager.has_dialog() \
			or TimeManager.is_paused_besides(TimeManager.REASON_BOSS_WHEEL):
		return
	var back := event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")
	if not back and not event.is_action_pressed(&"ui_accept"):
		return
	if _swap.visible:
		if _swap.press_key(back):
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if moment >= _done_from() + key_guard:
		leave()
	elif back:
		skip()


## The wheel is gone, the game still stands: the held skills come to the middle.
func _ask() -> void:
	_wheel.visible = false
	var held: Array[StringName] = []
	held.assign(_result["held"])
	_swap.open(held, _result["card"], _skills, active_slots, _still)


func _on_swap_closed(slot: int) -> void:
	_slot = slot
	_close()


## Closes the screen at once, with the won skill in that slot (-1: not taken). For the bot, which does not watch it.
func close_with(slot: int) -> void:
	_slot = slot
	_close()


func _close() -> void:
	visible = false
	set_process(false)
	EventBus.boss_wheel_closed.emit(_slot)


## The whole screen as it is this many seconds after the wheel opened.
func show_at(new_moment: float) -> void:
	moment = new_moment
	_show_intro()
	_show_strip()
	_show_won()


func _spin_from() -> float:
	return intro_time * 0.3


func _settle_from() -> float:
	return _spin_from() + spin_time


func _reveal_from() -> float:
	return _settle_from() + settle_time + 0.1


func _done_from() -> float:
	return _reveal_from() + reveal_time


## The card under the tongue, in cards from the start of the strip: 3.5 is the edge between cards 3 and 4.
func strip_position() -> float:
	var spin := clampf((moment - _spin_from()) / spin_time, 0.0, 1.0)
	var stop := _won_index + _stop_offset
	var at := lerpf(_start_index, stop, 1.0 - pow(1.0 - spin, spin_power))
	if moment > _settle_from():
		at = lerpf(stop, _won_index, smoothstep(0.0, 1.0, (moment - _settle_from()) / settle_time))
	return at


func _show_intro() -> void:
	var share := 1.0 if _still else clampf(moment / intro_time, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - share, 3.0)
	_dim.modulate.a = eased
	_sign.position.y = lerpf(-_sign.size.y - 60.0, sign_top, eased)
	_board.pivot_offset = _board.size * 0.5
	_board.scale = Vector2.ONE * lerpf(0.9, 1.0, eased)
	_board.modulate.a = eased


func _show_strip() -> void:
	var at := strip_position()
	var edge := floori(at + 0.5)
	if edge > _passed:
		_passed = edge
		if moment < _settle_from():
			_push = push_angle
			AudioManager.play(&"film_tick")
	# The next card presses on the tongue before it lets go.
	var ahead := at + 0.5 - floorf(at + 0.5)
	var pressed := smoothstep(1.0 - push_share, 1.0, ahead) * push_angle if moment < _settle_from() else 0.0
	_tongue.rotation = 0.0 if _still else maxf(_push, pressed)
	var up := _won_share()
	var middle := _window.size * 0.5
	var pitch := card_size.x + card_gap
	var first := floori(at) - floori((_tiles.size() - 1) * 0.5)
	for i in _tiles.size():
		# Each tile keeps a card from one edge to the other, then takes the next one that comes in.
		var index := first + i
		var tile := _tiles[posmod(index, _tiles.size())]
		var shown := index >= 0 and index < _strip.size()
		tile.visible = shown and not (index == _won_index and up > 0.0)
		if not shown:
			continue
		tile.show_card(_strip[index], _skills.get(SkillCard.skill_of(_strip[index])))
		tile.size = card_size
		var near := clampf(1.0 - absf(index - at), 0.0, 1.0)
		tile.scale = Vector2.ONE * lerpf(far_scale, near_scale, near)
		tile.position = middle + Vector2((index - at) * pitch, 0.0) - card_size * 0.5
		tile.set_light(lerpf(lerpf(far_light, 1.0, near), past_light, up))
	_line.modulate.a = 1.0 - up


## How far the won card is up, 0 to 1.
func _won_share() -> float:
	return clampf((moment - _reveal_from()) / reveal_time, 0.0, 1.0)


func _show_won() -> void:
	var up := _won_share()
	var shown := up > 0.0
	if shown and not _revealed:
		_revealed = true
		_skip.visible = false
		AudioManager.play(&"plank_impact")
	_won.visible = shown
	_rays.visible = shown
	_notes.visible = shown
	if not shown:
		return
	var grown := 1.0 if _still else _overshoot(up)
	_won.scale = Vector2.ONE * lerpf(near_scale, won_scale, grown)
	_place_won(Vector2.ZERO)
	_won.modulate.a = 1.0
	_rays.scale = Vector2.ONE * lerpf(0.4, 1.0, grown)
	_rays.modulate.a = up
	_notes.modulate.a = smoothstep(0.5, 1.0, up)
	if moment >= _done_from() and not _go_on.visible:
		_go_on.visible = true
		_go_on.grab_focus()


## The middle of the won card, from the middle of the strip.
func _place_won(from_middle: Vector2) -> void:
	# Its words were laid out before it had its width: back to the height they need now.
	_won.reset_size()
	_won.pivot_offset = _won.size * 0.5
	_won.position = _won.get_parent_control().size * 0.5 + from_middle - _won.size * 0.5


## 0 to 1 with a swing past the end, as a card that pops up.
func _overshoot(share: float) -> float:
	var back := 1.70158
	var left := share - 1.0
	return 1.0 + (back + 1.0) * left * left * left + back * left * left


## The won skill has a slot of the HUD to go to.
func _flies() -> bool:
	return not _still and active_slots != null and _slot >= 0 and _slot < active_slots.get_child_count()


func _leave_length() -> float:
	return round_time + fly_time if _flies() else leave_time


## The screen this many seconds after the last press.
func _show_leaving(at: float) -> void:
	if not _flies():
		var share := clampf(at / leave_time, 0.0, 1.0)
		(_wheel if is_swap() else _root).modulate.a = 1.0 - share
		return
	_wheel.modulate.a = 1.0 - clampf(at / (round_time * 0.7), 0.0, 1.0)
	if at < round_time:
		_orb.draw_together(at / round_time)
		return
	var flown := clampf((at - round_time) / fly_time, 0.0, 1.0)
	_orb.fly((active_slots.get_child(_slot) as Control).get_global_rect(), flown)
	_dim.modulate.a = 1.0 - flown


func _fill_won_card() -> void:
	var card_id: StringName = _result["card"]
	_won.show_result(_result, _skills.get(SkillCard.skill_of(card_id)))
	_won.reveal_now()
	_rays.colour = TierRing.color(SkillCard.tier_of(card_id))
	_rays.rotation = 0.0
	_slot_note.text = _slot_text()
	_slot_note.visible = _slot_note.text != ""
	_deck_note.visible = _result.get("joined_deck", false) or not _result.get("in_deck", true)
	_deck_note.text = tr(&"wheel.deck_joined") if _result.get("in_deck", true) \
			else UiFormat.tr_fmt(&"wheel.deck_full", {"max": SkillCollection.CONFIG.pool_max})


## What becomes of the won skill in the run.
func _slot_text() -> StringName:
	if _result.get("slot", -1) >= 0:
		return &"wheel.better" if _result.get("has_skill", false) else &"wheel.free_slot"
	return &"wheel.held" if _result.get("has_skill", false) else &""


## Enough tiles for the width of the window and one more on each side; the same ones are used again and again.
func _build_tiles() -> void:
	var needed := ceili(_window.size.x / (card_size.x + card_gap)) + 3
	while _tiles.size() < needed:
		var tile := CARD_SCENE.instantiate() as BossWheelCard
		_window.add_child(tile)
		_window.move_child(tile, _tiles.size())
		tile.pivot_offset = card_size * 0.5
		_tiles.append(tile)
