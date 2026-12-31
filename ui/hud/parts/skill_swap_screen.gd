class_name SkillSwapScreen
extends CanvasLayer
## How a bought skill gets into its slot while the game goes on. With a free slot the card draws together into its round
## icon and flies there (BossWheelOrb). With none the held skills jump to the middle of the screen
## (BossWheelSwap), dark behind them, and a press on one gives it up. The one under the pointer swells, and now one, now
## another says "pick me" in a speech bubble. The game runs a little slower meanwhile, whatever speed the player chose.
## Lies above the HUD; the drawer of the cards (RewardTray) drives it.

## The choice is over. slot is the one given up, -1 for none.
signal closed(slot: int)
## The icon of a bought skill has reached its slot.
signal landed

## Longest step of the clock, so a slow frame does not jump over a part.
const MAX_STEP := 0.05
## Its hold on the speed of the game (TimeManager.hold_speed).
const SLOW_HOLD := &"skill_swap"

## Seconds the card takes to become a circle, and the circle to its slot: shorter than after the wheel, the fight goes on.
@export var round_time := 0.22
@export var fly_time := 0.36
@export_group("Choice")
## Speed of the game while a skill is asked for.
@export var game_speed := 0.75
## Seconds the skill under the pointer takes to swell and go back, and how large it gets.
@export var swell_time := 0.8
@export var swell := 1.2
## Fastest a skill changes its size, in sizes a second.
@export var swell_speed := 2.0
## Seconds the bubble shows, and seconds until it shows at another skill.
@export var bubble_time := 1.0
@export var bubble_rest := 1.0
## Where the point of the bubble touches the skill, from the middle of its icon at its own size.
@export var bubble_at := Vector2(64, -74)

var _to: Control
## Seconds since the card left, -1 while none flies.
var _flown := -1.0
var _still := false
## The skill under the pointer, -1 for none, for how long, and the size each skill has now.
var _hovered := -1
var _hover_time := 0.0
var _sizes: Array[float] = []
## The skill with the bubble, and the seconds since it came there.
var _speaker := 0
var _spoken := 0.0

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _swap: BossWheelSwap = %Swap
@onready var _bubble: SkillPickBubble = %Bubble
@onready var _orb: BossWheelOrb = %Orb


func _ready() -> void:
	visible = false
	set_process(false)
	_swap.closed.connect(_on_swap_closed)
	for choice in _swap.choices():
		# It swells here instead (_swell_hovered).
		choice.lit_scale = 1.0


func _exit_tree() -> void:
	TimeManager.release_speed(SLOW_HOLD)


func is_asking() -> bool:
	return _swap != null and _swap.visible


## Asks which of the held cards goes for the won one. row has their cells on the HUD; still leaves out the moves
## (reduced motion).
func ask(held: Array[StringName], won: StringName, skills: Dictionary[StringName, SkillData], row: Control, still: bool) -> void:
	shut()
	_still = still
	visible = true
	TimeManager.hold_speed(SLOW_HOLD, game_speed)
	_dim.visible = true
	_swap.open(held, won, skills, row, still)
	_show_waiting(0.0)
	set_process(true)


## The held skills to choose from, while they are up.
func choices() -> Array[BossWheelChoice]:
	var none: Array[BossWheelChoice] = []
	return _swap.choices().filter(func(choice: BossWheelChoice) -> bool: return choice.visible) if is_asking() else none


func choose(slot: int) -> void:
	_swap.choose(slot)


## Drops the choice at once, also while a chosen skill still turns over.
func cancel() -> void:
	if is_asking():
		_on_swap_closed(-1)


## Sends the icon of a card to its cell. card and picture are where the card and the icon on it are on the screen.
func fly(card: Rect2, picture: Rect2, card_id: StringName, data: SkillData, to: Control) -> void:
	_to = to
	_flown = 0.0
	visible = true
	_orb.open(card, picture, card_id, data)
	set_process(true)


## Takes everything away at once, with no signal.
func shut() -> void:
	if is_asking():
		_swap.drop()
	TimeManager.release_speed(SLOW_HOLD)
	_flown = -1.0
	_orb.visible = false
	_bubble.visible = false
	_dim.visible = false
	_root.visible = true
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	delta = minf(TimeManager.real_seconds(delta), MAX_STEP)
	if _flown >= 0.0:
		_step_flight(delta)
	elif is_asking():
		# What stops the game has the screen for itself.
		_root.visible = not TimeManager.is_paused
		if _root.visible:
			_swap.step(delta)
			_show_waiting(delta)


## Runs before the pause menu's key: Esc drops the choice.
func _input(event: InputEvent) -> void:
	if not is_asking() or event.is_echo() or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		choose(-1)


## Once all are up and until one is chosen: the skill under the pointer swells and goes back, again and again, and the
## bubble shows at one skill, is gone for a while and shows at another.
func _show_waiting(delta: float) -> void:
	var shown := choices()
	if not _swap.is_waiting() or shown.is_empty():
		_bubble.visible = false
		if not _swap.is_leaving():
			_hovered = -1
			_sizes.assign(shown.map(func(_choice: BossWheelChoice) -> float: return 1.0))
			for choice in shown:
				choice.swell(1.0)
			_speaker = randi() % maxi(shown.size(), 1)
			_spoken = 0.0
		return
	_swell_hovered(shown, delta)
	_spoken += delta
	if _spoken >= bubble_time + bubble_rest:
		_spoken = 0.0
		if shown.size() > 1:
			_speaker = (_speaker + 1 + randi() % (shown.size() - 1)) % shown.size()
	_bubble.visible = _spoken < bubble_time
	_bubble.point_at(shown[_speaker].icon_centre() + bubble_at * _sizes[_speaker])


func _swell_hovered(shown: Array[BossWheelChoice], delta: float) -> void:
	var hovered := -1
	for i in shown.size():
		# On a phone the pointer is only where the last finger was.
		if shown[i].is_hovered() and not PhoneInput.enabled:
			hovered = i
	_hover_time = _hover_time + delta if hovered == _hovered else 0.0
	_hovered = hovered
	var large := 1.0 if _still else lerpf(1.0, swell, 0.5 - 0.5 * cos(TAU * _hover_time / swell_time))
	for i in shown.size():
		_sizes[i] = move_toward(_sizes[i], large if i == hovered else 1.0, swell_speed * delta)
		shown[i].swell(_sizes[i])


func _step_flight(delta: float) -> void:
	_flown += delta
	if _flown < round_time:
		_orb.draw_together(_flown / round_time)
		return
	if is_instance_valid(_to):
		_orb.fly(_to.get_global_rect(), clampf((_flown - round_time) / fly_time, 0.0, 1.0))
	if _flown >= round_time + fly_time:
		shut()
		landed.emit()


func _on_swap_closed(slot: int) -> void:
	shut()
	closed.emit(slot)
