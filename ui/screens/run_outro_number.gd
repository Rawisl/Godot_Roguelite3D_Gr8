extends LoopNumber
## The number in the middle of the run outro.

const HEIGHT := 58.0

var value := 0.0
var alpha := 0.0
## Digits that changed since this number are golden.
var before := 0.0
## 0 in the middle, 1 small at the top, where the intro film keeps its number.
var rise := 0.0


func _draw() -> void:
	_fit_picture()
	var middle := PICTURE / 2.0
	_draw_counter(middle.lerp(Vector2(middle.x, 48.0), rise), _fit_digits(lerpf(HEIGHT, 36.0, rise)), value, 0.0, alpha, PLACES, before)
