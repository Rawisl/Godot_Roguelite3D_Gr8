class_name BeginnerCardKinds
extends PanelContainer
## While the first cards of the beginner run are taken, from the first time the drawer opens until the
## passive skill is bought, this card stands where the objective card was: the cards on offer, then
## the kinds of card the drawer sells, each named in its colour. The fight goes on under it; the
## pointer lights the kind a step asks for (row_of).

## Steps the card stays through once the drawer was opened.
const STEPS: Array[StringName] = [BeginnerSteps.CARD_SKILL, BeginnerSteps.CARD_TOWER, BeginnerSteps.WATCH_TOWER,
	BeginnerSteps.CARD_PASSIVE]

## The objective card, whose place this one takes.
@export var hint_card: Control
## A phone draws the HUD smaller: the card grows by this much there.
@export var phone_scale := 1.35
## Room left between the card and the drawer's cards on a phone.
@export var drawer_gap := 12.0
## Scale of the middle card of the preview and of the two beside it, and how far apart they stand.
@export var front_scale := 0.3
@export var side_scale := 0.25
@export var side_gap := 92.0

var _run: BeginnerRun
var _drawer: Control
var _opened := false
## The ids and prices of the cards the preview shows.
var _shown := []

@onready var _preview := %Preview as Control
@onready var _rows := {
	BeginnerSteps.CARD_SKILL: %Active as Control,
	BeginnerSteps.CARD_TOWER: %Stat as Control,
	BeginnerSteps.CARD_PASSIVE: %Passive as Control,
}


func _ready() -> void:
	hide()
	set_process(false)
	# The fight goes on under the card: every click goes through it.
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_run = BeginnerRun.find(get_tree())
	if _run == null or not _run.practice.is_empty() or not _run.run_state.is_beginner:
		return
	_drawer = get_tree().get_first_node_in_group(&"reward_drawer") as Control
	set_process(true)


## The line of the kind a step asks for, null for a step that asks for none.
func row_of(step: StringName) -> Control:
	return _rows.get(step)


func _process(_delta: float) -> void:
	var step := _run.step
	if not _run.is_active() or BeginnerSteps.ORDER.find(step) > BeginnerSteps.ORDER.find(BeginnerSteps.CARD_PASSIVE):
		# The three cards are taken: the card is done for this run.
		hide()
		set_process(false)
		return
	if step == BeginnerSteps.CARD_SKILL and _drawer != null and bool(_drawer.get(&"opened")):
		_opened = true
	var showing := _opened and step in STEPS and _run.gift == &""
	if showing and not visible:
		_place()
	visible = showing
	if visible:
		_show_offer()


func _place() -> void:
	if hint_card == null:
		return
	position = hint_card.position
	scale = hint_card.scale * (phone_scale if PhoneInput.enabled else 1.0)
	var tray := _drawer.get(&"tray") as Control if _drawer != null else null
	if not PhoneInput.enabled or tray == null:
		return
	# On a phone the drawer reaches far to the left: the card shrinks to end before its cards.
	var to_here := (get_parent() as CanvasItem).get_global_transform_with_canvas().affine_inverse()
	var tray_left := (to_here * tray.get_global_transform_with_canvas()).origin.x
	var width := get_combined_minimum_size().x * scale.x
	var room := tray_left - drawer_gap - position.x
	if width > room and room > 0.0:
		scale *= room / width


## The cards in the drawer now, the middle one in front, as the card of the first lesson showed them.
func _show_offer() -> void:
	var cards := _run.stage.rewards().get_current_offer()
	var shown := cards.map(func(card: Dictionary) -> Array: return [card.get("id"), card.get("price", 0)])
	if shown == _shown:
		return
	_shown = shown
	for child in _preview.get_children():
		child.queue_free()
	var middle := _preview.custom_minimum_size * 0.5
	for i: int in [1, 2, 0]:
		if i >= cards.size():
			continue
		var card := RewardTray.CARD_SCENE.instantiate() as RewardCard
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size = Vector2.ZERO
		_preview.add_child(card)
		card.size = RewardTray.CARD_SIZE
		card.show_card(cards[i])
		card.set_price(int(cards[i].get("price", 0)), true)
		card.pivot_offset = card.size * 0.5
		card.position = middle + Vector2([0.0, -side_gap, side_gap][i], 0.0) - card.pivot_offset
		card.scale = Vector2.ONE * (front_scale if i == 0 else side_scale)
