class_name SkillSwapScreen
extends CanvasLayer
## How a bought skill gets into its slot, the same way as one the boss wheel gave (BossWheelSwap, BossWheelOrb). With a
## free slot the card draws together into its round icon and flies there while the game goes on. With none the game
## freezes, the held skills come to the middle of the screen and one of them can be given up.
## Lies above the HUD; the drawer of the cards (RewardTray) drives it.

## The choice is over and the game runs again. slot is the one given up, -1 for none.
signal closed(slot: int)
## The icon of a bought skill has reached its slot.
signal landed

## Longest step of the clock, so a slow frame does not jump over a part.
const MAX_STEP := 0.05

## Seconds the card takes to become a circle, and the circle to its slot: shorter than after the wheel, the fight goes on.
@export var round_time := 0.22
@export var fly_time := 0.36
@export var dim_time := 0.2
## From the middle of the icon a hand points at in the lesson to its fingertip.
@export var hand_drop := 24.0

var _to: Control
## Seconds since the card left, -1 while none flies.
var _flown := -1.0
var _teaches := false
var _hand: HandPointer

@onready var _dim: ColorRect = %Dim
@onready var _swap: BossWheelSwap = %Swap
@onready var _orb: BossWheelOrb = %Orb


func _ready() -> void:
	visible = false
	set_process(false)
	_hand = HandPointer.new()
	%Root.add_child(_hand)
	_swap.closed.connect(_on_swap_closed)


## Freed while the choice is up, as when the run is left: nothing stays frozen.
func _exit_tree() -> void:
	if is_asking():
		TimeManager.release_pause(TimeManager.REASON_SKILL_SWAP)


func is_asking() -> bool:
	return _swap != null and _swap.visible


## Freezes the game and asks which of the held cards goes. row holds their cells in the HUD, in the same order. note is
## a line over the question, and teaches adds the hand of the first time.
func ask(held: Array[StringName], won: StringName, skills: Dictionary[StringName, SkillData], row: Control, still: bool,
		note: String, teaches: bool) -> void:
	shut()
	TimeManager.request_pause(TimeManager.REASON_SKILL_SWAP)
	_teaches = teaches
	_dim.modulate.a = 0.0
	_dim.visible = true
	visible = true
	_swap.open(held, won, skills, row, still, note)
	set_process(true)


## The held skills to choose from, while they are up.
func choices() -> Array[BossWheelChoice]:
	var none: Array[BossWheelChoice] = []
	return _swap.choices().filter(func(choice: BossWheelChoice) -> bool: return choice.visible) if is_asking() else none


func choose(slot: int) -> void:
	_swap.choose(slot)


## Sends the icon of a card to its cell. card and picture are where the card and the icon on it are on the screen.
func fly(card: Rect2, picture: Rect2, card_id: StringName, data: SkillData, to: Control) -> void:
	_to = to
	_flown = 0.0
	_dim.visible = false
	visible = true
	_orb.open(card, picture, card_id, data)
	set_process(true)


## Takes everything away at once, with no signal.
func shut() -> void:
	if is_asking():
		_swap.drop()
		TimeManager.release_pause(TimeManager.REASON_SKILL_SWAP)
	_flown = -1.0
	_orb.visible = false
	_hand.point_at = Vector2.INF
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	delta = minf(delta / maxf(Engine.time_scale, 0.001), MAX_STEP)
	if _flown >= 0.0:
		_step_flight(delta)
	elif is_asking() and not TimeManager.is_paused_besides(TimeManager.REASON_SKILL_SWAP):
		_dim.modulate.a = move_toward(_dim.modulate.a, 0.0 if _swap.is_leaving() else 1.0, delta / dim_time)
		_point()
		_swap.step(delta)


## Runs before the pause menu's key: Esc drops the choice.
func _input(event: InputEvent) -> void:
	if not is_asking() or event.is_echo() or ScreenManager.has_dialog() \
			or TimeManager.is_paused_besides(TimeManager.REASON_SKILL_SWAP):
		return
	var back := event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")
	if (back or event.is_action_pressed(&"ui_accept")) and _swap.press_key(back):
		get_viewport().set_input_as_handled()


## The hand rests on the middle one, or on the only one.
func _point() -> void:
	_hand.point_at = Vector2.INF
	if _teaches and _swap.is_waiting():
		var shown := choices()
		_hand.point_at = shown[shown.size() / 2].icon_centre() + Vector2.DOWN * hand_drop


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
	TimeManager.release_pause(TimeManager.REASON_SKILL_SWAP)
	shut()
	closed.emit(slot)
