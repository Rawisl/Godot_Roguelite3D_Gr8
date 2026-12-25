extends Node
## Focus that lets go. A click or a touch outside a field of the sign-in form releases it; a field handed
## to the page's own box (WebTextFields) never takes the engine's focus, which would start the engine's
## text input against the box; on a phone a focus given by code is not drawn. Headless: checks and quits.

const LOGIN_SCENE := preload("res://ui/screens/login.tscn")
const SETTLE_TIME := 0.4

var _pass := 0
var _fail := 0


func _ready() -> void:
	var was_phone := PhoneInput.enabled
	PhoneInput.enabled = false
	await _check_engine_fields()
	await _check_page_fields()
	await _check_code_focus()
	PhoneInput.enabled = was_phone
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check_engine_fields() -> void:
	var login := await _open_login()
	var mail: LineEdit = login.get_node("%EmailEdit")
	var password: LineEdit = login.get_node("%PasswordEdit")
	await _click(mail)
	_check("a click on a field focuses and edits it", mail.has_focus() and mail.is_editing())
	await _click(password)
	_check("a click on another field moves there", password.has_focus() and not mail.is_editing())
	await _click(login.get_node("%Title"))
	_check("a click elsewhere on the board lets it go", not password.has_focus() and not password.is_editing())
	await _click(mail)
	await _click_at(Vector2(20, 20))
	_check("so does a click outside the board", not mail.has_focus() and not mail.is_editing())
	login.queue_free()
	await get_tree().process_frame


func _check_page_fields() -> void:
	var login := await _open_login()
	var mail: LineEdit = login.get_node("%EmailEdit")
	mail.release_focus()
	var dark := mail.get_theme_stylebox(&"normal")
	WebTextFields.hand_to_page(mail)
	await _click(mail)
	_check("a field handed to the page takes no focus from a click", not mail.has_focus() and not mail.is_editing())
	WebTextFields.light(mail, true)
	_check("lit, it wears its focus look and a caret",
			mail.get_theme_stylebox(&"normal") == mail.get_theme_stylebox(&"focus") and mail.caret_force_displayed)
	_check("and is still not edited by the engine", not mail.is_editing())
	WebTextFields.light(mail, false)
	_check("dark again", mail.get_theme_stylebox(&"normal") == dark and not mail.caret_force_displayed)
	login.queue_free()
	await get_tree().process_frame


func _check_code_focus() -> void:
	var button := Button.new()
	add_child(button)
	var field := LineEdit.new()
	add_child(field)
	button.grab_focus()
	_check("with keys, focus given by code is drawn", button.has_focus(true))
	button.release_focus()
	PhoneInput.enabled = true
	button.grab_focus()
	_check("on a phone it is held but not drawn", button.has_focus() and not button.has_focus(true))
	field.grab_focus()
	_check("on a phone a typing field keeps its look", field.has_focus(true))
	button.queue_free()
	field.queue_free()


func _open_login() -> Control:
	var login: Control = LOGIN_SCENE.instantiate()
	ScreenManager.open_dialog(login)
	await get_tree().create_timer(SETTLE_TIME).timeout
	return login


func _click(control: Control) -> void:
	await _click_at(control.get_global_transform_with_canvas() * (control.size * 0.5))


func _click_at(at: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		get_viewport().push_input(click, true)
		await get_tree().process_frame


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("OK   ", label)
	else:
		_fail += 1
		print("FAIL ", label)
