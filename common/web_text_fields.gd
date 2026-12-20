class_name WebTextFields
extends Node
## Text fields on a touch screen in a browser. The engine opens the keyboard from its own loop, which
## iOS refuses (only a touch may open it), and keeps a field it edits wanting the keyboard back after
## the player shut it by touching elsewhere. So each watched LineEdit gets a see-through <input> of
## the page laid over it: the touch lands on the page's own box, which opens the keyboard everywhere,
## and a touch elsewhere lets it go for good. The LineEdit only takes the focus (its lit edge) and is
## never edited by the engine; what is typed goes into it, and Enter sends its text_submitted.

## The page's boxes take the font size that keeps iOS from zooming in on them.
const PAGE_FONT_PX := 16

var _fields: Array[LineEdit] = []
var _inputs: Array[JavaScriptObject] = []
## The page drops a callback nobody holds: these stay for as long as the boxes do.
var _callbacks: Array[JavaScriptObject] = []
var _canvas: JavaScriptObject
## The field whose box has the page's focus, -1 for none.
var _active := -1
## What each box was last given, so the page is only written to when something changed: writing its
## style each frame makes the browser lay the page out again each frame.
var _last_rect: Array[Rect2] = []
var _last_shown: Array[bool] = []
var _last_type: Array[String] = []
var _last_text: Array[String] = []


## True in a browser whose main pointer is a finger. A laptop with a touch screen but a mouse keeps the
## engine's own fields, which take the focus on their own.
static func wanted() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval(
			"navigator.maxTouchPoints > 0 && window.matchMedia('(pointer: coarse)').matches", true))


func watch(fields: Array[LineEdit]) -> void:
	var document := JavaScriptBridge.get_interface("document")
	_canvas = document.getElementById("canvas")
	for i in fields.size():
		var edit := fields[i]
		# The page's box brings the keyboard; the engine must not call it as well.
		edit.virtual_keyboard_enabled = false
		edit.focus_entered.connect(_on_field_focused.bind(i))
		var input: JavaScriptObject = document.createElement("input")
		input.type = _type_of(edit)
		input.autocomplete = "off"
		input.setAttribute("autocapitalize", "off")
		input.setAttribute("spellcheck", "false")
		var style: JavaScriptObject = input.style
		style.position = "fixed"
		style.opacity = "0"
		style.border = "0"
		style.padding = "0"
		style.margin = "0"
		style.fontSize = "%dpx" % PAGE_FONT_PX
		style.zIndex = "10"
		style.display = "none"
		document.body.appendChild(input)
		_listen(input, "input", _on_typed.bind(i))
		_listen(input, "focus", _on_page_focus.bind(i))
		_listen(input, "blur", _on_page_blur.bind(i))
		_listen(input, "keydown", _on_key.bind(i))
		_fields.append(edit)
		_inputs.append(input)
		_last_rect.append(Rect2())
		_last_shown.append(false)
		_last_type.append(str(input.type))
		_last_text.append("")


func _listen(input: JavaScriptObject, event: String, handler: Callable) -> void:
	var callback := JavaScriptBridge.create_callback(handler)
	_callbacks.append(callback)
	input.addEventListener(event, callback)


func _type_of(edit: LineEdit) -> String:
	if edit.secret:
		return "password"
	return "email" if edit.virtual_keyboard_type == LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS else "text"


## Each box follows its field: where it is drawn, whether it shows and takes typing, what it holds.
func _process(_delta: float) -> void:
	if _canvas == null:
		return
	var bounds: JavaScriptObject = _canvas.getBoundingClientRect()
	var width := float(_canvas.width)
	if width <= 0.0:
		return
	var css := float(bounds.width) / width
	var to_window := get_tree().root.get_final_transform()
	for i in _fields.size():
		var edit := _fields[i]
		var input := _inputs[i]
		var shown := edit.is_visible_in_tree() and edit.editable
		if shown != _last_shown[i]:
			_last_shown[i] = shown
			input.style.display = "block" if shown else "none"
		if not shown:
			continue
		var window_rect := to_window * _typing_rect(edit)
		var rect := Rect2(Vector2(float(bounds.left), float(bounds.top)) + window_rect.position * css, window_rect.size * css)
		if not rect.is_equal_approx(_last_rect[i]):
			_last_rect[i] = rect
			input.style.left = "%fpx" % rect.position.x
			input.style.top = "%fpx" % rect.position.y
			input.style.width = "%fpx" % rect.size.x
			input.style.height = "%fpx" % rect.size.y
		var type := _type_of(edit)
		if type != _last_type[i]:
			_last_type[i] = type
			input.type = type
		# Text the form set itself, such as the passwords it clears between its views.
		if i != _active and edit.text != _last_text[i]:
			_last_text[i] = edit.text
			input.value = edit.text


## The field without the buttons inside it, such as a password's eye: a touch there reaches the button.
func _typing_rect(edit: LineEdit) -> Rect2:
	var rect := edit.get_global_rect()
	var right := rect.end.x
	for child in edit.get_children():
		if child is Control and (child as Control).visible:
			right = minf(right, (child as Control).get_global_rect().position.x)
	rect.size.x = maxf(right - rect.position.x, 0.0)
	return rect


func _exit_tree() -> void:
	for input in _inputs:
		input.remove()
	_inputs.clear()
	_callbacks.clear()


func _on_typed(_args: Array, index: int) -> void:
	var edit := _fields[index]
	var input := _inputs[index]
	edit.text = str(input.value)
	_last_text[index] = edit.text
	edit.caret_column = int(input.selectionStart) if input.selectionStart != null else edit.text.length()
	edit.text_changed.emit(edit.text)


## Touched: the field takes the focus; the keyboard is already up.
func _on_page_focus(_args: Array, index: int) -> void:
	_active = index
	if not _fields[index].has_focus():
		_fields[index].grab_focus()


## Let go by the page, as a touch elsewhere does: the field lets go too, so nothing asks the keyboard
## back.
func _on_page_blur(_args: Array, index: int) -> void:
	if _active == index:
		_active = -1
	if _fields[index].has_focus():
		_fields[index].release_focus()


func _on_key(args: Array, index: int) -> void:
	var event: JavaScriptObject = args[0]
	if str(event.key) != "Enter":
		return
	event.preventDefault()
	_fields[index].text_submitted.emit(_fields[index].text)
	# Nothing took the focus on: the form is sent, so the keyboard goes.
	if _active == index:
		_inputs[index].blur()


## Enter moved the focus on while the keyboard was up: the next box takes it, and the keyboard stays.
## Still inside the key's own event, so iOS lets it.
func _on_field_focused(index: int) -> void:
	if _active >= 0 and _active != index:
		_inputs[index].focus()
