extends Control
## What the sight says on the screen (siege_sight.gd): how far the winch is drawn, on a bar with a notch
## at the least draw that throws, what to do now, and the stones left on the arm.

const BAR := Vector2(320.0, 20.0)
## How far down the screen it stands.
const DOWN := 0.68
const WOOD := Color(0.16, 0.09, 0.05, 0.85)
const BRASS := Color(0.78, 0.58, 0.22)
const GOLD := Color(1.0, 0.82, 0.28)
const FULL := Color(1.0, 0.45, 0.16)
const SLACK := Color(0.6, 0.56, 0.52)
const TEXT := 22

var _drawn := 0.0
var _least := 0.0
var _ready_to := true
var _stones := -1  # so the first showing draws
var _hit := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_state(drawn: float, least: float, ready_to: bool, stones: int, hit: bool) -> void:
	if drawn == _drawn and least == _least and ready_to == _ready_to and stones == _stones and hit == _hit:
		return
	_drawn = drawn
	_least = least
	_ready_to = ready_to
	_stones = stones
	_hit = hit
	queue_redraw()


## The words for what to do now.
func says() -> StringName:
	if _hit:
		return &"inferno.sight.hit"
	if not _ready_to:
		return &"inferno.sight.loading"
	if _drawn <= 0.0:
		return &"inferno.sight.hold"
	return &"inferno.sight.keep" if _drawn < _least else &"inferno.sight.release"


func _draw() -> void:
	var bar := Rect2(Vector2(size.x - BAR.x, 0.0) * 0.5 + Vector2(0.0, size.y * DOWN), BAR)
	draw_rect(bar.grow(5.0), WOOD)
	draw_rect(bar.grow(5.0), BRASS, false, 2.0)
	var colour := SLACK if _drawn < _least else FULL if _drawn >= 1.0 else GOLD
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _drawn, bar.size.y)), colour)
	var notch := bar.position.x + bar.size.x * _least
	draw_line(Vector2(notch, bar.position.y - 5.0), Vector2(notch, bar.end.y + 5.0), BRASS, 3.0)
	var font := get_theme_default_font()
	var words := tr(says())
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TEXT).x
	var at := Vector2((size.x - width) * 0.5, bar.position.y - 16.0)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TEXT, 8, Color.BLACK)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TEXT, FULL if _hit else Color.WHITE)
	# A stone for each shot left on the arm.
	for i in _stones:
		var stone := Vector2(size.x * 0.5 + (i - (_stones - 1) * 0.5) * 24.0, bar.end.y + 22.0)
		draw_circle(stone, 9.0, Color.BLACK)
		draw_circle(stone, 7.0, GOLD if _ready_to else SLACK)
