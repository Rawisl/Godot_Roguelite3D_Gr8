extends Control
## Shared dialog template: title, the concrete consequence, Cancel (focused by default)
## and Confirm, on a board of rough wood with the title on a hanging sign. A notice keeps only the
## confirm button.
## Transaction dialogs (Sell, Reclaim) sit in the dock and never pause the game: the run keeps
## going while they are open. They close as a cancel when the commander enters the Hazard Trial
## and re-check the action at the moment Confirm is pressed.

signal confirmed
signal cancelled

## The one layout serves the phone too, this much larger.
const PHONE_SCALE := 1.45

var _title_key: StringName
var _body_key: StringName
var _params: Dictionary = {}
var _is_transaction: bool = false
var _validate: Callable = Callable()
var _confirm_key: StringName = &"dialog.confirm"
var _cancel_key: StringName = &"dialog.cancel"
var _result_key: StringName
var _result_value: int
var _closed: bool = false

@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _cancel_button: Button = %Cancel
@onready var _confirm_button: Button = %Confirm

func setup(title_key: StringName, body_key: StringName, params: Dictionary = {},
		is_transaction: bool = false, validate: Callable = Callable()) -> void:
	_title_key = title_key
	_body_key = body_key
	_params = params
	_is_transaction = is_transaction
	_validate = validate

## Custom labels, e.g. Retry and Close. An empty cancel_key leaves only the confirm button.
func set_buttons(confirm_key: StringName, cancel_key: StringName = &"dialog.cancel") -> void:
	_confirm_key = confirm_key
	_cancel_key = cancel_key

## One-button message. Esc closes it like the button does.
func setup_notice(title_key: StringName, body_key: StringName, params: Dictionary = {}) -> void:
	setup(title_key, body_key, params)
	set_buttons(&"dialog.ok", &"")

func set_result(label_key: StringName, value: int) -> void:
	_result_key = label_key
	_result_value = value

func is_notice() -> bool:
	return _cancel_key == &""

func is_transaction() -> bool:
	return _is_transaction

func _ready() -> void:
	_title.text = tr(_title_key)
	_body.text = tr(_body_key).replace("\\n", "\n").format(_params)
	_confirm_button.text = tr(_confirm_key)
	_cancel_button.text = tr(_cancel_key)
	_cancel_button.visible = not is_notice()
	# The only button of a notice ends nothing, so it has no red on it.
	if is_notice():
		_confirm_button.theme_type_variation = &"ChestPlainSilver"
	if _title_key in [&"dialog.sell.title", &"dialog.reclaim.title"]:
		_show_result(&"dialog.sell.refund", int(_params.get("gold", 0)))
		_confirm_button.text = tr(&"dialog.reclaim.confirm" if _title_key == &"dialog.reclaim.title" else &"dialog.sell.confirm")
		_body.text += "\n" + tr(&"dialog.sell.game_runs")
	elif _title_key == &"dialog.run_recovered.title":
		_show_result(&"dialog.run_recovered.gain", int(_params.get("value", 0)))
		_body.hide()
	elif _result_key != &"":
		_show_result(_result_key, _result_value)
	_cancel_button.pressed.connect(cancel)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	for button: Button in [_cancel_button, _confirm_button]:
		# Hovering moves keyboard focus too, so only one button is ever highlighted.
		button.mouse_entered.connect(button.grab_focus)
	if _is_transaction:
		_dock_transaction()
		EventBus.state_changed.connect(_on_wave_state_changed.unbind(1))
	elif PhoneInput.enabled:
		_enlarge_for_phone()
	if is_notice():
		_confirm_button.grab_focus()
	else:
		_cancel_button.grab_focus()

func _show_result(label_key: StringName, value: int) -> void:
	%ResultName.text = tr(label_key)
	%Amount.text = tr(&"dialog.result.signed_value") % value
	%Result.show()

## The same board, its words and buttons larger. Real font sizes, so the letters stay sharp on a small display.
func _enlarge_for_phone() -> void:
	%Panel.custom_minimum_size *= PHONE_SCALE
	%Medal.custom_minimum_size *= PHONE_SCALE
	for words: Control in [_title, _body, %ResultName, %Amount, _cancel_button, _confirm_button]:
		words.custom_minimum_size *= PHONE_SCALE
		words.add_theme_font_size_override(&"font_size", roundi(words.get_theme_font_size(&"font_size") * PHONE_SCALE))

## The transaction stays in the dock next to the selected structure, without dimming the game.
func _dock_transaction() -> void:
	$Backdrop.hide()
	var holder: CenterContainer = $Center
	var card: PanelContainer = %Panel
	# The plain look of the run's side panels.
	card.theme = null
	card.add_theme_stylebox_override(&"panel", preload("res://ui/panels/drawer_surface.tres"))
	%Medal.hide()
	_body.custom_minimum_size.x = 0
	_body.size_flags_horizontal = Control.SIZE_FILL
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for words: Control in [_title, _body, %ResultName, %Amount, _confirm_button, _cancel_button]:
		words.add_theme_font_size_override(&"font_size", 24)
	_body.get_parent().add_theme_constant_override(&"separation", 16)
	var width := 400.0
	card.custom_minimum_size = Vector2(width, 160)
	var margin: MarginContainer = %Margin
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	for button in [_confirm_button, _cancel_button]:
		button.custom_minimum_size = Vector2(128, 48)
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	holder.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.offset_top = -165
	holder.offset_bottom = 165
	var slide := create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide.tween_method(func(right_edge: float) -> void:
		holder.offset_left = right_edge - width
		holder.offset_right = right_edge, 500.0, -28.0, 0.22)

func cancel() -> void:
	if _closed:
		return
	_closed = true
	cancelled.emit()
	queue_free()

func _on_confirm_pressed() -> void:
	if _closed:
		return
	if _is_transaction and _validate.is_valid() and not _validate.call():
		cancel()
		return
	_closed = true
	confirmed.emit()
	queue_free()

func _on_wave_state_changed(new_state: StringName, _old_state: StringName = &"") -> void:
	if new_state != &"HAZARD_TRIAL":
		return
	cancel()
