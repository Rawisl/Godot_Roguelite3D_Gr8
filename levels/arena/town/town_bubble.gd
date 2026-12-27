class_name TownBubble
extends Control
## A small oak board over somebody's head, for talk the commander only overhears: cut corners and
## a dark inlay like the conversation board, with a point toward whoever is speaking.

const CUT := 9.0
const PAD := Vector2(16, 9)
const TEXT_WIDTH := 320.0
const TEXT_SIZE := 20
const NAME_SIZE := 18
const POINT := 13.0
const MARGIN := 10.0

var speaker := ""
var text := ""

var _board := Vector2.ZERO
var _point_at := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	visible = false


func say(who: String, words: String) -> void:
	speaker = who
	text = words
	var body := DialogueBalloon.BODY
	var serif := DialogueWoodBoard.SERIF
	var wrapped := body.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, TEXT_WIDTH, TEXT_SIZE)
	var title := serif.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE)
	_board = Vector2(ceilf(maxf(wrapped.x, title.x)) + PAD.x * 2,
			ceilf(wrapped.y + serif.get_height(NAME_SIZE)) + PAD.y * 2)
	size = _board + Vector2(0, POINT)
	queue_redraw()


## Sits the board over the screen point `head`, kept inside `view`.
func point_at(head: Vector2, view: Vector2) -> void:
	position = (head - Vector2(size.x * 0.5, size.y)).clamp(Vector2(MARGIN, MARGIN),
			view - size - Vector2(MARGIN, MARGIN))
	var at := clampf(head.x - position.x, CUT + POINT, size.x - CUT - POINT)
	if not is_equal_approx(at, _point_at):
		_point_at = at
		queue_redraw()


func _draw() -> void:
	var w := _board.x
	var h := _board.y
	var outline := PackedVector2Array([Vector2(CUT, 0), Vector2(w - CUT, 0), Vector2(w, CUT),
			Vector2(w, h - CUT), Vector2(w - CUT, h), Vector2(_point_at + POINT, h),
			Vector2(_point_at, h + POINT), Vector2(_point_at - POINT, h), Vector2(CUT, h),
			Vector2(0, h - CUT), Vector2(0, CUT)])
	draw_set_transform(Vector2(3, 5))
	draw_colored_polygon(outline, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO)
	var uvs := PackedVector2Array()
	for point in outline:
		uvs.append(Vector2(point.x / DialogueWoodBoard.GRAIN, point.y / maxf(h, 1.0)))
	draw_colored_polygon(outline, Color(0.92, 0.89, 0.86), uvs, DialogueWoodBoard.OAK)
	var inlay := Rect2(5, 5, w - 10, h - 10)
	draw_rect(inlay, Color(0.07, 0.045, 0.025, 0.74))
	draw_rect(inlay, Color(DialogueWoodBoard.BRONZE, 0.5), false, 1.0)
	var closed := outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, DialogueWoodBoard.INK, 2.5, true)

	var serif := DialogueWoodBoard.SERIF
	var top := PAD.y + serif.get_ascent(NAME_SIZE)
	draw_string(serif, Vector2(PAD.x, top), speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE,
			DialogueWoodBoard.NAME_GOLD)
	var line := PAD.y + serif.get_height(NAME_SIZE) + DialogueBalloon.BODY.get_ascent(TEXT_SIZE)
	draw_multiline_string(DialogueBalloon.BODY, Vector2(PAD.x, line), text, HORIZONTAL_ALIGNMENT_LEFT,
			TEXT_WIDTH, TEXT_SIZE, -1, DialogueBalloon.CREAM)
