class_name IntroFilmOverlay
extends LoopNumber
## What the intro film draws over its picture: the number that counts the loops down, the speech
## nobody can read, the farewell, and the golden zero the player goes through. Drawn in a picture of
## 1280 x 720 centred on the screen.

const Timeline := preload("res://levels/intro_film/intro_film_timeline.gd")
## Who speaks: [speaker, from, to, metres above the ground, letters, tone].
const BUBBLES: Array[Array] = [
	[&"father", 13.9, 16.3, 1.9, 8, 0], [&"mother", 14.5, 16.5, 1.8, 6, 0],
	[&"child", 22.6, 24.4, 1.2, 6, 0], [&"other_child", 23.4, 25.3, 1.2, 7, 0],
	[&"smith", 31.4, 33.5, 1.8, 8, 0], [&"hunter", 32.2, 34.2, 1.8, 9, 0],
	[&"family", 41.0, 44.3, 2.9, 10, 3], [&"guard", 51.8, 55.0, 1.9, 7, 2], [&"necromancer", 65.0, 67.7, 6.4, 13, 1],
	[&"figure", 83.0, 85.5, 1.9, 9, 0], [&"figure", 85.6, 88.1, 1.9, 12, 0], [&"figure", 88.2, 90.7, 1.9, 10, 0],
]
const FAREWELL_FROM := 93.5
const FAREWELL_TO := 96.6
const FAREWELL_SIZE := 40
## Letters written per second.
const WRITING := 13.0
const FAREWELL_WRITING := 17.0

@export var farewell_red := Color(1.0, 0.231, 0.188)
@export var farewell_white := Color(0.902, 0.922, 0.969)
@export var farewell_font: Font
## Bubble tones: [fill, edge, letters] of the people, the enemy, the guard and the family.
@export var tones: Array[PackedColorArray] = [
	PackedColorArray([Color(0.078, 0.090, 0.122, 0.92), Color(0.490, 0.529, 0.612), Color(0.902, 0.922, 0.969)]),
	PackedColorArray([Color(0.149, 0.031, 0.035, 0.92), Color(0.647, 0.188, 0.165), Color(1.0, 0.553, 0.518)]),
	PackedColorArray([Color(0.031, 0.118, 0.059, 0.92), Color(0.184, 0.604, 0.306), Color(0.616, 0.941, 0.706)]),
	PackedColorArray([Color(0.106, 0.110, 0.118, 0.92), Color(0.502, 0.514, 0.537), Color(0.827, 0.835, 0.851)]),
]

var film: IntroFilm
## One box for every bubble, coloured anew for each.
var _bubble_style := StyleBoxFlat.new()


func _ready() -> void:
	_bubble_style.set_border_width_all(2)
	_bubble_style.set_corner_radius_all(8)


func _draw() -> void:
	if film == null:
		return
	var time := film.time
	_fit_picture()
	var black := smoothstep(Timeline.TOUCH, Timeline.TOUCH + 0.6, time)
	if black > 0.0:
		draw_rect(Rect2(-PICTURE, PICTURE * 3.0), Color(0.0, 0.0, 0.0, black))
	_draw_window_edge(time)
	_draw_number(time)
	for index in range(BUBBLES.size()):
		_draw_bubble(index, time)
	_draw_farewell(time)
	_draw_skip_hint()


## How to skip, shown for a moment after any press, with a ring that fills while it is held.
func _draw_skip_hint() -> void:
	var alpha := clampf(film.skip_hint_left / 0.4, 0.0, 1.0)
	if alpha <= 0.0 or farewell_font == null:
		return
	var text := tr("intro_film.skip")
	var font_size := 18
	var width := farewell_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# Kept to the corner of the screen, not of the picture.
	var right := (PICTURE.x + _seen_width()) / 2.0 - 36.0
	var ring := Vector2(right - 12.0, 682.0)
	_draw_line_of_text(text, Vector2(ring.x - 26.0 - width, 688.0), font_size, alpha)
	draw_arc(ring, 11.0, 0.0, TAU, 40, Color(ink, alpha * 0.35), 3.0, true)
	if film.skip_held > 0.0:
		draw_arc(ring, 11.0, -PI / 2.0, -PI / 2.0 + TAU * film.skip_held, 40, Color(gold, alpha), 3.0, true)


func _draw_line_of_text(text: String, at: Vector2, font_size: int, alpha: float) -> void:
	draw_string_outline(farewell_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0.0, 0.0, 0.0, alpha * 0.8))
	draw_string(farewell_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(farewell_white, alpha))


func _draw_window_edge(time: float) -> void:
	var alpha := 0.5 * smoothstep(0.05, 0.5, time) * (1.0 - smoothstep(5.2, 6.0, time))
	if alpha > 0.0:
		draw_arc(PICTURE / 2.0, 226.0, 0.0, TAU, 128, Color(ink, alpha), 2.0, true)


## In the middle at first, then small at the top, brighter while it falls. It gives way to the clock,
## and comes back in the middle when the clock is done, its last zero in gold.
func _draw_number(time: float) -> void:
	if time < Timeline.TWELVE:
		_draw_falling_number(time)
		return
	var shown := smoothstep(Timeline.TWELVE, Timeline.TWELVE + 0.15, time)
	var tall := _fit_digits(58.0)
	_draw_counter(PICTURE / 2.0, tall, 0.0, 0.0, shown * (1.0 - smoothstep(Timeline.TOUCH - 0.3, Timeline.TOUCH + 0.2, time)), PLACES - 1)
	# The golden zero leaves its place, comes to the middle and grows past the edges of the screen.
	var centred := smoothstep(Timeline.TOUCH - 0.2, Timeline.TOUCH + 0.35, time)
	var grown := exp(maxf(0.0, time - Timeline.TOUCH - 0.1) * 4.6) - 1.0
	var from := PICTURE / 2.0 + Vector2(3.5 * tall * PLACE_WIDTH, 0.0)
	var alpha := shown * (1.0 - smoothstep(Timeline.DARK - 0.22, Timeline.DARK, time))
	var height := tall + 30.0 * centred + 90.0 * grown
	_draw_golden_digit(0, from.lerp(PICTURE / 2.0, centred) - Vector2(0.28, 0.5) * height, height, alpha)


func _draw_falling_number(time: float) -> void:
	var up := smoothstep(4.2, 5.6, time)
	var falling := Timeline.falling(time)
	var bright := 0.0 if falling < 0 else clampf(1.0 - (time - Timeline.RIPPLES[falling] - 1.8) * 5.0, 0.0, 1.0)
	bright = maxf(bright, smoothstep(Timeline.RIPPLES[6], Timeline.RIPPLES[6] + 0.4, time))
	var alpha := smoothstep(2.2, 2.6, time) * (1.0 - up * 0.68 * (1.0 - bright))
	alpha *= 1.0 - smoothstep(Timeline.CLOCK_FROM - 0.2, Timeline.CLOCK_FROM + 0.15, time)
	var number := Timeline.number(time)
	_draw_counter(Vector2(640.0, 360.0 - 312.0 * up), _fit_digits(42.0 - 6.0 * up), number[0], number[1], alpha, PLACES)


func _draw_bubble(index: int, time: float) -> void:
	var bubble: Array = BUBBLES[index]
	var from: float = bubble[1]
	var to: float = bubble[2]
	if time < from or time > to:
		return
	var alpha := clampf(minf((time - from) / 0.2, (to - time) / 0.35), 0.0, 1.0)
	var tone := tones[bubble[5]]
	var letters: int = bubble[4]
	var point := film.speaker_point(bubble[0], bubble[3])
	var box := _bubble_box(letters, point)
	_bubble_style.bg_color = Color(tone[0], tone[0].a * alpha)
	_bubble_style.border_color = Color(tone[1], alpha)
	draw_style_box(_bubble_style, box)
	var tip := clampf(point.x, box.position.x + 14.0, box.end.x - 14.0)
	var tail := PackedVector2Array([Vector2(tip - 7.0, box.end.y - 2.0), Vector2(tip, box.end.y + 11.0), Vector2(tip + 7.0, box.end.y - 2.0)])
	draw_colored_polygon(tail, Color(tone[0], alpha))
	draw_polyline(tail, Color(tone[1], alpha), 1.5, true)
	for letter in range(mini(letters, int((time - from) * WRITING) + 1)):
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


## The only words a player can read. In the text, [ and ] hold the parts in red.
func _draw_farewell(time: float) -> void:
	if time < FAREWELL_FROM or time > FAREWELL_TO or farewell_font == null:
		return
	var alpha := clampf(minf((time - FAREWELL_FROM) / 0.2, (FAREWELL_TO - time) / 0.35), 0.0, 1.0)
	var text := tr("intro_film.farewell")
	var font_size := _farewell_size(text)
	var width := _farewell_width(text, font_size)
	var pen := Vector2(640.0 - width / 2.0, 686.0)
	var written := int((time - FAREWELL_FROM) * FAREWELL_WRITING)
	var red := false
	var tick := int(time * 14.0)
	for letter in text:
		if letter == "[" or letter == "]":
			red = letter == "["
			continue
		if written <= 0:
			return
		written -= 1
		var color := farewell_red if red else farewell_white
		# A bad signal: now and then a letter slips aside and leaves a ghost.
		var slip := Vector2.ZERO
		if _random(tick * 1.3) > 0.55 and _random(tick + pen.x * 0.37) > 0.86:
			slip.x = (_random(tick + pen.x) - 0.5) * 14.0
			draw_char(farewell_font, pen - slip, letter, font_size, Color(color, alpha * 0.35))
		draw_char_outline(farewell_font, pen + slip, letter, font_size, 8, Color(0.024, 0.024, 0.039, alpha * 0.85))
		draw_char(farewell_font, pen + slip, letter, font_size, Color(color, alpha))
		pen.x += farewell_font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Smaller letters where the line would not fit a narrow screen.
func _farewell_size(text: String) -> int:
	return mini(FAREWELL_SIZE, int(FAREWELL_SIZE * (_seen_width() - 2.0 * MARGIN) / _farewell_width(text, FAREWELL_SIZE)))


func _farewell_width(text: String, font_size: int) -> float:
	return farewell_font.get_string_size(text.replace("[", "").replace("]", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _random(value: float) -> float:
	return fposmod(sin(value * 127.1 + 11.7) * 43758.5453, 1.0)
