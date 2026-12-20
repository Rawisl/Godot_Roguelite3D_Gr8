extends Control
## Sign in (the default view) or register, shown over MainMenu on the dialog layer.
## Closing it leaves the player a guest; a successful sign in reloads the menu.
## The form checks what it can locally, sends the rest to AuthService and turns its
## error codes into text.

const MODE_SIGN_IN := &"SIGN_IN"
const MODE_REGISTER := &"REGISTER"
const BOARD_ART := preload("res://ui/screens/war_board_art.gd")
const CAPTION := Color("#efd7a6")
## Room on the right of a password field for its eye button, which sits inside it.
const EYE_ROOM := 64
## A phone gets bigger fields, words and buttons for the finger: heights, then font sizes.
const PHONE_FIELD := 68
const PHONE_BUTTON := 76
const PHONE_FIELD_FONT := 30
const PHONE_CAPTION_FONT := 25
const PHONE_PANEL_WIDTH := 720
## Placeholder icons until the shared icon set has an eye.
const EYE_OPEN: Texture2D = preload("res://ui/icons/eye.svg")
const EYE_CLOSED: Texture2D = preload("res://ui/icons/eye_off.svg")

## Local check results and the auth service error codes, mapped to what the player reads.
const ERROR_KEYS := {
	&"EMPTY": &"login.error.empty",
	&"BAD_EMAIL": &"login.error.bad_email",
	&"NO_NAME": &"login.error.no_name",
	&"NAME_LENGTH": &"login.error.name_length",
	&"DISPLAY_NAME_TAKEN": &"login.error.display_name_taken",
	&"EMAIL_NOT_AUTHORIZED": &"login.error.email_not_authorized",
	&"MISMATCH": &"login.error.mismatch",
	&"INVALID_CREDENTIALS": &"login.error.invalid_credentials",
	&"EMAIL_TAKEN": &"login.error.email_taken",
	&"WEAK_PASSWORD": &"login.error.weak_password",
	&"EMAIL_NOT_CONFIRMED": &"login.error.email_not_confirmed",
	&"INVALID_DISPLAY_NAME": &"login.error.invalid_display_name",
	&"RATE_LIMITED": &"login.error.rate_limited",
	&"EMAIL_RATE_LIMITED": &"login.error.email_rate_limited",
	&"OFFLINE": &"login.error.offline",
	&"SERVER": &"login.error.server",
	&"DISABLED": &"login.error.disabled",
}

var _mode: StringName = MODE_SIGN_IN
var _busy := false
## The browser's own text boxes over the fields on a touch screen (WebTextFields), null elsewhere.
var _web_fields: WebTextFields

@onready var _back: Button = %Back
@onready var _no_account: Label = %NoAccount
@onready var _open_register: Button = %OpenRegister
@onready var _register_row: Control = %RegisterRow
@onready var _close: Button = %Close
@onready var _title: Label = %Title
@onready var _name_row: Control = %NameRow
@onready var _confirm_row: Control = %ConfirmRow
@onready var _name_edit: LineEdit = %NameEdit
@onready var _email_edit: LineEdit = %EmailEdit
@onready var _password_edit: LineEdit = %PasswordEdit
@onready var _confirm_edit: LineEdit = %ConfirmEdit
@onready var _password_eye: Button = %PasswordEye
@onready var _confirm_eye: Button = %ConfirmEye
@onready var _message: Label = %Message
@onready var _resend: Button = %Resend
@onready var _submit: Button = %Submit
@onready var _guest: Button = %Guest
@onready var _guest_hint: Label = %GuestHint
@onready var _panel: Control = %Panel

func _ready() -> void:
	_back.text = tr(&"login.back")
	_no_account.text = tr(&"login.no_account")
	_open_register.text = tr(&"login.title.register")
	%NameCaption.text = tr(&"login.field.display_name")
	%EmailCaption.text = tr(&"login.field.email")
	%PasswordCaption.text = tr(&"login.field.password")
	%ConfirmCaption.text = tr(&"login.field.confirm_password")
	_guest.text = tr(&"login.guest")
	_guest_hint.text = tr(&"login.guest_hint")
	_back.pressed.connect(_set_mode.bind(MODE_SIGN_IN))
	_open_register.pressed.connect(_set_mode.bind(MODE_REGISTER))
	_close.tooltip_text = tr(&"login.close")
	# Closes the whole form from either view; Esc and Back still step back one view.
	_close.pressed.connect(close)
	var page_boxes := WebTextFields.wanted()
	for edit in _all_fields():
		edit.text_submitted.connect(_on_field_submitted.bind(edit))
		# Typing works as soon as a field gets focus, from the mouse, Tab or the arrows. A touch screen
		# in a browser types into the page's own boxes instead (WebTextFields).
		if not page_boxes:
			edit.focus_entered.connect(edit.edit)
		edit.gui_input.connect(_on_field_gui_input.bind(edit))
	for pair: Array in [[_password_eye, _password_edit], [_confirm_eye, _confirm_edit]]:
		pair[0].toggled.connect(_on_eye_toggled.bind(pair[0], pair[1]))
		pair[0].gui_input.connect(_on_eye_gui_input.bind(pair[0], pair[1]))
		_on_eye_toggled(false, pair[0], pair[1])
	_submit.pressed.connect(_on_submit_pressed)
	_resend.text = tr(&"login.resend")
	_resend.visible = false
	_resend.pressed.connect(_on_resend_pressed)
	_guest.pressed.connect(close)
	if PhoneInput.enabled:
		_size_for_phone()
	_dress_as_war_board()
	if page_boxes:
		_web_fields = WebTextFields.new()
		add_child(_web_fields)
		_web_fields.watch(_all_fields())
	_set_mode(MODE_SIGN_IN)


## Bigger fields, words and buttons for the finger.
func _size_for_phone() -> void:
	_panel.custom_minimum_size.x = PHONE_PANEL_WIDTH
	for edit in _all_fields():
		edit.custom_minimum_size.y = PHONE_FIELD
		edit.add_theme_font_size_override(&"font_size", PHONE_FIELD_FONT)
	for label: Label in [%NameCaption, %EmailCaption, %PasswordCaption, %ConfirmCaption, _no_account, _guest_hint, _message]:
		label.add_theme_font_size_override(&"font_size", PHONE_CAPTION_FONT)
	for button: Button in [_submit, _guest]:
		button.custom_minimum_size.y = PHONE_BUTTON

## The form on the war board: planks for buttons and dark slots cut into the stone for fields.
func _dress_as_war_board() -> void:
	BOARD_ART.dress(_panel as PanelContainer, _title, BOARD_ART.MARK_ACCOUNT, Vector4(56, 64, 56, 48))
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		_panel.get_node(^"Margin").add_theme_constant_override(side, 0)
	_title.custom_minimum_size.y = 64
	# The banner reaches past the title, so the rows above and below keep clear of it.
	_title.get_parent().add_theme_constant_override(&"separation", 22)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	BOARD_ART.write(_title, BOARD_ART.TITLE_FONT, 44, BOARD_ART.CREAM, 8)
	for label: Label in [%NameCaption, %EmailCaption, %PasswordCaption, %ConfirmCaption, _no_account, _guest_hint]:
		BOARD_ART.write(label, null, label.get_theme_font_size(&"font_size"), CAPTION, 5)
	_message.add_theme_color_override(&"font_outline_color", BOARD_ART.HALO)
	_message.add_theme_constant_override(&"outline_size", 6)
	for edit in _all_fields():
		# A password field keeps room on its right for the eye inside it.
		var right := EYE_ROOM if edit in [_password_edit, _confirm_edit] else 16
		edit.add_theme_stylebox_override(&"normal", _slot_box(BOARD_ART.OUTLINE, true, right))
		edit.add_theme_stylebox_override(&"read_only", _slot_box(BOARD_ART.OUTLINE, true, right))
		edit.add_theme_stylebox_override(&"focus", _slot_box(BOARD_ART.GOLD, false, right))
		edit.add_theme_color_override(&"font_color", BOARD_ART.CREAM)
	BOARD_ART.plank_button(_submit, BOARD_ART.Plank.CRIMSON, 30)
	BOARD_ART.plank_button(_guest, BOARD_ART.Plank.OAK, 30)
	BOARD_ART.plank_button(_back, BOARD_ART.Plank.OAK, 22, 22.0, false)
	BOARD_ART.plank_button(_open_register, BOARD_ART.Plank.OAK, 24, 26.0, false)
	BOARD_ART.plank_button(_resend, BOARD_ART.Plank.OAK, 22, 26.0, false)
	BOARD_ART.plank_button(_close, BOARD_ART.Plank.CRIMSON, 22, 18.0, false)
	_resend.flat = false
	for button: Button in [_back, _close]:
		button.flat = false
	for colour: StringName in [&"icon_normal_color", &"icon_focus_color", &"icon_hover_color",
			&"icon_pressed_color", &"icon_hover_pressed_color"]:
		_close.add_theme_color_override(colour, BOARD_ART.CREAM)

func _slot_box(edge: Color, filled := true, right := 16) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#1f1813")
	box.draw_center = filled
	box.border_color = edge
	box.set_border_width_all(3)
	box.set_corner_radius_all(10)
	box.corner_detail = 1
	box.content_margin_left = 16
	box.content_margin_right = right
	return box

## Esc, sent by ScreenManager to the top dialog: Register goes back to Sign in,
## Sign in closes the form.
func cancel() -> void:
	if _busy:
		return
	if _mode == MODE_REGISTER:
		_set_mode(MODE_SIGN_IN)
	else:
		close()

## Back to the menu underneath as a guest; nothing else changes.
func close() -> void:
	if not _busy:
		queue_free()

## The menu is loaded again so it shows the signed-in account.
func complete_sign_in() -> void:
	ScreenManager.change_scene(get_tree().current_scene.scene_file_path)

func show_error(code: StringName, params: Dictionary = {}) -> void:
	var key: StringName = ERROR_KEYS.get(code, &"login.error.unknown")
	_show_message(UiFormat.tr_fmt(&"login.error_line", {"message": UiFormat.tr_fmt(key, params)}), true)

## While a request runs the form is locked, so a second press cannot send it twice.
func set_busy(busy: bool) -> void:
	_busy = busy
	for edit in _all_fields():
		edit.editable = not busy
	for button: Button in [_back, _open_register, _close, _submit, _guest, _password_eye, _confirm_eye, _resend]:
		button.disabled = busy
	if busy:
		_show_message(tr(&"login.busy"), false)
	else:
		_message.text = ""

func _set_mode(mode: StringName) -> void:
	_mode = mode
	var register := mode == MODE_REGISTER
	_title.text = tr(&"login.title.register" if register else &"login.title.sign_in")
	_back.visible = register
	_register_row.visible = not register
	_name_row.visible = register
	_confirm_row.visible = register
	_guest.visible = not register
	_guest_hint.visible = not register
	_submit.text = tr(&"login.submit.register" if register else &"login.submit.sign_in")
	# Passwords never carry over between the two forms.
	_password_eye.button_pressed = false
	_confirm_eye.button_pressed = false
	_password_edit.clear()
	_confirm_edit.clear()
	_message.text = ""
	_resend.visible = false
	# A touch screen opens its keyboard only when a field is touched, never by itself.
	if _web_fields == null and not PhoneInput.enabled:
		_focus_field(_visible_fields()[0])

func _on_submit_pressed() -> void:
	if _busy:
		return
	var problem := _check_fields()
	if not problem.is_empty():
		show_error(problem, _name_limits())
		return
	set_busy(true)
	var mail := _email_edit.text.strip_edges()
	var result: Dictionary
	if _mode == MODE_REGISTER:
		result = await AuthService.sign_up(mail, _password_edit.text, _name_edit.text)
	else:
		result = await AuthService.sign_in(mail, _password_edit.text)
	# A screen change may have closed the form while the request ran.
	if not is_inside_tree():
		return
	set_busy(false)
	if not result["ok"]:
		var code: StringName = result.get("error", &"")
		show_error(code, _name_limits())
		# Signing in before confirming: offer the email again.
		_resend.visible = code == AuthService.ERR_EMAIL_NOT_CONFIRMED
		return
	# The account exists but has no session until the player presses the button in the email.
	if result.get("confirm_email", false):
		_set_mode(MODE_SIGN_IN)
		_show_message(tr(&"login.check_email"), false)
		_resend.visible = true
		return
	complete_sign_in()

func _on_resend_pressed() -> void:
	if _busy:
		return
	var mail := _email_edit.text.strip_edges()
	if not _looks_like_email(mail):
		show_error(&"BAD_EMAIL")
		return
	set_busy(true)
	var result: Dictionary = await AuthService.resend_confirmation(mail)
	if not is_inside_tree():
		return
	set_busy(false)
	_resend.visible = true
	if result["ok"]:
		_show_message(tr(&"login.resend_sent"), false)
	else:
		show_error(result.get("error", &""))

## Only checks that need no server; the server still has the last word.
func _check_fields() -> StringName:
	var mail := _email_edit.text.strip_edges()
	if mail.is_empty() or _password_edit.text.is_empty():
		return &"EMPTY"
	if not _looks_like_email(mail):
		return &"BAD_EMAIL"
	if _mode == MODE_REGISTER:
		var name_length := _name_edit.text.strip_edges().length()
		if name_length == 0:
			return &"NO_NAME"
		if name_length < GameConfig.display_name_min_len or name_length > GameConfig.display_name_max_len:
			return &"NAME_LENGTH"
		if _confirm_edit.text != _password_edit.text:
			return &"MISMATCH"
	return &""

func _name_limits() -> Dictionary:
	return {"min": GameConfig.display_name_min_len, "max": GameConfig.display_name_max_len}

func _looks_like_email(text: String) -> bool:
	var at := text.find("@")
	return at > 0 and text.find(".", at) > at + 1 and not text.ends_with(".")

## Enter moves to the next field, and sends the form from the last one.
func _on_field_submitted(_text: String, edit: LineEdit) -> void:
	var fields := _visible_fields()
	var i := fields.find(edit)
	if i < fields.size() - 1:
		_focus_field(fields[i + 1])
	else:
		_on_submit_pressed()

func _on_field_gui_input(event: InputEvent, edit: LineEdit) -> void:
	var target: Control = null
	if event.is_action_pressed(&"ui_down", true):
		target = _vertical_neighbor(edit, true)
	elif event.is_action_pressed(&"ui_up", true):
		target = _vertical_neighbor(edit, false)
		if _back.visible and edit == _visible_fields()[0]:
			target = _back
	elif event.is_action_pressed(&"ui_right", true) and edit.caret_column == edit.text.length():
		var neighbor := edit.find_valid_focus_neighbor(SIDE_RIGHT)
		if neighbor != null and neighbor.get_parent() == edit.get_parent():
			target = neighbor
	if target != null:
		edit.accept_event()
		target.grab_focus()

## On an eye button, up and down move as if from its password field.
func _on_eye_gui_input(event: InputEvent, eye: Button, edit: LineEdit) -> void:
	var down := event.is_action_pressed(&"ui_down", true)
	if not down and not event.is_action_pressed(&"ui_up", true):
		return
	var target := _vertical_neighbor(edit, down)
	if target != null:
		eye.accept_event()
		target.grab_focus()

func _vertical_neighbor(from: Control, down: bool) -> Control:
	var eyes: Array[Control] = [_password_eye, _confirm_eye]
	var next := from
	for i in eyes.size() + 1:
		next = next.find_next_valid_focus() if down else next.find_prev_valid_focus()
		if next == null or next == from:
			return null
		if not eyes.has(next):
			return next
	return null

func _all_fields() -> Array[LineEdit]:
	return [_name_edit, _email_edit, _password_edit, _confirm_edit]

func _visible_fields() -> Array[LineEdit]:
	return _all_fields().filter(func(edit: LineEdit) -> bool: return edit.is_visible_in_tree())

func _focus_field(edit: LineEdit) -> void:
	edit.grab_focus()
	if _web_fields == null:
		edit.edit()

func _show_message(text: String, is_error: bool) -> void:
	_message.text = text
	_message.theme_type_variation = &"ErrorLabel" if is_error else &"DimLabel"

func _on_eye_toggled(shown: bool, eye: Button, edit: LineEdit) -> void:
	edit.secret = not shown
	eye.icon = EYE_CLOSED if shown else EYE_OPEN
	eye.tooltip_text = tr(&"login.password.hide" if shown else &"login.password.show")
