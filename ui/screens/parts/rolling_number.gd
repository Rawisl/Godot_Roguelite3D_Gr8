class_name RollingNumber
extends HBoxContainer
## A number drawn one digit per slot, so it can change digit by digit: roll_to() drops each digit
## that changes out of its slot and lets the new one fall in from above. The slots are the
## children, each a clipping Control holding a "Now" and a "Next" label; the number is right
## aligned and the unused slots on the left are hidden.

signal rolled

## Seconds for one digit to fall, and the wait between neighbouring digits (rightmost first).
@export var fall_time := 0.32
@export var digit_gap := 0.07

var _slots: Array[Control] = []
var _digit_size := Vector2.ZERO
var _tweens: Array[Tween] = []


func _ready() -> void:
	for child in get_children():
		if child is Control:
			_slots.append(child)
	var label := _now(_slots[0])
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	for digit in 10:
		var size_of := font.get_string_size(str(digit), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		_digit_size = Vector2(maxf(_digit_size.x, size_of.x), maxf(_digit_size.y, size_of.y))
	for slot in _slots:
		slot.custom_minimum_size = _digit_size


## Shows the number at once.
func set_number(value: int) -> void:
	_stop()
	var text := str(value)
	_show_slots(text.length())
	for i in _slots.size():
		var digit := _digit_at(text, i)
		_place(_now(_slots[i]), digit, 0.0, 1.0)
		_place(_next(_slots[i]), "", 0.0, 0.0)


## Rolls from what it shows to value; rolled is sent when the last digit has landed.
func roll_to(value: int) -> void:
	_stop()
	var text := str(value)
	var shown := _shown_text()
	_show_slots(maxi(text.length(), shown.length()))
	var delay := 0.0
	var last: Tween = null
	for i in range(_slots.size() - 1, -1, -1):
		var slot := _slots[i]
		if not slot.visible:
			continue
		var old_digit := _now(slot).text
		var new_digit := _digit_at(text, i)
		if old_digit == new_digit:
			continue
		last = _roll_slot(slot, new_digit, delay)
		delay += digit_gap
	if last == null:
		rolled.emit()
		return
	await last.finished
	rolled.emit()


func _roll_slot(slot: Control, digit: String, delay: float) -> Tween:
	var now := _now(slot)
	var next := _next(slot)
	var height := slot.size.y
	_place(next, digit, -height, 0.0)
	var tween := create_tween().set_ignore_time_scale().set_parallel()
	_tweens.append(tween)
	tween.tween_property(now, ^"position:y", height * 0.9, fall_time).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(now, ^"modulate:a", 0.0, fall_time).set_delay(delay)
	tween.tween_property(next, ^"position:y", 0.0, fall_time).set_delay(delay + fall_time * 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(next, ^"modulate:a", 1.0, fall_time * 0.6).set_delay(delay + fall_time * 0.35)
	tween.chain().tween_callback(func() -> void:
		_place(now, digit, 0.0, 1.0)
		_place(next, "", 0.0, 0.0))
	return tween


## The number as the slots show it now, blanks left out.
func _shown_text() -> String:
	var text := ""
	for slot in _slots:
		if slot.visible:
			text += _now(slot).text
	return text


## Shows the rightmost count slots and hides the rest.
func _show_slots(count: int) -> void:
	for i in _slots.size():
		_slots[i].visible = i >= _slots.size() - count


## The digit of text that lands in slot i, counting from the right; "" left of the number.
func _digit_at(text: String, i: int) -> String:
	var from_right := _slots.size() - 1 - i
	return text[text.length() - 1 - from_right] if from_right < text.length() else ""


func _place(label: Label, digit: String, y: float, alpha: float) -> void:
	label.text = digit
	label.position = Vector2(0.0, y)
	label.size = _digit_size
	label.modulate.a = alpha


func _stop() -> void:
	for tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()


func _now(slot: Control) -> Label:
	return slot.get_node(^"Now") as Label


func _next(slot: Control) -> Label:
	return slot.get_node(^"Next") as Label
