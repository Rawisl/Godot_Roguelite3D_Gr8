class_name RisenCards
extends Control
## The cards of the set risen out of the shut drawer, for a quick buy: they come up, spin, shine and stand where
## one can be clicked, then sink back by themselves or at a click beside them. For the first moment they stand they
## take no click, so a click meant for the fight buys nothing. The game is slow from the first move until they leave.
## In the lessons they only show themselves (guided): no slow game, nothing to click.
## The clock is real time that stops with the pause menu; show_at draws any moment of it.

signal chosen(card: Dictionary, index: int)

const CARD_SCENE := preload("res://ui/screens/reward_card.tscn")
## Name of the hold on the game speed.
const SPEED_HOLD := &"RISEN_CARDS"
const BAND_START := -160.0

@export_group("Coming up")
@export var rise_time := 0.18
@export var turns := 2
@export var turn_time := 0.5
## Seconds between two cards.
@export var stagger := 0.1
@export var sink_time := 0.18
@export_group("Standing")
## Seconds they stand before they sink back, and how many of those take no click, neither on them nor beside them.
@export var stay_time := 5.0
@export var lock_time := 1.0
## Seconds they stand in a lesson.
@export var guided_stay_time := 1.5
## Most the game speed may be while they are out; 1 is the normal speed.
@export_range(0.05, 1.0) var game_speed := 0.3
@export_group("Look")
## A card brightens to this as it spins, and is back to its own colours shine_time after, while the band sweeps
## across it.
@export var shine := Color(1.7, 1.55, 1.2)
@export var shine_band := Color(1, 0.96, 0.82, 0.6)
@export var shine_time := 0.35

## Holds the clock, as while the player chooses which held skill to give up.
var held := false
## Real seconds since they started to rise.
var moment := 0.0

var _guided := false
var _still := false
var _zoom := 1.0
var _card_size := Vector2.ZERO
var _sink_from := INF
## Per card: its place in the set, the box that is moved, the card in it, the light band and where the box stands.
var _outs: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)


func _exit_tree() -> void:
	TimeManager.release_speed(SPEED_HOLD)


## Brings up the cards of the set at indices. places are where their boxes stand on this control (top left
## corner), card_size the size of a card and zoom how large it shows. still shows them in place at once (reduced
## motion).
func rise(offer: Array, indices: Array[int], places: Array[Vector2], card_size: Vector2, zoom: float, guided: bool, still: bool) -> void:
	clear()
	_card_size = card_size
	_guided = guided
	_still = still
	_zoom = zoom
	for i in indices.size():
		_outs.append(_make_card(offer[indices[i]], indices[i], places[i]))
	if not guided:
		TimeManager.hold_speed(SPEED_HOLD, game_speed)
	show_at(0.0)
	set_process(true)


## Sends the cards back down; the game takes its speed again at once.
func sink() -> void:
	if not is_out():
		return
	_sink_from = moment
	TimeManager.release_speed(SPEED_HOLD)
	_set_clickable()


## Takes the cards away at once, as when the drawer opens or the run ends.
func clear() -> void:
	for out in _outs:
		(out.box as Control).queue_free()
	_outs.clear()
	moment = 0.0
	held = false
	_sink_from = INF
	set_process(false)
	TimeManager.release_speed(SPEED_HOLD)


## Hands over the box of a card to whoever moves it from here on (and frees it), and sinks the others.
func take(index: int) -> Control:
	for out in _outs:
		if out.index == index:
			_outs.erase(out)
			_set_card_clickable(out, false)
			sink()
			return out.box
	return null


func is_guided() -> bool:
	return _guided


## The cards are up or on their way, and not leaving yet.
func is_out() -> bool:
	return not _outs.is_empty() and _sink_from == INF


## All cards have come up and stopped turning.
func is_standing() -> bool:
	return is_out() and moment >= stand_from()


## A card can be clicked now.
func can_choose() -> bool:
	return not _guided and is_standing() and moment >= stand_from() + lock_time


## Moment at which the last card has stopped.
func stand_from() -> float:
	return 0.0 if _still else (_outs.size() - 1) * stagger + rise_time + turn_time


## A point of the screen beside every card.
func is_beside(point: Vector2) -> bool:
	return rects().all(func(rect: Rect2) -> bool: return not rect.has_point(point))


## Writes a card anew, as after a pick that was refused.
func show_card(index: int, card: Dictionary) -> void:
	for out in _outs:
		if out.index == index:
			(out.card as RewardCard).show_card(card)


func set_price(index: int, price: int, affordable: bool, disabled: bool) -> void:
	for out in _outs:
		if out.index == index:
			(out.card as RewardCard).set_price(price, affordable)
			(out.card as RewardCard).disabled = disabled


## Where the cards are now, on the screen; their turning does not narrow it.
func rects() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for out in _outs:
		var box := out.box as Control
		var shown := box.size * _zoom
		found.append(get_global_transform() * Rect2(box.position + box.size * 0.5 - shown * 0.5, shown))
	return found


func _process(delta: float) -> void:
	if held or (TimeManager.is_paused and not _guided):
		return
	show_at(moment + delta / maxf(Engine.time_scale, 0.001))
	if is_out() and moment >= stand_from() + (guided_stay_time if _guided else stay_time):
		sink()
	elif moment >= _sink_from + (0.0 if _still else sink_time):
		clear()


## Draws the cards as they are at a moment of the clock.
func show_at(new_moment: float) -> void:
	moment = new_moment
	for i in _outs.size():
		_place(_outs[i], moment - i * stagger)
	_set_clickable()


func _place(out: Dictionary, time: float) -> void:
	var box := out.box as Control
	var up := 1.0
	var turn := 1.0
	var fade := 1.0
	if not _still:
		up = _back_out(clampf(time / rise_time, 0.0, 1.0))
		if _sink_from < INF:
			var down := clampf((moment - _sink_from) / sink_time, 0.0, 1.0)
			up *= 1.0 - down * down
		turn = clampf((time - rise_time) / turn_time, 0.0, 1.0)
		fade = clampf((time - rise_time - turn_time) / shine_time, 0.0, 1.0)
	var stand: Vector2 = out.place
	box.position = Vector2(stand.x, lerpf(size.y + 8.0 - box.size.y * 0.5 * (1.0 - _zoom), stand.y, up))
	# The spin starts and ends slowly.
	var spun := 0.5 - 0.5 * cos(turn * PI)
	box.scale = Vector2(cos(spun * turns * TAU), 1.0) * _zoom
	box.modulate = Color.WHITE.lerp(shine, minf(turn * 2.0, 1.0) * (1.0 - fade))
	(out.band as Control).visible = fade > 0.0 and fade < 1.0
	(out.band as Control).position.x = lerpf(BAND_START, box.size.x + 120.0, fade)


func _make_card(data: Dictionary, index: int, place: Vector2) -> Dictionary:
	var box := Control.new()
	box.name = "Risen%d" % index
	box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(box)
	var card := CARD_SCENE.instantiate() as RewardCard
	card.focus_mode = FOCUS_NONE
	box.add_child(card)
	card.custom_minimum_size = Vector2.ZERO
	card.size = _card_size
	box.size = _card_size
	box.pivot_offset = box.size * 0.5
	card.show_card(data)
	card.set_price(int(data.get("price", 0)), true)
	card.chosen.connect(func(picked: Dictionary) -> void: chosen.emit(picked, index))
	# The box turns and scales round its middle.
	var out := {"index": index, "box": box, "card": card, "band": _make_band(card),
		"place": place - box.size * 0.5 * (1.0 - _zoom)}
	_set_card_clickable(out, false)
	return out


## A slanted light band that sweeps across the card as it stops.
func _make_band(card: Control) -> Control:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = MOUSE_FILTER_IGNORE
	clip.size = _card_size
	card.add_child(clip)
	var band := ColorRect.new()
	band.color = shine_band
	band.mouse_filter = MOUSE_FILTER_IGNORE
	band.size = Vector2(70, clip.size.y * 1.6)
	band.position = Vector2(BAND_START, -clip.size.y * 0.3)
	band.rotation = deg_to_rad(18)
	clip.add_child(band)
	return band


func _set_clickable() -> void:
	var on := can_choose()
	for out in _outs:
		_set_card_clickable(out, on)


## While it cannot be clicked, a click goes through to what is behind the card.
func _set_card_clickable(out: Dictionary, on: bool) -> void:
	var filter := MOUSE_FILTER_STOP if on else MOUSE_FILTER_IGNORE
	if (out.card as Control).mouse_filter != filter:
		(out.card as Control).mouse_filter = filter


## Overshoots a little before it settles at 1.
func _back_out(t: float) -> float:
	var back := t - 1.0
	return 1.0 + 2.2 * back * back * back + 1.2 * back * back
