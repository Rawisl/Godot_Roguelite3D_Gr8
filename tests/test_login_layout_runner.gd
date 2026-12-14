extends Node
## Login board layout: however the form is opened, the board fits its content and stays inside the
## screen, and both views have the same height. A key press opens it at another point of the frame
## than code does, so both ways are tried, twice each. Headless: checks and quits.

const LOGIN_SCENE := preload("res://ui/screens/login.tscn")
## The design height of the screen; the headless window is taller.
const SCREEN_HEIGHT := 1080.0
const SETTLE_TIME := 0.4

var _pass := 0
var _fail := 0
var _login: Control
var _open_on_key := false


func _ready() -> void:
	for attempt in [1, 2]:
		await _check_open("a key press", attempt)
		await _check_open("code", attempt)
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _open_on_key and key != null and key.pressed:
		_open_on_key = false
		_open()


func _open() -> void:
	_login = LOGIN_SCENE.instantiate()
	ScreenManager.open_dialog(_login)


func _check_open(how: String, attempt: int) -> void:
	if how == "code":
		_open()
	else:
		_open_on_key = true
		var key := InputEventKey.new()
		key.keycode = KEY_F9
		key.pressed = true
		Input.parse_input_event(key)
	await get_tree().create_timer(SETTLE_TIME).timeout
	var label := "opened by %s, time %d" % [how, attempt]
	var panel: Control = _login.get_node("%Panel")
	var sign_in := panel.size.y
	_check("%s: the board fits the screen (%d px)" % [label, sign_in], sign_in <= SCREEN_HEIGHT)
	_check(label + ": the board is shown", is_equal_approx(panel.modulate.a, 1.0))
	_check(label + ": it opens on sign in", (_login.get_node("%Guest") as Control).visible)
	(_login.get_node("%OpenRegister") as Button).pressed.emit()
	await get_tree().create_timer(SETTLE_TIME).timeout
	_check("%s: register is as high as sign in (%d px)" % [label, panel.size.y], is_equal_approx(panel.size.y, sign_in))
	_login.queue_free()
	await get_tree().process_frame


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("OK   ", label)
	else:
		_fail += 1
		print("FAIL ", label)
