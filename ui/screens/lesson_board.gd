class_name LessonBoard
extends Control
## Replay individual chapters from the first run, in any order.
signal lesson_picked(id: StringName)
signal closed

const CARD_SCENE := preload("res://ui/screens/lesson_card.tscn")
const ICONS := {
	&"trade": preload("res://art/icons/ui/anvil_icon.svg"),
	&"skills": preload("res://art/icons/skills/blade_tempest_icon.png"),
	&"combat": preload("res://art/cards/portraits/grunt.png"),
	&"hazard": preload("res://art/icons/boss_icon.png"),
}

## Cards across the board at once, and the room left under them for their shadow.
@export var cards_across := 3
@export var card_shadow_room := 28.0
## Pixels a press must travel sideways before it slides the cards instead of pressing one.
@export var drag_threshold := 14.0
## Seconds the cards take to settle on the nearest one, or to slide one over with an arrow.
@export var slide_time := 0.28

var _cards: Array[LessonCard] = []
var _press_at := Vector2.INF
var _press_scroll := 0
var _dragged := false
var _slide: Tween

@onready var _scroll: ScrollContainer = %Scroll
@onready var _row: HBoxContainer = %Cards
@onready var _prev: Button = %Prev
@onready var _next: Button = %Next
@onready var _back: Button = %Back
@onready var _close: Button = %Close


func _ready() -> void:
	WorldCover.add(self)
	%Title.text = tr(&"tutorial.board.title")
	%Lead.text = tr(&"tutorial.board.lead")
	_back.text = tr(&"menu.back")
	_close.tooltip_text = tr(&"menu.back")
	_back.pressed.connect(close)
	_close.pressed.connect(close)
	CapsText.apply(self)
	# The same arrow, turned to point left.
	_prev.offset_transform_enabled = true
	_prev.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_prev.offset_transform_scale = Vector2(-1, 1)
	_prev.pressed.connect(_slide_by.bind(-1))
	_next.pressed.connect(_slide_by.bind(1))
	for id: StringName in RunLoader.PRACTICE:
		var card := CARD_SCENE.instantiate() as LessonCard
		_row.add_child(card)
		card.show_lesson(id, ICONS[id], RunLoader.practice_lock(id))
		if not card.disabled:
			card.pressed.connect(_on_card_pressed.bind(card))
			card.mouse_entered.connect(card.grab_focus)
		_cards.append(card)
	_scroll.resized.connect(_fit_cards)
	_scroll.get_h_scroll_bar().value_changed.connect(_refresh_arrows.unbind(1))
	_fit_cards.call_deferred()
	if not _cards.is_empty():
		_cards[0].grab_focus.call_deferred()


## Each card a share of the board's width, as tall as the board allows.
func _fit_cards() -> void:
	var gap := float(_row.get_theme_constant(&"separation"))
	var across := mini(cards_across, maxi(1, _cards.size()))
	var width := floorf((_scroll.size.x - gap * (across - 1)) / across)
	var height := maxf(1.0, _scroll.size.y - card_shadow_room)
	for card in _cards:
		card.custom_minimum_size = Vector2(width, height)
	_refresh_arrows()


func _step_width() -> float:
	if _cards.is_empty():
		return 1.0
	return _cards[0].custom_minimum_size.x + float(_row.get_theme_constant(&"separation"))


func _max_scroll() -> int:
	return maxi(0, int(_row.size.x - _scroll.size.x))


func _refresh_arrows() -> void:
	var fits := _cards.size() <= cards_across
	_prev.visible = not fits
	_next.visible = not fits
	_prev.disabled = _scroll.scroll_horizontal <= 0
	_next.disabled = _scroll.scroll_horizontal >= _max_scroll()


func _slide_by(cards: int) -> void:
	var at := roundi(float(_scroll.scroll_horizontal) / _step_width()) + cards
	_slide_to(at)


func _slide_to(card_index: int) -> void:
	var goal := clampi(roundi(card_index * _step_width()), 0, _max_scroll())
	if _slide:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(_scroll, ^"scroll_horizontal", goal, slide_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A press on the cards that travels sideways slides them (a swipe on phones, a drag with the
## mouse) and is not taken as a press on a card.
func _input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	var pressed: Variant = null
	var at := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		at = event.position
	elif event is InputEventScreenTouch and event.index == 0:
		pressed = event.pressed
		at = event.position
	if pressed != null:
		if pressed and _scroll.get_global_rect().has_point(at):
			_press_at = at
			_press_scroll = _scroll.scroll_horizontal
			_dragged = false
		elif not pressed and _press_at.is_finite():
			_press_at = Vector2.INF
			if _dragged:
				_slide_to(roundi(float(_scroll.scroll_horizontal) / _step_width()))
				# The card under the finger sends pressed right after this; it is not a pick.
				_clear_drag.call_deferred()
		return
	var moved: Variant = null
	if event is InputEventMouseMotion and _press_at.is_finite():
		moved = event.position
	elif event is InputEventScreenDrag and event.index == 0 and _press_at.is_finite():
		moved = event.position
	if moved == null:
		return
	var dx: float = (moved as Vector2).x - _press_at.x
	if not _dragged and absf(dx) >= drag_threshold:
		_dragged = true
		if _slide:
			_slide.kill()
	if _dragged:
		_scroll.scroll_horizontal = clampi(_press_scroll - roundi(dx), 0, _max_scroll())


func _clear_drag() -> void:
	_dragged = false


func _on_card_pressed(card: LessonCard) -> void:
	if _dragged or card.disabled or ScreenManager.has_dialog():
		return
	lesson_picked.emit(card.lesson_id)


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
