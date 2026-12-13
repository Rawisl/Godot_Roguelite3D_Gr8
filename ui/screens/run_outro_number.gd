extends LoopNumber
## The number in the middle of the run outro.

const HEIGHT := 58.0

var value := 0.0
var alpha := 0.0
## Digits that changed since this number are golden.
var before := 0.0


func _draw() -> void:
	_fit_picture()
	_draw_counter(PICTURE / 2.0, _fit_digits(HEIGHT), value, 0.0, alpha, PLACES, before)
