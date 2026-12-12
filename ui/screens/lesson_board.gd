class_name LessonBoard
extends Control
## The menu's lesson board (the "Hướng dẫn" row): in the castle frame of the credits, one tall card
## per tutorial lesson (TutorialService.LESSONS), at most three across; more slide in sideways by
## a swipe or a drag, the arrows or the keys. Lesson 1 is required before the real run opens.
## The required first lesson starts immediately. Available lessons ask for confirmation afterwards.

signal lesson_picked(id: StringName)
signal closed

const CARD_SCENE := preload("res://ui/screens/lesson_card.tscn")
const CONFIRM_SCENE := preload("res://ui/screens/wood_confirm.tscn")
## The crest of each lesson's card and question.
const ICONS := {
	&"basics": preload("res://art/icons/cannon_icon.png"),
	&"speed": preload("res://art/icons/ui/next_icon.svg"),
	&"market": preload("res://art/icons/ui/anvil_icon.svg"),
	&"fortress": preload("res://art/icons/fortress_icon.png"),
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
var _required_only := false

@onready var _scroll: ScrollContainer = %Scroll
@onready var _row: HBoxContainer = %Cards
@onready var _prev: Button = %Prev
@onready var _next: Button = %Next
@onready var _back: Button = %Back
@onready var _close: Button = %Close


func _ready() -> void:
	_required_only = not RunLoader.tutorial_done()
	%Title.text = tr(&"tutorial.board.title")
	%Lead.text = tr(&"tutorial.board.lead" if RunLoader.tutorial_done() else &"tutorial.board.lead_first")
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
	for i in TutorialService.LESSONS.size():
		var lesson: Dictionary = TutorialService.LESSONS[i]
		var card := CARD_SCENE.instantiate() as LessonCard
		_row.add_child(card)
		card.show_lesson(lesson, i + 1, ICONS.get(lesson.id), _learned(lesson))
		if _required_only and not lesson.get("required", false):
			card.disabled = true
			card.focus_mode = Control.FOCUS_NONE
			card.modulate = Color(0.5, 0.5, 0.5)
		else:
			card.pressed.connect(_on_card_pressed.bind(card))
			card.mouse_entered.connect(card.grab_focus)
			if _required_only:
				card.point_to_required_tag()
		_cards.append(card)
	_scroll.resized.connect(_fit_cards)
	_scroll.get_h_scroll_bar().value_changed.connect(_refresh_arrows.unbind(1))
	_fit_cards.call_deferred()
	if not _cards.is_empty():
		_cards[0].grab_focus.call_deferred()


## The required lesson also counts as learned for an account that finished the old tutorial.
static func _learned(lesson: Dictionary) -> bool:
	if SaveManager.is_lesson_done(lesson.id):
		return true
	return lesson.get("required", false) and RunLoader.tutorial_done()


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
	if _required_only and _scroll.scroll_horizontal != 0:
		_scroll.scroll_horizontal = 0
	var fits := _required_only or _cards.size() <= cards_across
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
	if _required_only or ScreenManager.has_dialog():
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
	if _required_only:
		lesson_picked.emit(card.lesson_id)
		return
	var id := String(card.lesson_id)
	var dialog := CONFIRM_SCENE.instantiate() as WoodConfirm
	if not ScreenManager.open_dialog(dialog):
		return
	dialog.setup(&"tutorial.board.confirm_title", UiFormat.tr_fmt(&"tutorial.board.confirm_body",
		{"lesson": tr("tutorial.lesson.%s.title" % id)}), &"tutorial.board.confirm_yes",
		&"tutorial.board.confirm_no", ICONS.get(card.lesson_id))
	dialog.confirmed.connect(lesson_picked.emit.bind(card.lesson_id))
	dialog.cancelled.connect(card.grab_focus)


## Esc (or the pad's back) closes the board when no question is open over it.
func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
