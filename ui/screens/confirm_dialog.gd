extends Control
## Shared dialog template: title, the concrete consequence, Cancel (focused by default)
## and Confirm. A notice keeps only the confirm button. Run results and notices use the castle
## frame, the other centred dialogs use the war board.
## Transaction dialogs (Sell, Reclaim) sit in the dock and never pause the game: the run keeps
## going while they are open. They close as a cancel when the commander enters the Hazard Trial
## and re-check the action at the moment Confirm is pressed.

signal confirmed
signal cancelled

const BOARD_ART := preload("res://ui/screens/war_board_art.gd")
const BODY_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
## The parchment slip of the reward, as the credits' section bands.
const PARCHMENT := Color("#efd7a6")
const PARCHMENT_INK := Color("#4a2108")
## The one layout serves the phone too, drawn this much larger.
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
	%Glyph.warning = not is_notice()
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
	elif is_notice() or _title_key in [&"dialog.abandon.title", &"dialog.quit_run.title", &"dialog.run_recovered.title"]:
		_dress_as_run_dialog()
	else:
		_dress_as_war_board()
	if is_notice():
		_confirm_button.grab_focus()
	else:
		_cancel_button.grab_focus()

func _show_result(label_key: StringName, value: int) -> void:
	%ResultName.text = tr(label_key)
	%Amount.text = tr(&"dialog.result.signed_value") % value
	%Result.show()

## Match the hanging sign and oak buttons of the other castle screens.
func _dress_as_run_dialog() -> void:
	const FRAME_INSET := 86
	# Use native font sizes so small phone displays don't stretch rasterised glyphs.
	var factor := PHONE_SCALE if PhoneInput.enabled else 1.0
	var card: PanelContainer = %Panel
	card.custom_minimum_size.x = 856 * factor
	card.clip_contents = true
	card.theme = preload("res://ui/screens/wood_theme_vi.tres")
	card.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	var frame := preload("res://ui/screens/castle_frame.gd").new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.wall_tint = Color("#584838")
	frame.plank_text = Color("#fff7d5")
	frame.plank_text_halo = Color("#170a04")
	frame.plank_text_halo_size = roundi(8 * factor)
	frame.plank_normal = Color("#997c68")
	frame.plank_hover = Color("#af9075")
	frame.plank_pressed = Color("#795e50")
	frame.focus_border = Color("#a0845f")
	card.add_child(frame)
	card.move_child(frame, 0)
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		%Margin.add_theme_constant_override(side, FRAME_INSET)
	_body.get_parent().add_theme_constant_override(&"separation", roundi(24 * factor))
	%Glyph.hide()
	_title.custom_minimum_size.y = 90 * factor
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	BOARD_ART.write(_title, BOARD_ART.TITLE_FONT, roundi(48 * factor), Color("#ffe287"), roundi(8 * factor))
	var sign_board := preload("res://ui/screens/leaderboard_sign.gd").new()
	sign_board.plank_tint = Color("#a58478")
	sign_board.plank_trim = Color("#c89a55")
	sign_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_board.show_behind_parent = true
	_title.add_child(sign_board)
	sign_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left = 132 * factor - FRAME_INSET
	inset.content_margin_right = inset.content_margin_left
	_body.add_theme_stylebox_override(&"normal", inset)
	BOARD_ART.write(_body, BODY_FONT, roundi(31 * factor), BOARD_ART.CREAM, roundi(4 * factor))
	if %Result.visible:
		_dress_prestige(factor)

	var buttons: HBoxContainer = _cancel_button.get_parent()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", roundi(32 * factor))
	var focus := _cancel_button.get_theme_stylebox(&"focus").duplicate() as StyleBoxFlat
	focus.set_border_width_all(roundi(3 * factor))
	for button: Button in [_cancel_button, _confirm_button]:
		button.custom_minimum_size = Vector2(308, 92) * factor
		button.add_theme_font_size_override(&"font_size", roundi(44 * factor))
		button.add_theme_stylebox_override(&"focus", focus)
	if not is_notice():
		# The destructive action keeps its own red stain, independent of the darker oak.
		var stain := {
			&"normal": Color(1.18, 0.53, 0.47), &"hover": Color(1.30, 0.59, 0.50),
			&"pressed": Color("#eb604d"), &"hover_pressed": Color("#eb604d")}
		for state: StringName in stain:
			var plank := _confirm_button.get_theme_stylebox(state).duplicate() as StyleBoxTexture
			plank.modulate_color = stain[state]
			_confirm_button.add_theme_stylebox_override(state, plank)

func _dress_prestige(factor: float) -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#241811e8")
	plate.border_color = Color("#a47845")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(10)
	plate.corner_detail = 1
	plate.content_margin_left = 16 * factor
	plate.content_margin_right = 24 * factor
	plate.content_margin_top = 10 * factor
	plate.content_margin_bottom = 10 * factor
	%Result.add_theme_stylebox_override(&"panel", plate)
	var row: HBoxContainer = %ResultName.get_parent()
	row.add_theme_constant_override(&"separation", roundi(14 * factor))
	var medal := TextureRect.new()
	medal.texture = preload("res://ui/icons/medal.png")
	medal.custom_minimum_size = Vector2(60, 60) * factor
	medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(medal)
	row.move_child(medal, 0)
	BOARD_ART.write(%ResultName, BODY_FONT, roundi(30 * factor), BOARD_ART.CREAM, 2)
	BOARD_ART.write(%Amount, BOARD_ART.TITLE_FONT, roundi(44 * factor), Color("#ffda75"), 3)

## Puts the centred dialog on the war board.
func _dress_as_war_board() -> void:
	var card: PanelContainer = %Panel
	card.custom_minimum_size.x = 760
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		%Margin.add_theme_constant_override(side, 0)
	_body.get_parent().add_theme_constant_override(&"separation", 30)

	# The crest carries the warning or notice mark.
	%Glyph.hide()
	var heading: Control = _title.get_parent()
	heading.custom_minimum_size.y = 68
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	BOARD_ART.write(_title, BOARD_ART.TITLE_FONT, 44, BOARD_ART.CREAM, 8)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	BOARD_ART.write(_body, BODY_FONT, 27, BOARD_ART.CREAM, 5)

	var slip := StyleBoxFlat.new()
	slip.bg_color = PARCHMENT
	slip.border_color = BOARD_ART.HALO
	slip.set_border_width_all(3)
	slip.set_corner_radius_all(8)
	slip.corner_detail = 1
	slip.content_margin_left = 22
	slip.content_margin_right = 22
	slip.content_margin_top = 10
	slip.content_margin_bottom = 10
	%Result.add_theme_stylebox_override(&"panel", slip)
	BOARD_ART.write(%ResultName, BODY_FONT, 24, PARCHMENT_INK, 0)
	BOARD_ART.write(%Amount, BOARD_ART.TITLE_FONT, 36, PARCHMENT_INK, 0)

	var buttons: HBoxContainer = _cancel_button.get_parent()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 40)
	for button: Button in [_cancel_button, _confirm_button]:
		button.custom_minimum_size = Vector2(270, 82)
		# A notice's only button ends nothing, so it stays oak.
		var danger := button == _confirm_button and not is_notice()
		BOARD_ART.plank_button(button, BOARD_ART.Plank.CRIMSON if danger else BOARD_ART.Plank.OAK, 30)

	BOARD_ART.dress(card, heading, BOARD_ART.MARK_NOTICE if is_notice() else BOARD_ART.MARK_WARNING)

	if PhoneInput.enabled:
		var holder: CenterContainer = $Center
		var enlarge := func() -> void:
			holder.pivot_offset = holder.size * 0.5
			holder.scale = Vector2.ONE * PHONE_SCALE
		holder.resized.connect(enlarge)
		enlarge.call()

## The transaction stays in the dock next to the selected structure, without dimming the game.
func _dock_transaction() -> void:
	$Backdrop.hide()
	var holder: CenterContainer = $Center
	var card: PanelContainer = %Panel
	card.add_theme_stylebox_override(&"panel", preload("res://ui/panels/drawer_surface.tres"))
	var width := 400.0
	card.custom_minimum_size = Vector2(width, 160)
	var margin: MarginContainer = %Margin
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	for button in [_confirm_button, _cancel_button]:
		button.custom_minimum_size.x = 128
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
