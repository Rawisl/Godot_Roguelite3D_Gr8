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
## The lines of a film: how large, where, and how many letters are written per second.
const LINE_SIZE := 30
const LINE_BASELINE := 660.0
const LINE_WRITING := 17.0
## Seconds a line takes to come and to go.
const LINE_IN := 0.2
const LINE_OUT := 0.35

@export var ink := Color(0.851, 0.839, 0.796)
@export var gold := Color(0.949, 0.757, 0.306)


## Words written over the picture, [ and ] holding the parts in red, one letter after another until
## written of them are there. Now and then a letter slips aside, as from a bad signal.
func _draw_words(font: Font, text: String, font_size: int, baseline: float, written: int, time: float,
		alpha: float, white: Color, red: Color) -> void:
	var pen := Vector2(640.0 - _words_width(font, text, font_size) / 2.0, baseline)
	var in_red := false
	var tick := int(time * 14.0)
	for letter in text:
		if letter == "[" or letter == "]":
			in_red = letter == "["
			continue
		if written <= 0:
			return
		written -= 1
		var color := red if in_red else white
		var slip := Vector2.ZERO
		if _random(tick * 1.3) > 0.55 and _random(tick + pen.x * 0.37) > 0.86:
			slip.x = (_random(tick + pen.x) - 0.5) * 14.0
			draw_char(font, pen - slip, letter, font_size, Color(color, alpha * 0.35))
		draw_char_outline(font, pen + slip, letter, font_size, 8, Color(0.024, 0.024, 0.039, alpha * 0.85))
		draw_char(font, pen + slip, letter, font_size, Color(color, alpha))
		pen.x += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Writes whichever of lines, each [key, from, to], is due at time.
func _draw_lines(font: Font, lines: Array[Array], time: float, white: Color, red: Color) -> void:
	for line in lines:
		var from: float = line[1]
		var to: float = line[2]
		if time < from or time > to:
			continue
		var alpha := clampf(minf((time - from) / LINE_IN, (to - time) / LINE_OUT), 0.0, 1.0)
		var text := tr(line[0])
		_draw_words(font, text, _words_size(font, text, LINE_SIZE), LINE_BASELINE, int((time - from) * LINE_WRITING), time, alpha, white, red)


## Smaller letters where the line would not fit a narrow screen.
func _words_size(font: Font, text: String, largest: int) -> int:
	return mini(largest, int(largest * (_seen_width() - 2.0 * MARGIN) / _words_width(font, text, largest)))


func _words_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text.replace("[", "").replace("]", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## How to skip, in the corner of the screen, with a ring that fills while a key or finger is held.
func _draw_skip_ring(font: Font, text: String, alpha: float, held: float, white: Color) -> void:
	var font_size := 18
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# Kept to the corner of the screen, not of the picture.
	var right := (PICTURE.x + _seen_width()) / 2.0 - 36.0
	var ring := Vector2(right - 12.0, 682.0)
	var at := Vector2(ring.x - 26.0 - width, 688.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0.0, 0.0, 0.0, alpha * 0.8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(white, alpha))
	draw_arc(ring, 11.0, 0.0, TAU, 40, Color(ink, alpha * 0.35), 3.0, true)
	if held > 0.0:
		draw_arc(ring, 11.0, -PI / 2.0, -PI / 2.0 + TAU * held, 40, Color(gold, alpha), 3.0, true)


func _random(value: float) -> float:
	return fposmod(sin(value * 127.1 + 11.7) * 43758.5453, 1.0)


## A bubble of letters of no alphabet, the first written of them there, with its tail to the point.
## tone is [fill, edge, letters]; the same index writes the same words.
func _draw_speech(style: StyleBoxFlat, box: Rect2, point: Vector2, tone: PackedColorArray, alpha: float,
		letters: int, index: int, written: int, time: float) -> void:
	style.bg_color = Color(tone[0], tone[0].a * alpha)
	style.border_color = Color(tone[1], alpha)
	draw_style_box(style, box)
	var tip := clampf(point.x, box.position.x + 14.0, box.end.x - 14.0)
	var tail := PackedVector2Array([Vector2(tip - 7.0, box.end.y - 2.0), Vector2(tip, box.end.y + 11.0), Vector2(tip + 7.0, box.end.y - 2.0)])
	draw_colored_polygon(tail, Color(tone[0], alpha))
	draw_polyline(tail, Color(tone[1], alpha), 1.5, true)
	for letter in range(mini(letters, written)):
		# Now and then a gap, as between words.
		if letter > 0 and _random(index * 31 + letter * 7.7) < 0.12:
			continue
		var corner := box.position + Vector2(14.0 + letter * 19.0, 13.0 + sin(time * 5.0 + letter) * 0.8)
		_draw_rune(index * 57 + letter * 13 + 1, corner, Vector2(13.0, 17.0), Color(tone[2], alpha))


## Above the point it speaks from, inside the picture and the screen.
func _bubble_box(letters: int, point: Vector2) -> Rect2:
	var wide := letters * 19.0 + 24.0
	var side := maxf((PICTURE.x - _seen_width()) / 2.0, 0.0) + 12.0
	return Rect2(clampf(point.x - wide * 0.3, side, PICTURE.x - side - wide), maxf(84.0, point.y - 58.0), wide, 42.0)


## A letter of no alphabet: a few strokes between the nine points of a 3 x 3 grid.
func _draw_rune(letter: int, corner: Vector2, box: Vector2, color: Color) -> void:
	var line := PackedVector2Array([corner + _rune_point(letter) * box])
	for index in range(3 + int(_random(letter + 9) * 3.0)):
		var from := corner + _rune_point(letter + index * 2.3) * box
		var to := corner + _rune_point(letter + index * 3.7 + 1.0) * box
		var start := line[line.size() - 1]
		if to == start:
			continue
		if _random(letter + index * 5) > 0.5:
			var bend := Vector2(to.x, from.y)
			for part in range(1, 5):
				line.append(start.bezier_interpolate(start.lerp(bend, 0.667), to.lerp(bend, 0.667), to, part / 4.0))
		else:
			line.append(to)
	if line.size() > 1:
		draw_polyline(line, color, 1.7, true)
	if _random(letter + 3) > 0.6:
		draw_circle(corner + Vector2(_random(letter + 4) * box.x, -box.y * 0.18), 1.3, color, true, -1.0, true)


func _rune_point(value: float) -> Vector2:
	var cell := int(_random(value) * 9.0)
	@warning_ignore("integer_division")
	return Vector2(cell % 3, cell / 3) / 2.0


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
