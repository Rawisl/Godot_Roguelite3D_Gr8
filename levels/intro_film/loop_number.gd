class_name LoopNumber
extends Control
## The number drawn in strokes: the intro film counts it down, the end of a run counts the runs played
## up by one. Drawn in a picture of 1280 x 720 centred on the screen.

const PICTURE := Vector2(1280.0, 720.0)
## Strokes of the ten digits in a box of 1 x 1; the zero also has a dot in its middle.
const DIGITS: Array[Array] = [
	[[0.5, 0.0, 1.0, 0.5, 0.5, 1.0, 0.0, 0.5, 0.5, 0.0]],
	[[0.15, 0.24, 0.55, 0.0, 0.55, 1.0]],
	[[0.08, 0.04, 0.92, 0.04, 0.78, 0.38, 0.0, 0.96, 1.0, 0.96]],
	[[0.05, 0.0, 0.92, 0.0, 0.45, 0.36, 0.95, 0.42, 0.95, 0.7, 0.55, 1.0, 0.08, 1.0]],
	[[0.68, 1.0, 0.68, 0.0, 0.0, 0.66, 1.0, 0.66]],
	[[0.95, 0.0, 0.05, 0.0, 0.05, 0.4, 0.95, 0.4, 0.95, 0.66, 0.5, 1.0, 0.05, 0.68]],
	[[0.72, 0.0, 0.08, 0.55, 0.5, 1.0, 0.95, 0.66, 0.5, 0.4, 0.12, 0.6]],
	[[0.0, 0.02, 1.0, 0.02, 0.4, 1.0], [0.3, 0.5, 0.85, 0.5]],
	[[0.5, 0.0, 0.92, 0.24, 0.08, 0.76, 0.5, 1.0, 0.92, 0.76, 0.08, 0.24, 0.5, 0.0]],
	[[0.95, 0.5, 0.0, 0.5, 0.5, 0.0, 0.95, 0.5, 0.42, 1.0]],
]
const PLACES := 8
## Width of one place, in heights of a digit.
const PLACE_WIDTH := 1.136
## Room kept at the sides of a narrow screen.
const MARGIN := 24.0

@export var ink := Color(0.851, 0.839, 0.796)
@export var gold := Color(0.949, 0.757, 0.306)


## Everything drawn after this is in the measures of the picture.
func _fit_picture() -> void:
	var zoom := size.y / PICTURE.y
	draw_set_transform((size - PICTURE * zoom) / 2.0, 0.0, Vector2.ONE * zoom)


## Width of the screen in the measures of the picture; less than PICTURE.x on one narrower than 16:9.
func _seen_width() -> float:
	return size.x * PICTURE.y / size.y


## The height of the digits, lower where the whole number would not fit a narrow screen.
func _fit_digits(height: float) -> float:
	return minf(height, (_seen_width() - 2.0 * MARGIN) / (PLACES * PLACE_WIDTH))


## The digits roll like the drums of a counter: a drum turns only while the ones after it pass 9.
## Digits that differ from those of gilded_after are golden; below 0 none are.
func _draw_counter(at: Vector2, height: float, value: float, speed: float, alpha: float, places: int, gilded_after := -1.0) -> void:
	if alpha < 0.01:
		return
	for place in range(places):
		var unit := pow(10.0, PLACES - 1 - place)
		var turned := value / unit + 1e-9
		var part := turned - floorf(turned)
		var rolling := clampf(speed * 0.15 / unit, 1.0 / unit, 1.0)
		var roll := clampf((part - (1.0 - rolling)) / rolling, 0.0, 1.0)
		var leading := 0.38 if value < unit and place < PLACES - 1 else 1.0
		var left := at.x + (place - (PLACES - 1) / 2.0) * height * PLACE_WIDTH - height * 0.28
		for step: int in [0, 1]:
			var away := step - roll
			var seen := clampf(1.0 - absf(away) * 1.35, 0.0, 1.0) * alpha * leading
			if seen <= 0.01:
				continue
			var turn := floorf(turned) + step
			var digit := int(fposmod(turn, 10.0))
			var corner := Vector2(left, at.y - height / 2.0 + away * height * 1.5)
			if gilded_after >= 0.0 and turn > floorf(gilded_after / unit + 1e-9):
				_draw_golden_digit(digit, corner, height, seen)
			else:
				_draw_digit(digit, corner, height, Color(ink, seen), height * 0.075)


func _draw_golden_digit(digit: int, corner: Vector2, height: float, alpha: float) -> void:
	_draw_digit(digit, corner, height, Color(gold, alpha * 0.10), height * 0.26)
	_draw_digit(digit, corner, height, Color(gold, alpha * 0.16), height * 0.17)
	_draw_digit(digit, corner, height, Color(gold, alpha), height * 0.075)


func _draw_digit(digit: int, corner: Vector2, height: float, color: Color, width: float) -> void:
	var box := Vector2(height * 0.56, height)
	for stroke: Array in DIGITS[digit]:
		var line := PackedVector2Array()
		for index in range(0, stroke.size(), 2):
			line.append(corner + Vector2(stroke[index], stroke[index + 1]) * box)
		draw_polyline(line, color, width, true)
	if digit == 0:
		draw_circle(corner + box / 2.0, maxf(width * 0.67, 0.5), color, true, -1.0, true)
