extends "res://ui/screens/winning_outro_words.gd"
## The words of the journey outro: the voice of the two other films tells the fox its own way over again.
## The speech nobody can read and the last words are those of the winning outro.

## [key, from, to]
const TOLD: Array[Array] = [
	["journey_outro.line.look_back", 0.8, 4.8],
	["journey_outro.line.gate", 6.6, 11.0],
	["journey_outro.line.souls", 12.0, 16.6],
	["journey_outro.line.cave", 17.4, 21.6],
	["journey_outro.line.fire", 27.2, 31.9],
	["journey_outro.line.eye", 33.0, 35.4],
	["journey_outro.line.lost", 36.0, 39.2],
	["journey_outro.line.together", 39.9, 43.6],
	["journey_outro.line.shut", 46.4, 49.4],
	["journey_outro.line.door", 62.6, 65.4],
	["journey_outro.line.kept", 65.8, 69.2],
]


func _draw() -> void:
	_fit_picture()
	for bubble in bubbles:
		var letters: int = bubble[1]
		_draw_speech(_bubble_style, _bubble_box(letters, bubble[0]), bubble[0], PackedColorArray(TONE), bubble[2], letters, bubble[3], bubble[4], time)
	if font == null:
		return
	_draw_shade()
	_draw_lines(font, TOLD, time, white, red)
	if alpha > 0.0:
		var text := tr("winning_outro.farewell")
		_draw_words(font, text, _words_size(font, text, SIZE), BASELINE, written, time, alpha, white, red)
	if hint > 0.0:
		_draw_skip_ring(font, tr("intro_film.skip"), hint, held, white)


## A soft dark behind a line: all along the way there is someone pale behind the letters.
func _draw_shade() -> void:
	for line in TOLD:
		var from: float = line[1]
		var to: float = line[2]
		if time < from or time > to:
			continue
		var shade := Color(0.012, 0.012, 0.022, 0.62 * clampf(minf((time - from) / 0.4, (to - time) / 0.4), 0.0, 1.0))
		var reach := _words_width(font, tr(line[0]), _words_size(font, tr(line[0]), LINE_SIZE)) / 2.0 + 30.0
		var clear := Color(shade, 0.0)
		for edge: Array in [[-1.0, reach], [1.0, reach]]:
			var inner := 640.0 + float(edge[0]) * float(edge[1])
			var outer := inner + float(edge[0]) * 110.0
			draw_polygon(PackedVector2Array([Vector2(inner, 624.0), Vector2(outer, 624.0), Vector2(outer, 676.0), Vector2(inner, 676.0)]), PackedColorArray([shade, clear, clear, shade]))
		draw_rect(Rect2(640.0 - reach, 624.0, reach * 2.0, 52.0), shade)
