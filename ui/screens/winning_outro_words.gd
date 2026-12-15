extends LoopNumber
## The words of the winning outro: the speech nobody can read, the lines under the picture, the last
## one at the end, and the word about skipping.

const SIZE := 40
## Where the intro film writes its farewell, a little higher to stay clear of the word about skipping.
const BASELINE := 660.0
## The lines under the picture: [key, from, to], the voice of the intro film again, now that the way
## has been walked. None runs while a bubble is up.
const LINES: Array[Array] = [
	["winning_outro.line.dawn", 0.8, 5.0],
	["winning_outro.line.fallen", 5.8, 10.2],
	["winning_outro.line.rise", 10.6, 16.0],
	["winning_outro.line.together", 17.0, 22.0],
	["winning_outro.line.fell", 22.4, 24.8],
	["winning_outro.line.fading", 35.5, 41.0],
]
## The bubble of the people: [fill, edge, letters].
const TONE: Array[Color] = [Color(0.078, 0.090, 0.122, 0.92), Color(0.490, 0.529, 0.612), Color(0.902, 0.922, 0.969)]

@export var font: Font
@export var white := Color(0.902, 0.922, 0.969)
@export var red := Color(1.0, 0.231, 0.188)

## Letters written so far, and how bright they are.
var written := 0
var alpha := 0.0
var time := 0.0
## How bright the word about skipping is, and the share of the hold done.
var hint := 0.0
var held := 0.0
## Bubbles to draw now: [where they point, letters, how bright, which, letters written].
var bubbles: Array[Array] = []
var _bubble_style := StyleBoxFlat.new()


func _ready() -> void:
	_bubble_style.set_border_width_all(2)
	_bubble_style.set_corner_radius_all(8)


func _draw() -> void:
	_fit_picture()
	for bubble in bubbles:
		var letters: int = bubble[1]
		_draw_speech(_bubble_style, _bubble_box(letters, bubble[0]), bubble[0], PackedColorArray(TONE), bubble[2], letters, bubble[3], bubble[4], time)
	if font == null:
		return
	_draw_lines(font, LINES, time, white, red)
	if alpha > 0.0:
		var text := tr("winning_outro.farewell")
		_draw_words(font, text, _words_size(font, text, SIZE), BASELINE, written, time, alpha, white, red)
	if hint > 0.0:
		_draw_skip_ring(font, tr("intro_film.skip"), hint, held, white)
