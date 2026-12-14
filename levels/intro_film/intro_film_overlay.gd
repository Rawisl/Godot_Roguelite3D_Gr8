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
## The lines under the picture: [key, from, to], one who went before talking to the new one.
## None runs while a bubble is up.
const LINES: Array[Array] = [
	["intro_film.line.wake", 7.5, 13.4],
	["intro_film.line.parents", 16.8, 20.6],
	["intro_film.line.children", 25.6, 31.1],
	["intro_film.line.village", 34.5, 39.4],
	["intro_film.line.siege", 44.8, 49.8],
	["intro_film.line.guard", 55.4, 60.8],
	["intro_film.line.army", 68.0, 73.8],
	["intro_film.line.foxes", 74.2, 79.8],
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
	if farewell_font != null:
		_draw_lines(farewell_font, LINES, time, farewell_white, farewell_red)
	_draw_farewell(time)
	_draw_skip_hint()


## How to skip, shown for a moment after any press.
func _draw_skip_hint() -> void:
	var alpha := clampf(film.skip_hint_left / 0.4, 0.0, 1.0)
	if alpha <= 0.0 or farewell_font == null:
		return
	_draw_skip_ring(farewell_font, tr("intro_film.skip"), alpha, film.skip_held, farewell_white)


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
	_draw_speech(_bubble_style, box, point, tone, alpha, letters, index, int((time - from) * WRITING) + 1, time)


## The last words, larger than the lines before them. In the text, [ and ] hold the parts in red.
func _draw_farewell(time: float) -> void:
	if time < FAREWELL_FROM or time > FAREWELL_TO or farewell_font == null:
		return
	var alpha := clampf(minf((time - FAREWELL_FROM) / 0.2, (FAREWELL_TO - time) / 0.35), 0.0, 1.0)
	var text := tr("intro_film.farewell")
	_draw_words(farewell_font, text, _farewell_size(text), 686.0, int((time - FAREWELL_FROM) * FAREWELL_WRITING), time, alpha, farewell_white, farewell_red)


func _farewell_size(text: String) -> int:
	return _words_size(farewell_font, text, FAREWELL_SIZE)


func _farewell_width(text: String, font_size: int) -> float:
	return _words_width(farewell_font, text, font_size)
